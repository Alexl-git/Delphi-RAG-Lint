unit DLT.T4fs9.RepoCliBackup;

/// <summary>Twin of run_repo_cli_backup.ps1 (ALTERBK, 1.54): `repo backup --connection`, `repo backup list` and `repo backup purge` driven on the built engine. The databases are SCRATCH files of a PRIVATE embedded Firebird (a copy of an installed Firebird 4 client + engine13 + isql with `Providers = Engine13`); the engine is copied beside that private fbclient.dll, so it cannot reach a server. LOCALAPPDATA points into the scratch folder, so the user's own list of backups is never read or written. C1 bad arguments, C2 `repo backup --repo` without --connection is still the text backup, C3 the verified database backup (no password printed or stored), C4 --backup-dir over the project's backupDir over "beside the database", C5 list, C6 purge (dry run, --apply, other databases and foreign / modified files stay), C7 any database-backup flag or word without a usable --connection is an error and never a text backup.</summary>
/// <remarks>Twin of run_repo_cli_backup.ps1. 51 checks, 1:1 with the runner (C1a-h, C2, the 24 C7 passes, C7z, C3a-e, C4a-b, C5a-c, C6a-d, C6w, C6x, C6y). The 20 checks after the Firebird section starts (C3a on) are the runner's only allowed SKIP: without an installed Firebird 4 (C:\Firebird\Firebird_4_0 or C:\Program Files\Firebird\Firebird_4_0) they are Assert.Pass('SKIP ...') as the runner prints SKIP C3-C6. Every engine call is a spawn; stdout and stderr merged as the runner's 2&gt;&amp;1. FIREBIRD, LOCALAPPDATA and DLBK_FAR are set for the whole fixture and restored at its end. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_repo_cli_backup.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9RepoCliBackupTest = class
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
    procedure T1RepoCliBackupCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

const
  Pw = 'Zq7s3cr3tPw';
  SpawnMs = 180000;
  FbHomes: array[0..1] of string = ('C:\Firebird\Firebird_4_0', 'C:\Program Files\Firebird\Firebird_4_0');  // dl:ok hardcoded-absolute-path@f07e -- REVIEWED 2026-12-09 DTEST4F: fixture text or an installed Firebird 4 the runner copies files FROM (read only), no filesystem operation on it
  Far = 'Server=srv.invalid;Database=C:\x.fdb;User_Name=SYSDBA;Password=' + Pw;  // dl:ok hardcoded-connection-string@aa33 -- REVIEWED 2026-12-09 DTEST4F: the SYSDBA login of a private embedded scratch database this twin creates and deletes, never a real database
  PostEmbed: array[0..19] of string = ('C3a', 'C3b', 'C3c', 'C3d', 'C3e', 'C4a', 'C4b', 'C5a', 'C5b', 'C6a', 'C6y', 'C5c', 'C6b', 'C6c', 'C6x', 'C6w', 'C1f', 'C1g', 'C1h', 'C6d');

type
  /// <summary>One engine call: exit code and merged output (the runner's Run).</summary>
  TBkRun = record
    Code: Integer;
    Out: string;
  end;

  /// <summary>The state of one script run (the runner's script variables) and its parts.</summary>
  TBackupScript = class  // dl:ok high-response@1832 -- REVIEWED 2026-12-09 DTEST4F: one script class transcribing the sections of the runner; each part is a small method
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FBin: string;
    FManifest: string;
    FRepo: string;
    FEmbed: string;
    FFdb: string;
    FCs: string;
    FJ: TJSONValue;
    FList: TJSONValue;
    FThird: string;
    FForeign: string;
    function Run(const pArgs: array of string): TBkRun;
    function Isql(const pScript: string): TDLProcResult;
    function BackupFile(pIndex: Integer): string;
    procedure Refusals;
    procedure Loop;
    procedure LiveBackup;
    procedure Folders;
    procedure ListAndPurge;
    procedure OtherDatabase;
    procedure Tail;
  public
    /// <summary>Makes the script over the recorder and the scratch folder.</summary>
    /// <param name="pRec">The recorder the checks are added to.</param>
    /// <param name="pFx">The scratch folder.</param>
    constructor Create(pRec: TC4Rec; pFx: TC4Fx);
    /// <summary>Frees the parsed JSON.</summary>
    destructor Destroy; override;
    /// <summary>Runs the whole script.</summary>
    /// <returns>False when there is no Firebird 4 (the live section was skipped).</returns>
    function Execute: Boolean;
  end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

