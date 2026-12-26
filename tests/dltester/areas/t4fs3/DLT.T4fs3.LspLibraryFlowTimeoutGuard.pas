unit DLT.T4fs3.LspLibraryFlowTimeoutGuard;

/// <summary>Twin of run_lsp_library_flow_timeout_guard.ps1 (LSP C11): a store whose manifest section marks it a platform library skips the flow checker (no `[lint-checker] flow`, no used-before-assignment in `lint`, no fallback to the subset and no used-before-assignment in `lsp --full-rules`), while the SAME fixture in a project-named store runs the flow checker and publishes the finding (positive control).</summary>
/// <remarks>Same 10 checks as the runner (1:1). The runner was listed as realdb-blocked by a keyword match: it is hermetic (an engine COPY whose own drag-lint.json names library-Fixture.sqlite in the scratch folder as a library section; the fixture is indexed into that store and into a project-named one). The runner's opt-in A4 arm (-LibraryDb of a real library copy plus -LibraryUnit) is a parameter the script does not even declare, so it never runs: it is not twinned. DRAGLINT_DEBUG=1 is set around the `lint` calls only. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_library_flow_timeout_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspLibraryFlowTimeoutGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the lint and LSP arms once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspLibraryFlowTimeoutCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  Src =
    'unit uFlowFx;'#10#10'interface'#10#10'/// <summary>Fixture routine.</summary>'#10'function Twice: Integer;'#10#10'implementation'#10#10'function Twice: Integer;'#10'var'#10'  N: Integer;'#10 +
    'begin'#10'  Result:= N * 2;'#10'end;'#10#10'end.'#10;

/// <summary>What one `lsp --full-rules` didOpen session produced.</summary>
type
  TLspOut = record
    Err: string;
    Codes: string;
  end;

/// <summary>The runner's LspOpen: initialize, didOpen of the fixture, shutdown, exit; `lsp --db pDb --full-rules`.</summary>
function LspOpen(const pExe, pWork, pPas, pDb: string): TLspOut;
begin
  var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(pPas)) + ',"languageId":"pascal","version":1,"text":' +
      TT4fRpc.JStr(TFile.ReadAllText(pPas, TEncoding.ASCII)) + '}}')) + TT4fRpc.Frame(TT4fRpc.Msg(99, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));  // dl:ok large-magic-number@d21e -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
  var R: TT4fRpcResult:= TT4fRpc.Script(pExe, ['lsp', '--db', TT4fDb.Guard(pDb), '--full-rules'], Stdin, pWork, True);
  try
    Result.Err:= R.Proc.StdErr;
    Result.Codes:= '';
    for var M: TMatch in TRegEx.Matches(R.Proc.StdOut, '"code":"([a-z0-9\-]+)"') do
      Result.Codes:= Result.Codes + ',' + M.Groups[1].Value;
    Result.Codes:= Result.Codes + ',';
  finally
    R.Free;
  end;
end;

