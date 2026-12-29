unit DLT.Ps2509.PipemodHost;

/// <summary>Twin of run_v167_PIPEMOD_host.ps1 (1.67 lane PIPEMOD-HOST): the host side of the data modules (SPEC-PIPEMOD sections 4, 5.1, 5.2, 5.6, 10), `drag-lint data modules / probe / list / export / resume / discard` driven against dl-data-fake.exe (source) and dl-data-csv.exe (sink) in a private engine folder.</summary>
/// <remarks>Same 43 checks as the runner, one test each, the runner's labels: H-HELP 1-4, H-MOD 1-9, H-LIST 1-3, H-CRED 1-3, H-DRY 1-3, H-EXP 1-7, H-NEW 1-3, H-KILL-MOD 1-3, H-KILL-HOST 1-5, H-DISC 1-3. The whole script runs once in [SetupFixture] against TPmKit's private engine folder (DLT.Ps2509.PmKit documents the inputs; missing inputs SKIP as the runner's exit 77). Every negative assertion keeps its positive control. Waits are bounded (60 s). Category ps2509.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.Ps2509.PmKit;

type
  /// <summary>run_v167_PIPEMOD_host.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2509')]
  TDLPs2509PipemodHostTest = class
  strict private
    FRec: TC4Rec;
    FKit: TPmKit;
    FConn: string;
    FOutRef: string;
    FOutEmpty: string;
    FRefChain: string;
    FEngineVersion: string;
    class function SameFiles(const pDirA, pDirB: string; const pTables: array of string): Boolean;
    procedure GroupHelp;
    procedure GroupMod;
    procedure GroupList;
    procedure GroupCred;
    procedure GroupDry;
    procedure GroupExp;
    procedure GroupNew;
    procedure GroupKillMod;
    procedure GroupKillHost;
    procedure GroupDisc;
  public
    /// <summary>Runs the whole script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the kit and the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2509PipemodHostCheck(const pId: string);
  end;

implementation

uses
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.StrUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.WorkDir;

const
  ALL_TABLES = 'ALLTYPES,NOKEY,UNICODE,EMPTY,BIGBLOB';
  FIVE_TABLES: array[0..4] of string = ('ALLTYPES', 'NOKEY', 'UNICODE', 'EMPTY', 'BIGBLOB');
  TWO_TABLES: array[0..1] of string = ('ALLTYPES', 'NOKEY');
  DIE_AT_BATCH = 3;
  EXPECTED_BATCHES = 8;
  EXPECTED_ROWS = 50;
  CHAIN_LEN = 64;
  CANARY_LEN = 8;
  SOURCE_AND_SINK = 2;
  NOKEY_ROWS = 5;
  FAKE_FAULT_OLD = '{"module_version":"0.9.0-old"}';
  FAKE_FAULT_PROTOCOL = '{"protocol":"future"}';
  FAKE_FAULT_NOISE = '{"stdout_noise":true}';
  FAKE_FAULT_SLOW = '{"hello_ms":7000}'; { longer than the 5 s of 2.11 }
  HOST_WAIT_MS = 60000;
  POLL_MS = 200;
  SETTLE_MS = 10000;
  EXIT_USAGE = 2;
  EXIT_FLAG = 3;
  PROTOCOL_ONE = 1;
  BITNESS_64 = 64;
  ALLTYPES_ROWS_BEFORE_DIE = 21;
  NOKEY_COLS = 2;
  H_ID: array[0..43] of string = (
    'H-HELP.1', 'H-HELP.2', 'H-HELP.3', 'H-HELP.4',
    'H-MOD.1', 'H-MOD.2', 'H-MOD.3', 'H-MOD.4', 'H-MOD.5', 'H-MOD.6', 'H-MOD.7', 'H-MOD.8', 'H-MOD.9', 'H-MOD.10',
    'H-LIST.1', 'H-LIST.2', 'H-LIST.3',
    'H-CRED.1', 'H-CRED.2', 'H-CRED.3',
    'H-DRY.1', 'H-DRY.2', 'H-DRY.3',
    'H-EXP.1', 'H-EXP.2', 'H-EXP.3', 'H-EXP.4', 'H-EXP.5', 'H-EXP.6', 'H-EXP.7',
    'H-NEW.1', 'H-NEW.2', 'H-NEW.3',
    'H-KILL-MOD.1', 'H-KILL-MOD.2', 'H-KILL-MOD.3',
    'H-KILL-HOST.1', 'H-KILL-HOST.2', 'H-KILL-HOST.3', 'H-KILL-HOST.4', 'H-KILL-HOST.5',
    'H-DISC.1', 'H-DISC.2', 'H-DISC.3');

