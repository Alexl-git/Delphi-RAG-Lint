unit DRagLint.CLI.Repo;

{ drag-lint 1.52 -- verb family `repo` (TableTools field repository, PLAN D10/D11;
  docs\superpowers\plans\2026-11-16-tabletools-phase1.md section 6).
  DRagLint.CLI.pas parses the flags and calls RunRepoVerb in ONE dispatch line;
  everything else lives here (lane TTE). Implemented: init, info, import-fb, seed-fb,
  refresh-schema, backup, restore, gen-memtable. Firebird is only READ, except by
  "repo alter-table --apply" (1.54, DRagLint.CLI.RepoAlter). }

interface

/// <summary>Runs `drag-lint repo &lt;sub-verb&gt; ...`: init, info, import-fb, seed-fb,
/// refresh-schema, backup, restore, gen-memtable, gen-param-array, gen-orm, update-orm, gen-dataservice,
/// migrate, check (the last two: DRagLint.CLI.RepoModel, 1.53), paths (DRagLint.CLI.RepoPaths, 1.55), gen-const, check-const (DRagLint.CLI.RepoConstGen), alter-table (DRagLint.CLI.RepoAlter, 1.54), read-grid / write-grid (DRagLint.CLI.RepoGridRead / RepoGridWrite, 1.60) (PLAN D11;
/// gen-param-array is DRagLint.CLI.RepoParamArray and needs no repository; the generator verbs take
/// --code-dir / --server-dir / --client-dir / --table, print a dry-run diff and write only with --apply,
/// --no-backup skips the .BCKn copy).</summary>
/// <param name="pSub">The sub-verb (first positional after `repo`), '' when absent.</param>
/// <param name="pRepo">--repo path, '' when absent (then the project decides the path).</param>
/// <param name="pProject">--project value (a project file), '' when absent.</param>
/// <param name="pConnection">--connection Firebird connection string, '' when absent.</param>
/// <param name="pInFile">--in value, '' when absent.</param>
/// <param name="pOutFile">--output value, '' when absent.</param>
/// <param name="pReplace">--replace.</param>
/// <param name="pJson">--json (or --format json); honoured by `repo info`.</param>
/// <returns>0 = success; 1 = failure or usage error (check-const: stale); 2 = schema drift (import-fb), a
/// malformed input file (restore, gen-memtable) or bad arguments (gen-const, check-const).</returns>
/// <exception cref="EFrBackupError"><!-- drag-lint:auto exc -->via DRagLint.CLI.RepoBackup.RunRepoDbBackup</exception>
/// <remarks>
/// The repository path: --repo wins; else the project's `fieldRepository` key
/// (`_D-RAG\drag-lint-project.json`, relative to the project folder) -- one repository per
/// DATABASE, several projects may point at the same file (ruling A2); else
/// DefaultRepoPath(project). Neither --repo nor --project: usage error, 1. The flags
/// --dry-run and --name are read from the command line here (the dispatch signature is the
/// FRAME contract). seed-fb and refresh-schema are DRY RUNS unless --apply or --select is given (DRagLint.CLI.RepoSchema). Never prints a connection string or password. Not thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.CLI.Repo.DispatchRepo, DRagLint.CLI.Repo.IsImplementedSub, DRagLint.CLI.Repo.PrintError, DRagLint.CLI.Repo.ResolveRepoPath, DRagLint.CLI.RepoAlter.IsAlterToBytetag, DRagLint.CLI.RepoAlter.RunRepoAlterToBytetag, DRagLint.CLI.RepoBackup.IsRepoDbBackup, DRagLint.CLI.RepoBackup.RunRepoDbBackup, DRagLint.CLI.RepoEnumCand.IsRepoEnumCandSub, DRagLint.CLI.RepoEnumCand.RunRepoEnumCandVerb (+17 more)</para>
/// <para>Returns: if ResolveRepoPath(pRepo, pProject, P) then OrmRunDefaultDir(P); EXIT_FAIL; DispatchRepo(pSub, pRepo, pProject, pConnection, pInFile, pOutFile, pReplace, pJson); EXIT_FORMAT; if (E is ERepoError) and E.Message.Contains('does not match') then EXIT_FORMAT</para>
/// <para>Complexity: 16 (cyclomatic, outer body), 39 lines (full implementation)</para>
/// <para>Catches: ERepoBackupFormatError (swallowed); Exception (swallowed)</para>
/// <seealso cref="DRagLint.CLI.Repo.DispatchRepo"/>
/// <seealso cref="DRagLint.CLI.Repo.IsImplementedSub"/>
/// <seealso cref="DRagLint.CLI.Repo.PrintError"/>
/// <seealso cref="DRagLint.CLI.Repo.ResolveRepoPath"/>
/// <seealso cref="DRagLint.CLI.RepoAlter.IsAlterToBytetag"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoVerb(const pSub, pRepo, pProject, pConnection, pInFile, pOutFile: string;
  pReplace, pJson: Boolean): Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.CliError, DRagLint.Core.OutputEncoding,
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  System.DateUtils,
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.TextBackup,
  DRagLint.FieldRepo.FbImport,
  DRagLint.FieldRepo.Locate,
  DRagLint.FieldRepo.CsvMemTable,
  DRagLint.FieldRepo.DomainBind, // dl:unit DRagLint.FieldRepo.DomainBind accepted -- repo info hides the raw DL_META rows by the key prefix that unit owns
  DRagLint.FieldRepo.OrmGen,
  DRagLint.FieldRepo.OrmUses,
  DRagLint.FieldRepo.OrmHeaders,
  DRagLint.FieldRepo.DataServiceGen,
  DRagLint.Query.Callers,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.CLI.Common,
  DRagLint.CLI.Support,
  DRagLint.CLI.RepoParamArray,
  DRagLint.CLI.RepoModel,
  DRagLint.CLI.RepoPaths,
  DRagLint.CLI.RepoConstGen,
  DRagLint.CLI.RepoFibConsumer, // v163 RG-FIB: gen-fib-consumer
  DRagLint.CLI.RepoSchema,
  DRagLint.CLI.RepoImportFields, { 2.4 FIELDIMP24: import-fields }
  DRagLint.CLI.RepoDfm,
  DRagLint.CLI.RepoDfmWrite,
  DRagLint.CLI.RepoHandlers,
  DRagLint.CLI.RepoFib,
  DRagLint.CLI.RepoAlter,
  DRagLint.CLI.RepoBackup,
  DRagLint.CLI.RepoWiki, // dl:unit DRagLint.CLI.RepoWiki accepted -- repo_wiki_subs is the sub-verb list of that verb; the dispatcher routes exactly those names
  DRagLint.CLI.RepoGridCopy, // dl:unit DRagLint.CLI.RepoGridCopy accepted -- repo_gridcopy_subs is the sub-verb list of that verb; the dispatcher routes exactly those names
  DRagLint.CLI.RepoGridRead, { v160 FRAME: read-grid (lane FR-READ) }
  DRagLint.CLI.RepoGridWrite, { v160 FRAME: write-grid (lane FR-WRITE) }
  DRagLint.CLI.RepoCalcGen, { v161 FRAME2: gen-calc (lane FR2-CALC) }
  DRagLint.CLI.RepoEventGen, { v161 FRAME2: gen-events (lane FR2-EVENTS) }
  DRagLint.CLI.RepoOrigins, { 2.2 LSPSORIG: read-origins } // dl:unit DRagLint.CLI.RepoOrigins accepted -- the sub-verb list is the dispatch table of the repo verb RepoOrigins implements
  DRagLint.CLI.RepoLookup, { v162 LOOKUP-RES: lookup-source } // dl:unit DRagLint.CLI.RepoLookup accepted -- the sub-verb list is the dispatch table of the repo verb RepoLookup implements
  DRagLint.CLI.RepoLookupLayer, { v162 LOOKUP-LAYER: gen-lookup-layer } // dl:unit DRagLint.CLI.RepoLookupLayer accepted -- the sub-verb list is the dispatch table of the repo verb RepoLookupLayer implements
  DRagLint.FieldRepo.Describe, { v162 FR3-CLI: describe } // dl:unit DRagLint.FieldRepo.Describe accepted -- the sub-verb list is the dispatch table of the repo verb Describe implements
  DRagLint.CLI.RepoEnumCand, { v164 ENUMCAND: enum-candidates } // dl:unit DRagLint.CLI.RepoEnumCand accepted -- the sub-verb list is the dispatch table of the repo verb RepoEnumCand implements
  DRagLint.CLI.RepoEnumGen, { v164 ENUMGEN: enum-gen } // dl:unit DRagLint.CLI.RepoEnumGen accepted -- the sub-verb list is the dispatch table of the repo verb RepoEnumGen implements
  DRagLint.CLI.RepoRegen, { v164 RG-A: regen-plan / regen-verify } // dl:unit DRagLint.CLI.RepoRegen accepted -- the sub-verb list is the dispatch table of the repo verb RepoRegen implements
  DRagLint.CLI.RepoFieldUsage, { v156 FUSAGE } // dl:unit DRagLint.CLI.RepoFieldUsage accepted -- repo_fieldusage_subs is the sub-verb list of that verb; the dispatcher routes exactly those names
  DRagLint.CLI.RepoPreserve, { v166 ORMT2-B: verify-preserve, restore --run } // dl:unit DRagLint.CLI.RepoPreserve accepted -- the sub-verb list is the dispatch table of the repo verb RepoPreserve implements
  DRagLint.CLI.RepoPreview, { 2.14 PREVIEW315: preview-change }
  DRagLint.CLI.RepoSetupLike, { 2.14 LIKETHAT314: setup-like }
  DRagLint.CLI.RepoNameSuggest, { 2.14 SUGGEST315: suggest-by-name }
  DRagLint.CLI.RepoRuntimeSources, { 2.16 FIELDREPO316: runtime-sources } // dl:unit DRagLint.CLI.RepoRuntimeSources accepted -- the sub-verb list is the dispatch table of the repo verb RepoRuntimeSources implements
  DRagLint.CLI.RepoEventSync, { 2.9 FEV29-C: sync-events } // dl:unit DRagLint.CLI.RepoEventSync accepted -- the sub-verb list is the dispatch table of the repo verb RepoEventSync implements
  DRagLint.CLI.RepoFieldMarks, { 2.15 SCHEMA315: long-label, sensitive } // dl:unit DRagLint.CLI.RepoFieldMarks accepted -- the sub-verb list is the dispatch table of the repo verb
  DRagLint.CLI.RepoEventSide, { 2.9 FEV29-A: event-side } // dl:unit DRagLint.CLI.RepoEventSide accepted -- the sub-verb list is the dispatch table of the repo verb RepoEventSide implements
  DRagLint.FieldRepo.EventSide,
  DRagLint.FieldRepo.FieldEvents,
  DRagLint.CLI.RepoEventGlobals,
  DRagLint.CLI.RepoOrmRead, { 2.9 FEV29-D: read-orm } // dl:unit DRagLint.CLI.RepoOrmRead accepted -- the sub-verb list is the dispatch table of the repo verb RepoOrmRead implements
  DRagLint.CLI.RepoCheckAll, { 2.14 REPOCHECK314: check-all }
  DRagLint.CLI.RepoCompareDb, { 2.14 REPOCHECK314: compare-db }
  DRagLint.CLI.RepoReconcile, { v169 TT-RECON-ENG: reconcile }
  DRagLint.FieldRepo.OrmRun;

