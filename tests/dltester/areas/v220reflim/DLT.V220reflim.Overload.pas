unit DLT.V220reflim.Overload;

/// <summary>create-overload, 2.2 limit F14: the heritage walk continues through the library index for an ancestor
/// class or an implemented interface the project index does not hold. A library ancestor's routine of the same
/// parameter list refuses (overload-collision); a library interface that does not declare the routine no longer
/// refuses; one that does still refuses (interface-method). The planned shape is applied through the compile gate.</summary>
/// <remarks>The fixture (fixtures\co) is a project (proj\CoProj) whose unit uses uCoLib from colib\. The project is
/// indexed BEFORE colib\ is copied next to it, so its index does not hold uCoLib; colib\CoLib.dpr is indexed on its
/// own and stands in for the platform library. Category v220reflim.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Interfaces,
  DRagLint.Refactor.CreateOverload;

type
  /// <summary>create-overload walks ancestors outside the project index through the library index.</summary>
  [TestFixture]
  [Category('v220reflim')]
  TDLV220reflimOverloadTest = class
  strict private
    FDir: string;
    FStore: ISymbolStore;
    FLib: ISymbolStore;
    function Setup(const pName: string): string;
    function Plan(const pTarget, pParams: string; const pArgs: TArray<string>; const pLib: ISymbolStore): TCreateOverloadPlan;
  public
    /// <summary>Copies and indexes the plan scenario and its library.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the stores and deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A library ancestor declares Grow(N: Integer): the same new list refuses with the library; without it the
    /// collision is not seen (the walk stopped at the project index).</summary>
    [Test] procedure LibraryAncestor_Collides;
    /// <summary>An implemented interface only the library holds: planned when it does not declare the routine,
    /// interface-method when it does; without the library it refuses as unknown.</summary>
    [Test] procedure LibraryInterface_IsWalked;
    /// <summary>The newly planned shape through the compile gate with --library-db: exit 0, the overload written, builds.</summary>
    [Test] procedure Gate_LibraryInterfaceShapeBuilds;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DRagLint.Storage.SQLite;

const
  SERVE_MS = 180000;
  APPLY_MS = 600000;
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path -- REVIEWED 2026-12-21 REFLIM2: the RAD Studio 37.0 rsvars.bat every DLTester gated apply needs; the test skips when it is absent (same constant as v210xsupverb)
  CO_APP = 'proj\uCoApp.pas';

{ Copies proj\, indexes it, THEN copies colib\ beside it and indexes that as the library. }
function TDLV220reflimOverloadTest.Setup(const pName: string): string;
begin
  Result:= TPath.Combine(FDir, pName);
  var Fx:= TDLPaths.Repo('tests\dltester\areas\v220reflim\fixtures\co');
  TDirectory.Copy(TPath.Combine(Fx, 'proj'), TPath.Combine(Result, 'proj'));
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(Result, 'proj\CoProj.dproj'),
    '--db', TPath.Combine(Result, 'co.sqlite'), '--library-db', 'none'], Result, SERVE_MS);
  Assert.AreEqual(0, R.ExitCode, 'FATAL: index of ' + pName + ': ' + R.StdOut + R.StdErr);
  TDirectory.Copy(TPath.Combine(Fx, 'colib'), TPath.Combine(Result, 'colib'));
  R:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(Result, 'colib\CoLib.dpr'),
    '--db', TPath.Combine(Result, 'lib.sqlite'), '--library-db', 'none'], Result, SERVE_MS);
  Assert.AreEqual(0, R.ExitCode, 'FATAL: index of the library of ' + pName + ': ' + R.StdOut + R.StdErr);
end;

