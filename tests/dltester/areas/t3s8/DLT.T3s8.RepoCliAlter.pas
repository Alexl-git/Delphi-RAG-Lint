unit DLT.T3s8.RepoCliAlter;

/// <summary>Twin of run_repo_cli_alter.ps1 (TT-ALTER, 1.54): `repo alter-table` driven on the built engine. The live cases use a SCRATCH Firebird database created through a PRIVATE embedded engine (a copy of an installed Firebird 4 client + engine13 + isql with `Providers = Engine13`); the engine is copied beside that private fbclient.dll, so it cannot reach a server. A1 argument refusals, A2 a failed connect never echoes the password (A2c control), L0-L10 dry run / --json / --apply / --select / --safe-path / --order / --hook, A3 the --connection keys are checked first, R7 --select all, R8 a widening with a view on the column, R9 backup first (verified, recorded, total printed; every refusal leaves the table unchanged), L8 / L9 OpenMode / DropDatabase / line breaks in --connection refused.</summary>
/// <remarks>45 runner checks -> 45 tests, 1:1 (ids = the runner's Check names). The six checks before the Firebird section (A1a-A1e, A3) need no database; the other 39 are the runner's only allowed SKIP: without an installed Firebird 4 (C:\Firebird\Firebird_4_0 or C:\Program Files\Firebird\Firebird_4_0) they are Assert.Pass('SKIP ...'), the runner prints [SKIP] for the same section. Every engine call is a process spawn (DLT.Process TDLProcess; the engine copy sits in the embedded folder; stdout and stderr merged as the runner's 2&gt;&amp;1). FIREBIRD and LOCALAPPDATA point into the scratch folder for the whole fixture (the backup list of this run, never the user's) and are restored at its end. Category t3s8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_repo_cli_alter.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s8')]
  TDLT3s8RepoCliAlterTest = class
  strict private
    FRec: TC4Rec;
    FNoFirebird: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1AlterCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.RegularExpressions,
  System.StrUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common;

const
  FB_HOMES: array[0..1] of string = ('C:\Firebird\Firebird_4_0', 'C:\Program Files\Firebird\Firebird_4_0');  // dl-hyg:ok an installed Firebird 4 the runner copies files FROM (read only); nothing is written there  // dl:ok hardcoded-absolute-path@2ea9 -- REVIEWED 2026-12-06 DTEST3: fixture text or an installed Firebird 4 the runner copies files FROM (read only); nothing is written to that path
  PW = 'Zq7s3cr3tPw';
  SPAWN_MS = 300000;
  VIEW_ROWS = '2';
  PRE_DB_CHECKS = 6;

  ID_A1A = 'A1a no --table -> exit 1';
  ID_A1B = 'A1b no --direction -> exit 1';
  ID_A1C = 'A1c another direction -> exit 1';
  ID_A1D = 'A1d no --connection -> exit 1';
  ID_A3 = 'A3 the --connection keys are checked before anything is opened, the repository included';
  ID_A1E = 'A1e no repository -> exit 1';
  ID_L0 = 'L0 scratch database and repository';
  ID_L1 = 'L1 an unchanged table = 0 changes, exit 0';
  ID_A2 = 'A2 an error text holding the password is masked';
  ID_A2C = 'A2c positive control: the same text shows when it is not the password';
  ID_L0B = 'L0b the repository wants something else';
  ID_L2 = 'L2 dry run: DDL, a blocked reason, the dependent of an unchecked widening, exit 0, the database unchanged';
  ID_L2B = 'L2b --dry-run wins over --apply';
  ID_L2C = 'L2c --select without --apply writes nothing';
  ID_L3 = 'L3 --json: one object with direction, ddl, blocked; no password';
  ID_R9N = 'R9n no backup was made by dry runs';
  ID_L5 = 'L5 a blocked id is refused, nothing written';
  ID_R9A = 'R9a no usable backup folder -> exit 1, nothing changed';
  ID_R9B = 'R9b a bad --verify value -> exit 1, nothing changed';
  ID_R9C = 'R9c another machine -> exit 1 before anything is opened, no password';
  ID_R9D = 'R9d a list of backups that cannot be read -> exit 1, nothing changed, the file kept';
  ID_R9J = 'R9j the table changed while the backup was made -> exit 1, nothing applied, the backup and the total are named';
  ID_R9H = 'R9h a failing restore test -> exit 1, nothing changed, the backup recorded as failed';
  ID_R9I = 'R9i the temporary database is gone';
  ID_R9E = 'R9e --apply made one verified, recorded backup and printed the total';
  ID_R9F = 'R9f only the backup is left: the temporary database is gone';
  ID_L4 = 'L4 --apply applies the checked change only';
  ID_R9G = 'R9g nothing to apply: no backup';
  ID_L4B = 'L4b a second dry run no longer lists it';
  ID_L6A = 'L6a --safe-path offers the change unchecked, the pre-scans ran';
  ID_L6B = 'L6b --apply alone does not take it';
  ID_L6E = 'L6e --apply --select without the plan line of the dry run -> exit 1, nothing written';
  ID_L6F = 'L6f the plan line of another plan -> exit 1, nothing written';
  ID_L6C = 'L6c --apply --select converts it, position and values kept';
  ID_L6D = 'L6d --order moves the column';
  ID_L7 = 'L7 --hook micronite adds its notes; an unknown hook -> exit 1';
  ID_L10 = 'L10 an empty --select -> refused, nothing written';
  ID_L10B = 'L10b an empty --hook -> exit 1, nothing written';
  ID_L10C = 'L10c a flag in the place of a value -> exit 1';
  ID_L10D = 'L10d positive control: the change was there to apply; what was left out is named';
  ID_R8 = 'R8 --select takes the widening of a column a view uses; the view still answers; --verify quick';
  ID_R7A = 'R7a all applies the rest and leaves the drop';
  ID_R7B = 'R7b the drop by its own id';
  ID_L8 = 'L8 OpenMode / DropDatabase in --connection -> exit 1, the database is still there';
  ID_L9 = 'L9 spaced lower-case DropDatabase and a line break in --connection -> exit 1 (shared FbConnString), the database is still there';

