unit DLT.D2b2.DocApplyRefusesUnseenCalls;

/// <summary>document --apply refuses to drop an outbound Calls entry whose unit the DB cannot see (run_doc_apply_refuses_unseen_calls.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_apply_refuses_unseen_calls.ps1 (11 checks -> 11 tests). Category d2b2.
/// REFUSE (narrow DB): byte-identical, says REFUSED, names uB.Q, exit 1 (0 before 2.16). CONTROL: the wide DB is not refused.
/// DRIFT: a call that really went, unit indexed, is reaped (positive control: the writer still writes).
/// The steps are order-dependent, so one fixture setup runs them all and each test reads a recorded result.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Narrow-DB refusal, wide-DB control and drift reaping.</summary>
  [TestFixture]
  [Category('d2b2')]
  TDLD2b2DocApplyRefusesUnseenCallsTest = class
  strict private
    FWork: string;
    FNarrowExit: Integer;
    FWideApplyExit: Integer;
    FHasCall: Boolean;
    FSame: Boolean;
    FRefOut: string;
    FRefExit: Integer;
    FCtlOut: string;
    FDriftText: string;
    FDriftOut: string;
  public
    /// <summary>Runs the whole scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>setup: narrow index (uA only) exits 0.</summary>
    [Test] procedure SetupNarrowIndex;
    /// <summary>setup: block written from the WIDE db.</summary>
    [Test] procedure SetupBlockWrittenFromWide;
    /// <summary>setup: block carries Calls: uB.Q.</summary>
    [Test] procedure SetupBlockCarriesCall;
    /// <summary>REFUSE the file is byte-identical.</summary>
    [Test] procedure RefuseByteIdentical;
    /// <summary>REFUSE the run says REFUSED.</summary>
    [Test] procedure RefuseSaysRefused;
    /// <summary>REFUSE the run names the entry.</summary>
    [Test] procedure RefuseNamesEntry;
    /// <summary>REFUSE exit 1 (0 before 2.16).</summary>
    [Test] procedure RefuseExitOne;
    /// <summary>CONTROL wide db is not refused.</summary>
    [Test] procedure ControlWideNotRefused;
    /// <summary>DRIFT reaped with the unit indexed (positive control).</summary>
    [Test] procedure DriftReaped;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.WorkDir,
  DLT.Doc1.Util;

procedure TDLD2b2DocApplyRefusesUnseenCallsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('d2b2refuseunseen');
  var A: string:= FWork + '\a';
  var B: string:= FWork + '\b';
  TDirectory.CreateDirectory(A);
  TDirectory.CreateDirectory(B);
  TD1.Put(B + '\uB.pas', 'unit uB;'#10'interface'#10'procedure Q;'#10'implementation'#10'procedure Q; begin end;'#10'end.'#10);
  var UA: string:= A + '\uA.pas';
  TD1.Put(UA, 'unit uA;'#10'interface'#10'uses uB;'#10'procedure P;'#10'implementation'#10 +
    'procedure P; begin Q; end;'#10'procedure R; begin P; end;'#10'end.'#10);
  var Narrow: string:= FWork + '\narrow.sqlite';
  var Wide: string:= FWork + '\wide.sqlite';
  TD1.Spawn(['index', A, '--db', Wide], FWork);
  TD1.Spawn(['index', B, '--db', Wide], FWork);
  FNarrowExit:= TD1.Spawn(['index', A, '--db', Narrow], FWork).ExitCode;
  FWideApplyExit:= TD1.Spawn(['document', '--unit', UA, '--db', Wide, '--apply'], FWork).ExitCode;
  var Before: string:= TD1.Get(UA);
  FHasCall:= TD1.M(Before, 'Calls: uB\.Q');
  var H0: string:= TD1.Md5(UA);
  var R := TD1.Spawn(['document', '--unit', UA, '--db', Narrow, '--apply'], FWork);
  FSame:= H0 = TD1.Md5(UA);
  FRefOut:= R.Both;
  FRefExit:= R.ExitCode;
  FCtlOut:= TD1.Spawn(['document', '--unit', UA, '--db', Wide, '--apply'], FWork).Both;
  var Injected: string:= TD1.Get(UA);
  var P: Integer:= Injected.IndexOf('implementation');
  Injected:= Injected.Substring(0, P) + 'implementation'#13#10'procedure P; begin end;'#13#10 +
    'procedure R; begin P; end;'#13#10'end.'#13#10;
  TD1.Put(UA, Injected);
  TD1.Spawn(['index', A, '--db', Wide], FWork);
  FDriftOut:= TD1.Spawn(['document', '--unit', UA, '--db', Wide, '--apply'], FWork).Both;
  FDriftText:= TD1.Get(UA);
end;

procedure TDLD2b2DocApplyRefusesUnseenCallsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b2DocApplyRefusesUnseenCallsTest.SetupNarrowIndex;
begin
  Assert.AreEqual(0, FNarrowExit, 'narrow index exit');
end;

procedure TDLD2b2DocApplyRefusesUnseenCallsTest.SetupBlockWrittenFromWide;
begin
  Assert.AreEqual(0, FWideApplyExit, 'wide apply exit');
end;

procedure TDLD2b2DocApplyRefusesUnseenCallsTest.SetupBlockCarriesCall;
begin
  Assert.IsTrue(FHasCall, 'block has no Calls: uB.Q');
end;

procedure TDLD2b2DocApplyRefusesUnseenCallsTest.RefuseByteIdentical;
begin
  Assert.IsTrue(FSame, 'file changed by the narrow-db apply');
end;

procedure TDLD2b2DocApplyRefusesUnseenCallsTest.RefuseSaysRefused;
begin
  Assert.IsTrue(TD1.M(FRefOut, 'REFUSED'), FRefOut);
end;

procedure TDLD2b2DocApplyRefusesUnseenCallsTest.RefuseNamesEntry;
begin
  Assert.IsTrue(TD1.M(FRefOut, 'uB\.Q'), FRefOut);
end;

procedure TDLD2b2DocApplyRefusesUnseenCallsTest.RefuseExitOne;
begin
  Assert.AreEqual(1, FRefExit, 'exit');
end;

procedure TDLD2b2DocApplyRefusesUnseenCallsTest.ControlWideNotRefused;
begin
  Assert.IsFalse(TD1.M(FCtlOut, 'REFUSED'), FCtlOut);
end;

procedure TDLD2b2DocApplyRefusesUnseenCallsTest.DriftReaped;
begin
  Assert.IsTrue((not TD1.M(FDriftText, 'Calls: uB\.Q')) and (not TD1.M(FDriftOut, 'REFUSED')), FDriftText);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DocApplyRefusesUnseenCallsTest);

end.