const
  EXIT_OK     = 0;
  EXIT_FAIL   = 1;
  EXIT_FORMAT = 2;
  { positions in the two sub-verb lists of DispatchRepo / RepoFbVerb }
  LOCAL_INIT    = 0;
  LOCAL_INFO    = 1;
  LOCAL_BACKUP  = 2;
  LOCAL_RESTORE = 3;
  LOCAL_ALTER   = 4;
  { positions in the --save-form value list of RepoOrmVerb }
  SAVE_FORM_LEGACY  = 0;
  SAVE_FORM_CURRENT = 1;
  SUB_VERBS   = 'init, info, import-fb, seed-fb, refresh-schema, import-fields, backup, restore, gen-memtable, gen-param-array, gen-orm, update-orm, gen-dataservice, upgrade-orm-headers, adopt-regions, gen-orm-tests, migrate, check, check-all, compare-db, paths, gen-const, check-const, read-dfm, reconcile, alter-table'
    + REPO_DFMWRITE_SUBS + REPO_HANDLERS_SUBS + REPO_FIB_SUBS // 1.54 scaffolds: '' until their lane names a sub-verb
    + REPO_WIKI_SUBS + REPO_GRIDCOPY_SUBS + REPO_GRIDREAD_SUBS + REPO_GRIDWRITE_SUBS
    + REPO_CALCGEN_SUBS + REPO_EVENTGEN_SUBS { v161 FRAME2 scaffolds }
    + REPO_FIBCONSUMER_SUBS { v163 RG-FIB }
    + REPO_LOOKUP_SUBS + REPO_LOOKUPLAYER_SUBS + REPO_DESCRIBE_SUBS { v162 scaffolds }
    + REPO_ENUMCAND_SUBS + REPO_ENUMGEN_SUBS + REPO_REGEN_SUBS { v164 ENUMCAND, ENUMGEN, RG-A }
    + REPO_FIELDUSAGE_SUBS + REPO_PRESERVE_SUBS + REPO_ORIGINS_SUBS + REPO_EVENTSIDE_SUBS + REPO_ORMREAD_SUBS + REPO_EVENTSYNC_SUBS + REPO_SETUPLIKE_SUBS + REPO_NAMESUGGEST_SUBS + REPO_PREVIEW_SUBS + REPO_FIELDMARK_SUBS + REPO_RUNTIMESOURCES_SUBS; { v156 FUSAGE: field-usage; v166 ORMT2-B: verify-preserve } // 1.56 scaffolds (WIKIGEN gen-wiki, GCP-C grid copy): '' until their lane names a sub-verb

function CommandLineFlag(const pFlag: string): Boolean;
var
  I: Integer;
begin
  Result:= False;
  for I:= 1 to ParamCount do
    if SameText(ParamStr(I), pFlag) then Exit(True);
end;

function CommandLineValue(const pFlag, pDefault: string): string;
var
  I: Integer;
begin
  Result:= pDefault;
  for I:= 1 to ParamCount - 1 do
    if SameText(ParamStr(I), pFlag) then Exit(ParamStr(I + 1));
end;

{ 2.6 ORMBIND26: every value of a repeatable option, in command line order }
function CommandLineValues(const pFlag: string): TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 1 to ParamCount - 1 do
    if SameText(ParamStr(I), pFlag) then
      Result:= Result + [ParamStr(I + 1)];
end;

function ResolveRepoPath(const pRepo, pProject: string; out pPath: string): Boolean;
begin
  pPath:= '';
  if pRepo <> '' then pPath:= ExpandFileName(pRepo)
  else if pProject <> '' then
  begin
    pPath:= LocateFieldRepository(ExpandFileName(pProject), '');
    if pPath = '' then pPath:= DefaultRepoPath(ExpandFileName(pProject));
  end;
  Result:= pPath <> '';
  if not Result then
    Writeln(ErrOutput, 'repo: give --repo <file> or --project <project file>');
end;

procedure PrintError(const pVerb: string; E: Exception);
begin
  Writeln(ErrOutput, 'repo ', pVerb, ': ', E.Message);
end;

{ Best-effort removal of a scratch file: a file that is already gone is not an error. }
procedure RemoveFile(const pFile: string);
begin
  if not DeleteFile(pFile) then Exit;
end;

function RepoInit(const pPath: string): Integer;
begin
  if TFile.Exists(pPath) then
  begin
    Writeln(ErrOutput, 'repo init: the file exists: ', pPath);
    Exit(EXIT_FAIL);
  end;
  CreateRepository(pPath);
  Writeln(pPath);
  Result:= EXIT_OK;
end;

function RepoInfo(const pPath: string; pJson: Boolean): Integer;
var
  Conn: TFDConnection;
  Query: TFDQuery;
  Table: TRepoTable;
  Root, Tables, Meta: TJSONObject;
  Version: Integer;
  Binds: TArray<TOrmDomainBind>;
