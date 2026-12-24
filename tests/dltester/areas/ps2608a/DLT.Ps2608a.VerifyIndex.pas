unit DLT.Ps2608a.VerifyIndex;

/// <summary>Twin of run_verify_index_guard.ps1: `verify-index` (LSP1-VERB, status internal) against a SCRIPTED fake DelphiLSP (tests\autotest\fixtures\lspproxy\LspStubServer.dpr, position-keyed script lines). Pins AC4 (--dry-run starts no server), AC2 (determinism), AC5/7 (one planted mismatch: exit 1, counts, rate, row), AC8 (null answer retried once, then empty), AC9 (no answer: error, the run continues), AC11 (LocationLink accepted), AC12 (text report), AC19 (the child is gone), AC21 (setup errors: exit 2, ERROR on stderr, stdout empty), AC23 (read-only).</summary>
/// <remarks>All 36 checks of the runner, one test case each (the ids are the runner's messages). The stub server is built into a scratch folder with dcc64; the fixture index is a scratch DB. The engine under test is TT3.Exe (DLTESTER_ENGINE_EXE). Category ps2608a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_verify_index_guard.ps1 twin.</summary>
  [TestFixture]  // dl:ok middle-man@ad57 -- REVIEWED 2026-12-23 PS26-08A: DUnitX fixture shape: the runner calls SetupFixture, TearDownFixture and the provider test by RTTI, the recorder holds the verdicts
  [Category('ps2608a')]
  TDLPs2608aVerifyIndexTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1VerifyIndexCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.Math,
  System.JSON,
  System.RegularExpressions,
  System.Hash,
  Winapi.Windows,
  Winapi.TlHelp32,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.Paths,
  DLT.Process;

const
  IDS: array[0..35] of string = (
    'LspStubServer.exe built', 'fixture index built',
    'dry run exits 0', 'dry run prints one JSON document', 'at least 4 sampled rows', 'every dry row is outcome sampled',
    'no DelphiLSP started (no stub log)', 'same seed -> same refIds in the same order (AC2)', 'seed 2 -> a different order (AC2 control)',
    '--sample 3 -> 3 rows (AC1)',
    'run A exits 1 (a mismatch)', 'counts.mismatch = 1', 'counts.match = n - 1', 'rate = 1/n', 'rows holds exactly the planted row',
    'the mismatch row carries the LSP location', 'stub saw initialize', 'stub saw didOpen once per file (2 files)',
    'stub saw n definition requests', 'stub saw shutdown', 'the child is gone when the verb exits (AC19)',
    'first line is the summary', 'exactly one mismatch row', 'text mode exits 1',
    'run B exits 0 (no mismatch)', 'counts: empty 1, error 1, mismatch 0', 'counts.match = n - 2 (LocationLink row matched)',
    'rate 0, empty kept out of the rate', 'the empty row was asked twice (n + 1 definition requests)',
    'rows lists the empty and the error row only',
    'missing config -> exit 2', 'missing config -> ERROR: verify-index: on stderr, stdout empty',
    'missing DelphiLSP exe -> exit 2, stdout empty', 'config without settings -> exit 2', 'no --db and no --project -> exit 2',
    'DB bytes unchanged across all runs');
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-23 PS26-08A: the RAD Studio 37.0 install path is fixed on every build box (as in delphi-build)
  STUB_VARS: array[0..3] of string = ('DRAGLINT_STUB_PUBLISH_FILE', 'DRAGLINT_STUB_SCRIPT', 'DRAGLINT_STUB_LOG', 'DRAGLINT_STUB_LINGER');
  VERB_TIMEOUT_MS = 120000;
  ERR_PREFIX = 'ERROR: verify-index:';
  QUERY_LIMITED_INFORMATION = $1000;
  SUMMARY_RX = '^verify-index: db=.* sample=50 seed=1 match=\d+ mismatch=1 empty=0 error=0 skipped=0 rate=';

/// <summary>kernel32 QueryFullProcessImageNameW (not declared by Winapi.Windows).</summary>
function QueryFullProcessImageNameW(pProcess: THandle; pFlags: DWORD; pName: PWideChar; var pSize: DWORD): BOOL; stdcall; external kernel32;

var
  GExe: string;
  GWork: string;