procedure TDLV220reflimOverloadTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v220reflim-co');
  var Dir:= Setup('plan');
  FStore:= TSQLiteSymbolStore.Create(TPath.Combine(Dir, 'co.sqlite'), True);
  FLib:= TSQLiteSymbolStore.Create(TPath.Combine(Dir, 'lib.sqlite'), True);
  var Q:= TSQLiteSymbolStore(FStore).GetConnection.ExecSQLScalar('SELECT COUNT(*) FROM symbols WHERE name = ''TCoBase''');
  Assert.AreEqual(0, Integer(Q), 'FATAL: the project index must not hold TCoBase');
end;

procedure TDLV220reflimOverloadTest.TearDownFixture;
begin
  FStore:= nil;
  FLib:= nil;
  TDLWorkDir.Drop(FDir);
end;

function TDLV220reflimOverloadTest.Plan(const pTarget, pParams: string; const pArgs: TArray<string>;
  const pLib: ISymbolStore): TCreateOverloadPlan;
begin
  var Req:= Default(TCreateOverloadRequest);
  Req.Target:= pTarget;
  Req.NewParams:= pParams;
  Req.Args:= pArgs;
  Req.LibraryStore:= pLib;
  Result:= PlanCreateOverload(FStore, Req);
end;

procedure TDLV220reflimOverloadTest.LibraryAncestor_Collides;
begin
  var P:= Plan('uCoApp.TPlain.Grow', 'N: Integer', ['', 'N'], FLib);
  Assert.AreEqual('overload-collision', CreateOverloadRefusalCode(P.Refusal), P.Reason);
  Assert.Contains(P.Reason, 'TCoBase.Grow', 'the reason names the library routine');
  Assert.AreEqual('none', CreateOverloadRefusalCode(Plan('uCoApp.TPlain.Grow', 'const S: string', ['0', '0'], FLib).Refusal),
    'control: a list the library ancestor does not declare plans');
  Assert.AreEqual('none', CreateOverloadRefusalCode(Plan('uCoApp.TPlain.Grow', 'N: Integer', ['', 'N'], nil).Refusal),
    'without the library the ancestor is not seen');
end;

procedure TDLV220reflimOverloadTest.LibraryInterface_IsWalked;
begin
  var P:= Plan('uCoApp.TWidget.Paint', 'const S: string', ['0'], FLib);
  Assert.AreEqual('none', CreateOverloadRefusalCode(P.Refusal), P.Reason);
  P:= Plan('uCoApp.TWidget.Paint', 'const S: string', ['0'], nil);
  Assert.AreEqual('interface-method', CreateOverloadRefusalCode(P.Refusal), 'without the library: ' + P.Reason);
  Assert.Contains(P.Reason, 'ICoThing');
  P:= Plan('uCoApp.TWidget.Ping', 'const S: string', [], FLib);
  Assert.AreEqual('interface-method', CreateOverloadRefusalCode(P.Refusal), 'the library interface declares Ping: ' + P.Reason);
  Assert.Contains(P.Reason, 'uCoLib.pas', 'the reason names where the library declares it');
end;

procedure TDLV220reflimOverloadTest.Gate_LibraryInterfaceShapeBuilds;
begin
  if not TFile.Exists(RSVARS) then
  begin
    Assert.Pass('SKIP the gated apply: no rsvars.bat');
    Exit;
  end;
  var Dir:= Setup('gate');
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['create-overload', '--name', 'uCoApp.TWidget.Paint', '--signature',
    'const S: string', '--body-args', '0', '--db', TPath.Combine(Dir, 'co.sqlite'), '--library-db', TPath.Combine(Dir, 'lib.sqlite'),
    '--apply', '--project', TPath.Combine(Dir, 'proj\CoProj.dproj'), '--rsvars', RSVARS], Dir, APPLY_MS);
  Assert.AreEqual(0, R.ExitCode, R.StdOut + R.StdErr);
  var Text:= TFile.ReadAllText(TPath.Combine(Dir, CO_APP), TEncoding.ASCII);
  Assert.Contains(Text, 'procedure Paint(const S: string); overload;', 'the overload is declared');
  Assert.Contains(Text, 'Paint(0);', 'its body calls the old routine');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220reflimOverloadTest);

end.
