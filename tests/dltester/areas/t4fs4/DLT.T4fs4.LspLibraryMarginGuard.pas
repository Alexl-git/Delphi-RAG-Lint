unit DLT.T4fs4.LspLibraryMarginGuard;

/// <summary>Twin of run_lsp_library_margin_guard.ps1 (LSP C12): a library-section store skips the type-aware checker (B1/B1b, with the
/// project-named store as control B2/B2b) and `lsp --full-rules` gives a library store the 16 s child budget instead of 8 s (B3/B3b, control
/// B4/B4b), driven through the test-only substitute child FullRulesChildStub.exe that the twin compiles with csc.</summary>
/// <remarks>12 tests, 1:1 with the runner's Check lines. Needs an engine COPY in the scratch folder whose own drag-lint.json declares
/// library-Fixture.sqlite (in the scratch folder) as a library section; everything is scratch. The stub sleeps 10 s (&gt; 8 s, &lt; 16 s), so
/// one run costs about 30 s. Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_library_margin_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspLibraryMarginGuardTest = class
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
    procedure T1LspLibraryMarginGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  STUB_SLEEP_MS = 10000;
  ID_SAN_LIB = 'SANITY: fixture indexed into library-Fixture.sqlite';
  ID_SAN_PRJ = 'SANITY: fixture indexed into Fixture.sqlite';
  ID_SAN_STORE = 'SANITY: the library-named store serves the file (store=True, fid>0)';
  ID_B1 = 'B1  library-named store: lint does not run the type-aware checker';
  ID_B1B = 'B1b library-named store: no float-equality-comparison finding';
  ID_B2 = 'B2  CONTROL: a project-named store runs the type-aware checker';
  ID_B2B = 'B2b CONTROL: a project-named store reports float-equality-comparison';
  ID_SAN_STUB = 'SANITY: the stub child compiled (csc + FullRulesChildStub.cs)';
  ID_B3 = 'B3  library store: a child answering after 10000 ms is published (zz-stub-rule)';
  ID_B3B = 'B3b library store: no fallback to the subset';
  ID_B4 = 'B4  CONTROL: project store: the same child hits the 8 s budget and falls back';
  ID_B4B = 'B4b no orphan stub left behind';
  FIXTURE = '''
    unit uTypeFx;

    interface

    /// <summary>Fixture routine.</summary>
    function IsHalf(const pValue: Double): Boolean;

    implementation

    function IsHalf(const pValue: Double): Boolean;
    begin
      Result:= pValue = 0.5;
    end;

    end.
    ''';

type
  TOpen = record
    Out: string;
    Err: string;
    Codes: string;
  end;

/// <summary>The runners' LintDbg: `lint pFile --db pDb --rules-dir pRules` with DRAGLINT_DEBUG=1, stdout + stderr.</summary>
function LintDbg(pFx: TC4Fx; const pEngine, pFile, pDb, pRules: string): string;
begin
  TS4.SetEnv('DRAGLINT_DEBUG', '1');
  try
    Result:= TDLProcess.Run(pEngine, ['lint', pFile, '--db', TT4fDb.Guard(pDb), '--rules-dir', pRules], pFx.Work, 180000).Both;  // dl:ok large-magic-number@72e8, magic-literal@72e8 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  finally
    TS4.SetEnv('DRAGLINT_DEBUG', '');
  end;
end;

