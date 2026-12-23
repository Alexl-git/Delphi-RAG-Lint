unit DLT.V240rawbytesav24.Guards;

/// <summary>2.4 RAWBYTESAV24: three crashes of the 2.3.0 all-rules lint-all, each pinned RED on the 2.3.0 tree.
/// g1 TTSNodeHelper.ChildByField on a null node answers a null node (2.3.0: access violation in tree-sitter.dll
/// at offset 7AED, read of 0x8 -- ts_node_child_by_field_name reads node.tree^.language with tree = nil).
/// g2 the hardcoded-string scan survives a uses list whose commented-out unit leaves an empty piece between two
/// commas, and still reports the literal in that UI unit (2.3.0: UsedUnitNames indexes [0] of an empty Split,
/// the TXT lane is skipped for the file and every TXT finding of it is lost).
/// g3 side-effect-in-short-circuit over an index whose stored implementation line no longer starts a routine
/// (the file was edited after indexing) ends the run normally (2.3.0: FATAL, exit 3, no output -- the memo judge
/// called ChildByField on FindDefProcAt's null answer). g3c positive control: over the fresh index the rule fires.
/// g4 per-rule isolation of the purity block: the internal-test-crash seam (owner ruling Q2, inert unless env
/// DRAGLINT_TEST_FAULT is set) faults, the run reports it as skipped and keeps the other rules' findings.</summary>
/// <remarks>5 tests. Fixtures tests\fixtures\v240\rawbytesav24, copied to a private temp folder before any index
/// or edit. g3 runs the engine verbs index + lint through TDLEngine.Run (in-process or exe mode alike).
/// Category v240rawbytesav24. Design: lane RAWBYTESAV24 DESIGN.md.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Null node, empty uses piece and stale implementation line: no crash, findings kept.</summary>
  [TestFixture]
  [Category('v240rawbytesav24')]
  TDLTV240rawbytesav24GuardsTest = class
  strict private
    FTemp: string;
    function Fixture(const pName: string): string;
  public
    /// <summary>Copies the fixtures into a fresh temp folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the temp folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>g1: ChildByField on Default(TTSNode) answers a null node.</summary>
    [Test] procedure G1_NullNodeChildByField;
    /// <summary>g2: an empty uses piece neither raises nor hides the hardcoded-string finding.</summary>
    [Test] procedure G2_EmptyUsesPieceKeepsFinding;
    /// <summary>g3: a stale implementation line ends the rule run normally, without a FATAL.</summary>
    [Test] procedure G3_StaleImplLineNoFatal;
    /// <summary>g3c: positive control -- over the fresh index the same rule reports Bump.</summary>
    [Test] procedure G3c_FreshIndexFires;
    /// <summary>g4: per-rule isolation -- with DRAGLINT_TEST_FAULT set the internal-test-crash rule faults (a real
    /// access violation), is reported as skipped on stderr, and the run still reports Bump without a FATAL.</summary>
    [Test] procedure G4_FaultedRuleIsIsolated;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  Winapi.Windows,
  TreeSitter,
  DRagLint.Core.Model,
  DRagLint.V151.TXT.Support,
  DLT.Paths,
  DLT.Engine;

const
  FIXTURE_DIR = 'tests\fixtures\v240\rawbytesav24';
  RULE_SC = 'side-effect-in-short-circuit';
  RULE_HS = 'hardcoded-string';
  EXIT_FATAL = 3;
  TEST_FAULT_ENV = 'DRAGLINT_TEST_FAULT';
  LINE_SHOWMESSAGE = 20; { uTxtUses.pas: ShowMessage('Hello there, operator') }

function TDLTV240rawbytesav24GuardsTest.Fixture(const pName: string): string;
begin
  Result:= TPath.Combine(FTemp, pName);
end;

