unit DLT.D2b2.DocDriftOrderInsensitive;

/// <summary>doc-drift treats a reordered inbound list as clean, and still flags missing / extra / duplicated / tampered lines (run_doc_drift_order_insensitive.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_drift_order_insensitive.ps1 (8 checks -> 8 tests). Category d2b2.
/// OWNER RULING 2026-09-06: order of inbound entries is not important; controls 2-4 stop this from being
/// "the checker stopped checking". The edits are cumulative (edit, reindex, probe, restore), so one setup
/// runs them all and each test reads its recorded verdict. The last test is SKIP-ONLY when the fixture
/// renders no residual fact line (as in the old runner).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Set comparison of inbound doc lists.</summary>
  [TestFixture]
  [Category('d2b2')]
  TDLD2b2DocDriftOrderInsensitiveTest = class
  strict private
    FWork: string;
    FHasUsedBy: Boolean;
    FFreshNotStale: Boolean;
    FPartCount: Integer;
    FReorderedStale: Boolean;
    FDroppedStale: Boolean;
    FExtraStale: Boolean;
    FDupStale: Boolean;
    FHasResidual: Boolean;
    FTamperedStale: Boolean;
  public
    /// <summary>Runs the whole scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>SETUP: the fixture produced a Used by line.</summary>
    [Test] procedure SetupUsedByProduced;
    /// <summary>SETUP: the freshly written block is not stale.</summary>
    [Test] procedure SetupFreshNotStale;
    /// <summary>SETUP: the list has at least two entries to swap.</summary>
    [Test] procedure SetupTwoEntries;
    /// <summary>REORDERED entries are not drift (the ruling).</summary>
    [Test] procedure ReorderedIsNotDrift;
    /// <summary>CONTROL a dropped entry is drift.</summary>
    [Test] procedure ControlDroppedIsDrift;
    /// <summary>CONTROL an invented extra entry is drift.</summary>
    [Test] procedure ControlExtraIsDrift;
    /// <summary>CONTROL a duplicated inbound label is drift (byte-compare fallback).</summary>
    [Test] procedure ControlDuplicatedLabelIsDrift;
    /// <summary>CONTROL a tampered non-inbound line is still drift (SKIP-ONLY when no residual line renders).</summary>
    [Test] procedure ControlTamperedResidualIsDrift;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  FIXTURE = 'unit ordfix;'#10'interface'#10'type'#10'  TThing = record'#10'    Value: Integer;'#10'  end;'#10 +
    'procedure UserOne;'#10'procedure UserTwo;'#10'implementation'#10'procedure UserOne;'#10'var'#10'  T: TThing;'#10 +
    'begin'#10'  T.Value := 1;'#10'end;'#10'procedure UserTwo;'#10'var'#10'  T: TThing;'#10'begin'#10'  T.Value := 2;'#10'end;'#10 +
    'end.'#10;

type
  /// <summary>Scenario driver of the fixture (paths + engine calls).</summary>
  TScenario = record
    Work: string;
    Src: string;
    Db: string;
    /// <summary>Re-reads the source into the index.</summary>
    procedure Reindex;
    /// <summary>True when doc-drift reports a stale facts block for ordfix.TThing.</summary>
    function IsStale: Boolean;
    /// <summary>Replaces a line in the file (all occurrences).</summary>
    procedure ReplaceLine(const pOld, pNew: string);
  end;

procedure TScenario.Reindex;
begin
  TD1.Spawn(['index', Work, '--db', Db], Work);
end;

function TScenario.IsStale: Boolean;
begin
  Result:= TD1.M(TD1.Spawn(['doc-drift', '--qname', 'ordfix.TThing', '--db', Db, '--json'], Work).StdOut, 'ddFactsBlockStale');
end;

procedure TScenario.ReplaceLine(const pOld, pNew: string);
begin
  var All: string:= TD1.Get(Src);
  if not All.Contains(pOld) then
    raise EInvalidOpException.Create('anchor not found: ' + pOld);
  TD1.Put(Src, All.Replace(pOld, pNew));
end;

function FirstLineMatching(const pPath, pPattern: string): string;
begin
  Result:= TD1.FirstLine(TD1.Get(pPath), pPattern);
end;

