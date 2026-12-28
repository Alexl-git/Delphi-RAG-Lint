unit DRagLint.V312.TypedText;

{ drag-lint 2.12, lane SQL312: does an expression give the text a user has typed into a control or an input box?
    Edit1.Text, Trim(Edit1.Text), InputBox(..), a local variable that got it, a field or variable of the unit another routine fills
    with it, a parameter that a routine of the unit hands it to.
  The class and the style of the control come from the form file. SILENT for a control that lets nobody type, for one whose class is not
  known, for text that was converted to a number or had its quotes doubled, and for a control whose OnKeyPress lets few characters in. }

interface

uses
  System.Generics.Collections,
  TreeSitter,
  DRagLint.V151.Api,
  DRagLint.V151.DFMA.Support;

type
  /// <summary>Where a typed text comes from.</summary>
  TTypedOrigin = record
    /// <summary>`Edit1.Text`, or `InputBox`; '' = no typed text.</summary>
    Source: string;
    /// <summary>For a value that took a detour: `FTag, filled in FillField`.</summary>
    Via: string;
  end;

  /// <summary>Answers for one unit and its form file.</summary>
  /// <remarks>Reads the form file when the first control is asked for. Not thread-safe.</remarks>
  TTypedText = class
  strict private
    var
      FCtx: TV151FileCtx;
      FUnit: TPasUnit;
      FForm: TDfmDoc;
      FFormRead: Boolean;
      FAssigns: TObjectDictionary<Cardinal, TList<TTSNode>>; { per routine body, in source order }
      FCalls: TObjectDictionary<Cardinal, TList<TTSNode>>;
    function NodesOf(const pKeep: TObjectDictionary<Cardinal, TList<TTSNode>>; const pRoutine: TPasRoutine; const pType: string): TList<TTSNode>;
    function Squeezed(const pNode: TTSNode): string;
    function IsClassTyped(const pClass: string; const pUnit: TPasUnit): Boolean;
    function LetsType(const pForm: TDfmDoc; const pName, pClass: string; const pUnit: TPasUnit): Boolean;
    function KeysAreFiltered(const pHandler: string): Boolean;
    function IsChecked(const pRoutine: TPasRoutine; const pText: string): Boolean;
    function OfControl(const pText: string; const pRoutine: TPasRoutine): string;
    function OfOtherForm(const pVariable, pControl: string): Boolean;
    function OfLocal(const pName: string; const pRoutine: TPasRoutine; const pAt: TTSNode; pDepth: Integer): TTypedOrigin;
    function OfField(const pName: string; const pRoutine: TPasRoutine; pDepth: Integer): TTypedOrigin;
    function OfParameter(const pName: string; pIndex: Integer; const pRoutine: TPasRoutine; pDepth: Integer): TTypedOrigin;
  public
    /// <summary>Makes the reader.</summary>
    /// <param name="pCtx">The file that is checked.</param>
    /// <param name="pUnit">Its parsed unit.</param>
    constructor Create(const pCtx: TV151FileCtx; const pUnit: TPasUnit);
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>Is the expression a typed text?</summary>
    /// <param name="pNode">The expression.</param>
    /// <param name="pRoutine">The routine it stands in.</param>
    /// <param name="pDepth">How many steps were taken already; 0 for the first question.</param>
    /// <returns>Source is '' when it is none or when that is not certain.</returns>
    function OriginOf(const pNode: TTSNode; const pRoutine: TPasRoutine; pDepth: Integer = 0): TTypedOrigin;
    /// <summary>The class of a component or variable as the form file or the unit declares it.</summary>
    /// <param name="pName">Its name.</param>
    /// <param name="pRoutine">The routine that names it.</param>
    /// <returns>'' when it is not known.</returns>
    function ClassOf(const pName: string; const pRoutine: TPasRoutine): string;
    /// <summary>The assignments of a routine in source order.</summary>
    /// <param name="pRoutine">The routine.</param>
    /// <returns>Owned by the reader.</returns>
    function Assigns(const pRoutine: TPasRoutine): TList<TTSNode>;
    /// <summary>The calls of a routine in source order.</summary>
    /// <param name="pRoutine">The routine.</param>
    /// <returns>Owned by the reader.</returns>
    function Calls(const pRoutine: TPasRoutine): TList<TTSNode>;
    /// <summary>Is the name a parameter or a local variable?</summary>
    /// <param name="pName">The name.</param>
    /// <param name="pRoutine">The routine.</param>
    /// <returns>True also for Result.</returns>
    function IsLocal(const pName: string; const pRoutine: TPasRoutine): Boolean;
  end;

