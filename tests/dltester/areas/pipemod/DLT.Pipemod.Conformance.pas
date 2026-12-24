unit DLT.Pipemod.Conformance;

/// <summary>The PIPEMOD driver conformance suite (SPEC-PIPEMOD section 7), in-process half: the whole check list of
/// PipeMod.Conformance against TFakeDriver behind the module skeleton (RunProtocol over two pipes), with every
/// group's positive control. One test per group, plus the vacuity guard.</summary>
/// <remarks>White-box twin of the retired run_pipemod_conformance.ps1 -Kind fake -InProc (the exe-mode half is DLT.Ps2509.PipemodConformance) (15 groups -> 15 tests +
/// 1 guard). The suite runs ONCE in [SetupFixture] (its scratch folder is the fixture's DLT.Temp folder); each test
/// asserts its group: at least one check ran (C-MEM: skipped by name in-process), none failed. Category pipemod.
/// </remarks>

interface

uses
  System.Classes,
  DUnitX.TestFramework,
  PipeMod.ConfFixtures,
  PipeMod.Conformance;

type
  /// <summary>Conformance of the fake driver, in-process.</summary>
  [TestFixture]
  [Category('pipemod')]
  TDLPipemodConformance = class
  private
    FSuite: TPmConformance;
    FFixture: TPmConfFixture;
    FLines: TStringList;
    procedure AssertGroup(const pGroup: string);
  public
    /// <summary>Runs the whole suite once.</summary>
    [SetupFixture] procedure RunSuite;
    /// <summary>Frees the suite.</summary>
    [TearDownFixture] procedure FreeSuite;
    /// <summary>At least the floor of checks ran, every group reported, the positive controls ran.</summary>
    [Test] procedure SuiteIsNotVacuous;
    /// <summary>C-HELLO: first frame, protocol range, caps, kind, bitness.</summary>
    [Test] procedure Hello;
    /// <summary>C-FRAME: magic, flags, max frame, unknown type / key / message.</summary>
    [Test] procedure Frame;
    /// <summary>C-LIST / C-DESC: tables, columns, wire types, key, nullable.</summary>
    [Test] procedure List;
    /// <summary>C-READ: every value against the descriptor, order_by, skip_rows, batch limits, blobs, chain.</summary>
    [Test] procedure Read;
    /// <summary>C-WRITE: read back = written, acks, E_ROW rollback, kill after ack, write-end mismatch.</summary>
    [Test] procedure Write;
    /// <summary>C-RESUME: kill after ack / lost ack / mid-blob, key-less restart, read restart.</summary>
    [Test] procedure Resume;
    /// <summary>C-CANCEL: mid-read and mid-write.</summary>
    [Test] procedure Cancel;
    /// <summary>C-RO: write verbs on a read connection.</summary>
    [Test] procedure ReadOnly;
    /// <summary>C-OWN: write-new only into a new / job-owned target.</summary>
    [Test] procedure Own;
    /// <summary>C-CRED: the password in no emitted byte.</summary>
    [Test] procedure Cred;
    /// <summary>C-TMP: no temp file outside the job dir.</summary>
    [Test] procedure Tmp;
    /// <summary>C-DEAD: exit codes after close / end of input / a protocol error.</summary>
    [Test] procedure Dead;
    /// <summary>C-OLD: module version and protocol range.</summary>
    [Test] procedure Old;
    /// <summary>C-CLI: --caps --json, password refusal, export / import --new round trip.</summary>
    [Test] procedure Cli;
    /// <summary>C-MEM: reported as skipped by name in-process (measured out-of-process only).</summary>
    [Test] procedure MemSkippedInProcess;
    /// <summary>C-META (revision 2): describe with meta -- labels = the descriptor, deterministic, plain describe
    /// unchanged, the FIELDMETA literals; control meta_garbage_at_column.</summary>
    [Test] procedure Meta;
    /// <summary>C-FINISH (revision 2): finished.sha256 = the file, idempotent, the same after a restart; control
    /// finish_corrupt.</summary>
    [Test] procedure Finish;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Core.Model,
  DRagLint.PipeMod.Driver,
  PipeMod.FakeDriver,
  DLT.Temp;

const
  { measured 2026-12-05 (lane PIPEMOD-CONF): checks the in-process fake run reports; a run below it is vacuous }
  RUN_FLOOR = 125;
  HUGE_ROWS = 32_000_000;

procedure TDLPipemodConformance.RunSuite;
var
  VTarget: TPmConfTarget;
  VOptions: TPmConfOptions;
  VLines: TStringList;
