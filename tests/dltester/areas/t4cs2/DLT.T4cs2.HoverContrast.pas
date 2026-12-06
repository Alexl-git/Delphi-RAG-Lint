unit DLT.T4cs2.HoverContrast;

/// <summary>Twin of run_hover_contrast.ps1: `contrast-selftest` prints the WCAG contrast ratios the hover popup relies on: black on white is 21.00, a colour on itself 1.00, the keyword blue on a dark background FAILS 4.5 and EnsureReadable lifts it to at least 4.5.</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1 (ids = the runner's Check names). One spawned engine call, read once in the fixture setup. Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_hover_contrast.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2HoverContrastTest = class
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
    procedure T1HoverContrastCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T3s1.Common;

const
  ID_BW = 'black-on-white = 21.00';
  ID_SAME = 'same color = 1.00';
  ID_DARK = 'keyword-blue on dark FAILS 4.5';
  ID_FIXED = 'EnsureReadable clears 4.5';
  RATIO_FLOOR = 4.5;

/// <summary>The runner's `if($out -match 'KEY=([\d.]+)'){[double]$Matches[1]}else{pElse}`.</summary>
function RatioOf(const pText, pKey: string; pElse: Double): Double;
begin
  var M: TMatch:= TRegEx.Match(pText, pKey + '=([\d.]+)', [roIgnoreCase]);
  Result:= (if M.Success then StrToFloat(M.Groups[1].Value, TFormatSettings.Invariant) else pElse);
end;

procedure TDLT4cs2HoverContrastTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2contrast');
  try
    var Out: string:= TT3.Go(Fx, ['contrast-selftest']).Both;
    FRec.Add(ID_BW, C4Rx(Out, 'BLACK_ON_WHITE=21\.00'), Out);
    FRec.Add(ID_SAME, C4Rx(Out, 'SAME=1\.00'), Out);
    var Dark: Double:= RatioOf(Out, 'DARKFAIL', 99);  // dl:ok large-magic-number@9f49 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_DARK, Dark < RATIO_FLOOR, 'ratio=' + FloatToStr(Dark, TFormatSettings.Invariant));
    var Fixed: Double:= RatioOf(Out, 'FIXED', 0);
    FRec.Add(ID_FIXED, Fixed >= RATIO_FLOOR, 'ratio=' + FloatToStr(Fixed, TFormatSettings.Invariant));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2HoverContrastTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2HoverContrastTest.T1HoverContrastCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HoverContrastCheck', [ID_BW, ID_SAME, ID_DARK, ID_FIXED]);
  TDUnitX.RegisterTestFixture(TDLT4cs2HoverContrastTest);

end.
