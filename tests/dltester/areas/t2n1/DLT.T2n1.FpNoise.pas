unit DLT.T2n1.FpNoise;

/// <summary>Twin of run_v160_fp_noise.ps1: a legacy (1.51.0 header|metric) routine-metric dl:ok whose routine now measures LOWER than the value it recorded is not stale (suppressed, one review-marker-remeasured hint); growth, a different header and an equal value behave as before.</summary>
/// <remarks>Same checks and expectations as the runner (ids 1..5). The engine runs in-process (TDLEngine), stdout only. The probe unit is written into a TC4Fx scratch folder and indexed once. Category t2n1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v160_fp_noise.ps1 twin.</summary>
  [TestFixture]
  [Category('t2n1')]
  TDLT2n1FpNoiseTest = class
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
    procedure N4FpNoiseCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Hash,
  Winapi.Windows,
  System.RegularExpressions,
  DLT.Engine;

const
  HashChars = 4;
  Header = 'procedure Deep(A, B, C, D, E, F, G: Boolean);';

type
  /// <summary>What one lint run of the probe reported.</summary>
  TProbeRun = record
    Finding, Stale: Boolean;
    Remeasured: Integer;
  end;

/// <summary>The legacy (1.51.0) hash: sha256(sha256(normalized header)[0..4] + '|' + metric)[0..4].</summary>
function LegacyHash(const pHeader: string; pMetric: Integer): string;
begin
  var Norm: string:= pHeader.Replace(' ', '').Replace(#9, '').ToLower;
  var H1: string:= THashSHA2.GetHashString(Norm);
  Result:= THashSHA2.GetHashString(H1.Substring(0, HashChars) + '|' + IntToStr(pMetric)).Substring(0, HashChars);
end;

/// <summary>Writes the probe unit with an optional deep-nesting marker on the implementation header.</summary>
procedure WriteProbe(pFx: TC4Fx; const pMarker: string);
begin
  var Hdr: string:= Header;
  if pMarker <> '' then
    Hdr:= Hdr + '  // dl:ok deep-nesting@' + pMarker + ' -- probe';
  pFx.Put('uLowerProbe.pas', 'unit uLowerProbe;'#10'interface'#10 + Header + #10'implementation'#10'var N: Integer;'#10#10 + Hdr + #10'begin'#10 +
    '  if A then'#10'    if B then'#10'      if C then'#10'        if D then'#10'          if E then'#10'            if F then'#10'              Inc(N);'#10'end;'#10'end.');
end;

/// <summary>Lints the probe for deep-nesting and reads the three signals.</summary>
function LintProbe(pFx: TC4Fx): TProbeRun;
begin
  SetEnvironmentVariable('DRAGLINT_TEST_METRIC_ALGO_BUMP', nil);
  var Txt: string:= TDLEngine.Run(['lint', pFx.P('uLowerProbe.pas'), '--db', pFx.Db, '--rule', 'deep-nesting'], pFx.Work).StdOut;
  Result.Finding:= TRegEx.IsMatch(Txt, '\[\w+\] deep-nesting:', [roIgnoreCase]);
  Result.Stale:= TRegEx.IsMatch(Txt, 'review-marker-stale', [roIgnoreCase]);
  Result.Remeasured:= TRegEx.Matches(Txt, 'review-marker-remeasured', [roIgnoreCase]).Count;
end;

/// <summary>The signals as detail text.</summary>
function Detail(const pRun: TProbeRun): string;
begin
  Result:= 'finding=' + BoolToStr(pRun.Finding, True) + ' stale=' + BoolToStr(pRun.Stale, True) + ' hints=' + IntToStr(pRun.Remeasured);
end;

procedure TDLT2n1FpNoiseTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2nfpnoise');
  try
    WriteProbe(Fx, '');
    TDLEngine.Run(['index', Fx.Work, '--db', Fx.Db], Fx.Work);
    var R: TProbeRun:= LintProbe(Fx);
    FRec.Add('1 deep-nesting fires on the unmarked probe (positive control)', R.Finding, Detail(R));

    WriteProbe(Fx, LegacyHash(Header, 8));  // dl:ok magic-literal@15a5 -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
    R:= LintProbe(Fx);
    FRec.Add('2 legacy @8, measures 6, header unchanged: suppressed, no stale, one hint', not R.Finding and not R.Stale and (R.Remeasured = 1), Detail(R));

    WriteProbe(Fx, LegacyHash(Header, 5));  // dl:ok magic-literal@083b -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
    R:= LintProbe(Fx);
    FRec.Add('3 legacy @5, measures 6 (growth): stale', R.Stale and R.Finding, Detail(R));

    WriteProbe(Fx, LegacyHash('procedure Deep(A, B, C, D, E, F: Boolean);', 8));
    R:= LintProbe(Fx);
    FRec.Add('4 legacy @8 over a different header: stale', R.Stale and R.Finding, Detail(R));

    WriteProbe(Fx, LegacyHash(Header, 6));  // dl:ok magic-literal@c73c -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
    R:= LintProbe(Fx);
    FRec.Add('5 legacy @6, measures 6: suppressed (unchanged behaviour)', not R.Finding and not R.Stale, Detail(R));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2n1FpNoiseTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2n1FpNoiseTest.N4FpNoiseCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('N4FpNoiseCheck', ['1 deep-nesting fires on the unmarked probe (positive control)', '2 legacy @8, measures 6, header unchanged: suppressed, no stale, one hint',
    '3 legacy @5, measures 6 (growth): stale', '4 legacy @8 over a different header: stale', '5 legacy @6, measures 6: suppressed (unchanged behaviour)']);
  TDUnitX.RegisterTestFixture(TDLT2n1FpNoiseTest);

end.
