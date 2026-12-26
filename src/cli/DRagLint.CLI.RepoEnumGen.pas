unit DRagLint.CLI.RepoEnumGen;

{ drag-lint 1.64 lane ENUMGEN -- the `repo enum-gen` sub-verb (ORM3 enum tool E4): generates Delphi enum types
  and record helpers from the closed code sets `repo enum-candidates` finds. The work is
  DRagLint.FieldRepo.EnumGen (pure); this unit reads the input (a saved enum-candidates/1 JSON, or a fresh
  in-process collection from the project indexes), the legacy sources to leave alone, and writes the files.
  DRagLint.CLI.Repo dispatches here before it resolves a repository: --repo is optional. }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  REPO_ENUMGEN_SUBS = ', enum-gen';

/// <summary>True for the sub-verb this unit runs.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True for enum-gen.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RunRepoVerb (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(pSub, SUB_VERB)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoEnumGenSub(const pSub: string): Boolean;

/// <summary>Runs `repo enum-gen [--in <enum-candidates.json>] [--db <index> ...] [--project <x.dproj>]
/// [--repo <file.dlrepo>] [--connection "<firebird>"] [--fields "A,B"] [--legacy <file.pas|dir> ...]
/// [--output <Unit.pas>]`.</summary>
/// <param name="pSub">The sub-verb, IsRepoEnumGenSub(pSub) is True.</param>
/// <param name="pRepo">--repo, '' when absent (only used by the in-process collection).</param>
/// <param name="pProject">--project, '' when absent (its index is used when no --db is given).</param>
/// <param name="pConnection">--connection, '' when absent (only used by the in-process collection).</param>
/// <param name="pInFile">--in: a saved `repo enum-candidates --json` file; '' = collect now from --db / --project.</param>
/// <param name="pOutFile">--output: the unit file to write (its base name is the unit name; the DUnitX unit goes
/// next to it as <Unit>Tests.pas); '' = print the unit to standard output and the report to standard error.</param>
/// <returns>0 = ok (also with nothing to generate); 1 = an input cannot be read or is not enum-candidates/1;
/// 2 = usage error (neither --in nor an index).</returns>
/// <remarks>
/// Read-only on every input; writes only --output and its Tests unit. Candidates the generator skips
/// (low confidence, a multi-character code, an enum that already exists in --legacy) are listed, never
/// regenerated; database values outside a code set are listed as bugs, never added.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RunRepoVerb (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoEnumGen.CollectJson, DRagLint.CLI.RepoEnumGen.LegacyTypeNames, DRagLint.CLI.RepoEnumGen.ResolveDbs, DRagLint.FieldRepo.EnumGen.TEnumGen.GenerateTests, DRagLint.FieldRepo.EnumGen.TEnumGen.GenerateUnit, DRagLint.FieldRepo.EnumGen.TEnumGen.Plan, DRagLint.FieldRepo.EnumGen.TEnumGen.Summary, System.SysUtils.FileExists, System.SysUtils.TEncoding.GetASCII, System.SysUtils.TEncoding.GetUTF8, Write, Writeln</para>
/// <para>Returns: EXIT_USAGE; EXIT_FAIL; EXIT_OK</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.RepoEnumGen.CollectJson"/>
/// <seealso cref="DRagLint.CLI.RepoEnumGen.LegacyTypeNames"/>
/// <seealso cref="DRagLint.CLI.RepoEnumGen.ResolveDbs"/>
/// <seealso cref="DRagLint.FieldRepo.EnumGen.TEnumGen.GenerateTests"/>
/// <seealso cref="DRagLint.FieldRepo.EnumGen.TEnumGen.GenerateUnit"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoEnumGenVerb(const pSub, pRepo, pProject, pConnection, pInFile, pOutFile: string): Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.DirWalk,
  DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils
  , System.Classes
  , System.IOUtils
  , DRagLint.CLI.ConsumerDbs
  , DRagLint.CLI.Common
  , DRagLint.Index.Manifest
  , DRagLint.FieldRepo.EnumCandReport
  , DRagLint.FieldRepo.EnumCandDb
  , DRagLint.FieldRepo.EnumGen
  ;

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  SUB_VERB = 'enum-gen';
  FLAG_DB = '--db';
  FLAG_FIELDS = '--fields';
  FLAG_LEGACY = '--legacy';

