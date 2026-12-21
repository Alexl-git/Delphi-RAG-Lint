unit DLT.V210introfix.Wording;

/// <summary>Four texts that disagreed with what the engine does: the rename plan and its --apply, the cycles plan and its
/// fix, the explorer's project name, and the dry-run verbs of mcp-config.</summary>
/// <remarks>Every test spawns the engine (TT4e7Fx / TT3s4.Eng), so DLTESTER_ENGINE_EXE decides RED or GREEN. Each has a
/// positive control: the scenario that used to disagree is proved to exist first. Category v210introfix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>Plan and apply agree; plan and fix agree; the explorer names the project; mcp-config speaks plainly.</summary>
  [TestFixture]
  [Category('v210introfix')]
  TDLV210IntroFixTest = class
  strict private
    FFx: TT4e7Fx;
    procedure PutCycle;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A rename plan proved with the manifest library says that --apply needs --library-db; apply still refuses without it.</summary>
    [Test] procedure RenamePlanSaysWhatApplyNeeds;
    /// <summary>A plan that names its own library gives no such warning (control).</summary>
    [Test] procedure RenamePlanWithLibraryDbIsQuiet;
    /// <summary>cycles --plan calls an unused interface uses entry unused, as its own step 2 does, not unresolved.</summary>
    [Test] procedure CyclesPlanAgreesWithItsUsesStep;
    /// <summary>explorer --json names the project after the .dproj / .dpr, not after the database file.</summary>
    [Test] procedure ExplorerNamesTheProject;
    /// <summary>--help no longer names the internal project as a value of --impl; orm is the value, orm3 the accepted old spelling.</summary>
    [Test] procedure HelpNamesNoInternalProject;
    /// <summary>mcp-config --dry-run says would-add, never would-added; a real run still says added.</summary>
    [Test] procedure McpConfigDryRunWording;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s4.Common;

const
  APP = 'program App;'#10'uses'#10'  Shop.Customers in ''Shop.Customers.pas'','#10'  Shop.Orders in ''Shop.Orders.pas'';'#10'begin'#10'end.'#10;
  CUSTOMERS = 'unit Shop.Customers;'#10'interface'#10'type'#10'  TCustomer = class'#10'    function OrderCount: Integer;'#10'  end;'#10 +
    'implementation'#10'uses'#10'  Shop.Orders;'#10'function TCustomer.OrderCount: Integer;'#10'begin'#10'  Result:= CountOrdersFor(''x'');'#10'end;'#10'end.'#10;
  ORDERS = 'unit Shop.Orders;'#10'interface'#10'uses'#10'  Shop.Customers;'#10'type'#10'  TOrder = class'#10'    function Amount: Double;'#10'  end;'#10 +
    'function CountOrdersFor(const pCustomer: string): Integer;'#10'implementation'#10'function TOrder.Amount: Double;'#10'begin'#10'  Result:= 1;'#10'end;'#10 +
    'function CountOrdersFor(const pCustomer: string): Integer;'#10'begin'#10'  Result:= 0;'#10'end;'#10'end.'#10;

procedure TDLV210IntroFixTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210introfix');
end;

procedure TDLV210IntroFixTest.TearDown;
begin
  FFx.Free;
end;

procedure TDLV210IntroFixTest.PutCycle;
begin
  FFx.Put('src\App.dpr', APP);
  FFx.Put('src\Shop.Customers.pas', CUSTOMERS);
  FFx.Put('src\Shop.Orders.pas', ORDERS);
end;