begin
  if not TFile.Exists(pPath) then
  begin
    Writeln(ErrOutput, 'repo info: not a repository (file missing): ', pPath);
    Exit(EXIT_FAIL);
  end;
  Conn:= OpenRepository(pPath, True);
  try
    Version:= RepoSchemaVersion(Conn);
    Binds:= LoadDomainBinds(Conn);
    Query:= TFDQuery.Create(nil);
    try
      Query.Connection:= Conn;
      Query.FormatOptions.StrsTrim:= False;
      Query.Open('SELECT META_KEY, META_VALUE FROM DL_META ORDER BY META_KEY');
      if pJson then
      begin
        Root:= TJSONObject.Create;
        try
          Root.AddPair('path', pPath);
          Root.AddPair('schema_version', TJSONNumber.Create(Version));
          Tables:= TJSONObject.Create;
          Root.AddPair('tables', Tables);
          for Table in RepoTablesFor(Version) do
            Tables.AddPair(Table.Name, TJSONNumber.Create(RepoRowCount(Conn, Table.Name)));
          Meta:= TJSONObject.Create;
          Root.AddPair('meta', Meta);
          while not Query.Eof do
          begin
            Meta.AddPair(Query.Fields[0].AsString, Query.Fields[1].AsString);
            Query.Next;
          end;
          { 2.6 ORMBIND26: the saved domain bindings }
          var Bindings: TJSONArray:= TJSONArray.Create;
          Root.AddPair('domainBindings', Bindings);
          for var Bind: TOrmDomainBind in Binds do
          begin
            var Row: TJSONObject:= TJSONObject.Create;
            Bindings.AddElement(Row);
            Row.AddPair('domain', Bind.Domain);
            Row.AddPair('binding', Bind.Text);
          end;
          AddEventSideInfo(Root, Conn); { 2.9 FEV29-A }
          Writeln(Root.ToJSON);
        finally
          Root.Free;
        end;
      end
      else
      begin
        Writeln('repository: ', pPath);
        Writeln('schema_version: ', Version);
        for Table in RepoTablesFor(Version) do
          Writeln(Table.Name, ': ', RepoRowCount(Conn, Table.Name), ' rows');
        while not Query.Eof do
        begin
          if not Query.Fields[0].AsString.StartsWith(DOMAIN_BIND_META_PREFIX) then
            Writeln('meta ', Query.Fields[0].AsString, ': ', Query.Fields[1].AsString);
          Query.Next;
        end;
        for var Bind: TOrmDomainBind in Binds do
          Writeln('domain binding: ', Bind.Domain, ' = ', Bind.Text);
        Writeln('event sides: ', EventSideCountsText(CountEventSides(LoadEventSides(Conn)))); { 2.9 FEV29-A }
      end;
    finally
      Query.Free;
    end;
  finally
    Conn.Free;
  end;
  Result:= EXIT_OK;
end;

{ Opens the repository read-write, creating it when it is missing. }
function OpenOrCreateRepo(const pPath: string): TFDConnection;
begin
  if not TFile.Exists(pPath) then CreateRepository(pPath);
  Result:= OpenRepository(pPath, False);
end;

function RepoImportFb(const pPath, pConnection: string; pReplace: Boolean): Integer;
var
  Conn, Fb: TFDConnection;
  Stats: TArray<TRepoImportStat>;
  Stat: TRepoImportStat;
  Table: TRepoTable;
  Backup, Database: string;
  Copied, SrcCount: Integer;
begin
  Result:= EXIT_OK;
  Conn:= OpenOrCreateRepo(pPath);
  try
    if not RepoIsEmpty(Conn) then
    begin
      if not pReplace then
      begin
        Writeln(ErrOutput, 'repo import-fb: the repository is not empty; use --replace to overwrite it');
        Exit(EXIT_FAIL);
      end;
      Backup:= pPath + '.before-import-' + FormatDateTime('yyyymmdd-hhnnss', Now) + '.txt';
      BackupRepository(Conn, Backup);
      Writeln('before-import backup: ', Backup);
    end;
    Stats:= ImportFromFirebird(pConnection, Conn, pReplace);
    Fb:= OpenSourceConnection(pConnection, Database);
    try
      for Stat in Stats do
      begin
        Copied:= RepoRowCount(Conn, Stat.TableName);
        FindRepoTable(Stat.TableName, Table);
        if Stat.SourceRows < 0 then
          Writeln(Stat.TableName, ': ', Copied, ' rows (source table ', Table.SourceName, ' missing)')
        else
        begin
          SrcCount:= Integer(Fb.ExecSQLScalar('SELECT COUNT(*) FROM "' + Table.SourceName + '"'));
          Writeln(Stat.TableName, ': ', Copied, ' rows (source ', SrcCount, ')');
          if Copied <> SrcCount then Result:= EXIT_FAIL;
        end;
      end;
    finally
      Fb.Free;
    end;
  finally
    Conn.Free;
  end;
end;

function RepoBackup(const pPath, pOutFile: string): Integer;
var
  Conn: TFDConnection;
  Target: string;
begin
  if not TFile.Exists(pPath) then
  begin
    Writeln(ErrOutput, 'repo backup: the repository does not exist: ', pPath);
    Exit(EXIT_FAIL);
  end;
  Target:= if pOutFile <> '' then ExpandFileName(pOutFile) else pPath + '.txt';
  Conn:= OpenRepository(pPath, True);
  try
    BackupRepository(Conn, Target);
  finally
    Conn.Free;
  end;
  Writeln(Target);
  Result:= EXIT_OK;
end;

function RepoRestore(const pPath, pInFile: string; pReplace: Boolean): Integer;
var
  Conn: TFDConnection;
  Work: string;
  Fresh: Boolean;
  FileVersion: Integer;
