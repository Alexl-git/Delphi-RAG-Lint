unit DLT.T2h1.Smoke;

/// <summary>The engine smoke: --version matches the source tree's DRAGLINT_VERSION, a fixture folder indexes and answers query / find-callers / hover / a multi-DB query, a SQL file indexes (sql_table, sql_generator), link-orm exits 0, and `lsp` answers initialize and hover over the framed stdio protocol and stops on shutdown + exit.</summary>
/// <remarks>Twin of tests\autotest\run_smoke.ps1 (20 checks, same expectations). The engine runs as a child process (TDLProcess) on the fixtures of tests\autotest\fixtures (read in place); only the index DBs and the LSP stdin file live in the test's scratch folder. The LSP messages are written framed (Content-Length) to a stdin file up front, so the three timing checks of the runner (spawn 2 s, initialize 3 s, shutdown 2 s) become: the server answered, and the whole session ended inside 20 s without being killed (a Stop-hangs-forever regression times out). The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_smoke.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1SmokeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure H1SmokeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process;

const
  LSP_SESSION_TIMEOUT_MS = 20000;

function Eng(const pArgs: array of string; out pCode: Integer): string;
begin
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, pArgs);
  pCode:= R.ExitCode;
  Result:= R.Both;
end;

function CountLines(const pText, pNeedle: string): Integer;
begin
  Result:= 0;
  for var L: string in pText.Split([#10]) do
    if ContainsText(L, pNeedle) then
      Inc(Result);
end;

function Framed(const pJson: string): string;
begin
  Result:= 'Content-Length: ' + IntToStr(Length(pJson)) + #13#10#13#10 + pJson;
end;

function ExpectedVersion: string;
begin
  Result:= '';
  for var Rel: string in ['src\core\DRagLint.Core.Model.pas', 'src\cli\DRagLint.CLI.pas'] do
  begin
    if (Result <> '') or not TFile.Exists(TDLPaths.Repo(Rel)) then
      Continue;
    var M: TMatch:= TRegEx.Match(TFile.ReadAllText(TDLPaths.Repo(Rel), TEncoding.ANSI), '(?:DRAGLINT_VERSION|VERSION)\s*=\s*''([^'']+)''');
    if M.Success then
      Result:= M.Groups[1].Value;
  end;
end;

procedure RunCli(pRec: TC4Rec; const pFix, pDb, pDb2, pSqlDb: string);
var
  Code: Integer;
begin
  var Ver: string:= Eng(['--version'], Code);
  pRec.Add('V1', Code = 0, '--version exit=' + IntToStr(Code) + ' ' + Ver);
  var Want: string:= ExpectedVersion;
  pRec.Add('V2', (Want <> '') and ContainsStr(Ver, Want), '--version does not match ' + Want + ': ' + Ver);
  var Idx: string:= Eng(['index', pFix, '--db', pDb], Code);
  pRec.Add('I1', Code = 0, 'index fixture exit=' + IntToStr(Code) + ' ' + Idx);
  pRec.Add('I2', TRegEx.IsMatch(Idx, 'Symbols:\s*[1-9]\d*'), 'index reports no symbol: ' + Idx);
  var Q: string:= Eng(['query', '--name', 'KnownMethod', '--db', pDb], Code);
  pRec.Add('Q1', ContainsText(Q, 'KnownMethod'), 'query KnownMethod: ' + Q);
  var Fc: string:= Eng(['query', 'find-callers', '--name', 'KnownMethod', '--db', pDb], Code);
  pRec.Add('Q2', TRegEx.IsMatch(Fc, 'KnownMethod|SampleUnit', [roIgnoreCase]), 'find-callers KnownMethod: ' + Fc);
  var Io: string:= Eng(['query', '--name', 'ImplOnlyHelper', '--db', pDb], Code);
  pRec.Add('Q3', ContainsText(Io, 'ImplOnlyHelper'), 'query ImplOnlyHelper: ' + Io);
  var IoFc: string:= Eng(['query', 'find-callers', '--name', 'ImplOnlyHelper', '--db', pDb], Code);
  pRec.Add('Q4', TRegEx.IsMatch(IoFc, 'ImplOnlyHelper|SampleUnit', [roIgnoreCase]), 'find-callers ImplOnlyHelper: ' + IoFc);
  var IoJson: string:= Eng(['query', '--name', 'ImplOnlyHelper', '--db', pDb, '--json'], Code);
  pRec.Add('Q5', TRegEx.IsMatch(IoJson, '"impl_start_line":\s*[1-9]\d*'), 'ImplOnlyHelper has no body range: ' + IoJson);
  var Hov: string:= Eng(['hover', '--qname', 'SampleUnit.TKnownClass.KnownMethod', '--db', pDb], Code);
  pRec.Add('Q6', Hov <> '', 'hover KnownMethod returned nothing');
  Eng(['index', pFix, '--db', pDb2], Code);
  var Multi: string:= Eng(['query', '--name', 'KnownMethod', '--db', pDb, '--db', pDb2], Code);
  pRec.Add('Q7', CountLines(Multi, 'KnownMethod') >= 2, 'multi-DB query not merged: ' + Multi);
  Eng(['index', TPath.Combine(pFix, 'sample_schema.sql'), '--db', pSqlDb], Code);
  var Tab: string:= Eng(['query', '--name', 'SAMPLE', '--db', pSqlDb], Code);
  pRec.Add('S1', ContainsText(Tab, 'sql_table'), 'sql_table SAMPLE not indexed: ' + Tab);
  var Gen: string:= Eng(['query', '--name', 'GEN_SAMPLE_ID', '--db', pSqlDb], Code);
  pRec.Add('S2', ContainsText(Gen, 'sql_generator'), 'sql_generator not indexed: ' + Gen);
  Eng(['link-orm', '--db', pDb, '--db', pSqlDb], Code);
  pRec.Add('S3', Code = 0, 'link-orm exit=' + IntToStr(Code));
end;

procedure RunLsp(pRec: TC4Rec; const pFix, pDb, pStdin: string);
begin
  var Uri: string:= 'file:///' + TPath.Combine(pFix, 'SampleUnit.pas').Replace('\', '/');
  TFile.WriteAllText(pStdin,
    Framed('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"processId":null,"rootUri":null,"capabilities":{}}}') +
    Framed('{"jsonrpc":"2.0","id":2,"method":"textDocument/hover","params":{"textDocument":{"uri":"' + Uri + '"},"position":{"line":20,"character":14}}}') +
    Framed('{"jsonrpc":"2.0","id":99,"method":"shutdown"}') +
    Framed('{"jsonrpc":"2.0","method":"exit"}'), TEncoding.ASCII);
  var R: TDLProcResult:= TDLProcess.RunStdIn(TDLPaths.EngineExe, ['lsp', '--db', pDb], pStdin, '', LSP_SESSION_TIMEOUT_MS);
  pRec.Add('L1', ContainsStr(R.StdOut, 'Content-Length') and not R.TimedOut, 'lsp did not start and frame an answer: exit=' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
  pRec.Add('L2', not R.TimedOut and TRegEx.IsMatch(R.StdOut, '"id"\s*:\s*1\b'), 'initialize not answered: ' + R.StdOut);
  pRec.Add('L3', TRegEx.IsMatch(R.StdOut, '"jsonrpc"\s*:\s*"2\.0"'), 'initialize response is not JSON-RPC: ' + R.StdOut);
  pRec.Add('L4', ContainsStr(R.StdOut, '"capabilities"'), 'no capabilities object: ' + R.StdOut);
  pRec.Add('L5', TRegEx.IsMatch(R.StdOut, '"id"\s*:\s*2\b'), 'hover not answered: ' + R.StdOut);
  pRec.Add('L6', not R.TimedOut and TRegEx.IsMatch(R.StdOut, '"id"\s*:\s*1\b'), 'lsp did not answer and stop after shutdown + exit within ' + IntToStr(LSP_SESSION_TIMEOUT_MS) + ' ms (freeze regression)');
end;

procedure TDLT2h1SmokeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2hsmoke');
  try
    var Fix: string:= TDLPaths.Repo('tests\autotest\fixtures');
    var Db: string:= Fx.P('fixture.sqlite');
    RunCli(FRec, Fix, Db, Fx.P('fixture2.sqlite'), Fx.P('sql.sqlite'));
    RunLsp(FRec, Fix, Db, Fx.P('lsp.stdin'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2h1SmokeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1SmokeTest.H1SmokeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1SmokeCheck', ['V1', 'V2', 'I1', 'I2', 'Q1', 'Q2', 'Q3', 'Q4', 'Q5', 'Q6', 'Q7', 'S1', 'S2', 'S3', 'L1', 'L2', 'L3', 'L4', 'L5', 'L6']);
  TDUnitX.RegisterTestFixture(TDLT2h1SmokeTest);

end.