procedure TDLTV240rawbytesav24GuardsTest.Setup;
begin
  FTemp:= TPath.Combine(TPath.GetTempPath, 'dlt-v240rawbytesav24-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FTemp);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE_DIR), '*.pas') do
  begin
    TFile.Copy(F, TPath.Combine(FTemp, TPath.GetFileName(F)));
  end;
end;

procedure TDLTV240rawbytesav24GuardsTest.TearDown;
begin
  if TDirectory.Exists(FTemp) then
  begin
    TDirectory.Delete(FTemp, True);
  end;
end;

procedure TDLTV240rawbytesav24GuardsTest.G1_NullNodeChildByField;
var
  N: TTSNode;
begin
  N:= Default(TTSNode);
  Assert.IsTrue(N.IsNull, 'premise: Default(TTSNode) is the null node');
  Assert.IsTrue(N.ChildByField('body').IsNull, 'ChildByField on a null node must answer a null node');
end;

procedure TDLTV240rawbytesav24GuardsTest.G2_EmptyUsesPieceKeepsFinding;
var
  Found: TList<TLintFinding>;
  Hits: Integer;
begin
  Found:= TList<TLintFinding>.Create;
  try
    TxtScanText(TFile.ReadAllText(Fixture('uTxtUses.pas')), Fixture('uTxtUses.pas'), False, True, Found, '');
    Hits:= 0;
    for var F: TLintFinding in Found do
    begin
      if SameText(F.RuleId, RULE_HS) and (F.StartLine = LINE_SHOWMESSAGE) then
      begin
        Inc(Hits);
      end;
    end;
    Assert.AreEqual(1, Hits, 'hardcoded-string on the ShowMessage literal (the unit uses Vcl.Forms: a UI unit)');
  finally
    Found.Free;
  end;
end;

procedure TDLTV240rawbytesav24GuardsTest.G3_StaleImplLineNoFatal;
var
  Db  : string;
  Src : string;
  RIdx: TDLRunResult;
  R   : TDLRunResult;
begin
  Db:= Fixture('sc.sqlite');
  Src:= Fixture('uSCStale.pas');
  RIdx:= TDLEngine.Run(['index', FTemp, '--db', Db], FTemp);
  Assert.AreEqual(0, RIdx.ExitCode, 'index: ' + RIdx.Both);
  { edit after indexing: two lines above the implementation move Bump's body off its stored line }
  TFile.WriteAllText(Src, TFile.ReadAllText(Src).Replace('implementation' + sLineBreak,
    'implementation' + sLineBreak + sLineBreak + sLineBreak), TEncoding.ASCII);
  R:= TDLEngine.Run(['lint', Src, '--db', Db, '--rule', RULE_SC, '--json'], FTemp);
  Assert.AreEqual('', R.Escaped, 'no exception escapes the CLI');
  Assert.AreNotEqual(EXIT_FATAL, R.ExitCode, 'no FATAL exit: ' + R.StdErr);
  Assert.IsFalse(R.StdErr.Contains('FATAL'), 'no FATAL line: ' + R.StdErr);
  Assert.IsTrue(R.StdOut.TrimLeft.StartsWith('['), 'a JSON array is written: ' + R.StdOut);
end;

procedure TDLTV240rawbytesav24GuardsTest.G3c_FreshIndexFires;
var
  Db  : string;
  Src : string;
  RIdx: TDLRunResult;
  R   : TDLRunResult;
begin
  Db:= Fixture('sc.sqlite');
  Src:= Fixture('uSCStale.pas');
  RIdx:= TDLEngine.Run(['index', FTemp, '--db', Db], FTemp);
  Assert.AreEqual(0, RIdx.ExitCode, 'index: ' + RIdx.Both);
  R:= TDLEngine.Run(['lint', Src, '--db', Db, '--rule', RULE_SC, '--json'], FTemp);
  Assert.IsTrue(R.StdOut.Contains('"rule": "' + RULE_SC + '"') and R.StdOut.Contains('uSCStale.TFoo.Bump'),
    'the rule reports Bump over the fresh index: ' + R.Both);
end;

procedure TDLTV240rawbytesav24GuardsTest.G4_FaultedRuleIsIsolated;
var
  Db  : string;
  Src : string;
  RIdx: TDLRunResult;
  R   : TDLRunResult;
begin
  Db:= Fixture('sc.sqlite');
  Src:= Fixture('uSCStale.pas');
  RIdx:= TDLEngine.Run(['index', FTemp, '--db', Db], FTemp);
  Assert.AreEqual(0, RIdx.ExitCode, 'index: ' + RIdx.Both);
  SetEnvironmentVariable(TEST_FAULT_ENV, '1');
  try
    R:= TDLEngine.Run(['lint', Src, '--db', Db, '--rule', RULE_SC, '--json'], FTemp);
  finally
    SetEnvironmentVariable(TEST_FAULT_ENV, nil);
  end;
  Assert.AreEqual('', R.Escaped, 'no exception escapes the CLI');
  Assert.AreNotEqual(EXIT_FATAL, R.ExitCode, 'no FATAL exit: ' + R.StdErr);
  Assert.IsTrue(R.StdErr.Contains('project rule internal-test-crash skipped (EAccessViolation'),
    'the faulted rule is reported as skipped: ' + R.StdErr);
  Assert.IsTrue(R.StdOut.Contains('uSCStale.TFoo.Bump'), 'the next rule of the block still reports Bump: ' + R.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV240rawbytesav24GuardsTest);

end.