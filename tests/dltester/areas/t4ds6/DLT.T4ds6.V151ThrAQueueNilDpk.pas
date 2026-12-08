unit DLT.T4ds6.V151ThrAQueueNilDpk;

/// <summary>Twin of run_v151_THR-A_queue_nil_dpk.ps1: queue-nil-in-package takes package membership from a .dpk contains list; the listed unit fires once, the unlisted unit never, and with the .dpk removed the listed unit goes silent again (positive control).</summary>
/// <remarks>All 3 checks (1:1). Fixture folder tests\autotest\fixtures\v151-THR-A\queue-nil-in-package copied to a scratch folder, Pkg.dpk.txt stored as Pkg.dpk there. Spawned engine, stdout only. Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_THR-A_queue_nil_dpk.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6V151ThrAQueueNilDpkTest = class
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
    procedure T1V151ThrAQueueNilDpkCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common;

procedure TDLT4ds6V151ThrAQueueNilDpkTest.SetupFixture;
const
  CRule = 'queue-nil-in-package';
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6thraqueue');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v151-THR-A\queue-nil-in-package');
    TFile.Copy(Fx.P('Pkg.dpk.txt'), Fx.P('Pkg.dpk'), True);
    var A: Integer:= Length(TT3.LinesOf(TT3.Finds(Fx, ['lint', Fx.P('PkgUnit.pas'), '--rule', CRule]), CRule));
    var B: Integer:= Length(TT3.LinesOf(TT3.Finds(Fx, ['lint', Fx.P('AppUnit.pas'), '--rule', CRule]), CRule));
    TFile.Delete(Fx.P('Pkg.dpk'));
    var C: Integer:= Length(TT3.LinesOf(TT3.Finds(Fx, ['lint', Fx.P('PkgUnit.pas'), '--rule', CRule]), CRule));
    FRec.Add('listed unit: expected 1 hit', A = 1, 'got ' + IntToStr(A));
    FRec.Add('unlisted unit: expected 0 hits', B = 0, 'got ' + IntToStr(B));
    FRec.Add('positive control (no .dpk): expected 0 hits', C = 0, 'got ' + IntToStr(C));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds6V151ThrAQueueNilDpkTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6V151ThrAQueueNilDpkTest.T1V151ThrAQueueNilDpkCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V151ThrAQueueNilDpkCheck', ['listed unit: expected 1 hit',
    'unlisted unit: expected 0 hits',
    'positive control (no .dpk): expected 0 hits']);
  TDUnitX.RegisterTestFixture(TDLT4ds6V151ThrAQueueNilDpkTest);

end.