/// <summary>The row of an array of table objects whose "table" is pName.</summary>
function TableOf(pObj: TJSONObject; const pName: string): TJSONObject;
begin
  Result:= nil;
  for var T: TJSONObject in JItems(pObj, 'tables') do
  begin
    if JStr(T, 'table') = pName then Exit(T);  // dl:ok string-equality-comparison@0f3c -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  end;
end;

/// <summary>Count of table rows of pObj whose status is pStatus.</summary>
function CountStatus(pObj: TJSONObject; const pStatus: string): Integer;
begin
  Result:= 0;
  for var T: TJSONObject in JItems(pObj, 'tables') do
  begin
    if JStr(T, 'status') = pStatus then  // dl:ok string-equality-comparison@add3 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
    begin
      Inc(Result);
    end;
  end;
end;

function WordCount(const pWords: TArray<string>; const pWord: string): Integer;
begin
  Result:= 0;
  for var W: string in pWords do
  begin
    if W = pWord then  // dl:ok string-equality-comparison@ed8c -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
    begin
      Inc(Result);
    end;
  end;
end;

function Last(const pWords: TArray<string>): string;
begin
  Result:= if Length(pWords) = 0 then '' else pWords[High(pWords)];
end;

function Both(const pR: TDLProcResult): string;
begin
  Result:= pR.StdOut + pR.StdErr;
end;

function Detail(const pR: TDLProcResult): string;
begin
  Result:= 'code=' + IntToStr(pR.ExitCode) + ' out=' + pR.StdOut + ' err=' + pR.StdErr;
end;

class function TDLPs2509PipemodHostTest.SameFiles(const pDirA, pDirB: string; const pTables: array of string): Boolean;
begin
  Result:= True;
  for var T: string in pTables do
  begin
    if B64Of(TPath.Combine(pDirA, T + '.csv')) <> B64Of(TPath.Combine(pDirB, T + '.csv')) then
    begin
      Result:= False;
    end;
  end;
end;

procedure TDLPs2509PipemodHostTest.GroupHelp;
begin
  var R: TDLProcResult:= FKit.Run(['data', '--help']);
  FRec.Add('H-HELP.1', (R.ExitCode = 0) and Rx(R.StdOut, 'data export') and Rx(R.StdOut, 'data resume'), 'code=' + IntToStr(R.ExitCode));
  var R2: TDLProcResult:= FKit.Run(['data', 'modules', '--bogus']);
  FRec.Add('H-HELP.2', (R2.ExitCode = EXIT_FLAG) and Rx(R2.StdErr, 'unknown-flag') and Rx(R2.StdErr, 'unknown option --bogus for data'), Detail(R2));  // dl:ok string-equality-comparison@c804 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  var R3: TDLProcResult:= FKit.Run(['data', 'frobnicate']);
  FRec.Add('H-HELP.3', (R3.ExitCode = EXIT_USAGE) and Rx(R3.StdErr, 'unknown data sub-verb "frobnicate"'), 'code=' + IntToStr(R3.ExitCode));  // dl:ok string-equality-comparison@a17c -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  var R4: TDLProcResult:= FKit.Run(['data', 'probe', '--kind', '..\..\evil']);
  FRec.Add('H-HELP.4', (R4.ExitCode = EXIT_USAGE) and Rx(R4.StdErr, '--kind takes a module kind'), Detail(R4));  // dl:ok string-equality-comparison@5292 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
