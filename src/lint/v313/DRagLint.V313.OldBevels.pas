unit DRagLint.V313.OldBevels;

{ drag-lint 2.13: the raised and lowered 3D borders of old Windows on a form.

  WHAT COUNTS. TBevel, TdxBevel and TRzBevel; BevelInner / BevelOuter = bvRaised or bvLowered of a panel; BorderInner / BorderOuter other than
  fsNone of a Raize panel; BevelKind = bkTile or bkSoft of any other control, whose BevelInner and BevelOuter draw nothing while BevelKind is
  bkNone. Descendants of these classes count too.

  THE VALUE THAT IS NOT WRITTEN. A form file leaves out a property that has the default of its class: a TPanel without a BevelOuter line is
  raised. The default is read from the class, through its ancestors, in the index of the project or of the library.

  SILENT, because the border is not known:
    - the class or one of its ancestors is in no index, or the classes the name can mean disagree;
    - the constructor of the class gives the property another value than its `default` clause says;
    - the class paints itself without `inherited`;
    - an `inherited` or `inline` object: what its file does not write is said in the other form, and reported there;
    - code of the form sets the property while the program runs. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.V151.Api;

const
  /// <summary>Rule id: a control with the 3D border of old Windows.</summary>
  RULE_OLD_BEVEL = 'dfm-old-bevel';

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  TV313OldBevelRules = class
  public
    /// <summary>Declares the rule.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks every form file of the project.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index. Without LibStore the classes of the VCL are not known and give no finding.</param>
    /// <returns>One finding per control: at the line that sets the border, or at the control when the default of its class does.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.Core.DelphiName,
  DRagLint.Core.Encoding,
  DRagLint.Lint.DfmLoad,
  DRagLint.Report.FormSource,
  DRagLint.Storage.SQLite,
  DRagLint.V270.Support;

const
  HINT = 'hint';
  KIND_OBJECT = 'object';
  NO_PARENT = -1;
  CLASS_PANEL = 'TCustomPanel';
  LINE_CLASSES: array[0..2] of string = ('TBevel', 'TdxBevel', 'TRzBevel');
  { the shapes that draw nothing }
  EMPTY_SHAPES: array[0..1] of string = ('bsSpacer', 'dxbsNone');
  RAIZE_CLASSES: array[0..2] of string = ('TRzCustomPanel', 'TRzFlowPanel', 'TRzGridPanel');
  RAIZE_BORDERS: array[0..1] of string = ('BorderOuter', 'BorderInner');
  BEVELS: array[0..1] of string = ('BevelOuter', 'BevelInner');
  BEVELS_3D: array[0..1] of string = ('bvRaised', 'bvLowered');
  KINDS_3D: array[0..1] of string = ('bkTile', 'bkSoft');
  PROP_KIND = 'BevelKind';
  PROP_EDGES = 'BevelEdges';
  PROP_SHAPE = 'Shape';
  NO_EDGES = '[]';
  NO_BORDER = 'fsNone';
  NOT_KNOWN = '';
  SQL_FORMS = 'SELECT DISTINCT f.path FROM dfm_objects o JOIN files f ON f.id = o.file_id ORDER BY f.path';
  { from the heading of a routine to the next heading in the first column, or the end of the unit }
  BODY = '(?ims)^\s*%s\s+%s(?:<[^>]*>)?\.%s\b(.*?)(?=^(?:class\s+)?(?:constructor|destructor|procedure|function|operator)\b|^(?:initialization|finalization|end\.)|\z)';
  { routines for BodyAnswer: kind / name }
  BUILDERS = '(?:constructor|procedure)/(?:Create\w*|Loaded|AfterConstruction|CreateWnd)';
  PAINTER = 'procedure/Paint';
  MSG_LINE = '%s (%s) draws a 3D line of old Windows. Today a gap or a plain thin line parts two groups.';
  MSG_WRITTEN = '%s (%s) has the 3D border of old Windows: %s = %s. %s removes it.';
  MSG_DEFAULT = '%s (%s) has the 3D border of old Windows: the form does not set %s, and %s is the default of the class. %s removes it.';

type
  { One property as it is when the form has been loaded. }
  TSetting = record
    Name: string;
    Value: string; { NOT_KNOWN = nothing says what it is }
    Line, Col: Integer; { 0 = the form file does not write it }
  end;

  TIsBorder = reference to function(const pValue: string): Boolean;

  { An object of a form and its own property lines. }
  TFormObject = record
    Head: TDfmObjectRow;
    Rows: TArray<TDfmPropertyRow>;
    function Find(const pName: string; out pRow: TDfmPropertyRow): Boolean;
  end;

  TOldBevels = class
  strict private
    FCtx: TV151ProjectCtx;
    FChains: IDfmClassChains;
    FCode: TDictionary<string, string>;
    FAnswers: TDictionary<string, string>; { what one routine of one class says, see BodyAnswer }
    FFindings: TList<TLintFinding>;
    function CodeOf(const pPath: string): string;
    function BodyAnswer(const pFile, pClass, pRoutines, pPattern: string): string;
    function BuiltWith(const pChain: TDfmClassChain; const pProp: string): string;
    function PaintsItself(const pChain: TDfmClassChain; const pRoots: array of string): Boolean;
    function SettingOf(const pObj: TFormObject; const pChain: TDfmClassChain; const pName: string): TSetting;
    function FirstBorder(const pObj: TFormObject; const pChain: TDfmClassChain; const pNames: array of string; const pIs3D: TIsBorder): TSetting;
    function BorderIn(const pObj: TFormObject; const pChain: TDfmClassChain): TSetting;
    function KindIn(const pObj: TFormObject; const pChain: TDfmClassChain): TSetting;
    function IsSetInCode(const pForm, pObject, pProp: string): Boolean;
    procedure Add(const pForm: string; pLine, pCol: Integer; const pMessage: string);
    procedure CheckObject(const pForm: string; const pObj: TFormObject);
    procedure CheckForm(const pForm: string);
  public
    constructor Create(const pCtx: TV151ProjectCtx);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

function TFormObject.Find(const pName: string; out pRow: TDfmPropertyRow): Boolean;
begin
  for var Row in Rows do
    if SameText(Row.Name, pName) then
    begin
      pRow:= Row;
      Exit(True);
    end;
  Result:= False;
end;

{ Is one of pNames the class itself or an ancestor? }
function IsOneOf(const pChain: TDfmClassChain; const pNames: array of string): Boolean;
begin
  Result:= False;
  for var Name in pChain.Names do
    Result:= Result or MatchText(Name, pNames);
end;

function Is3DBevel(const pValue: string): Boolean;
begin
  Result:= MatchText(pValue, BEVELS_3D);
end;

function IsRaizeBorder(const pValue: string): Boolean;
begin
  Result:= (pValue <> NOT_KNOWN) and not SameText(pValue, NO_BORDER);
end;

{ ---------- classes ---------- }

constructor TOldBevels.Create(const pCtx: TV151ProjectCtx);
begin
  inherited Create;
  FCtx:= pCtx;
  FChains:= NewDfmClassChains(pCtx.Store, pCtx.LibStore, [], True);
  FCode:= TDictionary<string, string>.Create;
  FAnswers:= TDictionary<string, string>.Create;
  FFindings:= TList<TLintFinding>.Create;
end;

destructor TOldBevels.Destroy;
begin
  FFindings.Free;
  FAnswers.Free;
  FCode.Free;
  inherited;
end;

{ The code of a unit without comments and strings; '' when the file is gone. }
function TOldBevels.CodeOf(const pPath: string): string;
begin
  var Key:= LowerCase(pPath);
  if FCode.TryGetValue(Key, Result) then
    Exit;
  Result:= if FileExists(pPath) then BlankedCode(ReadSourceFileText(pPath)) else '';
  FCode.Add(Key, Result);
end;

{ The first group of pPattern in the first routine of the class that has it; '' when none has. pRoutines: the kind and the names, as in PAINTER. }
function TOldBevels.BodyAnswer(const pFile, pClass, pRoutines, pPattern: string): string;
begin
  var Key:= string.Join('|', [LowerCase(pFile), LowerCase(pClass), pRoutines, pPattern]);
  if FAnswers.TryGetValue(Key, Result) then
    Exit;
  Result:= '';
  var Parts:= pRoutines.Split(['/']);
  var Wanted:= TRegEx.Create(pPattern);
  for var Body in TRegEx.Matches(CodeOf(pFile), Format(BODY, [Parts[0], pClass, Parts[1]])) do
  begin
    var Found:= Wanted.Match(Body.Groups[1].Value);
    if Found.Success then
    begin
      Result:= Found.Groups[1].Value.Trim;
      Break;
    end;
  end;
  FAnswers.Add(Key, Result);
end;

{ What the nearest constructor of the chain gives a property; '' when none does. Loaded and AfterConstruction come later and count the same. }
function TOldBevels.BuiltWith(const pChain: TDfmClassChain; const pProp: string): string;
begin
  Result:= '';
  for var I:= 0 to High(pChain.Names) do
  begin
    Result:= BodyAnswer(pChain.Files[I], pChain.Names[I], BUILDERS, Format('(?i)(?<!\.)\bF?%s\s*:=\s*([^;]*)', [pProp]));
    if Result <> '' then
      Exit;
  end;
end;

{ Does a class between the control and the class that draws the border replace Paint without calling the inherited one? }
function TOldBevels.PaintsItself(const pChain: TDfmClassChain; const pRoots: array of string): Boolean;
begin
  Result:= False;
  for var I:= 0 to High(pChain.Names) do
  begin
    if MatchText(pChain.Names[I], pRoots) then
      Exit;
    if (BodyAnswer(pChain.Files[I], pChain.Names[I], PAINTER, '(?is)(\bbegin\b)') <> '') and
      (BodyAnswer(pChain.Files[I], pChain.Names[I], PAINTER, '(?i)\b(inherited)\b') = '') then
      Exit(True);
  end;
end;
{ ---------- the border of one object ---------- }

function TOldBevels.SettingOf(const pObj: TFormObject; const pChain: TDfmClassChain; const pName: string): TSetting;
begin
  Result:= Default(TSetting);
  Result.Name:= pName;
  var Row: TDfmPropertyRow;
  if pObj.Find(pName, Row) then
  begin
    Result.Value:= Row.ValueText.Trim;
    Result.Line:= Row.StartLine;
    Result.Col:= Row.StartCol;
    Exit;
  end;
  if not SameText(pObj.Head.ObjKind, KIND_OBJECT) then
    Exit;
  for var Prop in pChain.PublishedProps do
    if SameText(Prop.Path, pName) and not Prop.StoredElsewhere then
    begin
      var Built:= BuiltWith(pChain, pName);
      if (Built = '') or SameText(Copy(Built, LastDelimiter('.', Built) + 1), Prop.DefaultText) then
        Result.Value:= Prop.DefaultText;
      Exit;
    end;
end;

{ The first of the properties that draws a 3D border; Value = NOT_KNOWN when none does. A written one comes first. }
function TOldBevels.FirstBorder(const pObj: TFormObject; const pChain: TDfmClassChain; const pNames: array of string; const pIs3D: TIsBorder): TSetting;
begin
  Result:= Default(TSetting);
  for var Name in pNames do
  begin
    var One:= SettingOf(pObj, pChain, Name);
    if pIs3D(One.Value) and ((Result.Value = NOT_KNOWN) or ((Result.Line = 0) and (One.Line > 0))) then
      Result:= One;
  end;
end;

{ BevelKind draws the edges that BevelInner and BevelOuter name; a panel has two properties of these names of its own beside them. }
function TOldBevels.KindIn(const pObj: TFormObject; const pChain: TDfmClassChain): TSetting;
begin
  Result:= SettingOf(pObj, pChain, PROP_KIND);
  var IsDrawn:= MatchText(Result.Value, KINDS_3D) and (SettingOf(pObj, pChain, PROP_EDGES).Value <> NO_EDGES);
  if IsDrawn and not IsOneOf(pChain, [CLASS_PANEL]) then
    IsDrawn:= FirstBorder(pObj, pChain, BEVELS, Is3DBevel).Value <> NOT_KNOWN;
  if not IsDrawn then
    Result:= Default(TSetting);
end;

function TOldBevels.BorderIn(const pObj: TFormObject; const pChain: TDfmClassChain): TSetting;
begin
  Result:= Default(TSetting);
  if IsOneOf(pChain, RAIZE_CLASSES) then
  begin
    if not PaintsItself(pChain, RAIZE_CLASSES) then
      Result:= FirstBorder(pObj, pChain, RAIZE_BORDERS, IsRaizeBorder);
    Exit;
  end;
  if IsOneOf(pChain, [CLASS_PANEL]) and not PaintsItself(pChain, [CLASS_PANEL]) then
    Result:= FirstBorder(pObj, pChain, BEVELS, Is3DBevel);
  if Result.Value = NOT_KNOWN then
    Result:= KindIn(pObj, pChain);
end;

{ `Panel1.BevelOuter := bvNone` in the unit of the form: the form file does not say what the user sees. }
function TOldBevels.IsSetInCode(const pForm, pObject, pProp: string): Boolean;
begin
  Result:= (pObject <> '') and TRegEx.IsMatch(CodeOf(ChangeFileExt(pForm, '.pas')), Format('(?i)\b%s\s*\.\s*%s\s*:=', [pObject, pProp]));
end;

{ ---------- forms ---------- }

procedure TOldBevels.Add(const pForm: string; pLine, pCol: Integer; const pMessage: string);
begin
  var Finding:= Default(TLintFinding);
  Finding.RuleId:= RULE_OLD_BEVEL;
  Finding.Severity:= HINT;
  Finding.FilePath:= pForm;
  Finding.StartLine:= pLine;
  Finding.StartCol:= pCol;
  Finding.EndLine:= pLine;
  Finding.EndCol:= pCol;
  Finding.Message:= pMessage;
  FFindings.Add(Finding);
end;

{ The value that removes a border. }
function Without(const pProp: string): string;
begin
  Result:= pProp + ' = ' + (if SameText(pProp, PROP_KIND) then 'bkNone' else if MatchText(pProp, RAIZE_BORDERS) then NO_BORDER else 'bvNone');
end;

procedure TOldBevels.CheckObject(const pForm: string; const pObj: TFormObject);
begin
  var Chains:= FChains.ChainsOf(pObj.Head.ClassName, pForm);
  if Chains = nil then
    Exit;
  var IsLine:= True;
  for var Chain in Chains do
  begin
    if not Chain.Known then
      Exit;
    IsLine:= IsLine and IsOneOf(Chain, LINE_CLASSES);
  end;
  if IsLine then
  begin
    var Shape: TDfmPropertyRow;
    if SameText(pObj.Head.ObjKind, KIND_OBJECT) and not (pObj.Find(PROP_SHAPE, Shape) and MatchText(Shape.ValueText.Trim, EMPTY_SHAPES)) then
      Add(pForm, pObj.Head.StartLine, pObj.Head.StartCol, Format(MSG_LINE, [pObj.Head.Name, pObj.Head.ClassName]));
    Exit;
  end;
  var Border:= BorderIn(pObj, Chains[0]);
  for var I:= 1 to High(Chains) do
  begin
    var Other:= BorderIn(pObj, Chains[I]);
    if not SameText(Other.Name, Border.Name) or not SameText(Other.Value, Border.Value) then
      Exit;
  end;
  if (Border.Value = NOT_KNOWN) or IsSetInCode(pForm, pObj.Head.Name, Border.Name) then
    Exit;
  if Border.Line > 0 then
    Add(pForm, Border.Line, Border.Col, Format(MSG_WRITTEN, [pObj.Head.Name, pObj.Head.ClassName, Border.Name, Border.Value, Without(Border.Name)]))
  else
    Add(pForm, pObj.Head.StartLine, pObj.Head.StartCol,
      Format(MSG_DEFAULT, [pObj.Head.Name, pObj.Head.ClassName, Border.Name, Border.Value, Without(Border.Name)]));
end;

procedure TOldBevels.CheckForm(const pForm: string);
begin
  if not FileExists(pForm) then
    Exit;
  var Source: TFormSource;
  try
    Source:= TFormSource.Read(pForm);
  except  // dl:ok try-except-swallowed@7943 -- REVIEWED 2026-12-29 ORMRULES314: a form nobody can read is named by the index run; the others are still checked
    on E: Exception do
      Exit;
  end;
  var Objects: TArray<TFormObject>;
  SetLength(Objects, Length(Source.Objects));
  for var I:= 0 to High(Objects) do
    Objects[I].Head:= Source.Objects[I];
  for var Row in Source.Rows do
    if (Row.Parent = NO_PARENT) and (Row.ObjectOrdinal >= 0) and (Row.ObjectOrdinal <= High(Objects)) then
      Objects[Row.ObjectOrdinal].Rows:= Objects[Row.ObjectOrdinal].Rows + [Row];
  for var Obj in Objects do
    CheckObject(pForm, Obj);
end;

function TOldBevels.Run: TArray<TLintFinding>;
begin
  var Index:= TIndexReader.Create(FCtx.Store);
  try
    var Query:= Index.Open(SQL_FORMS, []);
    try
      while not Query.Eof do
      begin
        CheckForm(Query.Fields[0].AsString);
        Query.Next;
      end;
    finally
      Query.Free;
    end;
  finally
    Index.Free;
  end;
  Result:= FFindings.ToArray;
end;

{ ---------- entry points ---------- }

class procedure TV313OldBevelRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_OLD_BEVEL, 'visual', HINT, 'A control has the raised or lowered 3D border of old Windows: a bevel, or a panel with BevelOuter, ' +
    'also when the form does not say so because it is the default of the class; lint-all only', False));
end;

class function TV313OldBevelRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not ACtx.Wants(RULE_OLD_BEVEL) or (ACtx.Store = nil) or (ACtx.Store is not TSQLiteSymbolStore) then
    Exit;
  var Bevels:= TOldBevels.Create(ACtx);
  try
    Result:= Bevels.Run;
  finally
    Bevels.Free;
  end;
end;

end.
