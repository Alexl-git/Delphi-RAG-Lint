unit DLT.Ps2602b.PipemodParadox;

/// <summary>Twin of run_pipemod_paradox.ps1, everything but its memory step: builds PdxTests.exe and dl-data-paradox.exe (Win32), checks the committed fixture against fixture.json, runs the in-process driver tests, drives the module out of process over stdio (protocol dl-data 1), reads referenced blobs, meets an exclusively held table, uses the standalone CLI, and holds that no run changed a source file.</summary>
/// <remarks>Same checks, order and names as the runner; numbers it printed into a name are left out. BDE never opens the committed tables: every step works on a copy in the scratch folder. SKIP only without a 32-bit BDE, or while a foreign program uses it (DLT.BdeGate) (the runner's exit 77). The 2,000,000-row memory step is DLT.Ps2602b.PipemodParadoxMem. Category ps2602b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_pipemod_paradox.ps1 twin, steps 1 to 6.</summary>
  [TestFixture]
  [Category('ps2602b')]
  TDLPs2602bPipemodParadoxTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check name, as the runner prints it.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2602bPipemodParadoxCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.Diagnostics,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.BdeGate,
  DLT.Process,
  DLT.Ps2602b.Common,
  DLT.Ps2602b.Pdx,
  DLT.WorkDir;

const
  EXPECTED_PASS = 86;
  MIN_FIXTURE_FILES = 6;
  MACHINE_I386 = $14C;
  PE_OFFSET_AT = $3C;
  BIG_BLOB = 5 * 1024 * 1024;
  SMALL_BLOB = 70_000;
  HOLD_WAIT_MS = 30_000;
  HOLD_POLL_MS = 250;
  EXIT_WARNINGS = 1;
  EXIT_REFUSED = 2;
  CLOSE_MSG = '{"t":"close"}';
  E_OPEN = 'E_OPEN';
  E_READ_ONLY = 'E_READ_ONLY';
  CHECKS: array[0..44] of string = (
    'build PdxTests (Win32)',
    'build dl-data-paradox (Win32)',
    'module exe exists',
    'module exe is PE32 (machine i386)',
    'committed fixture = fixture.json (SHA-256 per file)',
    'committed fixture holds no file the descriptor does not name',
    'PdxTests in-process: exit 0, at least 86 passed',
    'OOP exit 0 after close',
    'OOP stdout holds frames only',
    'OOP hello kind paradox, bitness 32',
    'OOP hello caps = read order-by count-exact blob-stream field-meta (no write-new)',
    'OOP open write-new = E_READ_ONLY',
    'OOP opened read-only',
    'OOP list-tables = 6 tables',
    'OOP describe ALLTYPES 17 columns, key ID',
    'OOP read ALLTYPES (batch_rows 2) = 3 rows in 2 batches',
    'OOP read CP866 = 2 rows',
    'OOP W_FMTMEMO_RAW warning sent',
    'OOP count KEYLESS = 3',
    'OOP write-begin on read = E_READ_ONLY',
    'OOP PASSWD with a wrong password = E_OPEN (no prompt, module alive)',
    'OOP closed',
    'C-CRED canary password in no byte of stdout',
    'C-CRED canary password not on stderr',
    'C-TMP BDE net file inside job.tmp_dir',
    'BIGBLOB generated (5 MiB + 70,000 bytes in row 1)',
    'BIGBLOB read: exit 0, frames only, read-end rows 3',
    'BIGBLOB batch 0 blob 0: 5242880 bytes, bytes = the pattern',
    'BIGBLOB batch 0 blob 1: 70000 bytes, bytes = the pattern',
    'HOLD helper holds ALLTYPES exclusively',
    'HOLD own net file: describe of the held directory = E_OPEN with BDE text, module alive (exit 0)',
    'HOLD shared netdir: the held table = E_OPEN with BDE text',
    'HOLD shared netdir: another table of the directory still counts (3)',
    'CLI --caps --json = hello caps',
    'CLI list names ALLTYPES and KEYLESS',
    'CLI export exit 1 (done with the W_FMTMEMO_RAW warning)',
    'CLI export.json lists 3 tables, ALLTYPES 3 rows',
    'CLI KEYLESS.csv = header + c,a,b in physical order (CORE dialect: every field quoted)',
    'CLI CP866.csv holds the Cyrillic text as UTF-8',
    'CLI ALLTYPES.csv row 1 money / bcd / date / time / ts',
    'CLI a password inside --conn is refused (exit 2)',
    'CLI export into a non-empty folder is refused (exit 2)',
    'C-RO fixture copy: same SHA-256 per file, no file came or went (after OOP + CLI)',
    'C-RO positive control: one flipped byte IS detected',
    'the script reached its end');