/// <summary>Runs the engine with pArgs, the stub environment pEnv (name=value pairs) set for the call only, in the scratch folder.</summary>
function Verb(const pArgs: TArray<string>; const pEnv: TArray<string> = nil): TDLProcResult;
begin
  for var E: string in pEnv do
    SetEnvironmentVariable(PChar(E.Substring(0, E.IndexOf('='))), PChar(E.Substring(E.IndexOf('=') + 1)));
  try
    Result:= TDLProcess.Run(GExe, pArgs, GWork, VERB_TIMEOUT_MS);
  finally
    for var E: string in pEnv do
      SetEnvironmentVariable(PChar(E.Substring(0, E.IndexOf('='))), nil);
  end;
end;

/// <summary>The runner's Uri: file:/// plus the path with forward slashes.</summary>
function Uri(const pPath: string): string;
begin
  Result:= 'file:///' + pPath.Replace('\', '/');
end;

/// <summary>The runner's Loc: a one-line Location JSON at line pLine0, character 0.</summary>
function Loc(const pPath: string; pLine0: Integer): string;
begin
  Result:= '{"uri":"' + Uri(pPath).Replace('\', '\\') + '","range":{"start":{"line":' + pLine0.ToString + ',"character":0},"end":{"line":' +
    pLine0.ToString + ',"character":1}}}';
end;

/// <summary>Number of stub-log lines that start with pMethod and a tab (0 when the log does not exist).</summary>
function LogCount(const pLog, pMethod: string): Integer;
begin
  Result:= 0;
  if not TFile.Exists(pLog) then
    Exit;
  for var L: string in TFile.ReadAllLines(pLog) do
    if StartsStr(pMethod + #9, L) then
      Inc(Result);
end;

/// <summary>Parses pText as one JSON document (an array holding one object is unwrapped, as the runner's `ForEach-Object { $_ }` does); nil when it is not JSON. The caller frees it.</summary>
function ParseDoc(const pText: string): TJSONValue;
begin
  Result:= nil;
  if pText.Trim = '' then
    Exit;
  try
    Result:= TJSONObject.ParseJSONValue(pText);
  except
    on EJSONException do
      Result:= nil;
  end;
end;

/// <summary>The JSON node at pPath (dotted), or nil.</summary>
function Node(pJ: TJSONValue; const pPath: string): TJSONValue;
begin
  Result:= (if not Assigned(pJ) then nil else pJ.FindValue(pPath));
end;

/// <summary>Integer at pPath, or -1 when absent (a PowerShell member miss is $null, which equals no number).</summary>
function JInt(pJ: TJSONValue; const pPath: string): Integer;
begin
  var N: TJSONValue:= Node(pJ, pPath);
  Result:= (if (N is TJSONNumber) then TJSONNumber(N).AsInt else -1);
end;

/// <summary>String form of the node at pPath ('' when absent).</summary>
function JStr(pJ: TJSONValue; const pPath: string): string;
begin
  var N: TJSONValue:= Node(pJ, pPath);
  Result:= (if not Assigned(N) then '' else N.Value);
end;

/// <summary>Items of the rows array of pJ (empty when none).</summary>
function Rows(pJ: TJSONValue): TArray<TJSONValue>;
begin
  Result:= nil;
  var A: TJSONValue:= Node(pJ, 'rows');
  if A is TJSONArray then
    for var I: Integer:= 0 to TJSONArray(A).Count - 1 do
      Result:= Result + [TJSONArray(A).Items[I]];
end;

/// <summary>The refIds of the rows joined by commas.</summary>
function RefIds(pJ: TJSONValue): string;
begin
  Result:= '';
  for var R: TJSONValue in Rows(pJ) do
    Result:= Result + (if Result = '' then '' else ',') + JStr(R, 'refId');  // dl:ok concat-in-loop@9044 -- REVIEWED 2026-12-23 PS26-08A: array or list append over a handful of rows (the runner's += / -join shape)
end;

/// <summary>The outcomes of the rows as a comma list.</summary>
function Outcomes(pJ: TJSONValue): string;
begin
  Result:= ',';
  for var R: TJSONValue in Rows(pJ) do
    Result:= Result + JStr(R, 'outcome') + ',';  // dl:ok concat-in-loop@4574 -- REVIEWED 2026-12-23 PS26-08A: array or list append over a handful of rows (the runner's += / -join shape)
end;

/// <summary>True when a LspStubServer.exe process whose image lives under pDir is running.</summary>
function StubRunning(const pDir: string): Boolean;
begin
  Result:= False;
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then
    Exit;
  try
    var Pe: TProcessEntry32;
    Pe.dwSize:= SizeOf(Pe);
    var More: Boolean:= Process32First(Snap, Pe);
    while More do
    begin
      if SameText(Pe.szExeFile, 'LspStubServer.exe') then
      begin
        var H: THandle:= OpenProcess(QUERY_LIMITED_INFORMATION, False, Pe.th32ProcessID);
        if H <> 0 then
        try
          var Buf: array[0..MAX_PATH * 4] of Char;
          var Len: DWORD:= Length(Buf);
          if QueryFullProcessImageNameW(H, 0, Buf, Len) and StartsText(pDir, string(Buf)) then
            Result:= True;
        finally
          CloseHandle(H);
        end;
      end;
      More:= Process32Next(Snap, Pe);
    end;
  finally
    CloseHandle(Snap);
  end;
end;

/// <summary>Builds LspStubServer.dpr into pOutDir exactly as the runner does (cd to the fixture folder, no -U).</summary>
procedure BuildStub(const pOutDir: string);
begin
  var FixtureDir: string:= TDLPaths.Repo('tests\autotest\fixtures\lspproxy');
  TDirectory.CreateDirectory(pOutDir);
  var Bat: string:= TPath.Combine(pOutDir, 'build_stub.bat');
  TFile.WriteAllText(Bat, '@echo off'#13#10'call "' + RSVARS + '"'#13#10'cd /d "' + FixtureDir + '"'#13#10 +
    'dcc64 -CC -E"' + pOutDir + '" -N0"' + pOutDir + '" LspStubServer.dpr'#13#10, TEncoding.ASCII);
  TDLProcess.Run('cmd.exe', ['/c', Bat], pOutDir);
end;

/// <summary>SHA-256 of a file as hex.</summary>
function FileSha(const pPath: string): string;
begin
  Result:= THashSHA2.GetHashStringFromFile(pPath, SHA256);
end;

/// <summary>The runner's RowKey: the script key of a sampled row (file leaf, 0-based line and column).</summary>
function RowKey(pRow: TJSONValue): string;
begin
  Result:= 'textDocument/definition@' + ExtractFileName(JStr(pRow, 'file').Replace('/', '\')) + ':' + (JInt(pRow, 'line') - 1).ToString + ':' +
    (JInt(pRow, 'col') - 1).ToString;
end;

/// <summary>The correct answer for a row: the Location of its DL definition line.</summary>
function Right(pRow: TJSONValue): string;
begin
  Result:= Loc(JStr(pRow, 'dl.path'), JInt(pRow, 'dl.line') - 1);
end;

/// <summary>Writes a script (initialize, shutdown and one line per non-empty answer) and returns its path.</summary>
function WriteScript(const pName: string; const pRows: TArray<TJSONValue>; const pAnswers: TArray<string>): string;
begin
  var L: string:= 'initialize'#9'0'#9'{"capabilities":{"definitionProvider":true}}'#13#10 + 'shutdown'#9'0'#9'null'#13#10;
  for var I: Integer:= 0 to High(pAnswers) do  // dl:ok index-possibly-out-of-range@eadc -- REVIEWED 2026-12-23 PS26-08A: pRows and pAnswers are built together by the caller, one entry per sampled row
    if pAnswers[I] <> #1 then
      L:= L + RowKey(pRows[I]) + #9'0'#9 + pAnswers[I] + #13#10;
  Result:= TPath.Combine(GWork, pName);
  TFile.WriteAllText(Result, L, TEncoding.ASCII);
end;

procedure TDLPs2608aVerifyIndexTest.SetupFixture;  // dl:ok cyclomatic-complexity@5680 -- REVIEWED 2026-12-23 PS26-08A: one script with one check per runner message; splitting it would separate the checks from the order the runner runs them in
const
  NO_ANSWER = #1;
begin
  FRec:= TS8Rec.Create('T1VerifyIndexCheck');
  for var V: string in STUB_VARS do
    SetEnvironmentVariable(PChar(V), nil);
  GExe:= TT3.Exe;
  var Fx: TC4Fx:= TC4Fx.Create('ps2608a-vi');
  var Docs: TArray<TJSONValue>:= nil;
  try
    GWork:= Fx.Work;
    var OutDir: string:= Fx.P('stub');
    BuildStub(OutDir);
    var Stub: string:= TPath.Combine(OutDir, 'LspStubServer.exe');
    FRec.Add(IDS[0], TFile.Exists(Stub), Stub);
    if not TFile.Exists(Stub) then
      Exit;
    // the fixture and its index
    var SrcDir: string:= Fx.P('src');
    TDirectory.CreateDirectory(SrcDir);
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\autotest\fixtures\verifyindex'), '*.pas') do
      TFile.Copy(F, TPath.Combine(SrcDir, ExtractFileName(F)), True);
    var Db: string:= Fx.P('fixture.sqlite');
    TDLProcess.Run(GExe, ['index', SrcDir, '--db', Db], GWork, VERB_TIMEOUT_MS);
    FRec.Add(IDS[1], TFile.Exists(Db));
    var Cfg: string:= Fx.P('fake.delphilsp.json');
    TFile.WriteAllText(Cfg, '{"settings":{"project":"file:///x"}}', TEncoding.ASCII);
    var Sha0: string:= FileSha(Db);
    var Common: TArray<string>:= ['verify-index', '--db', Db, '--sample', '50'];
    // (1) dry run: AC4 + AC2
    var LogDry: string:= Fx.P('dry.log');
    var D1: TDLProcResult:= Verb(Common + ['--dry-run', '--json', '--delphi-lsp', Stub, '--delphi-lsp-config', Cfg], ['DRAGLINT_STUB_LOG=' + LogDry]);  // dl:ok repeated-string-literal@693e -- REVIEWED 2026-12-23 PS26-08A: engine argument names and fixture paths copied from the runner, one literal per call site as there
    FRec.Add(IDS[2], D1.ExitCode = 0, 'code=' + D1.ExitCode.ToString + ' err=' + D1.StdErr);
    var Dj: TJSONValue:= ParseDoc(D1.StdOut);
    Docs:= Docs + [Dj];
    FRec.Add(IDS[3], Assigned(Dj), D1.StdOut);
    var RowsL: TArray<TJSONValue>:= Rows(Dj);
    FRec.Add(IDS[4], Length(RowsL) >= 4, 'rows=' + Length(RowsL).ToString);
    var AllSampled: Boolean:= True;
    for var R: TJSONValue in RowsL do
      if JStr(R, 'outcome') <> 'sampled' then
        AllSampled:= False;
    FRec.Add(IDS[5], AllSampled);
    FRec.Add(IDS[6], not TFile.Exists(LogDry));
    var D2: TDLProcResult:= Verb(Common + ['--dry-run', '--json']);
    var J2: TJSONValue:= ParseDoc(D2.StdOut);
    Docs:= Docs + [J2];
    var Ids1: string:= RefIds(Dj);
    var Ids2: string:= RefIds(J2);
    FRec.Add(IDS[7], (Ids1 <> '') and (Ids1 = Ids2), 'a=' + Ids1 + ' b=' + Ids2);  // dl:ok string-equality-comparison@e94c -- REVIEWED 2026-12-23 PS26-08A: exact tokens of the engine output (outcome, refId), compared as the runner's -eq / -ne
    var D3: TDLProcResult:= Verb(['verify-index', '--db', Db, '--sample', '50', '--seed', '2', '--dry-run', '--json']);
    var J3: TJSONValue:= ParseDoc(D3.StdOut);
    Docs:= Docs + [J3];
    var Ids3: string:= RefIds(J3);
    FRec.Add(IDS[8], Ids3 <> Ids1, 'seed1=' + Ids1 + ' seed2=' + Ids3);
    var D4: TDLProcResult:= Verb(['verify-index', '--db', Db, '--sample', '3', '--dry-run', '--json']);
    var J4: TJSONValue:= ParseDoc(D4.StdOut);
    Docs:= Docs + [J4];
    FRec.Add(IDS[9], Length(Rows(J4)) = 3);
    if Length(RowsL) < 4 then
      Exit;
    var N: Integer:= Length(RowsL);
    // (2) run A: one planted mismatch
    var AnsA: TArray<string>:= nil;
    for var I: Integer:= 0 to N - 1 do
      AnsA:= AnsA + [(if I = 0 then Loc(JStr(RowsL[0], 'dl.path'), JInt(RowsL[0], 'dl.endLine') + 50) else Right(RowsL[I]))];  // dl:ok used-as-enum@b9fe -- REVIEWED 2026-12-23 PS26-08A: three scripted answers for rows 0..2, the rest right: the runner's if / elseif chain
    var LogA: string:= Fx.P('a.log');
    var EnvA: TArray<string>:= ['DRAGLINT_STUB_SCRIPT=' + WriteScript('a.script', RowsL, AnsA), 'DRAGLINT_STUB_LOG=' + LogA];
    var Ra: TDLProcResult:= Verb(Common + ['--delphi-lsp', Stub, '--delphi-lsp-config', Cfg, '--warmup-ms', '0', '--json'], EnvA);
    var Ja: TJSONValue:= ParseDoc(Ra.StdOut);
    Docs:= Docs + [Ja];
    FRec.Add(IDS[10], Ra.ExitCode = 1, 'code=' + Ra.ExitCode.ToString + ' err=' + Ra.StdErr + ' out=' + Ra.StdOut);
    FRec.Add(IDS[11], (Assigned(Ja)) and (JInt(Ja, 'counts.mismatch') = 1), Ra.StdOut);
    FRec.Add(IDS[12], (Assigned(Ja)) and (JInt(Ja, 'counts.match') = N - 1), 'n=' + N.ToString);
    var Rate: Double:= StrToFloatDef(JStr(Ja, 'rate'), -1, TFormatSettings.Invariant);
    FRec.Add(IDS[13], (Assigned(Ja)) and (Abs(Rate - 1.0 / N) < 1E-4), 'rate=' + JStr(Ja, 'rate'));
    var RowsA: TArray<TJSONValue>:= Rows(Ja);
    FRec.Add(IDS[14], (Assigned(Ja)) and (Length(RowsA) = 1) and (JStr(RowsA[0], 'refId') = JStr(RowsL[0], 'refId')) and (JStr(RowsA[0], 'outcome') = 'mismatch'));  // dl:ok string-equality-comparison@6149 -- REVIEWED 2026-12-23 PS26-08A: exact tokens of the engine output (outcome, refId), compared as the runner's -eq / -ne
    var LspArr: TJSONValue:= (if Length(RowsA) > 0 then Node(RowsA[0], 'lsp') else nil);
    FRec.Add(IDS[15], (Length(RowsA) > 0) and (LspArr is TJSONArray) and (TJSONArray(LspArr).Count = 1) and
      (JInt(TJSONArray(LspArr).Items[0], 'line') = JInt(RowsL[0], 'dl.endLine') + 51));  // dl:ok large-magic-number@4861 -- REVIEWED 2026-12-23 PS26-08A: the planted offset copied from the runner
    FRec.Add(IDS[16], LogCount(LogA, 'initialize') = 1);
    FRec.Add(IDS[17], LogCount(LogA, 'textDocument/didOpen') = 2, 'n=' + LogCount(LogA, 'textDocument/didOpen').ToString);
    FRec.Add(IDS[18], LogCount(LogA, 'textDocument/definition') = N, 'n=' + LogCount(LogA, 'textDocument/definition').ToString);
    FRec.Add(IDS[19], LogCount(LogA, 'shutdown') = 1);
    FRec.Add(IDS[20], not StubRunning(GWork));
    // (3) text mode of run A
    var Rt: TDLProcResult:= Verb(Common + ['--delphi-lsp', Stub, '--delphi-lsp-config', Cfg, '--warmup-ms', '0'], EnvA);
    var Lines: TArray<string>:= nil;
    for var L: string in Rt.StdOut.Replace(#13#10, #10).Split([#10]) do
      if L <> '' then
        Lines:= Lines + [L];
    FRec.Add(IDS[21], (Length(Lines) >= 1) and TRegEx.IsMatch(Lines[0], SUMMARY_RX), (if Length(Lines) > 0 then Lines[0] else ''));
    var MisRows: Integer:= 0;
    for var L: string in Lines do
      if StartsStr('mismatch'#9, L) then
        Inc(MisRows);
    FRec.Add(IDS[22], MisRows = 1);
    FRec.Add(IDS[23], Rt.ExitCode = 1);
    // (4) run B: empty (retry), LocationLink, no answer, rest right
    var AnsB: TArray<string>:= nil;
    for var I: Integer:= 0 to N - 1 do
      case I of
        0: AnsB:= AnsB + ['null'];  // dl:ok case-magic-numbers@9a02 -- REVIEWED 2026-12-23 PS26-08A: row numbers of the scripted answers, copied from the runner
        1: AnsB:= AnsB + ['[{"targetUri":"' + Uri(JStr(RowsL[1], 'dl.path')).Replace('\', '\\') + '","targetRange":{"start":{"line":0,"character":0}},"targetSelectionRange":{"start":{"line":' +  // dl:ok case-magic-numbers@3dea -- REVIEWED 2026-12-23 PS26-08A: row numbers of the scripted answers, copied from the runner
             (JInt(RowsL[1], 'dl.line') - 1).ToString + ',"character":0}}}]'];
        2: AnsB:= AnsB + [NO_ANSWER];  // dl:ok case-magic-numbers@b044 -- REVIEWED 2026-12-23 PS26-08A: row numbers of the scripted answers, copied from the runner
      else
        AnsB:= AnsB + [Right(RowsL[I])];
      end;
    var LogB: string:= Fx.P('b.log');
    var EnvB: TArray<string>:= ['DRAGLINT_STUB_SCRIPT=' + WriteScript('b.script', RowsL, AnsB), 'DRAGLINT_STUB_LOG=' + LogB];
    var Rb: TDLProcResult:= Verb(Common + ['--delphi-lsp', Stub, '--delphi-lsp-config', Cfg, '--warmup-ms', '0', '--json'], EnvB);
    var Jb: TJSONValue:= ParseDoc(Rb.StdOut);
    Docs:= Docs + [Jb];
    FRec.Add(IDS[24], Rb.ExitCode = 0, 'code=' + Rb.ExitCode.ToString + ' err=' + Rb.StdErr);
    FRec.Add(IDS[25], (Assigned(Jb)) and (JInt(Jb, 'counts.empty') = 1) and (JInt(Jb, 'counts.error') = 1) and (JInt(Jb, 'counts.mismatch') = 0), Rb.StdOut);
    FRec.Add(IDS[26], (Assigned(Jb)) and (JInt(Jb, 'counts.match') = N - 2));
    FRec.Add(IDS[27], (Assigned(Jb)) and (StrToFloatDef(JStr(Jb, 'rate'), -1, TFormatSettings.Invariant) = 0));
    FRec.Add(IDS[28], LogCount(LogB, 'textDocument/definition') = N + 1, 'n=' + LogCount(LogB, 'textDocument/definition').ToString);
    var OutB: string:= Outcomes(Jb);
    FRec.Add(IDS[29], (Assigned(Jb)) and (Length(Rows(Jb)) = 2) and ContainsStr(OutB, ',empty,') and ContainsStr(OutB, ',error,'));
    // (5) setup errors: exit 2, ERROR on stderr, stdout empty
    var E1: TDLProcResult:= Verb(Common + ['--delphi-lsp', Stub, '--delphi-lsp-config', Fx.P('nope.json')]);
    FRec.Add(IDS[30], E1.ExitCode = 2, 'code=' + E1.ExitCode.ToString);
    FRec.Add(IDS[31], ContainsStr(E1.StdErr, ERR_PREFIX) and (E1.StdOut.Trim = ''), 'err=' + E1.StdErr + ' out=' + E1.StdOut);
    var E2: TDLProcResult:= Verb(Common + ['--delphi-lsp', 'C:\nonexistent\DelphiLSP.exe', '--delphi-lsp-config', Cfg]);  // dl:ok hardcoded-absolute-path@1cbd -- REVIEWED 2026-12-23 PS26-08A: a path that must NOT exist is the test input (missing DelphiLSP exe)
    FRec.Add(IDS[32], (E2.ExitCode = 2) and ContainsStr(E2.StdErr, ERR_PREFIX) and (E2.StdOut.Trim = ''), 'code=' + E2.ExitCode.ToString + ' err=' + E2.StdErr);
    var NoSett: string:= Fx.P('nosettings.delphilsp.json');
    TFile.WriteAllText(NoSett, '{"other":1}', TEncoding.ASCII);
    var E3: TDLProcResult:= Verb(Common + ['--delphi-lsp', Stub, '--delphi-lsp-config', NoSett]);
    FRec.Add(IDS[33], (E3.ExitCode = 2) and ContainsStr(E3.StdErr, ERR_PREFIX), 'code=' + E3.ExitCode.ToString + ' err=' + E3.StdErr);
    var E4: TDLProcResult:= Verb(['verify-index', '--dry-run']);
    FRec.Add(IDS[34], (E4.ExitCode = 2) and (E4.StdOut.Trim = ''), 'code=' + E4.ExitCode.ToString + ' out=' + E4.StdOut + ' err=' + E4.StdErr);
    // (6) read-only
    FRec.Add(IDS[35], SameText(FileSha(Db), Sha0));
  finally
    for var Doc: TJSONValue in Docs do
      Doc.Free;
    Fx.Free;
  end;
end;

procedure TDLPs2608aVerifyIndexTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2608aVerifyIndexTest.T1VerifyIndexCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1VerifyIndexCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLPs2608aVerifyIndexTest);

end.
