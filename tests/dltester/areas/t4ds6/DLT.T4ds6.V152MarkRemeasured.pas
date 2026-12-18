unit DLT.T4ds6.V152MarkRemeasured;

/// <summary>Twin of run_v152_MARK_remeasured.ps1: hint review-marker-remeasured -- a routine-metric dl:ok stamped under an older (v1) hash or measure-algorithm version that is STILL valid under the v2 hash stays suppressed and gets exactly one hint naming the rule and the re-stamp command; a marker that really went stale reports review-marker-stale and gets no hint.</summary>
/// <remarks>All 8 checks (1:1). Probe unit uRemeasProbe (a 6-deep deep-nesting routine) written by the twin as the runner does, indexed into a scratch DB; `lint --db --rule deep-nesting` text output, stdout only; DRAGLINT_TEST_METRIC_ALGO_BUMP is set for one spawned call at a time. Spawned engine. Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_MARK_remeasured.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6V152MarkRemeasuredTest = class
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
    procedure T1V152MarkRemeasuredCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Hash,
  System.RegularExpressions,
  DLT.T4ds3.Common,
  DLT.T4ds6.Common;

const
  CHeader = 'procedure Deep(A, B, C, D, E, F, G: Boolean);';
  CHashLen = 4;
  CMetric = 6;

type
  /// <summary>What one lint run printed (the runner's Lint result).</summary>
  TLintOut = record
    /// <summary>The deep-nesting finding is reported.</summary>
    Finding: Boolean;
    /// <summary>A review-marker-stale finding is reported.</summary>
    Stale: Boolean;
    /// <summary>Number of review-marker-remeasured hints.</summary>
    Remeas: Integer;
    /// <summary>The v2 hash named by a stale hint.</summary>
    Want: string;
    /// <summary>The whole stdout.</summary>
    Raw: string;
  end;