type
  /// <summary>One run of the script; Check records the next id of CHECKS, so ids and steps stay in the same order.</summary>
  TPdxScript = class  // dl:ok high-response@f4ad -- REVIEWED 2026-12-24 PS26-02B: one step per section of the retired runner; the calls are its 45 checks
  strict private
    FRec: TC4Rec;
    FWork: string;
    FTests: string;
    FModule: string;
    FCopy: string;
    FConn: string;
    FCanary: string;
    FCaps: string;
    FBefore: string;
    procedure Check(pOk: Boolean; const pDetail: string);
    function P(const pName: string): string;
    function Tests(const pArgs: array of string): TDLProcResult;
    procedure Exes;
    procedure Fixture;
    procedure InProcess;
    procedure OutOfProcess;
    procedure JudgeOpen(pRun: TPdxRun);
    procedure JudgeReads(pRun: TPdxRun);
    procedure JudgeSecrets(pRun: TPdxRun);
    procedure BigBlobs;
    procedure JudgeBlob(pRun: TPdxRun; pBlob, pSize: Integer);
    procedure Held;
    procedure JudgeHeld(const pDir, pNet: string);
    procedure CommandLine;
    procedure JudgeExport(const pDir: string);
    procedure ReadOnlyProof;
  public
    /// <summary>Prepares the scratch folder.</summary>
    /// <param name="pRec">Recorder, owned by the caller.</param>
    constructor Create(pRec: TC4Rec);
    /// <summary>Drops the scratch folder.</summary>
    destructor Destroy; override;
    /// <summary>Runs every step.</summary>
    procedure Run;
  end;

/// <summary>The string elements of a JSON array, sorted and joined with commas ('' for a missing array).</summary>
function SortedList(pObj: TJSONObject; const pKey: string): string;
begin
  Result:= '';
  var Arr: TJSONArray;
  if not Assigned(pObj) or not pObj.TryGetValue<TJSONArray>(pKey, Arr) then
    Exit;
  var Items: TArray<string>:= [];
  for var V: TJSONValue in Arr do
    Items:= Items + [V.Value];
  TArray.Sort<string>(Items);
  Result:= string.Join(',', Items);
end;

/// <summary>Element count of a JSON array, -1 when it is missing.</summary>
function Count(pObj: TJSONObject; const pKey: string): Integer;
begin
  var Arr: TJSONArray;
  Result:= if Assigned(pObj) and pObj.TryGetValue<TJSONArray>(pKey, Arr) then Arr.Count else -1;
end;

/// <summary>An integer value of a JSON object, -1 when it is missing.</summary>
function Num(pObj: TJSONObject; const pKey: string): Int64;
begin
  Result:= if Assigned(pObj) then pObj.GetValue<Int64>(pKey, -1) else -1;
end;

{ TPdxScript }

constructor TPdxScript.Create(pRec: TC4Rec);
begin
  inherited Create;
  FRec:= pRec;
  FWork:= NewShortWork('ps2602bpdx');
  { a Paradox password has at most 15 characters: BDE refuses a longer one at AddPassword }
  FCanary:= 'Cnry' + TDLWorkDir.UniqueTag;
end;

destructor TPdxScript.Destroy;
begin
  TDLWorkDir.Drop(FWork);
  inherited;
end;

procedure TPdxScript.Check(pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[FRec.Count], pOk, pDetail);
end;

function TPdxScript.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