end;

procedure TDLPs2509PipemodHostTest.GroupMod;
begin
  var R: TDLProcResult:= FKit.Run(['data', 'modules', '--json']);
  var Root: TJSONObject:= FKit.Obj(R.StdOut);
  var Fake: TArray<TJSONObject>:= nil;
  var Csv: TArray<TJSONObject>:= nil;
  for var M: TJSONObject in JItems(Root, 'modules') do
  begin
    if JStr(M, 'kind') = 'fake' then  // dl:ok string-equality-comparison@9dd6 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
    begin
      Fake:= Fake + [M];
    end;
    if JStr(M, 'kind') = 'csv' then  // dl:ok string-equality-comparison@2c91 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
    begin
      Csv:= Csv + [M];
    end;
  end;
  var Ready: Boolean:= (Length(Fake) = 1) and (Length(Csv) = 1);
  var Usable: Boolean:= Ready and JBool(Fake[0], 'usable') and JBool(Csv[0], 'usable');
  FRec.Add('H-MOD.1', (R.ExitCode = 0) and Usable and (JStr(Fake[0], 'rule') = 'modules') and JBool(Fake[0], 'used'), Detail(R));  // dl:ok string-equality-comparison@3c83 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  var Caps: Boolean:= False;
  if Ready and (Fake[0].GetValue('caps') is TJSONArray) then
  begin
    for var C: TJSONValue in TJSONArray(Fake[0].GetValue('caps')) do
    begin
      if C.Value = 'read' then  // dl:ok string-equality-comparison@d60d -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
      begin
        Caps:= True;
      end;
    end;
  end;
  FRec.Add('H-MOD.2', Ready and (JStr(Fake[0], 'version') = FEngineVersion) and (JInt(Fake[0], 'protocol') = PROTOCOL_ONE) and (JInt(Fake[0], 'bitness') = BITNESS_64) and Caps, 'engine=' + FEngineVersion + ' out=' + R.StdOut);  // dl:ok string-equality-comparison@0979 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  var R2: TDLProcResult:= FKit.Run(['data', 'probe', '--kind', 'fake']);
  FRec.Add('H-MOD.3', (R2.ExitCode = 0) and Rx(R2.StdOut, 'probe fake OK'), Detail(R2));
  var R3: TDLProcResult:= FKit.Run(['data', 'probe', '--kind', 'nosuch']);
  FRec.Add('H-MOD.4', (R3.ExitCode = EXIT_USAGE) and Rx(R3.StdErr, 'REFUSED E_MODULE_MISSING nosuch'), Detail(R3));  // dl:ok string-equality-comparison@12a6 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  FKit.SetFaults(FAKE_FAULT_OLD);
  var R4: TDLProcResult:= FKit.Run(['data', 'probe', '--kind', 'fake']);
  FRec.Add('H-MOD.5', (R4.ExitCode = EXIT_USAGE) and Rx(R4.StdErr, 'E_MODULE_VERSION'), Detail(R4));  // dl:ok string-equality-comparison@c07c -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  var FakeExe: string:= TPath.Combine(FKit.Scratch, 'eng\modules\dl-data-fake.exe');
  var Manifest: string:= TPath.Combine(FKit.Scratch, 'manifest.json');
  TFile.WriteAllText(Manifest, '{"data":{"modules":{"fake":"' + FakeExe.Replace('\', '\\') + '"}}}');
  FKit.SetManifest(Manifest);
  var R5: TDLProcResult:= FKit.Run(['data', 'probe', '--kind', 'fake']);
  FRec.Add('H-MOD.6', (R5.ExitCode = 0) and Rx(R5.StdOut, 'warning: module version 0.9.0-old'), Detail(R5));
  FKit.SetFaults('');
  var R6: TDLProcResult:= FKit.Run(['data', 'modules', '--json']);
  var Both2: TArray<TJSONObject>:= nil;
  for var M: TJSONObject in JItems(FKit.Obj(R6.StdOut), 'modules') do
  begin
    if JStr(M, 'kind') = 'fake' then  // dl:ok string-equality-comparison@9dd6 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
    begin
      Both2:= Both2 + [M];
    end;
  end;
  FRec.Add('H-MOD.7', (Length(Both2) = 2) and (JStr(Both2[0], 'rule') = 'manifest') and JBool(Both2[0], 'used') and not JBool(Both2[1], 'used'), 'out=' + R6.StdOut);  // dl:ok string-equality-comparison@f424 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  FKit.SetManifest('');
  FKit.SetFaults(FAKE_FAULT_PROTOCOL);
  var R7: TDLProcResult:= FKit.Run(['data', 'probe', '--kind', 'fake']);
  FRec.Add('H-MOD.8', (R7.ExitCode = EXIT_USAGE) and Rx(R7.StdErr, 'E_PROTOCOL_VERSION') and Rx(R7.StdErr, 'dl-data-fake.exe'), Detail(R7));  // dl:ok string-equality-comparison@8ac6 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  FKit.SetFaults(FAKE_FAULT_NOISE);
  var R8: TDLProcResult:= FKit.Run(['data', 'probe', '--kind', 'fake']);
  FRec.Add('H-MOD.9', (R8.ExitCode = EXIT_USAGE) and Rx(R8.StdErr, 'E_PROTOCOL'), Detail(R8));  // dl:ok string-equality-comparison@7120 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  FKit.SetFaults(FAKE_FAULT_SLOW);
  var R9: TDLProcResult:= FKit.Run(['data', 'probe', '--kind', 'fake']);
  FRec.Add('H-MOD.10', (R9.ExitCode = 0) and Rx(R9.StdOut, 'probe fake OK'), 'a module that starts slowly is waited for: ' + Detail(R9));
  FKit.SetFaults('');
end;

procedure TDLPs2509PipemodHostTest.GroupList;
begin
  var R: TDLProcResult:= FKit.Run(['data', 'list', '--kind', 'fake', '--conn-file', FConn, '--json']);
  var Found: TArray<string>:= nil;
  for var T: TJSONObject in JItems(FKit.Obj(R.StdOut), 'tables') do
  begin
    Found:= Found + [JStr(T, 'name')];
  end;
  var Names: string:= '|' + string.Join('|', Found) + '|';
  FRec.Add('H-LIST.1', (R.ExitCode = 0) and Names.Contains('|ALLTYPES|') and Names.Contains('|NOKEY|') and Names.Contains('|UNSUP|'), Detail(R));
  var R2: TDLProcResult:= FKit.Run(['data', 'list', '--kind', 'fake', '--conn-file', FConn, '--describe', 'NOKEY', '--json']);
  var D: TJSONObject:= FKit.Obj(R2.StdOut);
  FRec.Add('H-LIST.2', (R2.ExitCode = 0) and (JCount(D, 'columns') = NOKEY_COLS) and (JCount(D, 'key') = 0), Detail(R2));  // dl:ok string-equality-comparison@2a5a -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  var R3: TDLProcResult:= FKit.Run(['data', 'list', '--kind', 'fake']);
  FRec.Add('H-LIST.3', (R3.ExitCode = EXIT_USAGE) and Rx(R3.StdErr, 'give the connection with --conn-file'), 'code=' + IntToStr(R3.ExitCode));  // dl:ok string-equality-comparison@ab06 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
end;

procedure TDLPs2509PipemodHostTest.GroupCred;
begin
  var Canary: string:= 'Canary-Pw-' + Copy(TDLWorkDir.UniqueTag, 1, CANARY_LEN);
  var R: TDLProcResult:= FKit.Run(['data', 'list', '--kind', 'fake', '--conn', '{"password":"' + Canary + '"}']);
  FRec.Add('H-CRED.1', (R.ExitCode = EXIT_USAGE) and Rx(R.StdErr, 'no credential on the command line') and not Both(R).Contains(Canary), Detail(R));  // dl:ok string-equality-comparison@c5ae -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  var ConnPw: string:= FKit.WriteConn('conn-pw.json', '{"password":"' + Canary + '","leak_password":true}');
  var OutCred: string:= TPath.Combine(FKit.Scratch, 'o-cred');
  var R2: TDLProcResult:= FKit.Run(['data', 'export', '--kind', 'fake', '--conn-file', ConnPw, '--table', 'NOKEY', '--output', OutCred, '--apply', '--json', '--verbose']);
  var JobDir: string:= TPath.Combine(OutCred, '.dl-data-job');
  var JobLog: string:= TDLWorkDir.ReadShared(TPath.Combine(JobDir, 'job.log'));
  var JobFiles: string:= FKit.Journal(OutCred) + JobLog + TDLWorkDir.ReadShared(TPath.Combine(JobDir, 'job.json'));
  FRec.Add('H-CRED.2', (R2.ExitCode = 0) and not (Both(R2) + JobFiles).Contains(Canary), Detail(R2));
  FRec.Add('H-CRED.3', Rx(JobLog, 'connecting with password \*\*\*'), 'job.log has no scrubbed leak line');
end;

procedure TDLPs2509PipemodHostTest.GroupDry;
begin
  var OutDry: string:= TPath.Combine(FKit.Scratch, 'o-dry');
  var R: TDLProcResult:= FKit.Run(['data', 'export', '--kind', 'fake', '--conn-file', FConn, '--table', ALL_TABLES, '--output', OutDry, '--json']);
  var J: TJSONObject:= FKit.Obj(R.StdOut);
  FRec.Add('H-DRY.1', (R.ExitCode = 0) and (JCount(J, 'tables') = Length(FIVE_TABLES)) and (JInt(TableOf(J, 'ALLTYPES'), 'source_rows') = EXPECTED_ROWS) and not TDirectory.Exists(OutDry) and not TFile.Exists(OutDry), Detail(R));  // dl:ok string-equality-comparison@c5a0 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  var R2: TDLProcResult:= FKit.Run(['data', 'export', '--kind', 'fake', '--conn-file', FConn, '--table', 'UNSUP', '--output', OutDry, '--apply']);
  FRec.Add('H-DRY.2', (R2.ExitCode = EXIT_USAGE) and Rx(R2.StdErr, 'E_TYPE_UNSUPPORTED') and not TDirectory.Exists(OutDry), Detail(R2));  // dl:ok string-equality-comparison@b933 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  var R3: TDLProcResult:= FKit.Run(['data', 'export', '--kind', 'fake', '--conn-file', FConn, '--table', 'NOSUCH', '--output', OutDry]);
  FRec.Add('H-DRY.3', (R3.ExitCode = EXIT_USAGE) and Rx(R3.StdErr, 'E_TABLE') and Rx(R3.StdErr, 'NOSUCH'), Detail(R3));  // dl:ok string-equality-comparison@e871 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
end;

procedure TDLPs2509PipemodHostTest.GroupExp;
begin
  FOutRef:= TPath.Combine(FKit.Scratch, 'o-ref');
  var R: TDLProcResult:= FKit.Run(['data', 'export', '--kind', 'fake', '--conn-file', FConn, '--table', ALL_TABLES, '--output', FOutRef, '--batch-rows', '7', '--apply', '--json']);
  var J: TJSONObject:= FKit.Obj(R.StdOut);
  var Words: TArray<string>:= FKit.JournalWords(FOutRef);
  var All: TJSONObject:= TableOf(J, 'ALLTYPES');
  FRefChain:= JStr(All, 'chain');
  FRec.Add('H-EXP.1', (R.ExitCode = 0) and (CountStatus(J, 'done') = Length(FIVE_TABLES)), Detail(R));  // dl:ok string-equality-comparison@59ca -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  FRec.Add('H-EXP.2', (JInt(All, 'rows') = EXPECTED_ROWS) and (JInt(All, 'batches') = EXPECTED_BATCHES), 'rows=' + IntToStr(JInt(All, 'rows')) + ' batches=' + IntToStr(JInt(All, 'batches')));  // dl:ok string-equality-comparison@257c -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  FRec.Add('H-EXP.3', TFile.Exists(TPath.Combine(FOutRef, 'ALLTYPES.csv')) and TFile.Exists(TPath.Combine(FOutRef, 'BIGBLOB.csv')) and TFile.Exists(TPath.Combine(FOutRef, 'export.json')), FOutRef);
  var TablesBracketed: Boolean:= (WordCount(Words, 'TABLE-BEGIN') = Length(FIVE_TABLES)) and (WordCount(Words, 'TABLE-DONE') = Length(FIVE_TABLES));  // dl:ok string-equality-comparison@40b4 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  FRec.Add('H-EXP.4', (Length(Words) > 0) and (Words[0] = 'CREATED') and (WordCount(Words, 'MODULE') = SOURCE_AND_SINK) and TablesBracketed and (Last(Words) = 'EXPORTED'), string.Join(',', Words));  // dl:ok string-equality-comparison@700e -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  var Batches: TArray<string>:= nil;
  var Done: TArray<string>:= nil;
  for var Line: string in FKit.Journal(FOutRef).Split([#10]) do
  begin
    if Rx(Line, ' BATCH table=ALLTYPES ') then
    begin
      Batches:= Batches + [Line];
    end;
    if Rx(Line, ' TABLE-DONE table=ALLTYPES ') then
    begin
      Done:= Done + [Line];
    end;
  end;
  var ChainsAgree: Boolean:= (Length(Batches) = EXPECTED_BATCHES) and (Length(Done) > 0) and Batches[High(Batches)].Contains('chain=' + FRefChain) and Done[0].Contains('chain=' + FRefChain);  // dl:ok string-equality-comparison@05f1 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  FRec.Add('H-EXP.5', ChainsAgree and (Length(FRefChain) = CHAIN_LEN), 'batches=' + IntToStr(Length(Batches)) + ' chain=' + FRefChain);  // dl:ok string-equality-comparison@a1c2 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  FRec.Add('H-EXP.6', (JStr(J, 'verb') = 'export') and JBool(J, 'apply') and (JStr(J, 'job_id') <> '') and (JCount(J, 'modules') = SOURCE_AND_SINK), R.StdOut);  // dl:ok string-equality-comparison@ce77 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  var CsvText: string:= TDLWorkDir.ReadShared(TPath.Combine(FOutRef, 'NOKEY.csv'));
  var Rows: Integer:= 0;
  for var Line: string in CsvText.Split([#10]) do
  begin
    if Rx(Line, '^"?\d+"?,"?n\d') then
    begin
      Inc(Rows);
    end;
  end;
  FRec.Add('H-EXP.7', Rows = NOKEY_ROWS, CsvText);  // dl:ok string-equality-comparison@9dfc -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
end;

procedure TDLPs2509PipemodHostTest.GroupNew;
begin
  var R: TDLProcResult:= FKit.Run(['data', 'export', '--kind', 'fake', '--conn-file', FConn, '--table', 'NOKEY', '--output', FOutRef, '--apply']);
  FRec.Add('H-NEW.1', (R.ExitCode = EXIT_USAGE) and Rx(R.StdErr, 'E_TARGET_NOT_NEW') and (Last(FKit.JournalWords(FOutRef)) = 'EXPORTED'), Detail(R));  // dl:ok string-equality-comparison@01a2 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  FOutEmpty:= TPath.Combine(FKit.Scratch, 'o-empty');
  TDirectory.CreateDirectory(FOutEmpty);
  var R2: TDLProcResult:= FKit.Run(['data', 'export', '--kind', 'fake', '--conn-file', FConn, '--table', 'NOKEY', '--out', FOutEmpty, '--apply']);
  FRec.Add('H-NEW.2', (R2.ExitCode = 0) and TFile.Exists(TPath.Combine(FOutEmpty, 'NOKEY.csv')), Detail(R2));
  var R3: TDLProcResult:= FKit.Run(['data', 'resume', '--job-dir', FOutRef]);
  FRec.Add('H-NEW.3', (R3.ExitCode = EXIT_USAGE) and Rx(R3.StdErr, 'nothing to resume'), Detail(R3));  // dl:ok string-equality-comparison@e45a -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
end;

procedure TDLPs2509PipemodHostTest.GroupKillMod;
begin
  var OutKill: string:= TPath.Combine(FKit.Scratch, 'o-killmod');
  var ConnDie: string:= FKit.WriteConn('conn-die.json', '{"die_at_batch":' + IntToStr(DIE_AT_BATCH) + '}');
  var R: TDLProcResult:= FKit.Run(['data', 'export', '--kind', 'fake', '--conn-file', ConnDie, '--table', ALL_TABLES, '--output', OutKill, '--batch-rows', '7', '--apply']);
  var Jt: string:= FKit.Journal(OutKill);
  FRec.Add('H-KILL-MOD.1', (R.ExitCode = EXIT_USAGE) and Rx(R.StdErr, 'E_MODULE_DIED') and Rx(Jt, 'FAILED table=ALLTYPES rows_total=21 code=E_MODULE_DIED') and (FKit.BatchCount(OutKill) = DIE_AT_BATCH), Detail(R));  // dl:ok string-equality-comparison@5614 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  var R2: TDLProcResult:= FKit.Run(['data', 'resume', '--job-dir', OutKill, '--conn-file', FConn, '--json']);
  var J: TJSONObject:= FKit.Obj(R2.StdOut);
  FRec.Add('H-KILL-MOD.2', (R2.ExitCode = 0) and (JStr(TableOf(J, 'ALLTYPES'), 'status') = 'resumed') and Rx(FKit.Journal(OutKill), 'RESUMED table=ALLTYPES from_rows=' + IntToStr(ALLTYPES_ROWS_BEFORE_DIE)), Detail(R2));  // dl:ok string-equality-comparison@b5c6 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  FRec.Add('H-KILL-MOD.3', SameFiles(FOutRef, OutKill, FIVE_TABLES) and (JStr(TableOf(J, 'ALLTYPES'), 'chain') = FRefChain), 'files or chain differ');  // dl:ok string-equality-comparison@27cd -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
end;

procedure TDLPs2509PipemodHostTest.GroupKillHost;
begin
  var OutHost: string:= TPath.Combine(FKit.Scratch, 'o-killhost');
  var ConnSlow: string:= FKit.WriteConn('conn-slow.json', '{"slow_ms":100}');
  var Host: TDLAsyncProcess:= FKit.Start(['data', 'export', '--kind', 'fake', '--conn-file', ConnSlow, '--table', 'ALLTYPES,NOKEY', '--output', OutHost, '--batch-rows', '5', '--apply'], False);
  try
    FKit.WaitBatches(OutHost, Host, DIE_AT_BATCH);
    var R: TDLProcResult:= FKit.Run(['data', 'resume', '--job-dir', OutHost, '--conn-file', FConn]);
    FRec.Add('H-KILL-HOST.1', (R.ExitCode = EXIT_USAGE) and Rx(R.StdErr, 'E_JOB_RUNNING') and Rx(R.StdErr, 'pid ' + IntToStr(Host.ProcessId)), Detail(R));  // dl:ok string-equality-comparison@117e -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
    var Pids: TArray<Cardinal>:= FKit.ModulePids(OutHost);
    var Up: TArray<Cardinal>:= Alive(Pids);
    FRec.Add('H-KILL-HOST.2', (Length(Pids) = 2) and (Length(Up) = 2), 'pids=' + PidList(Pids) + ' alive=' + PidList(Up));
    Host.KillRoot;
    var Deadline: UInt64:= GetTickCount64 + SETTLE_MS;
    while (GetTickCount64 < Deadline) and (Length(Alive(Pids)) > 0) do
    begin
      Sleep(POLL_MS);
    end;
    Up:= Alive(Pids);
    FRec.Add('H-KILL-HOST.3', (Length(Pids) = 2) and (Length(Up) = 0), 'alive=' + PidList(Up));
    R:= FKit.Run(['data', 'resume', '--job-dir', TPath.Combine(OutHost, '.dl-data-job'), '--conn-file', FConn, '--json']);
    var OutRef5: string:= TPath.Combine(FKit.Scratch, 'o-ref5');
    var R5: TDLProcResult:= FKit.Run(['data', 'export', '--kind', 'fake', '--conn-file', FConn, '--table', 'ALLTYPES,NOKEY', '--output', OutRef5, '--batch-rows', '5', '--apply']);
    FRec.Add('H-KILL-HOST.4', (R.ExitCode = 0) and (R5.ExitCode = 0) and SameFiles(OutRef5, OutHost, TWO_TABLES), Detail(R));
    FRec.Add('H-KILL-HOST.5', Rx(FKit.Journal(OutHost), 'RESUMED table=ALLTYPES') and (Last(FKit.JournalWords(OutHost)) = 'EXPORTED'), string.Join(',', FKit.JournalWords(OutHost)));  // dl:ok string-equality-comparison@8f76 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  finally
    Host.Free;
  end;
end;

procedure TDLPs2509PipemodHostTest.GroupDisc;
begin
  var Foreign: string:= TPath.Combine(FKit.Scratch, 'o-foreign');
  TDirectory.CreateDirectory(Foreign);
  TFile.WriteAllText(TPath.Combine(Foreign, 'keep.txt'), 'not a job');
  var R: TDLProcResult:= FKit.Run(['data', 'discard', '--job-dir', Foreign]);
  FRec.Add('H-DISC.1', (R.ExitCode = EXIT_USAGE) and Rx(R.StdErr, 'E_NOT_A_JOB') and TFile.Exists(TPath.Combine(Foreign, 'keep.txt')), Detail(R));  // dl:ok string-equality-comparison@93ea -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  TFile.WriteAllText(TPath.Combine(FOutEmpty, 'notes.docx'), 'user file');
  var R2: TDLProcResult:= FKit.Run(['data', 'discard', '--job-dir', FOutEmpty]);
  FRec.Add('H-DISC.2', (R2.ExitCode = EXIT_USAGE) and Rx(R2.StdErr, 'notes.docx') and TFile.Exists(TPath.Combine(FOutEmpty, 'NOKEY.csv')), Detail(R2));  // dl:ok string-equality-comparison@8b95 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  var R3: TDLProcResult:= FKit.Run(['data', 'discard', '--job-dir', FOutRef]);
  FRec.Add('H-DISC.3', (R3.ExitCode = 0) and Rx(R3.StdOut, 'DISCARDED') and not TDirectory.Exists(FOutRef), Detail(R3));
end;

procedure TDLPs2509PipemodHostTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FKit:= TPmKit.Create('ps2509host');
  if FKit.Unusable(FRec, H_ID) then Exit;
  var V: TArray<string>:= FKit.Run(['--version']).StdOut.Trim.Split([#10]);
  FEngineVersion:= V[High(V)].Trim.Replace('drag-lint ', '');
  FConn:= FKit.WriteConn('conn.json', '{}');
  GroupHelp;
  GroupMod;
  GroupList;
  GroupCred;
  GroupDry;
  GroupExp;
  GroupNew;
  GroupKillMod;
  GroupKillHost;
  GroupDisc;
end;

procedure TDLPs2509PipemodHostTest.TearDownFixture;
begin
  FKit.Free;
  FRec.Free;
end;

procedure TDLPs2509PipemodHostTest.TPs2509PipemodHostCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2509PipemodHostCheck', H_ID);
  TDUnitX.RegisterTestFixture(TDLPs2509PipemodHostTest);

end.
