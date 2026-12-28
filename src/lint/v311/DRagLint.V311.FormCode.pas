unit DRagLint.V311.FormCode;

{ drag-lint 2.11, rules from public UI guidelines: what the code of a project does with its forms. A form file alone does not say how a form is
  opened, nor what the code sets before the user sees it. When that is not certain, the answer is the one that keeps a rule silent. }

interface

uses
  System.Generics.Collections,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.Lint.DfmLoad,
  DRagLint.V270.Support,
  DRagLint.V300.VisualRun,
  DRagLint.Visual.Model;

type
  /// <summary>The code around the forms of one project.</summary>
  /// <remarks>Reads the index in Create and source files when they are asked for. Not thread-safe.</remarks>
  TFormCode = class
  strict private
    type
      { The units that take part in a form, and whether every ancestor of its class was found. }
      TFormUnits = record
        Paths: TArray<string>;
        ChainKnown: Boolean;
      end;
    var
      FRun: TVisualRun; { not owned }
      FIndex: TIndexReader;
      FChains: IDfmClassChains;
      FUnits: TDictionary<string, TFormUnits>;
      FWrites: TDictionary<string, string>;
      { By the name of a class or variable: the files that show it with ShowModal, or create it first, as `|file|file|`. In FModal also
        `|unit`: a call of ShowModal there without a name. }
      FModal: TDictionary<string, string>;
      FMain: TDictionary<string, string>;
      FForms: TDictionary<string, Integer>; { how many forms have the class name or the name }
      FUses: TDictionary<string, string>; { what the uses clauses of a file name, as `|..|..|` }
      FHandedOn: TDictionary<string, string>;
      FEscForAll: Boolean;
    procedure LoadWrites;
    procedure AddWrite(const pPath, pReceiver, pProp: string);
    procedure LoadModal;
    procedure LoadMain;
    procedure CountForms;
    class procedure AddFile(const pFiles: TDictionary<string, string>; const pName, pPath: string); static;
    function UsesUnit(const pPath, pUnit: string): Boolean;
    function IsMeant(const pFiles: TDictionary<string, string>; const pName: string; const pForm: TVisualForm): Boolean;
    procedure LoadEsc;
    function ChainsOf(const pForm: TVisualForm): TArray<TDfmClassChain>;
    function UnitsFor(const pForm: TVisualForm): TFormUnits;
    function HandedOnIn(const pUnit: string): string;
  public
    /// <summary>Reads what the index knows.</summary>
    /// <param name="pRun">The forms of the project; not owned, must live longer.</param>
    constructor Create(const pRun: TVisualRun);
    /// <summary>Frees the readers.</summary>
    destructor Destroy; override;
    /// <summary>The units that can change a form: its own, those of its ancestors and those of its frames.</summary>
    /// <param name="pForm">The form.</param>
    /// <returns>Full paths; a unit of the platform library is there for an ancestor that lives in it.</returns>
    function UnitsOf(const pForm: TVisualForm): TArray<string>;
    /// <summary>Was every ancestor of the form class found?</summary>
    /// <param name="pForm">The form.</param>
    /// <returns>False without an index of the platform library.</returns>
    function ChainKnown(const pForm: TVisualForm): Boolean;
    /// <summary>Does one of the units of a form match an expression? Comments and strings count too.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pExpression">The expression.</param>
    /// <returns>True for the first match.</returns>
    function Mentions(const pForm: TVisualForm; const pExpression: TRegEx): Boolean;
    /// <summary>Can code set one of these properties of a control?</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">An object of it.</param>
    /// <param name="pProps">Properties or methods in lower case.</param>
    /// <returns>True for a write to the control, and for a write of the property through a cast, an array of controls or a with statement
    /// in one of the units of the form.</returns>
    function Sets(const pForm: TVisualForm; const pObj: TVisualObject; const pProps: array of string): Boolean;
    /// <summary>The same for the control and everything it lies in, without the form.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">An object of it.</param>
    /// <param name="pProps">Properties or methods in lower case.</param>
    /// <returns>True for the first one that code can set.</returns>
    function SetsAround(const pForm: TVisualForm; const pObj: TVisualObject; const pProps: array of string): Boolean;
    /// <summary>Is the control handed to a routine, put into a list or named in a with statement? What happens there is not followed.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">An object of it.</param>
    /// <returns>True for a control named that way in one of the units of the form.</returns>
    function HandedOn(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
    /// <summary>Does the program open the form as a dialog the user has to close?</summary>
    /// <param name="pForm">The form.</param>
    /// <returns>True when a button of the form has a modal result, code calls ShowModal for it, or its units set ModalResult. False for the
    /// main form of a program, a frame and a data module.</returns>
    function IsModal(const pForm: TVisualForm): Boolean;
    /// <summary>Does the form take part in inheritance as an ancestor of another form?</summary>
    /// <param name="pForm">The form.</param>
    /// <returns>True: a heir can add what is missing here.</returns>
    function HasHeirs(const pForm: TVisualForm): Boolean;
    /// <summary>Has the form an ancestor form in the project and no control of its own that the caller looks for?</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pRoles">The roles the caller looks for.</param>
    /// <returns>True: a finding about the whole form belongs to the ancestor.</returns>
    function OnlyInherits(const pForm: TVisualForm; const pRoles: TArray<TVisualRole>): Boolean;
    /// <summary>Does the program look at the Esc key for all its windows (Application.OnMessage and similar)?</summary>
    property EscForAll: Boolean read FEscForAll;
    /// <summary>The index of the project.</summary>
    property Index: TIndexReader read FIndex;
    /// <summary>The forms of the project.</summary>
    property Run: TVisualRun read FRun;
  end;

/// <summary>Code or text that knows the Esc key.</summary>
/// <returns>The expression: VK_ESCAPE, #27, $1B, 'Esc', a name that starts with Esc, and the number 27.</returns>
function EscExpression: TRegEx;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  UNIT_EXTENSION = '.pas';
  SELF_NAME = 'self';
  NO_MODAL_RESULT: array[0..2] of string = ('', '0', 'mrNone');
  { TBitBtn.SetKind sets the ModalResult; the form file does not repeat it }
  KINDS_WITH_RESULT: array[0..7] of string = ('bkOK', 'bkCancel', 'bkYes', 'bkNo', 'bkAbort', 'bkRetry', 'bkIgnore', 'bkAll');
  { the VCL classes a form starts from; what they do is known }
  ROOTS: array[0..7] of string = ('TForm', 'TCustomForm', 'TFrame', 'TCustomFrame', 'TDataModule', 'TScrollingWinControl', 'TWinControl', 'TControl');
  LINES_BEFORE_CALL = 30;
  SQL_WRITES = 'SELECT f.path, r.receiver_text, LOWER(r.name_text) FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE COALESCE(r.receiver_text, '''') <> '''' AND (((r.kind = ''write'' OR r.access_mode = ''write'') AND LOWER(r.name_text) IN (''caption'', ' +
    '''hint'', ''action'', ''cancel'', ''default'', ''modalresult'', ''kind'', ''visible'', ''parent'', ''left'', ''top'', ''width'', ''height'', ''boundsrect'', ' +
    '''align'', ''focuscontrol'', ''texthint'', ''checked'', ''itemindex'', ''items'', ''shortcut'', ''font'', ''size'', ''style'', ''enabled'', ''datasource'', ''datafield'')) ' +
    'OR LOWER(r.name_text) IN (''show'', ''hide'', ''setbounds'', ''assign'', ''settextbuf''))';
  SQL_MODAL = 'SELECT f.path, COALESCE(r.receiver_text, ''''), r.start_line FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.kind IN (''call'', ''member-access'', ''read'') AND r.name_text = ''ShowModal'' COLLATE NOCASE';
  { the path of a used unit that is in the index, else its name }
  SQL_USED_UNITS = 'SELECT COALESCE(t.path, u.unit_name_norm) FROM unit_uses u JOIN files f ON f.id = u.file_id ' +
    'LEFT JOIN files t ON t.id = u.target_file_id WHERE LOWER(f.path) = :p0';
  SQL_PROGRAMS = 'SELECT path FROM files WHERE LOWER(path) LIKE ''%.dpr''';
  SQL_ESC_UNITS = 'SELECT DISTINCT f.path FROM refs r JOIN files f ON f.id = r.file_id WHERE LOWER(r.name_text) IN (''onmessage'', ''onshortcut'', ' +
    '''isshortcut'', ''setwindowshookex'', ''hookmainwindow'')';

var
  GEsc: TRegEx;

function EscExpression: TRegEx;
begin
  Result:= GEsc;
end;

constructor TFormCode.Create(const pRun: TVisualRun);
begin
  inherited Create;
  FRun:= pRun;
  FIndex:= TIndexReader.Create(pRun.Project.Store);
  FChains:= NewDfmClassChains(pRun.Project.Store, pRun.Project.LibStore, []);
  FUnits:= TDictionary<string, TFormUnits>.Create;
  FWrites:= TDictionary<string, string>.Create;
  FModal:= TDictionary<string, string>.Create;
  FMain:= TDictionary<string, string>.Create;
  FForms:= TDictionary<string, Integer>.Create;
  FUses:= TDictionary<string, string>.Create;
  FHandedOn:= TDictionary<string, string>.Create;
  if not FIndex.Ready then
    Exit;
  LoadWrites;
  LoadModal;
  LoadMain;
  LoadEsc;
  CountForms;
end;

destructor TFormCode.Destroy;
begin
  FHandedOn.Free;
  FUses.Free;
  FForms.Free;
  FMain.Free;
  FModal.Free;
  FWrites.Free;
  FUnits.Free;
  FIndex.Free;
  inherited;
end;

procedure TFormCode.LoadWrites;
begin
  var Query:= FIndex.Open(SQL_WRITES, []);
  try
    while not Query.Eof do
    begin
      AddWrite(LowerCase(Query.Fields[0].AsString), LowerCase(Query.Fields[1].AsString), Query.Fields[2].AsString);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ Kept as `unit|control`, and for a control behind the name of a form or variable (`Form2.Label1`) also as `|control`: any unit. }
procedure TFormCode.AddWrite(const pPath, pReceiver, pProp: string);
begin
  var Before:= '';
  for var Part in pReceiver.Split(['.']) do
  begin
    var Name:= Part.Trim;
    if (Name = SELF_NAME) or (Name = '') then
      Continue;
    var Places: TArray<string>:= [pPath];
    if Before <> '' then
      Places:= Places + [''];
    for var Place in Places do
    begin
      var Known:= '';
      FWrites.TryGetValue(Place + '|' + Name, Known);
      if not Known.Contains('|' + pProp + '|') then
        FWrites.AddOrSetValue(Place + '|' + Name, Known + '|' + pProp + '|');
    end;
    Before:= Name;
  end;
end;

{ Every class and variable that is named in the lines before a call of ShowModal, and the unit itself for a call without a receiver.
  if Dialog.ShowModal = mrOk is no call in the index but an access to a member. The class in the head of a routine is the one that
  asks, not the one that is shown, so only the text behind the head counts. }
procedure TFormCode.LoadModal;
const
  ROUTINE_HEAD = '\b(?:procedure|function|constructor|destructor)\s+\w[\w.]*';
  WITH_RECEIVER = '(\w*)[)\]\^]*\s*\.\s*ShowModal\b';
begin
  var Heads:= TRegEx.Create(ROUTINE_HEAD, [roIgnoreCase]);
  var Shown:= TRegEx.Create(WITH_RECEIVER, [roIgnoreCase]);
  var Query:= FIndex.Open(SQL_MODAL, []);
  try
    while not Query.Eof do
    begin
      var Path:= Query.Fields[0].AsString;
      var Receiver:= LowerCase(Query.Fields[1].AsString);
      var Line:= Query.Fields[2].AsInteger;
      var Source:= FIndex.TextOf(Path);
      var Written:= Shown.Match(Source.CodeOf(Line, Line));
      if (Receiver = '') and Written.Success then
        Receiver:= LowerCase(Written.Groups[1].Value);
      if (Receiver = SELF_NAME) or ((Receiver = '') and not Written.Success) then
        AddFile(FModal, '|' + LowerCase(Path), Path);
      if Receiver <> '' then
        AddFile(FModal, Receiver.Substring(Receiver.LastIndexOf('.') + 1), Path);
      var Before:= Source.CodeOf(Line - LINES_BEFORE_CALL, Line);
      var Found:= Heads.Matches(Before);
      if Found.Count > 0 then
        Before:= Before.Substring(Found[Found.Count - 1].Index + Found[Found.Count - 1].Length - 1);
      for var Word in WordsOf(Before) do
        if StartsText('T', Word) then
          AddFile(FModal, LowerCase(Word), Path);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ The first form a program creates is its main window. }
procedure TFormCode.LoadMain;
begin
  var Creates:= TRegEx.Create('\bApplication\s*\.\s*CreateForm\s*\(\s*([\w.]+)', [roIgnoreCase]);
  var Query:= FIndex.Open(SQL_PROGRAMS, []);
  try
    while not Query.Eof do
    begin
      var Path:= Query.Fields[0].AsString;
      var Match:= Creates.Match(FIndex.TextOf(Path).CodeOf(1, MaxInt));
      if Match.Success then
      begin
        var Name:= LowerCase(Match.Groups[1].Value);
        AddFile(FMain, Name.Substring(Name.LastIndexOf('.') + 1), Path);
      end;
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

class procedure TFormCode.AddFile(const pFiles: TDictionary<string, string>; const pName, pPath: string);
begin
  var Known:= '';
  if not pFiles.TryGetValue(pName, Known) then
    Known:= '|';
  if not Known.Contains('|' + LowerCase(pPath) + '|') then
    pFiles.AddOrSetValue(pName, Known + LowerCase(pPath) + '|');
end;

procedure TFormCode.CountForms;
begin
  for var Form in FRun.Tree.Forms do
    if Length(Form.Objects) > 0 then
      for var Name in [LowerCase(Form.Objects[0].ClassName), LowerCase(Form.Objects[0].Name)] do
      begin
        var Count:= 0;
        FForms.TryGetValue(Name, Count);
        FForms.AddOrSetValue(Name, Count + 1);
      end;
end;

{ Does a file name a unit in its uses clause? The index knows the file of the used unit, or only its name. }
function TFormCode.UsesUnit(const pPath, pUnit: string): Boolean;
begin
  var Used:= '';
  if not FUses.TryGetValue(pPath, Used) then
  begin
    var Names: TArray<string>:= nil;
    var Query:= FIndex.Open(SQL_USED_UNITS, [pPath]);
    try
      while not Query.Eof do
      begin
        Names:= Names + [LowerCase(Query.Fields[0].AsString)];
        Query.Next;
      end;
    finally
      Query.Free;
    end;
    Used:= '|' + string.Join('|', Names) + '|';
    FUses.Add(pPath, Used);
  end;
  var Name:= ChangeFileExt(ExtractFileName(pUnit), '');
  Result:= Used.Contains('|' + pUnit + '|') or Used.Contains('|' + Name.Substring(Name.LastIndexOf('.') + 1) + '|');
end;

{ Is this form the one the files mean by the name? With several forms of the name (TForm1) only a file that uses the unit of this one, or
  that unit itself, can mean it. }
function TFormCode.IsMeant(const pFiles: TDictionary<string, string>; const pName: string; const pForm: TVisualForm): Boolean;
begin
  var Files:= '';
  Result:= pFiles.TryGetValue(pName, Files);
  var Count:= 0;
  if not Result or not FForms.TryGetValue(pName, Count) or (Count < 2) then
    Exit;
  var FormUnit:= LowerCase(ChangeFileExt(pForm.Path, UNIT_EXTENSION).Replace('/', '\'));
  for var Path in Files.Split(['|'], TStringSplitOptions.ExcludeEmpty) do
    if (Path = FormUnit) or UsesUnit(Path, FormUnit) then
      Exit;
  Result:= False;
end;

procedure TFormCode.LoadEsc;
begin
  var Query:= FIndex.Open(SQL_ESC_UNITS, []);
  try
    while not Query.Eof and not FEscForAll do
    begin
      FEscForAll:= GEsc.IsMatch(FIndex.TextOf(Query.Fields[0].AsString).RawOf(1, MaxInt));
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ The class of a form stands in the unit beside the form file; a class of the same name in a used unit is another form. }
function TFormCode.ChainsOf(const pForm: TVisualForm): TArray<TDfmClassChain>;
begin
  Result:= FChains.ChainsOf(pForm.Root.ClsName, pForm.Path);
  for var Chain in Result do
    if SameText(Chain.Files[0].Replace('/', '\'), ChangeFileExt(pForm.Path, UNIT_EXTENSION).Replace('/', '\')) then
      Exit(TArray<TDfmClassChain>.Create(Chain));
end;

function TFormCode.UnitsFor(const pForm: TVisualForm): TFormUnits;

  procedure AddPath(const pPath: string);
  begin
    if (pPath <> '') and not MatchText(pPath, Result.Paths) then
      Result.Paths:= Result.Paths + [pPath];
  end;

begin
  if FUnits.TryGetValue(LowerCase(pForm.Path), Result) then
    Exit;
  Result:= Default(TFormUnits);
  AddPath(ChangeFileExt(pForm.Path, UNIT_EXTENSION));
  for var Obj in pForm.Objects do
    for var Prop in Obj.Props do
      if not SameText(Prop.Path, pForm.Path) then
        AddPath(ChangeFileExt(Prop.Path, UNIT_EXTENSION));
  var Chains:= ChainsOf(pForm);
  Result.ChainKnown:= Length(Chains) > 0;
  for var Chain in Chains do
  begin
    Result.ChainKnown:= Result.ChainKnown and Chain.Known;
    for var I:= 0 to High(Chain.Names) do
    begin
      if MatchText(Chain.Names[I], ROOTS) then
        Break;
      AddPath(Chain.Files[I]);
    end;
  end;
  FUnits.Add(LowerCase(pForm.Path), Result);
end;

function TFormCode.UnitsOf(const pForm: TVisualForm): TArray<string>;
begin
  Result:= UnitsFor(pForm).Paths;
end;

function TFormCode.ChainKnown(const pForm: TVisualForm): Boolean;
begin
  Result:= UnitsFor(pForm).ChainKnown;
end;

function TFormCode.Mentions(const pForm: TVisualForm; const pExpression: TRegEx): Boolean;
begin
  Result:= False;
  for var Path in UnitsOf(pForm) do
    if pExpression.IsMatch(FIndex.TextOf(Path).RawOf(1, MaxInt)) then
      Exit(True);
end;

{ The names a unit hands on, as `|name|name|`, and behind `:` the properties it sets through a cast, an index or a with statement. }
function TFormCode.HandedOnIn(const pUnit: string): string;
const
  HANDED = '\bwith\b([^;]*?)\bdo\b|(?<=[(,\[])\s*([A-Za-z_]\w*)\s*(?=[),\]])(?!\)?\s*:)';
  THROUGH = '[)\]]\s*\.\s*(\w+)\s*:=|(?:^|;|\bbegin\b|\bthen\b|\bdo\b|\belse\b)\s*(\w+)\s*:=';
begin
  if FHandedOn.TryGetValue(LowerCase(pUnit), Result) then
    Exit;
  Result:= '|';
  var Code:= FIndex.TextOf(pUnit).CodeOf(1, MaxInt);
  var HasWith:= False;
  for var Match in TRegEx.Matches(Code, HANDED, [roIgnoreCase]) do
    if Match.Groups.Count > 2 then
      Result:= Result + LowerCase(Match.Groups[2].Value) + '|'  // dl:ok concat-in-loop@ee48 -- REVIEWED 2026-12-27 UIRULES311: Delphi strings grow in place; one text per unit
    else
    begin
      HasWith:= True;
      for var Word in WordsOf(Match.Groups[1].Value) do
        Result:= Result + LowerCase(Word) + '|';  // dl:ok concat-in-loop@0941 -- REVIEWED 2026-12-27 UIRULES311: Delphi strings grow in place; one text per unit
    end;
  for var Match in TRegEx.Matches(Code, THROUGH, [roIgnoreCase]) do
    if Match.Groups.Count = 2 then
      Result:= Result + ':' + LowerCase(Match.Groups[1].Value) + '|'  // dl:ok concat-in-loop@1ca3 -- REVIEWED 2026-12-27 UIRULES311: Delphi strings grow in place; one text per unit
    else if HasWith then
      Result:= Result + ':with ' + LowerCase(Match.Groups[2].Value) + '|';  // dl:ok concat-in-loop@e5f4 -- REVIEWED 2026-12-27 UIRULES311: Delphi strings grow in place; one text per unit
  FHandedOn.Add(LowerCase(pUnit), Result);
end;

function TFormCode.HandedOn(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
begin
  Result:= False;
  if pObj.ObjName <> '' then
    for var Path in UnitsOf(pForm) do
      if HandedOnIn(Path).Contains('|' + LowerCase(pObj.ObjName) + '|') then
        Exit(True);
end;

function TFormCode.Sets(const pForm: TVisualForm; const pObj: TVisualObject; const pProps: array of string): Boolean;
begin
  Result:= False;
  var Names: TArray<string>:= ['|' + LowerCase(pObj.ObjName)];
  for var Path in UnitsOf(pForm) do
  begin
    Names:= Names + [LowerCase(Path) + '|' + LowerCase(pObj.ObjName)];
    var Handed:= HandedOnIn(Path);
    var InWith:= Handed.Contains('|' + LowerCase(pObj.ObjName) + '|');
    for var Prop in pProps do
      if Handed.Contains('|:' + Prop + '|') or (InWith and Handed.Contains('|:with ' + Prop + '|')) then
        Exit(True);
  end;
  if pObj.ObjName = '' then
    Exit;
  for var Name in Names do
  begin
    var Known: string;
    if FWrites.TryGetValue(Name, Known) then
      for var Prop in pProps do
        if Known.Contains('|' + Prop + '|') then
          Exit(True);
  end;
end;

function TFormCode.SetsAround(const pForm: TVisualForm; const pObj: TVisualObject; const pProps: array of string): Boolean;
begin
  Result:= False;
  var Up:= pObj;
  while (Up <> nil) and (Up.Parent <> nil) do
  begin
    if Sets(pForm, Up, pProps) then
      Exit(True);
    Up:= Up.Parent;
  end;
end;

function TFormCode.IsModal(const pForm: TVisualForm): Boolean;
const
  SETS_RESULT = '(?<![.\w])(?:Self\s*\.\s*)?ModalResult\s*:=';
begin
  var Name:= LowerCase(pForm.Root.ClsName);
  if (pForm.RootKind <> rkForm) or IsMeant(FMain, Name, pForm) then
    Exit(False);
  for var Obj in pForm.Objects do
    if (Obj.Facts.Role <> vrForm) and (not MatchText(Obj.Text('ModalResult'), NO_MODAL_RESULT) or MatchText(Obj.Text('Kind'), KINDS_WITH_RESULT)) then
      Exit(True);
  Result:= IsMeant(FModal, Name, pForm) or IsMeant(FModal, LowerCase(pForm.Root.ObjName), pForm);
  if Result then
    Exit;
  var Sets:= TRegEx.Create(SETS_RESULT, [roIgnoreCase]);
  for var Path in UnitsOf(pForm) do
    if FModal.ContainsKey('|' + LowerCase(Path)) or Sets.IsMatch(FIndex.TextOf(Path).CodeOf(1, MaxInt)) then
      Exit(True);
end;

function TFormCode.HasHeirs(const pForm: TVisualForm): Boolean;
begin
  var Source:= FRun.Tree.FormOf(pForm.Path);
  Result:= (Source <> nil) and (Length(FRun.Tree.HeirsOf(Source, '')) > 0);
end;

function TFormCode.OnlyInherits(const pForm: TVisualForm; const pRoles: TArray<TVisualRole>): Boolean;
begin
  var Source:= FRun.Tree.FormOf(pForm.Path);
  if (Source = nil) or (Length(Source.Sources) = 0) or (Source.Sources[0] = nil) then
    Exit(False);
  for var Obj in pForm.Objects do
    if (Obj.Kind = 'object') and SameText(Obj.Path, pForm.Path) then
      for var Role in pRoles do
        if Obj.Facts.Role = Role then
          Exit(False);
  Result:= True;
end;

initialization
  GEsc:= TRegEx.Create('\bVK_ESCAPE\b|\$0*1B\b|#27\b|\b27\b|(?<![A-Za-z])esc(?:ape)?(?![a-z])|\bCM_DIALOGKEY\b', [roIgnoreCase, roCompiled]);

end.
