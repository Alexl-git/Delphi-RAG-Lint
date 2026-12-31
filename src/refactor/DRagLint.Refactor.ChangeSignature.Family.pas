unit DRagLint.Refactor.ChangeSignature.Family;

// ---------------------------------------------------------------------------
// change-signature, third slice (2.1 wave, refactoring track R06): the dispatch FAMILY of a routine and the uses
// closure of a file. Read-only; the planner (DRagLint.Refactor.ChangeSignature) turns a family into one plan.
//
// A family is the connected component of the target in dispatch_edges (interface method <-> implementing method,
// virtual base <-> override, both directions, transitively). A family can only change as a whole, so anything that
// would let a member exist where the index cannot see it is a verdict here, never a guess: an ambiguous edge, an
// override whose base is not in the index, an implementor that answers through a method the index does not hold
// (get_implementors' unanswered rows), a delegated (`implements`) answer, a library implementor, members that carry
// different names (a method resolution clause) or different parameter counts.
// ---------------------------------------------------------------------------

interface

uses
  System.Generics.Collections,
  FireDAC.Comp.Client, FireDAC.Stan.Param,
  DRagLint.Core.Interfaces,
  DRagLint.Refactor.UnitGap;

type
  /// <summary>One routine of a change-signature family, as the index holds it.</summary>
  /// <remarks>Paths are full paths; ImplPath = Path and ImplLine = 0 when the routine has no implementation (an
  /// interface method, an abstract method).</remarks>
  TCsMember = record
    /// <summary>symbols.id.</summary>
    Id: Int64;
    /// <summary>The qualified name.</summary>
    QName: string;
    /// <summary>The bare name.</summary>
    Name: string;
    /// <summary>The declaring type's symbols.id; 0 for a unit-level routine.</summary>
    ParentId: Int64;
    /// <summary>The declaring type's kind: 'class', 'interface', ...; '' for a unit-level routine.</summary>
    ParentKind: string;
    /// <summary>The declaring type's heritage list as written; '' when none.</summary>
    ParentHeritage: string;
    /// <summary>The routine's directives as indexed (virtual, override, message, external, ...).</summary>
    Directives: string;
    /// <summary>symbols.is_virtual.</summary>
    IsVirtual: Boolean;
    /// <summary>The file of the declaration.</summary>
    Path: string;
    /// <summary>files.id of the declaration.</summary>
    FileId: Int64;
    /// <summary>1-based line of the declaration.</summary>
    Line: Integer;
    /// <summary>The file of the implementation header.</summary>
    ImplPath: string;
    /// <summary>1-based line of the implementation header; 0 = none.</summary>
    ImplLine: Integer;
    /// <summary>1-based last line of the implementation; 0 = none.</summary>
    ImplEnd: Integer;
    /// <summary>The number of parameters the index holds.</summary>
    ParamCount: Integer;
  end;

  /// <summary>Whether a family can change as one plan.</summary>
  /// <remarks>cfvOk: yes. cfvAmbiguous: a dispatch edge is not certain, or get_implementors names an answering method
  /// the edges do not link. cfvOutside: a member may exist where the index cannot see it. cfvMismatch: the members
  /// cannot take one positional change (other names, other parameter counts, a delegated answer, too many).</remarks>
  TCsFamilyVerdict = (cfvOk, cfvAmbiguous, cfvOutside, cfvMismatch);

  /// <summary>The family of one routine.</summary>
  /// <remarks>Members[0] is the target; the rest follow in qualified-name order. Reason is '' when Verdict = cfvOk and
  /// otherwise names the blocker with a file name and line.</remarks>
  TCsFamily = record
    /// <summary>The target first, then every other member.</summary>
    Members: TArray<TCsMember>;
    /// <summary>True when a code outside the index could add a member: an interface member, a virtual, dynamic,
    /// abstract or override member, or more than one member.</summary>
    Dispatched: Boolean;
    /// <summary>cfvOk = the family may be planned.</summary>
    Verdict: TCsFamilyVerdict;
    /// <summary>Why not; '' when cfvOk.</summary>
    Reason: string;
    /// <summary>Is pId a member?</summary>
    /// <param name="pId">A symbols.id.</param>
    /// <returns>True when a member carries that id.</returns>
    function Contains(pId: Int64): Boolean;
  end;

  /// <summary>The uses closure of the files of one index, and which unresolved units a library store declares.</summary>
  /// <remarks>Reads unit_uses once (every section, include files counted at their unit). A unit the index does not
  /// resolve is KNOWN when the library store declares a unit of that name (bare, or under one of the default unit scope
  /// names); a library unit cannot use a project unit, so it ends a closure walk. Without a library store no
  /// unresolved unit is known. Not thread-safe; one planning run owns it.</remarks>
  TCsUnitClosure = class
  strict private
    FConn: TFDConnection;
    FLibConn: TFDConnection;
    FEdges: TObjectDictionary<Int64, TList<Int64>>;
    FUnknown: TObjectDictionary<Int64, TList<TUnitGap>>;
    FLibUnits: TDictionary<string, Boolean>;
    FGaps: TArray<TUnitGap>;
    FReader: TUnitGapReader;
    FOwnUnits: TDictionary<string, Boolean>;
    FFolders: TDictionary<string, Boolean>;
    FHosts: TObjectDictionary<Int64, TList<Int64>>;   { include file -> the units that take it in }
    procedure Load;
    procedure LoadHosts;
    function HostsOf(pFileId: Int64): TArray<Int64>;
  public
    /// <summary>Reads the uses rows of pStore.</summary>
    /// <param name="pStore">The project index (a SQLite store).</param>
    /// <param name="pLibrary">The platform library index; nil = no unresolved unit is known.</param>
    constructor Create(const pStore, pLibrary: ISymbolStore);
    /// <summary>Frees the cached rows.</summary>
    destructor Destroy; override;
    /// <summary>Does the library store declare a unit of this name?</summary>
    /// <param name="pName">A unit name as a uses clause writes it.</param>
    /// <returns>False when no library store was given.</returns>
    function IsLibraryUnit(const pName: string): Boolean;
    /// <summary>Can code in file pFrom see a declaration of one of the files pTargets?</summary>
    /// <param name="pFrom">files.id of the referencing file. An include file sees what the units that take it in see; when the index knows
    /// no such unit the answer is True.</param>
    /// <param name="pTargets">files.id of the declaring files.</param>
    /// <param name="pWhy">When True: why the reaching path ends there, or that there is no library store.</param>
    /// <param name="pGaps">When False: the unresolved units of the closure that are no library units; the caller judges them.</param>
    /// <returns>False when the transitive uses closure of pFrom holds none of pTargets. Always True without a library store.</returns>
    function MayReach(pFrom: Int64; const pTargets: TArray<Int64>; out pWhy: string; out pGaps: TArray<TUnitGap>): Boolean;
    /// <summary>The unresolved uses entries a member outside the index could hide behind, one for each unit.</summary>
    /// <remarks>Counted: an entry with an `in` path (a project member the index lacks), and with a library store every unresolved entry
    /// that is no library unit.</remarks>
    property Gaps: TArray<TUnitGap> read FGaps;
    /// <summary>The names of the units of the index, in small letters.</summary>
    property OwnUnits: TDictionary<string, Boolean> read FOwnUnits;
    /// <summary>Reads the units behind gaps: could one of them name the routine?</summary>
    /// <param name="pGaps">The gaps.</param>
    /// <param name="pRoutine">The bare name of the routine.</param>
    /// <param name="pSearchPath">The search path of the project; empty when no project is known. The folders of the indexed files are searched too.</param>
    /// <param name="pMustFind">True when a unit that is not found refuses too, because its calls could compile with another meaning. It counts
    /// only without a search path: a project whose own unit is in none of its folders does not compile.</param>
    /// <param name="pNotSeen">Gets a line for each unit that was not found, once.</param>
    /// <returns>'' when none can; else the reason, with the unit and the file that was read.</returns>
    function WhyBlocked(const pGaps: TArray<TUnitGap>; const pRoutine: string; const pSearchPath: TArray<string>; pMustFind: Boolean;
      var pNotSeen: TArray<string>): string;
  end;

  /// <summary>A place in the source.</summary>
  TCsPlace = record
    /// <summary>files.id.</summary>
    FileId: Int64;
    /// <summary>The file.</summary>
    Path: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>Why the index does not hold it: words that follow the file and the line in a message.</summary>
    Why: string;
  end;

  /// <summary>The routine a request names.</summary>
  TCsTarget = record
    /// <summary>symbols.id.</summary>
    Id: Int64;
    /// <summary>The bare name.</summary>
    Name: string;
    /// <summary>symbols.kind.</summary>
    Kind: string;
    /// <summary>Its type parameters as written; '' when it has none.</summary>
    Generic: string;
    /// <summary>The number of parameters the index holds.</summary>
    ParamCount: Integer;
  end;

  /// <summary>The answer of FindCsTarget.</summary>
  TCsTargetAnswer = (ctaFound, ctaBadRequest, ctaNone, ctaSeveral);

