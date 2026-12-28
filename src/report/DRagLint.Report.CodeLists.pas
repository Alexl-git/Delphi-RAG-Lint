unit DRagLint.Report.CodeLists;

{ The lists of `drag-lint code-list`: names, parameters, help numbers, conditional symbols, texts. Each answers a question a developer
  asks before a clean-up; none is a judgement, so none is a lint rule. Reads the index; two lists also read the sources. }

interface

uses
  DRagLint.Project.OwnRoots
  , DRagLint.Storage.SQLite
  ;

type
  /// <summary>The lists, in the order `code-list all` shows them.</summary>
  TCodeListKind = (clOwnUnit, clVarParams, clUsedOutside, clDuplicateNames, clCalledOnce, clRecursive, clMarked, clConditionals,
    clLiterals, clHelpContexts);

  /// <summary>One line of a list.</summary>
  TCodeListRow = record
    /// <summary>The unit or form file name without folder and extension.</summary>
    UnitName: string;
    /// <summary>Full path of the source file.</summary>
    Path: string;
    /// <summary>1-based line of the declaration or of the first place.</summary>
    Line: Integer;
    /// <summary>What the row is about: a name, a text, a help number.</summary>
    Name: string;
    /// <summary>The kind of the name (function, const, class ..).</summary>
    Kind: string;
    /// <summary>One value for each entry of the list's Columns.</summary>
    Values: TArray<string>;
  end;

  /// <summary>One list with its rows.</summary>
  TCodeList = record
    /// <summary>Which list it is.</summary>
    ListKind: TCodeListKind;
    /// <summary>The keys of the values each row has beside name, kind and place.</summary>
    Columns: TArray<string>;
    /// <summary>The rows, by unit and line.</summary>
    Rows: TArray<TCodeListRow>;
  end;

  /// <summary>Where the lists read.</summary>
  TCodeListSource = record
    /// <summary>The open project index.</summary>
    Store: TSQLiteSymbolStore;
    /// <summary>The folders of the project; files elsewhere are left out.</summary>
    Own: TOwnRoots;
    /// <summary>The project file for its conditional symbols, or ''.</summary>
    ProjectFile: string;
    /// <summary>The only unit to list, or '' for all.</summary>
    UnitName: string;
  end;

const
  /// <summary>The name of each list on the command line.</summary>
  CODE_LIST_NAMES: array[TCodeListKind] of string = ('own-unit', 'var-params', 'used-outside', 'duplicate-names', 'called-once', 'recursive',
    'marked', 'conditionals', 'literals', 'help-contexts');
  /// <summary>What each list holds, in one line.</summary>
  CODE_LIST_TITLES: array[TCodeListKind] of string = (
    'interface names that only their own unit uses: they could move to the implementation section',
    'var parameters that could be out (the routine writes them before it reads them) or const (it never writes them)',
    'names that other units use, with the number of units and places',
    'names that the interface of more than one unit declares',
    'routines that one place of the code calls',
    'routines that call themselves, directly or through other routines',
    'names marked deprecated, experimental, library, platform or inline',
    'conditional symbols: where they are defined and undefined, and where the code asks for them',
    'string constants, resource strings and string literals of the code',
    'help contexts and help keywords of the forms, and the code that sets them');

  /// <summary>The columns that hold a number.</summary>
  CODE_LIST_COUNTS: array[0..7] of string = ('uses', 'units', 'places', 'defined', 'undefined', 'tested', 'routines', 'same_value');

/// <summary>Reads one list.</summary>
/// <param name="ASource">The index, the own folders, the project file and the unit filter.</param>
/// <param name="AKind">The list.</param>
/// <returns>The list; its rows are sorted by unit, line and name. Empty Rows when nothing qualifies.</returns>
/// <remarks>Names are compared without regard to case. A name counts as used by every file that mentions it, so own-unit leaves a name out
/// when in doubt. The index knows one project: a unit that other projects share can be used there.</remarks>
function ReadCodeList(const ASource: TCodeListSource; AKind: TCodeListKind): TCodeList;

/// <summary>True when the index says which declaration a call means.</summary>
/// <param name="AStore">The open project index.</param>
/// <returns>False for an index whose resolve pass did not run: used-outside, called-once and recursive are empty then.</returns>
function KnowsCalls(AStore: TSQLiteSymbolStore): Boolean;

/// <summary>True when somebody else dictates the parameters of a routine.</summary>
/// <param name="AStore">The open project index.</param>
/// <param name="ASymbolId">The routine.</param>
/// <returns>True for a virtual, message, external or published routine, an event handler, a method that an interface has or may have, and
/// a routine that the code passes as a value.</returns>
function SignatureIsFixed(AStore: TSQLiteSymbolStore; ASymbolId: Int64): Boolean;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , System.Generics.Defaults
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Analysis.OutParams
  , DRagLint.Charts.Index
  , DRagLint.Core.Model
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.Config
  , DRagLint.Lint.IfdefUndefined
  , DRagLint.Report.OutEffect
  , DRagLint.V151.Api
  , DRagLint.V154.FLOW
  , DRagLint.V154.FLOW.Support  // dl:unit DRagLint.V154.FLOW.Support accepted -- the rule id belongs to the rule
  ;

