unit DLT.T2d1.CyclefixDotted;

/// <summary>`cycles --fix --unit` with a dotted unit name: the group holding Cf.Beta is selected (not the
/// "in no circular group" refusal), with and without the .pas suffix, plus a positive control.</summary>
/// <remarks>Twin of tests\autotest\run_cyclefix_dotted_unit.ps1 (7 checks -> 7 tests, same expectations, one test per runner check).
/// Fixture tests\fixtures\cyclefix\includeclause is copied into a scratch folder with CfBeta renamed to the
/// dotted unit Cf.Beta. Category t2d1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_cyclefix_dotted_unit.ps1 twin.</summary>
  [TestFixture]
  [Category('t2d1')]
  TDLT2d1CyclefixDottedTest = class
  strict private
    FWork: string;
    FRoot: string;
    FDb: string;
    FDproj: string;
    FIndexCode: Integer;
    function Invoke(const pUnit: string; out pOut: string): Integer;
  public
    /// <summary>Stages the dotted fixture and indexes it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>fixture: the dotted unit is named in the .dpr and the .dproj.</summary>
    [Test] procedure Fixture_DottedNamed;
    /// <summary>fixture indexed exit=0.</summary>
    [Test] procedure Fixture_Indexed;
    /// <summary>c: --unit cfalpha selects the group.</summary>
    [Test] procedure C_UndottedSelects;
    /// <summary>a: --unit Cf.Beta selects the group.</summary>
    [Test] procedure A_DottedSelects;
    /// <summary>a: the run is the same group as --unit cfalpha (same exit).</summary>
    [Test] procedure A_SameGroupAsUndotted;
    /// <summary>b: --unit Cf.Beta.pas selects it too.</summary>
    [Test] procedure B_PasSuffixSelects;
    /// <summary>pc: --unit Cf still refuses with exit 2.</summary>
    [Test] procedure PC_TruncatedStillRefuses;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2d1.Common;

const
  NO_GROUP = 'is in no circular group';

function TDLT2d1CyclefixDottedTest.Invoke(const pUnit: string; out pOut: string): Integer;
begin
  var R:= TDA.Run(['cycles', '--fix', '--project', FDproj, '--db', FDb, '--unit', pUnit, '--no-compile', '--format', 'json',
    '--library-db', 'none'], FWork);
  pOut:= R.Both;
  Result:= R.ExitCode;
end;

procedure TDLT2d1CyclefixDottedTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d1-cfdotted');
  FRoot:= TPath.Combine(FWork, 'dotted');
  TDirectory.CreateDirectory(FRoot);
  var Fix: string:= TDLPaths.Repo('tests\fixtures\cyclefix\includeclause');
  for var N: string in ['CfAlpha.pas', 'IncludeClause.dpr', 'IncludeClause.dproj'] do
  begin
    var T: string:= TDA.Text(TPath.Combine(Fix, N));
    if N = 'CfAlpha.pas' then
      T:= T.Replace('{$I CfAlpha.Uses.inc}', TDA.Text(TPath.Combine(Fix, 'CfAlpha.Uses.inc')).TrimRight([#13, #10]));
    TDA.Write(TPath.Combine(FRoot, N), TDA.RxReplace(T, '\bCfBeta\b', 'Cf.Beta'));
  end;
  TDA.Write(TPath.Combine(FRoot, 'Cf.Beta.pas'), TDA.RxReplace(TDA.Text(TPath.Combine(Fix, 'CfBeta.pas')), '\bCfBeta\b', 'Cf.Beta'));
  FDproj:= TPath.Combine(FRoot, 'IncludeClause.dproj');
  FDb:= TPath.Combine(FWork, 'dotted.sqlite');
  FIndexCode:= TDA.Run(['index', '--project', FDproj, '--db', FDb, '--library-db', 'none'], FWork).ExitCode;
end;

procedure TDLT2d1CyclefixDottedTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d1CyclefixDottedTest.Fixture_Indexed;
begin
  Assert.AreEqual(0, FIndexCode, 'fixture indexed');
end;

procedure TDLT2d1CyclefixDottedTest.Fixture_DottedNamed;
begin
  Assert.IsTrue(TDA.Rx(TDA.Text(TPath.Combine(FRoot, 'IncludeClause.dpr')), 'Cf\.Beta in ''Cf\.Beta\.pas''') and
    TDA.Rx(TDA.Text(FDproj), 'Include="Cf\.Beta\.pas"'), 'dotted unit named in .dpr and .dproj');
end;

procedure TDLT2d1CyclefixDottedTest.C_UndottedSelects;
begin
  var O: string;
  var Rc: Integer:= Invoke('cfalpha', O);
  Assert.IsTrue((Rc <> 2) and not O.Contains(NO_GROUP), 'rc=' + IntToStr(Rc) + ' ' + O);
end;

procedure TDLT2d1CyclefixDottedTest.A_DottedSelects;
begin
  var O: string;
  var Rc: Integer:= Invoke('Cf.Beta', O);
  Assert.IsTrue((Rc <> 2) and not O.Contains(NO_GROUP), 'rc=' + IntToStr(Rc) + ' ' + O);
end;

procedure TDLT2d1CyclefixDottedTest.A_SameGroupAsUndotted;
begin
  var O, O2: string;
  Assert.AreEqual(Invoke('cfalpha', O2), Invoke('Cf.Beta', O), 'same group as cfalpha (same exit)');
end;

procedure TDLT2d1CyclefixDottedTest.B_PasSuffixSelects;
begin
  var O: string;
  var Rc: Integer:= Invoke('Cf.Beta.pas', O);
  Assert.IsTrue((Rc <> 2) and not O.Contains(NO_GROUP), 'rc=' + IntToStr(Rc) + ' ' + O);
end;

procedure TDLT2d1CyclefixDottedTest.PC_TruncatedStillRefuses;
begin
  var O: string;
  var Rc: Integer:= Invoke('Cf', O);
  Assert.IsTrue((Rc = 2) and O.Contains('unit Cf ' + NO_GROUP), 'rc=' + IntToStr(Rc) + ' ' + O);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d1CyclefixDottedTest);

end.
