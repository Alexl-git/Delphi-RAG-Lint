unit DLT.T4cs5.V151DfmaFormRules;

/// <summary>Twin of run_v151_DFMA_form_rules.ps1 (wave v151 lane DFMA): the form rules that read more than one file, on the committed fixtures v151-DFMA. inherited-form-handler-without-inherited walks TChildForm -> TMidForm -> TBaseForm and fires only on btnSaveClick (line 21); form-access-before-create (30) and form-autocreate-and-manual (37) read ProjForms.dpr's creation order; foreign-form-control-access (52, ON by default since 1.52 DEFAULTS); unit-missing-from-uses on UOrphan.dfm (7) but not on UMain.dfm. Each case runs twice, `lint &lt;file&gt;` without an index and `lint-all` over a private index, and each positive control re-runs with --disable.</summary>
/// <remarks>25 runner checks -> 25 tests, 1:1. The fixture folder is copied into a scratch folder first (the runner lints it in place; lint writes nothing). The "(got N)" counts in the runner's check names are left out of the ids. Spawned engine. Category t4cs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_DFMA_form_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs5')]
  TDLT4cs5V151DfmaFormRulesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1DfmaCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs5.Common;

const
  IDS: array[0..24] of string = (
    'lint: inherited-form-handler-without-inherited at UChildForm.pas:21', 'lint: only that handler fires', 'control: --disable removes it',
    'lint: form-access-before-create at UMain.pas:30', 'lint: one form-access-before-create',
    'lint: form-autocreate-and-manual at UMain.pas:37', 'lint: one form-autocreate-and-manual',
    'lint: foreign-form-control-access at UMain.pas:52', 'lint: one foreign-form-control-access',
    'lint: UMain.dfm reference to dmMain is covered by uses UDm',
    'control: --disable removes form-access-before-create', 'control: --disable removes form-autocreate-and-manual',
    'default: foreign-form-control-access is ON by default (1.52 DEFAULTS)', 'control: --disable removes foreign-form-control-access',
    'lint: unit-missing-from-uses at UOrphan.dfm:7', 'control: --disable removes it (orphan)',
    'index inherit exit 0', 'index proj exit 0',
    'lint-all: inherited-form-handler-without-inherited at UChildForm.pas:21', 'lint-all: only that handler fires',
    'lint-all: form-access-before-create at UMain.pas:30', 'lint-all: form-autocreate-and-manual at UMain.pas:37',
    'lint-all: foreign-form-control-access at UMain.pas:52', 'lint-all: unit-missing-from-uses at UOrphan.dfm:7',
    'lint-all: counts 1/1/1');

function Has(const pFinds: TArray<TTwinFind>; const pRule: string; pLine: Integer; const pFile: string): Boolean;
begin
  Result:= False;
  for var F: TTwinFind in pFinds do
    if SameText(F.Rule, pRule) and (F.Line = pLine) and SameText(F.FileName, pFile) then
      Exit(True);
end;

