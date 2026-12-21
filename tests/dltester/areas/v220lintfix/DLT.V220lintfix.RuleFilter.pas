unit DLT.V220lintfix.RuleFilter;

/// <summary>2.2 LINTFIX22: `lint-all --rule X --fix --apply` applies only rule X's edits. The doc repair
/// regenerates a whole declaration's comment (facts block AND missing &lt;returns&gt; stub), so under a
/// narrowed run a declaration whose fixable drift belongs to a rule the run did not name must be left
/// alone and named on stderr, never half-repaired from the other rule's findings.</summary>
/// <remarks>Fixture: uC.pas with Alpha (only a stale facts block = doc-engine-refresh), Beta (only a missing
/// returns tag = doc-drift) and Gamma (both). Controls: Alpha IS repaired under --rule doc-engine-refresh,
/// Beta IS repaired under --rule doc-drift, and the blanket run repairs all three. Category v220lintfix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>Rule-narrowed doc repair (LINTFIX22).</summary>
  [TestFixture]
  [Category('v220lintfix')]
  TDLV220lintfixRuleFilterTest = class
  strict private
    FRefresh: TD4Fx;
    FDrift: TD4Fx;
    FBlanket: TD4Fx;
    FRefreshOut: string;
    FDriftOut: string;
    FRefreshText: string;
    FDriftText: string;
    FBlanketText: string;
    function Lines: TArray<string>;
    class function Block(const pText, pName: string): string; static;
  public
    /// <summary>Stages three copies of the fixture and runs the three fix passes.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>CONTROL: --rule doc-engine-refresh repairs Alpha (its own rule's edit IS applied).</summary>
    [Test] procedure RefreshRuleRepairsRefreshOnlyDecl;
    /// <summary>RED on 2.1: --rule doc-engine-refresh leaves Gamma's missing returns tag alone (that is doc-drift's edit).</summary>
    [Test] procedure RefreshRuleDoesNotApplyDocDriftEdit;
    /// <summary>--rule doc-engine-refresh names the decl it left alone on stderr.</summary>
    [Test] procedure RefreshRuleNamesSkippedDecl;
    /// <summary>CONTROL: --rule doc-drift repairs Beta (its own rule's edit IS applied).</summary>
    [Test] procedure DriftRuleRepairsDriftOnlyDecl;
    /// <summary>RED on 2.1: --rule doc-drift leaves Gamma's stale facts block alone (that is doc-engine-refresh's edit).</summary>
    [Test] procedure DriftRuleDoesNotApplyRefreshEdit;
    /// <summary>CONTROL: without --rule, Gamma gets both repairs (the blanket run is unchanged).</summary>
    [Test] procedure BlanketRunRepairsMixedDecl;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.Doc1.Util;

function TDLV220lintfixRuleFilterTest.Lines: TArray<string>;
begin
  Result:= [
    'unit uC;', 'interface', 'type', '  TC = class', '  public',
    '    /// <summary>Refresh only.</summary>', '    /// <param name="pA">The value.</param>', '    /// <remarks>',
    '    /// <!-- drag-lint:auto BEGIN -->', '    /// <para>Called from: uC.Nobody (uC.pas)</para>',
    '    /// <!-- drag-lint:auto END -->', '    /// </remarks>', '    procedure Alpha(pA: Integer);',
    '    /// <summary>Drift only.</summary>', '    /// <param name="pA">The value.</param>',
    '    function Beta(pA: Integer): Integer;',
    '    /// <summary>Mixed.</summary>', '    /// <param name="pA">The value.</param>', '    /// <remarks>',
    '    /// <!-- drag-lint:auto BEGIN -->', '    /// <para>Called from: uC.Nobody (uC.pas)</para>',
    '    /// <!-- drag-lint:auto END -->', '    /// </remarks>', '    function Gamma(pA: Integer): Integer;',
    '  end;', 'procedure Drive;', 'implementation',
    'procedure TC.Alpha(pA: Integer);', 'begin', '  if pA > 0 then Exit;', 'end;',
    'function TC.Beta(pA: Integer): Integer;', 'begin', '  Result := pA;', 'end;',
    'function TC.Gamma(pA: Integer): Integer;', 'begin', '  Result := pA;', 'end;',
    'procedure Drive;', 'var', '  P: TC;', 'begin', '  P := TC.Create;', '  try',
    '    P.Alpha(1); P.Beta(2); P.Gamma(3);', '  finally', '    P.Free;', '  end;', 'end;', 'end.'];
