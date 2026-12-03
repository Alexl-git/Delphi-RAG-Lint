unit DLT.D2b2.DocApplyRefuseCappedCalls;

/// <summary>document --apply: a capped "(+N more)" Calls entry is not an unseen unit (run_doc_apply_refuse_capped_calls.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_apply_refuse_capped_calls.ps1 (7 checks -> 7 tests). Category d2b2.
/// CAPPED: last entry `uB.S (+5 more)` with uB indexed is rewritten; CONTROL: `uC.T (+2 more)` with uC not
/// indexed is still REFUSED and the file stays byte-identical.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Capped Calls entries versus truly unseen units.</summary>
  [TestFixture]
  [Category('d2b2')]
  TDLD2b2DocApplyRefuseCappedCallsTest = class
  strict private
    FWork: string;
    FIndexExit: Integer;
    FCapOut: string;
    FCapText: string;
    FCtlOut: string;
    FCtlSame: Boolean;
  public
    /// <summary>Stages, indexes and applies both cases once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>setup: index (uA, uA2, uB; no uC) exits 0.</summary>
    [Test] procedure SetupIndexOk;
    /// <summary>CAPPED not refused.</summary>
    [Test] procedure CappedNotRefused;
    /// <summary>CAPPED block rewritten (cap suffix gone).</summary>
    [Test] procedure CappedBlockRewritten;
    /// <summary>CAPPED real call kept.</summary>
    [Test] procedure CappedRealCallKept;
    /// <summary>CONTROL unseen uC still REFUSED.</summary>
    [Test] procedure ControlUnseenRefused;
    /// <summary>CONTROL names uC.T.</summary>
    [Test] procedure ControlNamesEntry;
    /// <summary>CONTROL file byte-identical.</summary>
    [Test] procedure ControlFileIdentical;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.Doc1.Util;

procedure TDLD2b2DocApplyRefuseCappedCallsTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD1.NewWork('d2b2refusecap', Src);
  TD1.Put(Src + '\uB.pas', 'unit uB;'#10'interface'#10'procedure Q;'#10'procedure S;'#10'implementation'#10 +
    'procedure Q; begin end;'#10'procedure S; begin end;'#10'end.'#10);
  var UA: string:= Src + '\uA.pas';
  TD1.Put(UA, 'unit uA;'#10'interface'#10'uses uB;'#10'/// <summary>P.</summary>'#10'/// <remarks>'#10 +
    '/// <!-- drag-lint:auto BEGIN -->'#10'/// <para>Calls: uB.Q, uB.S (+5 more)</para>'#10 +
    '/// <!-- drag-lint:auto END -->'#10'/// </remarks>'#10'procedure P;'#10'implementation'#10 +
    'procedure P; begin Q; end;'#10'end.'#10);
  var UC: string:= Src + '\uA2.pas';
  TD1.Put(UC, 'unit uA2;'#10'interface'#10'uses uB;'#10'/// <summary>P2.</summary>'#10'/// <remarks>'#10 +
    '/// <!-- drag-lint:auto BEGIN -->'#10'/// <para>Calls: uB.Q, uC.T (+2 more)</para>'#10 +
    '/// <!-- drag-lint:auto END -->'#10'/// </remarks>'#10'procedure P2;'#10'implementation'#10 +
    'procedure P2; begin Q; end;'#10'end.'#10);
  var Db: string:= FWork + '\cap.sqlite';
  FIndexExit:= TD1.Spawn(['index', Src, '--db', Db], FWork).ExitCode;
  FCapOut:= TD1.Spawn(['document', '--unit', UA, '--db', Db, '--apply'], FWork).Both;
  FCapText:= TD1.Get(UA);
  var H0: string:= TD1.Md5(UC);
  FCtlOut:= TD1.Spawn(['document', '--unit', UC, '--db', Db, '--apply'], FWork).Both;
  FCtlSame:= H0 = TD1.Md5(UC);
end;

procedure TDLD2b2DocApplyRefuseCappedCallsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b2DocApplyRefuseCappedCallsTest.SetupIndexOk;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit');
end;

procedure TDLD2b2DocApplyRefuseCappedCallsTest.CappedNotRefused;
begin
  Assert.IsFalse(TD1.M(FCapOut, 'REFUSED'), FCapOut);
end;

procedure TDLD2b2DocApplyRefuseCappedCallsTest.CappedBlockRewritten;
begin
  Assert.IsFalse(TD1.M(FCapText, '\(\+5 more\)'), FCapText);
end;

procedure TDLD2b2DocApplyRefuseCappedCallsTest.CappedRealCallKept;
begin
  Assert.IsTrue(TD1.M(FCapText, 'Calls: [^\r\n]*uB\.Q'), FCapText);
end;

procedure TDLD2b2DocApplyRefuseCappedCallsTest.ControlUnseenRefused;
begin
  Assert.IsTrue(TD1.M(FCtlOut, 'REFUSED'), FCtlOut);
end;

procedure TDLD2b2DocApplyRefuseCappedCallsTest.ControlNamesEntry;
begin
  Assert.IsTrue(TD1.M(FCtlOut, 'uC\.T'), FCtlOut);
end;

procedure TDLD2b2DocApplyRefuseCappedCallsTest.ControlFileIdentical;
begin
  Assert.IsTrue(FCtlSame, 'refused file changed');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DocApplyRefuseCappedCallsTest);

end.