begin
  if pInFile = '' then
  begin
    Writeln(ErrOutput, 'repo restore: give --in <backup file>');
    Exit(EXIT_FAIL);
  end;
  if not TFile.Exists(pInFile) then
  begin
    Writeln(ErrOutput, 'repo restore: the backup file does not exist: ', pInFile);
    Exit(EXIT_FAIL);
  end;
  Fresh:= not TFile.Exists(pPath);
  { A missing repository is built beside the target and renamed on success, so a
    malformed backup never leaves an empty repository behind. }
  Work:= if Fresh then pPath + '.restoring' else pPath;
  if Fresh then
  begin
    RemoveFile(Work);
    FileVersion:= BackupFileVersion(ExpandFileName(pInFile)); { a missing repository gets the backup's own schema version }
    { FR-BUGS B3: a schema-7 backup is restored INTO the current schema (the rows are migrated by the restore); older
      backups keep their own schema as before (the FR3 reader fixtures of schema 4 and 6 depend on it). 1.67 TT-1: a
      schema-8 text backup too (schema 9 only adds an empty table); a schema-8 FILE is made from a `--format sql` backup.
      2.15: into schema 14, not 15: the step to 15 shuts older engines out, so only repo migrate --apply makes it }
    if FileVersion = 0 then
      FileVersion:= REPO_SCHEMA_VERSION
    else if (FileVersion >= REPO_SCHEMA_VERSION_SLICE2) and (FileVersion < REPO_SCHEMA_VERSION_DATASET_EVENTS) then
      FileVersion:= REPO_SCHEMA_VERSION_DATASET_EVENTS;
    CreateRepository(Work, FileVersion);
  end;
  try
    Conn:= OpenRepository(Work, False);
    try
      RestoreRepository(Conn, ExpandFileName(pInFile), pReplace);
    finally
      Conn.Free;
    end;
  except
    on E: Exception do
    begin
      if Fresh then RemoveFile(Work);
      raise;
    end;
  end;
  if Fresh then TFile.Move(Work, pPath);
  Writeln(pPath);
  Result:= EXIT_OK;
end;

function GenMemTable(const pInFile, pOutFile: string): Integer;
var
  Source: string;
begin
  if pInFile = '' then
  begin
    Writeln(ErrOutput, 'repo gen-memtable: give --in <csv file>');
    Exit(EXIT_FAIL);
  end;
  try
    Source:= GenMemTableFromCsvFile(ExpandFileName(pInFile), CommandLineValue('--name', 'FDMemTable'));
  except
    on E: ECsvMemTableError do
    begin
      PrintError('gen-memtable', E);
      Exit(EXIT_FORMAT);
    end;
  end;
  if pOutFile <> '' then WriteGeneratedSource(ExpandFileName(pOutFile), Source)
  else Write(Source);
  Result:= EXIT_OK;
end;

{ 1.55 UPDORM Q2: the console question before update-orm --apply overwrites a hand-edited region. Only when stdin is a
  console: a pipe, a file, NUL or no console (the IDE plugin, a script, an agent) never waits for an answer and keeps the
  region. GetConsoleMode, not GetFileType: NUL is a character device too, and a prompt under `< NUL` reads end-of-file.
  v210 N46: stderr must be a console too -- the question is written there, and with stderr redirected (an agent, a CI step
  that keeps only the output) an open console stdin made the run wait for an answer nobody could see. }
function ConsoleAsk: TOrmAskOverwrite;
var
  Mode: DWORD;
begin
  Result:= nil;
  if not GetConsoleMode(GetStdHandle(STD_INPUT_HANDLE), Mode) or not GetConsoleMode(GetStdHandle(STD_ERROR_HANDLE), Mode) then
    Exit;
  Result:= function(const pFile, pRegionId: string): Boolean
    var
      Answer: string;
    begin
      Writeln(ErrOutput, Format('WARNING: %s: region %s is hand-edited (its body does not match the hash of its start marker).', [pFile, pRegionId]));
      Write(ErrOutput, 'Overwrite it with the generated code? YES overwrite / NO keep it for now [y/N]: ');
      Readln(Answer);
      Result:= MatchText(Trim(Answer), ['y', 'yes']);
    end;
end;

{ 2.6 ORMRESID26: what pStore knows of pName, for OrmPickUnit; a program or package is no unit to list }
function HitsOf(const pStore: ISymbolStore; const pName: string): TArray<TOrmSymbolHit>;
begin
  Result:= nil;
  for var S: TSymbol in pStore.FindSymbolsByExactName(pName) do
  begin
    var FileName: string:= ExtractFileName(pStore.GetFilePath(S.FileId));
    if MatchText(ExtractFileExt(FileName), ['.dpr', '.dpk']) then
      Continue;
    var H: TOrmSymbolHit:= Default(TOrmSymbolHit);
    H.UnitName:= ChangeFileExt(FileName, '');
    { unit level, or the value of an unscoped enumeration (visible unqualified: Unit.TEnum.Value) }
    H.AtUnitLevel:= SameText(S.QualifiedName, H.UnitName + '.' + S.Name);
    H.UnscopedEnumValue:= (S.Kind = skEnumValue) and
      TRegEx.IsMatch(S.QualifiedName, '(?i)^' + TRegEx.Escape(H.UnitName) + '\.\w+\.' + TRegEx.Escape(S.Name) + '$') and
      not pStore.GetSymbolById(S.ParentId).Directives.Contains('scopedenums');
    H.InImplementation:= SameText(S.Section, 'implementation');
    Result:= Result + [H];
  end;
end;

{ 2.11: the source file of unit pName; '' when no store has it or the file is gone. The stores are asked in their order. }
function UnitFileOf(const pStores: TArray<ISymbolStore>; const pName: string): string;
begin
  for var St: ISymbolStore in pStores do
    for var S: TSymbol in St.FindSymbolsByExactName(pName) do
    begin
      if S.Kind <> skUnit then
        Continue;
      Result:= St.GetFilePath(S.FileId);
      if TFile.Exists(Result) then
        Exit(TPath.GetFullPath(Result));
    end;
  Result:= '';
end;

{ 2.18: the unit pName when an index shows that it runs code at the start or the end of the program; '' = it does not, or no index has it }
function UnitWithStartCode(const pStores: TArray<ISymbolStore>; const pName: string): string;
begin
  Result:= '';
  for var St: ISymbolStore in pStores do
    for var U: TSymbol in St.FindSymbolsByExactName(pName) do
      if U.Kind = skUnit then
      begin
        for var S: TSymbol in St.FindSymbolsByFile(St.GetFilePath(U.FileId)) do
          if (S.Kind in [skInitialization, skFinalization]) or (S.IsClassMethod and (S.Kind in [skConstructor, skDestructor])) then
            Exit(U.Name);
        Exit;
      end;
end;

{ v240 ORMGEN24: '@unit:X' asks whether an index knows unit X at all (OrmRefreshUses removes only such a unit); '' = none does }
function IndexedUnitName(const pStores: TArray<ISymbolStore>; const pName: string): string;
begin
  Result:= '';
  for var St: ISymbolStore in pStores do
    for var S: TSymbol in St.FindSymbolsByExactName(pName) do
      if S.Kind = skUnit then
        Exit(S.Name);
end;

{ 2.6 ORMRESID26: every unit that declares pName outside its implementation part, with commas between them }
function DeclaringUnits(const pStores: TArray<ISymbolStore>; const pName: string): string;
begin
  var Units: TArray<string>:= nil;
  for var St: ISymbolStore in pStores do
    for var H: TOrmSymbolHit in HitsOf(St, pName) do
      if (H.AtUnitLevel or H.UnscopedEnumValue) and not H.InImplementation and not MatchText(H.UnitName, Units) then
        Units:= Units + [H.UnitName];
  Result:= string.Join(',', Units);
end;

{ 2.20: every unit with a class or record helper that has the member pName; with pOnly '' when another type has such a member too }
function HelperUnits(const pStores: TArray<ISymbolStore>; const pName: string; pOnly: Boolean): string;
begin
  var Units: TArray<string>:= nil;
  for var St: ISymbolStore in pStores do
    for var S: TSymbol in St.FindSymbolsByExactName(pName) do
    begin
      if S.ParentId = 0 then
        Continue;
      var Owner: TSymbol:= St.GetSymbolById(S.ParentId);
      if Owner.IsHelper then
      begin
        var UnitName: string:= ChangeFileExt(ExtractFileName(St.GetFilePath(S.FileId)), '');
        if not MatchText(UnitName, Units) then
          Units:= Units + [UnitName];
      end
      else if pOnly and (Owner.Kind in [skClass, skInterface, skRecord]) then
        Exit('');
    end;
  Result:= string.Join(',', Units);
end;

{ The unit the first index that can decide gives for pSymbol; '' = none can }
function PickedUnit(const pStores: TArray<ISymbolStore>; const pSymbol: string): string;
begin
  for var St: ISymbolStore in pStores do
    if OrmPickUnit(pSymbol, HitsOf(St, pSymbol), Result) then
      Exit;
  Result:= '';
end;

type
  { 2.6 ORMRESID26: the answers a resolver gave in this run; an interface, so it lives as long as the closure that holds it }
  IResolverAnswers = interface
    ['{1E500230-38C9-4A00-9638-19219151EC91}']
    function TryGet(const pSymbol: string; out pAnswer: string): Boolean;
    procedure Keep(const pSymbol, pAnswer: string);
  end;

  TResolverAnswers = class(TInterfacedObject, IResolverAnswers)
  private
    FAnswers: TDictionary<string, string>;
  public
    constructor Create;
    destructor Destroy; override;
    function TryGet(const pSymbol: string; out pAnswer: string): Boolean;
    procedure Keep(const pSymbol, pAnswer: string);
  end;

constructor TResolverAnswers.Create;
begin
  inherited Create;
  FAnswers:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
end;

destructor TResolverAnswers.Destroy;
begin
  FAnswers.Free;
  inherited;
end;

function TResolverAnswers.TryGet(const pSymbol: string; out pAnswer: string): Boolean;
begin
  Result:= FAnswers.TryGetValue(pSymbol, pAnswer);
end;

procedure TResolverAnswers.Keep(const pSymbol, pAnswer: string);
begin
  FAnswers.AddOrSetValue(pSymbol, pAnswer);
end;

{ v159 ORMGEN2 S6 (owner Q158-ORM-4): symbol -> declaring unit from the index DBs the generator verbs are given
  (--db = the project, --library-db = the platform library; the project answers first). A symbol counts when it is
  declared at unit level (qualified name = unit + name) outside an implementation section; two or more declaring
  units = '' (the generator's own table decides). nil when no DB is given or none opens.
  v160 ORMGEN3 item 9: the rows are weighed by OrmPickUnit -- a unit-level declaration beats an unscoped enum value,
  a compiler intrinsic (Integer) is System, never a library enum value of that name.
  2.11: '@file:X' (ORM_UNIT_FILE_QUERY) = the file of unit X. 2.18: '@init:X' (ORM_UNIT_START_QUERY) = X when it runs code at start.
  2.6 ORMRESID26: '@units:X' (ORM_UNITS_QUERY) = every unit that declares X; 2.20: '@helpers:X' (ORM_HELPERS_QUERY) = every
  unit with a helper that has the member X, '@onlyhelpers:X' (ORM_ONLY_HELPERS_QUERY) = those when no other type has it; each question reaches the index once. }
function IndexUnitResolver(const pDbs: TArray<string>): TOrmUnitResolver;
var
  Stores: TArray<ISymbolStore>;
  Ask: TOrmUnitResolver;
  Answers: IResolverAnswers;
begin
  Result:= nil;
  Stores:= nil;
  for var Db: string in pDbs do
    if (Db <> '') and TFile.Exists(Db) then
    begin
      var Ok: Boolean;
      var St: ISymbolStore:= OpenReadOnlyStore(ExpandFileName(Db), Ok, True);
      if Ok and (St <> nil) then
        Stores:= Stores + [St];
    end;
  if Stores = nil then
    Exit;
  Ask:= function(const pSymbol: string): string
    begin
      if pSymbol.StartsWith(ORM_UNIT_QUERY, True) then
        Result:= IndexedUnitName(Stores, pSymbol.Substring(Length(ORM_UNIT_QUERY)))
      else if pSymbol.StartsWith(ORM_UNIT_FILE_QUERY, True) then
        Result:= UnitFileOf(Stores, pSymbol.Substring(Length(ORM_UNIT_FILE_QUERY)))
      else if pSymbol.StartsWith(ORM_UNIT_START_QUERY, True) then
        Result:= UnitWithStartCode(Stores, pSymbol.Substring(Length(ORM_UNIT_START_QUERY)))
      else if pSymbol.StartsWith(ORM_UNITS_QUERY, True) then
        Result:= DeclaringUnits(Stores, pSymbol.Substring(Length(ORM_UNITS_QUERY)))
      else if pSymbol.StartsWith(ORM_HELPERS_QUERY, True) then
        Result:= HelperUnits(Stores, pSymbol.Substring(Length(ORM_HELPERS_QUERY)), False)
      else if pSymbol.StartsWith(ORM_ONLY_HELPERS_QUERY, True) then
        Result:= HelperUnits(Stores, pSymbol.Substring(Length(ORM_ONLY_HELPERS_QUERY)), True)
      else
        Result:= PickedUnit(Stores, pSymbol);
    end;
  Answers:= TResolverAnswers.Create;
  Result:= function(const pSymbol: string): string
    begin
      if Answers.TryGet(pSymbol, Result) then
        Exit;
      Result:= Ask(pSymbol);
      Answers.Keep(pSymbol, Result);
    end;
end;

{ The indexes the unit names are looked up in: --db and --library-db. 2.18: --clean-uses finds what is not given, the index of --project
  and the library index of its platform; nil = it found no project index. }
function UnitIndexes(pCleanUses: Boolean): TArray<string>;
begin
  var Project: string:= CommandLineValue('--project', '');
  var Db: string:= if pCleanUses then ResolveUsageDb(Project) else CommandLineValue('--db', '');
  if pCleanUses and ((Db = '') or not TFile.Exists(Db)) then
    Exit(nil);
  var Library_: string:= CommandLineValue('--library-db', '');
  Result:= [Db, Library_];
  if not pCleanUses or (Library_ <> '') then
    Exit;
  var Args: TArgs:= Default(TArgs);
  Args.ProjectPath:= Project;
  Result:= Result + ResolveLibraryDbs(Args);
end;

{ 1.66 ORMT2-D (T5): upgrade-orm-headers --fix-callers -- the resolved call sites of AssignI from the index of the calling
  project (--db), every receiver type (find-callers --receiver-type, T14); PlanUpgradeOrmHeaders keeps the converted tables' own. }
function LoadAssignICallerSites(const pSub: string; var pOpt: TOrmVerbOptions): Boolean;
const
  ASSIGNI_NAME = 'AssignI';
  ANY_RECEIVER = '*';
var
  Db: string;
  Ok: Boolean;
  St: ISymbolStore;
  Tally: TReceiverCallerTally;
  Row: TReceiverCallerRow;
  Site: TOrmCallerSite;
begin
  Result:= False;
  if not SameText(pSub, 'upgrade-orm-headers') then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': --fix-callers belongs to repo upgrade-orm-headers');
    Exit;
  end;
  Db:= CommandLineValue('--db', '');
  if (Db = '') or not TFile.Exists(Db) then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': --fix-callers needs --db <existing index of the project that calls AssignI, built before the upgrade>');
    Exit;
  end;
  St:= OpenReadOnlyStore(ExpandFileName(Db), Ok, True);
  if not Ok or (St = nil) then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': --fix-callers: cannot open the index ', Db);
    Exit;
  end;
  Tally:= Default(TReceiverCallerTally);
  for Row in ReceiverTypedCallersForName(St, ASSIGNI_NAME, ANY_RECEIVER, Tally) do
  begin
    Site.FileName:= Row.FullPath;
    Site.Line:= Row.Line;
    Site.Col:= Row.Col;
    Site.ReceiverType:= Row.ReceiverType;
    Site.TargetQName:= Row.TargetQName;
    pOpt.CallerSites:= pOpt.CallerSites + [Site];
  end;
  pOpt.CallersUntyped:= Tally.Untyped;
  Result:= True;
