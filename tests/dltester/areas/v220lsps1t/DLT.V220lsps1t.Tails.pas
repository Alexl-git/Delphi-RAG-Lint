unit DLT.V220lsps1t.Tails;

/// <summary>2.2 typefacts tails: the restart-once path and a non-compiling unit, with the stub as DelphiLSP.</summary>
/// <remarks>The project Fx.dpr has one member unit with three doubtful sites (TPath.GetFullPath on lines 9, 10, 11). The stub
/// (tests\autotest\fixtures\lspproxy\Win64\Debug\LspStubServer.exe, tests\battery.bat prepare --only stub) answers every hover from
/// the script; DRAGLINT_STUB_DIE_AFTER makes it exit after its n-th answered request. Category v220lsps1t.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The verb when DelphiLSP dies, and when the unit does not compile.</summary>
  [TestFixture]
  [Category('v220lsps1t')]
  TDLV220Lsps1tTailsTest = class
  strict private
    FFx: TC4Fx;
    function Stub: string;
    procedure Script(const pHover: string);
    function Collect: TC4Res;
    class function Num(const pR: TC4Res; const pKey: string): Integer;
    function StubStarts: Integer;
  public
    /// <summary>The project, its index and its settings file.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes them and clears the stub's variables.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Control: a stub that never dies completes all three sites with no restart.</summary>
    [Test] procedure T1_ControlNoDeathCompletes;
    /// <summary>The server dies after its 2nd answer, again after the restart: ONE restart, then INCOMPLETE, exit 3, never complete.</summary>
    [Test] procedure T2_DeathRestartsOnceThenIncomplete;
    /// <summary>The same death, but the process lives on for a while after its pipes are closed: a broken pipe is a lost server, so
    /// the counts are those of T2.</summary>
    [Test] procedure T2b_SlowDeathIsADeathToo;
    /// <summary>A unit that does not compile: hovers answer null, they are counted as null, no crash, the run finishes.</summary>
    [Test] procedure T3_NonCompilingUnitCountsNulls;
    /// <summary>The server access-violates on the shutdown request after all 3 sites were answered: COMPLETE, exit 0, one warning line.</summary>
    [Test] procedure T4_AvAtShutdownAfterAllAnsweredIsComplete;
    /// <summary>The server access-violates after its 2nd answer (mid-run, twice): still INCOMPLETE, exit 3, no shutdown warning.</summary>
    [Test] procedure T5_AvMidRunStaysIncomplete;
    /// <summary>LSPINCOMPLETE24: the first hover of the session is answered -32800 "Request removed" (DelphiLSP 13.2 drops it
    /// while it loads the project): the site is asked once more and answered, so the run is COMPLETE, exit 0, error 0, retried 1.</summary>
    [Test] [Category('v220lsps1t,v240lspincomplete24')] procedure T6_CancelledFirstHoverIsRetried;
    /// <summary>LSPINCOMPLETE24: every hover answers an error ("Server not responding"), the retry too: INCOMPLETE, exit 3,
    /// error 3, retried 3, and stderr names each lost site (file(line,col)) with DelphiLSP's reason.</summary>
    [Test] [Category('v220lsps1t,v240lspincomplete24')] procedure T7_PersistentErrorNamesTheSites;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.Paths;

const
  LF = #13#10;
  DB = '_D-RAG\Fx.sqlite';
  CFG = 'Fx.delphilsp.json';
  SCRIPT_FILE = 'stub-script.txt';
  STUB_LOG = 'stub-log.txt';
  EXIT_INCOMPLETE = 3;
  SITE_COUNT = 3;   { the doubtful sites of SRC_UNIT }
  SITE_LINES: array[0..SITE_COUNT - 1] of Integer = (9, 10, 11);   { their lines (TPath.GetFullPath) }
  DIE_AFTER = '2';   { initialize + one hover }
  HOVER_LINKED = '{"contents":{"kind":"markdown","value":"[System.IOUtils.pas:812](file:///System.IOUtils.pas#812)\r\n\r\n```\r\n' +
    'class function TPath.GetFullPath(const Path: string): string\r\n```\r\n\r\n"}}';
  SRC_UNIT = 'unit FxUnit;' + LF + 'interface' + LF + 'function Full(const X: string): string;' + LF + 'implementation' + LF + 'uses' + LF +
    '  System.IOUtils;' + LF + 'function Full(const X: string): string;' + LF + 'begin' + LF + '  Result:= TPath.GetFullPath(X);' + LF +
    '  Result:= TPath.GetFullPath(Result);' + LF + '  Result:= TPath.GetFullPath(Result);' + LF + 'end;' + LF + 'end.' + LF;
  { does not compile: undeclared identifier, a missing operand, an unterminated string }
  SRC_BROKEN = 'unit FxUnit;' + LF + 'interface' + LF + 'function Full(const X: string): string;' + LF + 'implementation' + LF + 'uses' + LF +
    '  System.IOUtils;' + LF + 'function Full(const X: string): string;' + LF + 'begin' + LF + '  Result:= TPath.GetFullPath(Undeclared);' + LF +
    '  Result:= TPath.GetFullPath(X) + ;' + LF + '  Result:= TPath.GetFullPath(''oops);' + LF + 'end;' + LF + 'end.' + LF;
  SRC_DPR = 'program Fx;' + LF + 'uses' + LF + '  FxUnit in ''FxUnit.pas'';' + LF + 'begin' + LF + '  Writeln(Full(''x''));' + LF + 'end.' + LF;

