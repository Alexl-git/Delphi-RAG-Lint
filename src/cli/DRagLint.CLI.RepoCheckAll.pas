unit DRagLint.CLI.RepoCheckAll;

{ drag-lint 2.14 -- lane REPOCHECK314: `repo check-all`, one read-only check for a build server. DRagLint.CLI.Repo resolves the
  repository path and dispatches here in ONE line; the flags are read from the command line (ParseArgs only has to accept
  them). The rules of the verdict are in DRagLint.FieldRepo.CheckAll. }

interface

type
  /// <summary>Plans the generated ORM units: `repo update-orm --json` without --apply, with the options of the command line.</summary>
  /// <returns>The JSON plan, or the text of the refusal.</returns>
  TOrmPlanText = reference to function: string;

/// <summary>True for the sub-verb this unit runs: check-all.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoCheckAllVerb handles it.</returns>
function IsRepoCheckAllSub(const pSub: string): Boolean;

/// <summary>Runs `repo check-all [--connection C] [--dfm FILE[;...] | --project-dfms --db INDEX] [--code-dir DIR [--server-dir DIR]
/// [--client-dir DIR]] [--unit-file FILE[;...]] [--skip PART[,...]] [--json]`.</summary>
/// <param name="pPath">The repository file (already resolved); '' = neither --repo nor --project was given.</param>
/// <param name="pConnection">--connection; '' when it was not given.</param>
/// <param name="pJson">--json: one JSON object (schema repo-check-all/1) instead of text, for every outcome.</param>
/// <param name="pOrmPlan">Plans the ORM units of --code-dir.</param>
/// <returns>0 = every part that was not skipped was compared and agrees; 1 = everything was compared and there are differences;
/// 2 = something could not be checked: bad arguments, a part without its input, a failed read, nothing to compare.</returns>
/// <remarks>Never writes and never raises. A part whose input is missing counts as not checked; only --skip leaves it out. A
/// password of the connection string is masked in every message.</remarks>
function RunRepoCheckAllVerb(const pPath, pConnection: string; pJson: Boolean; const pOrmPlan: TOrmPlanText): Integer;

implementation

uses
  DRagLint.Core.CmdArgs,
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  FireDAC.Comp.Client,
  DRagLint.CLI.RepoBackup,
  DRagLint.CLI.RepoModel,
  DRagLint.CLI.RepoReconcile,
  DRagLint.FieldRepo.CheckAll,
  DRagLint.FieldRepo.Schema;

const
  SUB_CHECK_ALL = 'check-all';
  FLAG_PROJECT_DFMS = '--project-dfms';
  LIST_SEP = ',';
  FILE_SEP = ';';
  { options of the verbs behind the parts that write, or that would leave something out without a word }
  REFUSED_FLAGS: array[0..6] of string = ('--apply', '--save', '--select', '--overwrite-edited', '--fix-callers', '--table', '--ddl');
  PART_NAMES: array[0..3] of string = (PART_REPOSITORY, PART_DATABASE, PART_FORMS, PART_UNITS);

type
  TCheckInput = record
    Connection: string;
    Dfms: TArray<string>;
    { why the forms could not be named; '' = none }
    DfmProblem: string;
    CodeDir: string;
    UnitFiles: TArray<string>;
    Skip: TArray<string>;
    OrmPlan: TOrmPlanText;
  end;

  TPartReader = reference to function(pRepo: TFDConnection): TFrAgreementPart;

function CommandLineFlag(const pFlag: string): Boolean;
var
  VI: Integer;
begin
  Result := False;
  for VI := 1 to ParamCount do
    if SameText(ParamStr(VI), pFlag) then
      Exit(True);
end;

function CommandLineValue(const pFlag: string): string;
var
  VI: Integer;
begin
  Result := '';
  for VI := 1 to ParamCount - 1 do
    if SameText(ParamStr(VI), pFlag) then
      Exit(ParamStr(VI + 1));
end;

function ListValue(const pFlag, pSeparator: string): TArray<string>;
var
  VI: Integer;
