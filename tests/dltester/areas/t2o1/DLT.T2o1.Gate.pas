unit DLT.T2o1.Gate;

/// <summary>Twin of run_v161_GATE.ps1 check S1: the stand-down control channel admits `lint --fix` (ControlChannelEnabledFor names it), the precondition of the compile-gated lint --fix --apply listening for `drag-lint shutdown --db`.</summary>
/// <remarks>PARTIAL: G1 and its positive control P1 run the gated verb with an rsvars stub that parks the after-build (a real dcc64 compile gate, parked ping processes, a stand-down) -- no twin; they are skipped for a compiler build exactly as the runner skips them without rsvars.bat. S1 is a source check of src\core\DRagLint.Core.ControlChannel.pas. Category t2o1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v161_GATE.ps1 (S1) twin.</summary>
  [TestFixture]
  [Category('t2o1')]
  TDLT2o1GateTest = class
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
    procedure O1GateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

procedure TDLT2o1GateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  { 1.67 TAILS167B appended 'data' after 'lint --fix': the name may sit anywhere in the list, not only last. }
  var Src: string:= TFile.ReadAllText(TDLPaths.Repo('src\core\DRagLint.Core.ControlChannel.pas'));
  FRec.Add('S1 ControlChannelEnabledFor names ''lint --fix''', TRegEx.IsMatch(Src, 'function ControlChannelEnabledFor\(.*?MatchText\(ACommand, \[[^\]]*''lint --fix''[^\]]*\]\)', [roSingleLine]), 'the source no longer lists lint --fix');
end;

procedure TDLT2o1GateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2o1GateTest.O1GateCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('O1GateCheck', ['S1 ControlChannelEnabledFor names ''lint --fix''']);
  TDUnitX.RegisterTestFixture(TDLT2o1GateTest);

end.