/// <summary>The parameters of a routine in order.</summary>
/// <param name="pUnit">The unit.</param>
/// <param name="pRoutine">The routine.</param>
/// <returns>Lower-case names; nil when there are none.</returns>
function ParameterNames(const pUnit: TPasUnit; const pRoutine: TPasRoutine): TArray<string>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  DRagLint.V210.Ast;

const
  MAX_STEPS = 2;
  INPUT_BOX = 'InputBox';
  INPUT_QUERY = 'InputQuery';
  { classes that let the user type any text; an own class is asked for its ancestors }
  TYPED: array[0..41] of string = ('TEdit', 'TLabeledEdit', 'TButtonedEdit', 'TMaskEdit', 'TMemo', 'TRichEdit', 'TComboBox', 'TComboBoxEx',
    'TcxTextEdit', 'TcxMaskEdit', 'TcxMemo', 'TcxButtonEdit', 'TcxComboBox', 'TcxMRUEdit', 'TcxHyperLinkEdit', 'TcxLookupComboBox', 'TcxExtLookupComboBox',
    'TdxEdit', 'TdxMaskEdit', 'TdxMemo', 'TdxButtonEdit', 'TdxPickEdit', 'TdxMRUEdit', 'TdxHyperLinkEdit',
    'TJvEdit', 'TJvComboEdit', 'TJvComboBox', 'TJvMemo', 'TJvMaskEdit', 'TComboEdit', 'TRxComboEdit', 'TRzEdit', 'TRzButtonEdit', 'TRzMemo', 'TRzComboBox',
    'TOvcEdit', 'TO32FlexEdit', 'TAdvEdit', 'TFlatEdit', 'TFlatMemo', 'TUniEdit', 'TIWEdit');
  ANCESTORS: array[0..6] of string = ('tcustomedit', 'tcustommemo', 'tcustomcombobox', 'tcustommaskedit', 'tcxcustomtextedit', 'tcxcustommaskedit', 'tdxinplacetextedit');
  { an heir of an edit control for numbers, dates or a list of values }
  NOT_FREE = 'DB|Num|Int|Float|Real|Curr|Date|Time|Spin|Calc|Lookup|Check|Image|Color|Font|HotKey|Shortcut|Dir|Drive';
  FIXED_STYLES: array[0..2] of string = ('csDropDownList', 'csOwnerDrawFixed', 'csOwnerDrawVariable');
  FIXED_LISTS: array[0..1] of string = ('lsFixedList', 'lsEditFixedList');
  { they hand on the text they get }
  HANDS_ON: array[0..18] of string = ('Trim', 'TrimLeft', 'TrimRight', 'UpperCase', 'LowerCase', 'AnsiUpperCase', 'AnsiLowerCase', 'UpCase', 'Copy', 'LeftStr', 'RightStr',
    'MidStr', 'StringReplace', 'String', 'AnsiString', 'WideString', 'PChar', 'PAnsiChar', 'ReplaceStr');
  METHODS_ON: array[0..7] of string = ('Trim', 'TrimLeft', 'TrimRight', 'ToUpper', 'ToLower', 'ToString', 'Substring', 'Replace');
  QUOTE_LITERAL = '(?:''''''''|#39|''"''|QuotedStr|Chr\s*\(\s*39)';
  TEXT_OF_CONTROL = '^(?:self\.)?(?:(\w+)\.)?(\w+)\.(?:text|edittext|editingtext|editingvalue|editvalue|seltext|lines\.text)$';