begin
  Result := CommandLineValue(pFlag).Split([pSeparator], TStringSplitOptions.ExcludeEmpty);
  for VI := 0 to High(Result) do
    Result[VI] := Trim(Result[VI]);
end;

function IsRepoCheckAllSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_CHECK_ALL);
end;

procedure ReadForms(var pInput: TCheckInput);
begin
  pInput.Dfms := ListValue('--dfm', FILE_SEP);
  if CommandLineFlag(FLAG_PROJECT_DFMS) then
    try
      if Length(pInput.Dfms) > 0 then
        pInput.DfmProblem := 'give --dfm or ' + FLAG_PROJECT_DFMS + ', not both'
      else if CommandLineValue('--db') = '' then
        pInput.DfmProblem := FLAG_PROJECT_DFMS + ' needs --db <project index>'
      else
        pInput.Dfms := ProjectDfms(CommandLineValue('--db'));
    except
      on E: Exception do
        pInput.DfmProblem := E.Message;
    end;
  if (pInput.DfmProblem = '') and (Length(pInput.Dfms) = 0) then
    pInput.DfmProblem := 'no form was named: give --dfm <file.dfm>[;...] or ' + FLAG_PROJECT_DFMS + ' --db <project index>, or --skip ' + PART_FORMS;
end;

function ReadInput(const pConnection: string; const pOrmPlan: TOrmPlanText): TCheckInput;
begin
  Result := Default(TCheckInput);
  Result.Connection := pConnection;
  Result.CodeDir := CommandLineValue('--code-dir');
  Result.UnitFiles := ListValue('--unit-file', FILE_SEP);
  Result.Skip := ListValue('--skip', LIST_SEP);
  Result.OrmPlan := pOrmPlan;
  if not MatchText(PART_FORMS, Result.Skip) then
    ReadForms(Result);
end;

{ '' = the run can start }
function StartProblem(const pPath: string; const pInput: TCheckInput): string;
var
  VName: string;
begin
  for VName in REFUSED_FLAGS do
    if CommandLineFlag(VName) then
      Exit(VName + ' does not belong to repo ' + SUB_CHECK_ALL + ': it only reads, and it reads everything');
  for VName in pInput.Skip do
    if not MatchText(VName, PART_NAMES) then
      Exit(Format('--skip takes %s, not "%s"', [string.Join(', ', PART_NAMES), VName]));
  if pPath = '' then
    Exit('give --repo <file> or --project <project file>');
  Result := if TFile.Exists(pPath) then '' else 'the repository does not exist: ' + pPath;
end;

function DatabasePart(pRepo: TFDConnection; const pConnection: string): TFrAgreementPart;
begin
  Result := NewAgreementPart(PART_DATABASE, 'columns');
  if pConnection = '' then
    Result.Problem('no database was named: give --connection "Database=...;User_Name=...;Password=...", or --skip ' + PART_DATABASE)
  else
    Result := DatabaseAgreement(pRepo, ReadLiveSchema(pConnection));
end;

function FormsPart(pRepo: TFDConnection; const pInput: TCheckInput): TFrAgreementPart;
begin
  Result := NewAgreementPart(PART_FORMS, 'values');
  if pInput.DfmProblem <> '' then
    Result.Problem(pInput.DfmProblem)
  else
    Result := FormsAgreement(pRepo, pInput.Dfms);
end;

{ Units of one side (u<Table>_SERVER, u<Table>_CLIENT) that are in the folder of the class units although nobody named the folder of
  that side: update-orm would pass them by without a word. A table can have such a name itself; then its i unit is there. }
procedure NameSide(const pCodeDir, pSuffix, pFlag: string; var pPart: TFrAgreementPart);
var
  VFile, VName: string;
  VFound: TArray<string>;