const
  /// <summary>The extension of an include file.</summary>
  INCLUDE_EXT = '.inc';
  /// <summary>TCsPlace.Why of a line in a conditional.</summary>
  WHY_IN_BRANCH = 'stands in a branch of a conditional that the index did not read';
  /// <summary>TCsPlace.Why of a line in an include file.</summary>
  WHY_IN_INCLUDE = 'stands in an include file, and the index does not say what it means there';
  /// <summary>TCsPlace.Why of a line in an include file without rows.</summary>
  WHY_IN_LEFT_OUT = 'stands in an include file that only a branch left out of this build takes in';

/// <summary>The include files that only left-out branches take in: the index has no row for them.</summary>
/// <param name="pConn">The connection of the project index.</param>
/// <returns>One entry for each file: its path, the files.id of the source that takes it in and the line of the directive there. A file that
/// is not found is not listed.</returns>
/// <remarks>Reads each indexed Pascal file. A file such an include takes in itself is listed too.</remarks>
function LeftOutIncludes(const pConn: TFDConnection): TArray<TCsPlace>;

/// <summary>The Pascal files of an index that are on this disk, include files among them.</summary>
/// <param name="pConn">The connection of the index.</param>
/// <returns>files.id and path of each, in the order of the paths.</returns>
function IndexedSources(const pConn: TFDConnection): TArray<TCsPlace>;

/// <summary>The places and the declaration lines of a name that the index holds in one file.</summary>
/// <param name="pConn">The connection of the index.</param>
/// <param name="pFileId">files.id.</param>
/// <param name="pName">The bare name.</param>
/// <param name="pKnown">Is emptied, then gets `line:column` for a reference and `line` for a declaration, both 1-based.</param>
procedure LoadKnownPlaces(const pConn: TFDConnection; pFileId: Int64; const pName: string; pKnown: TDictionary<string, Boolean>);

/// <summary>Which lines stand in a conditional.</summary>
/// <param name="pLines">The lines of a source.</param>
/// <returns>One answer for each line, True also for the lines with the directives themselves.</returns>
function LinesInConditionals(const pLines: TArray<string>): TArray<Boolean>;

/// <summary>The first place in a range of lines that the index did not read: code of a branch left out of this build, or an include
/// directive, whose text has its rows elsewhere.</summary>
/// <param name="pStore">The project index.</param>
/// <param name="pFileId">files.id of the source.</param>
/// <param name="pFirst">1-based first line of the range.</param>
/// <param name="pLast">1-based last line of the range; a range that ends before it starts holds nothing.</param>
/// <returns>'' when the index read all of it, else the file, the line and what stands there.</returns>
/// <remarks>Reads the file. A left-out branch without code does not count.</remarks>
function UnreadPartOf(const pStore: ISymbolStore; pFileId: Int64; pFirst, pLast: Integer): string;

/// <summary>The include directives of a text, those in comments and string literals left out.</summary>
/// <param name="pText">Source text.</param>
/// <returns>One pair per directive, in the order of the text: its line, counted from 1, and the file name as written, without quotes.</returns>
function IncludesIn(const pText: string): TArray<TPair<Integer, string>>;

/// <summary>The first include directive in a text.</summary>
/// <param name="pText">Source text.</param>
/// <returns>Its line in the text, counted from 1; 0 when there is none.</returns>
function FirstIncludeIn(const pText: string): Integer;

/// <summary>The places of a name that the index does not hold: they stand in the branch of a conditional that was not taken when it was
/// made, or in an include file, where the text of a statement or an expression has no rows.</summary>
/// <param name="pConn">The connection of the project index.</param>
/// <param name="pName">The bare name.</param>
/// <param name="pDirectives">True: a name in the expression of an IF directive counts too.</param>
/// <returns>One entry for each line, in the order of the files. Text of a unit outside conditionals is never named.</returns>
/// <remarks>Reads each indexed Pascal file, and the include files of the branches left out. A line on which the index has a declaration of
/// the name counts as known.</remarks>
function UnreadUses(const pConn: TFDConnection; const pName: string; pDirectives: Boolean = False): TArray<TCsPlace>;

/// <summary>The family of a simple type: a value of one family is never assignment-compatible with a type of another.</summary>
/// <param name="pType">The type as written; a unit name in front does not count.</param>
/// <returns>'num', 'str' or 'bool'; '' for any other type.</returns>
function CsTypeFamily(const pType: string): string;

/// <summary>The bare name of a type.</summary>
/// <param name="pType">As written, with a unit in front or type arguments behind.</param>
/// <returns>The name alone.</returns>
function CsBareType(const pType: string): string;