const
  C_FILE    = 'fid';
  C_PATH    = 'path';
  C_LINE    = 'line';
  C_NAME    = 'name';
  C_KIND    = 'kind';
  C_USES    = 'uses';
  C_UNITS   = 'units';
  C_PLACES  = 'places';
  C_CALLER  = 'caller';
  C_CALLEE  = 'callee';
  C_SYMBOL  = 'symbol';
  C_ARGS    = 'args';
  COULD_BE  = 'could_be';
  BE_OUT    = 'out';
  BE_CONST  = 'const';

  { the declarations of the interface section that stand in no type }
  SQL_TOP = 'FROM symbols s JOIN symbols u ON u.id = s.parent_id AND u.kind = ''unit'' JOIN files f ON f.id = s.file_id ' +
    'WHERE s.section = ''interface'' AND s.kind IN (''function'', ''procedure'', ''const'', ''var'', ''type'', ''class'', ''record'', ''enum'', ' +
    '''interface'', ''classref'') ';
  SQL_DECL = 'SELECT s.id, s.file_id AS fid, f.path, s.start_line AS line, s.name, s.kind';
  { a class that is declared forward has two rows }
  SQL_NOT_FORWARD = 'AND NOT EXISTS (SELECT 1 FROM symbols t WHERE t.parent_id = s.parent_id AND t.name = s.name COLLATE NOCASE ' +
    'AND t.kind = s.kind AND s.kind IN (''class'', ''interface'') AND t.id > s.id) ';

  { Used by its own implementation section (a routine that calls itself and the bodies of a class do not count), by nothing else: no other
    file mentions the name or a member, no form names it, and the interface section does not need it. Register is called by the IDE.
    The unary plus keeps SQLite on the index of the names: by file the same query took minutes on a large library. }
  SQL_OWN_UNIT = 'WITH top AS (SELECT file_id, MAX(end_line) AS last FROM symbols WHERE section = ''interface'' AND kind <> ''unit'' GROUP BY file_id) ' +
    SQL_DECL + ', (SELECT COUNT(*) FROM refs r LEFT JOIN symbols e ON e.id = r.enclosing_symbol_id ' +
    'WHERE +r.file_id = s.file_id AND r.name_text = s.name COLLATE NOCASE AND +r.start_line > (SELECT t.last FROM top t WHERE t.file_id = s.file_id) ' +
    'AND COALESCE(e.id, 0) <> s.id AND COALESCE(e.parent_id, 0) <> s.id) AS uses ' + SQL_TOP +
    'AND s.name <> ''Register'' AND s.directives NOT LIKE ''%external%'' ' + SQL_NOT_FORWARD +
    'AND NOT EXISTS (SELECT 1 FROM refs r WHERE r.name_text = s.name COLLATE NOCASE AND r.file_id <> s.file_id) ' +
    'AND NOT EXISTS (SELECT 1 FROM refs r WHERE +r.file_id = s.file_id AND r.name_text = s.name COLLATE NOCASE ' +
    'AND +r.start_line <= (SELECT t.last FROM top t WHERE t.file_id = s.file_id) AND NOT (r.start_line BETWEEN s.start_line AND s.end_line)) ' +
    'AND LOWER(s.name) NOT IN (SELECT LOWER(a.ancestor_name) FROM type_ancestors a WHERE a.ancestor_name IS NOT NULL) ' +
    'AND LOWER(s.name) NOT IN (SELECT LOWER(o.name) FROM dfm_objects o WHERE o.name IS NOT NULL) ' +
    'AND LOWER(s.name) NOT IN (SELECT LOWER(o.class_name) FROM dfm_objects o WHERE o.class_name IS NOT NULL) ' +
    'AND NOT EXISTS (SELECT 1 FROM symbols c JOIN refs r ON r.symbol_id = c.id WHERE c.parent_id = s.id AND s.kind NOT IN (''function'', ''procedure'') ' +
    'AND r.file_id <> s.file_id) ' +
    'AND NOT EXISTS (SELECT 1 FROM symbols c JOIN refs r ON r.name_text = c.name COLLATE NOCASE WHERE c.parent_id = s.id AND c.kind = ''enum_value'' ' +
    'AND r.file_id <> s.file_id)';

  SQL_USED_OUTSIDE = SQL_DECL + ', COUNT(DISTINCT r.file_id) AS units, COUNT(*) AS places FROM symbols s JOIN symbols u ON u.id = s.parent_id AND u.kind = ''unit'' ' +
    'JOIN files f ON f.id = s.file_id JOIN refs r ON r.symbol_id = s.id AND r.file_id <> s.file_id WHERE s.section = ''interface'' ' +
    'AND s.kind IN (''function'', ''procedure'', ''const'', ''var'', ''type'', ''class'', ''record'', ''enum'', ''interface'', ''classref'') GROUP BY s.id';

  SQL_DUPLICATES = SQL_DECL + ' ' + SQL_TOP + SQL_NOT_FORWARD + 'AND s.name <> ''Register'' AND EXISTS (SELECT 1 FROM symbols o JOIN symbols p ON p.id = o.parent_id ' +
    'AND p.kind = ''unit'' WHERE o.name = s.name COLLATE NOCASE AND o.section = ''interface'' AND o.file_id <> s.file_id ' +
    'AND o.kind IN (''function'', ''procedure'', ''const'', ''var'', ''type'', ''class'', ''record'', ''enum'', ''interface'', ''classref''))';

  { one call and no other mention of the name, so nothing takes its address or wires it as a handler }
  SQL_CALLED_ONCE = SQL_DECL + ', s.qualified_name AS qname, COALESCE(c.qualified_name, '''') AS caller, cf.path AS cpath, r.start_line AS cline ' +
    'FROM symbols s JOIN files f ON f.id = s.file_id JOIN call_edges e ON e.target_symbol_id = s.id JOIN refs r ON r.id = e.ref_id ' +
    'JOIN files cf ON cf.id = r.file_id LEFT JOIN symbols c ON c.id = r.enclosing_symbol_id ' +
    'WHERE s.kind IN (''function'', ''procedure'', ''method'') AND s.is_virtual = 0 AND s.directives NOT LIKE ''%override%'' ' +
    'AND s.impl_start_line > 0 AND COALESCE(r.enclosing_symbol_id, 0) <> s.id AND e.confidence = ''certain'' ' +
    'AND NOT EXISTS (SELECT 1 FROM refs o WHERE o.name_text = s.name COLLATE NOCASE AND o.id <> r.id) ' +
    'AND NOT EXISTS (SELECT 1 FROM call_edges o WHERE o.target_symbol_id = s.id AND o.ref_id <> r.id) ' +
    'AND NOT EXISTS (SELECT 1 FROM dispatch_edges d WHERE d.impl_symbol_id = s.id)';

  SQL_CALLS = 'SELECT DISTINCT r.enclosing_symbol_id AS caller, e.target_symbol_id AS callee FROM call_edges e JOIN refs r ON r.id = e.ref_id ' +
    'WHERE e.confidence = ''certain'' AND r.enclosing_symbol_id IS NOT NULL AND %s';
  SQL_ROUTINES = SQL_DECL + ', s.qualified_name AS qname FROM symbols s JOIN files f ON f.id = s.file_id ' +
    'WHERE s.kind IN (''function'', ''procedure'', ''method'', ''constructor'', ''destructor'')';

  SQL_MARKED = SQL_DECL + ', s.qualified_name AS qname, s.directives, (SELECT COUNT(*) FROM refs r WHERE r.symbol_id = s.id) AS uses ' +
    'FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.directives <> '''' AND s.kind <> ''param''';

  SQL_DIRECTIVES = 'SELECT p.file_id AS fid, f.path, p.line, LOWER(p.directive) AS kind, COALESCE(p.args, '''') AS args, COALESCE(p.symbol, '''') AS symbol ' +
    'FROM pp_directives p JOIN files f ON f.id = p.file_id WHERE LOWER(p.directive) IN (''define'', ''undef'', ''ifdef'', ''ifndef'', ''if'', ''elseif'') ' +
    'ORDER BY f.path, p.line';

  SQL_LITERALS = 'SELECT l.file_id AS fid, f.path, l.start_line AS line, l.text AS name, l.kind, COALESCE(l.owner_name, '''') AS owner FROM string_literals l ' +
    'JOIN files f ON f.id = l.file_id WHERE l.source = ''pas'' AND l.kind IN (''const'', ''resourcestring'', ''literal'', ''format'') ' +
    'AND TRIM(l.text) <> '''' ORDER BY f.path, l.start_line, l.start_col';

  SQL_HELP_FORMS = 'SELECT p.file_id AS fid, f.path, p.start_line AS line, COALESCE(p.value_text, '''') AS name, p.name AS kind, o.name AS component, ' +
    'o.class_name AS class FROM dfm_properties p JOIN files f ON f.id = p.file_id JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal ' +
    'WHERE p.name IN (''HelpContext'', ''HelpKeyword'')';
  SQL_HELP_CODE = 'SELECT DISTINCT r.file_id AS fid, f.path, r.start_line AS line, r.name_text AS name, ''set in code'' AS kind, ' +
    'COALESCE(c.qualified_name, '''') AS component, '''' AS class FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols c ON c.id = r.enclosing_symbol_id ' +
    'WHERE r.name_text COLLATE NOCASE IN (''HelpContext'', ''HelpKeyword'') AND (r.kind IN (''write'', ''write-through'') OR r.access_mode IN (''write'', ''readwrite''))';

  SQL_VAR_PARAM_FILES = 'SELECT f.id AS fid, f.path, 0 AS line, '''' AS name, '''' AS kind FROM files f WHERE EXISTS (SELECT 1 FROM symbol_extras x ' +
    'WHERE x.file_id = f.id AND x.param_mode = ''var'') ORDER BY f.path';
  { Somebody else dictates the signature: a directive, an event, an interface that has a method of the name or that the index does not know,
    or a place that takes the routine as a value. }
  SQL_FIXED = 'SELECT s.name, COALESCE(s.is_virtual <> 0 ' +
    'OR s.directives LIKE ''%%override%%'' OR s.directives LIKE ''%%message%%'' OR s.directives LIKE ''%%dynamic%%'' OR s.directives LIKE ''%%call%%'' ' +
    'OR s.directives LIKE ''%%external%%'' OR s.modifiers LIKE ''%%published%%'' OR (s.kind = ''method'' AND TRIM(s.modifiers) = '''') OR s.signature LIKE ''%%sender:%%'' ' +
    'OR EXISTS (SELECT 1 FROM type_ancestors a WHERE a.symbol_id = s.parent_id AND a.ordinal > 0 AND a.ancestor_symbol_id IS NULL) ' +
    'OR (p.heritage LIKE ''%%,%%'' AND EXISTS (SELECT 1 FROM symbols m JOIN symbols i ON i.id = m.parent_id AND i.kind = ''interface'' ' +
    'WHERE m.name = s.name COLLATE NOCASE)), 0) AS fixed FROM symbols s LEFT JOIN symbols p ON p.id = s.parent_id WHERE s.id = %d';
  SQL_FORM_NAMES = 'SELECT DISTINCT d.value_text AS name FROM dfm_properties d WHERE d.value_kind = ''ident''';
  { The unary plus: by the line of the reference. A name like Create stands in tens of thousands of places; looking through all of them for each
    of them took half of the time of all rules on the RTL. }
  SQL_NAME_TAKEN = 'SELECT 1 AS taken FROM refs r WHERE r.name_text = %s COLLATE NOCASE AND r.kind <> ''call'' ' +
    'AND NOT EXISTS (SELECT 1 FROM refs c WHERE +c.name_text = r.name_text AND c.kind = ''call'' AND c.file_id = r.file_id ' +
    'AND c.start_line = r.start_line AND +c.start_col = r.start_col) ' +  { Reader.Fill(N) has a row for the call and one for the member }
    'AND NOT EXISTS (SELECT 1 FROM call_edges e WHERE e.ref_id = r.id AND %s) LIMIT 1';

  MARKS: array[0..4] of string = ('deprecated', 'experimental', 'library', 'platform', 'inline');
  DEFINED_TEST = '(?i)\bdefined\s*\(?\s*([a-z_]\w*)';
  GROUP_SYMBOL = 1;