procedure TDLV210IntroFixTest.RenamePlanSaysWhatApplyNeeds;
begin
  var Lib: string:= TT3s4.MakeLib(FFx);
  var Lab: TRnLab:= TT3s4.NewLab(FFx, 'tests\fixtures\refactor\rename', 'app', 'PrecRen.dproj');
  // the miniature library as the manifest's Win64 library: the plan reads it implicitly, a write must not
  TT3s4.PutAscii(FFx.P('manifest.json'), TT3s4.Lines(['{ "indexes": { "sections": [',
    '  { "name": "LIB", "source": "registry-libraries", "platforms": ["Win64"], "db": "' + Lib.Replace('\', '\\') + '" }', ']}}']));
  SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(FFx.P('manifest.json')));
  try
    var Plan: TDLProcResult:= TT3s4.Eng(FFx, ['rename', '--kind', 'symbol', '--name', 'RnTypes.TKid.Twice', '--to', 'Twice2', '--db', Lab.Db, '--platform', 'Win64', '--plan']);
    Assert.AreEqual(0, Plan.ExitCode, 'plan: ' + Plan.Both);
    Assert.Contains(Plan.Both, 'proved: --apply', 'control: the plan calls it proved');
    var Apply: TDLProcResult:= TT3s4.Eng(FFx, ['rename', '--kind', 'symbol', '--name', 'RnTypes.TKid.Twice', '--to', 'Twice2', '--db', Lab.Db,
      '--project', Lab.Dproj, '--apply', '--no-backup']);
    Assert.AreEqual(2, Apply.ExitCode, 'control: apply without --library-db still refuses: ' + Apply.Both);
    Assert.Contains(Apply.Both, 'no-library', 'control: and names why');
    Assert.Contains(Plan.Both, 'apply needs: --library-db', 'the plan says what apply needs');
  finally
    SetEnvironmentVariable('DRAGLINT_MANIFEST', nil);
  end;
end;

procedure TDLV210IntroFixTest.RenamePlanWithLibraryDbIsQuiet;
begin
  var Lib: string:= TT3s4.MakeLib(FFx);
  var Lab: TRnLab:= TT3s4.NewLab(FFx, 'tests\fixtures\refactor\rename', 'app', 'PrecRen.dproj');
  var Plan: TDLProcResult:= TT3s4.Eng(FFx, ['rename', '--kind', 'symbol', '--name', 'RnTypes.TKid.Twice', '--to', 'Twice2', '--db', Lab.Db,
    '--library-db', Lib, '--plan']);
  Assert.AreEqual(0, Plan.ExitCode, 'plan: ' + Plan.Both);
  Assert.Contains(Plan.Both, 'proved: --apply', 'control: proved');
  Assert.DoesNotContain(Plan.Both, 'apply needs:', 'nothing to warn about');
end;

procedure TDLV210IntroFixTest.CyclesPlanAgreesWithItsUsesStep;
begin
  PutCycle;
  var R: TC4Res:= FFx.IndexProj(FFx.P('src\App.dpr'), FFx.Db, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
  var Plan: TC4Res:= FFx.Run(['cycles', '--db', FFx.Db, '--plan']);
  Assert.Contains(Plan.Out, 'nothing from it is used there any more -> **remove** it from the interface uses', 'control: step 2 removes the entry');
  Assert.DoesNotContain(Plan.Out, 'could not resolve', 'the why-line does not claim the symbol is unresolved');
  Assert.Contains(Plan.Out, 'the uses entry is unused', 'the why-line says the entry is unused');
end;

procedure TDLV210IntroFixTest.ExplorerNamesTheProject;
begin
  PutCycle;
  var Db: string:= FFx.P('demo.sqlite');
  var R: TC4Res:= FFx.IndexProj(FFx.P('src\App.dpr'), Db, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
  var Ex: TC4Res:= FFx.Run(['explorer', '--db', Db, '--json']);
  Assert.AreEqual(0, Ex.Code, 'explorer: ' + Ex.Out);
  Assert.Contains(Ex.Out, '"project":"App"', 'the project, not the database file');
  Assert.DoesNotContain(Ex.Out, '"project":"demo"', 'control: the old wording is gone');
end;

procedure TDLV210IntroFixTest.HelpNamesNoInternalProject;
begin
  var H: TC4Res:= FFx.Run(['--help']);
  Assert.Contains(H.Out, '--impl none|orm]', 'control: the flag is listed, with the generic value');
  Assert.DoesNotContain(LowerCase(H.Out), 'orm3', 'no internal project name in the public help');
  var Repo: string:= FFx.P('r.dlrepo');
  Assert.AreEqual(0, FFx.Run(['repo', 'init', '--repo', Repo]).Code, 'repo init');
  for var V in ['orm', 'orm3'] do
  begin
    var R: TC4Res:= FFx.Run(['repo', 'gen-lookup-layer', '--repo', Repo, '--client-dir', FFx.P('proj\COMMON\OBJECTS'), '--impl', V]);
    Assert.AreEqual(1, R.Code, V + ': the value is accepted and the forbidden folder is refused: ' + R.Out);
    Assert.Contains(R.Out, 'COMMON', V);
  end;
end;

procedure TDLV210IntroFixTest.McpConfigDryRunWording;
begin
  PutCycle;
  var Db: string:= FFx.P('demo.sqlite');
  Assert.AreEqual(0, FFx.IndexProj(FFx.P('src\App.dpr'), Db, ['--library-db', 'none']).Code, 'index');
  var Cfg: string:= FFx.P('cfg.json');
  var Dry: TC4Res:= FFx.Run(['mcp-config', '--claude-code', '--dry-run', '--db', Db, '--config-path', Cfg]);
  Assert.AreEqual(0, Dry.Code, 'dry: ' + Dry.Out);
  Assert.Contains(Dry.Out, 'Action: would-add', 'plain wording');
  Assert.DoesNotContain(Dry.Out, 'would-added', 'not the past tense of something not done');
  Assert.IsFalse(TFile.Exists(Cfg), 'control: a dry run writes nothing');
  var Real: TC4Res:= FFx.Run(['mcp-config', '--claude-code', '--db', Db, '--config-path', Cfg]);
  Assert.Contains(Real.Out, 'Action: added', 'control: the real run says added: ' + Real.Out);
  var Rem: TC4Res:= FFx.Run(['mcp-config', '--claude-code', '--remove', '--dry-run', '--config-path', Cfg]);
  Assert.Contains(Rem.Out, 'Action: would-remove', 'remove on a dry run');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210IntroFixTest);

end.
