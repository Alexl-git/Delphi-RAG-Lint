unit DLT.D2b3.FixSeealsoAgreement;

/// <summary>The lint checker and the lint --fix repairer render under the same seealso option, so a repair converges (run_doc_fix_seealso_agreement.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_fix_seealso_agreement.ps1 (8 tests, same expectations). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Identifies one recorded check of the fixture.</summary>
  TChkId = (ckFixtureIndexed,
    ckWriterEmittedSeealso,
    ckSeealsoStripped,
    ckCheckerReportsDrift,
    ckRepairerPlansFix,
    ckRepairConverges,
    ckRepairRestoredSeealso,
    ckSecondPassNoOp);

  /// <summary>Strip the seealso crefs the writer emitted, then check, fix and re-check with lint-all.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3FixSeealsoAgreementTest = class
  strict private
    FWork: string;
    FFlags: array[TChkId] of Boolean;
    FMsgs: array[TChkId] of string;
    procedure Chk(pIdx: TChkId; pOk: Boolean; const pMsg: string);
    procedure Pass(pIdx: TChkId);
  public
    /// <summary>Runs the whole sequence once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>fixture indexed.</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>writer emitted seealso crefs.</summary>
    [Test] procedure WriterEmittedSeealso;
    /// <summary>seealso lines stripped.</summary>
    [Test] procedure SeealsoStripped;
    /// <summary>checker reports the drift.</summary>
    [Test] procedure CheckerReportsDrift;
    /// <summary>repairer plans a fix for what the checker reported.</summary>
    [Test] procedure RepairerPlansFix;
    /// <summary>the repair converges: drift reaches 0.</summary>
    [Test] procedure RepairConverges;
    /// <summary>the repair restored the seealso crefs.</summary>
    [Test] procedure RepairRestoredSeealso;
    /// <summary>second pass is a no-op.</summary>
    [Test] procedure SecondPassNoOp;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Doc1.Util,
  DLT.Engine,
  DLT.WorkDir;

const
  CFixture = '''
unit SeeAlsoAgree;

interface

type
  /// <summary>Scanner state with mutually-referencing members.</summary>
  TScanner = record
  public
    Depth: Integer;
    InStr: Boolean;
    /// <summary>Clears all state; call once before scanning.</summary>
    procedure Reset;
    /// <summary>Advances one step.</summary>
    procedure Step;
    /// <summary>True while inside a string literal.</summary>
    function Peek: Boolean;
  end;

implementation

procedure TScanner.Reset;
begin
  Depth := 0;
  InStr := False;
end;

procedure TScanner.Step;
begin
  if Peek then Exit;
  Inc(Depth);
end;

function TScanner.Peek: Boolean;
begin
  Result := InStr;
end;

end.
''';

procedure TDLD2b3FixSeealsoAgreementTest.Chk(pIdx: TChkId; pOk: Boolean; const pMsg: string);
begin
  FFlags[pIdx]:= pOk;
  FMsgs[pIdx]:= pMsg;
end;

procedure TDLD2b3FixSeealsoAgreementTest.Pass(pIdx: TChkId);
begin
  Assert.IsTrue(FFlags[pIdx], FMsgs[pIdx]);
end;

procedure TDLD2b3FixSeealsoAgreementTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD1.NewWork('d2b3seealso', Src);
  var Pas: string:= Src + '\SeeAlsoAgree.pas';
  var Db: string:= FWork + '\agree.sqlite';
  var LintOut: string:= FWork + '\lintall.txt';
  TD1.Put(Pas, CFixture);
  TD1.Idx(Src, Db, FWork);
  Chk(ckFixtureIndexed, TFile.Exists(Db), 'db missing');
  TD1.Spawn(['document', '--unit', Pas, '--db', Db, '--apply', '--no-backup'], FWork);
  TD1.Idx(Src, Db, FWork);
  Chk(ckWriterEmittedSeealso, TD1.M(TD1.Get(Pas), '<seealso cref='), 'fixture must actually exercise the option the two paths disagreed about');
  var Kept: TArray<string>:= [];
  for var L: string in TD1.Lines(TD1.Get(Pas)) do
    if not TD1.M(L, '<seealso cref=') then Kept:= Kept + [L];
  TD1.Put(Pas, string.Join(#10, Kept));
  TD1.Idx(Src, Db, FWork);
  Chk(ckSeealsoStripped, not TD1.M(TD1.Get(Pas), '<seealso cref='), 'seealso lines remain');
  var Lint0: string:= TD1.Spawn(['lint-all', '--output', LintOut, '--db', Db, '--quiet'], FWork).Both;
  var Drift0: Integer:= TRegEx.Matches(Lint0, 'doc-drift|doc-engine-refresh').Count;
  Chk(ckCheckerReportsDrift, Drift0 > 0, 'if the checker is silent here the fixture no longer exercises the seam');
  var Fix: string:= TD1.Spawn(['lint-all', '--output', LintOut, '--db', Db, '--quiet', '--fix'], FWork).Both;
  Chk(ckRepairerPlansFix, not TD1.M(Fix, 'autofix: no fixable findings'), 'checker said stale, repairer said nothing to do');
  TD1.Spawn(['lint-all', '--output', LintOut, '--db', Db, '--quiet', '--fix', '--apply', '--no-compile-gate'], FWork);
  TD1.Idx(Src, Db, FWork);
  var Lint1: string:= TD1.Spawn(['lint-all', '--output', LintOut, '--db', Db, '--quiet'], FWork).Both;
  var Drift1: Integer:= TRegEx.Matches(Lint1, 'doc-drift|doc-engine-refresh').Count;
  Chk(ckRepairConverges, Drift1 = 0, Format('was %d, now %d', [Drift0, Drift1]));
  Chk(ckRepairRestoredSeealso, TD1.M(TD1.Get(Pas), '<seealso cref='), 'seealso crefs not restored');
  var Fix2: string:= TD1.Spawn(['lint-all', '--output', LintOut, '--db', Db, '--quiet', '--fix'], FWork).Both;
  Chk(ckSecondPassNoOp, TD1.M(Fix2, 'autofix: no fixable findings'), Fix2);
end;

procedure TDLD2b3FixSeealsoAgreementTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3FixSeealsoAgreementTest.FixtureIndexed;
begin
  Pass(ckFixtureIndexed);
end;

procedure TDLD2b3FixSeealsoAgreementTest.WriterEmittedSeealso;
begin
  Pass(ckWriterEmittedSeealso);
end;

procedure TDLD2b3FixSeealsoAgreementTest.SeealsoStripped;
begin
  Pass(ckSeealsoStripped);
end;

procedure TDLD2b3FixSeealsoAgreementTest.CheckerReportsDrift;
begin
  Pass(ckCheckerReportsDrift);
end;

procedure TDLD2b3FixSeealsoAgreementTest.RepairerPlansFix;
begin
  Pass(ckRepairerPlansFix);
end;

procedure TDLD2b3FixSeealsoAgreementTest.RepairConverges;
begin
  Pass(ckRepairConverges);
end;

procedure TDLD2b3FixSeealsoAgreementTest.RepairRestoredSeealso;
begin
  Pass(ckRepairRestoredSeealso);
end;

procedure TDLD2b3FixSeealsoAgreementTest.SecondPassNoOp;
begin
  Pass(ckSecondPassNoOp);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3FixSeealsoAgreementTest);

end.