function TDLV220Lsps1tTailsTest.Stub: string;
begin
  Result:= TDLPaths.Repo('tests\autotest\fixtures\lspproxy\Win64\Debug\LspStubServer.exe');
end;

procedure TDLV220Lsps1tTailsTest.Setup;
begin
  Assert.IsTrue(FileExists(Stub), 'LspStubServer.exe not built: tests\battery.bat prepare --only stub');
  FFx:= TC4Fx.Create('v220-lsps1t');
  FFx.Put('FxUnit.pas', SRC_UNIT);
  FFx.Put('Fx.dpr', SRC_DPR);
  FFx.Put(CFG, '{"settings":{"project":"file:///C%3A/fx/Fx.dpr","dccOptions":"-CC"}}');
  TDirectory.CreateDirectory(FFx.P('_D-RAG'));
  SetEnvironmentVariable('DRAGLINT_STUB_SCRIPT', PChar(FFx.P(SCRIPT_FILE)));
  SetEnvironmentVariable('DRAGLINT_STUB_LOG', PChar(FFx.P(STUB_LOG)));
  Script(HOVER_LINKED);
end;

procedure TDLV220Lsps1tTailsTest.TearDown;
begin
  SetEnvironmentVariable('DRAGLINT_STUB_SCRIPT', nil);
  SetEnvironmentVariable('DRAGLINT_STUB_LOG', nil);
  SetEnvironmentVariable('DRAGLINT_STUB_DIE_AFTER', nil);
  SetEnvironmentVariable('DRAGLINT_STUB_DIE_CODE', nil);
  SetEnvironmentVariable('DRAGLINT_STUB_DIE_SLOW', nil);
  SetEnvironmentVariable('DRAGLINT_STUB_AV_ON', nil);
  SetEnvironmentVariable('DRAGLINT_STUB_FAIL_FIRST', nil);
  FreeAndNil(FFx);
end;