/// <summary>An installed Firebird 4 home (with plugins\engine13.dll); '' when none.</summary>
function FbHome: string;
begin
  Result:= '';
  for var H: string in FbHomes do
    if TFile.Exists(H + '\plugins\engine13.dll') then
      Exit(H);
end;

/// <summary>The runner's New-FirebirdEmbed: a private embedded Firebird 4 in a scratch folder.</summary>
procedure MakeEmbed(const pHome, pTarget: string);  // dl:ok duplicate-code -- REVIEWED 2026-12-09 DTEST4F: MakeEmbed (the runner's New-FirebirdEmbed) is the same copy routine as t3s8 RepoCliAlter and t3s3 Enumcand; each twin stays self-contained per area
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

/// <summary>The command lines of the runner's C7 loop; pWork and pRepo are the folder and the repository (or their label stand-ins).</summary>
function C7Lines(const pWork, pRepo: string): TArray<TArray<string>>;
begin
  Result:= [
    ['--repo', pRepo, '--verify', 'full'], ['--repo', pRepo, '--backup-dir', pWork], ['--repo', pRepo, '--keep', '2'], ['--repo', pRepo, '--table', 'T'],
    ['--repo', pRepo, '--connection', ''], ['--connection', '', '--repo', pRepo], ['--connection', '--json'], ['--connection', '   ', '--repo', pRepo],
    ['--repo', pRepo, 'purge', '--keep', '2'], ['--repo', pRepo, 'list'], ['prune', '--repo', pRepo], ['--repo', pRepo, '--apply'],
    ['--repo', pRepo, '--replace'], ['--repo', pRepo, '--repo', pRepo], ['list', '--repo', pRepo], ['purge', '--keep', '1', '--repo', pRepo],
    ['--connection', Far, '--keep', '2'], ['--connection', Far, 'purge'], ['list', '--backup-dir', pWork], ['purge', '--keep', '1', '--table', 'T'],
    ['purge', '--keep', '1', '--backup-dir', pWork], ['purge', '--keep', '1', '--project', 'x.dproj'], ['--connection', Far, '--connection', Far], ['--connection', 'User_Name=SYSDBA']];
end;

/// <summary>The label of one C7 pass: the runner's "C7.n an error, nothing written: args" with the password and the scratch folder masked.</summary>
function C7Label(pN: Integer; const pArgs: TArray<string>; const pWork: string): string;
begin
  Result:= 'C7.' + IntToStr(pN) + ' an error, nothing written: ' + string.Join(' ', pArgs).Replace(Pw, '***').Replace(pWork, '.');
end;

constructor TBackupScript.Create(pRec: TC4Rec; pFx: TC4Fx);
begin
  inherited Create;
  FRec:= pRec;
  FFx:= pFx;
end;

destructor TBackupScript.Destroy;
begin
  FJ.Free;
  FList.Free;
  inherited Destroy;
end;