type
  { The routine names that a form file or an expression takes as a value; each name is looked up once. }
  TTakenNames = class
  strict private
    FStore: Pointer;  { compared only: a kept reference would hold the index open after the run }
    FForms: TDictionary<string, Boolean>;
    FTaken: TDictionary<string, Boolean>;
  public
    constructor Create(AStore: TSQLiteSymbolStore);
    destructor Destroy; override;
    function IsTaken(AIndex: TChartsIndex; const AName, AEdges: string): Boolean;
    property Store: Pointer read FStore;
  end;

  { Every place of one conditional symbol. }
  TSymbolPlaces = class
    First: TCodeListRow;
    Defined, Undefined, Tested: Integer;
    UnitNames: TDictionary<string, Boolean>;
    constructor Create(const AFirst: TCodeListRow);
    destructor Destroy; override;
  end;

  { Finds the groups of routines that reach each other (Tarjan). }
  TCallRings = class
  strict private
    FCalls: TObjectDictionary<Integer, TList<Integer>>;
    FNumber: TDictionary<Integer, Integer>;
    FLow: TDictionary<Integer, Integer>;
    FOpen: TList<Integer>;
    FRings: TList<TArray<Integer>>;
    procedure Close(ARoutine: Integer);
    procedure Visit(ARoot: Integer);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(ACaller, ACallee: Integer);
    function Calls(ACaller, ACallee: Integer): Boolean;
    function Rings: TArray<TArray<Integer>>;
  end;

  TCodeListReader = class
  strict private
    FSource: TCodeListSource;
    FIndex: TChartsIndex;
    FRows: TList<TCodeListRow>;
    FOwnFiles: TDictionary<Integer, Boolean>;
    FEdges: string;
    FTaken: TTakenNames;
    FOwnsTaken: Boolean;
    function IsListed(ARow: TIndexRow): Boolean;
    class function RowOf(ARow: TIndexRow; const AValues: TArray<string>): TCodeListRow; static;
    procedure AddAll(const ASql: string; const AColumns: TArray<string>; const ANameColumn: string = C_NAME);
    procedure ReadDuplicates;
    procedure ReadCalledOnce;
    procedure ReadRecursive;
    procedure ReadMarked;
    procedure ReadConditionals;
    procedure ReadLiterals;
    procedure ReadHelp;
    procedure ReadVarParams;
    procedure AddVarParam(const AFile: TCodeListRow; AFileId, ARoutineLine, ALine: Integer; const AName, ACouldBe, ANote: string);
  public
    function IsFixed(ASymbolId: Int64): Boolean;
    constructor Create(const ASource: TCodeListSource);
    destructor Destroy; override;
    function Read(AKind: TCodeListKind): TCodeList;
  end;