function ParameterNames(const pUnit: TPasUnit; const pRoutine: TPasRoutine): TArray<string>;
begin
  Result:= nil;
  if pRoutine.Body.IsNull or pRoutine.Body.Parent.IsNull then
    Exit;
  var Head:= pRoutine.Body.Parent.ChildByField('header');
  var Text:= if Head.IsNull then pUnit.Text(pRoutine.Body.Parent) else pUnit.Text(Head);
  var List:= TRegEx.Match(Text, '^[^(;:]*\(([^)]*)\)');
  if not List.Success then
    Exit;
  for var Group in List.Groups[1].Value.Split([';']) do
    for var Name in Group.Split([':'])[0].Split([',']) do
      Result:= Result + [LowerCase(TRegEx.Replace(Name, '^\s*(?:(?:const|var|out|in)\s+)?(\w+)\s*$', '$1', [roIgnoreCase]))];
end;

constructor TTypedText.Create(const pCtx: TV151FileCtx; const pUnit: TPasUnit);
begin
  inherited Create;
  FCtx:= pCtx;
  FUnit:= pUnit;
  FAssigns:= TObjectDictionary<Cardinal, TList<TTSNode>>.Create([doOwnsValues]);
  FCalls:= TObjectDictionary<Cardinal, TList<TTSNode>>.Create([doOwnsValues]);
end;

destructor TTypedText.Destroy;
begin
  FCalls.Free;
  FAssigns.Free;
  inherited;
end;

function TTypedText.NodesOf(const pKeep: TObjectDictionary<Cardinal, TList<TTSNode>>; const pRoutine: TPasRoutine; const pType: string): TList<TTSNode>;
begin
  if pKeep.TryGetValue(pRoutine.Body.StartByte, Result) then
    Exit;
  Result:= TList<TTSNode>.Create;
  pKeep.Add(pRoutine.Body.StartByte, Result);
  V210Collect(pRoutine.Body, pType, Result);
end;

function TTypedText.Assigns(const pRoutine: TPasRoutine): TList<TTSNode>;
begin
  Result:= NodesOf(FAssigns, pRoutine, V210_ASSIGN);
end;

function TTypedText.Calls(const pRoutine: TPasRoutine): TList<TTSNode>;
begin
  Result:= NodesOf(FCalls, pRoutine, V210_CALL);
end;

function TTypedText.IsLocal(const pName: string; const pRoutine: TPasRoutine): Boolean;
begin
  Result:= SameText(pName, 'Result') or pRoutine.HasLocal(pName);
end;

function TTypedText.Squeezed(const pNode: TTSNode): string;
begin
  Result:= LowerCase(TRegEx.Replace(FUnit.Text(pNode), '\s+', ''));
end;

{ ---------- the control ---------- }

function TTypedText.IsClassTyped(const pClass: string; const pUnit: TPasUnit): Boolean;
begin
  if MatchText(pClass, TYPED) then
    Exit(True);
  if (pClass = '') or TRegEx.IsMatch(pClass, NOT_FREE, [roIgnoreCase]) then
    Exit(False);
  Result:= False;
  var IsWhole, IsForeign: Boolean;
  for var Ancestor in ClassChain(pClass, pUnit, FCtx.Store, FCtx.LibStore, IsWhole, IsForeign) do
  begin
    if TRegEx.IsMatch(Ancestor, NOT_FREE, [roIgnoreCase]) then
      Exit(False);
    if MatchStr(Ancestor, ANCESTORS) or MatchText(Ancestor, TYPED) then
      Exit(True);
  end;
end;

{ The handler looks at the characters: a set of them, or the quote itself. }
function TTypedText.KeysAreFiltered(const pHandler: string): Boolean;
begin
  Result:= False;
  if pHandler = '' then
    Exit;
  for var Routine in FUnit.Routines do
    if SameText(Routine.Name, pHandler) and not Routine.Body.IsNull then
      Exit(TRegEx.IsMatch(FUnit.Text(Routine.Body), '\[\s*''|' + QUOTE_LITERAL + '|\bCharInSet\b', [roIgnoreCase]));
end;

function TTypedText.LetsType(const pForm: TDfmDoc; const pName, pClass: string; const pUnit: TPasUnit): Boolean;
  { one property of the control in the form file }
  function PropOf(const pProp: string): string;
  begin
    Result:= '';
    var At:= pForm.IndexOfName(pName);
    if At >= 0 then
      for var Prop in pForm.Nodes[At].Props do
        if SameText(Prop.Name, pProp) then
          Exit(Prop.Value);
  end;