type
  /// <summary>One engine call: exit code and merged output (the runner's Run).</summary>
  TRun = record
    Code: Integer;
    Out: string;
  end;

  /// <summary>The live scratch context of the runner's second half.</summary>
  TAlter = class
  public
    Fx: TC4Fx;  // dl:ok public-field@32ce -- REVIEWED 2026-12-06 DTEST3: state holder of one script run (the runner script variables), shared by the part procedures that transcribe the runner
    Embed: string;  // dl:ok public-field@cd87 -- REVIEWED 2026-12-06 DTEST3: state holder of one script run (the runner script variables), shared by the part procedures that transcribe the runner
    Bin: string;  // dl:ok public-field@39de -- REVIEWED 2026-12-06 DTEST3: state holder of one script run (the runner script variables), shared by the part procedures that transcribe the runner
    Repo: string;  // dl:ok public-field@79a8 -- REVIEWED 2026-12-06 DTEST3: state holder of one script run (the runner script variables), shared by the part procedures that transcribe the runner
    Fdb: string;  // dl:ok public-field@a3fa -- REVIEWED 2026-12-06 DTEST3: state holder of one script run (the runner script variables), shared by the part procedures that transcribe the runner
    Sql: string;  // dl:ok public-field@e5a6 -- REVIEWED 2026-12-06 DTEST3: state holder of one script run (the runner script variables), shared by the part procedures that transcribe the runner
    Bk: string;  // dl:ok public-field@b947 -- REVIEWED 2026-12-06 DTEST3: state holder of one script run (the runner script variables), shared by the part procedures that transcribe the runner
    Cs: string;  // dl:ok public-field@4522 -- REVIEWED 2026-12-06 DTEST3: state holder of one script run (the runner script variables), shared by the part procedures that transcribe the runner
    LocalApp: string;  // dl:ok public-field@c5ad -- REVIEWED 2026-12-06 DTEST3: state holder of one script run (the runner script variables), shared by the part procedures that transcribe the runner
    /// <summary>Runs the copy of the engine beside the private client with the given arguments.</summary>
    function Run(const pArgs: array of string): TRun;
    /// <summary>The runner's Alter: repo alter-table on table T repo-to-db with the scratch connection and backup folder, plus more arguments.</summary>
    function Alter(const pMore: array of string): TRun;
    /// <summary>isql with a script file, output discarded.</summary>
    procedure IsqlScript(const pScript: string);
    /// <summary>The runner's Q: one statement through isql, the non-empty trimmed output lines joined with commas.</summary>
    function Q(const pStatement: string): string;
    /// <summary>The runner's Shape: column name:type:length of T in position order.</summary>
    function Shape: string;
    /// <summary>The runner's Backups: the .fbk files in the backup folder.</summary>
    function Backups: Integer;
  end;

/// <summary>An installed Firebird 4 home (with plugins\engine13.dll); '' when none.</summary>
function FbHome: string;
begin
  Result:= '';
  for var H: string in FB_HOMES do
    if TFile.Exists(H + '\plugins\engine13.dll') then
      Exit(H);
end;

