unit DLT.D2b3.Multidb;

/// <summary>document --unit with a second --db surfaces the callers held only in the extra store (run_doc_multidb.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_multidb.ps1 (9 tests, same expectations). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Identifies one recorded check of the fixture.</summary>
  TChkId = (ckLibDbBuilt,
    ckAppDbBuilt,
    ckAppADbBuilt,
    ckScenarioAExitsZero,
    ckScenarioANoCaller,
    ckAppBDbBuilt,
    ckScenarioBExitsZero,
    ckScenarioBCalledFrom,
    ckScenarioBSurfacesCaller);

  /// <summary>Scenario A (single db, no caller) and scenario B (extra db, caller surfaced).</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3MultidbTest = class
  strict private
    FWork: string;
    FFlags: array[TChkId] of Boolean;
    FMsgs: array[TChkId] of string;
    procedure Chk(pIdx: TChkId; pOk: Boolean; const pMsg: string);
    procedure Pass(pIdx: TChkId);
  public
    /// <summary>Runs both scenarios once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>lib db built.</summary>
    [Test] procedure LibDbBuilt;
    /// <summary>app db built.</summary>
    [Test] procedure AppDbBuilt;
    /// <summary>appA db built.</summary>
    [Test] procedure AppADbBuilt;
    /// <summary>scenario A: apply exit 0.</summary>
    [Test] procedure ScenarioAExitsZero;
    /// <summary>scenario A: single-db has no uApp caller.</summary>
    [Test] procedure ScenarioANoCaller;
    /// <summary>appB db built.</summary>
    [Test] procedure AppBDbBuilt;
    /// <summary>scenario B: apply exit 0.</summary>
    [Test] procedure ScenarioBExitsZero;
    /// <summary>scenario B: has a Called from: line.</summary>
    [Test] procedure ScenarioBCalledFrom;
    /// <summary>scenario B: multi-db surfaces the uApp caller.</summary>
    [Test] procedure ScenarioBSurfacesCaller;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Doc1.Util,
  DLT.Engine,
  DLT.WorkDir;

const
  CLib = '''
unit uLib;
interface
function Compute(const A: Integer): Integer;
implementation
function Compute(const A: Integer): Integer;
begin
  Result := A * 2;
end;
end.
''';
  CApp = '''
unit uApp;
interface
uses uLib;
procedure Run;
implementation
procedure Run;
begin
  Compute(21);
end;
end.
''';

procedure TDLD2b3MultidbTest.Chk(pIdx: TChkId; pOk: Boolean; const pMsg: string);
begin
  FFlags[pIdx]:= pOk;
  FMsgs[pIdx]:= pMsg;
end;

procedure TDLD2b3MultidbTest.Pass(pIdx: TChkId);
begin
  Assert.IsTrue(FFlags[pIdx], FMsgs[pIdx]);
end;

procedure TDLD2b3MultidbTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('d2b3multidb');
  var LibDir: string:= FWork + '\lib';
  var AppDir: string:= FWork + '\app';
  TDirectory.CreateDirectory(LibDir);
  TDirectory.CreateDirectory(AppDir);
  TD1.Put(LibDir + '\uLib.pas', CLib);
  TD1.Put(AppDir + '\uApp.pas', CApp);
  var LibDb: string:= FWork + '\lib.sqlite';
  var AppDb: string:= FWork + '\app.sqlite';
  TDLEngine.Run(['index', LibDir, '--db', LibDb], FWork);
  TDLEngine.Run(['index', AppDir, '--db', AppDb], FWork);
  Chk(ckLibDbBuilt, TFile.Exists(LibDb), 'lib.sqlite missing');
  Chk(ckAppDbBuilt, TFile.Exists(AppDb), 'app.sqlite missing');
  // scenario A: single db
  var ADir: string:= FWork + '\applyA';
  TDirectory.CreateDirectory(ADir);
  var AFile: string:= ADir + '\uLib.pas';
  TFile.Copy(LibDir + '\uLib.pas', AFile, True);
  var ADb: string:= FWork + '\appA.sqlite';
  TDLEngine.Run(['index', ADir, '--db', ADb], FWork);
  Chk(ckAppADbBuilt, TFile.Exists(ADb), 'appA.sqlite missing');
  var EcA: Integer:= TD1.Spawn(['document', '--unit', AFile, '--db', ADb, '--apply', '--no-backup'], FWork).ExitCode;
  Chk(ckScenarioAExitsZero, EcA = 0, 'exit ' + EcA.ToString);
  var SrcA: string:= TD1.Get(AFile);
  Chk(ckScenarioANoCaller, not TD1.M(SrcA, 'uApp'), SrcA);  // dl:ok duplicate-code@564e -- REVIEWED 2026-12-03 DTEST2b: scenario A (one db) and scenario B (extra db) deliberately mirror the old runner's two blocks so each reads on its own
  // scenario B: extra db
  var BDir: string:= FWork + '\applyB';
  TDirectory.CreateDirectory(BDir);
  var BFile: string:= BDir + '\uLib.pas';
  TFile.Copy(LibDir + '\uLib.pas', BFile, True);
  var BDb: string:= FWork + '\appB.sqlite';
  TDLEngine.Run(['index', BDir, '--db', BDb], FWork);
  Chk(ckAppBDbBuilt, TFile.Exists(BDb), 'appB.sqlite missing');
  var EcB: Integer:= TD1.Spawn(['document', '--unit', BFile, '--db', BDb, '--db', AppDb, '--apply', '--no-backup'], FWork).ExitCode;
  Chk(ckScenarioBExitsZero, EcB = 0, 'exit ' + EcB.ToString);
  var SrcB: string:= TD1.Get(BFile);
  Chk(ckScenarioBCalledFrom, TD1.M(SrcB, 'Called from:'), SrcB);
  Chk(ckScenarioBSurfacesCaller, TD1.M(SrcB, 'Called from:[^\r\n]*uApp'), SrcB);
end;

procedure TDLD2b3MultidbTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3MultidbTest.LibDbBuilt;
begin
  Pass(ckLibDbBuilt);
end;

procedure TDLD2b3MultidbTest.AppDbBuilt;
begin
  Pass(ckAppDbBuilt);
end;

procedure TDLD2b3MultidbTest.AppADbBuilt;
begin
  Pass(ckAppADbBuilt);
end;

procedure TDLD2b3MultidbTest.ScenarioAExitsZero;
begin
  Pass(ckScenarioAExitsZero);
end;

procedure TDLD2b3MultidbTest.ScenarioANoCaller;
begin
  Pass(ckScenarioANoCaller);
end;

procedure TDLD2b3MultidbTest.AppBDbBuilt;
begin
  Pass(ckAppBDbBuilt);
end;

procedure TDLD2b3MultidbTest.ScenarioBExitsZero;
begin
  Pass(ckScenarioBExitsZero);
end;

procedure TDLD2b3MultidbTest.ScenarioBCalledFrom;
begin
  Pass(ckScenarioBCalledFrom);
end;

procedure TDLD2b3MultidbTest.ScenarioBSurfacesCaller;
begin
  Pass(ckScenarioBSurfacesCaller);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3MultidbTest);

end.