begin
  Result:= False;
  if not IsClassTyped(pClass, pUnit) then
    Exit;
  for var Prop in ['ReadOnly', 'Properties.ReadOnly', 'NumbersOnly'] do
    if SameText(PropOf(Prop), 'True') then
      Exit;
  if SameText(PropOf('Enabled'), 'False') or (PropOf('EditMask') <> '') or (PropOf('Properties.EditMask') <> '') then
    Exit;
  var Style:= PropOf('Style');
  if MatchText(Style, FIXED_STYLES) then
    Exit;
  var List:= PropOf('Properties.DropDownListStyle');
  if List = '' then
    List:= PropOf('DropDownListStyle');
  if MatchText(List, FIXED_LISTS) or (ContainsText(pClass, 'Lookup') and not SameText(List, 'lsEditList')) then
    Exit;
  Result:= not KeysAreFiltered(PropOf('OnKeyPress'));
end;

function TTypedText.ClassOf(const pName: string; const pRoutine: TPasRoutine): string;
begin
  if not FFormRead then
  begin
    FFormRead:= True;
    if FCtx.DfmPath <> '' then
      FForm:= LoadDfm(FCtx.DfmPath);
  end;
  if IsLocal(pName, pRoutine) then
  begin
    { the first declaration with that name in the routine }
    var Declared:= TRegEx.Match(FUnit.Text(pRoutine.Body.Parent), '\b' + pName + '\s*(?:,[\w\s,]*)?:\s*([\w.]+)', [roIgnoreCase]);
    Exit(if Declared.Success then LastSegment(Declared.Groups[1].Value) else '');
  end;
  var At:= FForm.IndexOfName(pName);
  if At >= 0 then
    Exit(LastSegment(FForm.Nodes[At].CompClass));
  Result:= '';
  At:= FUnit.ClassIndex(pRoutine.OwnerClass);
  if At >= 0 then
  begin
    var Field:= FUnit.Classes[At].FieldIndex(pName);
    { a published field of a form without its line in the form file: an inherited form, or a form file that cannot be read }
    if Field >= 0 then
      Exit(FUnit.Classes[At].Fields[Field].TypeName);
  end;
  At:= FUnit.VarIndex(pName);
  if At >= 0 then
    Result:= FUnit.Vars[At].TypeName;
end;

{ `Form2.Edit1.Text`: the form file beside the unit that declares Form2 }
function TTypedText.OfOtherForm(const pVariable, pControl: string): Boolean;
begin
  Result:= False;
  for var Name in FUnit.IntfUses + FUnit.ImplUses do
  begin
    var Path:= FindUnitFile(Name, FUnit.Path, FCtx.Store);
    if (Path = '') or not TFile.Exists(TPath.ChangeExtension(Path, '.dfm')) then
      Continue;
    var Other:= LoadPasSummary(Path);
    if not Other.Ok or (Other.VarIndex(pVariable) < 0) then
      Continue;
    var Form:= LoadDfm(TPath.ChangeExtension(Path, '.dfm'));
    var At:= Form.IndexOfName(pControl);
    Exit((At >= 0) and LetsType(Form, pControl, LastSegment(Form.Nodes[At].CompClass), Other));
  end;
end;

{ `Edit1.Text` when Edit1 is a control the user can type into; '' for everything else. }
function TTypedText.OfControl(const pText: string; const pRoutine: TPasRoutine): string;
begin
  Result:= '';
  var Match:= TRegEx.Match(LowerCase(TRegEx.Replace(pText, '\s+', '')), TEXT_OF_CONTROL);
  if not Match.Success then
    Exit;
  var Control:= Match.Groups[2].Value;
  if Match.Groups[1].Length > 0 then
  begin
    var Variable:= Match.Groups[1].Value;
    if not IsLocal(Variable, pRoutine) and OfOtherForm(Variable, Control) then
      Result:= pText;
    Exit;
  end;
  if IsLocal(Control, pRoutine) then
    Exit;
  var Class_:= ClassOf(Control, pRoutine);
  { a control that is no part of the form file is made in code: nobody knows what it lets in }
  if (FForm.IndexOfName(Control) < 0) and not FForm.IsEmpty then
    Exit;
  if FForm.IsEmpty and (MatchText(Class_, ['TComboBox', 'TcxComboBox']) or (FUnit.ClassIndex(pRoutine.OwnerClass) < 0)) then
    Exit;
  if LetsType(FForm, Control, Class_, FUnit) and not IsChecked(pRoutine, Control) then
    Result:= pText;