function IsRepoEnumGenSub(const pSub: string): Boolean;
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

{ Fresh enum-candidates/1 JSON of the project indexes; raises on an unreadable index or repository. }
function CollectJson(const pRepo, pConnection: string; const pDbs: TArray<string>): string;
var
  LOptions: TEnumCandOptions;
  LStats: TEnumCandStats;
  LCands: TArray<TEnumCandidate>;
begin
  LOptions:= Default(TEnumCandOptions);
  LOptions.ProjectDbs:= pDbs;
  LOptions.RepoFile:= pRepo;
  LOptions.Fields:= SplitFields(string.Join(',', FlagValues(FLAG_FIELDS)));
  LCands:= TEnumCandReport.Collect(LOptions, LStats);
  if pConnection <> '' then TEnumCandDb.Fill(pConnection, LCands);
  TEnumCandReport.Score(LCands);
  Result:= TEnumCandReport.ToJson(LCands, LStats);
end;

{ The type names every --legacy file or folder (*.pas, recursive) declares or extends. }
function LegacyTypeNames: TArray<string>;
var
  LNames: TArray<string>;

  procedure Add(const pText: string);
  begin
    for var LName: string in TEnumGen.ScanTypeNames(pText) do
    begin
      var LKnown: Boolean:= False;
      for var LOld: string in LNames do
        if SameText(LOld, LName) then LKnown:= True;
      if not LKnown then LNames:= LNames + [LName];
    end;
  end;

begin
  LNames:= nil;
  for var LPath: string in FlagValues(FLAG_LEGACY) do
    if TDirectory.Exists(LPath) then
    begin
      for var LFile: string in TDirectory.GetFiles(LPath, '*.pas', TSearchOption.soAllDirectories) do
        Add(TSourceFile.ReadAllText(LFile));
    end
    else if FileExists(LPath) then Add(TSourceFile.ReadAllText(LPath))
    else raise EInOutError.Create('no such legacy source: ' + LPath);
  Result:= LNames;
end;

function RunRepoEnumGenVerb(const pSub, pRepo, pProject, pConnection, pInFile, pOutFile: string): Integer;
var
  LJson, LUnitName: string;
  LDbs: TArray<string>;
  LPlan: TEnumGenPlan;
  LReport: string;
begin
  LDbs:= nil;
  if pInFile = '' then
  begin
    LDbs:= ResolveDbs(pProject);
    if LDbs = nil then
    begin
      Writeln(ErrOutput, 'repo ', pSub, ': no input; give --in <enum-candidates.json> or --db <file> (repeatable) / --project <project file> with an index');
      Exit(EXIT_USAGE);
    end;
    for var LDb: string in LDbs do
      if not FileExists(LDb) then
      begin
        Writeln(ErrOutput, 'repo ', pSub, ': no such index: ', LDb);
        Exit(EXIT_FAIL);
      end;
  end
  else if not FileExists(pInFile) then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': no such file: ', pInFile);
    Exit(EXIT_FAIL);
  end;
  try
    LJson:= if pInFile <> '' then TSourceFile.ReadAllText(pInFile, TEncoding.UTF8) else CollectJson(pRepo, pConnection, LDbs);
    LPlan:= TEnumGen.Plan(LJson, LegacyTypeNames);
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'repo ', pSub, ': ', E.Message);
      Exit(EXIT_FAIL);
    end;
  end;
  LReport:= TEnumGen.Summary(LPlan);
  if pOutFile = '' then
  begin
    Write(ErrOutput, LReport);
    Write(TEnumGen.GenerateUnit('Enums', LPlan.Specs));
    Exit(EXIT_OK);
  end;
  LUnitName:= TPath.GetFileNameWithoutExtension(pOutFile);
  if Length(LPlan.Specs) > 0 then
  begin
    CreateFolderOf(pOutFile);
    TFile.WriteAllText(pOutFile, TEnumGen.GenerateUnit(LUnitName, LPlan.Specs), TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(TPath.GetDirectoryName(TPath.GetFullPath(pOutFile)), LUnitName + 'Tests.pas'),
      TEnumGen.GenerateTests(LUnitName, LPlan.Specs), TEncoding.ASCII);
  end;
  Write(LReport);
  Writeln(Length(LPlan.Specs), ' enum(s) written to ', pOutFile);
  Result:= EXIT_OK;
end;

end.
