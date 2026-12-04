unit DLT.T2h1.TaintF1;

/// <summary>taint-sql-injection on index fact F1 (ref_types + ref_receivers): a dotted receiver's static type decides, so Self.FEdit.Text (TEdit) and Self.FFancy.Text (TFancyEdit, a descendant of TCustomEdit) are errors, Self.ParamsLabel.Text (a TLabel named like a parameter) is no source, an undeclared receiver stays a weak warning and a typed dotted sink Self.FConn.ExecSQL is an error.</summary>
/// <remarks>Twin of tests\autotest\run_taint_f1.ps1 (6 tests, same expectations). NOT twinned: the NO-FACTS arm of the runner (the same index with ref_types and ref_receivers renamed away through python sqlite3, then answers as before F1): the engine's sql verb is read-only and a test has no SQLite writer for an index; the runner keeps that arm. Fixture tests\lint-project\taint-f1. The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_taint_f1.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1TaintF1Test = class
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
    procedure H1TaintF1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T2h1.Common;

function Sev(const pFindings: TArray<TFinding>; pLine: Integer): string;
begin
  Result:= '<none>';
  for var F: TFinding in pFindings do
    if (F.Rule = 'taint-sql-injection') and (F.Line = pLine) then
      Exit(F.Severity);
end;

procedure TDLT2h1TaintF1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2htf1');
  try
    Fx.CopyFixture('tests\lint-project\taint-f1', 'src');
    var Db: string:= Fx.P('f1.sqlite');
    var R: TC4Res:= Fx.Index(Fx.P('src'), Db);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Lint: TArray<TFinding>:= TT2h.Findings(TT2h.Eng(Fx, ['lint-all', '--db', Db, '--json', '--quiet']).StdOut);
    FRec.Add('L39', Sev(Lint, 39) = 'error', 'line 39 Self.FEdit.Text: severity ' + Sev(Lint, 39) + ', expected error');  // dl:ok large-magic-number@1801, magic-literal@1801 -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    FRec.Add('L44', Sev(Lint, 44) = 'error', 'line 44 TFancyEdit descends TCustomEdit: severity ' + Sev(Lint, 44) + ', expected error');  // dl:ok large-magic-number@277a, magic-literal@277a -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    FRec.Add('L49', Sev(Lint, 49) = '<none>', 'line 49 TLabel named ParamsLabel: severity ' + Sev(Lint, 49) + ', expected no finding');  // dl:ok large-magic-number@def0, magic-literal@def0 -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    FRec.Add('L54', Sev(Lint, 54) = 'warning', 'line 54 unknown receiver type: severity ' + Sev(Lint, 54) + ', expected warning');  // dl:ok large-magic-number@6e7a, magic-literal@6e7a -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    FRec.Add('L59', Sev(Lint, 59) = 'error', 'line 59 typed dotted sink Self.FConn.ExecSQL: severity ' + Sev(Lint, 59) + ', expected error');  // dl:ok large-magic-number@b189, magic-literal@b189 -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
  finally
    Fx.Free;
  end;
end;

procedure TDLT2h1TaintF1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1TaintF1Test.H1TaintF1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1TaintF1Check', ['index', 'L39', 'L44', 'L49', 'L54', 'L59']);
  TDUnitX.RegisterTestFixture(TDLT2h1TaintF1Test);

end.