end;

{ The routine converts the text to a number or a date, or asks for a quote in it. }
function TTypedText.IsChecked(const pRoutine: TPasRoutine; const pText: string): Boolean;
begin
  var Name:= '\s*\(\s*(?:Trim\s*\(\s*)?(?:Self\s*\.\s*)?' + pText + '\s*\.\s*(?:Text|EditText|EditValue)\b';
  Result:= TRegEx.IsMatch(FUnit.Text(pRoutine.Body), '\b(?:Try)?StrTo\w+' + Name + '|\bVal' + Name + '|\bPos\s*\(\s*' + QUOTE_LITERAL + '\s*,\s*(?:Self\s*\.\s*)?' + pText +
    '\s*\.|\b(?:StringReplace|ReplaceStr)' + Name + '\s*,\s*' + QUOTE_LITERAL, [roIgnoreCase]);
end;

{ ---------- the detours ---------- }

{ The statement list the assignment stands in holds the place of use too: it runs before in any case. }
function RunsBefore(const pAssign, pAt: TTSNode): Boolean;
begin
  var Around:= pAssign.Parent;
  while not Around.IsNull and MatchStr(Around.NodeType, [V210_STATEMENT, 'assignment', 'varAssignDef']) do
    Around:= Around.Parent;
  Result:= not Around.IsNull and MatchStr(Around.NodeType, ['block', 'statements', 'statementsTr']) and (Around.StartByte <= pAt.StartByte) and (Around.EndByte >= pAt.EndByte);
end;