begin
  if (CommandLineValue(pFlag) <> '') or not TDirectory.Exists(pCodeDir) then
    Exit;
  VFound := nil;
  for VFile in TDirectory.GetFiles(pCodeDir, 'u*' + pSuffix + '.pas') do
  begin
    VName := ExtractFileName(VFile);
    if not TFile.Exists(TPath.Combine(pCodeDir, 'i' + VName.Substring(1))) then
      VFound := VFound + [VName];
  end;
  if Length(VFound) > 0 then
    pPart.Problem(Format('not compared because %s was not given: %s', [pFlag, string.Join(', ', VFound)]))
  else
    pPart.Notes := pPart.Notes + [Format('no %s: units u<Table>%s in another folder were not looked at', [pFlag, pSuffix])];
end;

function UnitsPart(pRepo: TFDConnection; const pInput: TCheckInput): TFrAgreementPart;
begin
  Result := NewAgreementPart(PART_UNITS, 'units');
  if (pInput.CodeDir = '') and (Length(pInput.UnitFiles) = 0) then
    Result.Problem('no generated unit was named: give --code-dir <folder> (ORM units) or --unit-file <file.pas>[;...] (repo gen-const), or --skip '
      + PART_UNITS);
  AddConstUnits(pRepo, pInput.UnitFiles, Result);
  if pInput.CodeDir = '' then
    Exit;
  AddOrmPlan(pInput.OrmPlan(), Result);
  NameSide(pInput.CodeDir, '_SERVER', '--server-dir', Result);
  NameSide(pInput.CodeDir, '_CLIENT', '--client-dir', Result);
end;

{ One part on a connection of its own: a part that fails leaves the others alone. }
function RunPart(const pName, pPath: string; const pInput: TCheckInput; const pReader: TPartReader): TFrAgreementPart;
var
  VRepo: TFDConnection;
begin
  Result := NewAgreementPart(pName, 'items');
  if MatchText(pName, pInput.Skip) then
  begin
    Result.Skipped := True;
    Exit;
  end;
  try
    VRepo := OpenRepository(pPath, True);
    try
      Result := pReader(VRepo);
    finally
      VRepo.Free;
    end;
  except
    on E: Exception do
      Result.Problem(ScrubSecrets(E.Message, pInput.Connection));
  end;
end;

procedure CheckParts(var pReport: TFrAgreementReport; const pPath: string; const pInput: TCheckInput);
var
  VInput: TCheckInput;
begin
  VInput := pInput;
  pReport.Parts := [
    RunPart(PART_REPOSITORY, pPath, pInput,
      function(pRepo: TFDConnection): TFrAgreementPart
      begin
        Result := RepositoryAgreement(pRepo, VInput.Dfms, EarlyCalcReads);
      end),
    RunPart(PART_DATABASE, pPath, pInput,
      function(pRepo: TFDConnection): TFrAgreementPart
      begin
        Result := DatabasePart(pRepo, VInput.Connection);
      end),
    RunPart(PART_FORMS, pPath, pInput,
      function(pRepo: TFDConnection): TFrAgreementPart
      begin
        Result := FormsPart(pRepo, VInput);
      end),
    RunPart(PART_UNITS, pPath, pInput,
      function(pRepo: TFDConnection): TFrAgreementPart
      begin
        Result := UnitsPart(pRepo, VInput);
      end)];
end;

function RunRepoCheckAllVerb(const pPath, pConnection: string; pJson: Boolean; const pOrmPlan: TOrmPlanText): Integer;
var
  VReport: TFrAgreementReport;
  VInput: TCheckInput;
  VLine: string;
begin
  Result := EXIT_NOT_CHECKED;
  VReport := Default(TFrAgreementReport);
  VReport.Repository := pPath;
  try
    VInput := ReadInput(pConnection, pOrmPlan);
    VReport.Problem := StartProblem(pPath, VInput);
    if VReport.Problem = '' then
      CheckParts(VReport, pPath, VInput);
    if pJson then
      Writeln(RenderAgreementJson(VReport))
    else
      for VLine in RenderAgreementText(VReport) do
        Writeln(VLine);
    Result := VReport.ExitCode;
  except
    on E: Exception do
      Writeln(ErrOutput, 'repo ', SUB_CHECK_ALL, ': ', ScrubSecrets(E.Message, pConnection));
  end;
end;

end.