/// <summary>Finds the one routine of a request, also among overloads.</summary>
/// <param name="pConn">The connection of the project index.</param>
/// <param name="pTarget">`Unit.TClass.Name`; for an overload with the number of its parameters (`Name/2`) or with their types in order
/// (`Name(Integer, string)`, `Name()` for none). Case, blanks and `const`, `var`, `out` do not count.</param>
/// <param name="pLine">1-based line of its heading in the type, or any line of its implementation; 0 = not given.</param>
/// <param name="pFound">The routine; valid for ctaFound.</param>
/// <param name="pWhy">The reason otherwise; ctaSeveral lists each candidate with its line and types.</param>
/// <returns>What was found.</returns>
function FindCsTarget(const pConn: TFDConnection; const pTarget: string; pLine: Integer; out pFound: TCsTarget; out pWhy: string): TCsTargetAnswer;

/// <summary>Opens a read query on an index connection.</summary>
/// <param name="pConn">The connection.</param>
/// <param name="pSql">One SELECT; its parameters are named :a, :b, ... in the order of pArgs.</param>
/// <param name="pArgs">The parameter values.</param>
/// <returns>The open query; the caller frees it.</returns>
/// <exception cref="Exception">Whatever FireDAC raises on prepare / open; the query is freed first.</exception>
function OpenCsQuery(const pConn: TFDConnection; const pSql: string; const pArgs: array of Variant): TFDQuery;

/// <summary>Gathers the dispatch family of a routine and judges whether it can change as one plan.</summary>
/// <param name="pStore">The project index (a SQLite store).</param>
/// <param name="pLibrary">The platform library index, for get_implementors' library count; may be nil.</param>
/// <param name="pTargetId">The target routine's symbols.id.</param>
/// <returns>The family with its verdict.</returns>
/// <remarks>Uses dispatch_edges for the component and BuildImplementorsReport (get_implementors) for every interface
/// member, so an implementor the edges miss is a refusal, not a silent gap. Read-only.</remarks>
function GatherCsFamily(const pStore, pLibrary: ISymbolStore; pTargetId: Int64): TCsFamily;

implementation

uses
  System.SysUtils, System.StrUtils, System.Generics.Defaults,
  DRagLint.Storage.SQLite, DRagLint.Sql.WideBind, DRagLint.Query.Implementors,
  System.Math, System.RegularExpressions, System.IOUtils, DRagLint.Core.DelphiName, DRagLint.Core.Encoding,
  DRagLint.Core.Model, DRagLint.Preprocess;

const
  { type families: a literal of one family is never assignment-compatible with a type of another }
  CNumTypes: array[0..19] of string = ('integer', 'cardinal', 'int64', 'uint64', 'byte', 'word', 'shortint',
    'smallint', 'longint', 'longword', 'nativeint', 'nativeuint', 'single', 'double', 'extended', 'real', 'currency',
    'comp', 'fixedint', 'fixeduint');
  CStrTypes: array[0..10] of string = ('string', 'ansistring', 'unicodestring', 'widestring', 'shortstring', 'char',
    'ansichar', 'widechar', 'pchar', 'pansichar', 'pwidechar');
  CBoolTypes: array[0..3] of string = ('boolean', 'bytebool', 'wordbool', 'longbool');
  CMaxFamily = 256;  // a family wider than this is refused: no reviewer reads such a plan
  CLibScopes: array[0..17] of string = ('System', 'System.Win', 'Winapi', 'Vcl', 'Vcl.Imaging', 'Vcl.Samples',
    'Vcl.Shell', 'Vcl.Touch', 'Data', 'Data.Win', 'Datasnap', 'Web', 'Soap', 'Xml', 'Bde', 'FireDAC', 'FMX', 'REST');
  CVirtualWords: array[0..3] of string = ('virtual', 'dynamic', 'abstract', 'override');

function OpenCsQuery(const pConn: TFDConnection; const pSql: string; const pArgs: array of Variant): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  try
    Result.Connection:= pConn;
    Result.SQL.Text:= pSql;
    for var I:= 0 to High(pArgs) do
      BindParam(Result.ParamByName(Chr(Ord('a') + I)), pArgs[I]);
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

procedure LoadKnownPlaces(const pConn: TFDConnection; pFileId: Int64; const pName: string; pKnown: TDictionary<string, Boolean>);
begin
  pKnown.Clear;
  var Q:= OpenCsQuery(pConn, 'SELECT start_line || '':'' || start_col FROM refs WHERE file_id = :a AND name_text = :b COLLATE NOCASE UNION ALL ' +
    'SELECT CAST(start_line AS TEXT) FROM symbols WHERE file_id = :a AND name = :b COLLATE NOCASE UNION ALL ' +
    'SELECT CAST(impl_start_line AS TEXT) FROM symbols WHERE COALESCE(impl_file_id, file_id) = :a AND name = :b COLLATE NOCASE AND impl_start_line > 0', [pFileId, pName]);
  try
    while not Q.Eof do
    begin
      pKnown.AddOrSetValue(Q.Fields[0].AsString, True);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function LinesInConditionals(const pLines: TArray<string>): TArray<Boolean>;
const
  CDirective = '(?:\{|\(\*)\$(IF|IFDEF|IFNDEF|IFOPT|ENDIF|IFEND)\b';
begin
  SetLength(Result, Length(pLines));
  var Depth: Integer:= 0;
  for var L: Integer:= 0 to High(pLines) do
  begin
    Result[L]:= Depth > 0;
    if pLines[L].Contains('$') then
      for var Mark: TMatch in TNameRegEx.Matches(pLines[L], CDirective, [roIgnoreCase]) do
      begin
        Result[L]:= True;
        if MatchText(Mark.Groups[1].Value, ['ENDIF', 'IFEND']) then Dec(Depth) else Inc(Depth);
      end;
  end;
end;