function TPdxScript.Tests(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(FTests, pArgs, FWork);
end;

procedure TPdxScript.Run;
begin
  Exes;
  Fixture;
  InProcess;
  OutOfProcess;
  BigBlobs;
  Held;
  CommandLine;
  ReadOnlyProof;
  Check(True, '');
end;

procedure TPdxScript.Exes;
begin
  var Exe: TPrivateExe:= TPdx.Tests;
  Check(Exe.Ok, Exe.Detail);
  FTests:= Exe.Path;
  Exe:= TPdx.Module;  // dl:ok split-variable@7af2 -- REVIEWED 2026-12-24 SELFLZ26: the result of the call above, asserted on the next line
  Check(Exe.Ok, Exe.Detail);
  FModule:= Exe.Path;
  Check(TFile.Exists(FModule), FModule);
  var Image: TBytes:= TFile.ReadAllBytes(FModule);
  var Header: Integer:= PInteger(@Image[PE_OFFSET_AT])^;
  var Machine: Word:= PWord(@Image[Header + SizeOf(Cardinal)])^;
  Check(Machine = MACHINE_I386, 'machine ' + IntToHex(Machine));
end;

procedure TPdxScript.Fixture;
begin
  var Tables: string:= TPath.Combine(TPdx.FixtureDir, 'tables');
  var Desc: TJSONObject:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(TPdx.FixtureDir, 'fixture.json')), False, True) as TJSONObject;
  try
    var Files: TJSONArray:= Desc.GetValue<TJSONArray>('files');
    var Bad: string:= '';
    for var V: TJSONValue in Files do
    begin
      var Path: string:= TPath.Combine(Tables, V.GetValue<string>('name'));
      if not TFile.Exists(Path) or not SameText(THashSHA2.GetHashStringFromFile(Path), V.GetValue<string>('sha256')) then
        Bad:= Bad + V.GetValue<string>('name') + ' ';  // dl:ok concat-in-loop@f76f -- REVIEWED 2026-12-24 PS26-02B: a few short items for a red check's text
    end;
    Check((Bad = '') and (Files.Count >= MIN_FIXTURE_FILES), Files.Count.ToString + ' files, wrong: ' + Bad);
    Check(Length(TDirectory.GetFiles(Tables)) = Files.Count, Length(TDirectory.GetFiles(Tables)).ToString + ' files on disk');
  finally
    Desc.Free;
  end;
  FCopy:= TPdx.CopyTables(P('fixture'));
  FConn:= '{"directory":' + TPdx.Quote(FCopy) + '}';
  FBefore:= TPdx.TreeHash(FCopy);
end;

procedure TPdxScript.InProcess;
begin
  var R: TDLProcResult:= Tests(['--run', TPdx.CopyTables(P('fixture-inproc')), P('inproc-tmp')]);
  var M: TMatch:= TRegEx.Match(R.StdOut, '^SUMMARY.*pass=(\d+)', [roMultiLine]);
  var Fails: string:= '';
  for var F: TMatch in TRegEx.Matches(R.StdOut, '^FAIL[^\r\n]*', [roMultiLine]) do
    Fails:= Fails + sLineBreak + F.Value;  // dl:ok concat-in-loop@dc66 -- REVIEWED 2026-12-24 PS26-02B: a few short items for a red check's text
  Check((R.ExitCode = 0) and M.Success and (M.Groups[1].Value.ToInteger >= EXPECTED_PASS), Format('exit=%d %s%s', [R.ExitCode, M.Value, Fails]));
end;

procedure TPdxScript.OutOfProcess;
begin
  var Tmp: string:= P('job');  // the job folder is the test's own scratch
  var WriteNew: string:= TPdx.Open(FConn, 'pdx-run', Tmp).Replace('"mode":"read"', '"mode":"write-new"');
  var Secret: string:= Format('{"directory":%s,"password":"%s"}', [TPdx.Quote(FCopy), FCanary]);
  var R: TPdxRun:= TPdxRun.Create(FModule, FWork, [
    TPdx.Hello,
    WriteNew,
    TPdx.Open(Secret, 'pdx-run', Tmp),
    '{"t":"list-tables"}',
    '{"t":"describe","table":"ALLTYPES"}',
    '{"t":"read","table":"ALLTYPES","order_by":["ID"],"batch_rows":2}',
    '{"t":"read","table":"CP866"}',
    '{"t":"count","table":"KEYLESS"}',
    '{"t":"write-begin","table":"ALLTYPES","columns":[]}',
    '{"t":"describe","table":"PASSWD"}',
    CLOSE_MSG]);
  try
    JudgeOpen(R);
    JudgeReads(R);
    JudgeSecrets(R);
  finally
    R.Free;
  end;
  Check(TFile.Exists(TPath.Combine(Tmp, 'bde-net\PDOXUSRS.NET')), Tmp);