/// <summary>The runner's New-FirebirdEmbed: a private embedded Firebird 4 in a scratch folder.</summary>
procedure MakeEmbed(const pHome, pTarget: string);  // dl:ok duplicate-code@05aa -- REVIEWED 2026-12-06 DTEST3: MakeEmbed (the runner's New-FirebirdEmbed) is the same copy routine as t3s3 Enumcand; the twin lives in another area, kept self-contained per area
begin
  for var D: string in [pTarget, pTarget + '\plugins', pTarget + '\intl', pTarget + '\tzdata'] do
    TDirectory.CreateDirectory(D);
  for var N: string in ['fbclient.dll', 'firebird.msg', 'ib_util.dll', 'plugins.conf', 'isql.exe'] do
    TFile.Copy(pHome + '\' + N, pTarget + '\' + N, True);
  for var F: string in TDirectory.GetFiles(pHome) do
    if TRegEx.IsMatch(ExtractFileName(F), '^(icu|msvcp|vcruntime|zlib)', [roIgnoreCase]) then
      TFile.Copy(F, pTarget + '\' + ExtractFileName(F), True);
  TFile.Copy(pHome + '\plugins\engine13.dll', pTarget + '\plugins\engine13.dll', True);
  for var F: string in TDirectory.GetFiles(pHome + '\intl') do
    TFile.Copy(F, pTarget + '\intl\' + ExtractFileName(F), True);
  for var F: string in TDirectory.GetFiles(pHome + '\tzdata') do
    TFile.Copy(F, pTarget + '\tzdata\' + ExtractFileName(F), True);
  TFile.WriteAllText(pTarget + '\firebird.conf', 'Providers = Engine13'#13#10'ServerMode = Super'#13#10'DefaultDbCachePages = 256'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(pTarget + '\databases.conf', '', TEncoding.ASCII);
end;

function TAlter.Run(const pArgs: array of string): TRun;
begin
  var R: TDLProcResult:= TDLProcess.Run(Bin, pArgs, Fx.Work, SPAWN_MS);
  Result.Code:= R.ExitCode;
  Result.Out:= R.StdOut + (if (R.StdOut <> '') and (R.StdErr <> '') then #10 else '') + R.StdErr;
end;

function TAlter.Alter(const pMore: array of string): TRun;
begin
  var A: TArray<string>:= ['repo', 'alter-table', '--repo', Repo, '--table', 'T', '--direction', 'repo-to-db', '--connection', Cs, '--backup-dir', Bk];
  for var X: string in pMore do
    A:= A + [X];
  Result:= Run(A);
end;

procedure TAlter.IsqlScript(const pScript: string);
begin
  TFile.WriteAllText(Sql, pScript, TEncoding.ASCII);
  TDLProcess.Run(Embed + '\isql.exe', ['-q', '-i', Sql], Fx.Work, SPAWN_MS);
end;

function TAlter.Q(const pStatement: string): string;
begin
  var F: string:= Fx.P('q.sql');
  TFile.WriteAllText(F, 'SET HEADING OFF;'#13#10 + pStatement + ';'#13#10, TEncoding.ASCII);
  var R: TDLProcResult:= TDLProcess.Run(Embed + '\isql.exe', ['-q', '-i', F, '-user', 'SYSDBA', Fdb], Fx.Work, SPAWN_MS);
  Result:= '';
  for var L: string in R.Both.Replace(#13#10, #10).Split([#10]) do
    if Trim(L) <> '' then
      Result:= Result + (if Result = '' then '' else ',') + Trim(L);
end;

function TAlter.Shape: string;
begin
  Result:= Q('SELECT TRIM(RF.RDB$FIELD_NAME) || '':'' || L.RDB$FIELD_TYPE || '':'' || COALESCE(L.RDB$CHARACTER_LENGTH, 0) FROM RDB$RELATION_FIELDS RF JOIN RDB$FIELDS L ' +
    'ON L.RDB$FIELD_NAME = RF.RDB$FIELD_SOURCE WHERE RF.RDB$RELATION_NAME = ''T'' ORDER BY RF.RDB$FIELD_POSITION');
end;

function TAlter.Backups: Integer;
begin
  Result:= (if TDirectory.Exists(Bk) then Length(TDirectory.GetFiles(Bk, '*.fbk')) else 0);
end;

/// <summary>The runner's JsonOf: the last output line that starts with an opening brace, parsed (caller frees); nil when none.</summary>
function JsonOf(const pRun: TRun): TJSONObject;
begin
  Result:= nil;
  var Line: string:= '';
  for var L: string in pRun.Out.Replace(#13#10, #10).Split([#10]) do
    if L.StartsWith('{') then
      Line:= L;
  if Line <> '' then
    Result:= TJSONObject.ParseJSONValue(Line) as TJSONObject;
end;

/// <summary>The change of a --json plan whose target is pTarget (not owned; nil when absent), or the first change of a kind.</summary>
function ChangeOf(pJson: TJSONObject; const pKey, pValue: string): TJSONObject;
begin
  Result:= nil;
  var Arr: TJSONValue:= (if pJson = nil then nil else pJson.GetValue('changes'));
  if Arr is TJSONArray then
    for var E: TJSONValue in TJSONArray(Arr) do
    begin
      var V: string;
      if (Result = nil) and E.TryGetValue<string>(pKey, V) and (V = pValue) then
        Result:= E as TJSONObject;
    end;
end;

/// <summary>Number of changes of a plan whose key has the value.</summary>
function ChangeCount(pJson: TJSONObject; const pKey, pValue: string): Integer;
begin
  Result:= 0;
  var Arr: TJSONValue:= (if pJson = nil then nil else pJson.GetValue('changes'));
  if Arr is TJSONArray then
    for var E: TJSONValue in TJSONArray(Arr) do
    begin
      var V: string;
      if E.TryGetValue<string>(pKey, V) and (V = pValue) then
        Inc(Result);
    end;
end;

/// <summary>String member of a JSON object ('' when absent).</summary>
function StrOf(pObj: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if pObj <> nil then
    pObj.TryGetValue<string>(pKey, Result);
end;

/// <summary>The part of the runner before the Firebird section: argument refusals that need no database.</summary>
procedure PreDbChecks(pRec: TC4Rec; pA: TAlter);
begin
  pA.Repo:= pA.Fx.P('x.dlrepo');
  pA.Run(['repo', 'init', '--repo', pA.Repo]);
  var Cs: string:= 'Database=localhost:C:\no\such\x.fdb;User_Name=SYSDBA;Password=pw';  // dl:ok hardcoded-connection-string@32ca -- REVIEWED 2026-12-06 DTEST3: the SYSDBA login of a private embedded scratch database this twin creates and deletes, never a real database
  var R: TRun:= pA.Run(['repo', 'alter-table', '--repo', pA.Repo, '--direction', 'repo-to-db', '--connection', Cs]);
  pRec.Add(ID_A1A, (R.Code = 1) and C4Rx(R.Out, 'exactly one table'), R.Out);
  R:= pA.Run(['repo', 'alter-table', '--repo', pA.Repo, '--table', 'T', '--connection', Cs]);
  pRec.Add(ID_A1B, (R.Code = 1) and C4Rx(R.Out, 'repo-to-db'), R.Out);
  R:= pA.Run(['repo', 'alter-table', '--repo', pA.Repo, '--table', 'T', '--direction', 'db-to-repo', '--connection', Cs]);
  pRec.Add(ID_A1C, (R.Code = 1) and C4Rx(R.Out, 'repo-to-db'), R.Out);
  R:= pA.Run(['repo', 'alter-table', '--repo', pA.Repo, '--table', 'T', '--direction', 'repo-to-db']);
  pRec.Add(ID_A1D, (R.Code = 1) and C4Rx(R.Out, 'give --connection'), R.Out);
  R:= pA.Run(['repo', 'alter-table', '--repo', pA.Fx.P('none.dlrepo'), '--table', 'T', '--direction', 'repo-to-db', '--connection', Cs]);
  var R2: TRun:= pA.Run(['repo', 'alter-table', '--repo', pA.Repo, '--table', 'T', '--direction', 'repo-to-db', '--connection', Cs + ';DropDatabase=Yes']);
  pRec.Add(ID_A3, (R2.Code = 1) and C4Rx(R2.Out, 'DropDatabase is not allowed'), R2.Out);
  pRec.Add(ID_A1E, (R.Code = 1) and C4Rx(R.Out, 'does not exist'), R.Out);
end;

/// <summary>L0 .. L5: the scratch database, dry runs and --json.</summary>
procedure PartDryRuns(pRec: TC4Rec; pA: TAlter; const pShape0: string; out pPlanHash, pBlockedId: string);  // dl:ok cyclomatic-complexity@baeb -- REVIEWED 2026-12-06 DTEST3: one runner script part transcribed check for check; each check id maps to one Add in run order
begin
  var R: TRun:= pA.Run(['repo', 'seed-fb', '--ddl', pA.Fx.P('same.sql'), '--repo', pA.Repo, '--apply']);
  pRec.Add(ID_L0, (R.Code = 0) and (pShape0 = 'ID:8:0,A:37:10,N:37:10,U:37:10,X:8:0'), pShape0 + #10 + R.Out);
  R:= pA.Alter([]);
  pRec.Add(ID_L1, (R.Code = 0) and C4Rx(R.Out, 'direction repo-to-db, 0 changes'), R.Out);
  // A2: FireDAC echoes the driver id, so this text carries the password unless it is masked
  R:= pA.Run(['repo', 'alter-table', '--repo', pA.Repo, '--table', 'T', '--direction', 'repo-to-db', '--connection', 'Database=' + pA.Fdb + ';User_Name=SYSDBA;DriverID=' + PW + ';Password=' + PW]);
  pRec.Add(ID_A2, (R.Code = 1) and R.Out.Contains('***') and not R.Out.Contains(PW), R.Out);
  R:= pA.Run(['repo', 'alter-table', '--repo', pA.Repo, '--table', 'T', '--direction', 'repo-to-db', '--connection', 'Database=' + pA.Fdb + ';User_Name=SYSDBA;DriverID=' + PW + ';Password=other']);  // dl:ok hardcoded-connection-string@0d29 -- REVIEWED 2026-12-06 DTEST3: the SYSDBA login of a private embedded scratch database this twin creates and deletes, never a real database
  pRec.Add(ID_A2C, R.Out.Contains(PW), R.Out);
  // the repository now wants A wider, N numeric, U wider (a view uses it)
  var Ddl: string:= pA.Fx.P('want.sql');
  TFile.WriteAllText(Ddl, 'CREATE TABLE T (ID INTEGER NOT NULL, A VARCHAR(20), N INTEGER, U VARCHAR(30), X INTEGER, CONSTRAINT PK_T PRIMARY KEY (ID));'#13#10, TEncoding.ASCII);
  R:= pA.Run(['repo', 'refresh-schema', '--ddl', Ddl, '--repo', pA.Repo, '--apply']);
  pRec.Add(ID_L0B, R.Code = 0, R.Out);
  R:= pA.Alter([]);
  pRec.Add(ID_L2, (R.Code = 0) and C4Rx(R.Out, 'ALTER TABLE "T" ALTER COLUMN "A" TYPE VARCHAR\(20\)') and C4Rx(R.Out, 'BLOCKED: refused-conversion') and C4Rx(R.Out, 'dependent: view V')  // dl:ok boolean-expression-complexity@20c6 -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed
    and C4Rx(R.Out, 'dry run: nothing written') and (pA.Shape = pShape0), pA.Shape + #10 + R.Out);
  R:= pA.Alter(['--apply', '--dry-run']);
  pRec.Add(ID_L2B, (R.Code = 0) and C4Rx(R.Out, 'dry run: nothing written') and (pA.Shape = pShape0), R.Out);
  var All: string:= pA.Fx.P('all.txt');
  TFile.WriteAllText(All, 'all'#13#10, TEncoding.ASCII);
  R:= pA.Alter(['--select', All]);
  pRec.Add(ID_L2C, (R.Code = 0) and C4Rx(R.Out, 'dry run: nothing written') and (pA.Shape = pShape0), R.Out);
  R:= pA.Alter(['--json']);
  var J: TJSONObject:= JsonOf(R);
  try
    var A: TJSONObject:= ChangeOf(J, 'target', 'T.A');
    var U: TJSONObject:= ChangeOf(J, 'target', 'T.U');
    var Dir: string:= StrOf(J, 'direction');
    var Dry: TJSONValue:= (if J = nil then nil else J.GetValue('dry_run'));
    var Blocked: TJSONValue:= (if J = nil then nil else J.GetValue('blocked'));
    var UDeps: Boolean:= False;
    var Deps: TJSONValue:= (if U = nil then nil else U.GetValue('dependents'));
    if Deps is TJSONArray then
      for var D: TJSONValue in TJSONArray(Deps) do
        if D.Value = 'view V' then
          UDeps:= True;
    var Ddl0: string:= '';
    var DdlArr: TJSONValue:= (if A = nil then nil else A.GetValue('ddl'));
    if (DdlArr is TJSONArray) and (TJSONArray(DdlArr).Count > 0) then
      Ddl0:= TJSONArray(DdlArr).Items[0].Value;
    pRec.Add(ID_L3, (R.Code = 0) and (Dir = 'repo-to-db') and (Dry is TJSONBool) and TJSONBool(Dry).AsBoolean and (Blocked is TJSONNumber) and (TJSONNumber(Blocked).AsInt = 1)  // dl:ok boolean-expression-complexity@34dc -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed
      and UDeps and (ChangeCount(J, 'target', 'T.A') = 1) and (Ddl0 = 'ALTER TABLE "T" ALTER COLUMN "A" TYPE VARCHAR(20)') and (StrOf(J, 'database') = pA.Fdb) and not R.Out.Contains(PW), R.Out);
    pPlanHash:= StrOf(J, 'plan_hash');
    pBlockedId:= StrOf(ChangeOf(J, 'target', 'T.N'), 'id');
  finally
    J.Free;
  end;
  pRec.Add(ID_R9N, pA.Backups = 0, IntToStr(pA.Backups));
  var Sel: string:= pA.Fx.P('sel.txt');
  TFile.WriteAllText(Sel, 'plan ' + pPlanHash + #13#10 + pBlockedId + #13#10, TEncoding.ASCII);
  R:= pA.Alter(['--apply', '--select', Sel]);
  pRec.Add(ID_L5, (R.Code = 1) and C4Rx(R.Out, 'is blocked') and (pA.Shape = pShape0), R.Out);
end;

/// <summary>R9: no backup, no apply (the refusals), then the real apply with its backup (L4).</summary>
procedure PartBackup(pRec: TC4Rec; pA: TAlter; const pShape0: string);
begin
  var AsFile: string:= pA.Fx.P('afile');
  TFile.WriteAllText(AsFile, 'x', TEncoding.ASCII);
  var R: TRun:= pA.Run(['repo', 'alter-table', '--repo', pA.Repo, '--table', 'T', '--direction', 'repo-to-db', '--connection', pA.Cs, '--backup-dir', AsFile, '--apply']);
  pRec.Add(ID_R9A, (R.Code = 1) and C4Rx(R.Out, 'no backup, nothing applied') and (pA.Shape = pShape0), pA.Shape + #10 + R.Out);
  R:= pA.Alter(['--apply', '--verify', 'maybe']);
  pRec.Add(ID_R9B, (R.Code = 1) and C4Rx(R.Out, '--verify takes full') and (pA.Shape = pShape0), R.Out);
  R:= pA.Run(['repo', 'alter-table', '--repo', pA.Repo, '--table', 'T', '--direction', 'repo-to-db', '--connection', 'Server=srv.invalid;Database=C:\x.fdb;User_Name=SYSDBA;Password=' + PW, '--apply']);  // dl:ok hardcoded-connection-string@9375 -- REVIEWED 2026-12-06 DTEST3: the SYSDBA login of a private embedded scratch database this twin creates and deletes, never a real database
  pRec.Add(ID_R9C, (R.Code = 1) and C4Rx(R.Out, 'not on this machine \(srv.invalid\)') and not R.Out.Contains(PW), R.Out);
  var Broken: string:= TPath.Combine(pA.LocalApp, 'drag-lint\db-backups.json');
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Broken));
  TFile.WriteAllText(Broken, 'no list', TEncoding.ASCII);
  R:= pA.Alter(['--apply']);
  pRec.Add(ID_R9D, (R.Code = 1) and C4Rx(R.Out, 'not readable') and (pA.Shape = pShape0) and (TFile.ReadAllText(Broken) = 'no list'), R.Out);
  TFile.Delete(Broken);
  // the table changes while the backup is made: refused, the backup is named. The first attachment of the run is the alter's own.
  pA.IsqlScript('CONNECT ''' + pA.Fdb + ''' USER ''SYSDBA'';'#13#10'CREATE SEQUENCE G_CONN;'#13#10'COMMIT;'#13#10'SET TERM ^;'#13#10 +
    'CREATE TRIGGER TR_CONN ON CONNECT AS BEGIN IF (GEN_ID(G_CONN, 1) = 2) THEN IN AUTONOMOUS TRANSACTION DO EXECUTE STATEMENT ''ALTER TABLE T ADD Z9 INTEGER''; END^'#13#10'COMMIT^'#13#10);
  R:= pA.Alter(['--apply', '--verify', 'quick']);
  pA.IsqlScript('CONNECT ''' + pA.Fdb + ''' USER ''SYSDBA'';'#13#10'DROP TRIGGER TR_CONN;'#13#10'COMMIT;'#13#10'DROP SEQUENCE G_CONN;'#13#10'ALTER TABLE T DROP Z9;'#13#10'COMMIT;'#13#10);
  pRec.Add(ID_R9J, (R.Code = 1) and C4Rx(R.Out, 'changed') and C4Rx(R.Out, 'backup: .*\.fbk \(\d+ bytes') and C4Rx(R.Out, 'backups on disk: 1 file') and (pA.Shape = pShape0) and (pA.Backups = 1),  // dl:ok boolean-expression-complexity@dc49 -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed
    pA.Shape + #10 + R.Out);
  for var F: string in TDirectory.GetFiles(pA.Bk) do
    TFile.Delete(F);
  System.SysUtils.DeleteFile(Broken);
end;

/// <summary>`repo backup list --json`: the parsed document (caller frees), nil when not JSON.</summary>
function BackupList(pA: TAlter): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(Trim(pA.Run(['repo', 'backup', 'list', '--json']).Out));
end;

/// <summary>R9h .. L4b: a failing restore test, then the real apply with its verified backup.</summary>
procedure PartApply(pRec: TC4Rec; pA: TAlter; const pShape0: string);
begin
  var Broken: string:= TPath.Combine(pA.LocalApp, 'drag-lint\db-backups.json');
  // a failing restore test: a trigger ON CONNECT adds a row on the attachment of the backup service, after the rows were counted
  pA.IsqlScript('CONNECT ''' + pA.Fdb + ''' USER ''SYSDBA'';'#13#10'SET TERM ^;'#13#10'CREATE TRIGGER TR_CONN ON CONNECT AS BEGIN INSERT INTO T (ID) SELECT COALESCE(MAX(ID), 0) + 1 FROM T; END^'#13#10'COMMIT^'#13#10);
  var R: TRun:= pA.Alter(['--apply']);
  pA.IsqlScript('CONNECT ''' + pA.Fdb + ''' USER ''SYSDBA'';'#13#10'DROP TRIGGER TR_CONN;'#13#10'DELETE FROM T WHERE ID > 2;'#13#10'COMMIT;'#13#10);
  var List: TJSONValue:= BackupList(pA);
  try
    var Bks: TJSONValue:= (if List = nil then nil else List.FindValue('backups'));
    var N: Integer:= (if Bks is TJSONArray then TJSONArray(Bks).Count else 0);
    var Verified: string:= (if N > 0 then StrOf(TJSONArray(Bks).Items[0], 'verified') else '');
    pRec.Add(ID_R9H, (R.Code = 1) and C4Rx(R.Out, 'verification failed') and C4Rx(R.Out, 'row\(s\)') and (pA.Shape = pShape0) and (N = 1) and (Verified = 'failed'), pA.Shape + #10 + R.Out);  // dl:ok boolean-expression-complexity@f5c4 -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed
  finally
    List.Free;
  end;
  pRec.Add(ID_R9I, Length(TDirectory.GetFiles(pA.Bk, '*.fdb')) = 0, '');
  for var F: string in TDirectory.GetFiles(pA.Bk) do
    TFile.Delete(F);
  System.SysUtils.DeleteFile(Broken);
  R:= pA.Alter(['--apply']);
  List:= BackupList(pA);
  try
    var Bks: TJSONValue:= (if List = nil then nil else List.FindValue('backups'));
    var N: Integer:= (if Bks is TJSONArray then TJSONArray(Bks).Count else 0);
    var Verified: string:= (if N > 0 then StrOf(TJSONArray(Bks).Items[0], 'verified') else '');
    var State: string:= (if N > 0 then StrOf(TJSONArray(Bks).Items[0], 'state') else '');
    pRec.Add(ID_R9E, (pA.Backups = 1) and C4Rx(R.Out, 'backup: .*\.fbk \(\d+ bytes, verified full: 2 table\(s\) and view\(s\) compared, 2 row\(s\)\)') and C4Rx(R.Out, 'backups on disk: 1 file\(s\)')  // dl:ok boolean-expression-complexity@e384 -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed
      and (N = 1) and (Verified = 'full') and (State = 'ok'), R.Out);
  finally
    List.Free;
  end;
  pRec.Add(ID_R9F, Length(TDirectory.GetFiles(pA.Bk)) = 1, '');
  pRec.Add(ID_L4, (R.Code = 0) and C4Rx(R.Out, 'group direct: committed') and (pA.Shape = 'ID:8:0,A:37:20,N:37:10,U:37:10,X:8:0'), pA.Shape + #10 + R.Out);
  R:= pA.Alter([]);
  var N0: Integer:= pA.Backups;
  var R0: TRun:= pA.Alter(['--apply']);
  pRec.Add(ID_R9G, (R0.Code = 0) and (pA.Backups = N0), R0.Out);
  pRec.Add(ID_L4B, (R.Code = 0) and not C4Rx(R.Out, 'T\.A TYPE'), R.Out);
end;

/// <summary>L6: --safe-path, --select with a plan line, --order, then L7 hooks.</summary>
procedure PartSafePath(pRec: TC4Rec; pA: TAlter);
begin
  var R: TRun:= pA.Alter(['--safe-path', '--json']);
  var J: TJSONObject:= JsonOf(R);
  try
    var N: TJSONObject:= ChangeOf(J, 'target', 'T.N');
    var Prech: TJSONValue:= (if N = nil then nil else N.GetValue('prechecks'));
    var Count0: Boolean:= False;
    if (Prech is TJSONArray) and (TJSONArray(Prech).Count > 0) then
    begin
      var Cnt: TJSONValue:= TJSONArray(Prech).Items[0].FindValue('count');
      Count0:= (Cnt is TJSONNumber) and (TJSONNumber(Cnt).AsInt = 0);
    end;
    var Chk: TJSONValue:= (if N = nil then nil else N.GetValue('checked'));
    pRec.Add(ID_L6A, (StrOf(N, 'kind') = 'safe-type') and (StrOf(N, 'blocked') = '') and (Chk is TJSONBool) and not TJSONBool(Chk).AsBoolean and Count0, R.Out);
    R:= pA.Alter(['--safe-path', '--apply']);
    pRec.Add(ID_L6B, (R.Code = 0) and C4Rx(pA.Shape, 'N:37:10'), R.Out);
    var Sel: string:= pA.Fx.P('sel.txt');
    var Id: string:= StrOf(N, 'id');
    TFile.WriteAllText(Sel, Id + #13#10, TEncoding.ASCII);
    R:= pA.Alter(['--safe-path', '--apply', '--select', Sel]);
    pRec.Add(ID_L6E, (R.Code = 1) and C4Rx(R.Out, 'plan <hash>') and C4Rx(pA.Shape, 'N:37:10'), R.Out);
    TFile.WriteAllText(Sel, 'plan 0123abcd'#13#10 + Id + #13#10, TEncoding.ASCII);
    R:= pA.Alter(['--safe-path', '--apply', '--select', Sel]);
    pRec.Add(ID_L6F, (R.Code = 1) and C4Rx(R.Out, 'plan changed') and C4Rx(pA.Shape, 'N:37:10'), R.Out);
    TFile.WriteAllText(Sel, 'plan ' + StrOf(J, 'plan_hash') + #13#10 + Id + #13#10, TEncoding.ASCII);
    R:= pA.Alter(['--safe-path', '--apply', '--select', Sel]);
    var Shape: string:= pA.Shape;
    var Vals: string:= pA.Q('SELECT ID || N FROM T ORDER BY ID');
    pRec.Add(ID_L6C, (R.Code = 0) and (Shape = 'ID:8:0,A:37:20,N:8:0,U:37:10,X:8:0') and (Vals = '17,212'), Shape + ' ' + Vals + #10 + R.Out);
  finally
    J.Free;
  end;
  R:= pA.Alter(['--order', 'ID,X', '--apply']);
  pRec.Add(ID_L6D, (R.Code = 0) and (pA.Shape = 'ID:8:0,X:8:0,A:37:20,N:8:0,U:37:10'), pA.Shape + #10 + R.Out);
  R:= pA.Alter(['--hook', 'micronite']);
  var R2: TRun:= pA.Alter(['--hook', 'nope']);
  pRec.Add(ID_L7, (R.Code = 0) and C4Rx(R.Out, 'update-orm --table T') and (R2.Code = 1) and C4Rx(R2.Out, 'generic, micronite'), R.Out + #10 + R2.Out);
end;

/// <summary>L10 and R8 / R7: empty values refused, the view column, --select all and the drop.</summary>
procedure PartSelect(pRec: TC4Rec; pA: TAlter);
begin
  // an empty or missing value must not fall back to the default selection or to the generic hook
  var Ddl: string:= pA.Fx.P('want.sql');
  TFile.WriteAllText(Ddl, 'CREATE TABLE T (ID INTEGER NOT NULL, A VARCHAR(40), N INTEGER, U VARCHAR(30), X INTEGER, CONSTRAINT PK_T PRIMARY KEY (ID));'#13#10, TEncoding.ASCII);
  pA.Run(['repo', 'refresh-schema', '--ddl', Ddl, '--repo', pA.Repo, '--apply']);
  var Shape1: string:= pA.Shape;
  var R: TRun:= pA.Alter(['--apply', '--select', '']);
  pRec.Add(ID_L10, (R.Code <> 0) and (pA.Shape = Shape1), pA.Shape + #10 + R.Out);
  R:= pA.Alter(['--hook', '', '--apply']);
  pRec.Add(ID_L10B, (R.Code = 1) and (pA.Shape = Shape1), pA.Shape + #10 + R.Out);
  R:= pA.Alter(['--order', '--apply']);
  pRec.Add(ID_L10C, (R.Code = 1) and (pA.Shape = Shape1), pA.Shape + #10 + R.Out);
  R:= pA.Alter(['--apply']);
  pRec.Add(ID_L10D, (R.Code = 0) and C4Rx(pA.Shape, 'A:37:40') and C4Rx(R.Out, 'not applied: '), pA.Shape + #10 + R.Out);
  // R8: the view column, by --select
  var Sel: string:= pA.Fx.P('sel.txt');
  var J: TJSONObject:= JsonOf(pA.Alter(['--json']));
  try
    TFile.WriteAllText(Sel, 'plan ' + StrOf(J, 'plan_hash') + #13#10 + StrOf(ChangeOf(J, 'target', 'T.U'), 'id') + #13#10, TEncoding.ASCII);
  finally
    J.Free;
  end;
  R:= pA.Alter(['--apply', '--select', Sel, '--verify', 'quick']);
  pRec.Add(ID_R8, (R.Code = 0) and C4Rx(pA.Shape, 'U:37:30') and (pA.Q('SELECT COUNT(U) FROM V') = VIEW_ROWS) and C4Rx(R.Out, 'verified quick\)'), pA.Shape + #10 + R.Out);
  // R7: the repository loses X and widens A: all takes the widening, never the drop
  TFile.WriteAllText(Ddl, 'CREATE TABLE T (ID INTEGER NOT NULL, A VARCHAR(45), N INTEGER, U VARCHAR(30), CONSTRAINT PK_T PRIMARY KEY (ID));'#13#10, TEncoding.ASCII);
  var All: string:= pA.Fx.P('all.txt');
  TFile.WriteAllText(All, 'all'#13#10, TEncoding.ASCII);   // a vanished row goes only when it is selected
  pA.Run(['repo', 'refresh-schema', '--ddl', Ddl, '--repo', pA.Repo, '--select', All]);
  J:= JsonOf(pA.Alter(['--json']));
  try
    if ChangeCount(J, 'kind', 'drop') = 1 then
    begin
      TFile.WriteAllText(Sel, 'plan ' + StrOf(J, 'plan_hash') + #13#10'all'#13#10, TEncoding.ASCII);
      R:= pA.Alter(['--apply', '--select', Sel, '--verify', 'quick']);
      pRec.Add(ID_R7A, (R.Code = 0) and C4Rx(pA.Shape, 'X:8:0') and C4Rx(pA.Shape, 'A:37:45') and C4Rx(R.Out, 'not applied: '), pA.Shape + #10 + R.Out);
    end
    else
      pRec.Add(ID_R7A, False, 'R7 the plan offers the drop');
    var J2: TJSONObject:= JsonOf(pA.Alter(['--json']));
    try
      var DropId: string:= StrOf(ChangeOf(J2, 'kind', 'drop'), 'id');
      if (ChangeCount(J, 'kind', 'drop') = 1) and (DropId <> '') then
      begin
        TFile.WriteAllText(Sel, 'plan ' + StrOf(J2, 'plan_hash') + #13#10 + DropId + #13#10, TEncoding.ASCII);
        R:= pA.Alter(['--apply', '--select', Sel, '--verify', 'quick']);
        pRec.Add(ID_R7B, (R.Code = 0) and not C4Rx(pA.Shape, 'X:8:0'), pA.Shape + #10 + R.Out);
      end
      else
        pRec.Add(ID_R7B, False, 'R7 the plan offers the drop');
    finally
      J2.Free;
    end;
  finally
    J.Free;
  end;
end;

/// <summary>L8 / L9: OpenMode / DropDatabase / a line break in --connection are refused and the database is still there.</summary>
procedure PartConnection(pRec: TC4Rec; pA: TAlter);
begin
  var Cs0: string:= pA.Cs;
  try
    pA.Cs:= Cs0 + ';OpenMode=OpenOrCreate';
    var R: TRun:= pA.Alter([]);
    pA.Cs:= Cs0 + ';DropDatabase=Yes';
    var R2: TRun:= pA.Alter([]);
    pA.Cs:= Cs0;
    pRec.Add(ID_L8, (R.Code = 1) and (R2.Code = 1) and (pA.Q('SELECT COUNT(*) FROM T') = '2'), R.Out + #10 + R2.Out);
    pA.Cs:= Cs0 + ';  dropdatabase = Yes';
    R:= pA.Alter([]);
    pA.Cs:= Cs0 + #10'Foo=1';
    R2:= pA.Alter([]);
    pA.Cs:= Cs0;
    pRec.Add(ID_L9, (R.Code = 1) and C4Rx(R.Out, 'DropDatabase is not allowed in --connection') and (R2.Code = 1) and C4Rx(R2.Out, 'line break is not allowed in --connection')
      and (pA.Q('SELECT COUNT(*) FROM T') = '2'), R.Out + #10 + R2.Out);
  finally
    pA.Cs:= Cs0;
  end;
end;

/// <summary>The live half of the runner: the scratch database, then the parts in the runner's order.</summary>
procedure LiveChecks(pRec: TC4Rec; pA: TAlter);
begin
  pA.Fdb:= pA.Fx.P('scratch.fdb');
  pA.Sql:= pA.Fx.P('create.sql');
  pA.Bk:= pA.Fx.P('bk');
  pA.IsqlScript('CREATE DATABASE ''' + pA.Fdb + ''' USER ''SYSDBA'' PAGE_SIZE 8192 DEFAULT CHARACTER SET UTF8;'#13#10 +
    'CREATE TABLE T (ID INTEGER NOT NULL PRIMARY KEY, A VARCHAR(10), N VARCHAR(10), U VARCHAR(10), X INTEGER);'#13#10'CREATE VIEW V AS SELECT U FROM T;'#13#10'COMMIT;'#13#10 +
    'INSERT INTO T VALUES (1, ''abc'', ''7'', ''u'', 1);'#13#10'INSERT INTO T VALUES (2, ''def'', ''12'', ''u'', 2);'#13#10'COMMIT;'#13#10);
  pA.Cs:= 'Database=' + pA.Fdb + ';User_Name=SYSDBA;Password=' + PW;
  TFile.WriteAllText(pA.Fx.P('same.sql'), 'CREATE TABLE T (ID INTEGER NOT NULL, A VARCHAR(10), N VARCHAR(10), U VARCHAR(10), X INTEGER, CONSTRAINT PK_T PRIMARY KEY (ID));'#13#10, TEncoding.ASCII);
  // the repository is seeded by the first Run of PartDryRuns; the shape before it is the scratch database's own
  var PlanHash: string;
  var BlockedId: string;
  var Shape0: string:= pA.Shape;
  PartDryRuns(pRec, pA, Shape0, PlanHash, BlockedId);
  PartBackup(pRec, pA, Shape0);
  PartApply(pRec, pA, Shape0);
  PartSafePath(pRec, pA);
  PartSelect(pRec, pA);
  PartConnection(pRec, pA);
end;

procedure TDLT3s8RepoCliAlterTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var A: TAlter:= TAlter.Create;
  A.Fx:= TC4Fx.Create('t3s8alter');
  var OldFb: string:= GetEnvironmentVariable('FIREBIRD');
  var OldLocal: string:= GetEnvironmentVariable('LOCALAPPDATA');
  try
    A.LocalApp:= A.Fx.P('local');
    TDirectory.CreateDirectory(A.LocalApp);
    SetEnvironmentVariable('LOCALAPPDATA', PChar(A.LocalApp));   // the list of backups of this run, never the user's
    A.Bin:= TT3.Exe;
    PreDbChecks(FRec, A);
    var Home: string:= FbHome;
    FNoFirebird:= Home = '';
    if not FNoFirebird then
    begin
      A.Embed:= A.Fx.P('fb');
      MakeEmbed(Home, A.Embed);
      SetEnvironmentVariable('FIREBIRD', PChar(A.Embed));
      // the engine beside the private client, with its own DLLs
      for var F: string in TDirectory.GetFiles(ExtractFilePath(TT3.Exe)) do
        if SameText(ExtractFileExt(F), '.dll') or SameText(ExtractFileName(F), 'drag-lint.exe') then
          TFile.Copy(F, TPath.Combine(A.Embed, ExtractFileName(F)), True);
      A.Bin:= TPath.Combine(A.Embed, 'drag-lint.exe');
      LiveChecks(FRec, A);
    end;
  finally
    SetEnvironmentVariable('FIREBIRD', (if OldFb = '' then nil else PChar(OldFb)));
    SetEnvironmentVariable('LOCALAPPDATA', PChar(OldLocal));
    A.Fx.Free;
    A.Free;
  end;
end;

procedure TDLT3s8RepoCliAlterTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s8RepoCliAlterTest.T1AlterCheck(const pId: string);
begin
  var Ids: TArray<string>:= TC4Registry.Ids('T1AlterCheck');
  if FNoFirebird and (IndexStr(pId, Copy(Ids, 0, PRE_DB_CHECKS)) < 0) then
  begin
    Assert.Pass('SKIP no Firebird 4 on this machine (the runner prints [SKIP] for its live section)');
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1AlterCheck', [ID_A1A, ID_A1B, ID_A1C, ID_A1D, ID_A3, ID_A1E, ID_L0, ID_L1, ID_A2, ID_A2C, ID_L0B, ID_L2, ID_L2B, ID_L2C, ID_L3, ID_R9N, ID_L5,
    ID_R9A, ID_R9B, ID_R9C, ID_R9D, ID_R9J, ID_R9H, ID_R9I, ID_R9E, ID_R9F, ID_L4, ID_R9G, ID_L4B, ID_L6A, ID_L6B, ID_L6E, ID_L6F, ID_L6C, ID_L6D, ID_L7,
    ID_L10, ID_L10B, ID_L10C, ID_L10D, ID_R8, ID_R7A, ID_R7B, ID_L8, ID_L9]);
  TDUnitX.RegisterTestFixture(TDLT3s8RepoCliAlterTest);

end.