end;

{ ORMN166: the repo flags the ORM generator verbs read, and which verb does not take which. A flag of another repo verb (backup,
  regen, enum-gen ...) is taken by no ORM verb; the rest is taken by the verbs that read it (CLI.Repo RepoOrmVerb). }
const
  EXIT_UNKNOWN_FLAG = 3; { the code of the global "Unknown argument" refusal }
  OVERWRITE_FLAG    = '--overwrite-edited';
  CLEAN_USES_FLAG   = '--clean-uses'; { 2.18: update-orm }
  OTHER_VERB_FLAGS: array[0..15] of string = ('--backup-dir', '--backup-name', '--verify', '--keep', '--impl', '--plan-dir', '--seed-dir',
    '--backup-manifest', '--for-swap', '--discard', '--legacy', '--map', '--to-bytetag', '--before', '--after', '--charset');

{ The first flag on the command line that pSub does not take, or ''. gen-orm reads none of --overwrite-edited (update-orm),
  --include-edited (adopt-regions), --fix-callers (upgrade-orm-headers), --tests-dir (gen-orm-tests). }
function UnsupportedOrmFlag(const pSub: string): string;
var
  I: Integer;
begin
  Result:= '';
  for I:= 1 to ParamCount do
  begin
    if MatchText(ParamStr(I), OTHER_VERB_FLAGS) then Exit(ParamStr(I));
    if MatchText(pSub, ['adopt-regions', 'upgrade-orm-headers']) and MatchText(ParamStr(I), ['--domain-bind', '--stream-form', '--base-units', '--begin-end']) then Exit(ParamStr(I));
    if not MatchText(pSub, ['gen-orm', 'update-orm', 'gen-dataservice']) and SameText(ParamStr(I), '--field-events') then Exit(ParamStr(I));
    if not MatchText(pSub, ['gen-orm', 'update-orm']) and SameText(ParamStr(I), '--field-labels') then Exit(ParamStr(I));
    if not MatchText(pSub, ['update-orm', 'gen-dataservice']) and SameText(ParamStr(I), '--new-key-reply') then Exit(ParamStr(I));
    if not MatchText(pSub, ['update-orm', 'gen-dataservice']) and SameText(ParamStr(I), '--list-delete') then Exit(ParamStr(I));
    if not SameText(pSub, 'update-orm') and MatchText(ParamStr(I), ['--legacy-exit-codes', CLEAN_USES_FLAG]) then Exit(ParamStr(I));
    if SameText(pSub, 'gen-orm') and MatchText(ParamStr(I), [OVERWRITE_FLAG, '--include-edited', '--fix-callers', '--tests-dir']) then
      Exit(ParamStr(I));
  end;
end;

{ MSG312: asked before anything else, so an option of another repo verb is named even while --repo is still missing.
  True = the reason is on stderr; always False for a verb that is no generator. }
function RefusedOrmFlag(const pSub: string): Boolean;
begin
  if not MatchText(pSub, ['gen-orm', 'update-orm', 'gen-dataservice', 'upgrade-orm-headers', 'adopt-regions', 'gen-orm-tests']) then Exit(False);
  var BadFlag: string:= UnsupportedOrmFlag(pSub);
  Result:= BadFlag <> '';
  if Result then
    { one line: the list WriteUnknownOption adds holds the options of every repo verb }
    WriteCliError(CLI_ERR_UNKNOWN_FLAG, Format('unknown option %s for repo %s: repo %1:s does not take it%s',
      [BadFlag, pSub, if SameText(BadFlag, OVERWRITE_FLAG) then '; repo update-orm does' else '']), CommandLineWantsJson, 'flag', BadFlag)
  else if SameText(ParamStr(ParamCount), OVERWRITE_FLAG) then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': ', OVERWRITE_FLAG, ' needs a value: the numbers of the regions, such as 3,9, or all');
    Result:= True;
  end;
