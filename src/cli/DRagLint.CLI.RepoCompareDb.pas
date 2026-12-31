unit DRagLint.CLI.RepoCompareDb;

{ drag-lint 2.14 -- lane REPOCHECK314: `repo compare-db`, the structure of two Firebird databases side by side. Reads only, needs
  no repository. The comparison is DRagLint.FieldRepo.DbCompare. }

interface

/// <summary>True when the sub-verb is compare-db.</summary>
/// <param name="pSub">The word after `repo`.</param>
/// <returns>True for `compare-db`.</returns>
function IsRepoCompareDbSub(const pSub: string): Boolean;

/// <summary>Runs `repo compare-db --connection A --other-connection B [--skip KIND[,...]] [--json]`.</summary>
/// <param name="pConnection">The first database (--connection).</param>
/// <param name="pJson">One JSON object instead of text.</param>
/// <returns>0 = the same structure, 1 = differences, 2 = could not compare.</returns>
/// <remarks>Never raises, never prints a password. Two connections to the same database are refused with 2: that comparison says
/// nothing, and a build would take it for an answer.</remarks>
function RunRepoCompareDb(const pConnection: string; pJson: Boolean): Integer;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DRagLint.CLI.RepoBackup,
  DRagLint.FieldRepo.CheckAll,
  DRagLint.FieldRepo.DbCompare,
  DRagLint.Sql.FbConnString;

const
  { the name of the sub-verb as featuregen looks for it in this folder }
  SUB_COMPARE_DB = 'compare-db';
  FLAG_OTHER = '--other-connection';
  FLAG_SKIP = '--skip';
  { options of other repo verbs that write or name a repository }
  REFUSED_FLAGS: array[0..4] of string = ('--apply', '--select', '--repo', '--project', '--table');
  { the parts of a connection string that say which database it is }
  PLACE_KEYS: array[0..3] of string = ('server', 'port', 'database', 'protocol');

function IsRepoCompareDbSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_COMPARE_DB);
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

function SkippedKinds: TArray<string>;
var
  VI: Integer;
begin
  Result := CommandLineValue(FLAG_SKIP).Split([','], TStringSplitOptions.ExcludeEmpty);
  for VI := 0 to High(Result) do
    Result[VI] := Trim(Result[VI]);
end;

{ Server, port and file of a connection, for the question whether two of them are the same. }
function PlaceOf(const pConnection: string): string;
var
  VKey, VPair, VValue: string;
  VEqual: Integer;
begin
  Result := '';
  for VKey in PLACE_KEYS do
  begin
    VValue := '';
    for VPair in pConnection.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    begin
      VEqual := Pos('=', VPair);
      if (VEqual > 0) and SameText(Trim(Copy(VPair, 1, VEqual - 1)), VKey) then
        VValue := Trim(Copy(VPair, VEqual + 1, MaxInt));
    end;
    Result := Result + VValue.ToLower.Replace('/', '\') + '|';
  end;
end;

{ '' = the run can start }
function StartProblem(const pFirst, pSecond: string; const pSkip: TArray<string>): string;
var
  VName: string;
  VI: Integer;
begin
  for VI := 1 to ParamCount do
    if MatchText(ParamStr(VI), REFUSED_FLAGS) then
      Exit(ParamStr(VI) + ' does not belong to repo ' + VERB_COMPARE_DB + ': it reads two databases and writes nothing');
  for VName in pSkip do
    if not MatchText(VName, DB_KIND_NAMES) then
      Exit(Format('%s takes %s, not "%s"', [FLAG_SKIP, string.Join(', ', DB_KIND_NAMES), VName]));
  if (pFirst = '') or (pSecond = '') then
    Exit('give two databases: --connection "Database=...;User_Name=...;Password=..." ' + FLAG_OTHER + ' "Database=...;User_Name=...;Password=..."');
  Result := if PlaceOf(pFirst) = PlaceOf(pSecond) then 'both connections name the same database' else '';
end;

function ReadPicture(const pConnection, pSide: string; out pProblem: string): TFrDbPicture;
begin
  pProblem := '';
  Result := Default(TFrDbPicture);
  try
    Result := ReadDatabasePicture(pConnection);
  except
    on E: Exception do
      pProblem := Format('the %s database cannot be read: %s', [pSide, ScrubSecrets(
        if E is EFbOpenError then E.Message else FbPlaceOf(pConnection) + ': ' + E.Message, pConnection)]);
  end;
end;

function CompareConnections(const pFirst, pSecond: string): TFrAgreementReport;
var
  VFirst, VSecond: TFrDbPicture;
  VProblem: string;
  VSkip: TArray<string>;
begin
  Result := Default(TFrAgreementReport);
  Result.Verb := VERB_COMPARE_DB;
  VSkip := SkippedKinds;
  Result.Repository := FbPlaceOf(pFirst);
  Result.Second := FbPlaceOf(pSecond);
  Result.Problem := StartProblem(pFirst, pSecond, VSkip);
  if Result.Problem <> '' then
    Exit;
  VFirst := ReadPicture(pFirst, 'first', VProblem);
  Result.Problem := VProblem;
  VSecond := ReadPicture(pSecond, 'second', VProblem);
  if (Result.Problem <> '') and (VProblem <> '') then
    VProblem := '; ' + VProblem;
  Result.Problem := Result.Problem + VProblem;
  if Result.Problem = '' then
    Result := CompareDatabases(VFirst, VSecond, VSkip);
end;

function RunRepoCompareDb(const pConnection: string; pJson: Boolean): Integer;
var
  VReport: TFrAgreementReport;
  VLine: string;
begin
  Result := EXIT_NOT_CHECKED;
  try
    VReport := CompareConnections(pConnection, CommandLineValue(FLAG_OTHER));
    if pJson then
      Writeln(RenderAgreementJson(VReport))
    else
      for VLine in RenderAgreementText(VReport) do
        Writeln(VLine);
    Result := VReport.ExitCode;
  except
    on E: Exception do
      Writeln(ErrOutput, 'repo ', VERB_COMPARE_DB, ': ', ScrubSecrets(ScrubSecrets(E.Message, pConnection), CommandLineValue(FLAG_OTHER)));
  end;
end;

end.
