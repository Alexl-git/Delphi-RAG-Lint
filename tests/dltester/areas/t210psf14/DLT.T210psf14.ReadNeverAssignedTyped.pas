unit DLT.T210psf14.ReadNeverAssignedTyped;

/// <summary>Twin of run_read_never_assigned_typed.ps1: read-never-assigned uses the typed receiver fact (ref_receivers): the unrelated-type trigger fires, the relative / unknown-type controls stay silent, --disable silences the rule, and an older index without ref_receivers falls back to the name-only logic.</summary>
/// <remarks>One test per Check of the runner (same names); the scenario runs once in SetupFixture. The engine is SPAWNED (TT3.Go). The ref_receivers table is dropped through the FireDAC scratch-DB writer TH2.Exec. Category t210psf14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_read_never_assigned_typed.ps1 twin.</summary>
  [TestFixture]
  [Category('t210psf14')]
  TDLT210psf14ReadNeverAssignedTypedTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ReadNeverAssignedTypedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4fs16.H2Common,
  DLT.T5bs2.Common,
  DLT.T210psf14.Common;

const
  CRule = 'read-never-assigned';

procedure TDLT210psf14ReadNeverAssignedTypedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t210psf14rnat');
  try
    TT5.CopySrc(Fx, 'tests\lint-project\read-never-assigned-typed', 'src');
    var Fix: string:= Fx.P('src\uRnTyped.pas');
    var Db: string:= Fx.P('rnat.sqlite');
    FRec.Add('index exits 0', TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]).ExitCode = 0);
    var Trig: Integer:= TP14.MarkerLine(Fix, 'TRIGGER-UNRELATED');

    var R1: TArray<Integer>:= TT5.RuleLines(TT5.Json(Fx, ['lint-all', '--db', Db, '--rule', CRule]), CRule);
    FRec.Add('run 1: exactly one finding', Length(R1) = 1);
    FRec.Add('TRIGGER-UNRELATED fires', TP14.Has(R1, Trig));
    FRec.Add('CONTROL-RELATIVE stays silent', not TP14.Has(R1, TP14.MarkerLine(Fix, 'CONTROL-RELATIVE')));
    FRec.Add('CONTROL-UNKNOWNTYPE stays silent', not TP14.Has(R1, TP14.MarkerLine(Fix, 'CONTROL-UNKNOWNTYPE')));

    var R2All: TArray<TTwinFind>:= TT5.Json(Fx, ['lint-all', '--db', Db, '--disable', CRule]);
    FRec.Add('run 2 is not vacuous', Length(R2All) > 0);
    FRec.Add('run 2 --disable: no finding of the rule', Length(TT5.OfRule(R2All, CRule)) = 0);

    var Old: string:= Fx.P('old.sqlite');
    TFile.Copy(Db, Old, True);
    TH2.Exec(Old, 'DROP TABLE ref_receivers');
    var Gone: TDLProcResult:= TT3.Go(Fx, ['sql', '--db', Old, '--query', 'SELECT name FROM sqlite_master WHERE name = ''ref_receivers''']);
    FRec.Add('the control DB really has no ref_receivers', TP14.ZeroRows(Gone.StdOut + ' ' + Gone.StdErr));
    var R3: TArray<Integer>:= TT5.RuleLines(TT5.Json(Fx, ['lint-all', '--db', Old, '--rule', CRule]), CRule);
    FRec.Add('run 3 no ref_receivers (older index): the old name-only logic, TRIGGER-UNRELATED silent', not TP14.Has(R3, Trig));
  finally
    Fx.Free;
  end;
end;

procedure TDLT210psf14ReadNeverAssignedTypedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210psf14ReadNeverAssignedTypedTest.T1ReadNeverAssignedTypedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ReadNeverAssignedTypedCheck', ['index exits 0', 'run 1: exactly one finding', 'TRIGGER-UNRELATED fires', 'CONTROL-RELATIVE stays silent', 'CONTROL-UNKNOWNTYPE stays silent', 'run 2 is not vacuous', 'run 2 --disable: no finding of the rule', 'the control DB really has no ref_receivers', 'run 3 no ref_receivers (older index): the old name-only logic, TRIGGER-UNRELATED silent']);
  TDUnitX.RegisterTestFixture(TDLT210psf14ReadNeverAssignedTypedTest);

end.
