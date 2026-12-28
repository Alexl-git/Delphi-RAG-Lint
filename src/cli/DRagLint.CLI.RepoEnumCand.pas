unit DRagLint.CLI.RepoEnumCand;

{ drag-lint 1.64 lane ENUMCAND -- the `repo enum-candidates` sub-verb (ORM3 enum tool E1): which columns,
  fields and properties of one or more projects are really enums. Read-only. The work is
  DRagLint.FieldRepo.EnumCandReport (code, DFM, column type) and DRagLint.FieldRepo.EnumCandDb (database
  values, only with --connection). DRagLint.CLI.Repo dispatches here before it resolves a repository:
  --repo is optional and only adds the column types of DL_FIELDS_INFO. }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  REPO_ENUMCAND_SUBS = ', enum-candidates';

/// <summary>True for the sub-verb this unit runs.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True for enum-candidates.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RunRepoVerb (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(pSub, SUB_VERB)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoEnumCandSub(const pSub: string): Boolean;

/// <summary>Runs `repo enum-candidates [--db <index> ...] [--project <x.dproj>] [--repo <file.dlrepo>]
/// [--connection "<firebird>"] [--fields "A,B"] [--json] [--output <file>]`.</summary>
/// <param name="pSub">The sub-verb, IsRepoEnumCandSub(pSub) is True.</param>
/// <param name="pRepo">--repo, '' when absent: a field repository read for the column types.</param>
/// <param name="pProject">--project, '' when absent: its index is used when no --db is given.</param>
/// <param name="pConnection">--connection, '' when absent: a Firebird database read (read-only snapshot) for the
/// column types and the distinct values.</param>
/// <param name="pOutFile">--output, '' = standard output.</param>
/// <param name="pJson">--json: one JSON object (format enum-candidates/1) instead of text.</param>
/// <returns>0 = ok (also with no candidate); 1 = an index, the repository or the database cannot be read;
/// 2 = usage error (no index).</returns>
/// <remarks>
/// Every --db is read (CLIENT + SERVER indexes in one run); a unit indexed by two is scanned once.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RunRepoVerb (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: Default, DRagLint.CLI.RepoEnumCand.FlagValues, DRagLint.CLI.RepoEnumCand.ResolveDbs, DRagLint.CLI.RepoEnumCand.SplitFields, DRagLint.Core.DirWalk.CreateFolderOf, DRagLint.FieldRepo.EnumCandDb.TEnumCandDb.Fill, DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.Collect, DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.Score, DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.ToJson, DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.ToText, System.SysUtils.FileExists, System.SysUtils.TEncoding.GetUTF8, System.SysUtils.TStringHelper.Join/2, Write, Writeln</para>
/// <para>Returns: EXIT_USAGE; EXIT_FAIL; EXIT_OK</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.RepoEnumCand.FlagValues"/>
/// <seealso cref="DRagLint.CLI.RepoEnumCand.ResolveDbs"/>
/// <seealso cref="DRagLint.CLI.RepoEnumCand.SplitFields"/>
/// <seealso cref="DRagLint.Core.DirWalk.CreateFolderOf"/>
/// <seealso cref="DRagLint.FieldRepo.EnumCandDb.TEnumCandDb.Fill"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoEnumCandVerb(const pSub, pRepo, pProject, pConnection, pOutFile: string; pJson: Boolean): Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.DirWalk,
  System.SysUtils
  , System.Classes
  , System.IOUtils
  , DRagLint.CLI.ConsumerDbs
  , DRagLint.CLI.Common
  , DRagLint.Index.Manifest
  , DRagLint.FieldRepo.EnumCandReport
  , DRagLint.FieldRepo.EnumCandDb
  ;

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  SUB_VERB = 'enum-candidates';
  FLAG_DB = '--db';
  FLAG_FIELDS = '--fields';

function IsRepoEnumCandSub(const pSub: string): Boolean;
begin
  Result:= SameText(pSub, SUB_VERB);
end;

{ Every value of a repeated flag, in command-line order. }
function FlagValues(const pFlag: string): TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 1 to ParamCount - 1 do
    if SameText(ParamStr(I), pFlag) then Result:= Result + [ParamStr(I + 1)];
end;

function SplitFields(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var LName: string in pText.Split([',']) do
    if Trim(LName) <> '' then Result:= Result + [UpperCase(Trim(LName))];
end;

{ The --db values, else the project index the manifest names for --project; nil = none. }
function ResolveDbs(const pProject: string): TArray<string>;
var
  LManifest: TIndexManifest;
  LClaimants: TArray<string>;
  LDb: string;
begin
  Result:= FlagValues(FLAG_DB);
  if (Result <> nil) or (pProject = '') then Exit;
  LManifest:= LoadManifestForProject(ExtractFilePath(ParamStr(0)), pProject);
  if ResolveOwnProjectDb(LManifest, pProject, LDb, LClaimants) = pdmUnique then Result:= [LDb];
end;

function RunRepoEnumCandVerb(const pSub, pRepo, pProject, pConnection, pOutFile: string; pJson: Boolean): Integer;
var
  LOptions: TEnumCandOptions;
  LStats: TEnumCandStats;
  LCands: TArray<TEnumCandidate>;
  LText: string;
begin
  LOptions:= Default(TEnumCandOptions);
  LOptions.ProjectDbs:= ResolveDbs(pProject);
  if LOptions.ProjectDbs = nil then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': no project index; give --db <file> (repeatable) or --project <project file> with an index');
    Exit(EXIT_USAGE);
  end;
  for var LDb: string in LOptions.ProjectDbs do
    if not FileExists(LDb) then
    begin
      Writeln(ErrOutput, 'repo ', pSub, ': no such index: ', LDb);
      Exit(EXIT_FAIL);
    end;
  LOptions.RepoFile:= pRepo;
  LOptions.Fields:= SplitFields(string.Join(',', FlagValues(FLAG_FIELDS)));
  try
    LCands:= TEnumCandReport.Collect(LOptions, LStats);
    if pConnection <> '' then TEnumCandDb.Fill(pConnection, LCands);
    TEnumCandReport.Score(LCands);
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'repo ', pSub, ': ', E.Message);
      Exit(EXIT_FAIL);
    end;
  end;
  LText:= if pJson then TEnumCandReport.ToJson(LCands, LStats) + sLineBreak else TEnumCandReport.ToText(LCands, LStats);
  if pOutFile <> '' then
  begin
    CreateFolderOf(pOutFile);
    TFile.WriteAllText(pOutFile, LText, TEncoding.UTF8);
  end
  else Write(LText);
  Result:= EXIT_OK;
end;

end.