end;

{ 1.52 TTGEN, 1.54 TT-GENFIX: the generator verbs; dry run (diff) unless --apply. 1.65 ORMT-B: adopt-regions (T4) and
  --json (T7): one JSON plan document on stdout, whatever the exit code. 2.14: pOut takes the output instead of the console. }
function RepoOrmVerb(const pSub, pPath: string; pJson: Boolean; pOut: TStrings = nil): Integer;
var
  Opt: TOrmVerbOptions;
  Lines: TStringList;
begin
  Opt:= Default(TOrmVerbOptions);
  Opt.Sub:= pSub;
  Opt.RepoPath:= pPath;
  Opt.CodeDir:= CommandLineValue('--code-dir', '');
  Opt.ServerDir:= CommandLineValue('--server-dir', '');
  Opt.ClientDir:= CommandLineValue('--client-dir', '');
  Opt.Tables:= CommandLineValue('--table', '');
  Opt.Apply:= CommandLineFlag('--apply');
  Opt.Backup:= not CommandLineFlag('--no-backup');
  Opt.OverwriteEdited:= CommandLineValue(OVERWRITE_FLAG, '');
  Opt.LegacyExitCodes:= CommandLineFlag('--legacy-exit-codes');
  var CleanUses: Boolean:= CommandLineFlag(CLEAN_USES_FLAG);
  Opt.Resolver:= IndexUnitResolver(UnitIndexes(CleanUses));
  if CleanUses and not Assigned(Opt.Resolver) then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': ', CLEAN_USES_FLAG, ' needs the index of the project: give --project <project file> of an indexed project, or --db <index>. No unit was changed.');
    Exit(EXIT_FAIL);
  end;
  Opt.Json:= pJson;
  Opt.IncludeEdited:= CommandLineFlag('--include-edited');
  { 1.66 ORMT2-B (T10): every --apply is recorded (manifest + before-bytes) unless --no-manifest }
  if Opt.Apply and not CommandLineFlag('--no-manifest') then
    Opt.RunDir:= CommandLineValue('--run-dir', OrmRunDefaultDir(pPath));
  if CommandLineFlag('--fix-callers') and not LoadAssignICallerSites(pSub, Opt) then
    Exit(EXIT_FAIL);
  Opt.TestsDir:= CommandLineValue('--tests-dir', ''); { 1.66 ORMT2-C: gen-orm-tests }
  if Opt.Apply and (pSub = 'update-orm') then
    Opt.Ask:= ConsoleAsk();
  { B33 (1.52): region 9 binding form; legacy = the form the ORM3 units carry }
  Opt.SaveFormNamed:= CommandLineValue('--save-form', '') <> '';
  case IndexText(CommandLineValue('--save-form', 'legacy'), ['legacy', 'current']) of
    SAVE_FORM_LEGACY: Opt.SaveForm:= osfLegacy;
    SAVE_FORM_CURRENT: Opt.SaveForm:= osfCurrent;
  else
    Writeln(ErrOutput, 'repo ', pSub, ': --save-form takes legacy or current');
    Exit(EXIT_FAIL);
  end;
  { 2.12: unnamed, a unit keeps the form it has }
  if (pSub = 'update-orm') and not Opt.SaveFormNamed then
    Opt.SaveForm:= osfKept;
  { 2.5 ORMBINDTS25 (opt-in): region 9 binds a TSQLTimeStamp with the project's own routine, <Unit>.<Routine> }
  Opt.TimeStampBind:= CommandLineValue('--timestamp-bind', '');
  if (Opt.TimeStampBind <> '') and not TRegEx.IsMatch(Opt.TimeStampBind, '\A[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*\z') then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': --timestamp-bind takes <Unit>.<Routine>, <Routine> or ', ORM_TS_BIND_NONE, ', e.g. uMyDates.BindTimeStamp');
    Exit(EXIT_FAIL);
  end;
  { 2.5 ORMBINDSETTING25: --save keeps the value as the repository setting (DL_META timestamp_bind) for every later run;
    none clears it; written by --apply only }
  { 2.6 ORMBIND26: --domain-bind, checked against the repository by RunOrmGenVerb; --save keeps it too, also from gen-orm }
  Opt.DomainBinds:= CommandLineValues('--domain-bind');
  { 2.7 ORMBIN27: the generator without the MStreams form, and the public base units; RunOrmGenVerb checks the values.
    adopt-regions and upgrade-orm-headers have refused both options before this point }
  Opt.StreamForm:= string.Join(',', CommandLineValues('--stream-form'));
  Opt.BaseUnits:= string.Join(',', CommandLineValues('--base-units'));
  Opt.BeginEnd:= string.Join(',', CommandLineValues('--begin-end'));
  { 2.16: the labels as attributes of the row classes }
  Opt.FieldLabels:= string.Join(',', CommandLineValues('--field-labels'));
  if (CommandLineValues('--field-labels') <> nil) and not MatchText(Opt.FieldLabels, ['on', 'off']) then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': --field-labels takes on or off');
    Exit(EXIT_FAIL);
  end;
  { 2.12: opt-in per run; client and server have to agree about the reply }
  Opt.NewKeyReply:= CommandLineFlag('--new-key-reply');
  Opt.ListDelete:= CommandLineFlag('--list-delete');
  { 2.9 FEV29-B: stored field events in the generated units }
  if (CommandLineValues('--field-events') <> nil) and (not ParseFieldEvents(string.Join(',', CommandLineValues('--field-events')), Opt.FieldEvents) or (Opt.FieldEvents = feLeave)) then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': --field-events takes on or off');
    Exit(EXIT_FAIL);
  end;
  if Opt.FieldEvents = feOn then
    Opt.Globals:= EventGlobalFinder(CommandLineValue('--db', ''));
  var Savable: Boolean:= (Opt.DomainBinds <> nil) or (Opt.StreamForm + Opt.BaseUnits + Opt.BeginEnd + Opt.FieldLabels <> '');
  Opt.SaveSetting:= CommandLineFlag('--save') and (MatchText(pSub, ['update-orm', 'gen-dataservice']) or Savable);
  if Opt.SaveSetting and SameText(pSub, 'gen-orm-tests') then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': --save belongs to gen-orm, update-orm and gen-dataservice');
    Exit(EXIT_FAIL);
  end;
  if Opt.SaveSetting and (Opt.TimeStampBind = '') and not Savable then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': --save needs --timestamp-bind <Unit>.<Routine> (or ', ORM_TS_BIND_NONE, ' to clear the setting), --domain-bind, --stream-form, --base-units, --begin-end or --field-labels');
    Exit(EXIT_FAIL);
  end;
  Lines:= TStringList.Create;
  try
    Result:= RunOrmGenVerb(Opt, Lines);
    if pOut <> nil then pOut.AddStrings(Lines)
    else if (Result = EXIT_OK) or (pJson and Lines.Text.StartsWith('{')) then Write(Lines.Text) else Write(ErrOutput, Lines.Text);
  finally
    Lines.Free;
  end;
end;

{ import-fb reads Firebird and needs --connection (seed-fb / refresh-schema: DRagLint.CLI.RepoSchema). }
function RepoFbVerb(const pSub, pPath, pConnection: string; pReplace: Boolean): Integer;
begin
  Result:= EXIT_FAIL;
  if pConnection = '' then
    Writeln(ErrOutput, 'repo ', pSub, ': give --connection "Database=...;User=...;Password=..."')
  else
    Result:= RepoImportFb(pPath, pConnection, pReplace);
end;

{ 2.14 REPOCHECK314: check-all; the ORM units are planned by update-orm itself, with the options of this command line }
function RepoCheckAll(const pPath, pConnection: string; pJson: Boolean): Integer;
begin
  Result:= RunRepoCheckAllVerb(pPath, pConnection, pJson,
    function: string
    begin
      var Lines: TStringList:= TStringList.Create;
      try
        RepoOrmVerb('update-orm', pPath, True, Lines);
        Result:= Lines.Text;
      finally
        Lines.Free;
      end;
    end);
end;