var
  GTaken   : TTakenNames;  { of the lint run GTakenRun }
  GTakenRun: Integer;

{ ---- TTakenNames ---- }

constructor TTakenNames.Create(AStore: TSQLiteSymbolStore);
begin
  inherited Create;
  FStore:= AStore;
  FTaken:= TDictionary<string, Boolean>.Create;
end;

destructor TTakenNames.Destroy;
begin
  FTaken.Free;
  FForms.Free;
  inherited;
end;

function TTakenNames.IsTaken(AIndex: TChartsIndex; const AName, AEdges: string): Boolean;
var
  LFound: TObjectList<TIndexRow>;
begin
  var LKey: string:= LowerCase(AName);
  if FTaken.TryGetValue(LKey, Result) then Exit;
  if FForms = nil then
  begin
    FForms:= TDictionary<string, Boolean>.Create;
    LFound:= AIndex.Query(SQL_FORM_NAMES);
    try
      for var LItem: TIndexRow in LFound do FForms.AddOrSetValue(LowerCase(LItem.S(C_NAME)), True);
    finally
      LFound.Free;
    end;
  end;
  Result:= FForms.ContainsKey(LKey);
  if not Result then
  begin
    LFound:= AIndex.Query(Format(SQL_NAME_TAKEN, [QuotedStr(AName), AEdges]));
    try
      Result:= LFound.Count > 0;
    finally
      LFound.Free;
    end;
  end;
  FTaken.Add(LKey, Result);
end;

{ What the lint run has looked up already; outside of a run an object of the caller: AOwned. }
function TakenNamesFor(AStore: TSQLiteSymbolStore; out AOwned: Boolean): TTakenNames;
begin
  AOwned:= V151RunGeneration = 0;
  if AOwned then Exit(TTakenNames.Create(AStore));
  if (GTaken <> nil) and ((GTakenRun <> V151RunGeneration) or (GTaken.Store <> AStore)) then FreeAndNil(GTaken);
  if GTaken = nil then GTaken:= TTakenNames.Create(AStore);
  GTakenRun:= V151RunGeneration;
  Result:= GTaken;
end;

{ ---- TSymbolPlaces ---- }
constructor TSymbolPlaces.Create(const AFirst: TCodeListRow);
begin
  inherited Create;
  First:= AFirst;
  UnitNames:= TDictionary<string, Boolean>.Create;
end;

destructor TSymbolPlaces.Destroy;
begin
  UnitNames.Free;
  inherited;
end;

{ ---- TCallRings ---- }