function CountOf(const pFinds: TArray<TTwinFind>; const pRule: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pFinds do
    if SameText(F.Rule, pRule) then
      Inc(Result);
end;

procedure TDLT4cs5V151DfmaFormRulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs5dfma');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v151-DFMA');
    var Foreign: string:= 'foreign-form-control-access';
    // 1. lint, no index
    var Child: string:= Fx.P('inherit\UChildForm.pas');
    var F: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Child]);
    FRec.Add(IDS[0], Has(F, 'inherited-form-handler-without-inherited', 21, 'UChildForm.pas'), '');  // dl:ok magic-literal@a2f5 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(IDS[1], CountOf(F, 'inherited-form-handler-without-inherited') = 1, 'got ' + IntToStr(CountOf(F, 'inherited-form-handler-without-inherited')));
    F:= TT3.Finds(Fx, ['lint', Child, '--disable', 'inherited-form-handler-without-inherited']);
    FRec.Add(IDS[2], not Has(F, 'inherited-form-handler-without-inherited', 21, 'UChildForm.pas'), '');  // dl:ok magic-literal@a2f5 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var Main: string:= Fx.P('proj\UMain.pas');
    F:= TT3.Finds(Fx, ['lint', Main, '--enable', Foreign]);
    FRec.Add(IDS[3], Has(F, 'form-access-before-create', 30, 'UMain.pas'), '');  // dl:ok magic-literal@bba0 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(IDS[4], CountOf(F, 'form-access-before-create') = 1, 'got ' + IntToStr(CountOf(F, 'form-access-before-create')));
    FRec.Add(IDS[5], Has(F, 'form-autocreate-and-manual', 37, 'UMain.pas'), '');  // dl:ok magic-literal@5a8c -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(IDS[6], CountOf(F, 'form-autocreate-and-manual') = 1, 'got ' + IntToStr(CountOf(F, 'form-autocreate-and-manual')));
    FRec.Add(IDS[7], Has(F, Foreign, 52, 'UMain.pas'), '');  // dl:ok magic-literal@ee47 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(IDS[8], CountOf(F, Foreign) = 1, 'got ' + IntToStr(CountOf(F, Foreign)));
    var DfmHit: Boolean:= False;
    for var X: TTwinFind in F do
      if SameText(X.Rule, 'unit-missing-from-uses') and SameText(X.FileName, 'UMain.dfm') then
        DfmHit:= True;
    FRec.Add(IDS[9], not DfmHit, '');
    F:= TT3.Finds(Fx, ['lint', Main, '--disable', 'form-access-before-create,form-autocreate-and-manual']);
    FRec.Add(IDS[10], not Has(F, 'form-access-before-create', 30, 'UMain.pas'), '');  // dl:ok magic-literal@bba0 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(IDS[11], not Has(F, 'form-autocreate-and-manual', 37, 'UMain.pas'), '');  // dl:ok magic-literal@5a8c -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    // 1.52 DEFAULTS turned foreign-form-control-access ON by default: the run without --enable reports it too
    FRec.Add(IDS[12], CountOf(F, Foreign) = 1, 'got ' + IntToStr(CountOf(F, Foreign)));
    F:= TT3.Finds(Fx, ['lint', Main, '--disable', Foreign]);
    FRec.Add(IDS[13], CountOf(F, Foreign) = 0, 'got ' + IntToStr(CountOf(F, Foreign)));
    var Orphan: string:= Fx.P('proj\UOrphan.pas');
    F:= TT3.Finds(Fx, ['lint', Orphan]);
    FRec.Add(IDS[14], Has(F, 'unit-missing-from-uses', 7, 'UOrphan.dfm'), '');  // dl:ok magic-literal@2b9d -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    F:= TT3.Finds(Fx, ['lint', Orphan, '--disable', 'unit-missing-from-uses']);
    FRec.Add(IDS[15], not Has(F, 'unit-missing-from-uses', 7, 'UOrphan.dfm'), '');  // dl:ok magic-literal@2b9d -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    // 2. lint-all over a private index
    var Ix: TDLProcResult:= S5Go(Fx, Fx.Work, ['index', Fx.P('inherit'), '--db', Fx.P('inherit.sqlite')]);
    FRec.Add(IDS[16], Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    Ix:= S5Go(Fx, Fx.Work, ['index', Fx.P('proj'), '--db', Fx.P('proj.sqlite')]);
    FRec.Add(IDS[17], Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    F:= TT3.Finds(Fx, ['lint-all', '--db', Fx.P('inherit.sqlite')]);
    FRec.Add(IDS[18], Has(F, 'inherited-form-handler-without-inherited', 21, 'UChildForm.pas'), '');  // dl:ok magic-literal@a2f5 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(IDS[19], CountOf(F, 'inherited-form-handler-without-inherited') = 1, 'got ' + IntToStr(CountOf(F, 'inherited-form-handler-without-inherited')));
    F:= TT3.Finds(Fx, ['lint-all', '--db', Fx.P('proj.sqlite'), '--enable', Foreign]);
    FRec.Add(IDS[20], Has(F, 'form-access-before-create', 30, 'UMain.pas'), '');  // dl:ok magic-literal@bba0 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(IDS[21], Has(F, 'form-autocreate-and-manual', 37, 'UMain.pas'), '');  // dl:ok magic-literal@5a8c -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(IDS[22], Has(F, Foreign, 52, 'UMain.pas'), '');  // dl:ok magic-literal@ee47 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(IDS[23], Has(F, 'unit-missing-from-uses', 7, 'UOrphan.dfm'), '');  // dl:ok magic-literal@2b9d -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var N1: Integer:= CountOf(F, 'form-access-before-create');
    var N2: Integer:= CountOf(F, 'form-autocreate-and-manual');
    var N3: Integer:= CountOf(F, Foreign);
    FRec.Add(IDS[24], (N1 = 1) and (N2 = 1) and (N3 = 1), Format('got %d/%d/%d', [N1, N2, N3]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs5V151DfmaFormRulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs5V151DfmaFormRulesTest.T1DfmaCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DfmaCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4cs5V151DfmaFormRulesTest);

end.
