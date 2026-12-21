unit DLT.T5as1.DocDriftRule;

/// <summary>doc-drift via lint-all: report-all, fix only the safe subset, idempotent second fix, report-only signals survive (run_doc_drift_rule.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_drift_rule.ps1 (17 tests, one per Check). Category t5as1.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as1.Common;

type
  /// <summary>doc-drift rule on the drift fixture (run_doc_drift_rule.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as1')]
  TDLT5as1DocDriftRuleTest = class
  strict private
    FWork: string;
    FRec: TT5Rec;
  public
    /// <summary>Stages the fixture and runs parts A, B and C once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('lint-all emits at least one doc-drift finding', 'c01')]
    [TestCase('reports the renamed param Old as doc-param-not-in-signature', 'c02')]
    [TestCase('... at ERROR severity', 'c03')]
    [TestCase('reports the spurious returns on procedure P', 'c04')]
    [TestCase('reports the never-raised exception cref EFoo', 'c05')]
    [TestCase('reports the missing param for sig param New (still reported, just not fixable)', 'c06')]
    [TestCase('follow-up fix: F is completely untouched (no fixable signal at all)', 'c07')]
    [TestCase('v(ADP3 T3): fix does NOT add a param New stub anywhere (nothing to say)', 'c08')]
    [TestCase('fix refreshed Lookup''s managed facts block', 'c09')]
    [TestCase('renamed param Old prose is PRESERVED (F untouched)', 'c10')]
    [TestCase('preserved Old param keeps its hand prose', 'c11')]
    [TestCase('follow-up fix: Old param is NOT flagged (F is never regenerated)', 'c12')]
    [TestCase('2nd --fix is byte-identical (idempotent)', 'c13')]
    [TestCase('Lookup: no fixable drift remains (ddValueButNoReturns was resolved by the mined-return fix)', 'c14')]
    [TestCase('follow-up fix: F has no fixable drift remaining either (ddParamMissing is report-only)', 'c15')]
    [TestCase('follow-up fix: ddParamMissing on F still reported (report-only, not silenced)', 'c16')]
    [TestCase('renamed-param report-only signal survives (not auto-fixed)', 'c17')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util;

/// <summary>The file text from line 1 through the declaration of F(New: Integer), joined with LF; '' when F is absent.</summary>
function SpanThroughF(const pText: string): string;
begin
  Result:= '';
  var Lines: TArray<string>:= TD1.Lines(pText);
  for var I: Integer:= 0 to High(Lines) do
    if TD1.M(Lines[I], '^\s*function F\(New: Integer\): string;\s*$') then
    begin
      for var J: Integer:= 0 to I do
        Result:= Result + Lines[J] + #10;
      Exit;
    end;
end;

/// <summary>How many rows are fixable.</summary>
function FixableCount(const pRows: TArray<TD1Drift>): Integer;
begin
  Result:= 0;
  for var R: TD1Drift in pRows do
    if R.Fixable then Inc(Result);
end;

procedure TDLT5as1DocDriftRuleTest.SetupFixture;
begin
  FRec:= TT5Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5drule', ['tests\autodoc\fixtures\docdrift\drift.pas'], Src);
  var Target: string:= Src + '\drift.pas';
  var Db: string:= FWork + '\docdrift.sqlite';
  TD1.Idx(Src, Db, FWork);
  { Part A: report-all }
  var Find: TArray<TT5Find>:= TT5.LintAll(Db, FWork);
  var Drift, NotInSig, NotInSigOld, NotInSigBad, Returns, Exc, NewP: Integer;
  Drift:= 0;
  NotInSig:= 0;
  NotInSigOld:= 0;
  NotInSigBad:= 0;
  Returns:= 0;
  Exc:= 0;
  NewP:= 0;
  for var F: TT5Find in Find do
  begin
    if F.Rule = 'doc-drift' then
    begin
      Inc(Drift);
      if TD1.M(F.Message, 'returns no value') then Inc(Returns);
      if TD1.M(F.Message, 'EFoo') then Inc(Exc);
      if TD1.M(F.Message, 'New') then Inc(NewP);
    end;
    if F.Rule = 'doc-param-not-in-signature' then
    begin
      Inc(NotInSig);
      if TD1.M(F.Message, 'Old') then Inc(NotInSigOld);
      if F.Severity <> 'error' then Inc(NotInSigBad);
    end;
  end;
  FRec.Note('c01', Drift >= 1, 'doc-drift findings=' + IntToStr(Drift));
  FRec.Note('c02', NotInSigOld >= 1, 'not-in-signature findings=' + IntToStr(NotInSig));
  FRec.Note('c03', (NotInSig > 0) and (NotInSigBad = 0), Format('findings=%d non-error=%d', [NotInSig, NotInSigBad]));
  FRec.Note('c04', Returns >= 1);
  FRec.Note('c05', Exc >= 1);
  FRec.Note('c06', NewP >= 1);
  var BeforeF: string:= SpanThroughF(TD1.Get(Target));
  { Part B: fix the safe subset (loose dir index: opt out of the compile gate) }
  TD1.Spawn(['lint-all', '--db', Db, '--fix', '--apply', '--no-compile-gate', '--no-backup'], FWork);
  var AfterFix: string:= TD1.Get(Target);
  var AfterF: string:= SpanThroughF(AfterFix);
  FRec.Note('c07', (BeforeF <> '') and (AfterF <> '') and (AfterF = BeforeF), 'F span changed');
  FRec.Note('c08', not TD1.M(AfterFix, '<param name="New">'));
  FRec.Note('c09', TD1.M(AfterFix, 'drag-lint:auto BEGIN'));
  FRec.Note('c10', TD1.M(AfterFix, '<param name="Old">'));
  FRec.Note('c11', TD1.M(AfterFix, 'old parameter that was since renamed'));
  FRec.Note('c12', not TD1.M(AfterFix, 'param no longer exists'));
  { Part C: idempotency, then re-analyse }
  var Before2: string:= TD1.Get(Target);
  TD1.Spawn(['lint-all', '--db', Db, '--fix', '--apply', '--no-compile-gate', '--no-backup'], FWork);
  FRec.Note('c13', TD1.Get(Target) = Before2, '2nd --fix changed the file');
  TD1.Idx(Src, Db, FWork);
  var FRows: TArray<TD1Drift>:= TD1.Drift(Db, FWork, 'drift.F');
  var LRows: TArray<TD1Drift>:= TD1.Drift(Db, FWork, 'drift.Lookup');
  FRec.Note('c14', FixableCount(LRows) = 0, 'fixable=' + IntToStr(FixableCount(LRows)));
  FRec.Note('c15', FixableCount(FRows) = 0, 'fixable=' + IntToStr(FixableCount(FRows)));
  FRec.Note('c16', TD1.HasKind(FRows, 'ddParamMissing', False), 'no report-only ddParamMissing row');
  var Renamed: Boolean:= False;
  for var R: TD1Drift in FRows do
    if R.Kind = 'ddParamRenamedOrRemoved' then Renamed:= True;
  FRec.Note('c17', Renamed);
end;

procedure TDLT5as1DocDriftRuleTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as1DocDriftRuleTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as1DocDriftRuleTest);

end.
