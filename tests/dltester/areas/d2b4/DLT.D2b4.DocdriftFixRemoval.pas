unit DLT.D2b4.DocdriftFixRemoval;

/// <summary>lint-all --fix --apply counts a pure DELETION of an unaccountable doc block as an applied edit, still rewrites a stale caller, and converges (run_docdrift_fix_removal.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_docdrift_fix_removal.ps1 (9 checks -> 9 tests). Category d2b4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>doc-drift autofix deletion case (twin of run_docdrift_fix_removal.ps1).</summary>
  [TestFixture]
  [Category('d2b4')]
  TDLD2b4DocdriftFixRemovalTest = class
  strict private
    FLone: TD4Fx;
    FPair: TD4Fx;
    FRepL: string;
    FRepP: string;
    FOutL: string;
    FOutP: string;
    FLoneText: string;
    FPairText: string;
    FAfterL: string;
    FAfterP: string;
    function AutofixLines(const pText: string): string;
  public
    /// <summary>Runs the lint-all fix passes on both fixtures.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>SANITY: the removal-case block is reported as doc-drift.</summary>
    [Test] procedure SanityRemovalReported;
    /// <summary>SANITY: the rewrite-case block is reported as doc-drift.</summary>
    [Test] procedure SanityRewriteReported;
    /// <summary>REMOVAL run does NOT report "no fixable findings".</summary>
    [Test] procedure RemovalFixable;
    /// <summary>REMOVAL run reports edits APPLIED.</summary>
    [Test] procedure RemovalApplied;
    /// <summary>REMOVAL: the unaccountable block is actually deleted.</summary>
    [Test] procedure RemovalDeleted;
    /// <summary>REWRITE run still applies its repair.</summary>
    [Test] procedure RewriteApplied;
    /// <summary>REWRITE: the stale caller is replaced by the real one.</summary>
    [Test] procedure RewriteReplaced;
    /// <summary>CONVERGENCE: no doc-drift remains in either file after reindex.</summary>
    [Test] procedure Convergence;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.Doc1.Util;

function TDLD2b4DocdriftFixRemovalTest.AutofixLines(const pText: string): string;
begin
  Result:= '';
  for var L: string in TD1.Lines(pText) do
    if L.Contains('autofix') then
      Result:= Result + (if Result = '' then '' else ' / ') + L;
end;

procedure TDLD2b4DocdriftFixRemovalTest.SetupFixture;
begin
  FLone:= TD4.Stage('ddlone', 'uLone', [
    'unit uLone;', 'interface', 'type', '  TLone = class', '  public', '    /// <remarks>',
    '    /// <!-- drag-lint:auto BEGIN -->', '    /// <para>Called from: uLone.Nobody (uLone.pas)</para>',
    '    /// <!-- drag-lint:auto END -->', '    /// </remarks>', '    procedure Solo;', '  end;',
    'implementation', 'procedure TLone.Solo;', 'begin', 'end;', 'end.'], 'lone');
  FPair:= TD4.Stage('ddpair', 'uPair', [
    'unit uPair;', 'interface', 'type', '  TPair = class', '  public', '    /// <remarks>',
    '    /// <!-- drag-lint:auto BEGIN -->', '    /// <para>Called from: uPair.Nobody (uPair.pas)</para>',
    '    /// <!-- drag-lint:auto END -->', '    /// </remarks>', '    procedure Ping;', '  end;', 'procedure Drive;',
    'implementation', 'procedure TPair.Ping;', 'begin', 'end;', 'procedure Drive;', 'var', '  P: TPair;', 'begin',
    '  P := TPair.Create;', '  P.Ping;', '  P.Free;', 'end;', 'end.'], 'pair');
  var Ec: Integer;
  FRepL:= TD4.Run(FLone, ['lint-all', '--db', FLone.Db, '--quiet'], Ec);
  FRepP:= TD4.Run(FPair, ['lint-all', '--db', FPair.Db, '--quiet'], Ec);
  FOutL:= TD4.Run(FLone, ['lint-all', '--db', FLone.Db, '--fix', '--apply', '--no-compile-gate'], Ec);
  FLoneText:= TD1.Get(FLone.Pas);
  FOutP:= TD4.Run(FPair, ['lint-all', '--db', FPair.Db, '--fix', '--apply', '--no-compile-gate'], Ec);
  FPairText:= TD1.Get(FPair.Pas);
  TD4.Reindex(FLone);
  TD4.Reindex(FPair);
  FAfterL:= TD4.Run(FLone, ['lint-all', '--db', FLone.Db, '--quiet'], Ec);
  FAfterP:= TD4.Run(FPair, ['lint-all', '--db', FPair.Db, '--quiet'], Ec);
end;

procedure TDLD2b4DocdriftFixRemovalTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FLone.Work);
  TDLWorkDir.Drop(FPair.Work);
end;

procedure TDLD2b4DocdriftFixRemovalTest.SanityRemovalReported;
begin
  Assert.IsTrue(TD1.M(FRepL, 'doc-drift|doc-engine-refresh'), FRepL);
end;

procedure TDLD2b4DocdriftFixRemovalTest.SanityRewriteReported;
begin
  Assert.IsTrue(TD1.M(FRepP, 'doc-drift|doc-engine-refresh'), FRepP);
end;

procedure TDLD2b4DocdriftFixRemovalTest.RemovalFixable;
begin
  Assert.IsFalse(TD1.M(FOutL, 'no fixable findings'), AutofixLines(FOutL));
end;

procedure TDLD2b4DocdriftFixRemovalTest.RemovalApplied;
begin
  Assert.IsTrue(TD1.M(FOutL, 'autofix: applied \d+ edit'), AutofixLines(FOutL));
end;

procedure TDLD2b4DocdriftFixRemovalTest.RemovalDeleted;
begin
  Assert.IsFalse(TD1.M(FLoneText, '\.Nobody'), FLoneText);
end;

procedure TDLD2b4DocdriftFixRemovalTest.RewriteApplied;
begin
  Assert.IsTrue(TD1.M(FOutP, 'autofix: applied \d+ edit'), AutofixLines(FOutP));
end;

procedure TDLD2b4DocdriftFixRemovalTest.RewriteReplaced;
begin
  Assert.IsTrue((not TD1.M(FPairText, '\.Nobody')) and TD1.M(FPairText, 'uPair\.Drive'), FPairText);
end;

procedure TDLD2b4DocdriftFixRemovalTest.Convergence;
begin
  Assert.IsFalse(TD1.M(FAfterL, 'doc-drift|doc-engine-refresh') or TD1.M(FAfterP, 'doc-drift|doc-engine-refresh'),
    AutofixLines(FAfterL + FAfterP));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocdriftFixRemovalTest);

end.