/// <summary>Finds csc.exe the way the runner does (Framework64 first).</summary>
function FindCsc: string;
begin
  Result:= '';
  for var D: string in ['Framework64', 'Framework'] do
  begin
    var C: string:= TPath.Combine(GetEnvironmentVariable('WINDIR'), 'Microsoft.NET\' + D + '\v4.0.30319\csc.exe');
    if (Result = '') and TFile.Exists(C) then
      Result:= C;
  end;
end;

/// <summary>The runners' LspOpenStub: `lsp --db pDb --full-rules` with didOpen of pFx, the stub child substituted via env; the published codes and stderr.</summary>
function LspOpenStub(pFx: TC4Fx; const pEngine, pStub, pEmit, pDb, pFile, pText: string): TOpen;
begin
  var Stdin: string:= TS4.Hdr + TS4.Open(TS4.Uri(pFile), pText) + TT4fRpc.Frame(TT4fRpc.Msg(99, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));  // dl:ok large-magic-number@0e72 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check
  TS4.SetEnv('DRAGLINT_FULLRULES_CHILD_EXE', pStub);
  TS4.SetEnv('STUB_MODE', 'slowemit');
  TS4.SetEnv('STUB_SLEEP_MS', IntToStr(STUB_SLEEP_MS));
  TS4.SetEnv('STUB_JSON_FILE', pEmit);
  try
    var R: TT4fRpcResult:= TT4fRpc.Script(pEngine, ['lsp', '--db', TT4fDb.Guard(pDb), '--full-rules'], Stdin, pFx.Work, True, 300000);  // dl:ok large-magic-number@0a44, magic-literal@0a44 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    try
      Result.Out:= R.Proc.StdOut;
      Result.Err:= R.Proc.StdErr;
      Result.Codes:= '|';
      for var M: TMatch in TRegEx.Matches(R.Proc.StdOut, '"code":"([a-z0-9\-]+)"') do
        Result.Codes:= Result.Codes + M.Groups[1].Value + '|';
    finally
      R.Free;
    end;
  finally
    for var N: string in ['DRAGLINT_FULLRULES_CHILD_EXE', 'STUB_MODE', 'STUB_SLEEP_MS', 'STUB_JSON_FILE'] do
      TS4.SetEnv(N, '');
  end;
end;

procedure TDLT4fs4LspLibraryMarginGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4lm');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    var Eng: string:= TS4.Engine(Fx.P('eng'), '{"settings":{"defaultPlatform":"Win32","maxJobs":1},"indexes":{"outDir":"' +
      Fx.Work.Replace('\', '/') + '","sections":[{"name":"Lib","db":"library-Fixture.sqlite","source":"registry-libraries","platforms":["Win32"]}]}}');
    var Rules: string:= TPath.Combine(ExtractFilePath(Eng), 'rules');
    Fx.Put('src\uTypeFx.pas', FIXTURE);
    var Fn: string:= Fx.P('src\uTypeFx.pas');
    var LibDb: string:= Fx.P('library-Fixture.sqlite');
    var ProjDb: string:= Fx.P('Fixture.sqlite');
    FRec.Add(ID_SAN_LIB, TDLProcess.Run(Eng, ['index', Fx.P('src'), '--db', TT4fDb.Guard(LibDb)], Fx.Work, 180000).ExitCode = 0);  // dl:ok large-magic-number@d822, magic-literal@d822 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    FRec.Add(ID_SAN_PRJ, TDLProcess.Run(Eng, ['index', Fx.P('src'), '--db', TT4fDb.Guard(ProjDb)], Fx.Work, 180000).ExitCode = 0);  // dl:ok large-magic-number@0237, magic-literal@0237 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var Lib: string:= LintDbg(Fx, Eng, Fn, LibDb, Rules);
    var Proj: string:= LintDbg(Fx, Eng, Fn, ProjDb, Rules);
    FRec.Add(ID_SAN_STORE, TS2.Rx(Lib, 'store=True') and not TS2.Rx(Lib, 'fid=0\b'));
    FRec.Add(ID_B1, not TS2.Rx(Lib, '\[lint-checker\] type-aware'));
    FRec.Add(ID_B1B, not TS2.Rx(Lib, '\] float-equality-comparison:'));
    FRec.Add(ID_B2, TS2.Rx(Proj, '\[lint-checker\] type-aware'));
    FRec.Add(ID_B2B, TS2.Rx(Proj, '\] float-equality-comparison:'));
    // B3/B4: the LSP child budget, through the test-only substitute child
    var Csc: string:= FindCsc;
    var Stub: string:= Fx.P('FullRulesChildStub.exe');
    if Csc <> '' then
      TDLProcess.Run(Csc, ['/nologo', '/out:' + Stub, TDLPaths.Repo('tests\autotest\fixtures\lsp\FullRulesChildStub.cs')], Fx.Work, 180000);  // dl:ok large-magic-number@3d4f, magic-literal@3d4f -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    FRec.Add(ID_SAN_STUB, TFile.Exists(Stub), 'csc=' + Csc);
    if TFile.Exists(Stub) then
    begin
      // the stub's answer is a REAL lint array (project store) with the rule id made synthetic
      var Arr: string:= TDLProcess.Run(Eng, ['lint', Fn, '--db', TT4fDb.Guard(ProjDb), '--rules-dir', Rules, '--json'], Fx.Work, 180000).StdOut;  // dl:ok large-magic-number@14ae, magic-literal@14ae -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      Fx.Put('emit.json', Arr.Replace('float-equality-comparison', 'zz-stub-rule'));
      var Text: string:= Fx.Text('src\uTypeFx.pas');
      var SL: TOpen:= LspOpenStub(Fx, Eng, Stub, Fx.P('emit.json'), LibDb, Fn, Text);
      var SP: TOpen:= LspOpenStub(Fx, Eng, Stub, Fx.P('emit.json'), ProjDb, Fn, Text);
      FRec.Add(ID_B3, SL.Codes.Contains('|zz-stub-rule|'), SL.Err);
      FRec.Add(ID_B3B, not TS2.Rx(SL.Err, 'fallback'), SL.Err);
      FRec.Add(ID_B4, TS2.Rx(SP.Err, 'full-rules fallback to the subset') and not SP.Codes.Contains('|zz-stub-rule|'), SP.Err);
      FRec.Add(ID_B4B, TS4.CountAt(Stub) = 0);
    end;
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspLibraryMarginGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspLibraryMarginGuardTest.T1LspLibraryMarginGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspLibraryMarginGuardCheck', [ID_SAN_LIB, ID_SAN_PRJ, ID_SAN_STORE, ID_B1, ID_B1B, ID_B2, ID_B2B, ID_SAN_STUB, ID_B3, ID_B3B,
    ID_B4, ID_B4B]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspLibraryMarginGuardTest);

end.