function UnitsOfName(const pProject: string): TFunc<string, string>; forward;
function UnitsOfNameIfIndexed(const pProject: string): TFunc<string, string>; forward;

function DispatchRepo(const pSub, pRepo, pProject, pConnection, pInFile, pOutFile: string;  // dl:ok too-many-parameters@fd6f -- REVIEWED 2026-11-17 v152 TTE: same flag list as RunRepoVerb, split out only to keep the exception handler apart
  pReplace, pJson: Boolean): Integer;
var
  Path: string;
begin
  Result:= EXIT_FAIL;
  if SameText(pSub, 'gen-memtable') then Exit(GenMemTable(pInFile, pOutFile));
  if RefusedOrmFlag(pSub) then Exit(EXIT_UNKNOWN_FLAG);
  { before the path is asked for: its missing is "could not check" (2), never the 1 that means differences }
  if IsRepoCheckAllSub(pSub) then
  begin
    if pRepo + pProject <> '' then ResolveRepoPath(pRepo, pProject, Path) else Path:= '';
    Exit(RepoCheckAll(Path, pConnection, pJson));
  end;
  if IsRepoCompareDbSub(pSub) then Exit(RunRepoCompareDb(pConnection, pJson)); // 2.14 REPOCHECK314: two databases, no repository
  if not ResolveRepoPath(pRepo, pProject, Path) then Exit(if SameText(pSub, 'check-const') then EXIT_FORMAT else EXIT_FAIL);
  if MatchText(pSub, ['gen-orm', 'update-orm', 'gen-dataservice', 'upgrade-orm-headers', 'adopt-regions', 'gen-orm-tests']) then Exit(RepoOrmVerb(pSub, Path, pJson));
  if IsRepoModelSub(pSub) then Exit(RunRepoModelVerb(pSub, Path, pJson)); // 1.53 FR-MODEL: migrate, check
  if IsRepoPathsSub(pSub) then Exit(RunRepoPathsVerb(Path, pJson)); // 1.55 XTABLE X2: paths
  if MatchText(pSub, ['gen-const', 'check-const']) then // 1.53 FR-CONSTGEN / FR-PRELOAD
    Exit(if SameText(pSub, 'gen-const') then RunRepoGenConst(Path, pOutFile) else RunRepoCheckConst(Path));
  if IsRepoFibConsumerSub(pSub) then Exit(RunRepoFibConsumerVerb(Path, pOutFile)); // v163 RG-FIB: gen-fib-consumer
  if IsRepoSchemaSub(pSub) then Exit(RunRepoSchemaVerb(pSub, Path, pConnection, pJson)); // 1.53 FR-SCHEMA: seed-fb, refresh-schema
  if IsRepoImportFieldsSub(pSub) then Exit(RunRepoImportFieldsVerb(Path, pJson)); // 2.4 FIELDIMP24: import-fields
  if IsRepoDfmSub(pSub) then Exit(RunRepoDfmVerb(Path, pJson)); // 1.54 TT-DFMREAD: read-dfm
  if IsRepoReconcileSub(pSub) then Exit(RunRepoReconcileVerb(Path, pJson)); // 1.69 TT-RECON-ENG: reconcile
  if IsRepoNameSuggestSub(pSub) then Exit(RunRepoNameSuggestVerb(pSub, Path, pJson)); // 2.14 SUGGEST315: suggest-by-name; 2.18: suggest-by-domain
  if IsRepoEventSideSub(pSub) then Exit(RunRepoEventSideVerb(Path, pJson)); // 2.9 FEV29-A: event-side
  if IsRepoFieldMarkSub(pSub) then Exit(RunRepoFieldMarkVerb(pSub, Path, pJson)); // 2.15 SCHEMA315: long-label, sensitive
  if IsRepoOrmReadSub(pSub) then Exit(RunRepoOrmReadVerb(Path, pJson)); // 2.9 FEV29-D: read-orm
  if IsRepoEventSyncSub(pSub) then Exit(RunRepoEventSyncVerb(Path, pJson)); // 2.9 FEV29-C: sync-events
  if IsRepoOriginsSub(pSub) then Exit(RunRepoOriginsVerb(Path)); // 2.2 LSPSORIG: read-origins
  if IsRepoDfmWriteSub(pSub) then Exit(RunRepoDfmWriteVerb(pSub, Path, pJson)); // 1.54 TT-DFMWRITE
  if IsRepoHandlersSub(pSub) then Exit(RunRepoHandlersVerb(pSub, Path, pJson)); // 1.54 TT-HANDLERS
  if IsRepoWikiSub(pSub) then Exit(RunRepoWikiVerb(pSub, Path, pJson)); // 1.56 WIKIGEN
  if IsRepoGridCopySub(pSub) then Exit(RunRepoGridCopyVerb(pSub, Path, pJson)); // 1.56 GCP-C
  if IsRepoGridReadSub(pSub) then Exit(RunRepoGridReadVerb(pSub, Path, pJson)); // v160 FR-READ
  if IsRepoGridWriteSub(pSub) then Exit(RunRepoGridWriteVerb(pSub, Path, pJson)); // v160 FR-WRITE
  if IsRepoCalcGenSub(pSub) then Exit(RunRepoCalcGenVerb(pSub, Path, pJson)); // v161 FR2-CALC
  if IsRepoEventGenSub(pSub) then Exit(RunRepoEventGenVerb(pSub, Path, pJson, UnitsOfNameIfIndexed(pProject))); // v161 FR2-EVENTS
  if IsRepoLookupSub(pSub) then Exit(RunRepoLookupVerb(pSub, Path, pJson)); // v162 LOOKUP-RES
  if IsRepoLookupLayerSub(pSub) then Exit(RunRepoLookupLayerVerb(pSub, Path, pJson)); // v162 LOOKUP-LAYER
  if SameText(pSub, 'describe') then Exit(RunRepoDescribeVerb(Path, pJson)); // v162 FR3-CLI describe (literal here so featuregen's sub-verb harvest, which reads only src\cli, sees it)
  if IsRepoRegenPlanSub(pSub) then Exit(RunRepoRegenPlanVerb(Path)); // v164 RG-A regen-plan
  if IsRepoDdlSub(pSub) then Exit(RunRepoDdlVerb(Path)); // v250 ORMDDL25 repo ddl
  { v156 BK-Z : --format sql|zip; text stays the default and goes through the case below }
  if SameText(pSub, 'backup') and IsRepoFormatBackup then Exit(RunRepoFormatBackup(Path, pOutFile));
  if SameText(pSub, 'restore') and IsRepoFormatBackup then Exit(RunRepoFormatRestore(Path, pInFile, pReplace));
  case IndexText(pSub, ['init', 'info', 'backup', 'restore', 'alter-table']) of
    LOCAL_INIT: Result:= RepoInit(Path);
    LOCAL_INFO: Result:= RepoInfo(Path, pJson);
    LOCAL_BACKUP: Result:= RepoBackup(Path, pOutFile);
    LOCAL_RESTORE: Result:= RepoRestore(Path, pInFile, pReplace);
    LOCAL_ALTER: Result:= RunRepoAlterTable(Path, pConnection, pJson); // 1.54 TT-ALTER
  else
    Result:= RepoFbVerb(pSub, Path, pConnection, pReplace);
  end;
end;

{ 1.54: the lanes whose units carry their own sub-verbs (TT-DFMREAD, TT-DFMWRITE, TT-HANDLERS); 1.56: WIKIGEN, GCP-C. }
{ 1.56 GCP-C copy-grid, 1.60 FR-READ read-grid / FR-WRITE write-grid. }
function IsGridLaneSub(const pSub: string): Boolean;
begin
  Result:= IsRepoGridCopySub(pSub) or IsRepoGridReadSub(pSub) or IsRepoGridWriteSub(pSub)
    or IsRepoCalcGenSub(pSub) or IsRepoEventGenSub(pSub) or IsRepoDescribeSub(pSub); { v161 FRAME2; v162 FR3-CLI }
end;

{ v162: lookup-source (LOOKUP-RES), gen-lookup-layer (LOOKUP-LAYER), describe (FR3-CLI). }
function IsV162LaneSub(const pSub: string): Boolean;
begin
  Result:= IsRepoLookupSub(pSub) or IsRepoLookupLayerSub(pSub) or IsRepoDescribeSub(pSub);
end;