function TTypedText.OfLocal(const pName: string; const pRoutine: TPasRoutine; const pAt: TTSNode; pDepth: Integer): TTypedOrigin;
begin
  Result:= Default(TTypedOrigin);
  var Asked:= Cardinal(0); { where InputQuery fills the variable }
  for var Call in Calls(pRoutine) do
  begin
    if Call.StartByte >= pAt.StartByte then
      Break;
    var Arguments:= V210Args(Call);
    if SameText(FUnit.Text(V210Leaf(Call)), INPUT_QUERY) and (Length(Arguments) = 3) and SameText(FUnit.Text(Arguments[2]), pName) then
    begin
      Result.Source:= INPUT_QUERY;
      Asked:= Call.StartByte;
    end;
  end;
  for var Assign in Assigns(pRoutine) do
  begin
    if Assign.EndByte >= pAt.StartByte then
      Break;
    if (Assign.StartByte < Asked) or not SameText(FUnit.Text(Assign.ChildByField(V210_F_LHS)), pName) then
      Continue;
    var Value:= Assign.ChildByField(V210_F_RHS);
    var Text:= FUnit.Text(Value);
    { S := QuotedStr(S), S := StringReplace(S, '''', '''''', ..) }
    if TRegEx.IsMatch(Text, QUOTE_LITERAL + '|\bStrTo\w+\s*\(', [roIgnoreCase]) then
    begin
      Result:= Default(TTypedOrigin);
      Continue;
    end;
    var Origin:= OriginOf(Value, pRoutine, pDepth + 1);
    if Origin.Source <> '' then
      Result:= Origin
    else if RunsBefore(Assign, pAt) and not TRegEx.IsMatch(Text, '\b' + pName + '\b', [roIgnoreCase]) then
      Result:= Default(TTypedOrigin);
  end;
end;

{ A field of the class or a variable of the unit that a routine fills with a typed text. }
function TTypedText.OfField(const pName: string; const pRoutine: TPasRoutine; pDepth: Integer): TTypedOrigin;
begin
  Result:= Default(TTypedOrigin);
  var IsField: Boolean:= False;
  var At:= FUnit.ClassIndex(pRoutine.OwnerClass);
  if At >= 0 then
    IsField:= FUnit.Classes[At].FieldIndex(pName) >= 0;
  if not IsField and (FUnit.VarIndex(pName) < 0) then
    Exit;
  for var Routine in FUnit.Routines do
  begin
    if Routine.Body.IsNull or Routine.HasLocal(pName) or (IsField and not SameText(Routine.OwnerClass, pRoutine.OwnerClass)) then
      Continue;
    for var Assign in Assigns(Routine) do
      if SameText(TRegEx.Replace(FUnit.Text(Assign.ChildByField(V210_F_LHS)), '^\s*Self\s*\.\s*', '', [roIgnoreCase]), pName) then
      begin
        Result:= OriginOf(Assign.ChildByField(V210_F_RHS), Routine, pDepth + 1);
        if Result.Source <> '' then
        begin
          Result.Via:= pName + ', filled in ' + Routine.Name;
          Exit;
        end;
      end;
  end;
end;

{ A routine of this unit hands a typed text to the parameter. }
function TTypedText.OfParameter(const pName: string; pIndex: Integer; const pRoutine: TPasRoutine; pDepth: Integer): TTypedOrigin;
begin
  Result:= Default(TTypedOrigin);
  { the routine changes its parameter }
  for var Assign in Assigns(pRoutine) do
    if SameText(FUnit.Text(Assign.ChildByField(V210_F_LHS)), pName) then
      Exit;
  for var Routine in FUnit.Routines do
    if not Routine.Body.IsNull then
      for var Call in Calls(Routine) do
      begin
        var Arguments:= V210Args(Call);
        if (pIndex > High(Arguments)) or not SameText(FUnit.Text(V210Leaf(Call)), pRoutine.Name) then
          Continue;
        Result:= OriginOf(Arguments[pIndex], Routine, pDepth + 1);
        if Result.Source <> '' then
        begin
          Result.Via:= pName + ', handed over in ' + Routine.Name;
          Exit;
        end;
      end;
end;

function TTypedText.OriginOf(const pNode: TTSNode; const pRoutine: TPasRoutine; pDepth: Integer): TTypedOrigin;
begin
  Result:= Default(TTypedOrigin);
  var Node:= V210Unwrap(pNode);
  if Node.IsNull or (pDepth > MAX_STEPS) then
    Exit;
  if Node.NodeType = V210_CALL then
  begin
    var Name:= FUnit.Text(V210Leaf(Node));
    var Arguments:= V210Args(Node);
    if SameText(Name, INPUT_BOX) then
    begin
      Result.Source:= INPUT_BOX;
      Exit;
    end;
    if (Length(Arguments) > 1) and MatchText(Name, ['StringReplace', 'ReplaceStr', 'Replace']) and TRegEx.IsMatch(FUnit.Text(Node), QUOTE_LITERAL, [roIgnoreCase]) then
      Exit;
    var Entity:= Node.ChildByField(V210_F_ENTITY);
    if (Entity.NodeType = V210_DOT) and MatchText(Name, METHODS_ON) then
      Exit(OriginOf(Entity.ChildByField(V210_F_LHS), pRoutine, pDepth));
    if (Length(Arguments) > 0) and MatchText(Name, HANDS_ON) then
      Exit(OriginOf(Arguments[0], pRoutine, pDepth));
    Exit;
  end;
  if Node.NodeType = V210_DOT then
  begin
    if MatchText(FUnit.Text(Node.ChildByField(V210_F_RHS)), METHODS_ON) then
      Exit(OriginOf(Node.ChildByField(V210_F_LHS), pRoutine, pDepth));
    if SameText(FUnit.Text(Node.ChildByField(V210_F_LHS)), 'Self') then
      Exit(OriginOf(Node.ChildByField(V210_F_RHS), pRoutine, pDepth));
    Result.Source:= OfControl(FUnit.Text(Node), pRoutine);
    Exit;
  end;
  if Node.NodeType <> V210_IDENT then
    Exit;
  var Name:= FUnit.Text(Node);
  if not IsLocal(Name, pRoutine) then
    Exit(OfField(Name, pRoutine, pDepth));
  var Index:= IndexText(Name, ParameterNames(FUnit, pRoutine));
  Result:= if Index >= 0 then OfParameter(Name, Index, pRoutine, pDepth) else OfLocal(Name, pRoutine, Node, pDepth);
end;

end.