/// <summary>Writes the probe unit with a marker, an edited body and / or a deeper leaf (the runner's Probe).</summary>
procedure Probe(pFx: TC4Fx; const pMarker: string; pEditBody, pDeeper: Boolean);  // dl:ok boolean-flag-parameter@b108 -- REVIEWED 2026-12-06 DTEST4D: pEditBody / pDeeper are the runner own independent probe switches (Probe marker editBody deeper); splitting them would hide the 1:1 mapping to the runner
begin
  var Hdr: string:= CHeader;
  if pMarker <> '' then
    Hdr:= Hdr + '  // dl:ok deep-nesting@' + pMarker + ' -- probe';
  var Leaf: string:= (if pEditBody then 'Inc(N, 2)' else 'Inc(N)');
  if pDeeper then
    Leaf:= 'if G then ' + Leaf;
  pFx.Put('uRemeasProbe.pas', 'unit uRemeasProbe;'#13#10'interface'#13#10 + CHeader + #13#10'implementation'#13#10'var N: Integer;'#13#10#13#10 + Hdr + #13#10'begin'#13#10 +
    '  if A then'#13#10'    if B then'#13#10'      if C then'#13#10'        if D then'#13#10'          if E then'#13#10'            if F then'#13#10 +
    '              ' + Leaf + ';'#13#10'end;'#13#10'end.');
end;

/// <summary>Lints the probe for deep-nesting with an optional metric-algorithm bump (the runner's Lint).</summary>
function LintProbe(pFx: TC4Fx; const pDb, pBump: string): TLintOut;
begin
  Result.Raw:= TT43.GoEnvs(pFx, ['DRAGLINT_TEST_METRIC_ALGO_BUMP=' + pBump], ['lint', pFx.P('uRemeasProbe.pas'), '--db', pDb, '--rule', 'deep-nesting']).StdOut;
  Result.Finding:= C4Rx(Result.Raw, '\[\w+\] deep-nesting:');
  Result.Stale:= C4Rx(Result.Raw, 'review-marker-stale');
  Result.Remeas:= TRegEx.Matches(Result.Raw, 'review-marker-remeasured', [roIgnoreCase]).Count;
  var M: TMatch:= TRegEx.Match(Result.Raw, 'hashes to @([0-9a-f]{4})', [roIgnoreCase]);
  Result.Want:= (if M.Success then M.Groups[1].Value else '');
end;

/// <summary>The legacy (1.51.0 / v1) hash: sha256(normalized header|metric), first four hex (the runner's LegacyHash).</summary>
function LegacyHash(pMetric: Integer): string;
begin
  var Norm: string:= LowerCase(CHeader.Replace(' ', '').Replace(#9, ''));
  var H1: string:= LowerCase(THashSHA2.GetHashString(Norm, SHA256));
  Result:= Copy(LowerCase(THashSHA2.GetHashString(Copy(H1, 1, CHashLen) + '|' + IntToStr(pMetric), SHA256)), 1, CHashLen);
end;

procedure TDLT4ds6V152MarkRemeasuredTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6markremeas');
  try
    var Db: string:= Fx.P('probe.sqlite');
    Probe(Fx, '', False, False);
    TT46.IxMust(Fx, Fx.Work, Db);
    var R: TLintOut:= LintProbe(Fx, Db, '');
    FRec.Add('1 deep-nesting fires on the unmarked probe', R.Finding, R.Raw);
    Probe(Fx, '0001', False, False);
    R:= LintProbe(Fx, Db, '');
    var Want: string:= R.Want;
    FRec.Add('2 a wrong marker is stale and names the v2 hash', R.Stale and (Want <> ''), 'want=' + Want);
    Probe(Fx, Want, False, False);
    R:= LintProbe(Fx, Db, '');
    FRec.Add('3 a current v2 marker: suppressed, no stale, no remeasured hint', not R.Finding and not R.Stale and (R.Remeas = 0), R.Raw);
    var Legacy: string:= LegacyHash(CMetric);
    Probe(Fx, Legacy, False, False);
    R:= LintProbe(Fx, Db, '');
    FRec.Add('4 legacy (v1) marker, unchanged code: suppressed + exactly one hint', not R.Finding and not R.Stale and (R.Remeas = 1), 'hints=' + IntToStr(R.Remeas));
    FRec.Add('8 the hint names the rule and the re-stamp command', C4Rx(R.Raw, 'deep-nesting') and C4Rx(R.Raw, 'allow --fix-line'), R.Raw);
    Probe(Fx, Legacy, False, True);
    R:= LintProbe(Fx, Db, '');
    FRec.Add('5 legacy marker + growth: stale, no remeasured hint', R.Stale and (R.Remeas = 0), R.Raw);
    Probe(Fx, Want, False, False);
    R:= LintProbe(Fx, Db, 'deep-nesting:+1');
    FRec.Add('6 v2 marker + algorithm bump + unchanged body: suppressed + exactly one hint', not R.Finding and not R.Stale and (R.Remeas = 1), 'hints=' + IntToStr(R.Remeas));
    Probe(Fx, Want, True, False);
    R:= LintProbe(Fx, Db, 'deep-nesting:+1');
    FRec.Add('7 v2 marker + algorithm bump + edited body: stale, no remeasured hint', R.Stale and (R.Remeas = 0), R.Raw);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds6V152MarkRemeasuredTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6V152MarkRemeasuredTest.T1V152MarkRemeasuredCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// Rule-fixture positive control (run_rule_fixture_positive_control.ps1 OwnRunner map): this twin owns the fixtures of these rules since its PS runner run_v152_MARK_remeasured.ps1 was retired (1.71 POSCTLRETIRE).
// positive-control: review-marker-remeasured

initialization
  TC4Registry.Add('T1V152MarkRemeasuredCheck', ['1 deep-nesting fires on the unmarked probe',
    '2 a wrong marker is stale and names the v2 hash',
    '3 a current v2 marker: suppressed, no stale, no remeasured hint',
    '4 legacy (v1) marker, unchanged code: suppressed + exactly one hint',
    '8 the hint names the rule and the re-stamp command',
    '5 legacy marker + growth: stale, no remeasured hint',
    '6 v2 marker + algorithm bump + unchanged body: suppressed + exactly one hint',
    '7 v2 marker + algorithm bump + edited body: stale, no remeasured hint']);
  TDUnitX.RegisterTestFixture(TDLT4ds6V152MarkRemeasuredTest);

end.
