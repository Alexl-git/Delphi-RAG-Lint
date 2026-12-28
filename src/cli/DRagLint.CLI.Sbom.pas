unit DRagLint.CLI.Sbom;

{ drag-lint 1.56 -- lane SBOM-1: the `sbom` verb.
  G-49, v1 slice: `sbom --project X.dproj [--out F] [--exe F] [--app-version V] [--db D] [--library-db D]...
  [--catalogue F] [--map F.map] [--bsi [--creator N] [--creator-email A]]` writes a CycloneDX 1.6 JSON document
  (DRagLint.Report.CycloneDx). --map (lane SBOM-2) marks which units of the closure the linker really linked
  (DRagLint.Report.MapFile); --bsi adds the BSI TR-03183-2 fields and names, never invents, what it cannot fill.
  Parses its own flags (like uses-recover and syntax-count): DRagLint.CLI.ParseArgs returns before its flag loop
  for this verb, so the flags, the database resolution and the usage text all live here. The accepted flags are
  in ONE table named SBOM_FLAG_NAMES, so the docs-sync guard (check 9) can read it once INT teaches it this unit.
  DRagLint.CLI.Run dispatches here in one line.

  WHAT IS READ. Every source unit of the project index is in the closure (the index IS the compile closure).
  Each uses row is followed: to a project unit, else to a unit of a library index (and from there
  transitively through that library's own uses rows), else it is a unit without source. A bare name is tried
  with the default unit aliases and then with the project's unit-scope names (DCC_Namespace). Every unit
  also uses System and SysInit, which no uses clause names. Read-only: no index is written.

  WHAT IS NOT READ: without --map the document is the source closure only and says so; with --map it still
  cannot list a DLL or a runtime package, and states that.

  --vex (1.61, lane SBOMVEX) reads a list of known vulnerabilities, each naming its vulnerable routine(s) as
  Unit.Routine or Unit.TType.Method, and states per vulnerability a CycloneDX VEX verdict read from the index.
  Conservative by construction -- it never says "exploitable" or "affected":
    not_affected / code_not_present   -- with --map: no unit of the routine is linked;
    not_affected / code_not_reachable -- no reference by the routine's NAME anywhere in the closure (the project
      index: every file; a library index: the closure's units only), the routine's own body excluded; or
      (1.66, lane SBOM-VEX) every such reference sits in a library routine the caller walk (ReachedFrom) proves
      nothing in the project reaches -- each reference is followed back through the routine that holds it, and
      project code, a reference outside any routine (a unit-level table, an exports clause), a non-routine owner
      (initialization / finalization, a property spec) and a published or dispatch-reached routine all count as
      reachable;
    in_triage                         -- everything else: reachable by the caller walk (the first site and the
      chain are named),
      published (RTTI / form file), reachable by a dispatch no name shows (virtual / override / dynamic /
      message, a destructor, a class operator, an interface implementation; REVFIX-161), no source, not
      declared, not in the closure and no map to prove absence.
  A name match over-approximates the call graph (every overload, every virtual / interface dispatch, every
  method pointer of that name counts), so "not reachable" is never claimed for a routine anything could call by
  name. A call through RTTI by string, GetProcAddress or an exports clause is not seen; the detail says so. }

interface

/// <summary>Runs the `sbom` verb from the process command line.</summary>
/// <returns>0 = document written; 1 = failure (an index, the catalogue or the executable cannot be read,
/// the output cannot be written); 2 = usage error or refusal (no --project, no index for it); 3 = unknown flag.</returns>
/// <remarks>
/// Reads ParamStr(2..ParamCount) itself. The document goes to --out, else to stdout; notes and
/// errors go to stderr. Read-only for every index.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.CLI.HelpText.WriteVerbHelp, DRagLint.CLI.Sbom.Execute, DRagLint.CLI.Sbom.ParseSbomArgs, DRagLint.CLI.Sbom.Usage, DRagLint.Core.CliError.CommandLineWantsJson, DRagLint.Core.CliError.WriteCliError, ParamStr</para>
/// <para>Returns: CExitUnknownFlag; Usage(LError); CExitOk; if LOpts.Project = '' then Usage('give --project &lt;x.dproj&gt;')</para>
/// <seealso cref="DRagLint.CLI.HelpText.WriteVerbHelp"/>
/// <seealso cref="DRagLint.CLI.Sbom.Execute"/>
/// <seealso cref="DRagLint.CLI.Sbom.ParseSbomArgs"/>
/// <seealso cref="DRagLint.CLI.Sbom.Usage"/>
/// <seealso cref="DRagLint.Core.CliError.CommandLineWantsJson"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunSbomVerb: Integer;

implementation

uses
  DRagLint.Sql.WideBind,
  DRagLint.Core.CmdArgs, DRagLint.Core.DirWalk,
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Core.RuleFiles, { RuleDataFile }
  DRagLint.CLI.RenewHint,
  System.SysUtils, System.Classes, System.IOUtils, System.JSON, System.Hash, System.DateUtils,
  System.Generics.Collections, System.Generics.Defaults, System.RegularExpressions, System.StrUtils, FireDAC.Comp.Client, FireDAC.Stan.Param,
  DRagLint.Core.CliError, // dl:unit DRagLint.Core.CliError accepted -- the verb reports an unknown flag with the shared cli_err_unknown_flag text every verb uses; the other CliError consts are other verbs' errors
  DRagLint.Core.Model, // dl:unit DRagLint.Core.Model accepted -- draglint_version is the tool version the SBOM metadata names as its creator; the model unit owns that constant
  DRagLint.Storage.SQLite,
  DRagLint.Storage.Schema, DRagLint.Index.Manifest, DRagLint.CLI.Common, DRagLint.CLI.HelpText,
  DRagLint.CLI.LibraryReady,
  DRagLint.Report.CycloneDx, // dl:unit DRagLint.Report.CycloneDx accepted -- sbom_spec_version / sbom_unknown_supplier are the document-format values the renderer owns; the verb checks and prints the same values
  DRagLint.Report.MapFile, DRagLint.CLI.FontReport, DRagLint.Report.Fonts;

const
  CVerb = 'sbom';
  CExitOk = 0;
  CExitFail = 1;
  CExitUsage = 2;
  CExitUnknownFlag = 3;
  CFirstArg = 2; // ParamStr(1) is the verb
  CProjectDb = 0; // index of the project index in TSbomRun.FIndexes
  CNoFile = 0; // a NULL target_file_id
  CNoLibrary = 'none';
  CCatalogueFile = 'sbom-libraries.json';
  CJsonIndent = 2;
  CDprojMemberPattern = '<DCCReference\s+Include="([^"]+)"';
  CTimestampFormat = 'yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"';
  CEmailPattern = '^[^@\s]+@[^@\s]+\.[^@\s]+$';
  CPeMagic: array[0..1] of Byte = (Ord('M'), Ord('Z'));
  CUsage = 'usage: drag-lint sbom --project <x.dproj> [--output <file.cdx.json>] [--exe <delivered.exe>] ' +
    '[--app-version <v>] [--db <project.sqlite>] [--library-db <db>|none]... [--catalogue <file.json>] ' +
    '[--map <file.map>] [--bsi] [--creator <name>] [--creator-email <address>] [--vex <vulnerabilities.json>] [--fonts]';
  SQL_FILES = 'select id, path from files';
  SQL_USES = 'select file_id, unit_name, target_file_id from unit_uses order by file_id, start_line, start_col';
  SQL_NAMESPACES = 'select distinct value from project_settings where setting = ''DCC_Namespace'' order by ordinal';
  SQL_FINGERPRINT = 'select value from schema_meta where key = ''indexer_fingerprint'''; // the key is DRagLint.Core.Versions.INDEXER_FINGERPRINT_META_KEY
  { Columns: 0 id, 1 modifiers, 2 kind, 3 is_virtual, 4 directives, 5 is_class_method, 6 name, 7 implements edges,
    8 interfaces of the owning type that no symbol of this index declares (REVFIX-161: dispatch the name scan misses). }
  SQL_ROUTINE = 'select s.id, coalesce(s.modifiers, ''''), s.kind, coalesce(s.is_virtual, 0), coalesce(s.directives, ''''), ' +
    'coalesce(s.is_class_method, 0), s.name, ' +
    '(select count(*) from dispatch_edges d where d.impl_symbol_id = s.id and d.kind = ''implements''), ' +
    '(select count(*) from type_ancestors a where a.symbol_id = s.parent_id and a.ordinal > 0 and a.ancestor_symbol_id is null) ' +
    'from symbols s where s.file_id = :f and s.qualified_name = :q collate nocase ' +
    'and s.kind in (''function'', ''procedure'', ''method'', ''constructor'', ''destructor'')';
  { Delphi class operator names (incl. the managed-record hooks): a class method so named is invoked by an operator
    symbol or by the compiler, never by its name. }
  CVexOperatorNames: array[0..32] of string = ('Implicit', 'Explicit', 'Negative', 'Positive', 'Inc', 'Dec',
    'LogicalNot', 'Trunc', 'Round', 'In', 'Equal', 'NotEqual', 'GreaterThan', 'GreaterThanOrEqual', 'LessThan',
    'LessThanOrEqual', 'Add', 'Subtract', 'Multiply', 'Divide', 'IntDivide', 'Modulus', 'LeftShift', 'RightShift',
    'LogicalAnd', 'LogicalOr', 'LogicalXor', 'BitwiseAnd', 'BitwiseOr', 'BitwiseXor', 'Initialize', 'Finalize',
    'Assign');
  CVexDispatchDirectives = '\b(virtual|dynamic|override|abstract|message)\b';
  SQL_NAME_REFS = 'select r.file_id, f.path, r.start_line, coalesce(r.enclosing_symbol_id, 0) from refs r ' +
    'join files f on f.id = r.file_id where r.name_text = :n collate nocase order by f.path, r.start_line';
  CVexStateNotAffected = 'not_affected';
  CVexStateTriage = 'in_triage';
  CVexNotReachable = 'code_not_reachable';
  CVexNotPresent = 'code_not_present';
  CVexPublished = 'published';
  CVexRoot = 'vulnerabilities';
  CVexId = 'id';
  CVexSource = 'source';
  CVexSourceName = 'name';
  CVexSourceUrl = 'url';
  CVexDescription = 'description';
  CVexRoutines = 'routines';
  CVexMethod = 'Method: drag-lint name match over the source closure, each reference followed back through the ' +
    'routine that holds it until project code or a published, dispatch-reached or non-routine owner is found; ' +
    'a call through RTTI by string, GetProcAddress or an exports clause is not seen.';
  { 1.66 SBOM-VEX: the owner of a reference, and the routine rows the caller walk may pass through. }
  SQL_ENCLOSING = 'select coalesce(s.kind, ''''), coalesce(s.qualified_name, ''''), s.file_id from symbols s where s.id = :id';
  CVexRoutineKinds: array[0..4] of string = ('function', 'procedure', 'method', 'constructor', 'destructor');
  /// <summary>The most routines the --vex caller walk visits per vulnerable routine; past it the routine reads
  /// in_triage (a walk cut short proves nothing).</summary>
  CVexWalkLimit = 500;
  CVexDeadNamed = 5; { dead callers named in a code_not_reachable detail; the rest are counted }
  /// <summary>The members a --vex row may carry; any other member is an error (a typo never disables a row).</summary>
  VEX_ROW_MEMBERS: array[0..3] of string = (CVexId, CVexSource, CVexDescription, CVexRoutines);
  /// <summary>The units every Delphi unit uses without naming them.</summary>
  IMPLICIT_UNITS: array[0..1] of string = ('System', 'SysInit');
  /// <summary>File extensions that are units of a closure; every other files row (.inc, .dfm, .hpp) is skipped.</summary>
  UNIT_EXTENSIONS: array[0..3] of string = ('.pas', '.dpr', '.dpk', '.pp');
  /// <summary>Delphi's default project unit-scope list, tried in order when the index stores none.</summary>
  DEFAULT_UNIT_SCOPES: array[0..18] of string = ('Winapi', 'System.Win', 'Data.Win', 'Datasnap.Win',
    'Web.Win', 'Soap.Win', 'Xml.Win', 'Bde', 'System', 'Xml', 'Data', 'Datasnap', 'Web', 'Soap', 'Vcl',
    'Vcl.Imaging', 'Vcl.Touch', 'Vcl.Samples', 'Vcl.Shell');
  /// <summary>The unit aliases the Delphi targets add on Windows (CodeGear.Common.Targets, Studio 37.0), alias then target.</summary>
  DEFAULT_UNIT_ALIASES: array[0..6, 0..1] of string = (
    ('Generics.Collections', 'System.Generics.Collections'), ('Generics.Defaults', 'System.Generics.Defaults'),
    ('WinTypes', 'Winapi.Windows'), ('WinProcs', 'Winapi.Windows'),
    ('DbiTypes', 'BDE'), ('DbiProcs', 'BDE'), ('DbiErrs', 'BDE'));

type
  /// <summary>The flags sbom accepts.</summary>
  TSbomFlag = (sfProject, sfOut, sfExe, sfAppVersion, sfDb, sfLibraryDb, sfCatalogue, sfMap, sfBsi, sfCreator,
    sfCreatorEmail, sfHelp, sfOutputEncoding, sfOutput, sfVex, sfFonts);

const
  /// <summary>The spelling of each flag: the verb's whole accepted-flag set (docs-sync check 9 reads this table).</summary>
  SBOM_FLAG_NAMES: array[TSbomFlag] of string = ('--project', '--out', '--exe', '--app-version', '--db',
    '--library-db', '--catalogue', '--map', '--bsi', '--creator', '--creator-email', '--help', '--output-encoding', '--output',
    '--vex', '--fonts');
  /// <summary>The flags that take the next token as their value.</summary>
  SBOM_VALUE_FLAGS = [sfProject, sfOut, sfExe, sfAppVersion, sfDb, sfLibraryDb, sfCatalogue, sfMap, sfCreator,
    sfCreatorEmail, sfOutputEncoding, sfOutput, sfVex];

type
  /// <summary>The parsed flags of one sbom run.</summary>
  TSbomOptions = record
    Project   : string;
    OutPath   : string;
    ExePath   : string;
    AppVersion: string;
    DbPath    : string;
    LibraryDbs: TArray<string>;
    NoLibrary : Boolean;
    Catalogue : string;
    MapPath   : string;
    Bsi       : Boolean;
    Creator   : string;
    CreatorEmail: string;
    ShowHelp  : Boolean;
    VexPath   : string;
    Fonts     : Boolean;
  end;

  /// <summary>One row of the --vex input: a known vulnerability and its vulnerable routines.</summary>
  TVexInput = record
    Id         : string;
    SourceName : string;
    SourceUrl  : string;
    Description: string;
    Routines   : TArray<string>;
  end;

  /// <summary>The verdict for one vulnerable routine, weakest claim last.</summary>
  TRoutineVerdict = (rvNotPresent, rvNotReachable, rvTriage);

  /// <summary>One uses row: the name as written and the file it is bound to (CNoFile = unbound).</summary>
  TUseRow = record
    Name  : string;
    Target: Int64;
  end;

  /// <summary>The unit files and uses rows of one index, read once.</summary>
  TSbomIndex = class
  private
    FDbPath     : string;
    FFingerprint: string;
    FPaths      : TDictionary<Int64, string>;
    FNames      : TDictionary<string, Int64>;
    FUseRows    : TObjectDictionary<Int64, TList<TUseRow>>;
    FNamespaces : TArray<string>;
  public
    constructor Create(const pDbPath: string);
    destructor Destroy; override;
    /// <summary>The index file this was read from.</summary>
    property DbPath: string read FDbPath;
    /// <summary>The indexer fingerprint (names the platform), '' when the index stores none.</summary>
    property Fingerprint: string read FFingerprint write FFingerprint;
    /// <summary>Unit file id to full path.</summary>
    property Paths: TDictionary<Int64, string> read FPaths;
    /// <summary>Lower-cased unit name to file id; the first file of a name wins.</summary>
    property Names: TDictionary<string, Int64> read FNames;
    /// <summary>Unit file id to its uses rows, in source order. Owns the lists.</summary>
    property UseRows: TObjectDictionary<Int64, TList<TUseRow>> read FUseRows;
    /// <summary>The project's unit-scope names (DCC_Namespace), in order.</summary>
    property Namespaces: TArray<string> read FNamespaces write FNamespaces;
  end;

  /// <summary>A unit waiting for its uses rows to be followed.</summary>
  TPending = record
    Index : Integer;
    FileId: Int64;
    UnitNo: Integer;
  end;

  /// <summary>One reference by name in the closure (--vex): the index it is in, the routine that holds it
  /// (0 = none: a unit-level table, an exports clause) and its site as the document shows it.</summary>
  TNameRef = record
    Index    : Integer;
    Enclosing: Int64;
    Site     : string;
  end;

  /// <summary>One routine of the --vex caller walk: its index, its symbol ids, its qualified name and the node
  /// whose reference led to it (-1 = the vulnerable routine itself).</summary>
  TReachNode = record
    Index : Integer;
    Ids   : TArray<Int64>;
    QName : string;
    Parent: Integer;
  end;

  /// <summary>The state of one run: the indexes read, and the model being filled.</summary>
  TSbomRun = class
  private
    FOpts      : TSbomOptions;
    FIndexes   : TObjectList<TSbomIndex>;
    FModel     : TSbomModel;
    FKnown     : TDictionary<string, Integer>;
    FQueue     : TQueue<TPending>;
    FScopes    : TArray<string>;
    FProjectDir: string;
    FMembers   : TDictionary<string, Boolean>;
    FUnitFiles : TDictionary<Integer, TPending>;
    function IsFirstParty(const pPath: string): Boolean;
    function FileUnit(pIndex: Integer; pFileId: Int64): Integer;
    function SourcelessUnit(const pName: string): Integer;
    function FindByName(pOwnIndex: Integer; const pName: string; out pIndex: Integer; out pFileId: Int64): Boolean;
    function ResolveName(pOwnIndex: Integer; const pName: string): Integer;
    procedure Follow(const pNode: TPending);
    procedure ReadMembers;
    function SitePath(const pPath: string): string;
    function ClosureUnit(const pQName: string; out pUnitName: string): Integer;
    function JudgeAbsent(const pQName: string; out pWhy: string): TRoutineVerdict;
    function JudgeRoutine(const pQueries: TObjectList<TFDQuery>; const pQName: string; out pUnitNo: Integer;
      out pWhy: string): TRoutineVerdict;
    function ReadRefs(const pQueries: TObjectList<TFDQuery>; const pName: string): TArray<TNameRef>;
    function ReachedFrom(const pQueries: TObjectList<TFDQuery>; const pStart: TReachNode; out pDead: string): string;
  public
    constructor Create(const pOpts: TSbomOptions);
    destructor Destroy; override;
    function LoadIndex(const pDbPath: string; out pError: string): Boolean;
    procedure Walk;
    procedure AnalyseVex(const pRows: TArray<TVexInput>);
    property Model: TSbomModel read FModel;
    property Indexes: TObjectList<TSbomIndex> read FIndexes;
  end;

constructor TSbomIndex.Create(const pDbPath: string);
begin
  inherited Create;
  FDbPath:= pDbPath;
  FPaths:= TDictionary<Int64, string>.Create;
  FNames:= TDictionary<string, Int64>.Create;
  FUseRows:= TObjectDictionary<Int64, TList<TUseRow>>.Create([doOwnsValues]);
end;

destructor TSbomIndex.Destroy;
begin
  FUseRows.Free;
  FNames.Free;
  FPaths.Free;
  inherited;
end;

function IsUnitPath(const pPath: string): Boolean;
var
  LExt, LKnown: string;
begin
  LExt:= LowerCase(ExtractFileExt(pPath));
  for LKnown in UNIT_EXTENSIONS do
    if LExt = LKnown then
      Exit(True);
  Result:= False;
end;

{ Opens pSql on pQuery, calls pOnRow once per row, and closes the dataset whatever happens. }
procedure ReadRows(const pQuery: TFDQuery; const pSql: string; const pOnRow: TProc);
begin
  pQuery.Open(pSql);
  try
    while not pQuery.Eof do
    begin
      pOnRow();
      pQuery.Next;
    end;
  finally
    pQuery.Close;
  end;
end;

{ The unit files, uses rows, unit-scope names and fingerprint of pQuery's connection, into pIndex. }
procedure ReadIndexRows(const pQuery: TFDQuery; const pIndex: TSbomIndex);
begin
  ReadRows(pQuery, SQL_FILES,
    procedure
    var
      LName: string;
    begin
      if not IsUnitPath(pQuery.Fields[1].AsString) then
        Exit;
      pIndex.Paths.AddOrSetValue(pQuery.Fields[0].AsLargeInt, pQuery.Fields[1].AsString);
      LName:= LowerCase(TPath.GetFileNameWithoutExtension(pQuery.Fields[1].AsString));
      if not pIndex.Names.ContainsKey(LName) then
        pIndex.Names.Add(LName, pQuery.Fields[0].AsLargeInt);
    end);
  ReadRows(pQuery, SQL_USES,
    procedure
    var
      LRow: TUseRow;
      LFileId: Int64;
      LList: TList<TUseRow>;
    begin
      LFileId:= pQuery.Fields[0].AsLargeInt;
      if not pIndex.Paths.ContainsKey(LFileId) then
        Exit;
      if not pIndex.UseRows.TryGetValue(LFileId, LList) then
      begin
        LList:= TList<TUseRow>.Create;
        pIndex.UseRows.Add(LFileId, LList);
      end;
      LRow.Name:= pQuery.Fields[1].AsString;
      LRow.Target:= if pQuery.Fields[2].IsNull then CNoFile else pQuery.Fields[2].AsLargeInt;
      LList.Add(LRow);
    end);
  ReadRows(pQuery, SQL_NAMESPACES,
    procedure
    begin
      pIndex.Namespaces:= pIndex.Namespaces + [pQuery.Fields[0].AsString];
    end);
  ReadRows(pQuery, SQL_FINGERPRINT,
    procedure
    begin
      pIndex.Fingerprint:= pQuery.Fields[0].AsString;
    end);
end;

constructor TSbomRun.Create(const pOpts: TSbomOptions);
begin
  inherited Create;
  FOpts:= pOpts;
  FIndexes:= TObjectList<TSbomIndex>.Create(True);
  FModel:= TSbomModel.Create;
  FKnown:= TDictionary<string, Integer>.Create;
  FQueue:= TQueue<TPending>.Create;
  FMembers:= TDictionary<string, Boolean>.Create;
  FUnitFiles:= TDictionary<Integer, TPending>.Create;
  FProjectDir:= IncludeTrailingPathDelimiter(ExtractFileDir(pOpts.Project));
end;

destructor TSbomRun.Destroy;
begin
  FUnitFiles.Free;
  FMembers.Free;
  FQueue.Free;
  FKnown.Free;
  FModel.Free;
  FIndexes.Free;
  inherited;
end;

function TSbomRun.LoadIndex(const pDbPath: string; out pError: string): Boolean;
var
  LStore: TSQLiteSymbolStore;
  LQuery: TFDQuery;
  LIndex: TSbomIndex;
  LFound, LExpected: Integer;
begin
  pError:= '';
  if not FileExists(pDbPath) then
  begin
    pError:= 'index not found: ' + pDbPath;
    Exit(False);
  end;
  LIndex:= TSbomIndex.Create(pDbPath);
  try
    try
      LStore:= TSQLiteSymbolStore.Create(pDbPath, {AReadOnly=}True);
      try
        LStore.IsSchemaCurrent(LFound, LExpected);
        if not IsSchemaReadable(LFound) then
        begin
          pError:= 'cannot read index ' + pDbPath + ': ' + SchemaUnreadableReason(LFound);
          Exit(False);
        end;
        LQuery:= TFDQuery.Create(nil);
        try
          LQuery.Connection:= LStore.GetConnection;
          ReadIndexRows(LQuery, LIndex);
        finally
          LQuery.Free;
        end;
      finally
        LStore.Free;
      end;
      FIndexes.Add(LIndex);
      LIndex:= nil; { owned by FIndexes now }
      Result:= True;
    except
      on E: Exception do
      begin
        pError:= 'cannot read index ' + pDbPath + ': ' + E.Message;
        Result:= False;
      end;
    end;
  finally
    LIndex.Free;
  end;
end;

{ The files the .dproj lists (DCCReference), as lower-cased full paths: first-party wherever they lie. }
procedure TSbomRun.ReadMembers;
var
  LMatch: TMatch;
begin
  for LMatch in TRegEx.Matches(TSourceFile.ReadAllText(FOpts.Project), CDprojMemberPattern, [roIgnoreCase]) do
    FMembers.AddOrSetValue(LowerCase(ExpandFileName(FProjectDir + LMatch.Groups[1].Value)), True);
end;

function TSbomRun.IsFirstParty(const pPath: string): Boolean;
begin
  Result:= pPath.StartsWith(FProjectDir, True) or FMembers.ContainsKey(LowerCase(pPath));
end;

function TSbomRun.FileUnit(pIndex: Integer; pFileId: Int64): Integer;
var
  LKey, LPath: string;
  LNode: TPending;
begin
  LKey:= Format('%d:%d', [pIndex, pFileId]);
  if FKnown.TryGetValue(LKey, Result) then
    Exit;
  LPath:= FIndexes[pIndex].Paths[pFileId];
  Result:= if pIndex = CProjectDb
    then FModel.AddUnit(TPath.GetFileNameWithoutExtension(LPath), LPath, suoProject, IsFirstParty(LPath))
    else FModel.AddUnit(TPath.GetFileNameWithoutExtension(LPath), LPath, suoLibrary, False);
  FKnown.Add(LKey, Result);
  LNode.Index:= pIndex;
  LNode.FileId:= pFileId;
  LNode.UnitNo:= Result;
  FQueue.Enqueue(LNode);
  FUnitFiles.Add(Result, LNode);
end;

function TSbomRun.SourcelessUnit(const pName: string): Integer;
var
  LKey: string;
begin
  LKey:= 's:' + LowerCase(pName);
  if not FKnown.TryGetValue(LKey, Result) then
  begin
    Result:= FModel.AddUnit(pName, '', suoSourceless, False);
    FKnown.Add(LKey, Result);
  end;
end;

{ A unit file named pName: in the index that asks first, then in the project index, then in the libraries. }
function TSbomRun.FindByName(pOwnIndex: Integer; const pName: string; out pIndex: Integer;
  out pFileId: Int64): Boolean;
var
  I: Integer;
  LKey: string;
begin
  LKey:= LowerCase(pName);
  pIndex:= pOwnIndex;
  if FIndexes[pOwnIndex].Names.TryGetValue(LKey, pFileId) then
    Exit(True);
  for I:= 0 to FIndexes.Count - 1 do
    if (I <> pOwnIndex) and FIndexes[I].Names.TryGetValue(LKey, pFileId) then
    begin
      pIndex:= I;
      Exit(True);
    end;
  Result:= False;
end;

function TSbomRun.ResolveName(pOwnIndex: Integer; const pName: string): Integer;
var
  I, LIndex: Integer;
  LFileId: Int64;
  LName, LScope: string;
begin
  LName:= pName;
  for I:= Low(DEFAULT_UNIT_ALIASES) to High(DEFAULT_UNIT_ALIASES) do
    if SameText(DEFAULT_UNIT_ALIASES[I, 0], pName) then
      LName:= DEFAULT_UNIT_ALIASES[I, 1];
  if FindByName(pOwnIndex, LName, LIndex, LFileId) then
    Exit(FileUnit(LIndex, LFileId));
  for LScope in FScopes do
    if FindByName(pOwnIndex, LScope + '.' + LName, LIndex, LFileId) then
      Exit(FileUnit(LIndex, LFileId));
  Result:= SourcelessUnit(LName);
end;

procedure TSbomRun.Follow(const pNode: TPending);
var
  LIndex: TSbomIndex;
  LList: TList<TUseRow>;
  LRow: TUseRow;
  LTarget: Integer;
  LImplicit: string;
begin
  LIndex:= FIndexes[pNode.Index];
  if LIndex.UseRows.TryGetValue(pNode.FileId, LList) then
    for LRow in LList do
    begin
      LTarget:= if (LRow.Target <> CNoFile) and LIndex.Paths.ContainsKey(LRow.Target)
        then FileUnit(pNode.Index, LRow.Target)
        else ResolveName(pNode.Index, LRow.Name);
      if LTarget <> pNode.UnitNo then
        FModel.AddEdge(pNode.UnitNo, LTarget);
    end;
  for LImplicit in IMPLICIT_UNITS do
  begin
    LTarget:= ResolveName(pNode.Index, LImplicit);
    if LTarget <> pNode.UnitNo then
      FModel.AddEdge(pNode.UnitNo, LTarget);
  end;
end;

procedure TSbomRun.Walk;
var
  LFileId: Int64;
  LIds: TArray<Int64>;
  LScope: string;
begin
  ReadMembers;
  FScopes:= FIndexes[CProjectDb].Namespaces;
  if Length(FScopes) = 0 then
    for LScope in DEFAULT_UNIT_SCOPES do
      FScopes:= FScopes + [LScope];
  { Every unit file of the project index is in the closure, in path order: an id order is stable within one
    database only (1.71 IDORDER). }
  var LPaths:= FIndexes[CProjectDb].Paths;
  LIds:= LPaths.Keys.ToArray;
  TArray.Sort<Int64>(LIds, TComparer<Int64>.Construct(
    function(const pLeft, pRight: Int64): Integer
    begin
      Result:= CompareText(LPaths[pLeft], LPaths[pRight]);
    end));
  for LFileId in LIds do
    FileUnit(CProjectDb, LFileId);
  while FQueue.Count > 0 do
    Follow(FQueue.Dequeue);
end;

{ ---- --vex: one verdict per known vulnerability ---- }

{ The closure unit the longest dot-prefix of pQName names (pUnitName = that prefix); -1 when none does. }
function TSbomRun.ClosureUnit(const pQName: string; out pUnitName: string): Integer;
var
  LCut, I: Integer;
begin
  pUnitName:= '';
  LCut:= pQName.LastIndexOf('.');
  while LCut > 0 do
  begin
    for I:= 0 to FModel.Units.Count - 1 do
      if SameText(FModel.Units[I].Name, pQName.Substring(0, LCut)) then
      begin
        pUnitName:= FModel.Units[I].Name;
        Exit(I);
      end;
    LCut:= pQName.LastIndexOf('.', LCut - 1);
  end;
  Result:= -1;
end;

{ The verdict for a routine whose unit is in no closure: only a linker map can prove it absent. }
function TSbomRun.JudgeAbsent(const pQName: string; out pWhy: string): TRoutineVerdict;
var
  LCut: Integer;
begin
  if FModel.MapFile = '' then
  begin
    pWhy:= 'no unit of it is in the source closure; pass --map to prove it is not linked';
    Exit(rvTriage);
  end;
  LCut:= pQName.LastIndexOf('.');
  while LCut > 0 do
  begin
    if FModel.LinkedUnits.IndexOf(pQName.Substring(0, LCut)) >= 0 then
    begin
      pWhy:= 'unit ' + pQName.Substring(0, LCut) + ' is linked but in no indexed source';
      Exit(rvTriage);
    end;
    LCut:= pQName.LastIndexOf('.', LCut - 1);
  end;
  pWhy:= 'no unit of it is in the source closure or linked by ' + FModel.MapFile;
  Result:= rvNotPresent;
end;

{ A call site as the document shows it: relative to the project folder when under it, else the file name only
  (an SBOM is handed to customers; the build machine's folders are not theirs to read). }
function TSbomRun.SitePath(const pPath: string): string;
begin
  Result:= if pPath.StartsWith(FProjectDir, True) then pPath.Substring(Length(FProjectDir)) else ExtractFileName(pPath);
end;

{ Why a routine row of SQL_ROUTINE (pQuery on that row) is reachable by a dispatch no name reference shows,
  or '' when nothing marks it so. REVFIX-161: before it, only published routines were demoted, so a virtual /
  override / dynamic / message method, a destructor (reached through Free), a class operator and an interface
  implementation read not_affected whenever no reference named them -- a false assurance. A property accessor
  needs no row here: its property's read / write spec is a reference by name. }
function DispatchReach(const pQuery: TFDQuery): string;
begin
  Result:= '';
  if SameText(pQuery.Fields[2].AsString, 'destructor') then
    Result:= 'destructor: reached through Free / FreeAndNil, which the name scan cannot see'
  else if (pQuery.Fields[3].AsInteger <> 0) or TRegEx.IsMatch(pQuery.Fields[4].AsString, CVexDispatchDirectives, [roIgnoreCase]) then
    Result:= 'virtual / override / dynamic / message method: reachable through dispatch the name scan cannot see'
  else if (pQuery.Fields[5].AsInteger <> 0) and MatchText(pQuery.Fields[6].AsString, CVexOperatorNames) then
    Result:= 'class operator: invoked by an operator symbol, not by its name'
  else if pQuery.Fields[7].AsInteger > 0 then
    Result:= 'implements an interface method: reachable through the interface'
  else if pQuery.Fields[8].AsInteger > 0 then
    Result:= 'its type implements an interface no index read declares: may be reached through that interface';
end;

{ The rows of routine pQName in file pFileId (SQL_ROUTINE on pQuery): its symbol ids ([] = not declared), whether
  one is published, and why dispatch reaches it ('' = nothing marks it so). }
function ReadRoutine(const pQuery: TFDQuery; pFileId: Int64; const pQName: string; out pPublished: Boolean;
  out pDispatch: string): TArray<Int64>;
begin
  Result:= nil;
  pPublished:= False;
  pDispatch:= '';
  pQuery.SQL.Text:= SQL_ROUTINE;
  pQuery.ParamByName('f').AsLargeInt:= pFileId;
  BindText(pQuery.ParamByName('q'), pQName);
  pQuery.Open;
  try
    while not pQuery.Eof do
    begin
      Result:= Result + [pQuery.Fields[0].AsLargeInt];
      pPublished:= pPublished or pQuery.Fields[1].AsString.Contains(CVexPublished);
      if pDispatch = '' then
        pDispatch:= DispatchReach(pQuery);
      pQuery.Next;
    end;
  finally
    pQuery.Close;
  end;
end;

{ The last dot-part of a qualified name. }
function LeafName(const pQName: string): string;
begin
  Result:= pQName.Substring(pQName.LastIndexOf('.') + 1);
end;

{ True when pId is one of pIds. }
function HasId(const pIds: TArray<Int64>; pId: Int64): Boolean;
var
  LId: Int64;
begin
  Result:= False;
  for LId in pIds do
    if LId = pId then
      Exit(True);
end;

{ Every reference by name pName in the closure, in index order. The project index counts every file (its .dfm
  too); a library index only the closure's units. }
function TSbomRun.ReadRefs(const pQueries: TObjectList<TFDQuery>; const pName: string): TArray<TNameRef>;
var
  I: Integer;
  LQuery: TFDQuery;
  LRef: TNameRef;
begin
  Result:= nil;
  for I:= 0 to pQueries.Count - 1 do
  begin
    LQuery:= pQueries[I];
    LQuery.SQL.Text:= SQL_NAME_REFS;
    BindText(LQuery.ParamByName('n'), pName);
    LQuery.Open;
    try
      while not LQuery.Eof do
      begin
        if (I = CProjectDb) or FKnown.ContainsKey(Format('%d:%d', [I, LQuery.Fields[0].AsLargeInt])) then
        begin
          LRef.Index:= I;
          LRef.Enclosing:= LQuery.Fields[3].AsLargeInt;
          LRef.Site:= SitePath(LQuery.Fields[1].AsString) + ':' + LQuery.Fields[2].AsString;
          Result:= Result + [LRef];
        end;
        LQuery.Next;
      end;
    finally
      LQuery.Close;
    end;
  end;
end;

{ 1.66 SBOM-VEX: the caller walk. Follows every reference to pStart back through the routine that holds it,
  breadth first, and returns why project code may reach pStart -- the first root found, with the chain -- or ''
  when no root is reachable (pDead then names the library routines visited, none of which anything reaches).
  A root: a reference in the project index; one outside any routine (a unit-level table, an exports clause); one
  whose owner is no routine (initialization / finalization, a property spec, a type); one inside a published
  routine or one dispatch reaches (DispatchReach). A routine's own body never reaches it (recursion), and each
  routine is visited once, so a cycle nothing outside enters is not reachable. Past CVexWalkLimit routines the
  walk stops and reports that as reachable: a walk cut short proves nothing. }
function TSbomRun.ReachedFrom(const pQueries: TObjectList<TFDQuery>; const pStart: TReachNode;
  out pDead: string): string;
var
  LNodes: TList<TReachNode>;
  LSeen: TDictionary<string, Boolean>;
  LNode, LNext: TReachNode;
  LRef: TNameRef;
  LCur, I: Integer;
  LQuery: TFDQuery;
  LKind, LCaller, LDispatch, LChain: string;
  LFileId: Int64;
  LPublished: Boolean;
begin
  Result:= '';
  pDead:= '';
  LNodes:= TList<TReachNode>.Create;
  LSeen:= TDictionary<string, Boolean>.Create;
  try
    LNodes.Add(pStart);
    LSeen.Add(Format('%d:%s', [pStart.Index, pStart.QName.ToLower]), True);
    LCur:= 0;
    while (Result = '') and (LCur < LNodes.Count) do
    begin
      if LNodes.Count > CVexWalkLimit then
        Exit(Format('the caller walk stopped after %d routines without proof', [CVexWalkLimit]));
      LNode:= LNodes[LCur];
      for LRef in ReadRefs(pQueries, LeafName(LNode.QName)) do
      begin
        if (LRef.Index = LNode.Index) and HasId(LNode.Ids, LRef.Enclosing) then
          Continue;
        if LRef.Index = CProjectDb then
          Result:= 'project code at ' + LRef.Site
        else if LRef.Enclosing = 0 then
          Result:= 'outside any routine at ' + LRef.Site + ' (a unit-level table or an exports clause)'
        else
        begin
          LQuery:= pQueries[LRef.Index];
          LQuery.SQL.Text:= SQL_ENCLOSING;
          LQuery.ParamByName('id').AsLargeInt:= LRef.Enclosing;
          LQuery.Open;
          try
            LKind:= if LQuery.Eof then '' else LQuery.Fields[0].AsString;
            LCaller:= if LQuery.Eof then '' else LQuery.Fields[1].AsString;
            LFileId:= if LQuery.Eof then 0 else LQuery.Fields[2].AsLargeInt;
          finally
            LQuery.Close;
          end;
          if not MatchText(LKind, CVexRoutineKinds) then
            Result:= Trim(LKind + ' ' + LCaller) + ' at ' + LRef.Site
          else
          begin
            LNext.Ids:= ReadRoutine(LQuery, LFileId, LCaller, LPublished, LDispatch);
            if LPublished then
              Result:= 'published ' + LCaller + ' at ' + LRef.Site
            else if LDispatch <> '' then
              Result:= LCaller + ' at ' + LRef.Site + ' (' + LDispatch + ')'
            else if LSeen.TryAdd(Format('%d:%s', [LRef.Index, LCaller.ToLower]), True) then
            begin
              LNext.Index:= LRef.Index;
              LNext.QName:= LCaller;
              LNext.Parent:= LCur;
              LNodes.Add(LNext);
            end;
          end;
        end;
        if Result <> '' then
          Break;
      end;
      if (Result <> '') and (LCur > 0) then
      begin
        LChain:= '';
        I:= LCur;
        while I >= 0 do
        begin
          LChain:= LChain + (if LChain = '' then '' else ' -> ') + LNodes[I].QName;
          I:= LNodes[I].Parent;
        end;
        Result:= Result + ' through ' + LChain;
      end;
      Inc(LCur);
    end;
    if Result = '' then
    begin
      for I:= 1 to LNodes.Count - 1 do
        if I <= CVexDeadNamed then
          pDead:= pDead + (if pDead = '' then '' else ', ') + LNodes[I].QName;
      if LNodes.Count - 1 > CVexDeadNamed then
        pDead:= pDead + Format(' (%d in all)', [LNodes.Count - 1]);
    end;
  finally
    LSeen.Free;
    LNodes.Free;
  end;
end;

function TSbomRun.JudgeRoutine(const pQueries: TObjectList<TFDQuery>; const pQName: string; out pUnitNo: Integer;  // dl:ok too-many-exit-points@415c -- REVIEWED 2026-12-03 v161 SBOMVEX + REVFIX-161: one guard exit per verdict row of the documented VEX table (map absent / no source / not declared / published / dispatch-reachable / no reference / reachable by the caller walk, 1.66 SBOM-VEX); folding them hides which row decided
  out pWhy: string): TRoutineVerdict;
var
  LUnitName, LSite, LLeaf, LDispatch, LReach, LDead: string;
  LNode: TPending;
  LStart: TReachNode;
  LRef: TNameRef;
  LPublished: Boolean;
  LCount: Integer;
begin
  pUnitNo:= ClosureUnit(pQName, LUnitName);
  if pUnitNo < 0 then
    Exit(JudgeAbsent(pQName, pWhy));
  if (FModel.MapFile <> '') and (FModel.LinkedUnits.IndexOf(LUnitName) < 0) then
  begin
    pWhy:= FModel.MapFile + ' does not link unit ' + LUnitName;
    Exit(rvNotPresent);
  end;
  if not FUnitFiles.TryGetValue(pUnitNo, LNode) then
  begin
    pWhy:= 'unit ' + LUnitName + ' has no source in any index read';
    Exit(rvTriage);
  end;
  LStart.Ids:= ReadRoutine(pQueries[LNode.Index], LNode.FileId, pQName, LPublished, LDispatch);
  if Length(LStart.Ids) = 0 then
  begin
    pWhy:= 'not declared in unit ' + LUnitName + ' (' + SitePath(FModel.Units[pUnitNo].Path) + ')';
    Exit(rvTriage);
  end;
  if LPublished then
  begin
    pWhy:= 'published: reachable through RTTI or a form file';
    Exit(rvTriage);
  end;
  if LDispatch <> '' then
  begin
    pWhy:= LDispatch;
    Exit(rvTriage);
  end;
  LLeaf:= LeafName(pQName);
  LCount:= 0;
  LSite:= '';
  for LRef in ReadRefs(pQueries, LLeaf) do
    if (LRef.Index <> LNode.Index) or not HasId(LStart.Ids, LRef.Enclosing) then
    begin
      Inc(LCount);
      if LSite = '' then
        LSite:= LRef.Site;
    end;
  if LCount = 0 then
  begin
    pWhy:= 'no reference to ' + LLeaf + ' in the source closure outside its own body';
    Exit(rvNotReachable);
  end;
  LStart.Index:= LNode.Index;
  LStart.QName:= pQName;
  LStart.Parent:= -1;
  LReach:= ReachedFrom(pQueries, LStart, LDead);
  pWhy:= Format('%d reference(s) to %s in the closure, first at %s', [LCount, LLeaf, LSite]);
  if LReach <> '' then
  begin
    pWhy:= pWhy + '; reachable: ' + LReach;
    Exit(rvTriage);
  end;
  pWhy:= pWhy + ', all from routines no project code reaches (' + LDead + ')';
  Result:= rvNotReachable;
end;
procedure TSbomRun.AnalyseVex(const pRows: TArray<TVexInput>);
var
  LStores: TObjectList<TSQLiteSymbolStore>;
  LQueries: TObjectList<TFDQuery>;
  LIndex: TSbomIndex;
  LRow: TVexInput;
  LVuln: TSbomVulnerability;
  LRoutine, LWhy, LDetail: string;
  LUnitNo: Integer;
  LVerdict, LWorst: TRoutineVerdict;
  LQuery: TFDQuery;
begin
  LStores:= TObjectList<TSQLiteSymbolStore>.Create(True);
  LQueries:= TObjectList<TFDQuery>.Create(True);
  try
    for LIndex in FIndexes do
    begin
      LStores.Add(TSQLiteSymbolStore.Create(LIndex.DbPath, {AReadOnly=}True));
      LQuery:= TFDQuery.Create(nil);
      LQueries.Add(LQuery);
      LQuery.Connection:= LStores.Last.GetConnection;
    end;
    for LRow in pRows do
    begin
      LVuln:= Default(TSbomVulnerability);
      LVuln.Id:= LRow.Id;
      LVuln.SourceName:= LRow.SourceName;
      LVuln.SourceUrl:= LRow.SourceUrl;
      LVuln.Description:= LRow.Description;
      LWorst:= rvNotPresent;
      LDetail:= '';
      for LRoutine in LRow.Routines do
      begin
        LVerdict:= JudgeRoutine(LQueries, LRoutine, LUnitNo, LWhy);
        LWorst:= if LVerdict > LWorst then LVerdict else LWorst;
        if LUnitNo >= 0 then
          LVuln.AffectedUnits:= LVuln.AffectedUnits + [LUnitNo];
        LVuln.Routines:= LVuln.Routines + [LRoutine + ': ' + LWhy];
        LDetail:= LDetail + (if LDetail = '' then '' else '; ') + LRoutine + ': ' + LWhy;
      end;
      LVuln.State:= if LWorst = rvTriage then CVexStateTriage else CVexStateNotAffected;
      LVuln.Justification:= if LWorst = rvTriage then '' else if LWorst = rvNotPresent then CVexNotPresent
        else CVexNotReachable;
      LVuln.Detail:= LDetail + '. ' + CVexMethod;
      FModel.Vulnerabilities.Add(LVuln);
    end;
  finally
    LQueries.Free; { the queries before the connections they use }
    LStores.Free;
  end;
end;

{ ---- the verb ---- }

function ParseSbomArgs(const pArgs: TArray<string>; out pOpts: TSbomOptions; out pError, pBadFlag: string): Boolean;
var
  I: Integer;
  LTok, LValue: string;
  LFlag: TSbomFlag;
  LKnown: Boolean;
begin
  pOpts:= Default(TSbomOptions);
  pError:= '';
  pBadFlag:= '';
  I:= 0;
  while I <= High(pArgs) do
  begin
    LTok:= pArgs[I];
    LKnown:= False;
    LFlag:= Low(TSbomFlag);
    for var F:= Low(TSbomFlag) to High(TSbomFlag) do
      if LTok = SBOM_FLAG_NAMES[F] then
      begin
        LFlag:= F;
        LKnown:= True;
      end;
    if (not LKnown) and ((LTok = '-h') or (LTok = '/?')) then
    begin
      LFlag:= sfHelp;
      LKnown:= True;
    end;
    if not LKnown then
    begin
      pBadFlag:= LTok;
      pError:= 'Unknown argument: ' + LTok;
      Exit(False);
    end;
    LValue:= '';
    if LFlag in SBOM_VALUE_FLAGS then
    begin
      if (I + 1 > High(pArgs)) or pArgs[I + 1].StartsWith('--') then
      begin
        pError:= LTok + ' needs a value';
        Exit(False);
      end;
      Inc(I);
      LValue:= pArgs[I];
    end;
    case LFlag of
      sfProject   : pOpts.Project:= ExpandFileName(LValue);
      sfOut, sfOutput: pOpts.OutPath:= ExpandFileName(LValue); { --output is canonical, --out the alias }
      sfExe       : pOpts.ExePath:= ExpandFileName(LValue);
      sfAppVersion: pOpts.AppVersion:= LValue;
      sfDb        : pOpts.DbPath:= ExpandFileName(LValue);
      sfLibraryDb :
        if SameText(LValue, CNoLibrary) then
          pOpts.NoLibrary:= True
        else
          pOpts.LibraryDbs:= pOpts.LibraryDbs + [ExpandFileName(LValue)];
      sfCatalogue : pOpts.Catalogue:= ExpandFileName(LValue);
      sfMap       : pOpts.MapPath:= ExpandFileName(LValue);
      sfVex       : pOpts.VexPath:= ExpandFileName(LValue);
      sfBsi       : pOpts.Bsi:= True;
      sfCreator   : pOpts.Creator:= LValue;
      sfCreatorEmail: pOpts.CreatorEmail:= LValue;
      sfFonts     : pOpts.Fonts:= True;
      sfHelp      : pOpts.ShowHelp:= True;
      sfOutputEncoding: ; { consumed by Run before the dispatch; accepted so it is not "unknown" }
    end;
    Inc(I);
  end;
  Result:= True;
end;

function Usage(const pWhy: string): Integer;
begin
  Writeln(ErrOutput, CVerb + ': ' + pWhy);
  Writeln(ErrOutput, CUsage);
  Result:= CExitUsage;
end;

function Fail(const pWhy: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ' + CVerb + ': ' + pWhy);
  Result:= CExitFail;
end;

function LoadManifest(out pManifest: TIndexManifest): Boolean;
begin
  try
    pManifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    Result:= True;
  except
    on E: Exception do
    begin
      pManifest:= Default(TIndexManifest);
      Result:= False;
    end;
  end;
end;

{ The project index of pOpts.Project: --db, else the manifest section that owns the project, else the
  _D-RAG default. False (refusal already written) when two sections claim the project. }
function ResolveProjectIndex(var pOpts: TSbomOptions; const pManifest: TIndexManifest): Boolean;
var
  LClaimants: TArray<string>;
begin
  Result:= True;
  if pOpts.DbPath <> '' then
    Exit;
  if ResolveOwnProjectDb(pManifest, pOpts.Project, pOpts.DbPath, LClaimants) = pdmAmbiguous then
  begin
    ReportAmbiguousProject(CVerb, pOpts.Project, LClaimants);
    Result:= False;
  end;
end;

{ The manifest's library index for the platform the project index was built for; '' when there is none. }
function DefaultLibraryDb(const pManifest: TIndexManifest; const pFingerprint, pProjectDb: string): string;
var
  LSource, LPlatform, LListed: string;
  LSection, LLibrary: TIndexSection;
begin
  Result:= '';
  LPlatform:= ChooseLibraryPlatform('', pFingerprint, '', pManifest.Settings.DefaultPlatform, LSource);
  if LPlatform = '' then
    Exit;
  for LSection in pManifest.Sections do
    if SameText(LSection.Source, 'registry-libraries') then
      for LListed in LSection.Platforms do
        if (LListed = '*') or SameText(LListed, LPlatform) then
        begin
          LLibrary:= LSection;
          if LLibrary.Db = '' then
            LLibrary.Db:= LSection.Name + '-{platform}.sqlite';
          Result:= StringReplace(ExpandSectionDb(pManifest, LLibrary), '{platform}', LPlatform,
            [rfReplaceAll, rfIgnoreCase]);
          if SameText(Result, pProjectDb) or not FileExists(Result) then
            Result:= '';
          Exit;
        end;
end;

function WriteDocument(const pText, pOutPath: string): Integer;
var
  LEncoding: TEncoding;
begin
  if pOutPath = '' then
  begin
    Writeln(pText);
    Exit(CExitOk);
  end;
  LEncoding:= TUTF8Encoding.Create(False);
  try
    try
      CreateFolderOf(pOutPath);
      TFile.WriteAllText(pOutPath, pText + sLineBreak, LEncoding);
      Result:= CExitOk;
    except
      on E: Exception do
        Result:= Fail('cannot write ' + pOutPath + ': ' + E.Message);
    end;
  finally
    LEncoding.Free;
  end;
end;

{ True when the file starts with the PE "MZ" header. }
function HasPeHeader(const pPath: string): Boolean;
var
  LStream: TFileStream;
  LHead: array[0..1] of Byte;
begin
  LStream:= TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone);
  try
    Result:= (LStream.Read(LHead, SizeOf(LHead)) = SizeOf(LHead)) and (LHead[0] = CPeMagic[0]) and (LHead[1] = CPeMagic[1]);
  finally
    LStream.Free;
  end;
end;

{ Reads --map into the model. False (pError set) when the map cannot be used. }
function LoadMap(const pOpts: TSbomOptions; const pModel: TSbomModel; out pError: string): Boolean;
begin
  pError:= '';
  if pOpts.MapPath = '' then
    Exit(True);
  Result:= ReadLinkerMap(pOpts.MapPath, pModel.LinkedUnits, pError);
  if Result then
    pModel.MapFile:= ExtractFileName(pOpts.MapPath);
end;

{ A string member of pObj, '' when absent; False (pError set) when present but not a string. }
function VexString(const pObj: TJSONObject; const pMember, pWhere: string; out pValue, pError: string): Boolean;
var
  LValue: TJSONValue;
begin
  pValue:= '';
  pError:= '';
  LValue:= pObj.GetValue(pMember);
  if LValue = nil then
    Exit(True);
  Result:= LValue is TJSONString;
  if Result then
    pValue:= TJSONString(LValue).Value
  else
    pError:= pWhere + ': "' + pMember + '" must be a string';
end;

{ One row of the --vex input. False (pError set) on any member it does not know or cannot use. }
function ParseVexRow(const pValue: TJSONValue; const pWhere: string; out pRow: TVexInput; out pError: string): Boolean;  // dl:ok too-many-exit-points@cc88 -- REVIEWED 2026-11-30 v161 SBOMVEX: input validator, one guard exit per refused member with its own message; a single exit would need a flag per check
var
  LObj, LSource: TJSONObject;
  LPair: TJSONPair;
  LRoutines: TJSONValue;
  LItem: TJSONValue;
  LName: string;
begin
  pRow:= Default(TVexInput);
  pError:= '';
  if pValue is not TJSONObject then
  begin
    pError:= pWhere + ': not an object';
    Exit(False);
  end;
  LObj:= TJSONObject(pValue);
  for LPair in LObj do
    if not MatchText(LPair.JsonString.Value, VEX_ROW_MEMBERS) then
    begin
      pError:= pWhere + ': unknown member "' + LPair.JsonString.Value + '" (known: ' +
        string.Join(', ', VEX_ROW_MEMBERS) + ')';
      Exit(False);
    end;
  if not (VexString(LObj, CVexId, pWhere, pRow.Id, pError) and
    VexString(LObj, CVexDescription, pWhere, pRow.Description, pError)) then
    Exit(False);
  if pRow.Id = '' then
  begin
    pError:= pWhere + ': "' + CVexId + '" is missing';
    Exit(False);
  end;
  if LObj.GetValue(CVexSource) <> nil then
  begin
    if LObj.GetValue(CVexSource) is not TJSONObject then
    begin
      pError:= pWhere + ': "' + CVexSource + '" must be an object with "name" and "url"';
      Exit(False);
    end;
    LSource:= TJSONObject(LObj.GetValue(CVexSource));
    if not (VexString(LSource, CVexSourceName, pWhere, pRow.SourceName, pError) and
      VexString(LSource, CVexSourceUrl, pWhere, pRow.SourceUrl, pError)) then
      Exit(False);
  end;
  LRoutines:= LObj.GetValue(CVexRoutines);
  if not ((LRoutines is TJSONArray) and (TJSONArray(LRoutines).Count > 0)) then
  begin
    pError:= pWhere + ': "' + CVexRoutines + '" must be a non-empty array of Unit.Routine names';
    Exit(False);
  end;
  for LItem in TJSONArray(LRoutines) do
  begin
    LName:= if LItem is TJSONString then TJSONString(LItem).Value.Trim else '';
    if (LName.IndexOf('.') <= 0) or LName.EndsWith('.') then
    begin
      pError:= pWhere + ': routine "' + LItem.ToString + '" is not Unit.Routine or Unit.TType.Method';
      Exit(False);
    end;
    pRow.Routines:= pRow.Routines + [LName];
  end;
  Result:= True;
end;

{ Reads --vex: an object whose "vulnerabilities" array holds the rows. False (pError set) when the file cannot be used. }
function LoadVex(const pPath: string; out pRows: TArray<TVexInput>; out pError: string): Boolean;
var
  LRoot, LList: TJSONValue;
  LRow: TVexInput;
  I: Integer;
begin
  pRows:= nil;
  pError:= '';
  if pPath = '' then
    Exit(True);
  if not FileExists(pPath) then
  begin
    pError:= '--vex file not found: ' + pPath;
    Exit(False);
  end;
  LRoot:= TJSONObject.ParseJSONValue(TSourceFile.ReadAllText(pPath, TEncoding.UTF8));
  try
    LList:= if LRoot is TJSONObject then TJSONObject(LRoot).GetValue(CVexRoot) else nil;
    if LList is not TJSONArray then
    begin
      pError:= pPath + ': not a JSON object with a "' + CVexRoot + '" array';
      Exit(False);
    end;
    for I:= 0 to TJSONArray(LList).Count - 1 do
    begin
      if not ParseVexRow(TJSONArray(LList).Items[I], Format('%s: %s[%d]', [ExtractFileName(pPath), CVexRoot, I]),
        LRow, pError) then
        Exit(False);
      pRows:= pRows + [LRow];
    end;
    Result:= True;
  finally
    LRoot.Free;
  end;
end;

{ Writes the stderr note for --vex: the verdicts, counted. }
procedure NoteVex(const pModel: TSbomModel);
var
  LVuln: TSbomVulnerability;
  LReach, LPresent, LTriage: Integer;
begin
  LReach:= 0;
  LPresent:= 0;
  LTriage:= 0;
  for LVuln in pModel.Vulnerabilities do
    if LVuln.Justification = CVexNotReachable then
      Inc(LReach)
    else if LVuln.Justification = CVexNotPresent then
      Inc(LPresent)
    else
      Inc(LTriage);
  Writeln(ErrOutput, Format('NOTE: %s: --vex %s: %d vulnerability(ies): %d %s (%s), %d %s (%s), %d %s ' +
    '(referenced by name or not provable; read the detail)', [CVerb, pModel.VexFile, pModel.Vulnerabilities.Count,
    LReach, CVexStateNotAffected, CVexNotReachable, LPresent, CVexStateNotAffected, CVexNotPresent, LTriage,
    CVexStateTriage]));
end;

{ Writes the stderr notes for --map: how many closure units the MAP does not link. }
procedure NoteMap(const pModel: TSbomModel);
var
  LUnit: TSbomUnit;
  LNotLinked, LNotInClosure: Integer;
  LClosure: TStringList;
  LName: string;
begin
  LNotLinked:= 0;
  LNotInClosure:= 0;
  LClosure:= TStringList.Create;
  try
    LClosure.CaseSensitive:= False;
    for LUnit in pModel.Units do
    begin
      LClosure.Add(LUnit.Name);
      if pModel.LinkedUnits.IndexOf(LUnit.Name) < 0 then
        Inc(LNotLinked);
    end;
    for LName in pModel.LinkedUnits do
      if LClosure.IndexOf(LName) < 0 then
        Inc(LNotInClosure);
  finally
    LClosure.Free;
  end;
  Writeln(ErrOutput, Format('NOTE: %s: --map %s: %d of %d unit(s) of the closure are not linked (drag-lint:notLinkedUnit, ' +
    'components kept); %d unit(s) the MAP links are in no indexed source (sbom:mapUnitNotInClosure)',
    [CVerb, pModel.MapFile, LNotLinked, pModel.Units.Count, LNotInClosure]));
end;

{ Writes the stderr note for --bsi: how many fields stayed unfilled, per field name. }
procedure NoteBsi(const pUnfilled: TArray<string>);
var
  LCounts: TStringList;
  LLine, LField, LSummary: string;
  I: Integer;
begin
  LCounts:= TStringList.Create;
  try
    LCounts.Sorted:= True;
    for LLine in pUnfilled do
    begin
      LField:= LLine.Substring(LLine.IndexOf(#9) + 1);
      LField:= LField.Substring(0, LField.IndexOf(':'));
      I:= LCounts.IndexOf(LField);
      if I < 0 then
        LCounts.AddObject(LField, TObject(1))
      else
        LCounts.Objects[I]:= TObject(NativeInt(LCounts.Objects[I]) + 1);
    end;
    LSummary:= '';
    for I:= 0 to LCounts.Count - 1 do
      LSummary:= LSummary + (if LSummary = '' then '' else ', ') + LCounts[I] + ' x' + IntToStr(NativeInt(LCounts.Objects[I]));
  finally
    LCounts.Free;
  end;
  Writeln(ErrOutput, Format('NOTE: %s: BSI TR-03183-2: %d field(s) unfilled, named per component as ' +
    'drag-lint:bsi:unfilled (nothing was invented): %s', [CVerb, Length(pUnfilled), LSummary]));
end;

{ Fills the model's document fields. False (pError set) when --exe cannot be hashed. }
function FillHeader(const pOpts: TSbomOptions; const pModel: TSbomModel; out pError: string): Boolean;
begin
  pError:= '';
  pModel.AppName:= TPath.GetFileNameWithoutExtension(pOpts.Project);
  pModel.AppVersion:= pOpts.AppVersion;
  pModel.Bsi:= pOpts.Bsi;
  pModel.CreatorName:= pOpts.Creator;
  pModel.CreatorEmail:= pOpts.CreatorEmail;
  pModel.ToolVersion:= DRAGLINT_VERSION;
  pModel.Timestamp:= FormatDateTime(CTimestampFormat, TTimeZone.Local.ToUniversalTime(Now));
  pModel.SerialNumber:= 'urn:uuid:' + LowerCase(TGUID.NewGuid.ToString.Trim(['{', '}']));
  if pOpts.ExePath = '' then
    Exit(True);
  if not FileExists(pOpts.ExePath) then
  begin
    pError:= '--exe file not found: ' + pOpts.ExePath;
    Exit(False);
  end;
  try
    pModel.ExeSha512:= LowerCase(THashSHA2.GetHashStringFromFile(pOpts.ExePath, THashSHA2.TSHA2Version.SHA512));
    pModel.ExeName:= ExtractFileName(pOpts.ExePath);
    pModel.ExeIsPe:= HasPeHeader(pOpts.ExePath);
    Result:= True;
  except
    on E: Exception do
    begin
      pError:= 'cannot hash ' + pOpts.ExePath + ': ' + E.Message;
      Result:= False;
    end;
  end;
end;

{ Reads the library indexes: the ones given, else the manifest's for the project's platform. A missing
  or unreadable library index that was GIVEN is a failure; none at all is a NOTE and a narrower document. }
function LoadLibraries(const pRun: TSbomRun; const pOpts: TSbomOptions; const pManifest: TIndexManifest;
  pHasManifest: Boolean; out pError: string): Boolean;
var
  LDbs: TArray<string>;
  LDb, LDefault: string;
begin
  pError:= '';
  LDbs:= pOpts.LibraryDbs;
  if (Length(LDbs) = 0) and (not pOpts.NoLibrary) and pHasManifest then
  begin
    LDefault:= DefaultLibraryDb(pManifest, pRun.Indexes[CProjectDb].Fingerprint, pOpts.DbPath);
    if LDefault <> '' then
      LDbs:= [LDefault];
  end;
  for LDb in LDbs do
    if not pRun.LoadIndex(LDb, pError) then  // dl:ok query-in-loop@ecb4 -- LINTFIX-A: one iteration per --library-db (a handful); each LoadIndex opens a DIFFERENT database, so the schema check cannot be batched
      Exit(False);
  pRun.Model.LibraryIndexUsed:= Length(LDbs) > 0;
  if Length(LDbs) = 0 then
    Writeln(ErrOutput, 'NOTE: ' + CVerb + ': no library index was read: library units are attributed by name ' +
      'only and their own uses are not walked. Pass --library-db <db> for the transitive closure.');
  Result:= True;
end;

{ Why the flags cannot be used before any index is read; '' when they can. }
function OptionsProblem(const pOpts: TSbomOptions): string;
begin
  if not FileExists(pOpts.Project) then
    Result:= 'project file not found: ' + pOpts.Project
  else if (pOpts.CreatorEmail <> '') and not TRegEx.IsMatch(pOpts.CreatorEmail, CEmailPattern) then
    Result:= '--creator-email is not an e-mail address: ' + pOpts.CreatorEmail
  else
    Result:= '';
end;

{ Reads the fonts of the project into the model; spellings that differ in case or spaces only are one font. }
procedure LoadFonts(const pProject: string; const pModel: TSbomModel);
begin
  var Report:= ReadProjectFonts(pProject);
  var Index:= TDictionary<string, Integer>.Create;
  var Fonts: TArray<TSbomFont>:= nil;
  try
    for var Row in Report.Fonts do
    begin
      var At: Integer;
      if not Index.TryGetValue(FontKey(Row.Name), At) then
      begin
        At:= Length(Fonts);
        Index.Add(FontKey(Row.Name), At);
        var Font: TSbomFont;
        Font.Name:= Row.Name; { the most used spelling: the rows are sorted by places }
        Font.Places:= 0;
        Fonts:= Fonts + [Font];
      end;
      Inc(Fonts[At].Places, Length(Row.PlaceNos));
    end;
  finally
    Index.Free;
  end;
  pModel.WithFonts:= True;
  pModel.Fonts:= Fonts;
  pModel.UnknownFonts:= Report.CountOf(fpkComputed) + Report.CountOf(fpkCopied);
  for var Problem in Report.Problems do
    Writeln(ErrOutput, 'NOTE: ' + CVerb + ': --fonts: could not be read: ' + Problem);
end;

function Execute(var pOpts: TSbomOptions): Integer;
var
  LRun: TSbomRun;
  LCatalogue: TSbomCatalogue;
  LManifest: TIndexManifest;
  LHasManifest: Boolean;
  LError, LLine: string;
  LUnknown, LUnfilled: TArray<string>;
  LDoc: TJSONObject;
  LVexRows: TArray<TVexInput>;
begin
  LError:= OptionsProblem(pOpts);
  if LError <> '' then
    Exit(Usage(LError));
  LHasManifest:= LoadManifest(LManifest);
  if not ResolveProjectIndex(pOpts, LManifest) then
    Exit(CExitUsage);
  if not FileExists(pOpts.DbPath) then
    Exit(Usage('no index for this project: ' + pOpts.DbPath + ' -- run: drag-lint ' +
      RenewIndexArgs(pOpts.DbPath, nil, '', pOpts.Project) + ', or pass --db'));
  if pOpts.Catalogue = '' then
    pOpts.Catalogue:= RuleDataFile(CCatalogueFile);
  LCatalogue:= TSbomCatalogue.Create;
  LRun:= TSbomRun.Create(pOpts);
  try
    if not LCatalogue.LoadFromFile(pOpts.Catalogue, LError) then
      Exit(Fail(LError + ' (pass --catalogue <file.json>)'));
    if not LoadVex(pOpts.VexPath, LVexRows, LError) then
      Exit(Fail(LError));
    if not (LRun.LoadIndex(pOpts.DbPath, LError) and LoadLibraries(LRun, pOpts, LManifest, LHasManifest, LError)
      and FillHeader(pOpts, LRun.Model, LError) and LoadMap(pOpts, LRun.Model, LError)) then
      Exit(Fail(LError));
    LRun.Walk;
    if pOpts.VexPath <> '' then
    begin
      LRun.Model.VexFile:= ExtractFileName(pOpts.VexPath);
      LRun.AnalyseVex(LVexRows);
    end;
    if pOpts.Fonts then
      LoadFonts(pOpts.Project, LRun.Model);
    LDoc:= BuildCycloneDx(LRun.Model, LCatalogue, LUnknown, LUnfilled);
    try
      Result:= WriteDocument(LDoc.Format(CJsonIndent), pOpts.OutPath);
    finally
      LDoc.Free;
    end;
    if pOpts.MapPath <> '' then
      NoteMap(LRun.Model);
    if pOpts.Bsi then
      NoteBsi(LUnfilled);
    if pOpts.VexPath <> '' then
      NoteVex(LRun.Model);
    for LLine in LUnknown do
      Writeln(ErrOutput, 'NOTE: ' + CVerb + ': no catalogue row (listed as "' + SBOM_UNKNOWN_SUPPLIER + '"): ' +
        LLine.Replace(#9, '  '));
    if (Result = CExitOk) and (pOpts.OutPath <> '') then
      Writeln(Format('%s: CycloneDX %s written to %s -- %d unit(s), %d without a catalogue row', [CVerb,
        if pOpts.Fonts then SBOM_SPEC_VERSION_FONTS else SBOM_SPEC_VERSION, pOpts.OutPath, LRun.Model.Units.Count, Length(LUnknown)]));
  finally
    LRun.Free;
    LCatalogue.Free;
  end;
end;

function RunSbomVerb: Integer;
var
  LArgs: TArray<string>;
  LOpts: TSbomOptions;
  LError, LBadFlag: string;
  I: Integer;
begin
  LArgs:= nil;
  for I:= CFirstArg to ParamCount do
    LArgs:= LArgs + [ParamStr(I)];
  if not ParseSbomArgs(LArgs, LOpts, LError, LBadFlag) then
  begin
    if LBadFlag <> '' then
    begin
      WriteCliError(CLI_ERR_UNKNOWN_FLAG, LError, CommandLineWantsJson, 'flag', LBadFlag);
      Result:= CExitUnknownFlag;
    end
    else
      Result:= Usage(LError);
  end
  else if LOpts.ShowHelp then
  begin
    WriteVerbHelp(CVerb);
    Result:= CExitOk;
  end
  else
    Result:= if LOpts.Project = '' then Usage('give --project <x.dproj>') else Execute(LOpts);
end;

end.
