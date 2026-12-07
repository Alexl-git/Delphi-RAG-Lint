unit DLT.T4bs4.CliB03DeadcodeUsedUnit;

/// <summary>Twin of run_v1511_CLI_b03_deadcode_used_unit.ps1: find-deadcode (v1511 CLI B03): a unit named in a program or library uses clause is not a dead-code candidate, an orphan unit still is, --kind unit lists only the orphan.</summary>
/// <remarks>Same 6 checks as the runner (one test per Check line). Fixture tests\fixtures\t2-library-root-150 (top-level files) plus an orphan unit and a P2.dpr written in the scratch folder. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_CLI_b03_deadcode_used_unit.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4CliB03DeadcodeUsedUnitTest = class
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
    procedure T1CliB03DeadcodeUsedUnitCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;


procedure TDLT4bs4CliB03DeadcodeUsedUnitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4b03');
  try
    var FxRel: string:= 'tests\fixtures\t2-library-root-150';
    TT4s.CopyTop(Fx, FxRel, 'lib');
    Fx.Put('lib\uOrphanUnit.pas', 'unit uOrphanUnit;'#10#10'interface'#10#10'implementation'#10#10'end.'#10);
    var DbL: string:= Fx.P('lib.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', DbL]);
    var OutL: string:= TT3.Go(Fx, ['find-deadcode', '--db', DbL]).Both;
    FRec.Add('library: uT2LibUnit (in T2Lib uses) is not a dead-code candidate', not TT4s.Rx(OutL, '(?m)^uT2LibUnit\s+\[unit\]'), OutL);
    FRec.Add('library: positive control -- the orphan unit IS listed', TT4s.Rx(OutL, '(?m)^uOrphanUnit\s+\[unit\]'), OutL);
    FRec.Add('library: the library root T2Lib is not listed', not TT4s.Rx(OutL, '(?m)^T2Lib\s+\['), OutL);
    TDirectory.CreateDirectory(Fx.P('prog'));
    TFile.Copy(Fx.P('lib\uT2LibUnit.pas'), Fx.P('prog\uT2LibUnit.pas'), True);
    Fx.Put('prog\P2.dpr', 'program P2;'#10#10'uses'#10'  uT2LibUnit in ''uT2LibUnit.pas'';'#10#10'begin'#10'end.'#10);
    var DbP: string:= Fx.P('prog.sqlite');
    TT3.Go(Fx, ['index', Fx.P('prog'), '--db', DbP]);
    var OutP: string:= TT3.Go(Fx, ['find-deadcode', '--db', DbP]).Both;
    FRec.Add('program: uT2LibUnit (in P2 uses) is not a dead-code candidate', not TT4s.Rx(OutP, '(?m)^uT2LibUnit\s+\[unit\]'), OutP);
    FRec.Add('program: T2Twice (never called) is still listed', TT4s.Rx(OutP, '(?m)^uT2LibUnit\.T2Twice\s+\[function\]'), OutP);
    var OutK: string:= TT3.Go(Fx, ['find-deadcode', '--db', DbL, '--kind', 'unit']).Both;
    FRec.Add('--kind unit: only the orphan unit', TT4s.Rx(OutK, '(?m)^uOrphanUnit\s+\[unit\]') and TT4s.Rx(OutK, 'Found 1 dead-code'), OutK);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4CliB03DeadcodeUsedUnitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4CliB03DeadcodeUsedUnitTest.T1CliB03DeadcodeUsedUnitCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CliB03DeadcodeUsedUnitCheck', ['library: uT2LibUnit (in T2Lib uses) is not a dead-code candidate',
    'library: positive control -- the orphan unit IS listed',
    'library: the library root T2Lib is not listed',
    'program: uT2LibUnit (in P2 uses) is not a dead-code candidate',
    'program: T2Twice (never called) is still listed',
    '--kind unit: only the orphan unit']);
  TDUnitX.RegisterTestFixture(TDLT4bs4CliB03DeadcodeUsedUnitTest);

end.