begin
  FLines := TStringList.Create;
  VLines := FLines;
  VTarget := Default(TPmConfTarget);
  VTarget.Kind := 'fake';
  VTarget.FaultSwitches := True;
  VTarget.Factory :=
    function(const pFaults: string): TPipeModDriverFactory
    begin
      Result := FakeDriverFactory(pFaults);
    end;
  FFixture := TPmConfFakeFixture.Create(HUGE_ROWS);
  VOptions := TPmConfOptions.Defaults(TDLTemp.NewTestDir('pipemod', 'conformance'));
  VOptions.ExpectedVersion := DRAGLINT_VERSION;
  FSuite := TPmConformance.Create(VTarget, FFixture, VOptions,
    procedure(const pLine: string)
    begin
      VLines.Add(pLine);
    end);
  FSuite.Run;
end;

procedure TDLPipemodConformance.FreeSuite;
begin
  FreeAndNil(FSuite);
  FreeAndNil(FFixture);
  FreeAndNil(FLines);
end;

procedure TDLPipemodConformance.AssertGroup(const pGroup: string);
var
  VFails: string;
begin
  VFails := '';
  for var VLine in FLines do
    if VLine.StartsWith('FAIL fake ' + pGroup + '.') then
      VFails := VFails + sLineBreak + VLine;
  for var VStats in FSuite.Stats do
    if VStats.Group = pGroup then
    begin
      Assert.IsTrue(VStats.Ran > 0, pGroup + ': no check ran');
      Assert.AreEqual(0, VStats.Failed, pGroup + ' failed:' + VFails);
      Exit;
    end;
  Assert.Fail(pGroup + ' did not run');
end;

procedure TDLPipemodConformance.SuiteIsNotVacuous;
begin
  Assert.IsTrue(FSuite.Ran >= RUN_FLOOR, Format('%d check(s) ran, floor %d', [FSuite.Ran, RUN_FLOOR]));
  Assert.IsTrue(FSuite.Stats.Count >= Length(PmConfGroups), Format('%d group(s) reported, %d expected',
    [FSuite.Stats.Count, Length(PmConfGroups)]));
  { every group has a control (C-HELLO two); C-CRED's and C-MEM's are out-of-process only (reported as skipped here) }
  Assert.IsTrue(FSuite.Controls >= Length(PmConfGroups) - 1, Format('%d positive control(s) ran', [FSuite.Controls]));
end;

procedure TDLPipemodConformance.Hello;
begin
  AssertGroup('C-HELLO');
end;

procedure TDLPipemodConformance.Frame;
begin
  AssertGroup('C-FRAME');
end;

procedure TDLPipemodConformance.List;
begin
  AssertGroup('C-LIST');
end;

procedure TDLPipemodConformance.Read;
begin
  AssertGroup('C-READ');
end;

procedure TDLPipemodConformance.Write;
begin
  AssertGroup('C-WRITE');
end;

procedure TDLPipemodConformance.Resume;
begin
  AssertGroup('C-RESUME');
end;

procedure TDLPipemodConformance.Cancel;
begin
  AssertGroup('C-CANCEL');
end;

procedure TDLPipemodConformance.ReadOnly;
begin
  AssertGroup('C-RO');
end;

procedure TDLPipemodConformance.Own;
begin
  AssertGroup('C-OWN');
end;

procedure TDLPipemodConformance.Cred;
begin
  AssertGroup('C-CRED');
end;

procedure TDLPipemodConformance.Tmp;
begin
  AssertGroup('C-TMP');
end;

procedure TDLPipemodConformance.Dead;
begin
  AssertGroup('C-DEAD');
end;

procedure TDLPipemodConformance.Old;
begin
  AssertGroup('C-OLD');
end;

procedure TDLPipemodConformance.Cli;
begin
  AssertGroup('C-CLI');
end;

procedure TDLPipemodConformance.MemSkippedInProcess;
begin
  for var VStats in FSuite.Stats do
    if VStats.Group = 'C-MEM' then
    begin
      Assert.AreEqual(0, VStats.Failed, 'C-MEM failed in-process');
      Assert.IsTrue(VStats.Skipped >= 2, 'C-MEM must be reported as skipped by name in-process');
      Exit;
    end;
  Assert.Fail('C-MEM did not report');
end;

procedure TDLPipemodConformance.Meta;
begin
  AssertGroup('C-META');
end;

procedure TDLPipemodConformance.Finish;
begin
  AssertGroup('C-FINISH');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLPipemodConformance);

end.