function IncludesIn(const pText: string): TArray<TPair<Integer, string>>;
begin
  Result:= nil;
  { a text or a comment in front of the directive is stepped over, so that one inside it is none }
  for var Hit: TMatch in TNameRegEx.Matches(pText, '//[^\n]*|''[^''\n]*''|\{\$(?:I|INCLUDE)\s+[^\s+-][^}]*\}|\(\*\$(?:I|INCLUDE)\s+[^\s+-].*?\*\)|\{[^}]*\}|\(\*.*?\*\)', [roIgnoreCase, roSingleLine]) do
  begin
    var Name: TMatch:= TNameRegEx.Match(Hit.Value, '^(?:\{|\(\*)\$(?:I|INCLUDE)\s+(''[^'']*''|[^\s}*]+)', [roIgnoreCase]);
    if Name.Success then
      Result:= Result + [TPair<Integer, string>.Create(Copy(pText, 1, Hit.Index).CountChar(#10) + 1, Name.Groups[1].Value.Trim(['''']))];
  end;
end;

function FirstIncludeIn(const pText: string): Integer;
begin
  Result:= 0;
  var Taken: TArray<TPair<Integer, string>>:= IncludesIn(pText);
  if Taken <> nil then Result:= Taken[0].Key;
end;

function UnreadPartOf(const pStore: ISymbolStore; pFileId: Int64; pFirst, pLast: Integer): string;
begin
  Result:= '';
  if (pFirst < 1) or (pLast < pFirst) then Exit;
  var Path: string:= pStore.GetFilePath(pFileId);
  if not TFile.Exists(Path) then Exit;
  var Text: string:= ReadSourceFileText(Path).Replace(#13#10, #10);
  var Lines: TArray<string>:= Text.Split([#10]);
  var Taken: Integer:= FirstIncludeIn(string.Join(#10, Copy(Lines, pFirst - 1, pLast - pFirst + 1)));
  if Taken > 0 then Exit(Format('%s:%d takes in an include file there', [ExtractFileName(Path), pFirst + Taken - 1]));
  var Code: TArray<string>:= BlankedCode(Text).Split([#10]);
  for var Region: TPpRegionRow in pStore.GetPpRegions(pFileId) do
    if not Region.Active then
      for var L: Integer:= Max(pFirst, Region.StartLine) to Min(Min(pLast, Region.EndLine), Length(Code)) do
        if Trim(Code[L - 1]) <> '' then
          Exit(Format('%s:%d stands in a branch left out of this build', [ExtractFileName(Path), L]));
end;

function IndexedSources(const pConn: TFDConnection): TArray<TCsPlace>;
begin
  Result:= nil;
  var Files:= OpenCsQuery(pConn, 'SELECT id, path FROM files ORDER BY path', []);
  try
    while not Files.Eof do
    begin
      var Place: TCsPlace:= Default(TCsPlace);
      Place.FileId:= Files.Fields[0].AsLargeInt;
      Place.Path:= Files.Fields[1].AsString;
      if MatchText(ExtractFileExt(Place.Path), ['.pas', '.dpr', '.dpk', INCLUDE_EXT]) and TFile.Exists(Place.Path) then Result:= Result + [Place];
      Files.Next;
    end;
  finally
    Files.Free;
  end;
end;

function LeftOutIncludes(const pConn: TFDConnection): TArray<TCsPlace>;
const
  CTakesIn = '(?:\{|\(\*)\$(?:I|INCLUDE)\s+(''[^'']+''|[^\s''*}]+)';
begin
  Result:= nil;
  var Known: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    var Todo: TArray<TCsPlace>:= IndexedSources(pConn);
    for var One: TCsPlace in Todo do Known.AddOrSetValue(LowerCase(One.Path), True);
    var Indexed: Integer:= Length(Todo);
    var At: Integer:= 0;
    while At < Length(Todo) do
    begin
      var Source: TCsPlace:= Todo[At];
      Inc(At);
      var Text: string:= ReadSourceFileText(Source.Path);
      if not (ContainsText(Text, '$I ') or ContainsText(Text, '$INCLUDE')) then Continue;
      var Lines: TArray<string>:= Text.Replace(#13#10, #10).Split([#10]);
      var Inside: TArray<Boolean>:= LinesInConditionals(Lines);
      for var L: Integer:= 0 to High(Lines) do
        if Inside[L] or (At > Indexed) then
          for var Hit: TMatch in TNameRegEx.Matches(Lines[L], CTakesIn, [roIgnoreCase]) do
          begin
            var Name: string:= Hit.Groups[1].Value.Replace('''', '').Replace('/', '\');
            if ExtractFileExt(Name) = '' then Name:= Name + '.pas';
            var Taken: TCsPlace:= Source;
            if At <= Indexed then Taken.Line:= L + 1;
            Taken.Path:= PPResolveInclude(Name, ExtractFilePath(Source.Path), True, nil);
            if (Taken.Path = '') or Known.ContainsKey(LowerCase(Taken.Path)) then Continue;
            Known.Add(LowerCase(Taken.Path), True);
            Todo:= Todo + [Taken];
            Result:= Result + [Taken];
          end;
    end;
  finally
    Known.Free;
  end;
end;

function UnreadUses(const pConn: TFDConnection; const pName: string; pDirectives: Boolean): TArray<TCsPlace>;
const
  CAsks = '(?:\{|\(\*)\$(?:IF|ELSEIF)\b';
var
  Word: TNameRegEx;
  Known: TDictionary<string, Boolean>;
  Places: TArray<TCsPlace>;

  { pAll: every line counts, not only the ones in a conditional. }
  procedure Read(const pFile: TCsPlace; pAll: Boolean; const pWhy: string);
  begin
    var Text: string:= ReadSourceFileText(pFile.Path).Replace(#13#10, #10);
    if not ContainsText(Text, pName) then Exit;
    var Lines: TArray<string>:= Text.Split([#10]);
    var Code: TArray<string>:= BlankedCode(Text).Split([#10]);
    var Inside: TArray<Boolean>:= LinesInConditionals(Lines);
    for var L: Integer:= 0 to High(Lines) do
    begin
      if not (pAll or Inside[L]) or Known.ContainsKey(IntToStr(L + 1)) then Continue;
      var Line: string:= Code[L];
      if pDirectives and TNameRegEx.IsMatch(Lines[L], CAsks, [roIgnoreCase]) then Line:= Lines[L];
      for var Hit: TMatch in Word.Matches(Line) do
        if not Known.ContainsKey(Format('%d:%d', [L + 1, Hit.Index])) then
        begin
          var Place: TCsPlace:= pFile;
          Place.Line:= L + 1;
          Place.Why := pWhy;
          Places:= Places + [Place];
          Break;
        end;
    end;
  end;

begin
  Places:= nil;
  Word:= TNameRegEx.Create('(?<!\w)' + TNameRegEx.Escape(pName) + '(?!\w)', [roIgnoreCase]);
  Known:= TDictionary<string, Boolean>.Create;
  try
    for var Source: TCsPlace in IndexedSources(pConn) do
    begin
      LoadKnownPlaces(pConn, Source.FileId, pName, Known);
      var IsInclude: Boolean:= SameText(ExtractFileExt(Source.Path), INCLUDE_EXT);
      Read(Source, IsInclude, if IsInclude then WHY_IN_INCLUDE else WHY_IN_BRANCH);
    end;
    Known.Clear;
    for var Source: TCsPlace in LeftOutIncludes(pConn) do Read(Source, True, WHY_IN_LEFT_OUT);
  finally
    Known.Free;
  end;
  Result:= Places;
end;
function CsTypeFamily(const pType: string): string;
begin
  var T: string:= LowerCase(pType.Replace(' ', ''));
  T:= Copy(T, LastDelimiter('.', T) + 1, MaxInt);
  if MatchStr(T, CNumTypes) then Result:= 'num'
  else if MatchStr(T, CStrTypes) then Result:= 'str'
  else if MatchStr(T, CBoolTypes) then Result:= 'bool'
  else Result:= '';
end;

function CsBareType(const pType: string): string;
begin
  var Lt: Integer:= Pos('<', pType);
  Result:= Trim(if Lt > 0 then Copy(pType, 1, Lt - 1) else pType);
  Result:= Copy(Result, LastDelimiter('.', Result) + 1, MaxInt);
end;

{ A type as two spellings of it are compared; a modifier in front of it does not count. }
function PlainType(const pText: string): string;
begin
  Result:= Trim(pText);
  for var Modifier: string in ['const ', 'var ', 'out ', 'constref '] do
    if StartsText(Modifier, Result) then Result:= Trim(Copy(Result, Length(Modifier) + 1, MaxInt));
  Result:= LowerCase(Result.Replace(' ', '').Replace(#9, '').Replace(#13, '').Replace(#10, ''));
end;

{ `Integer, TPair<A, B>` or `Integer; string` as its types. }
function TypesOf(const pList: string): TArray<string>;
begin
  Result:= nil;
  if Trim(pList) = '' then Exit;
  var Depth: Integer:= 0;
  var From: Integer:= 1;
  for var I: Integer:= 1 to Length(pList) + 1 do
  begin
    if (I <= Length(pList)) and CharInSet(pList[I], ['<', '(', '[']) then Inc(Depth)
    else if (I <= Length(pList)) and CharInSet(pList[I], ['>', ')', ']']) then Dec(Depth);
    if (I <= Length(pList)) and ((Depth > 0) or not CharInSet(pList[I], [',', ';'])) then Continue;
    Result:= Result + [PlainType(Copy(pList, From, I - From))];
    From:= I + 1;
  end;
end;

function FindCsTarget(const pConn: TFDConnection; const pTarget: string; pLine: Integer; out pFound: TCsTarget; out pWhy: string): TCsTargetAnswer;
begin
  pFound:= Default(TCsTarget);
  pWhy:= '';
  var QName: string:= Trim(pTarget);
  var Arity: Integer:= -1;
  var Types: TArray<string>:= nil;
  var Open: Integer:= Pos('(', QName);
  var ByTypes: Boolean:= (Open > 0) and QName.EndsWith(')');
  if ByTypes then
  begin
    Types:= TypesOf(Copy(QName, Open + 1, Length(QName) - Open - 1));
    Arity:= Length(Types);
    QName:= Trim(Copy(QName, 1, Open - 1));
  end;
  var Slash: Integer:= LastDelimiter('/', QName);
  if Slash > 0 then
  begin
    if not TryStrToInt(Copy(QName, Slash + 1, MaxInt), Arity) or ByTypes and (Arity <> Length(Types)) then
    begin
      pWhy:= Format('%s: the part after / must be the parameter count', [pTarget]);
      Exit(ctaBadRequest);
    end;
    QName:= Copy(QName, 1, Slash - 1);
  end;
  var Places: TArray<string>:= nil;
  var Known: TArray<string>:= nil;
  var SameCount: Boolean:= True;
  var FirstCount: Integer:= -1;
  var Q:= OpenCsQuery(pConn, 'SELECT s.id, s.name, s.kind, COALESCE(s.generic_params, ''''), f.path, s.start_line, COALESCE(s.impl_start_line, 0), ' +
    'COALESCE(s.impl_end_line, 0) FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.qualified_name = :a COLLATE NOCASE AND ' +
    's.kind IN (''method'', ''function'', ''procedure'', ''constructor'', ''destructor'') ORDER BY f.path, s.start_line', [QName]);
  try
    while not Q.Eof do
    begin
      var Own: TArray<string>:= nil;
      var P:= OpenCsQuery(pConn, 'SELECT COALESCE(signature, '''') FROM symbols WHERE parent_id = :a AND kind = ''param'' ORDER BY id', [Q.Fields[0].AsLargeInt]);
      try
        while not P.Eof do
        begin
          Own:= Own + [Trim(P.Fields[0].AsString)];
          P.Next;
        end;
      finally
        P.Free;
      end;
      var Fits: Boolean:= (Arity < 0) or (Arity = Length(Own));
      for var I: Integer:= 0 to High(Types) do Fits:= Fits and (PlainType(Own[I]) = Types[I]);
      if pLine > 0 then
        Fits:= Fits and ((pLine = Q.Fields[5].AsInteger) or InRange(pLine, Q.Fields[6].AsInteger, Q.Fields[7].AsInteger));
      var Place: string:= Format('%s:%d (%s)', [ExtractFileName(Q.Fields[4].AsString), Q.Fields[5].AsInteger, string.Join(', ', Own)]);
      Known:= Known + [Place];
      if Fits then
      begin
        Places:= Places + [Place];
        if FirstCount < 0 then FirstCount:= Length(Own);
        SameCount:= SameCount and (FirstCount = Length(Own));
        pFound.Id:= Q.Fields[0].AsLargeInt;
        pFound.Name:= Q.Fields[1].AsString;
        pFound.Kind:= Q.Fields[2].AsString;
        pFound.Generic:= Q.Fields[3].AsString;
        pFound.ParamCount:= Length(Own);
      end;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  if Length(Places) = 1 then Exit(ctaFound);
  if Known = nil then
  begin
    pWhy:= Format('%s: no routine of that name in the index', [pTarget]);
    Exit(ctaNone);
  end;
  if Places = nil then
  begin
    pWhy:= Format('%s%s: no routine of that name in the index has these parameters or that line; there is: %s', [pTarget,
      if pLine > 0 then Format(' --line %d', [pLine]) else '', string.Join('; ', Known)]);
    Exit(ctaNone);
  end;
  pWhy:= Format('%s: %d routines carry that name (%s); add %s--line N, a line of its heading or its body, or its types: "%s(%s)"', [pTarget, Length(Places),
    string.Join('; ', Places), if SameCount then '' else '/N, N = the parameter count, or ', QName, Places[0].Substring(Places[0].IndexOf('(') + 1).TrimRight([')'])]);
  Result:= ctaSeveral;
end;

function HasWordIn(const pText, pWord: string): Boolean;
begin
  for var W in pText.Split([' ', ',', ';', #9]) do
    if SameText(W, pWord) then Exit(True);
  Result:= False;
end;

function TCsFamily.Contains(pId: Int64): Boolean;
begin
  for var M in Members do
    if M.Id = pId then Exit(True);
  Result:= False;
end;

{ Reads one routine symbol; Id = 0 when there is no such symbol. }
function LoadCsMember(const pConn: TFDConnection; pId: Int64): TCsMember;
begin
  Result:= Default(TCsMember);
  var Q:= OpenCsQuery(pConn, 'SELECT s.id, s.qualified_name, s.name, COALESCE(s.parent_id, 0), COALESCE(p.kind, ''''), ' +
    'COALESCE(p.heritage, ''''), COALESCE(s.directives, ''''), COALESCE(s.is_virtual, 0), f.path, f.id, s.start_line, ' +
    'COALESCE(fi.path, f.path), COALESCE(s.impl_start_line, 0), COALESCE(s.impl_end_line, 0), ' +
    '(SELECT COUNT(*) FROM symbols c WHERE c.parent_id = s.id AND c.kind = ''param'') ' +
    'FROM symbols s JOIN files f ON f.id = s.file_id LEFT JOIN files fi ON fi.id = s.impl_file_id ' +
    'LEFT JOIN symbols p ON p.id = s.parent_id WHERE s.id = :a', [pId]);
  try
    if Q.Eof then Exit;
    Result.Id:= Q.Fields[0].AsLargeInt;
    Result.QName:= Q.Fields[1].AsString;
    Result.Name:= Q.Fields[2].AsString;
    Result.ParentId:= Q.Fields[3].AsLargeInt;
    Result.ParentKind:= Q.Fields[4].AsString;
    Result.ParentHeritage:= Q.Fields[5].AsString;
    Result.Directives:= Q.Fields[6].AsString;
    Result.IsVirtual:= Q.Fields[7].AsInteger <> 0;
    Result.Path:= Q.Fields[8].AsString;
    Result.FileId:= Q.Fields[9].AsLargeInt;
    Result.Line:= Q.Fields[10].AsInteger;
    Result.ImplPath:= Q.Fields[11].AsString;
    Result.ImplLine:= Q.Fields[12].AsInteger;
    Result.ImplEnd:= Q.Fields[13].AsInteger;
    Result.ParamCount:= Q.Fields[14].AsInteger;
  finally
    Q.Free;
  end;
end;

function Where(const pM: TCsMember): string;
begin
  Result:= Format('%s (%s:%d)', [pM.QName, ExtractFileName(pM.Path), pM.Line]);
end;

{ The component of pTargetId in dispatch_edges; '' or the reason it cannot be planned. }
function Component(const pConn: TFDConnection; pTargetId: Int64; out pIds: TArray<Int64>): string;
begin
  Result:= '';
  pIds:= nil;
  var Seen:= TDictionary<Int64, Boolean>.Create;
  var Todo:= TList<Int64>.Create;
  try
    Seen.Add(pTargetId, True);
    Todo.Add(pTargetId);
    var I:= 0;
    while I < Todo.Count do
    begin
      var Cur:= Todo[I];
      Inc(I);
      var Q:= OpenCsQuery(pConn, 'SELECT d.base_symbol_id, d.impl_symbol_id, d.kind, d.confidence, b.qualified_name, ' +
        'm.qualified_name FROM dispatch_edges d JOIN symbols b ON b.id = d.base_symbol_id ' +
        'JOIN symbols m ON m.id = d.impl_symbol_id WHERE d.base_symbol_id = :a OR d.impl_symbol_id = :a ' +
        'ORDER BY d.base_symbol_id, d.impl_symbol_id', [Cur]);
      try
        while not Q.Eof do
        begin
          if Q.Fields[3].AsString <> 'certain' then
            Exit(Format('the %s edge %s -> %s is %s, not certain', [Q.Fields[2].AsString, Q.Fields[4].AsString,
              Q.Fields[5].AsString, Q.Fields[3].AsString]));
          var Other:= if Q.Fields[0].AsLargeInt = Cur then Q.Fields[1].AsLargeInt else Q.Fields[0].AsLargeInt;
          if not Seen.ContainsKey(Other) then
          begin
            Seen.Add(Other, True);
            Todo.Add(Other);
          end;
          Q.Next;
        end;
      finally
        Q.Free;
      end;
      if Todo.Count > CMaxFamily then Exit(Format('the family has more than %d members', [CMaxFamily]));
    end;
    pIds:= Todo.ToArray;
  finally
    Todo.Free;
    Seen.Free;
  end;
end;

{ Does an override edge lead up from pId to a base? }
function HasBase(const pConn: TFDConnection; pId: Int64): Boolean;
begin
  var Q:= OpenCsQuery(pConn, 'SELECT COUNT(*) FROM dispatch_edges WHERE impl_symbol_id = :a AND kind = ''override''', [pId]);
  try
    Result:= Q.Fields[0].AsInteger > 0;
  finally
    Q.Free;
  end;
end;

{ A method resolution clause of pM's class that names pM (`procedure IPaint.Paint = DoPaint` for DoPaint): its text and
  line, or ''. The indexer links such a clause by a dispatch edge already (2.0, checked 2026-12-20); this check keeps
  the refusal when an edge is missing. }
function ClauseNaming(const pConn: TFDConnection; const pM: TCsMember): string;
begin
  Result:= '';
  if (pM.ParentId = 0) or (pM.ParentKind <> 'class') then Exit;
  var Q:= OpenCsQuery(pConn, 'SELECT s.name, s.start_line FROM symbols s WHERE s.parent_id = :a AND s.kind = ''method'' ' +
    'AND REPLACE(COALESCE(s.signature, ''''), '' '', '''') = :b COLLATE NOCASE ORDER BY s.start_line LIMIT 1',
    [pM.ParentId, '=' + pM.Name]);
  try
    if not Q.Eof then
      Result:= Format('%s = %s (%s:%d)', [Q.Fields[0].AsString, pM.Name, ExtractFileName(pM.Path), Q.Fields[1].AsInteger]);
  finally
    Q.Free;
  end;
end;

{ get_implementors for one interface member: '' or the reason the family cannot be planned. }
function CheckImplementors(const pStore, pLibrary: ISymbolStore; const pMember: TCsMember;
  const pFamily: TCsFamily; out pVerdict: TCsFamilyVerdict): string;
begin
  Result:= '';
  pVerdict:= cfvOk;
  var Opts:= TImplementorsOptions.Defaults;
  Opts.LibraryStore:= pLibrary;
  var Report: TImplementorsReport;
  try
    Report:= BuildImplementorsReport(pStore, pMember.QName, Opts);
  except
    on E: EImplementorsTarget do
    begin
      pVerdict:= cfvAmbiguous;
      Exit(Format('get_implementors cannot name %s alone (%s)', [pMember.QName, E.Message]));
    end;
  end;
  if Length(Report.Unanswered) > 0 then
  begin
    pVerdict:= cfvOutside;
    Exit(Format('%s implements %s through a method the index does not hold (%s:%d)', [Report.Unanswered[0].ClassQName,
      pMember.QName, ExtractFileName(Report.Unanswered[0].FilePath), Report.Unanswered[0].Line]));
  end;
  if Report.LibraryImplementors > 0 then
  begin
    pVerdict:= cfvOutside;
    Exit(Format('%d library class(es) implement the interface of %s', [Report.LibraryImplementors, pMember.QName]));
  end;
  for var R in Report.Implementors do
  begin
    if R.How = 'delegated' then
    begin
      pVerdict:= cfvMismatch;
      Exit(Format('%s answers %s by delegation (%s)', [R.ClassQName, pMember.QName, R.Via]));
    end;
    var Known:= False;
    for var M in pFamily.Members do
      if SameText(M.QName, R.Method) then Known:= True;
    if not Known then
    begin
      pVerdict:= cfvAmbiguous;
      Exit(Format('get_implementors answers %s for %s with %s, which the dispatch edges do not link', [pMember.QName,
        R.ClassQName, if R.Method = '' then '(nothing)' else R.Method]));
    end;
  end;
end;

{ Fills pFamily.Verdict / Reason from the members. }
procedure Judge(const pStore, pLibrary: ISymbolStore; const pConn: TFDConnection; var pFamily: TCsFamily);
begin
  var T:= pFamily.Members[0];
  for var M in pFamily.Members do
  begin
    if MatchText(M.ParentKind, ['interface', 'dispinterface']) then pFamily.Dispatched:= True;
    for var W in CVirtualWords do
      if HasWordIn(M.Directives, W) then pFamily.Dispatched:= True;
    if M.IsVirtual then pFamily.Dispatched:= True;
  end;
  if Length(pFamily.Members) > 1 then pFamily.Dispatched:= True;
  for var M in pFamily.Members do
  begin
    if not SameText(M.Name, T.Name) then
    begin
      pFamily.Verdict:= cfvMismatch;
      pFamily.Reason:= Format('%s and %s are one family under two names (a method resolution clause)', [Where(T), Where(M)]);
      Exit;
    end;
    if M.ParamCount <> T.ParamCount then
    begin
      pFamily.Verdict:= cfvMismatch;
      pFamily.Reason:= Format('%s has %d parameters, %s %d', [Where(M), M.ParamCount, Where(T), T.ParamCount]);
      Exit;
    end;
    var Clause:= ClauseNaming(pConn, M);
    if Clause <> '' then
    begin
      pFamily.Verdict:= cfvMismatch;
      pFamily.Reason:= Format('%s answers an interface member through the resolution clause %s', [Where(M), Clause]);
      Exit;
    end;
    if HasWordIn(M.Directives, 'override') and not HasBase(pConn, M.Id) then
    begin
      pFamily.Verdict:= cfvOutside;
      pFamily.Reason:= Format('%s overrides a method that is not in the index', [Where(M)]);
      Exit;
    end;
  end;
  for var M in pFamily.Members do
    if MatchText(M.ParentKind, ['interface', 'dispinterface']) then
    begin
      var V: TCsFamilyVerdict;
      var Why:= CheckImplementors(pStore, pLibrary, M, pFamily, V);
      if V <> cfvOk then
      begin
        pFamily.Verdict:= V;
        pFamily.Reason:= Why;
        Exit;
      end;
    end;
end;

function GatherCsFamily(const pStore, pLibrary: ISymbolStore; pTargetId: Int64): TCsFamily;
begin
  Result:= Default(TCsFamily);
  var Conn:= (pStore as TSQLiteSymbolStore).GetConnection;
  var Ids: TArray<Int64>;
  var Why:= Component(Conn, pTargetId, Ids);
  Result.Members:= [LoadCsMember(Conn, pTargetId)];
  if Why <> '' then
  begin
    Result.Dispatched:= True;
    Result.Verdict:= if Why.StartsWith('the family has') then cfvMismatch else cfvAmbiguous;
    Result.Reason:= Why;
    Exit;
  end;
  var Others: TArray<TCsMember>:= nil;
  for var I:= 1 to High(Ids) do
    Others:= Others + [LoadCsMember(Conn, Ids[I])];
  TArray.Sort<TCsMember>(Others, TComparer<TCsMember>.Construct(
    function(const pA, pB: TCsMember): Integer
    begin
      Result:= CompareText(pA.QName, pB.QName);
      if Result = 0 then Result:= pA.Line - pB.Line;
    end));
  Result.Members:= Result.Members + Others;
  Judge(pStore, pLibrary, Conn, Result);
end;

{ ---- TCsUnitClosure ----------------------------------------------------------------------------------------------- }

constructor TCsUnitClosure.Create(const pStore, pLibrary: ISymbolStore);
begin
  inherited Create;
  FConn:= (pStore as TSQLiteSymbolStore).GetConnection;
  if pLibrary is TSQLiteSymbolStore then FLibConn:= (pLibrary as TSQLiteSymbolStore).GetConnection;
  FEdges:= TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  FUnknown:= TObjectDictionary<Int64, TList<TUnitGap>>.Create([doOwnsValues]);
  FOwnUnits:= TDictionary<string, Boolean>.Create;
  FFolders:= TDictionary<string, Boolean>.Create;
  FLibUnits:= TDictionary<string, Boolean>.Create;
  FHosts:= TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  Load;
  LoadHosts;
end;

destructor TCsUnitClosure.Destroy;
begin
  FReader.Free;
  FHosts.Free;
  FLibUnits.Free;
  FFolders.Free;
  FOwnUnits.Free;
  FUnknown.Free;
  FEdges.Free;
  inherited Destroy;
end;

function TCsUnitClosure.IsLibraryUnit(const pName: string): Boolean;
begin
  if FLibConn = nil then Exit(False);
  var Key:= LowerCase(pName);
  if FLibUnits.TryGetValue(Key, Result) then Exit;
  var Args: TArray<Variant>:= [pName];
  var Marks:= ':a';
  for var S in CLibScopes do
  begin
    Marks:= Marks + ', :' + Chr(Ord('a') + Length(Args));
    Args:= Args + [S + '.' + pName];
  end;
  { only placeholders (:a, :b, ...) are concatenated; every value is a parameter }
  var Q:= OpenCsQuery(FLibConn, 'SELECT COUNT(*) FROM symbols WHERE kind = ''unit'' AND name COLLATE NOCASE IN (' + Marks +  // dl:ok sql-injection-concat@1543 -- REVIEWED 2026-12-20 R06: Marks holds generated placeholder names only; the unit names travel as parameters
    ')', Args);
  try
    Result:= Q.Fields[0].AsInteger > 0;
  finally
    Q.Free;
  end;
  FLibUnits.Add(Key, Result);
end;

procedure TCsUnitClosure.Load;

  { one entry for a unit; the one with a path tells more }
  function Listed(const pGap: TUnitGap): Boolean;
  begin
    Result:= False;
    for var I: Integer:= 0 to High(FGaps) do
      if SameText(FGaps[I].UnitName, pGap.UnitName) then
      begin
        if FGaps[I].InPath = '' then FGaps[I]:= pGap;
        Exit(True);
      end;
  end;

begin
  var Q:= OpenCsQuery(FConn, 'SELECT u.file_id, COALESCE(u.target_file_id, 0), u.unit_name, COALESCE(u.in_path, ''''), ' +
    'f.path, u.start_line FROM unit_uses u JOIN files f ON f.id = u.file_id ORDER BY f.path, u.start_line', []);
  try
    while not Q.Eof do
    begin
      var From:= Q.Fields[0].AsLargeInt;
      var Target:= Q.Fields[1].AsLargeInt;
      var Name:= Q.Fields[2].AsString;
      FFolders.AddOrSetValue(LowerCase(ExtractFileDir(Q.Fields[4].AsString)), True);
      FOwnUnits.AddOrSetValue(LowerCase(ChangeFileExt(ExtractFileName(Q.Fields[4].AsString), '')), True);
      var Edges: TList<Int64>;
      if not FEdges.TryGetValue(From, Edges) then
      begin
        Edges:= TList<Int64>.Create;
        FEdges.Add(From, Edges);
      end;
      if Target > 0 then
        Edges.Add(Target)
      else
      begin
        var Lib:= IsLibraryUnit(Name);
        var Gap: TUnitGap;
        Gap.UnitName:= Name;
        Gap.InPath:= Q.Fields[3].AsString;
        Gap.FromPath:= Q.Fields[4].AsString;
        Gap.Line:= Q.Fields[5].AsInteger;
        if not Lib then
        begin
          var OfFile: TList<TUnitGap>;
          if not FUnknown.TryGetValue(From, OfFile) then
          begin
            OfFile:= TList<TUnitGap>.Create;
            FUnknown.Add(From, OfFile);
          end;
          OfFile.Add(Gap);
        end;
        if ((Gap.InPath <> '') or not Lib and (FLibConn <> nil)) and not Listed(Gap) then FGaps:= FGaps + [Gap];
      end;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ An include file has no uses clause of its own: the units that take it in have. }
procedure TCsUnitClosure.LoadHosts;
begin
  var Ids: TDictionary<string, Int64>:= TDictionary<string, Int64>.Create;
  var Q:= OpenCsQuery(FConn, 'SELECT id, path FROM files', []);
  try
    while not Q.Eof do
    begin
      Ids.AddOrSetValue(LowerCase(Q.Fields[1].AsString), Q.Fields[0].AsLargeInt);
      if SameText(ExtractFileExt(Q.Fields[1].AsString), INCLUDE_EXT) then FHosts.Add(Q.Fields[0].AsLargeInt, TList<Int64>.Create);
      Q.Next;
    end;
    FreeAndNil(Q);
    Q:= OpenCsQuery(FConn, 'SELECT key, value FROM schema_meta WHERE key LIKE :a', [FILE_INCLUDES_META_KEY + '%']);
    while not Q.Eof do
    begin
      var Host, Taken: Int64;
      var Hosts: TList<Int64>;
      if Ids.TryGetValue(Copy(Q.Fields[0].AsString, Length(FILE_INCLUDES_META_KEY) + 1, MaxInt), Host) then
        for var Path: string in Q.Fields[1].AsString.Split(['|']) do
          if Ids.TryGetValue(LowerCase(Path), Taken) and (Taken <> Host) and FHosts.TryGetValue(Taken, Hosts) then Hosts.Add(Host);
      Q.Next;
    end;
  finally
    Q.Free;
    Ids.Free;
  end;
end;

{ The file itself for a unit; for an include file the units that take it in, nil when none is known. }
function TCsUnitClosure.HostsOf(pFileId: Int64): TArray<Int64>;
begin
  var Hosts: TList<Int64>;
  if FHosts.TryGetValue(pFileId, Hosts) then Exit(Hosts.ToArray);
  Result:= [pFileId];
end;

function TCsUnitClosure.MayReach(pFrom: Int64; const pTargets: TArray<Int64>; out pWhy: string; out pGaps: TArray<TUnitGap>): Boolean;
begin
  pWhy:= '';
  pGaps:= nil;
  if FLibConn = nil then
  begin
    pWhy:= 'no library store to prove its uses closure';
    Exit(True);
  end;
  var From: TArray<Int64>:= HostsOf(pFrom);
  if From = nil then
  begin
    pWhy:= 'the index knows no unit that takes this include file in';
    Exit(True);
  end;
  var Targets: TArray<Int64>:= nil;
  for var T: Int64 in pTargets do
  begin
    Targets:= Targets + [T];
    Targets:= Targets + HostsOf(T);
  end;
  var Seen:= TDictionary<Int64, Boolean>.Create;
  var Todo:= TList<Int64>.Create;
  try
    for var One: Int64 in From do
      if Seen.TryAdd(One, True) then Todo.Add(One);
    var I:= 0;
    while I < Todo.Count do
    begin
      var Cur:= Todo[I];
      Inc(I);
      for var T in Targets do
        if T = Cur then
        begin
          pWhy:= 'its uses closure reaches the routine''s unit';
          Exit(True);
        end;
      var OfFile: TList<TUnitGap>;
      if FUnknown.TryGetValue(Cur, OfFile) then pGaps:= pGaps + OfFile.ToArray;
      var Edges: TList<Int64>;
      if FEdges.TryGetValue(Cur, Edges) then
        for var E in Edges do
          if not Seen.ContainsKey(E) then
          begin
            Seen.Add(E, True);
            Todo.Add(E);
          end;
    end;
    Result:= False;
  finally
    Todo.Free;
    Seen.Free;
  end;
end;

function TCsUnitClosure.WhyBlocked(const pGaps: TArray<TUnitGap>; const pRoutine: string; const pSearchPath: TArray<string>; pMustFind: Boolean;
  var pNotSeen: TArray<string>): string;
begin
  Result:= '';
  if (pGaps <> nil) and (FReader = nil) then FReader:= TUnitGapReader.Create(FFolders.Keys.ToArray + pSearchPath);
  for var Gap: TUnitGap in pGaps do
  begin
    var Read: string;
    case FReader.Judge(Gap, pRoutine, FOwnUnits, Read) of
      gvMay: Exit(Format('the index does not hold %s, and %s names %s: a call or an override may be there', [Gap.Place, ExtractFileName(Read), pRoutine]));
      gvNotFound:
        begin
          if Gap.InPath <> '' then
            Exit(Format('%s is a unit of the project itself, but %s does not exist; a call or an override may be there', [Gap.Place, Gap.InPath]));
          if pMustFind and (pSearchPath = nil) then
            Exit(Format('the index does not resolve %s, and a call in it could compile with another meaning; pass --project <X.dproj>, so that its folders are searched', [Gap.Place]));
          var Line: string:= Format('%s: not in the index and in no folder of the project; a call or an override there is not changed', [Gap.Place]);
          if not TArray.Contains<string>(pNotSeen, Line) then pNotSeen:= pNotSeen + [Line];
        end;
      gvCannot: ; { read, and it does not name the routine }
    end;
  end;
end;

end.