end;

procedure TPdxScript.JudgeOpen(pRun: TPdxRun);
begin
  Check(pRun.Code = 0, pRun.Dump);
  Check(not pRun.Noise and (Length(pRun.Out) > 0), pRun.Dump);
  var Hello: TJSONObject:= pRun.Msg('hello');
  Check(Assigned(Hello) and (Hello.GetValue<string>('kind', '') = 'paradox') and (Num(Hello, 'bitness') = 32), pRun.Dump);
  FCaps:= SortedList(Hello, 'caps');
  Check(FCaps = 'blob-stream,count-exact,field-meta,order-by,read', FCaps);
  Check(pRun.Error(2, 'code') = E_READ_ONLY, pRun.Dump);
  var Opened: TJSONObject:= pRun.Msg('opened');
  Check(Assigned(Opened) and Opened.GetValue<Boolean>('read_only', False), pRun.Dump);
end;

procedure TPdxScript.JudgeReads(pRun: TPdxRun);
const
  ID_WRITE_BEGIN = 9;
  ID_PASSWD = 10;
  ALLTYPES_COLUMNS = 17;
begin
  Check(Count(pRun.Msg('tables'), 'tables') = 6, pRun.Dump);
  var Described: TJSONObject:= pRun.Msg('described');
  Check((Count(Described, 'columns') = ALLTYPES_COLUMNS) and (SortedList(Described, 'key') = 'ID'), pRun.Dump);
  var AllTypes: TJSONObject:= pRun.Msg('read-end');
  Check((Num(AllTypes, 'rows') = 3) and (Num(AllTypes, 'batches') = 2), pRun.Dump);
  Check(Num(pRun.Msg('read-end', 1), 'rows') = 2, pRun.Dump);
  Check(pRun.Warnings('W_FMTMEMO_RAW') = 1, pRun.Dump);
  Check(Num(pRun.Msg('counted'), 'rows') = 3, pRun.Dump);
  Check(pRun.Error(ID_WRITE_BEGIN, 'code') = E_READ_ONLY, pRun.Dump);
  Check(pRun.Error(ID_PASSWD, 'code') = E_OPEN, pRun.Dump);
  Check(Assigned(pRun.Msg('closed')) and not Assigned(pRun.Msg('closed', 1)), pRun.Dump);
end;

procedure TPdxScript.JudgeSecrets(pRun: TPdxRun);
begin
  Check(not TEncoding.ANSI.GetString(pRun.Out).Contains(FCanary), 'stdout holds the password');
  Check(not pRun.Err.Contains(FCanary), 'stderr holds the password');
end;

{ two referenced blobs in ONE row, so the driver reopens BDE blobs one at a time }
procedure TPdxScript.BigBlobs;
begin
  var Dir: string:= P('blob');
  var Made: TDLProcResult:= Tests(['--make-blob', Dir, P('blob-tmp')]);
  Check((Made.ExitCode = 0) and TDirectory.Exists(Dir), Made.Both);
  var R: TPdxRun:= TPdxRun.Create(FModule, FWork, [
    TPdx.Hello,
    TPdx.Open('{"directory":' + TPdx.Quote(Dir) + '}', 'pdx-run', P('job')),  // dl:ok path-traversal@6e74 -- REVIEWED 2026-12-24 PS26-02B: a JSON message; its paths are the test's own scratch folders
    '{"t":"read","table":"BIGBLOB","order_by":["ID"]}',
    CLOSE_MSG]);
  try
    Check((R.Code = 0) and not R.Noise and (Num(R.Msg('read-end'), 'rows') = 3), R.Dump);
    JudgeBlob(R, 0, BIG_BLOB);
    JudgeBlob(R, 1, SMALL_BLOB);
  finally
    R.Free;
  end;
end;

procedure TPdxScript.JudgeBlob(pRun: TPdxRun; pBlob, pSize: Integer);
begin
  var Parts: Integer;
  var Got: TBytes:= pRun.Blob(0, pBlob, Parts);
  var Same: Boolean:= (Length(Got) = pSize) and CompareMem(Got, TPdx.Pattern(pSize), pSize);
  Check(Same and (Parts >= 1), Format('%d bytes in %d frame(s)', [Length(Got), Parts]));