constructor TCallRings.Create;
begin
  inherited Create;
  FCalls:= TObjectDictionary<Integer, TList<Integer>>.Create([doOwnsValues]);
  FNumber:= TDictionary<Integer, Integer>.Create;
  FLow:= TDictionary<Integer, Integer>.Create;
  FOpen:= TList<Integer>.Create;
  FRings:= TList<TArray<Integer>>.Create;
end;

destructor TCallRings.Destroy;
begin
  FRings.Free;
  FOpen.Free;
  FLow.Free;
  FNumber.Free;
  FCalls.Free;
  inherited;
end;

procedure TCallRings.Add(ACaller, ACallee: Integer);
begin
  var LCallees: TList<Integer>;
  if not FCalls.TryGetValue(ACaller, LCallees) then
  begin
    LCallees:= TList<Integer>.Create;
    FCalls.Add(ACaller, LCallees);
  end;
  LCallees.Add(ACallee);
end;

function TCallRings.Calls(ACaller, ACallee: Integer): Boolean;
begin
  var LCallees: TList<Integer>;
  Result:= FCalls.TryGetValue(ACaller, LCallees) and LCallees.Contains(ACallee);
end;

{ ARoutine is done: when it is the first one of its group, the group is complete. }
procedure TCallRings.Close(ARoutine: Integer);
begin
  if FLow[ARoutine] <> FNumber[ARoutine] then Exit;
  var LFirst: Integer:= FOpen.LastIndexOf(ARoutine);
  var LRing: TArray<Integer>:= Copy(FOpen.ToArray, LFirst, FOpen.Count - LFirst);
  FOpen.DeleteRange(LFirst, FOpen.Count - LFirst);
  for var LMember: Integer in LRing do FLow[LMember]:= MaxInt; { closed: no longer counts for its callers }
  if (Length(LRing) > 1) or Calls(ARoutine, ARoutine) then FRings.Add(LRing);
end;

{ Its own stack instead of recursion: a call chain can be thousands deep. }
procedure TCallRings.Visit(ARoot: Integer);
type
  TStep = TPair<Integer, Integer>; { routine, next callee }
begin
  var LSteps: TStack<TStep>:= TStack<TStep>.Create;
  try
    LSteps.Push(TStep.Create(ARoot, 0));
    while LSteps.Count > 0 do
    begin
      var LStep: TStep:= LSteps.Pop;
      var LRoutine: Integer:= LStep.Key;
      if LStep.Value = 0 then
      begin
        FNumber.Add(LRoutine, FNumber.Count);
        FLow.Add(LRoutine, FNumber[LRoutine]);
        FOpen.Add(LRoutine);
      end;
      var LCallees: TList<Integer>;
      var LNext: Integer:= -1;
      var LAt: Integer:= LStep.Value;
      if FCalls.TryGetValue(LRoutine, LCallees) then
        while (LNext < 0) and (LAt < LCallees.Count) do
        begin
          if not FNumber.ContainsKey(LCallees[LAt]) then LNext:= LCallees[LAt];
          Inc(LAt);
        end;
      if LNext >= 0 then
      begin
        LSteps.Push(TStep.Create(LRoutine, LAt));
        LSteps.Push(TStep.Create(LNext, 0));
        Continue;
      end;
      if LCallees <> nil then
        for var LCallee: Integer in LCallees do
          if FLow[LCallee] < FLow[LRoutine] then FLow[LRoutine]:= FLow[LCallee];
      Close(LRoutine);
    end;
  finally
    LSteps.Free;
  end;
end;

function TCallRings.Rings: TArray<TArray<Integer>>;
begin
  for var LCaller: Integer in FCalls.Keys.ToArray do
    if not FNumber.ContainsKey(LCaller) then Visit(LCaller);
  Result:= FRings.ToArray;
end;

{ ---- TCodeListReader ---- }

constructor TCodeListReader.Create(const ASource: TCodeListSource);
begin
  inherited Create;
  FSource:= ASource;
  FIndex:= TChartsIndex.CreateOn(ASource.Store);
  FRows:= TList<TCodeListRow>.Create;
  FOwnFiles:= TDictionary<Integer, Boolean>.Create;
  FEdges:= CallsOnlyEdgeSql('e', ASource.Store.HasCallEdgeKind);
  FTaken:= TakenNamesFor(ASource.Store, FOwnsTaken);
end;

destructor TCodeListReader.Destroy;
begin
  if FOwnsTaken then FTaken.Free;
  FOwnFiles.Free;
  FRows.Free;
  FIndex.Free;
  inherited;
end;

{ The row stands in a file of the project, and in the unit asked for. }
function TCodeListReader.IsListed(ARow: TIndexRow): Boolean;
begin
  if not FOwnFiles.TryGetValue(ARow.I(C_FILE), Result) then
  begin
    var LPath: string:= ARow.S(C_PATH);
    Result:= FSource.Own.IsOurs(LPath) and
      ((FSource.UnitName = '') or SameText(ChangeFileExt(ExtractFileName(LPath), ''), FSource.UnitName));
    FOwnFiles.Add(ARow.I(C_FILE), Result);
  end;
end;

class function TCodeListReader.RowOf(ARow: TIndexRow; const AValues: TArray<string>): TCodeListRow;
begin
  Result.Path:= ARow.S(C_PATH);
  Result.UnitName:= ChangeFileExt(ExtractFileName(Result.Path), '');
  Result.Line:= ARow.I(C_LINE);
  Result.Name:= ARow.S(C_NAME);
  Result.Kind:= ARow.S(C_KIND);
  Result.Values:= AValues;
end;