{ The stub's script: the handshake and one answer for every hover, wherever it is asked. }
procedure TDLV220Lsps1tTailsTest.Script(const pHover: string);
begin
  FFx.Put(SCRIPT_FILE, 'initialize'#9'0'#9'{"capabilities":{"hoverProvider":true}}' + LF + 'shutdown'#9'0'#9'null' + LF +
    'textDocument/hover'#9'0'#9 + pHover + LF);
  System.SysUtils.DeleteFile(FFx.P(STUB_LOG));
end;

function TDLV220Lsps1tTailsTest.Collect: TC4Res;
begin
  var R: TC4Res:= FFx.Run(['index', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'fixture index; ' + R.Out);
  Result:= FFx.Run(['typefacts', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--delphi-lsp', Stub, '--json']);
end;

class function TDLV220Lsps1tTailsTest.Num(const pR: TC4Res; const pKey: string): Integer;
begin
  Result:= -1;
  Assert.IsNotNull(pR.J, 'a JSON answer; ' + pR.Out);
  Assert.IsTrue(pR.J.TryGetValue<Integer>(pKey, Result), pKey + ' in ' + pR.Out);
end;

{ Stub processes started = how many initialize requests the log holds. }
function TDLV220Lsps1tTailsTest.StubStarts: Integer;
begin
  Result:= 0;
  if not FileExists(FFx.P(STUB_LOG)) then Exit;
  for var L in TFile.ReadAllLines(FFx.P(STUB_LOG)) do
    if L.StartsWith('initialize'#9) then Inc(Result);
end;

procedure TDLV220Lsps1tTailsTest.T1_ControlNoDeathCompletes;
begin
  var R: TC4Res:= Collect;
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('COMPLETE', R.J.GetValue<string>('state'), R.Out);
  Assert.AreEqual(3, Num(R, 'answered'), R.Out);
  Assert.AreEqual(0, Num(R, 'restarts'), R.Out);
  Assert.AreEqual(1, StubStarts, 'one server process');
end;

procedure TDLV220Lsps1tTailsTest.T2_DeathRestartsOnceThenIncomplete;
begin
  SetEnvironmentVariable('DRAGLINT_STUB_DIE_AFTER', DIE_AFTER);
  var R: TC4Res:= Collect;
  Assert.AreEqual(EXIT_INCOMPLETE, R.Code, 'a lost server is never complete; ' + R.Out);
  Assert.AreEqual('INCOMPLETE', R.J.GetValue<string>('state'), R.Out);
  Assert.AreEqual(1, Num(R, 'restarts'), 'restarted ONCE; ' + R.Out);
  Assert.AreEqual(2, StubStarts, 'the original and the one restart, no third process');
  Assert.IsTrue(Num(R, 'answered') < 3, 'not all sites answered; ' + R.Out);
  Assert.IsTrue(Num(R, 'answered') >= 1, 'what was answered before the death is kept; ' + R.Out);
end;

procedure TDLV220Lsps1tTailsTest.T2b_SlowDeathIsADeathToo;
begin
  SetEnvironmentVariable('DRAGLINT_STUB_DIE_SLOW', '1500');
  T2_DeathRestartsOnceThenIncomplete;
end;

procedure TDLV220Lsps1tTailsTest.T3_NonCompilingUnitCountsNulls;
begin
  FFx.Put('FxUnit.pas', SRC_BROKEN);
  Script('null');   { DelphiLSP has no declaration to show for code it cannot compile }
  var R: TC4Res:= Collect;
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('COMPLETE', R.J.GetValue<string>('state'), R.Out);
  Assert.IsTrue(Num(R, 'asked') >= 1, 'the doubtful sites of the broken unit are still asked; ' + R.Out);
  Assert.AreEqual(Num(R, 'asked'), Num(R, 'null'), 'every answer is a counted null; ' + R.Out);
  Assert.AreEqual(0, Num(R, 'answered'), R.Out);
  Assert.AreEqual(0, Num(R, 'error'), R.Out);
end;

{ LSPAVEXIT24: DelphiLSP 13.2 access-violates at shutdown, after every site was answered. }
procedure TDLV220Lsps1tTailsTest.T4_AvAtShutdownAfterAllAnsweredIsComplete;
begin
  SetEnvironmentVariable('DRAGLINT_STUB_AV_ON', 'shutdown');
  var R: TC4Res:= Collect;
  Assert.AreEqual(0, R.Code, 'answered then crashed at shutdown = COMPLETE; ' + R.Out);
  Assert.AreEqual('COMPLETE', R.J.GetValue<string>('state'), R.Out);
  Assert.AreEqual(SITE_COUNT, Num(R, 'answered'), R.Out);
  Assert.AreEqual(0, Num(R, 'restarts'), R.Out);
  Assert.AreEqual(1, StubStarts, 'one server process');
  Assert.IsTrue(R.Out.Contains('typefacts: warning: DelphiLSP crashed at shutdown'), 'a warning line names the crash; ' + R.Out);
end;

procedure TDLV220Lsps1tTailsTest.T5_AvMidRunStaysIncomplete;
begin
  SetEnvironmentVariable('DRAGLINT_STUB_DIE_AFTER', DIE_AFTER);
  SetEnvironmentVariable('DRAGLINT_STUB_DIE_CODE', '3221225477');   { 0xC0000005 }
  var R: TC4Res:= Collect;
  Assert.AreEqual(EXIT_INCOMPLETE, R.Code, 'an AV before every site was answered is INCOMPLETE; ' + R.Out);
  Assert.AreEqual('INCOMPLETE', R.J.GetValue<string>('state'), R.Out);
  Assert.IsTrue(Num(R, 'answered') < SITE_COUNT, R.Out);
  Assert.IsFalse(R.Out.Contains('crashed at shutdown'), 'no shutdown warning for a mid-run loss; ' + R.Out);
end;

{ LSPINCOMPLETE24: the real CLIENT shape -- the session's first hover comes back -32800 "Request removed". }
procedure TDLV220Lsps1tTailsTest.T6_CancelledFirstHoverIsRetried;
begin
  SetEnvironmentVariable('DRAGLINT_STUB_FAIL_FIRST', 'textDocument/hover');
  var R: TC4Res:= Collect;
  Assert.AreEqual(0, R.Code, 'a cancelled hover that answers on the retry is COMPLETE; ' + R.Out);
  Assert.AreEqual('COMPLETE', R.J.GetValue<string>('state'), R.Out);
  Assert.AreEqual(SITE_COUNT, Num(R, 'answered'), R.Out);
  Assert.AreEqual(0, Num(R, 'error'), R.Out);
  Assert.AreEqual(1, Num(R, 'retried'), 'exactly the cancelled site is asked again; ' + R.Out);
  Assert.AreEqual(1, StubStarts, 'no restart for an error reply');
end;

procedure TDLV220Lsps1tTailsTest.T7_PersistentErrorNamesTheSites;
begin
  Script('!error -32603 Server not responding');
  var R: TC4Res:= Collect;
  Assert.AreEqual(EXIT_INCOMPLETE, R.Code, 'a site DelphiLSP never answers is INCOMPLETE; ' + R.Out);
  Assert.AreEqual('INCOMPLETE', R.J.GetValue<string>('state'), R.Out);
  Assert.AreEqual(SITE_COUNT, Num(R, 'error'), R.Out);
  Assert.AreEqual(SITE_COUNT, Num(R, 'retried'), 'each failed site is asked once more, not more; ' + R.Out);
  Assert.AreEqual(0, Num(R, 'answered'), R.Out);
  for var Ln: Integer in SITE_LINES do
  begin
    Assert.IsTrue(R.Out.Contains(Format('FxUnit.pas(%d,', [Ln])), Format('stderr names the site on line %d; %s', [Ln, R.Out]));
  end;
  Assert.IsTrue(R.Out.Contains('Server not responding'), 'and DelphiLSP''s reason; ' + R.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220Lsps1tTailsTest);

end.