function TBackupScript.Run(const pArgs: array of string): TBkRun;
begin
  var R: TDLProcResult:= TDLProcess.Run(FBin, pArgs, FFx.Work, SpawnMs);
  Result.Code:= R.ExitCode;
  Result.Out:= R.StdOut.Replace(#13#10, #10) + (if (R.StdOut <> '') and (R.StdErr <> '') then #10 else '') + R.StdErr.Replace(#13#10, #10);
  Result.Out:= Result.Out.TrimRight([#10]);
end;

/// <summary>The runner's JsonOf: the last output line that starts with an opening brace, parsed (caller frees); nil when none.</summary>
function JsonOf(const pRun: TBkRun): TJSONValue;
begin
  Result:= nil;
  var Line: string:= '';
  for var L: string in pRun.Out.Split([#10]) do
    if L.StartsWith('{') then
      Line:= L;
  if Line <> '' then
    Result:= TJSONObject.ParseJSONValue(Line);
end;

/// <summary>The runner's Fbk: the .fbk files of a folder.</summary>
function Fbk(const pDir: string): TArray<string>;
begin
  Result:= nil;
  if TDirectory.Exists(pDir) then
    Result:= TDirectory.GetFiles(pDir, '*.fbk');
end;

function TBackupScript.Isql(const pScript: string): TDLProcResult;
begin
  var Sql: string:= FFx.P('create.sql');
  TFile.WriteAllText(Sql, pScript, TEncoding.ASCII);
  Result:= TDLProcess.Run(FEmbed + '\isql.exe', ['-q', '-i', Sql], FFx.Work, SpawnMs);
end;

function TBackupScript.BackupFile(pIndex: Integer): string;
begin
  Result:= '';
  var Arr: TJSONValue:= (if FList = nil then nil else FList.FindValue('backups'));
  if (Arr is TJSONArray) and (pIndex < TJSONArray(Arr).Count) then
    TJSONArray(Arr).Items[pIndex].TryGetValue<string>('file', Result);
end;

procedure TBackupScript.Refusals;
begin
  var Repo: string:= FRepo;
  Run(['repo', 'init', '--repo', Repo]);
  var R: TBkRun:= Run(['repo', 'backup', '--connection', Far, '--repo', Repo]);
  FRec.Add('C1a --repo with --connection -> exit 1', (R.Code = 1) and Rx(R.Out, '--repo and --connection do not go together'), R.Out);
  R:= Run(['repo', 'backup', '--connection', Far, '--verify', 'some']);
  FRec.Add('C1b a bad --verify -> exit 1', (R.Code = 1) and Rx(R.Out, '--verify takes full'), R.Out);
  R:= Run(['repo', 'backup', '--connection', Far]);
  FRec.Add('C1c another machine -> exit 1, no password', (R.Code = 1) and Rx(R.Out, 'not on this machine \(srv\.invalid\)') and not Rx(R.Out, Pw), R.Out);
  R:= Run(['repo', 'backup', 'purge']);
  var R2: TBkRun:= Run(['repo', 'backup', 'purge', '--keep', '0']);
  var R3: TBkRun:= Run(['repo', 'backup', 'purge', '--keep', 'x', '--apply']);
  FRec.Add('C1d purge without a usable --keep -> exit 1', (R.Code = 1) and Rx(R.Out, '--keep') and (R2.Code = 1) and (R3.Code = 1), R.Out + #10 + R2.Out + #10 + R3.Out);
  FRec.Add('C1e nothing of it wrote a list', not TFile.Exists(FManifest), '');
  R:= Run(['repo', 'backup', '--repo', Repo]);
  FRec.Add('C2 without --connection it is the text backup of the repository', (R.Code = 0) and TFile.Exists(Repo + '.txt'), R.Out);
end;

procedure TBackupScript.Loop;
begin
  // M6: a command line meant for the database backup never becomes the text backup (the RTL drops an empty argument: the parser then refuses --connection)
  TFile.Delete(FRepo + '.txt');
  var N: Integer:= 0;
  for var A: TArray<string> in C7Lines(FFx.Work, FRepo) do
  begin
    Inc(N);
    var Args: TArray<string>:= ['repo', 'backup'];
    Args:= Args + A;
    var R: TBkRun:= Run(Args);
    FRec.Add(C7Label(N, A, FFx.Work), (R.Code <> 0) and not TFile.Exists(FRepo + '.txt') and not Rx(R.Out, Pw) and not TFile.Exists(FManifest) and  // dl:ok boolean-expression-complexity@c143 -- REVIEWED 2026-12-09 DTEST4F: one check of the runner transcribed 1:1; splitting its condition would hide the parity with the runner line
      Rx(R.Out, '(?m)^repo backup: |unknown option --connection for repo|option --connection of repo needs a value') and not Rx(R.Out, 'not on this machine'), R.Out);
  end;
  var R: TBkRun:= Run(['repo', 'backup', '--repo', FRepo, '--out', FRepo + '.2.txt']);
  var R2: TBkRun:= Run(['repo', 'backup', '--repo', FRepo, '--output', FRepo + '.2.txt']);
  FRec.Add('C7z control: the text backup with its own flags, twice over the same file', (R.Code = 0) and (R2.Code = 0) and TFile.Exists(FRepo + '.2.txt') and
    (Length(TDirectory.GetFiles(FFx.Work, '*.tmp')) = 0), R.Out + #10 + R2.Out);
end;

procedure TBackupScript.LiveBackup;
begin
  var DbDir: string:= FFx.P('db');
  TDirectory.CreateDirectory(DbDir);
  FFdb:= FFx.P('db\scratch.fdb');
  Isql('CREATE DATABASE ''' + FFdb + ''' USER ''SYSDBA'' PAGE_SIZE 8192 DEFAULT CHARACTER SET UTF8;'#13#10 +
    'CREATE TABLE T (ID INTEGER NOT NULL PRIMARY KEY, A VARCHAR(10));'#13#10'COMMIT;'#13#10'INSERT INTO T VALUES (1, ''a'');'#13#10'COMMIT;'#13#10);
  FCs:= 'Database=' + FFdb + ';User_Name=SYSDBA;Password=' + Pw;
  var R: TBkRun:= Run(['repo', 'backup', '--connection', FCs]);
  var Made: TArray<string>:= Fbk(DbDir);
  FRec.Add('C3a a verified backup beside the database, the total printed, no password', (R.Code = 0) and (Length(Made) = 1) and  // dl:ok boolean-expression-complexity@f506 -- REVIEWED 2026-12-09 DTEST4F: one check of the runner transcribed 1:1; splitting its condition would hide the parity with the runner line
    Rx(ExtractFileName(Made[0]), '(?i)^DLFR_BACKUP_scratch_\d{8}_\d{6}\.fbk$') and Rx(R.Out, 'verified full: 1 table\(s\)') and
    Rx(R.Out, 'backups on disk: 1 file\(s\), \d+ bytes in total') and not Rx(R.Out, Pw), R.Out);
  FRec.Add('C3b only database and backup are in the folder', Length(TDirectory.GetFiles(DbDir)) = 2, '');
  R:= Run(['repo', 'backup', '--connection', FCs, '--verify', 'quick', '--table', 't', '--json']);
  FJ.Free;
  FJ:= JsonOf(R);
  var V: string:= '';
  var F: string:= '';
  var T: Integer:= -1;
  var Tot: Integer:= -1;
  var Ok: Boolean:= (FJ <> nil) and FJ.TryGetValue<string>('verified', V) and FJ.TryGetValue<Integer>('tables', T) and FJ.TryGetValue<Integer>('total_files', Tot) and FJ.TryGetValue<string>('file', F);
  FRec.Add('C3c --json, quick', (R.Code = 0) and Ok and (V = 'quick') and (T = 0) and (Tot = 2) and TFile.Exists(F), R.Out);  // dl:ok boolean-expression-complexity@e80b -- REVIEWED 2026-12-09 DTEST4F: one check of the runner transcribed 1:1; splitting its condition would hide the parity with the runner line
  FRec.Add('C3d no password in the list', TFile.Exists(FManifest) and not Rx(TFile.ReadAllText(FManifest), Pw), '');
  R:= Run(['repo', 'backup', '--connection', FCs + ';DropDatabase=Yes']);
  FRec.Add('C3e DropDatabase in --connection -> exit 1, the database is still there', (R.Code = 1) and Rx(R.Out, 'DropDatabase is not allowed') and TFile.Exists(FFdb), R.Out);
end;

procedure TBackupScript.Folders;
begin
  var Proj: string:= FFx.P('proj');
  TDirectory.CreateDirectory(Proj + '\_D-RAG');
  TFile.WriteAllText(Proj + '\_D-RAG\drag-lint-project.json', '{ "backupDir": "..\\viaproject" }', TEncoding.ASCII);
  TFile.WriteAllText(Proj + '\App.dproj', '<Project/>', TEncoding.ASCII);
  var R: TBkRun:= Run(['repo', 'backup', '--connection', FCs, '--project', Proj + '\App.dproj', '--verify', 'quick']);
  FRec.Add('C4a the backupDir of the project', (R.Code = 0) and (Length(Fbk(FFx.P('viaproject'))) = 1), R.Out);
  R:= Run(['repo', 'backup', '--connection', FCs, '--project', Proj + '\App.dproj', '--backup-dir', FFx.P('viaflag'), '--verify', 'quick']);
  FRec.Add('C4b --backup-dir wins', (R.Code = 0) and (Length(Fbk(FFx.P('viaflag'))) = 1) and (Length(Fbk(FFx.P('viaproject'))) = 1), R.Out);
end;

procedure TBackupScript.ListAndPurge;
begin
  // list: 4 backups: full, quick, quick (project), quick (flag)
  var LR: TBkRun:= Run(['repo', 'backup', 'list', '--json']);
  FList.Free;
  FList:= JsonOf(LR);
  var Arr: TJSONValue:= (if FList = nil then nil else FList.FindValue('backups'));
  var N: Integer:= 0;
  var OkN: Integer:= 0;
  var Tot: Integer:= -1;
  var Man: string:= '';
  if Arr is TJSONArray then
    for var E: TJSONValue in TJSONArray(Arr) do
    begin
      Inc(N);
      var S: string:= '';
      if E.TryGetValue<string>('state', S) and SameText(S, 'ok') then
        Inc(OkN);
    end;
  if FList <> nil then
  begin
    FList.TryGetValue<Integer>('total_files', Tot);
    FList.TryGetValue<string>('manifest', Man);
  end;
  FRec.Add('C5a list --json', (N = 4) and (OkN = 4) and (Tot = 4) and SameText(Man, FManifest), LR.Out);  // dl:ok magic-literal@8db4 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
  FThird:= BackupFile(2);
  TFile.AppendAllText(FThird, 'x');
  FForeign:= FFx.P('db\SCRATCH-20200101-000000000.fbk');
  TFile.WriteAllText(FForeign, 'a backup of somebody else', TEncoding.ASCII);
  var R: TBkRun:= Run(['repo', 'backup', 'list']);
  FRec.Add('C5b a modified file shows as changed; the foreign one is not listed', (R.Code = 0) and Rx(R.Out, '(?m)changed$') and not Rx(R.Out, '20200101') and Rx(R.Out, '3 file\(s\)'), R.Out);
  var Before: string:= TFile.ReadAllText(FManifest);
  R:= Run(['repo', 'backup', 'purge', '--keep', '1']);
  FRec.Add('C6a dry run: nothing deleted, nothing written', (R.Code = 0) and Rx(R.Out, 'dry run: nothing deleted') and Rx(R.Out, '(?m)^delete ') and (TFile.ReadAllText(FManifest) = Before) and
    TFile.Exists(BackupFile(1)), R.Out);
  R:= Run(['repo', 'backup', 'purge', '--keep', '1', '--apply']);
  FRec.Add('C6y --apply without --connection -> exit 1, nothing deleted', (R.Code = 1) and Rx(R.Out, '--connection') and (TFile.ReadAllText(FManifest) = Before) and TFile.Exists(BackupFile(1)), R.Out);
end;

procedure TBackupScript.OtherDatabase;
begin
  // M2: two backups of another database
  var Other: string:= FFx.P('other.fdb');
  Isql('CREATE DATABASE ''' + Other + ''' USER ''SYSDBA'' PAGE_SIZE 8192;'#13#10'CREATE TABLE O (ID INTEGER);'#13#10'COMMIT;'#13#10);
  var Oc: string:= 'Database=' + Other + ';User_Name=SYSDBA;Password=' + Pw;
  var O1J: TJSONValue:= JsonOf(Run(['repo', 'backup', '--connection', Oc, '--json']));
  var O2J: TJSONValue:= JsonOf(Run(['repo', 'backup', '--connection', Oc, '--json']));
  try
    var O1: string:= '';
    var O2: string:= '';
    if O1J <> nil then
      O1J.TryGetValue<string>('file', O1);
    if O2J <> nil then
      O2J.TryGetValue<string>('file', O2);
    var R: TBkRun:= Run(['repo', 'backup', 'list', '--connection', Oc, '--json']);
    var LJ: TJSONValue:= JsonOf(R);
    try
      var Arr: TJSONValue:= (if LJ = nil then nil else LJ.FindValue('backups'));
      FRec.Add('C5c list --connection: the backups of that database', (R.Code = 0) and (Arr is TJSONArray) and (TJSONArray(Arr).Count = 2), R.Out);
    finally
      LJ.Free;
    end;
    R:= Run(['repo', 'backup', 'purge', '--keep', '1', '--apply', '--dry-run', '--connection', FCs]);
    FRec.Add('C6b --dry-run wins over --apply', (R.Code = 0) and TFile.Exists(BackupFile(1)), R.Out);
    R:= Run(['repo', 'backup', 'purge', '--keep', '1', '--apply', '--json', '--connection', FCs]);
    var PJ: TJSONValue:= JsonOf(R);
    try
      var Acts: string:= '';
      var Items: TJSONValue:= (if PJ = nil then nil else PJ.FindValue('items'));
      if Items is TJSONArray then
        for var E: TJSONValue in TJSONArray(Items) do
        begin
          var A: string:= '';
          E.TryGetValue<string>('action', A);
          Acts:= Acts + (if Acts = '' then '' else ',') + A;
        end;
      FRec.Add('C6c --apply: the newest stays, the modified one is skipped, the old quick one goes, the newest verified one stays', (R.Code = 0) and (Acts = 'keep,skip,delete,keep') and  // dl:ok boolean-expression-complexity@6ecb -- REVIEWED 2026-12-09 DTEST4F: one check of the runner transcribed 1:1; splitting its condition would hide the parity with the runner line
        not TFile.Exists(BackupFile(1)) and TFile.Exists(BackupFile(0)) and TFile.Exists(FThird) and TFile.Exists(BackupFile(3)), Acts + #10 + R.Out);  // dl:ok magic-literal@0ac0 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    finally
      PJ.Free;
    end;
    FRec.Add('C6x M2: both backups of the other database are still there', TFile.Exists(O1) and TFile.Exists(O2), O1 + ' ' + O2);
    R:= Run(['repo', 'backup', 'purge', '--keep', '1', '--apply', '--connection', Oc]);
    FRec.Add('C6w control: with its own connection the older one goes; no password printed', (R.Code = 0) and not TFile.Exists(O1) and TFile.Exists(O2) and not Rx(R.Out, Pw), R.Out);
  finally
    O1J.Free;
    O2J.Free;
  end;
end;

procedure TBackupScript.Tail;
begin
  // M1: what FireDAC would open counts, not the text
  SetEnvironmentVariable('DLBK_FAR', 'srv.invalid:C:\x.fdb');
  var R: TBkRun:= Run(['repo', 'backup', '--connection', 'Database=$(DLBK_FAR);User_Name=SYSDBA']);
  FRec.Add('C1f a variable that names another machine -> exit 1', (R.Code = 1) and Rx(R.Out, 'not on this machine \(srv\.invalid\)'), R.Out);
  R:= Run(['repo', 'backup', '--connection', 'Server=srv.invalid;Server=localhost;Database=' + FFdb + ';User_Name=SYSDBA;Password=' + Pw]);  // dl:ok hardcoded-connection-string@a514 -- REVIEWED 2026-12-09 DTEST4F: the SYSDBA login of a private embedded scratch database this twin creates and deletes, never a real database
  FRec.Add('C1g a key given twice -> exit 1', (R.Code = 1) and Rx(R.Out, 'Server is given twice') and not Rx(R.Out, Pw), R.Out);
  R:= Run(['repo', 'backup', '--repo', FRepo, '--json']);
  FRec.Add('C1h Q15: --json on the text backup: an error that says --json is not supported, without a word about --repo; nothing written',
    (R.Code <> 0) and Rx(R.Out, 'repo backup: --json is not supported by repo backup') and not Rx(R.Out, '--repo') and not TFile.Exists(FRepo + '.txt'), R.Out);
  FRec.Add('C6d the foreign file and the database are untouched', TFile.Exists(FForeign) and TFile.Exists(FFdb), '');
end;

function TBackupScript.Execute: Boolean;
begin
  var Local: string:= FFx.P('local');
  TDirectory.CreateDirectory(Local);
  SetEnvironmentVariable('LOCALAPPDATA', PChar(Local));
  FManifest:= TPath.Combine(Local, 'drag-lint\db-backups.json');
  FBin:= TT3.Exe;
  FRepo:= FFx.P('x.dlrepo');
  Refusals;
  Loop;
  var Home: string:= FbHome;
  Result:= Home <> '';
  if not Result then
    Exit;
  FEmbed:= FFx.P('fb');
  MakeEmbed(Home, FEmbed);
  SetEnvironmentVariable('FIREBIRD', PChar(FEmbed));
  for var F: string in TDirectory.GetFiles(ExtractFileDir(FBin)) do
    if SameText(ExtractFileExt(F), '.dll') or SameText(ExtractFileName(F), 'drag-lint.exe') then
      TFile.Copy(F, TPath.Combine(FEmbed, ExtractFileName(F)), True);
  FBin:= TPath.Combine(FEmbed, 'drag-lint.exe');
  LiveBackup;
  Folders;
  ListAndPurge;
  OtherDatabase;
  Tail;
end;

procedure TDLT4fs9RepoCliBackupTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var OldFb: string:= GetEnvironmentVariable('FIREBIRD');
  var OldLocal: string:= GetEnvironmentVariable('LOCALAPPDATA');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-repobk');
  try
    var Script: TBackupScript:= TBackupScript.Create(FRec, Fx);
    try
      FNoFirebird:= not Script.Execute;
    finally
      Script.Free;
    end;
  finally
    SetEnvironmentVariable('FIREBIRD', (if OldFb = '' then nil else PChar(OldFb)));
    SetEnvironmentVariable('LOCALAPPDATA', PChar(OldLocal));
    SetEnvironmentVariable('DLBK_FAR', nil);
    Fx.Free;
  end;
end;

procedure TDLT4fs9RepoCliBackupTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9RepoCliBackupTest.T1RepoCliBackupCheck(const pId: string);
begin
  if FNoFirebird and (IndexStr(pId.Substring(0, 3), PostEmbed) >= 0) then  // dl:ok magic-literal@0ed3 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
  begin
    Assert.Pass('SKIP C3-C6 no Firebird 4 on this machine (the runner prints SKIP for its live section)');
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

procedure RegisterIds;
begin
  var Ids: TArray<string>:= ['C1a --repo with --connection -> exit 1', 'C1b a bad --verify -> exit 1', 'C1c another machine -> exit 1, no password',
    'C1d purge without a usable --keep -> exit 1', 'C1e nothing of it wrote a list', 'C2 without --connection it is the text backup of the repository'];
  var N: Integer:= 0;
  for var A: TArray<string> in C7Lines('.', '.\x.dlrepo') do
  begin
    Inc(N);
    Ids:= Ids + [C7Label(N, A, '.')];
  end;
  Ids:= Ids + ['C7z control: the text backup with its own flags, twice over the same file', 'C3a a verified backup beside the database, the total printed, no password',
    'C3b only database and backup are in the folder', 'C3c --json, quick', 'C3d no password in the list', 'C3e DropDatabase in --connection -> exit 1, the database is still there',
    'C4a the backupDir of the project', 'C4b --backup-dir wins', 'C5a list --json', 'C5b a modified file shows as changed; the foreign one is not listed',
    'C6a dry run: nothing deleted, nothing written', 'C6y --apply without --connection -> exit 1, nothing deleted', 'C5c list --connection: the backups of that database',
    'C6b --dry-run wins over --apply', 'C6c --apply: the newest stays, the modified one is skipped, the old quick one goes, the newest verified one stays',
    'C6x M2: both backups of the other database are still there', 'C6w control: with its own connection the older one goes; no password printed',
    'C1f a variable that names another machine -> exit 1', 'C1g a key given twice -> exit 1',
    'C1h Q15: --json on the text backup: an error that says --json is not supported, without a word about --repo; nothing written', 'C6d the foreign file and the database are untouched'];
  TC4Registry.Add('T1RepoCliBackupCheck', Ids);
end;

initialization
  RegisterIds;
  TDUnitX.RegisterTestFixture(TDLT4fs9RepoCliBackupTest);

end.