{ Every listed row of ASql, with the named columns as its values. }
procedure TCodeListReader.AddAll(const ASql: string; const AColumns: TArray<string>; const ANameColumn: string);
begin
  var LFound: TObjectList<TIndexRow>:= FIndex.Query(ASql);
  try
    for var LItem: TIndexRow in LFound do
    begin
      if not IsListed(LItem) then Continue;
      var LRow: TCodeListRow:= RowOf(LItem, nil);
      LRow.Name:= LItem.S(ANameColumn);
      SetLength(LRow.Values, Length(AColumns));
      for var LColumn: Integer:= 0 to High(AColumns) do LRow.Values[LColumn]:= LItem.S(AColumns[LColumn]);
      FRows.Add(LRow);
    end;
  finally
    LFound.Free;
  end;
end;

{ A row for each declaration; its value names the other units. }
procedure TCodeListReader.ReadDuplicates;
begin
  var LUnits: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create;
  var LFound: TObjectList<TIndexRow>:= FIndex.Query(SQL_DUPLICATES);
  try
    for var LItem: TIndexRow in LFound do
    begin
      if not FSource.Own.IsOurs(LItem.S(C_PATH)) then Continue;
      var LRow: TCodeListRow:= RowOf(LItem, nil);
      var LOthers: TArray<string>;
      if not LUnits.TryGetValue(LowerCase(LRow.Name), LOthers) then LOthers:= nil;
      if not MatchText(LRow.UnitName, LOthers) then LUnits.AddOrSetValue(LowerCase(LRow.Name), LOthers + [LRow.UnitName]);
    end;
    for var LItem: TIndexRow in LFound do
    begin
      if not IsListed(LItem) then Continue;
      var LRow: TCodeListRow:= RowOf(LItem, nil);
      var LOthers: TArray<string>:= nil;
      for var LUnit: string in LUnits[LowerCase(LRow.Name)] do
        if not SameText(LUnit, LRow.UnitName) then LOthers:= LOthers + [LUnit];
      LRow.Values:= [string.Join(', ', LOthers)];
      if LOthers <> nil then FRows.Add(LRow);
    end;
  finally
    LFound.Free;
    LUnits.Free;
  end;
end;

procedure TCodeListReader.ReadCalledOnce;
begin
  var LFound: TObjectList<TIndexRow>:= FIndex.Query(SQL_CALLED_ONCE);
  try
    for var LItem: TIndexRow in LFound do
    begin
      if not IsListed(LItem) then Continue;
      var LRow: TCodeListRow:= RowOf(LItem, [LItem.S(C_CALLER), Format('%s:%d', [ExtractFileName(LItem.S('cpath')), LItem.I('cline')])]);
      LRow.Name:= LItem.S('qname');
      FRows.Add(LRow);
    end;
  finally
    LFound.Free;
  end;
end;

{ A row for each routine of a ring; its value names the calls that lead back to it: "itself" or routines of the ring. }
procedure TCodeListReader.ReadRecursive;
begin
  var LRows: TDictionary<Integer, TCodeListRow>:= TDictionary<Integer, TCodeListRow>.Create;
  var LRings: TCallRings:= TCallRings.Create;
  var LFound: TObjectList<TIndexRow>:= FIndex.Query(SQL_ROUTINES);
  try
    for var LItem: TIndexRow in LFound do
    begin
      if not FSource.Own.IsOurs(LItem.S(C_PATH)) then Continue;
      var LRow: TCodeListRow:= RowOf(LItem, nil);
      LRow.Name:= LItem.S('qname');
      LRows.Add(LItem.I('id'), LRow);
    end;
    FreeAndNil(LFound);
    LFound:= FIndex.Query(Format(SQL_CALLS, [FEdges]));
    for var LItem: TIndexRow in LFound do
      if LRows.ContainsKey(LItem.I(C_CALLER)) and LRows.ContainsKey(LItem.I(C_CALLEE)) then LRings.Add(LItem.I(C_CALLER), LItem.I(C_CALLEE));
    for var LRing: TArray<Integer> in LRings.Rings do
      for var LMember: Integer in LRing do
      begin
        var LThrough: TArray<string>:= if LRings.Calls(LMember, LMember) then ['itself'] else nil;
        for var LOther: Integer in LRing do
          if (LOther <> LMember) and LRings.Calls(LMember, LOther) then LThrough:= LThrough + [LRows[LOther].Name];
        var LRow: TCodeListRow:= LRows[LMember];
        LRow.Values:= [string.Join(', ', LThrough), Length(LRing).ToString];
        if (FSource.UnitName = '') or SameText(LRow.UnitName, FSource.UnitName) then FRows.Add(LRow);
      end;
  finally
    LFound.Free;
    LRings.Free;
    LRows.Free;
  end;
end;

procedure TCodeListReader.ReadMarked;
begin
  var LFound: TObjectList<TIndexRow>:= FIndex.Query(SQL_MARKED);
  try
    for var LItem: TIndexRow in LFound do
    begin
      if not IsListed(LItem) then Continue;
      var LMarks: TArray<string>:= nil;
      for var LMark: string in LItem.S('directives').Split([' ']) do
        if MatchText(LMark, MARKS) then LMarks:= LMarks + [LowerCase(LMark)];
      if LMarks = nil then Continue;
      var LRow: TCodeListRow:= RowOf(LItem, [string.Join(' ', LMarks), LItem.S(C_USES)]);
      LRow.Name:= LItem.S('qname');
      FRows.Add(LRow);
    end;
  finally
    LFound.Free;
  end;
end;