function IsLaneSub(const pSub: string): Boolean;
begin
  Result:= IsRepoDfmSub(pSub) or IsRepoReconcileSub(pSub) or IsRepoDfmWriteSub(pSub) or IsRepoHandlersSub(pSub)
    or IsRepoWikiSub(pSub) or IsRepoOriginsSub(pSub) or IsRepoEventSideSub(pSub) or IsRepoOrmReadSub(pSub) or IsRepoEventSyncSub(pSub) or IsRepoFieldMarkSub(pSub); { 2.2 LSPSORIG; 2.9 FEV29-A, FEV29-D, FEV29-C; 2.15 SCHEMA315 }
  Result:= Result or IsGridLaneSub(pSub) or IsV162LaneSub(pSub) or IsRepoFibConsumerSub(pSub); { v163 RG-FIB }
  Result:= Result or IsRepoRegenPlanSub(pSub) or IsRepoDdlSub(pSub) or IsRepoRegenVerifySub(pSub) or IsRepoRegenBuildSub(pSub); { v164 RG-A, v165 RG-B }
  Result:= Result or IsRepoImportFieldsSub(pSub) or IsRepoCheckAllSub(pSub) or IsRepoCompareDbSub(pSub) or IsRepoNameSuggestSub(pSub); { 2.4 FIELDIMP24; 2.14 REPOCHECK314; 2.14 SUGGEST315 }
end;

{ 2.19: the units that declare a name (2.20: '.Name' = that have a helper with this member), from the index of the project (--project) and the library index (--library-db, else the one of the
  configuration). The indexes are opened by the first question: most runs ask none. }
function NameIndexes(const pProject: string): TArray<string>;
begin
  var Args: TArgs:= Default(TArgs);
  Args.ProjectPath:= pProject;
  var LibraryDb: string:= CommandLineValue('--library-db', '');
  Result:= [LibraryDb];
  if LibraryDb = '' then
    Result:= ResolveLibraryDbs(Args);
  if pProject <> '' then
    Result:= [ResolveUsageDb(pProject)] + Result;
end;

{ 2.20: UnitsOfName, or nil when there is no index to ask: repo gen-events then writes as before }
function UnitsOfNameIfIndexed(const pProject: string): TFunc<string, string>;
begin
  for var Db: string in NameIndexes(pProject) do
    if (Db <> '') and TFile.Exists(Db) then
      Exit(UnitsOfName(pProject));
  Result:= nil;
end;

function UnitsOfName(const pProject: string): TFunc<string, string>;
var
  IsOpen: Boolean;
  Resolver: TOrmUnitResolver;
begin
  IsOpen:= False;
  Resolver:= nil;
  Result:= function(pName: string): string
    begin
      if not IsOpen then
      begin
        IsOpen:= True;
        Resolver:= IndexUnitResolver(NameIndexes(pProject));
      end;
      if not Assigned(Resolver) then
        Exit('');
      Result:= Resolver(if pName.StartsWith('..') then ORM_ONLY_HELPERS_QUERY + pName.Substring(Length('..'))
        else if pName.StartsWith('.') then ORM_HELPERS_QUERY + pName.Substring(1) else ORM_UNITS_QUERY + pName);
    end;
end;

{ 2.14 LIKETHAT314: without --repo and --project the source form alone is read. }
function RunSetupLike(const pRepo, pProject: string; pJson: Boolean): Integer;
var
  VPath: string;
begin
  VPath:= '';
  if (pRepo <> '') or (pProject <> '') then ResolveRepoPath(pRepo, pProject, VPath);
  if (VPath <> '') and not FileExists(VPath) then
  begin
    if pRepo = '' then Exit(RunRepoSetupLikeVerb('', pJson, UnitsOfName(pProject))); // a project without a repository

    Writeln(ErrOutput, 'repo setup-like: the repository does not exist: ', VPath, '. Without --repo and --project the source form alone is read');
    Exit(EXIT_FAIL);
  end;
  Result:= RunRepoSetupLikeVerb(VPath, pJson, UnitsOfName(pProject));
end;

function IsImplementedSub(const pSub: string): Boolean;
begin
  Result:= MatchText(pSub, ['init', 'info', 'import-fb', 'seed-fb', 'refresh-schema', 'backup',
    'restore', 'gen-memtable', 'gen-orm', 'update-orm', 'gen-dataservice', 'upgrade-orm-headers', 'adopt-regions',
    'gen-orm-tests', 'gen-const', 'check-const', 'alter-table']) or IsRepoModelSub(pSub) or IsRepoPathsSub(pSub) or IsLaneSub(pSub);
end;

function RunRepoVerb(const pSub, pRepo, pProject, pConnection, pInFile, pOutFile: string;  // dl:ok too-many-parameters@96de -- REVIEWED 2026-11-17 v152 TTE: one positional per CLI flag keeps the CLI.pas dispatch a single line with no options builder there (FRAME contract, TT plan section 6 E1 shape)
  pReplace, pJson: Boolean): Integer;
begin
  if SameText(pSub, 'gen-param-array') then Exit(RunGenParamArray(pProject, pInFile, pJson)); // reads no repository: dispatched before ResolveRepoPath
  if IsRepoEnumCandSub(pSub) then Exit(RunRepoEnumCandVerb(pSub, pRepo, pProject, pConnection, pOutFile, pJson)); { v164 ENUMCAND: reads the project indexes; --repo / --connection optional }
  if SameText(pSub, 'alter-table') and IsAlterToBytetag then Exit(RunRepoAlterToBytetag(pInFile, pOutFile)); { v165 ORMT-C E3: reads no repository, opens no database }
  if IsRepoEnumGenSub(pSub) then Exit(RunRepoEnumGenVerb(pSub, pRepo, pProject, pConnection, pInFile, pOutFile)); { v164 ENUMGEN: reads no repository }
  if IsRepoRegenVerifySub(pSub) then Exit(RunRepoRegenVerifyVerb); { v164 RG-A: reads no repository }
  if IsRepoRegenBuildSub(pSub) then Exit(RunRepoRegenBuildVerb); { v165 RG-B: reads no repository }
  if IsRepoFieldUsageSub(pSub) then Exit(RunRepoFieldUsageVerb(pSub, pProject, pJson)); { v156 FUSAGE: reads the project index, no repository }
  if IsRepoRuntimeSourcesSub(pSub) then Exit(RunRepoRuntimeSourcesVerb(ResolveUsageDb(pProject), pJson)); { 2.16 FIELDREPO316: reads the project index, no repository }
  if IsRepoPreviewSub(pSub) then { 2.14 PREVIEW315 }
  begin
    var RepoFile: string;
    if not ResolveRepoPath(pRepo, pProject, RepoFile) then Exit(EXIT_FORMAT);
    Exit(RunRepoPreviewVerb(RepoFile, pProject, pConnection, pOutFile, pJson));
  end;
  if IsRepoSetupLikeSub(pSub) then Exit(RunSetupLike(pRepo, pProject, pJson)); { 2.14 LIKETHAT314: the repository is optional }
  if IsRepoFibSub(pSub) then Exit(RunRepoFibVerb(pSub, pProject, pOutFile, pJson)); // 1.54 TT-FIB: reads no repository either
  if IsRepoDbBackup(pSub, pConnection) then Exit(RunRepoDbBackup(pRepo, pConnection, pJson)); // 1.54 ALTERBK: a database backup needs no repository
  if IsRepoPreserveSub(pSub) then { v166 ORMT2-B: verify-preserve, restore --run; the repository only locates a bare run id }
    Exit(RunRepoPreserveVerb(pSub,
      function: string
      var
        P: string;
      begin
        Result:= if ResolveRepoPath(pRepo, pProject, P) then OrmRunDefaultDir(P) else '';
      end, pJson));
  if not IsImplementedSub(pSub) then
  begin
    Writeln(ErrOutput, 'repo: unknown sub-verb "', pSub, '"; use one of: ', SUB_VERBS);
    Exit(EXIT_FAIL);
  end;
  try
    Result:= DispatchRepo(pSub, pRepo, pProject, pConnection, pInFile, pOutFile, pReplace, pJson);
  except
    on E: ERepoBackupFormatError do
    begin
      PrintError(pSub, E);
      Result:= EXIT_FORMAT;
    end;
    on E: Exception do
    begin
      PrintError(pSub, E);
      Result:= if (E is ERepoError) and E.Message.Contains('does not match') then EXIT_FORMAT else EXIT_FAIL;
    end;
  end;
end;

end.
