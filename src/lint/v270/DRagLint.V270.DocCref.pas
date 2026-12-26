unit DRagLint.V270.DocCref;

{ Rule doc-cref-unresolved: <see cref="TOrder.Post"/> in a doc comment names something that is declared nowhere, most often
  because the class or the method was renamed. The compiler never reads a comment, so the reference stays wrong in silence;
  the tooltip and the page of `site` show it as dead text.

  A name is looked up in the project index and in the library index, a member also in the ancestors of its type. The rule
  reports only what both indexes can rule out: a type with an ancestor neither index holds, an alias, a field or variable as
  the first part, and a name that stands in the code of the unit (a conditional branch, an include file) are no finding. A
  name of one part, and a type the project does not declare, need the library index. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Interfaces
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a cref in a doc comment names no declaration.</summary>
  RULE_DOC_CREF_UNRESOLVED = 'doc-cref-unresolved';
  /// <summary>Catalog text of the rule.</summary>
  TITLE_DOC_CREF_UNRESOLVED = 'A cref in a doc comment names a type or member that is declared nowhere (renamed or removed)';

type
  /// <summary>Yes: declared. No: ruled out. Unknown: the indexes cannot tell.</summary>
  TAnswer = (anYes, anNo, anUnknown);

  /// <summary>Answers whether the project index or the library index declares a name.</summary>
  /// <remarks>Reads the indexes and the sources, never writes them. Not thread-safe.</remarks>
  TCrefCheck = class  // dl:ok high-response@5940 -- REVIEWED 2026-12-24: one question (does an index declare this name) asked of two stores; each method is one step of it
  strict private
    FCtx: TV151FileCtx;
    FAnswers: TDictionary<string, TAnswer>;
    FCode: TDictionary<string, string>;
    function Stores: TArray<ISymbolStore>;
    function CodeOf(const APath: string): string;
    function InCode(const APath, AName: string): Boolean;
    function HasQualified(const AName: string): Boolean;
    function HasSimple(const AName: string): Boolean;
    function WithScope(const AName: string): string;
    function Declares(const AStore: ISymbolStore; const ASymbol: TSymbol; const AMember: string; var ASteps: Integer): TAnswer;
    function LibraryTypeDeclares(const ATypeName, AMember: string; var ASteps: Integer): TAnswer;
    function MemberAnswer(const AOwner, AMember: string; out AReason: string): TAnswer;
    function UsedUnitIsMissing(const AOwner: string): Boolean;
    function Suggestion(const AName: string): string;
  public
    /// <summary>Creates the lookup for one unit.</summary>
    /// <param name="ACtx">The unit the names stand in; Store must be assigned.</param>
    constructor Create(const ACtx: TV151FileCtx);
    destructor Destroy; override;
    /// <summary>The answer for a name written in the unit.</summary>
    /// <param name="AUnit">The unit in front of the name; '' when there is none.</param>
    /// <param name="AName">A dotted name, e.g. TOrder.Post.</param>
    /// <param name="AReason">What is missing when the answer is anNo, else ''.</param>
    /// <returns>anNo only when both indexes rule the name out.</returns>
    function Ask(const AUnit, AName: string; out AReason: string): TAnswer;
  end;

/// <summary>Checks the hand-written crefs of every doc comment of one unit.</summary>
/// <param name="ACtx">The file being linted. Without a project index that holds the file there is no answer.</param>
/// <returns>One finding per cref, on the line of the comment; nil when none.</returns>
function CheckDocCref(const ACtx: TV151FileCtx): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.Classes
  , System.StrUtils
  , System.Math
  , System.RegularExpressions
  , DRagLint.Core.Encoding
  , DRagLint.Doc.Cref
  , DRagLint.Lint.ProjectChecks.Parse
  ;

const
  LEVEL = 'warning';
  { types visited for one member; a heritage cycle in a broken index ends here }
  MAX_CLIMB = 200;
  STRUCT_KINDS = [skClass, skInterface, skRecord, skEnum];
  CONTAINER_KINDS = [skUnit, skProgram, skPackage];
  { what a class has from TObject; not every index holds System }
  OBJECT_MEMBERS: array[0..24] of string = ('Create', 'Free', 'Destroy', 'DisposeOf', 'InitInstance', 'CleanupInstance',
    'ClassType', 'ClassName', 'ClassNameIs', 'ClassParent', 'ClassInfo', 'InstanceSize', 'InheritsFrom', 'MethodAddress',
    'MethodName', 'FieldAddress', 'GetInterface', 'GetInterfaceEntry', 'GetInterfaceTable', 'Equals', 'GetHashCode',
    'ToString', 'SafeCallException', 'AfterConstruction', 'BeforeDestruction');
  OBJECT_MEMBERS_2: array[0..6] of string = ('Dispatch', 'DefaultHandler', 'NewInstance', 'FreeInstance', 'UnitName',
    'UnitScope', 'QualifiedClassName');
  { SysUtils for System.SysUtils, as the unit scope names of a project allow it }
  UNIT_SCOPES: array[0..10] of string = ('System', 'System.Win', 'Winapi', 'Vcl', 'Data', 'Datasnap', 'Xml', 'Web', 'Soap', 'FMX',
    'Bde');
  INTERFACE_MEMBERS: array[0..2] of string = ('QueryInterface', '_AddRef', '_Release');
  { names the compiler knows and no unit declares }
  BUILT_IN = ' abs addr ansichar ansistring append arctan array assert assigned assignfile blockread blockwrite boolean ' +
    'break byte bytebool cardinal char chr close closefile comp concat continue copy cos currency dec default delete ' +
    'dispose double eof eoln erase exclude exit exp extended false filepos filesize fillchar finalize flush frac freemem ' +
    'getdir getmem halt hi high hresult inc include initialize insert int int64 integer ioresult length ln lo longbool ' +
    'longint longword low mkdir move nameof nativeint nativeuint new nil odd olevariant ord pansichar pchar pi pointer ' +
    'pred ptr pwidechar raise random randomize rawbytestring read readln real real48 reallocmem rename reset result rewrite ' +
    'rmdir round runerror seek self set setlength shortint shortstring sin single sizeof slice smallint sqr sqrt str ' +
    'string succ swap system text textfile true trunc truncate typeinfo typeof uint64 unicodestring upcase utf8string val ' +
    'variant widechar widestring word wordbool write writeln tobject iinterface iunknown tclass tguid tvarrec ';

function LastPart(const AName: string): string;
begin
  Result:= AName.Substring(AName.LastIndexOf('.') + 1);
end;

{ TObject and IInterface; not every index holds System }
function IsBuiltInMember(AKind: TSymbolKind; const AName: string): Boolean;
begin
  Result:= ((AKind = skClass) and (MatchText(AName, OBJECT_MEMBERS) or MatchText(AName, OBJECT_MEMBERS_2))) or
    ((AKind = skInterface) and MatchText(AName, INTERFACE_MEMBERS));
end;

{ ASymbol is what APath names: the whole qualified name or its last parts }
function IsNamed(const ASymbol: TSymbol; const APath: string): Boolean;
begin
  Result:= SameText(ASymbol.QualifiedName, APath) or ASymbol.QualifiedName.EndsWith('.' + APath, True);
end;

constructor TCrefCheck.Create(const ACtx: TV151FileCtx);
begin
  inherited Create;
  FCtx:= ACtx;
  FAnswers:= TDictionary<string, TAnswer>.Create;
  FCode:= TDictionary<string, string>.Create;
end;

destructor TCrefCheck.Destroy;
begin
  FCode.Free;
  FAnswers.Free;
  inherited Destroy;
end;

function TCrefCheck.Stores: TArray<ISymbolStore>;
begin
  Result:= [FCtx.Store];
  if Assigned(FCtx.LibStore) then Result:= Result + [FCtx.LibStore];
end;

{ The text of a unit without its comments; '' when it cannot be read. }
function TCrefCheck.CodeOf(const APath: string): string;
begin
  if FCode.TryGetValue(APath, Result) then Exit;
  Result:= '';
  if FileExists(APath) then
    try
      Result:= StripPasCommentsKeepLayout(ReadSourceFileText(APath));
    except
      on EInOutError do Result:= '';
      on EStreamError do Result:= '';
    end;
  FCode.Add(APath, Result);
end;

{ A word of the code the index has no declaration for: a conditional branch, an include file, a string. }
function TCrefCheck.InCode(const APath, AName: string): Boolean;
begin
  Result:= TRegEx.IsMatch(CodeOf(APath), '\b' + TRegEx.Escape(AName) + '\b', [roIgnoreCase]);
end;

function TCrefCheck.HasQualified(const AName: string): Boolean;
begin
  for var LStore: ISymbolStore in Stores do
    if Length(LStore.FindSymbolsByQualifiedName(AName)) > 0 then Exit(True);
  Result:= False;
end;

function TCrefCheck.HasSimple(const AName: string): Boolean;
begin
  for var LStore: ISymbolStore in Stores do
    if Length(LStore.FindSymbolsByNameAnyCase(AName)) > 0 then Exit(True);
  Result:= False;
end;

{ The name behind the scope of its unit when the first part is a unit written short; else the name as it is. }
function TCrefCheck.WithScope(const AName: string): string;
begin
  var LFirst: string:= AName.Split(['.'])[0];
  for var LScope: string in UNIT_SCOPES do
    if HasQualified(LScope + '.' + LFirst) then Exit(LScope + '.' + AName);
  Result:= AName;
end;

{ Is AMember a member of ASymbol or of one of its ancestors? }
function TCrefCheck.Declares(const AStore: ISymbolStore; const ASymbol: TSymbol; const AMember: string;
  var ASteps: Integer): TAnswer;
begin
  Inc(ASteps);
  if (ASteps > MAX_CLIMB) or (ASymbol.Kind not in STRUCT_KINDS + CONTAINER_KINDS) then Exit(anUnknown);
  if AStore.FindChildSymbolByName(ASymbol.Id, AMember).Id > 0 then Exit(anYes);
  if IsBuiltInMember(ASymbol.Kind, AMember) then Exit(anYes);
  Result:= anNo;
  if ASymbol.Kind in CONTAINER_KINDS then Exit;
  for var LAncestor: TTypeAncestor in AStore.GetTransitiveAncestors(ASymbol.Id) do
  begin
    var LAnswer: TAnswer:= anNo;
    if LAncestor.Resolved and (LAncestor.SymbolId > 0) then
    begin
      if AStore.FindChildSymbolByName(LAncestor.SymbolId, AMember).Id > 0 then LAnswer:= anYes;
    end
    else
      LAnswer:= LibraryTypeDeclares(LAncestor.Name, AMember, ASteps);
    if LAnswer = anYes then Exit(anYes);
    if LAnswer = anUnknown then Result:= anUnknown;
  end;
end;

{ An ancestor the project index has only the name of. }
function TCrefCheck.LibraryTypeDeclares(const ATypeName, AMember: string; var ASteps: Integer): TAnswer;
begin
  var LName: string:= TRegEx.Replace(ATypeName, '<.*', '').Trim;
  if MatchText(LastPart(LName), ['TObject', 'IInterface', 'IUnknown']) then Exit(anNo);
  if not Assigned(FCtx.LibStore) then Exit(anUnknown);
  Result:= anUnknown;
  for var LType: TSymbol in FCtx.LibStore.FindSymbolsByNameAnyCase(LastPart(LName)) do
  begin
    if LType.Kind not in STRUCT_KINDS then Continue;
    var LAnswer: TAnswer:= Declares(FCtx.LibStore, LType, AMember, ASteps);
    if LAnswer = anYes then Exit(anYes);
    { every type of that name has to rule the member out }
    if LAnswer = anUnknown then Exit(anUnknown);
    Result:= anNo;
  end;
end;

{ AOwner starts with the name of a unit that is used here and that no index holds. }
function TCrefCheck.UsedUnitIsMissing(const AOwner: string): Boolean;
begin
  Result:= False;
  for var LUse: TUnitUse in FCtx.Store.GetUnitUsesForFile(FCtx.FileId) do
    if (AOwner.StartsWith(LUse.UnitName, True) or SameText(LastPart(LUse.UnitName), AOwner.Split(['.'])[0]))
      and not HasQualified(LUse.UnitName) then Exit(True);
end;

function TCrefCheck.MemberAnswer(const AOwner, AMember: string; out AReason: string): TAnswer;
begin
  AReason:= '';
  var LFound: Boolean:= False;
  for var LStore: ISymbolStore in Stores do
    for var LOwner: TSymbol in LStore.FindSymbolsByNameAnyCase(LastPart(AOwner)) do
    begin
      if not IsNamed(LOwner, AOwner) then Continue;
      LFound:= True;
      var LSteps: Integer:= 0;
      var LAnswer: TAnswer:= Declares(LStore, LOwner, AMember, LSteps);
      if LAnswer <> anNo then Exit(LAnswer);
      if (LOwner.Kind in STRUCT_KINDS + CONTAINER_KINDS) and InCode(LStore.GetFilePath(LOwner.FileId), AMember) then  // dl:ok side-effect-in-short-circuit@67b7 -- REVIEWED 2026-12-25: the effect is a cache of texts already read
        Exit(anUnknown);
    end;
  if LFound then
  begin
    AReason:= Format('''%s'' has no ''%s''', [AOwner, AMember]);
    Exit(anNo);
  end;
  if not Assigned(FCtx.LibStore) or UsedUnitIsMissing(AOwner) or InCode(FCtx.Path, LastPart(AOwner)) then  // dl:ok side-effect-in-short-circuit@7de5 -- REVIEWED 2026-12-25: the effect is a cache of texts already read
    Exit(anUnknown);
  AReason:= Format('''%s'' is not declared', [AOwner]);
  Result:= anNo;
end;

{ The one declaration of the project with that last name; '' when there is none or a choice. }
function TCrefCheck.Suggestion(const AName: string): string;
begin
  Result:= '';
  for var LSymbol: TSymbol in FCtx.Store.FindSymbolsByNameAnyCase(LastPart(AName)) do
  begin
    if LSymbol.Kind in [skParam, skLocalVar] then Continue;
    if (Result <> '') and not SameText(Result, LSymbol.QualifiedName) then Exit('');
    Result:= LSymbol.QualifiedName;
  end;
end;

function TCrefCheck.Ask(const AUnit, AName: string; out AReason: string): TAnswer;
begin
  AReason:= '';
  var LKey: string:= LowerCase(AUnit + '|' + AName);
  if FAnswers.TryGetValue(LKey, Result) and (Result <> anNo) then Exit;
  Result:= anYes;
  if BUILT_IN.Contains(' ' + LowerCase(LastPart(AName)) + ' ') and (AName.CountChar('.') <= 1) then
    { Integer, System.Length }
  else if AName.Contains('.') then
  begin
    var LFull: string:= if HasQualified(AName) then AName else WithScope(AName);
    if not HasQualified(LFull) and not ((AUnit <> '') and HasQualified(AUnit + '.' + AName)) then
      Result:= MemberAnswer(LFull.Substring(0, LFull.LastIndexOf('.')), LastPart(AName), AReason);
  end
  else if not HasSimple(AName) and SameStr(WithScope(AName), AName) then
  begin
    if not Assigned(FCtx.LibStore) or UsedUnitIsMissing(if AUnit <> '' then AUnit else AName) or InCode(FCtx.Path, AName) then  // dl:ok side-effect-in-short-circuit@9974 -- REVIEWED 2026-12-25: the effect is a cache of texts already read
      Result:= anUnknown
    else
    begin
      AReason:= Format('''%s'' is not declared', [AName]);
      Result:= anNo;
    end;
  end;
  FAnswers.AddOrSetValue(LKey, Result);
  if Result <> anNo then Exit;
  var LOther: string:= Suggestion(AName);
  if LOther <> '' then AReason:= AReason + '; the project has ' + LOther;
end;

{ The finding on the cref itself; the start of the line when the file changed since the index was written. }
function MakeFinding(const ACtx: TV151FileCtx; const ASource: TArray<string>; const ASymbol: TSymbol; ALine: Integer;
  const ACref, AReason: string): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId:= RULE_DOC_CREF_UNRESOLVED;
  Result.Severity:= LEVEL;
  Result.FilePath:= ACtx.Path;
  Result.Message:= Format('The doc comment of ''%s'' refers to ''%s'': %s', [ASymbol.Name, ACref, AReason]);
  Result.SymbolName:= ASymbol.Name;
  Result.StartLine:= ALine;
  Result.StartCol:= 1;
  if InRange(ALine, 1, Length(ASource)) then
    Result.StartCol:= Max(1, ASource[ALine - 1].IndexOf(ACref) + 1);
  Result.EndLine:= ALine;
  Result.EndCol:= Result.StartCol + Length(ACref);
end;

function CheckDocCref(const ACtx: TV151FileCtx): TArray<TLintFinding>;
var
  LUnit  : string;
  LName  : string;
  LReason: string;
begin
  Result:= nil;
  if not Assigned(ACtx.Store) or (ACtx.FileId <= 0) then Exit;
  var LSource: TArray<string>:= nil;
  var LSeen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var LCheck: TCrefCheck:= TCrefCheck.Create(ACtx);
  try
    for var LSymbol: TSymbol in ACtx.Store.FindSymbolsByFile(ACtx.Path) do
    begin
      if LSymbol.Kind in [skParam, skLocalVar] then Continue;
      var LDoc: TParsedDoc:= ACtx.Store.GetSymbolDoc(LSymbol.Id);
      for var LSpan: TCrefSpan in HandWrittenCrefs(LDoc.RawBlock) do
      begin
        { one comment can belong to several names: `A, B: Integer` }
        if not LSeen.TryAdd(Format('%d|%s', [LDoc.StartLine + LSpan.LineIndex, LSpan.Cref]), True) then Continue;
        if ParseCref(LSpan.Cref, LUnit, LName) <> crName then Continue;
        if LCheck.Ask(LUnit, LName, LReason) <> anNo then Continue;
        if Length(LSource) = 0 then LSource:= ReadSourceFileLines(ACtx.Path);
        Result:= Result + [MakeFinding(ACtx, LSource, LSymbol, LDoc.StartLine + LSpan.LineIndex, LSpan.Cref, LReason)];
      end;
    end;
  finally
    LCheck.Free;
    LSeen.Free;
  end;
end;

end.