{ One row per symbol. A define reaches only the unit that has it (or includes it), but the list is about the symbol: who asks, who answers. }
procedure TCodeListReader.ReadConditionals;
begin
  var LSymbols: TObjectDictionary<string, TSymbolPlaces>:= TObjectDictionary<string, TSymbolPlaces>.Create([doOwnsValues]);
  var LFound: TObjectList<TIndexRow>:= FIndex.Query(SQL_DIRECTIVES);
  try
    var LTests: TRegEx:= TRegEx.Create(DEFINED_TEST);
    var LInProject: TArray<string>:= if FSource.ProjectFile = '' then nil else TIfdefUndefinedCheck.DprojDefineUnion(FSource.ProjectFile);
    for var LItem: TIndexRow in LFound do
    begin
      if not IsListed(LItem) then Continue;
      var LNames: TArray<string>:= nil;
      if LItem.S(C_SYMBOL) <> '' then LNames:= [LItem.S(C_SYMBOL)]
      else
        for var LMatch: TMatch in LTests.Matches(LItem.S(C_ARGS)) do LNames:= LNames + [LMatch.Groups[GROUP_SYMBOL].Value];
      for var LName: string in LNames do
      begin
        var LPlaces: TSymbolPlaces;
        if not LSymbols.TryGetValue(LowerCase(LName), LPlaces) then
        begin
          var LRow: TCodeListRow:= RowOf(LItem, nil);
          LRow.Name:= LName;
          LPlaces:= TSymbolPlaces.Create(LRow);
          LSymbols.Add(LowerCase(LName), LPlaces);
        end;
        LPlaces.UnitNames.AddOrSetValue(LowerCase(ExtractFileName(LItem.S(C_PATH))), True);
        case IndexText(LItem.S(C_KIND), ['define', 'undef']) of
          0: Inc(LPlaces.Defined);
          1: Inc(LPlaces.Undefined);
        else
          Inc(LPlaces.Tested);
        end;
      end;
    end;
    for var LPlaces: TSymbolPlaces in LSymbols.Values do
    begin
      var LRow: TCodeListRow:= LPlaces.First;
      LRow.Kind:= if TIfdefUndefinedCheck.IsCompilerPredefined(LRow.Name) then 'set by the compiler'
        else if MatchText(LRow.Name, LInProject) then 'set in the project'
        else if LPlaces.Defined = 0 then 'defined nowhere'
        else if LPlaces.Tested = 0 then 'never tested' else 'defined in the code';
      LRow.Values:= [LPlaces.Defined.ToString, LPlaces.Undefined.ToString, LPlaces.Tested.ToString, LPlaces.UnitNames.Count.ToString];
      FRows.Add(LRow);
    end;
  finally
    LFound.Free;
    LSymbols.Free;
  end;
end;