end;

{ a table another application holds EXCLUSIVELY: a named E_OPEN with BDE's text, never a retry. The holder is a second BDE
  program, so both connections allow it (DLT.Ps2602b.ShortRead tests the refusal) }
procedure TPdxScript.Held;
begin
  var Dir: string:= TPdx.CopyTables(P('hold'));
  var Net: string:= P('hold-net');
  var Ready: string:= P('hold.ready');
  var Holder: TDLAsyncProcess:= TDLAsyncProcess.Start(FTests, ['--hold', Dir, Net, 'ALLTYPES.DB', Ready, '120000'], FWork);
  try
    var Sw: TStopwatch:= TStopwatch.StartNew;
    while not TFile.Exists(Ready) and Holder.Running and (Sw.ElapsedMilliseconds < HOLD_WAIT_MS) do
      Sleep(HOLD_POLL_MS);
    Check(TFile.Exists(Ready), 'exit=' + Holder.ExitCode.ToString + ' ' + Holder.StdOutSoFar);
    JudgeHeld(Dir, Net);
  finally
    Holder.Free;  { kills the helper }
  end;
end;

procedure TPdxScript.JudgeHeld(const pDir, pNet: string);
const
  ID_DESCRIBE = 3;
  DESCRIBE = '{"t":"describe","table":"ALLTYPES"}';
begin
  var Own: TPdxRun:= TPdxRun.Create(FModule, FWork, [
    TPdx.Hello,
    TPdx.Open('{"directory":' + TPdx.Quote(pDir) + ',"other-bde":"allow"}', 'hold-a', P('hold-job-a')),  // dl:ok path-traversal@418e -- REVIEWED 2026-12-24 PS26-02B: a JSON message; its paths are the test's own scratch folders
    DESCRIBE,
    CLOSE_MSG]);
  try
    Check((Own.Error(ID_DESCRIBE, 'code') = E_OPEN) and (Own.Error(ID_DESCRIBE, 'native') <> '') and (Own.Code = 0), Own.Dump);
  finally
    Own.Free;
  end;
  var Shared: TPdxRun:= TPdxRun.Create(FModule, FWork, [
    TPdx.Hello,
    TPdx.Open(Format('{"directory":%s,"netdir":%s,"other-bde":"allow"}', [TPdx.Quote(pDir), TPdx.Quote(pNet)]), 'hold-b', P('hold-job-b')),
    DESCRIBE,
    '{"t":"count","table":"KEYLESS"}',
    CLOSE_MSG]);
  try
    Check((Shared.Error(ID_DESCRIBE, 'code') = E_OPEN) and (Shared.Error(ID_DESCRIBE, 'native') <> ''), Shared.Dump);
    Check(Num(Shared.Msg('counted'), 'rows') = 3, Shared.Dump);
  finally
    Shared.Free;
  end;
end;

procedure TPdxScript.CommandLine;
begin
  var R: TDLProcResult:= TDLProcess.Run(FModule, ['--caps', '--json'], FWork);
  var Caps: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    var List: string:= if Caps is TJSONObject then SortedList(TJSONObject(Caps), 'caps') else '';
    Check((List <> '') and (List = FCaps), R.Both);
  finally
    Caps.Free;
  end;
  var ConnFile: string:= P('conn.json');
  TFile.WriteAllText(ConnFile, FConn, TEncoding.ASCII);
  R:= TDLProcess.Run(FModule, ['list', '--conn-file', ConnFile], FWork);
  Check((R.ExitCode = 0) and R.StdOut.Contains('ALLTYPES') and R.StdOut.Contains('KEYLESS'), R.Both);
  var Dir: string:= P('export');
  R:= TDLProcess.Run(FModule, ['export', '--conn-file', ConnFile, '--table', 'ALLTYPES', '--table', 'KEYLESS', '--table', 'CP866', '--out', Dir], FWork);
  Check(R.ExitCode = EXIT_WARNINGS, 'exit=' + R.ExitCode.ToString + ' ' + R.Both);
  JudgeExport(Dir);
  R:= TDLProcess.Run(FModule, ['list', '--conn', Format('{"directory":%s,"password":"%s"}', [TPdx.Quote(FCopy), FCanary])], FWork);
  Check(R.ExitCode = EXIT_REFUSED, 'exit=' + R.ExitCode.ToString + ' ' + R.Both);
  R:= TDLProcess.Run(FModule, ['export', '--conn-file', ConnFile, '--out', Dir], FWork);
  Check(R.ExitCode = EXIT_REFUSED, 'exit=' + R.ExitCode.ToString + ' ' + R.Both);