end;

class function TDLV220lintfixRuleFilterTest.Block(const pText, pName: string): string;
begin
  // the doc comment lines above the interface declaration of pName (a blanket run may also make it a class method)
  Result:= TD1.BlockAbove(TD1.Lines(pText), '^\s*(class\s+)?(procedure|function)\s+' + pName + '\b');
end;

procedure TDLV220lintfixRuleFilterTest.SetupFixture;
begin
  FRefresh:= TD4.Stage('lfrefresh', 'uC', Lines);
  FDrift:= TD4.Stage('lfdrift', 'uC', Lines);
  FBlanket:= TD4.Stage('lfblanket', 'uC', Lines);
  var Ec: Integer;
  FRefreshOut:= TD4.Run(FRefresh, ['lint-all', '--db', FRefresh.Db, '--rule', 'doc-engine-refresh', '--fix', '--apply', '--no-compile-gate'], Ec);
  FRefreshText:= TD1.Get(FRefresh.Pas);
  FDriftOut:= TD4.Run(FDrift, ['lint-all', '--db', FDrift.Db, '--rule', 'doc-drift', '--fix', '--apply', '--no-compile-gate'], Ec);
  FDriftText:= TD1.Get(FDrift.Pas);
  TD4.Run(FBlanket, ['lint-all', '--db', FBlanket.Db, '--fix', '--apply', '--no-compile-gate'], Ec);
  FBlanketText:= TD1.Get(FBlanket.Pas);
end;

procedure TDLV220lintfixRuleFilterTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FRefresh.Work);
  TDLWorkDir.Drop(FDrift.Work);
  TDLWorkDir.Drop(FBlanket.Work);
end;

procedure TDLV220lintfixRuleFilterTest.RefreshRuleRepairsRefreshOnlyDecl;
begin
  Assert.IsTrue(TD1.M(Block(FRefreshText, 'Alpha'), 'uC\.Drive') and not TD1.M(Block(FRefreshText, 'Alpha'), '\.Nobody'),
    Block(FRefreshText, 'Alpha') + #10 + FRefreshOut);
end;

procedure TDLV220lintfixRuleFilterTest.RefreshRuleDoesNotApplyDocDriftEdit;
begin
  Assert.IsFalse(TD1.M(Block(FRefreshText, 'Gamma'), '<returns'), Block(FRefreshText, 'Gamma'));
end;

procedure TDLV220lintfixRuleFilterTest.RefreshRuleNamesSkippedDecl;
begin
  Assert.IsTrue(TD1.M(FRefreshOut, 'Gamma') and TD1.M(FRefreshOut, 'doc-drift'), FRefreshOut);
end;

procedure TDLV220lintfixRuleFilterTest.DriftRuleRepairsDriftOnlyDecl;
begin
  Assert.IsTrue(TD1.M(Block(FDriftText, 'Beta'), '<returns'), Block(FDriftText, 'Beta') + #10 + FDriftOut);
end;

procedure TDLV220lintfixRuleFilterTest.DriftRuleDoesNotApplyRefreshEdit;
begin
  Assert.IsTrue(TD1.M(Block(FDriftText, 'Gamma'), '\.Nobody') and not TD1.M(Block(FDriftText, 'Gamma'), '<returns'),
    Block(FDriftText, 'Gamma'));
end;

procedure TDLV220lintfixRuleFilterTest.BlanketRunRepairsMixedDecl;
begin
  Assert.IsTrue(TD1.M(Block(FBlanketText, 'Gamma'), '<returns') and not TD1.M(Block(FBlanketText, 'Gamma'), '\.Nobody'),
    Block(FBlanketText, 'Gamma'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220lintfixRuleFilterTest);

end.