procedure TDLT4fs3LspLibraryFlowTimeoutGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-libflow');
  try
    // an ENGINE COPY whose own manifest names library-Fixture.sqlite (in the scratch folder) as a library section; Fixture.sqlite stays a project store
    var Eng: string:= TT4s1.EngineCopy(Fx.P('eng'));
    TFile.WriteAllText(Fx.P('eng\drag-lint.json'), '{"settings":{"defaultPlatform":"Win32","maxJobs":1},"indexes":{"outDir":"' + Fx.Work.Replace('\', '/') +
      '","sections":[{"name":"Lib","db":"library-Fixture.sqlite","source":"registry-libraries","platforms":["Win32"]}]}}'#13#10, TEncoding.ASCII);
    Fx.Put('src\uFlowFx.pas', Src);
    { the rule is OFF by default since 2.8 }
    Fx.Put('drag-lint-lint.json', '{"enabled":["used-before-assignment"]}');
    var Pas: string:= Fx.P('src\uFlowFx.pas');
    var LibDb: string:= Fx.P('library-Fixture.sqlite');
    var ProjDb: string:= Fx.P('Fixture.sqlite');
    var RulesDir: string:= TPath.Combine(ExtractFileDir(TT3.Exe), 'rules');
    var ILib: TDLProcResult:= TDLProcess.Run(Eng, ['index', Fx.P('src'), '--db', TT4fDb.Guard(LibDb)], Fx.Work, 180000);  // dl:ok large-magic-number@e1ef, magic-literal@e1ef -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    FRec.Add('SANITY: fixture indexed into library-Fixture.sqlite', ILib.ExitCode = 0, ILib.Both);
    var IProj: TDLProcResult:= TDLProcess.Run(Eng, ['index', Fx.P('src'), '--db', TT4fDb.Guard(ProjDb)], Fx.Work, 180000);  // dl:ok large-magic-number@b4c4, magic-literal@b4c4 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    FRec.Add('SANITY: fixture indexed into Fixture.sqlite', IProj.ExitCode = 0, IProj.Both);
    SetEnvironmentVariable('DRAGLINT_DEBUG', '1');
    var Lib, Proj: string;
    try
      Lib:= TDLProcess.Run(Eng, ['lint', Pas, '--db', TT4fDb.Guard(LibDb), '--rules-dir', RulesDir], Fx.Work, 180000).Both;  // dl:ok large-magic-number@cdfa, magic-literal@cdfa -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      Proj:= TDLProcess.Run(Eng, ['lint', Pas, '--db', TT4fDb.Guard(ProjDb), '--rules-dir', RulesDir], Fx.Work, 180000).Both;  // dl:ok large-magic-number@e9a2, magic-literal@e9a2 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    finally
      SetEnvironmentVariable('DRAGLINT_DEBUG', nil);
    end;
    FRec.Add('SANITY: the library-named store still serves the per-file checkers (store=True, fid>0)', Lib.Contains('store=True') and not TRegEx.IsMatch(Lib, 'fid=0\b'));
    FRec.Add('A1  library-named store: lint does not run the flow checker', not Lib.Contains('[lint-checker] flow'));
    FRec.Add('A1b library-named store: no used-before-assignment finding', not Lib.Contains('] used-before-assignment:'));
    FRec.Add('A3  CONTROL: a project-named store runs the flow checker', Proj.Contains('[lint-checker] flow'));
    FRec.Add('A3b CONTROL: a project-named store reports used-before-assignment', Proj.Contains('] used-before-assignment:'));
    var LspLib: TLspOut:= LspOpen(Eng, Fx.Work, Pas, LibDb);
    var LspProj: TLspOut:= LspOpen(Eng, Fx.Work, Pas, ProjDb);
    FRec.Add('A2  lsp --full-rules, library store: no fallback to the subset', TRegEx.IsMatch(LspLib.Err, 'full-rules .+ \d+ ms \d+ findings') and not LspLib.Err.Contains('fallback'), LspLib.Err);
    FRec.Add('A2b lsp --full-rules, library store: used-before-assignment not published', not LspLib.Codes.Contains(',used-before-assignment,'));
    FRec.Add('A3c CONTROL: lsp --full-rules, project store: used-before-assignment IS published', LspProj.Codes.Contains(',used-before-assignment,') and not LspProj.Err.Contains('fallback'), LspProj.Err);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspLibraryFlowTimeoutGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspLibraryFlowTimeoutGuardTest.T1LspLibraryFlowTimeoutCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspLibraryFlowTimeoutCheck', ['SANITY: fixture indexed into library-Fixture.sqlite', 'SANITY: fixture indexed into Fixture.sqlite',
    'SANITY: the library-named store still serves the per-file checkers (store=True, fid>0)', 'A1  library-named store: lint does not run the flow checker',
    'A1b library-named store: no used-before-assignment finding', 'A3  CONTROL: a project-named store runs the flow checker',
    'A3b CONTROL: a project-named store reports used-before-assignment', 'A2  lsp --full-rules, library store: no fallback to the subset',
    'A2b lsp --full-rules, library store: used-before-assignment not published', 'A3c CONTROL: lsp --full-rules, project store: used-before-assignment IS published']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspLibraryFlowTimeoutGuardTest);

end.