end;

/// <summary>Text of an exported file, '' when it is missing.</summary>
function Exported(const pDir, pName: string): string;
begin
  var Path: string:= TPath.Combine(pDir, pName);
  Result:= if TFile.Exists(Path) then TFile.ReadAllText(Path, TEncoding.UTF8) else '';
end;

procedure TPdxScript.JudgeExport(const pDir: string);
const
  CYRILLIC = #$041F#$0440#$0438#$0432#$0435#$0442;
  VALUES: array[0..4] of string = (',"12.3400",', ',"1234.5678",', ',"2024-02-29",', ',"13:45:30.250",', ',"1999-12-31 23:59:59.500",');
begin
  var Text: string:= Exported(pDir, 'export.json');
  var Json: TJSONValue:= TJSONObject.ParseJSONValue(Text);
  try
    var Rows: Int64:= -1;
    var Tables: TJSONArray;
    var Three: Boolean:= Assigned(Json) and Json.TryGetValue<TJSONArray>('tables', Tables) and (Tables.Count = 3);
    if Three then
      for var T: TJSONValue in Tables do
        if T.GetValue<string>('name', '') = 'ALLTYPES' then
          Rows:= T.GetValue<Int64>('rows', -1);
    Check(Three and (Rows = 3), Text);
  finally
    Json.Free;
  end;
  Text:= Exported(pDir, 'KEYLESS.csv');
  Check(Text.Replace(#13, '') = '"NAME","N"'#10'"c","3"'#10'"a","1"'#10'"b","2"'#10, Text);
  Text:= Exported(pDir, 'CP866.csv');
  Check(Text.Contains(CYRILLIC), Text);
  Text:= Exported(pDir, 'ALLTYPES.csv');
  var Missing: string:= '';
  for var V: string in VALUES do
    if not Text.Contains(V) then
      Missing:= Missing + V + ' ';  // dl:ok concat-in-loop@9b87 -- REVIEWED 2026-12-24 PS26-02B: a few short items for a red check's text
  Check(Missing = '', 'missing ' + Missing + 'in ' + Text);
end;

procedure TPdxScript.ReadOnlyProof;
begin
  var After: string:= TPdx.TreeHash(FCopy);
  Check(After = FBefore, 'before:' + sLineBreak + FBefore + sLineBreak + 'after:' + sLineBreak + After);
  var Control: string:= TPdx.CopyTables(P('fixture-ctl'));
  var Victim: string:= TPath.Combine(Control, 'KEYLESS.DB');
  var Bytes: TBytes:= TFile.ReadAllBytes(Victim);
  Bytes[High(Bytes)]:= Bytes[High(Bytes)] xor High(Byte);
  TFile.WriteAllBytes(Victim, Bytes);
  Check(TPdx.TreeHash(Control) <> FBefore, 'the hash did not see the flipped byte');
end;

/// <summary>CHECKS as a dynamic array.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var Id: string in CHECKS do
    Result:= Result + [Id];
end;

procedure TDLPs2602bPipemodParadoxTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if not TPdx.HasBde then
  begin
    Rest(FRec, Ids, True, 'SKIP: no 32-bit BDE installed');
    Exit;
  end;
  var Why: string;
  var Gate: IBdeGate:= TDLBdeGate.Enter(Why);
  if not Assigned(Gate) then
  begin
    Rest(FRec, Ids, True, Why);
    Exit;
  end;
  var S: TPdxScript:= TPdxScript.Create(FRec);
  try
    try
      S.Run;
    except
      on E: Exception do  { the runner's catch: every check not reached turns red with the reason }
        Rest(FRec, Ids, False, 'the script stopped: ' + E.ClassName + ': ' + E.Message);
    end;
  finally
    S.Free;
  end;
end;

procedure TDLPs2602bPipemodParadoxTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2602bPipemodParadoxTest.TPs2602bPipemodParadoxCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2602bPipemodParadoxCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLPs2602bPipemodParadoxTest);

end.
