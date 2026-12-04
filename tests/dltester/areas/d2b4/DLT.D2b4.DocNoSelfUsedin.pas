unit DLT.D2b4.DocNoSelfUsedin;

/// <summary>The "Used in units:" doc fact ignores a class's own qualified method-header self-reference (run_doc_no_self_usedin.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_no_self_usedin.ps1 (9 checks -> 9 tests). Category d2b4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>Bug D regression: no self-reference in "Used in units:" (twin of run_doc_no_self_usedin.ps1).</summary>
  [TestFixture]
  [Category('d2b4')]
  TDLD2b4DocNoSelfUsedinTest = class
  strict private
    FS1: TD4Fx;
    FS2: TD4Fx;
    FEc1: Integer;
    FEc2: Integer;
    FBlock1: string;
    FBlock2: string;
  public
    /// <summary>Stages both scenarios and applies document.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>S1: document --qname exit 0.</summary>
    [Test] procedure S1ExitZero;
    /// <summary>S1: NO managed block at all.</summary>
    [Test] procedure S1NoManagedBlock;
    /// <summary>S1: no "Used in units:" line.</summary>
    [Test] procedure S1NoUsedInUnits;
    /// <summary>S1: no reference line under either label.</summary>
    [Test] procedure S1NoReferenceLine;
    /// <summary>S2: document --qname exit 0.</summary>
    [Test] procedure S2ExitZero;
    /// <summary>S2: TShared HAS a managed block.</summary>
    [Test] procedure S2HasManagedBlock;
    /// <summary>S2: "Used in units:" line present.</summary>
    [Test] procedure S2UsedInUnitsPresent;
    /// <summary>S2: "Used in units:" names uConsumerType.</summary>
    [Test] procedure S2NamesConsumer;
    /// <summary>S2: "Used in units:" does NOT name uSharedType.</summary>
    [Test] procedure S2NotOwnUnit;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  BEGIN_MARK = '<!-- drag-lint:auto BEGIN -->';

procedure TDLD2b4DocNoSelfUsedinTest.SetupFixture;
begin
  FS1:= TD4.Stage('selfusedin1', 'uSelfOnlyUsedIn', [
    'unit uSelfOnlyUsedIn;', 'interface', 'type', '  TSelfOnly = class', '  public', '    procedure Add;', '  end;',
    'implementation', 'procedure TSelfOnly.Add;', 'begin', 'end;', 'end.']);
  TD4.Doc(FS1, ['--qname', 'uSelfOnlyUsedIn.TSelfOnly', '--apply', '--no-backup'], FEc1);
  FBlock1:= TD4.Block(TD1.Get(FS1.Pas), 'TSelfOnly\s*=\s*class');

  FS2:= TD4.Stage('selfusedin2', 'uSharedType', [
    'unit uSharedType;', 'interface', 'type', '  TShared = class', '  public', '    procedure Ping;', '  end;',
    'implementation', 'procedure TShared.Ping;', 'begin', 'end;', 'end.']);
  TD4.AddUnit(FS2, 'uConsumerType', [
    'unit uConsumerType;', 'interface', 'uses', '  uSharedType;', 'procedure ConsumeShared;', 'implementation',
    'var', '  GShared: TShared;', 'procedure ConsumeShared;', 'var', '  X: TShared;', 'begin',
    '  X := TShared.Create;', '  X.Ping;', 'end;', 'end.']);
  TD4.Reindex(FS2);
  TD4.Doc(FS2, ['--qname', 'uSharedType.TShared', '--apply', '--no-backup'], FEc2);
  FBlock2:= TD4.Block(TD1.Get(FS2.Pas), 'TShared\s*=\s*class');
end;

procedure TDLD2b4DocNoSelfUsedinTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FS1.Work);
  TDLWorkDir.Drop(FS2.Work);
end;

procedure TDLD2b4DocNoSelfUsedinTest.S1ExitZero;
begin
  Assert.AreEqual(0, FEc1, 'document --qname exit');
end;

procedure TDLD2b4DocNoSelfUsedinTest.S1NoManagedBlock;
begin
  Assert.IsFalse(FBlock1.Contains(BEGIN_MARK), FBlock1);
end;

procedure TDLD2b4DocNoSelfUsedinTest.S1NoUsedInUnits;
begin
  Assert.IsFalse(TD1.M(FBlock1, 'Used in units:'), FBlock1);
end;

procedure TDLD2b4DocNoSelfUsedinTest.S1NoReferenceLine;
begin
  Assert.IsFalse(TD1.M(FBlock1, '(Called from:|Used by:)'), FBlock1);
end;

procedure TDLD2b4DocNoSelfUsedinTest.S2ExitZero;
begin
  Assert.AreEqual(0, FEc2, 'document --qname exit');
end;

procedure TDLD2b4DocNoSelfUsedinTest.S2HasManagedBlock;
begin
  Assert.IsTrue(FBlock2.Contains(BEGIN_MARK), FBlock2);
end;

procedure TDLD2b4DocNoSelfUsedinTest.S2UsedInUnitsPresent;
begin
  Assert.IsTrue(TD1.M(FBlock2, 'Used in units:'), FBlock2);
end;

procedure TDLD2b4DocNoSelfUsedinTest.S2NamesConsumer;
begin
  Assert.IsTrue(TD1.M(FBlock2, 'Used in units:[^\r\n]*uConsumerType'), FBlock2);
end;

procedure TDLD2b4DocNoSelfUsedinTest.S2NotOwnUnit;
begin
  Assert.IsFalse(TD1.M(FBlock2, 'Used in units:[^\r\n]*\buSharedType\b'), FBlock2);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocNoSelfUsedinTest);

end.
