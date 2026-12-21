unit DLT.T210psf14.T2Types;

/// <summary>Twin of run_t2_types.ps1: criticalsection-not-released uses the receiver type fact: an Enter/Acquire on a receiver provably not a lock (TSemaphore) is not a lock acquire; with the ref_types table dropped, and with no index, the rule answers as before (the trigger line fires).</summary>
/// <remarks>The ref_types table is dropped through the FireDAC scratch-DB writer TH2.Exec. One test per Check of the runner (same names); the scenario runs once in SetupFixture. The engine is SPAWNED (TT3.Go). Category t210psf14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_t2_types.ps1 twin.</summary>
  [TestFixture]
  [Category('t210psf14')]
  TDLT210psf14T2TypesTest = class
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
    procedure T1T2TypesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4fs16.H2Common,
  DLT.T5bs2.Common,
  DLT.T210psf14.Common;

procedure TDLT210psf14T2TypesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t210psf14t2');
  try
    TT5.CopySrc(Fx, 'tests\lint-project\t2-types', 'src');
    var Src: string:= Fx.P('src');
    var Use: string:= TPath.Combine(Src, 'uT2Use.pas');
    var Db: string:= Fx.P('t2.sqlite');
    var Old: string:= Fx.P('old.sqlite');
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    TFile.Copy(Db, Old, True);
    TH2.Exec(Old, 'DROP TABLE ref_types');
    var Gone: TDLProcResult:= TT3.Go(Fx, ['sql', '--db', Old, '--query', 'SELECT name FROM sqlite_master WHERE name = ''ref_types''']);
    FRec.Add('the control DB really has no ref_types', TP14.ZeroRows(Gone.StdOut + ' ' + Gone.StdErr));

    var Rule: string:= 'criticalsection-not-released';
    var Want: TArray<Integer>:= TT5.RegexLines(Use, '// TRIGGER-T2-LOCK');
    var Ctrl: TArray<Integer>:= TT5.RegexLines(Use, '// CONTROL-T2-LOCK');
    FRec.Add(Rule + ' has a trigger and a control in the fixture', (Length(Want) > 0) and (Length(Ctrl) > 0));
    var Full: TArray<Integer>:= TT5.RuleLines(TT5.Json(Fx, ['lint-all', '--db', Db, '--rule', Rule]), Rule, '*uT2Use*');
    FRec.Add(Rule + ' with the index fires exactly on the TRIGGER lines', TT5.Show(Full) = TT5.Show(TT5.Sorted(Want)), 'got [' + TT5.Show(Full) + '] want [' + TT5.Show(TT5.Sorted(Want)) + ']');
    var NoTbl: TArray<Integer>:= TT5.RuleLines(TT5.Json(Fx, ['lint-all', '--db', Old, '--rule', Rule]), Rule, '*uT2Use*');
    FRec.Add(Rule + ' with ref_types dropped answers as today', TT5.Show(NoTbl) = TT5.Show(TT5.Sorted(Want)), 'got [' + TT5.Show(NoTbl) + '] want [' + TT5.Show(TT5.Sorted(Want)) + ']');
    var NoIdx: TArray<Integer>:= TT5.RuleLines(TT5.Json(Fx, ['lint', Use, '--rule', Rule]), Rule, '*uT2Use*');
    FRec.Add(Rule + ' with no index answers as today', TT5.Show(NoIdx) = TT5.Show(TT5.Sorted(Want)), 'got [' + TT5.Show(NoIdx) + '] want [' + TT5.Show(TT5.Sorted(Want)) + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT210psf14T2TypesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210psf14T2TypesTest.T1T2TypesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1T2TypesCheck', ['the control DB really has no ref_types', 'criticalsection-not-released has a trigger and a control in the fixture', 'criticalsection-not-released with the index fires exactly on the TRIGGER lines', 'criticalsection-not-released with ref_types dropped answers as today', 'criticalsection-not-released with no index answers as today']);
  TDUnitX.RegisterTestFixture(TDLT210psf14T2TypesTest);

end.