procedure TDLD2b2DocDriftOrderInsensitiveTest.SetupFixture;
begin
  var S: TScenario;
  var Dir: string;
  FWork:= TD1.NewWork('d2b2orderins', Dir);
  S.Work:= FWork;
  S.Src:= FWork + '\ordfix.pas';
  S.Db:= FWork + '\ordfix.sqlite';
  TD1.Put(S.Src, FIXTURE);
  S.Reindex;
  TD1.Spawn(['document', '--unit', S.Src, '--db', S.Db, '--apply', '--no-backup'], FWork);
  S.Reindex;
  var Orig: string:= FirstLineMatching(S.Src, 'Used by:');
  FHasUsedBy:= Orig <> '';
  if not FHasUsedBy then
    Exit;
  FFreshNotStale:= not S.IsStale;
  var Body: string:= TRegEx.Replace(TRegEx.Split(Orig, 'Used by:\s*')[1], '</para>\s*$', '');
  var Parts: TArray<string>:= nil;
  for var P: string in TRegEx.Split(Body, ',\s*') do
    if P.Trim <> '' then
      Parts:= Parts + [P];
  FPartCount:= Length(Parts);
  if FPartCount >= 2 then  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: two entries are needed to swap / drop one
  begin
    var Swapped: string:= Parts[1] + ', ' + Parts[0];
    for var I: Integer:= 2 to High(Parts) do  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: entries after the swapped pair
      Swapped:= Swapped + ', ' + Parts[I];
    var NewLine: string:= Orig.Replace(Body, Swapped);
    S.ReplaceLine(Orig, NewLine);
    S.Reindex;
    FReorderedStale:= S.IsStale;
    S.ReplaceLine(NewLine, Orig);
    S.Reindex;
    var Short: string:= Parts[0];
    for var I: Integer:= 1 to High(Parts) - 1 do
      Short:= Short + ', ' + Parts[I];
    var CutLine: string:= Orig.Replace(Body, Short);
    S.ReplaceLine(Orig, CutLine);
    S.Reindex;
    FDroppedStale:= S.IsStale;
    S.ReplaceLine(CutLine, Orig);
    S.Reindex;
  end;
  var ExtraLine: string:= Orig.Replace(Body, Body + ', ordfix.GhostCaller (ordfix.pas)');
  S.ReplaceLine(Orig, ExtraLine);
  S.Reindex;
  FExtraStale:= S.IsStale;
  S.ReplaceLine(ExtraLine, Orig);
  S.Reindex;
  var DupLine: string:= Orig + #13#10 + TRegEx.Replace(Orig, 'Used by:.*</para>', 'Used by: ordfix.GhostUser (ordfix.pas)</para>');
  S.ReplaceLine(Orig, DupLine);
  S.Reindex;
  FDupStale:= S.IsStale;
  S.ReplaceLine(DupLine, Orig);
  S.Reindex;
  var Resid: string:= FirstLineMatching(S.Src, '<para>(Calls|Pure|Effect-free|Complexity|Mutates|Touches)');
  FHasResidual:= Resid <> '';
  if FHasResidual then
  begin
    S.ReplaceLine(Resid, Resid.Replace('<para>', '<para>TAMPERED '));
    S.Reindex;
    FTamperedStale:= S.IsStale;
  end;
end;

procedure TDLD2b2DocDriftOrderInsensitiveTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b2DocDriftOrderInsensitiveTest.SetupUsedByProduced;
begin
  Assert.IsTrue(FHasUsedBy, 'no inbound list to reorder -- every assertion below would be vacuous');
end;

procedure TDLD2b2DocDriftOrderInsensitiveTest.SetupFreshNotStale;
begin
  Assert.IsTrue(FHasUsedBy and FFreshNotStale, 'the block drifts immediately after being written -- the fixture, not the ruling, is wrong');
end;

procedure TDLD2b2DocDriftOrderInsensitiveTest.SetupTwoEntries;
begin
  Assert.IsTrue(FPartCount >= 2, Format('only %d entries -- nothing to reorder', [FPartCount]));  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: two entries are needed to swap
end;

procedure TDLD2b2DocDriftOrderInsensitiveTest.ReorderedIsNotDrift;
begin
  Assert.IsTrue(FPartCount >= 2, 'nothing to reorder');  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: two entries are needed to swap
  Assert.IsFalse(FReorderedStale, 'the same entries in a different order are still reported stale -- this is what the ruling forbids');
end;

procedure TDLD2b2DocDriftOrderInsensitiveTest.ControlDroppedIsDrift;
begin
  Assert.IsTrue(FPartCount >= 2, 'nothing to drop');  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: two entries are needed to drop one
  Assert.IsTrue(FDroppedStale, 'an entry the fresh render finds and the source lacks must always be drift');
end;

procedure TDLD2b2DocDriftOrderInsensitiveTest.ControlExtraIsDrift;
begin
  Assert.IsTrue(FExtraStale, 'a stored-only entry is a STALE entry, not a foreign one');
end;

procedure TDLD2b2DocDriftOrderInsensitiveTest.ControlDuplicatedLabelIsDrift;
begin
  Assert.IsTrue(FDupStale, 'two para elements with the same label cannot be set-compared, so the block must fall back to the byte compare');
end;

procedure TDLD2b2DocDriftOrderInsensitiveTest.ControlTamperedResidualIsDrift;
begin
  if not FHasResidual then
  begin
    Assert.Pass('SKIP: fixture rendered no residual fact line');
    Exit;
  end;
  Assert.IsTrue(FTamperedStale, 'the residual must keep byte-compare semantics');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DocDriftOrderInsensitiveTest);

end.
