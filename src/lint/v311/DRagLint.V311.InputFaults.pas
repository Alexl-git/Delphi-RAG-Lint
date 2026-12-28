unit DRagLint.V311.InputFaults;

{ drag-lint 2.11, faults of forms that stand in their code: input-text-not-checked, item-index-not-checked, ampersand-in-caption,
  date-order-fixed-on-screen.

  They read the syntax tree of the unit of a form together with the form file, which tells what kind of control a name is. Nothing of the
  platform library is asked: they work for a Delphi 5 project. SILENT for a control the form file does not hold. }

interface

uses
  System.Generics.Collections,
  TreeSitter,
  DRagLint.V151.DFMA.Support,
  DRagLint.V311.ControlUse,
  DRagLint.V311.DialogRules,
  DRagLint.V311.FormCode,
  DRagLint.Visual.Model;

const
  /// <summary>Rule id: StrToInt(Edit1.Text) without a check.</summary>
  RULE_INPUT_RAW = 'input-text-not-checked';
  /// <summary>Rule id: Items[ItemIndex] when nothing is selected.</summary>
  RULE_INDEX_RAW = 'item-index-not-checked';
  /// <summary>Rule id: a file name or a name from the database in a caption that eats the ampersand.</summary>
  RULE_AMPERSAND = 'ampersand-in-caption';
  /// <summary>Rule id: month and day in a fixed order on the screen.</summary>
  RULE_DATE_ORDER = 'date-order-fixed-on-screen';

type
  /// <summary>The checks of the code of one form at a time.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TInputFaults = class
  strict private
    FCode: TFormCode; { not owned }
    FReport: TFaultReport;
    { the form that is looked at }
    FForm: TVisualForm;
    FUnit: TPasUnit;
    FText: string;
    FRoutine: TPasRoutine;
    procedure CheckRoutine(const pWants: TUiWanted);
    procedure CheckConversion(const pCall: TTSNode);
    procedure CheckIndex(const pPlace, pIndex: TTSNode; const pList: string);
    procedure CheckCaption(const pAssign: TTSNode);
    procedure CheckDate(const pCall: TTSNode);
    procedure CheckFormats;
    procedure Report(const pRule: string; const pNode: TTSNode; const pMessage: string);
    function UnitHas(const pPattern: string): Boolean;
    function RoutineHas(const pPattern: string): Boolean;
    function ControlOf(const pName: string): TVisualObject;
    function EventsOf(const pRoutine: string): TArray<string>;
    function CallersTry: Boolean;
    function Changes(const pStatement: TTSNode): Boolean;
    function HasChangedBefore(const pCall: TTSNode): Boolean;
    function IsReached(const pObj: TVisualObject): Boolean;
    function TypeOfName(const pName: string): string;
  public
    /// <summary>Makes the checks.</summary>
    /// <param name="pCode">The code of the project; not owned.</param>
    /// <param name="pReport">Takes the findings.</param>
    constructor Create(const pCode: TFormCode; const pReport: TFaultReport);
    /// <summary>Checks the unit of one form.</summary>
    /// <param name="pForm">The form, frame or data module.</param>
    /// <param name="pWants">Which rules to run.</param>
    procedure CheckForm(const pForm: TVisualForm; const pWants: TUiWanted);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  DRagLint.V210.Ast;

const
  SUBSCRIPT = 'exprSubscript';
  UNIT_EXTENSION = '.pas';
  { month and day as numbers beside each other: `mm/dd/yyyy`, `d.m.yy`; the year first is the same everywhere }
  DAY_MONTH = '(?<![ymd])(?:m{1,2}\s*[/.\-]\s*d{1,2}|d{1,2}\s*[/.\-]\s*m{1,2})(?![md])';
  YEAR_FIRST = 'y{2,4}\s*[/.\-]\s*[md]';

function IsInTryExcept(const pNode: TTSNode): Boolean;
begin
  Result:= False;
  var Up:= pNode.Parent;
  while not Up.IsNull and not MatchStr(Up.NodeType, [V210_ROUTINE, V210_LAMBDA]) do
  begin
    if Up.NodeType = 'try' then
      for var I:= 0 to Up.NamedChildCount - 1 do
        if (Up.NamedChild(I).NodeType = 'kExcept') and (pNode.StartByte < Up.NamedChild(I).StartByte) then
          Exit(True);
    Up:= Up.Parent;
  end;