{ One row per text and kind, at its first place. }
procedure TCodeListReader.ReadLiterals;
begin
  var LRowOf: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var LCount: TList<Integer>:= TList<Integer>.Create;
  var LUnits: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var LUnitCount: TList<Integer>:= TList<Integer>.Create;
  var LFound: TObjectList<TIndexRow>:= FIndex.Query(SQL_LITERALS);
  try
    for var LItem: TIndexRow in LFound do
    begin
      if not IsListed(LItem) then Continue;
      var LRow: TCodeListRow:= RowOf(LItem, [LItem.S('owner'), '', '']);
      if LRow.Kind = 'format' then LRow.Kind:= 'literal';
      var LKey: string:= LRow.Kind + #1 + LRow.Values[0] + #1 + LRow.Name;
      var LAt: Integer;
      if not LRowOf.TryGetValue(LKey, LAt) then
      begin
        LAt:= FRows.Add(LRow);
        LRowOf.Add(LKey, LAt);
        LCount.Add(0);
        LUnitCount.Add(0);
      end;
      LCount[LAt]:= LCount[LAt] + 1;
      if LUnits.TryAdd(LowerCase(LRow.Path) + #1 + LKey, True) then LUnitCount[LAt]:= LUnitCount[LAt] + 1;
    end;
    for var LAt: Integer:= 0 to FRows.Count - 1 do
    begin
      var LRow: TCodeListRow:= FRows[LAt];
      LRow.Values:= [LRow.Values[0], LCount[LAt].ToString, LUnitCount[LAt].ToString];
      FRows[LAt]:= LRow;
    end;
  finally
    LFound.Free;
    LUnitCount.Free;
    LUnits.Free;
    LCount.Free;
    LRowOf.Free;
  end;
end;

{ The last value counts the components of all forms that have the same number or keyword. }
procedure TCodeListReader.ReadHelp;
const
  AT_SAME = 2;
begin
  AddAll(SQL_HELP_FORMS, ['component', 'class', C_KIND]);
  var LSame: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var LRow: TCodeListRow in FRows do
    begin
      var LCount: Integer;
      if not LSame.TryGetValue(LowerCase(LRow.Kind + LRow.Name), LCount) then LCount:= 0;
      LSame.AddOrSetValue(LowerCase(LRow.Kind + LRow.Name), LCount + 1);
    end;
    for var LAt: Integer:= 0 to FRows.Count - 1 do
      FRows.List[LAt].Values[AT_SAME]:= LSame[LowerCase(FRows[LAt].Kind + FRows[LAt].Name)].ToString;
  finally
    LSame.Free;
  end;
  AddAll(SQL_HELP_CODE, ['component', 'class', 'class']);
end;

function TCodeListReader.IsFixed(ASymbolId: Int64): Boolean;
begin
  var LFound: TObjectList<TIndexRow>:= FIndex.Query(Format(SQL_FIXED, [ASymbolId]));
  try
    Result:= (LFound.Count > 0) and ((LFound[0].I('fixed') <> 0) or FTaken.IsTaken(FIndex, LFound[0].S(C_NAME), FEdges));
  finally
    LFound.Free;
  end;
end;

procedure TCodeListReader.AddVarParam(const AFile: TCodeListRow; AFileId, ARoutineLine, ALine: Integer; const AName, ACouldBe, ANote: string);
begin
  var LRoutine: TSymbol:= FSource.Store.FindEnclosingRoutineByImpl(AFileId, ARoutineLine);
  if (LRoutine.Id = 0) or ((ACouldBe = BE_OUT) and IsFixed(LRoutine.Id)) then Exit;
  var LRow: TCodeListRow:= AFile;
  LRow.Line:= ALine;
  LRow.Name:= LRoutine.QualifiedName;
  LRow.Kind:= LRoutine.Kind.ToText;
  LRow.Values:= [AName, ACouldBe, ANote];
  FRows.Add(LRow);
end;

{ out: the control flow of each routine. const: the finding of the rule that answers the same question. }
procedure TCodeListReader.ReadVarParams;
begin
  var LFound: TObjectList<TIndexRow>:= FIndex.Query(SQL_VAR_PARAM_FILES);
  try
    for var LItem: TIndexRow in LFound do
    begin
      var LPath: string:= LItem.S(C_PATH);
      if not IsListed(LItem) or not FileExists(LPath) then Continue;
      var LFile: TCodeListRow:= RowOf(LItem, nil);
      var LParsed: TParsedFile:= TAstParseCache.Get(LPath);
      if LParsed.Tree <> nil then
        for var LParam: TOutParam in OutParamCandidates(LParsed.Tree.RootNode, LParsed.Src) do
          AddVarParam(LFile, LItem.I(C_FILE), LParam.RoutineLine, LParam.Line, LParam.Name, BE_OUT,
            OutNote(FSource.Store, LParam.TypeText, LItem.I(C_FILE)));
      for var LFinding: TLintFinding in TV154FLOWRules.CheckFile(TV151FileCtx.Make(LPath, Default(TLintConfig), FSource.Store, LItem.I(C_FILE), nil,
        RULE_VAR_UNWRITTEN)) do
        if LFinding.RuleId = RULE_VAR_UNWRITTEN then
          AddVarParam(LFile, LItem.I(C_FILE), LFinding.StartLine, LFinding.StartLine, LFinding.Message.Split(['"'])[1], BE_CONST, '');
      TAstParseCache.Clear;
    end;
  finally
    LFound.Free;
  end;
end;

function TCodeListReader.Read(AKind: TCodeListKind): TCodeList;
begin
  Result.ListKind:= AKind;
  FRows.Clear;
  case AKind of
    clOwnUnit:
      begin
        Result.Columns:= [C_USES];
        AddAll(SQL_OWN_UNIT, Result.Columns);
        for var LAt: Integer:= FRows.Count - 1 downto 0 do
          if FRows[LAt].Values[0] = '0' then FRows.Delete(LAt); { nobody uses it: unused-public-symbol }
      end;
    clVarParams:
      begin
        Result.Columns:= ['parameter', COULD_BE, 'note'];
        ReadVarParams;
      end;
    clUsedOutside:
      begin
        Result.Columns:= [C_UNITS, C_PLACES];
        AddAll(SQL_USED_OUTSIDE, Result.Columns);
      end;
    clDuplicateNames:
      begin
        Result.Columns:= ['also_in'];
        ReadDuplicates;
      end;
    clCalledOnce:
      begin
        Result.Columns:= [C_CALLER, 'called_at'];
        ReadCalledOnce;
      end;
    clRecursive:
      begin
        Result.Columns:= ['through', 'routines'];
        ReadRecursive;
      end;
    clMarked:
      begin
        Result.Columns:= ['marks', C_USES];
        ReadMarked;
      end;
    clConditionals:
      begin
        Result.Columns:= ['defined', 'undefined', 'tested', C_UNITS];
        ReadConditionals;
      end;
    clLiterals:
      begin
        Result.Columns:= ['constant', C_PLACES, C_UNITS];
        ReadLiterals;
      end;
    clHelpContexts:
      begin
        Result.Columns:= ['component', 'class', 'same_value'];
        ReadHelp;
      end;
  end;
  FRows.Sort(TComparer<TCodeListRow>.Construct(
    function(const ALeft, ARight: TCodeListRow): Integer
    begin
      Result:= CompareText(ALeft.UnitName, ARight.UnitName);
      if Result = 0 then Result:= CompareText(ALeft.Path, ARight.Path);
      if Result = 0 then Result:= ALeft.Line - ARight.Line;
      if Result = 0 then Result:= CompareText(ALeft.Name, ARight.Name);
      if Result = 0 then Result:= CompareText(string.Join(#1, ALeft.Values), string.Join(#1, ARight.Values));
    end));
  Result.Rows:= FRows.ToArray;
end;

function KnowsCalls(AStore: TSQLiteSymbolStore): Boolean;
begin
  var LIndex: TChartsIndex:= TChartsIndex.CreateOn(AStore);
  var LFound: TObjectList<TIndexRow>:= nil;
  try
    LFound:= LIndex.Query('SELECT 1 AS known FROM call_edges LIMIT 1');
    Result:= LFound.Count > 0;
  finally
    LFound.Free;
    LIndex.Free;
  end;
end;

function SignatureIsFixed(AStore: TSQLiteSymbolStore; ASymbolId: Int64): Boolean;
begin
  var LSource: TCodeListSource:= Default(TCodeListSource);
  LSource.Store:= AStore;
  var LReader: TCodeListReader:= TCodeListReader.Create(LSource);
  try
    Result:= LReader.IsFixed(ASymbolId);
  finally
    LReader.Free;
  end;
end;

function ReadCodeList(const ASource: TCodeListSource; AKind: TCodeListKind): TCodeList;
begin
  var LReader: TCodeListReader:= TCodeListReader.Create(ASource);
  try
    Result:= LReader.Read(AKind);
  finally
    LReader.Free;
  end;
end;

initialization

finalization
  GTaken.Free;

end.