end;

{ Inside with, a bare name can be a property of that object. }
function IsInWith(const pNode: TTSNode): Boolean;
begin
  Result:= False;
  var Up:= pNode.Parent;
  while not Up.IsNull and not Result and not MatchStr(Up.NodeType, [V210_ROUTINE, V210_LAMBDA]) do
  begin
    Result:= Up.NodeType = 'with';
    Up:= Up.Parent;
  end;
end;

constructor TInputFaults.Create(const pCode: TFormCode; const pReport: TFaultReport);
begin
  inherited Create;
  FCode:= pCode;
  FReport:= pReport;
end;

procedure TInputFaults.Report(const pRule: string; const pNode: TTSNode; const pMessage: string);
begin
  FReport(pRule, FUnit.Path, NodeLine(pNode), NodeCol(FUnit.Path, pNode), pMessage);
end;

function TInputFaults.UnitHas(const pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(FText, pPattern, [roIgnoreCase]);
end;

function TInputFaults.RoutineHas(const pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(FUnit.Text(FRoutine.Body), pPattern, [roIgnoreCase]);
end;

function TInputFaults.ControlOf(const pName: string): TVisualObject;
begin
  Result:= if FRoutine.HasLocal(pName) then nil else FForm.Find(pName);
end;

{ The events a routine is bound to in the form file, as `Button1.OnClick`. }
function TInputFaults.EventsOf(const pRoutine: string): TArray<string>;
begin
  Result:= nil;
  for var Obj in FForm.Objects do
    for var Prop in Obj.Props do
      if SameText(Prop.Text, pRoutine) and StartsText('On', Prop.Name.Substring(Prop.Name.LastIndexOf('.') + 1)) then
        Result:= Result + [Obj.ObjName + '.' + Prop.Name];
end;

{ Another routine of the unit calls this one between try and except. }
function TInputFaults.CallersTry: Boolean;
begin
  Result:= False;
  var Names:= TList<TTSNode>.Create;
  try
    for var Routine in FUnit.Routines do
      if not SameText(Routine.Name, FRoutine.Name) then
        V210Collect(Routine.Body, V210_IDENT, Names);
    for var Name in Names do
      if SameText(FUnit.Text(Name), FRoutine.Name) and IsInTryExcept(Name) then
        Exit(True);
  finally
    Names.Free;
  end;
end;

{ The user can type into the control or choose in it. }
function TInputFaults.IsReached(const pObj: TVisualObject): Boolean;
begin
  Result:= (pObj <> nil) and (pObj.Parent <> nil) and not SameText(pObj.Text('ReadOnly'), 'True') and
    not (SameText(pObj.Text('Visible'), 'False') and not FCode.Sets(FForm, pObj, ['visible', 'show']));
end;

{ ---------- StrToInt(Edit1.Text) ---------- }

{ pStatement leaves a trace when what follows it fails: a routine is called as a statement, or a property is set. A local variable, the
  result and a field of the form are no trace: the next click sets them again. }
function TInputFaults.Changes(const pStatement: TTSNode): Boolean;
const
  NO_TRACE: array[0..5] of string = ('Inc', 'Dec', 'SetLength', 'Assert', 'FillChar', 'Exit');
begin
  Result:= False;
  var Nodes:= TList<TTSNode>.Create;
  try
    V210Collect(pStatement, V210_ASSIGN, Nodes);
    for var Assign in Nodes do
    begin
      var Target:= FUnit.Text(Assign.ChildByField(V210_F_LHS)).Trim;
      var Root:= TRegEx.Match(Target, '^\w+').Value;
      if not SameText(Root, 'Result') and not FRoutine.HasLocal(Root) and (Target.Contains('.') or IsInWith(Assign)) then
        Exit(True);
    end;
    Nodes.Clear;
    V210Collect(pStatement, V210_STATEMENT, Nodes);
    for var Statement in Nodes do
      if (Statement.NamedChildCount = 1) and MatchStr(Statement.NamedChild(0).NodeType, [V210_CALL, V210_DOT, V210_IDENT]) and
        not MatchText(FUnit.Text(V210Leaf(Statement.NamedChild(0))), NO_TRACE) then
        Exit(True);
  finally
    Nodes.Free;
  end;
end;

{ Something stands changed when the conversion raises: a statement that ran before it in the same routine left a trace. The other branch of
  an if or a case did not run. }
function TInputFaults.HasChangedBefore(const pCall: TTSNode): Boolean;
begin
  Result:= False;
  var Inner:= pCall;
  var Outer:= pCall.Parent;
  while not Outer.IsNull and not MatchStr(Inner.NodeType, [V210_ROUTINE, V210_LAMBDA]) do
  begin
    if not StartsText('if', Outer.NodeType) and not StartsText('case', Outer.NodeType) then
      for var I:= 0 to Outer.NamedChildCount - 1 do
        if (Outer.NamedChild(I).EndByte <= Inner.StartByte) and Changes(Outer.NamedChild(I)) then
          Exit(True);
    Inner:= Outer;
    Outer:= Outer.Parent;
  end;
end;

{ The user can type letters into it: no list to choose from, no mask, no control for numbers or dates. }
function TakesAnyText(const pControl: TVisualObject): Boolean;
const
  CHECKS_ITSELF = 'DB|Mask|Spin|Image|Lookup|Numeric|Number|Currency|Date|Calc|Float|Integer|IntEdit|RealEdit';
begin
  if not ((RoleOf(pControl) = vrEdit) or TRegEx.IsMatch(pControl.ClsName, 'Edit|Combo', [roIgnoreCase])) or TRegEx.IsMatch(pControl.ClsName, CHECKS_ITSELF, [roIgnoreCase]) then
    Exit(False);
  Result:= not SameText(pControl.Text('NumbersOnly'), 'True') and not MatchText(pControl.Text('Style'), ['csDropDownList', 'csOwnerDrawFixed']) and
    not MatchText(pControl.Text('Properties.DropDownListStyle'), ['lsFixedList', 'lsEditFixedList']);
end;

procedure TInputFaults.CheckConversion(const pCall: TTSNode);
const
  CONVERTS: array[0..8] of string = ('StrToInt', 'StrToInt64', 'StrToUInt', 'StrToFloat', 'StrToCurr', 'StrToDate', 'StrToTime', 'StrToDateTime', 'StrToBCD');
  FILTERS: array[0..5] of string = ('OnKeyPress', 'OnExit', 'OnChange', 'EditMask', 'OnValidate', 'Properties.OnValidate');
begin
  var Name:= FUnit.Text(V210Leaf(pCall));
  var Arguments:= V210Args(pCall);
  if not MatchText(Name, CONVERTS) or (Length(Arguments) = 0) then
    Exit;
  var Match:= TRegEx.Match(FUnit.Text(Arguments[0]), '^(?:Trim\s*\(\s*)?(?:Self\s*\.\s*)?(\w+)\s*\.\s*(?:Text|EditText)\s*\)?$', [roIgnoreCase]);
  if not Match.Success then
    Exit;
  var Control:= ControlOf(Match.Groups[1].Value);
  if not IsReached(Control) or not TakesAnyText(Control) then
    Exit;
  for var Filter in FILTERS do
    if Control.Has(Filter) then
      Exit;
  var Id:= '\b' + Control.ObjName + '\b';
  if UnitHas('\b(?:TryStrTo\w+|StrTo\w+Def|Val|\w*(?:Valid|IsNum|IsInt|IsFloat|IsDigit|IsDate|Check|Verify|Test)\w*)\s*\([^;]*' + Id) or
    UnitHas(Id + '\s*\.\s*(?:NumbersOnly|ReadOnly|OnKeyPress|OnExit|OnChange)\s*:=') or IsInTryExcept(pCall) or CallersTry then
    Exit;
  { nothing is half done yet: the user reads that the text is no number, corrects it and clicks again }
  if not HasChangedBefore(pCall) then
    Exit;
  Report(RULE_INPUT_RAW, pCall, Format('%s(%s): the user types into %s, and a letter or an empty text raises EConvertError there; what the routine has already changed stays half done. Use %s before the first change, or catch it.',
    [Name, FUnit.Text(Arguments[0]), Control.ObjName, if MatchText(Name, ['StrToBCD']) then 'TryStrToBCD' else 'Try' + Name]));
end;

{ ---------- Items[ItemIndex] ---------- }

procedure TInputFaults.CheckIndex(const pPlace, pIndex: TTSNode; const pList: string);  // dl:ok too-many-exit-points@39e5 -- REVIEWED 2026-12-27 UIRULES311C: one guard clause per reason to stay silent, each says which
begin
  var Match:= TRegEx.Match(FUnit.Text(pIndex), '^(?:Self\s*\.\s*)?(\w+)\s*\.\s*ItemIndex$', [roIgnoreCase]);
  if not Match.Success then
    Exit;
  var Control:= ControlOf(Match.Groups[1].Value);
  { ItemIndex of a grid column is its place among the columns }
  if not IsReached(Control) or ContainsText(Control.ClsName, 'Column') or (StrToIntDef(Control.Text('ItemIndex'), -1) >= 0) then
    Exit;
  { only what an event starts: the caller of another routine can have looked }
  var Events:= EventsOf(FRoutine.Name);
  if Length(Events) = 0 then
    Exit;
  var IsClosed: Boolean:= MatchText(Control.Text('Style'), ['csDropDownList', 'csOwnerDrawFixed', 'csOwnerDrawVariable']);
  var Id:= '\b' + Control.ObjName + '\s*\.\s*';
  for var Event in Events do
  begin
    var Owner:= Event.Substring(0, Event.IndexOf('.'));
    var Name:= Event.Substring(Event.IndexOf('.') + 1);
    { the click has just selected a line; the text of an open combo box can be typed }
    if SameText(Owner, Control.ObjName) and (MatchText(Name, ['OnClick', 'OnSelect', 'OnDrawItem', 'OnMeasureItem']) or (IsClosed and MatchText(Name, ['OnChange', 'OnCloseUp']))) then
      Exit;
    { something switches the button on }
    var Sender:= FForm.Find(Owner);
    if (Sender <> nil) and (SameText(Sender.Text('Enabled'), 'False') or FCode.SetsAround(FForm, Sender, ['enabled', 'visible'])) then
      Exit;
  end;
  if RoutineHas(Id + 'ItemIndex\s*(?:[<>=]|in\b|:=)|\bcase\s+' + Id + 'ItemIndex|\bIndex\w*\s*[<>]|' + Id + '(?:SelCount|Selected|Count|Text\s*(?:=|<>)|Items\s*\.\s*Count)|\bwith\b[^;]*\b' + Control.ObjName + '\b') or
    UnitHas(Id + 'ItemIndex\s*:=\s*(?!-\s*1\b)|\bEnabled\s*:=[^;]*' + Id + 'ItemIndex|' + Id + '(?:SelectFirst|Selected\s*\[)') or IsInTryExcept(pPlace) then
    Exit;
  Report(RULE_INDEX_RAW, pPlace, Format('%s: when nothing is selected in %s, ItemIndex is -1 and the user gets "List index out of bounds". Look at ItemIndex first.', [pList, Control.ObjName]));
end;

{ ---------- R&D ---------- }

{ The class in a declaration `Name: TClass` of the unit. }
function TInputFaults.TypeOfName(const pName: string): string;
begin
  var Match:= TRegEx.Match(FText, '\b' + pName + '\b(?:\s*,\s*\w+)*\s*:\s*(T\w+)', [roIgnoreCase]);
  Result:= if Match.Success then Match.Groups[1].Value else '';
end;

procedure TInputFaults.CheckCaption(const pAssign: TTSNode);
const
  FILE_TEXT = '\bExtractFile(?:Name|Path|Dir)\s*\(|\bExpandFileName\s*\(|\bMinimizeName\s*\(|(?<!'')\b\w*FileName\b(?!\s*\()';
  DATA_TEXT = '\b(?:FieldByName|FindField|FieldValues)\s*[(\[]\s*''[^'']*(?:NAME|TITLE|DESCR|COMPANY|CUSTOMER|SUBJECT|ADDRESS|CAPTION)[^'']*''\s*[)\]]';
  ESCAPED = '&&|\bStringReplace\b|\bReplaceStr\b|\bReplaceText\b|\bEscape\w*\s*\(|\b\w*Amp(?:ersand)?\w*\s*\(|\bExeName\b|\bParamStr\s*\(\s*0|\bLoad(?:Res)?Str(?:ing)?\s*\(|\b\w*gettext\s*\(|\b_\s*\(';
  EATS: array[0..11] of string = ('TLabel', 'TButton', 'TBitBtn', 'TSpeedButton', 'TCheckBox', 'TRadioButton', 'TGroupBox', 'TRadioGroup', 'TMenuItem', 'TcxLabel', 'TcxButton', 'TStaticText');
begin
  var Target:= TRegEx.Match(FUnit.Text(pAssign.ChildByField(V210_F_LHS)), '^(?:Self\s*\.\s*)?(\w+)\s*\.\s*Caption$', [roIgnoreCase]);
  if not Target.Success then
    Exit;
  var Value:= FUnit.Text(pAssign.ChildByField(V210_F_RHS));
  var IsFile: Boolean:= TRegEx.IsMatch(Value, FILE_TEXT, [roIgnoreCase]);
  if not (IsFile or TRegEx.IsMatch(Value, DATA_TEXT, [roIgnoreCase])) or TRegEx.IsMatch(Value, ESCAPED, [roIgnoreCase]) then
    Exit;
  var Name:= Target.Groups[1].Value;
  var Control:= ControlOf(Name);
  var ClassName_:= if Control <> nil then Control.ClsName else TypeOfName(Name);
  if not MatchText(ClassName_, EATS) then
    Exit;
  if (Control <> nil) and (SameText(Control.Text('ShowAccelChar'), 'False') or SameText(Control.Text('Properties.ShowAccelChar'), 'False')) then
    Exit;
  if UnitHas('\b' + Name + '\s*\.\s*(?:Properties\s*\.\s*)?ShowAccelChar\s*:=') then
    Exit;
  Report(RULE_AMPERSAND, pAssign, Format('%s (%s) takes %s: an ampersand in it is not shown but underlines the next letter ("R&D" reads "RD"). %s', [Name, ClassName_,
    if IsFile then 'a file name' else 'a text from the database',
    if MatchText(ClassName_, ['TLabel', 'TStaticText']) then 'Set ShowAccelChar = False.' else 'Double it with StringReplace.']));
end;

{ ---------- 03/04/2027 ---------- }

function IsFixedOrder(const pFormat: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pFormat, DAY_MONTH, [roIgnoreCase]) and not TRegEx.IsMatch(pFormat, YEAR_FIRST, [roIgnoreCase]);
end;

procedure TInputFaults.CheckDate(const pCall: TTSNode);
begin
  if not SameText(FUnit.Text(V210Leaf(pCall)), 'FormatDateTime') then
    Exit;
  var Arguments:= V210Args(pCall);
  if (Length(Arguments) = 0) or not FUnit.Text(Arguments[0]).StartsWith('''') or not IsFixedOrder(FUnit.Text(Arguments[0])) then
    Exit;
  { where does it go? }
  var Target:= TRegEx.Create('\.\s*(?:Caption|Text|SimpleText|Hint)$|\bCells\s*\[|\bPanels\s*\[', [roIgnoreCase]);
  var Shows:= TRegEx.Create('^(?:ShowMessage\w*|MessageDlg\w*|.*\.\s*(?:MessageBox|TextOut|TextRect|(?:Items|Lines|SubItems)\s*\.\s*Add\w*))$', [roIgnoreCase]);
  var IsShown: Boolean:= False;
  var Up:= pCall.Parent;
  while not Up.IsNull and not IsShown and not MatchStr(Up.NodeType, ['block', V210_ROUTINE, V210_LAMBDA]) do
  begin
    if Up.NodeType = V210_ASSIGN then
      IsShown:= Target.IsMatch(FUnit.Text(Up.ChildByField(V210_F_LHS)))
    else if Up.NodeType = V210_CALL then
      IsShown:= Shows.IsMatch(FUnit.Text(Up.ChildByField(V210_F_ENTITY)));
    Up:= Up.Parent;
  end;
  if IsShown then
    Report(RULE_DATE_ORDER, pCall, Format('FormatDateTime(%s) shows day and month in a fixed order: in another country 03/04 is another day. Use DateToStr, or ''ddddd''.', [FUnit.Text(Arguments[0])]));
end;

procedure TInputFaults.CheckFormats;
const
  { a date format of a database or of a file, not of the screen }
  NOT_SHOWN = 'Settings|Connection|Session|Database|Import|Export|Batch';
begin
  var First: TVisualObject:= nil;
  var Line:= 0;
  var Count:= 0;
  var Format_:= '';
  var IsFormat:= TRegEx.Create('(?:^|\.)(?:DisplayFormat|EditFormat|DateFormat|Format)$', [roIgnoreCase]);
  var NotShown:= TRegEx.Create(NOT_SHOWN, [roIgnoreCase]);
  for var Obj in FForm.Objects do
    for var Prop in Obj.Props do
      if SameText(Prop.Path, FForm.Path) and IsFormat.IsMatch(Prop.Name) and IsFixedOrder(Prop.Text) and
        not NotShown.IsMatch(Obj.ClsName) then
      begin
        Inc(Count);
        if First <> nil then
          Continue;
        First:= Obj;
        Line:= Prop.Line;
        Format_:= Prop.Text;
      end;
  if First <> nil then
    FReport(RULE_DATE_ORDER, FForm.Path, Line, 1, Format('%s shows dates as %s%s: day and month stand in a fixed order, in another country 03/04 is another day.',
      [First.Key, Format_, if Count = 1 then '' else Format(' (%d formats of this kind in the form)', [Count])]));
end;

{ ---------- the run ---------- }

procedure TInputFaults.CheckRoutine(const pWants: TUiWanted);
begin
  var Conversions:= pWants(RULE_INPUT_RAW);
  var Indexes:= pWants(RULE_INDEX_RAW);
  var Dates:= pWants(RULE_DATE_ORDER);
  var Nodes:= TList<TTSNode>.Create;
  try
    V210Collect(FRoutine.Body, V210_CALL, Nodes);
    for var Call in Nodes do
    begin
      if Conversions then
        CheckConversion(Call);
      if Dates then
        CheckDate(Call);
      if Indexes and SameText(FUnit.Text(V210Leaf(Call)), 'Delete') and (Length(V210Args(Call)) = 1) then
        CheckIndex(Call, V210Args(Call)[0], FUnit.Text(Call));
    end;
    if Indexes then
    begin
      Nodes.Clear;
      V210Collect(FRoutine.Body, SUBSCRIPT, Nodes);
      for var Place in Nodes do
        if Length(V210Args(Place)) = 1 then
          CheckIndex(Place, V210Args(Place)[0], FUnit.Text(Place));
    end;
    if pWants(RULE_AMPERSAND) then
    begin
      Nodes.Clear;
      V210Collect(FRoutine.Body, V210_ASSIGN, Nodes);
      for var Assign in Nodes do
        CheckCaption(Assign);
    end;
  finally
    Nodes.Free;
  end;
end;

procedure TInputFaults.CheckForm(const pForm: TVisualForm; const pWants: TUiWanted);
begin
  if not (pWants(RULE_INPUT_RAW) or pWants(RULE_INDEX_RAW) or pWants(RULE_AMPERSAND) or pWants(RULE_DATE_ORDER)) then
    Exit;
  FForm:= pForm;
  if pWants(RULE_DATE_ORDER) then
    CheckFormats;
  FUnit:= LoadPas(ChangeFileExt(pForm.Path, UNIT_EXTENSION));
  if not FUnit.Ok then
    Exit;
  FText:= FCode.Index.TextOf(FUnit.Path).CodeOf(1, MaxInt);
  for var Routine in FUnit.Routines do
    if not Routine.Body.IsNull and SameText(Routine.OwnerClass, pForm.Root.ClsName) then
    begin
      FRoutine:= Routine;
      CheckRoutine(pWants);
    end;
end;

end.