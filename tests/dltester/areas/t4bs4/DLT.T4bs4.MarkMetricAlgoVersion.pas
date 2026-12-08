unit DLT.T4bs4.MarkMetricAlgoVersion;

/// <summary>Twin of run_v1511_MARK_metric_algo_version.ps1: a routine-metric dl:ok survives an engine change in how the metric is measured (DRAGLINT_TEST_METRIC_ALGO_BUMP) but not an edit of the routine; a legacy header|metric marker verifies as before and goes stale on growth.</summary>
/// <remarks>Same 9 checks as the runner (one test per Check line). The env hook is set around the one spawn that needs it (SetEnvironmentVariable) and cleared in a finally. The legacy hash is recomputed with THashSHA2 exactly as the runner does. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_MARK_metric_algo_version.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4MarkMetricAlgoVersionTest = class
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
    procedure T1MarkMetricAlgoVersionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Hash,
  Winapi.Windows,
  DLT.T3s1.Common;

type
  /// <summary>The fields of one plain-text lint run the runner reads.</summary>
  TS4Lint = record
    Finding: Boolean;
    Stale: Boolean;
    Want: string;
    Metric: Integer;
  end;

function LintOne(const pOut: string): TS4Lint;
begin
  Result.Finding:= TRegEx.IsMatch(pOut, '\[\w+\] deep-nesting:');
  Result.Stale:= pOut.Contains('review-marker-stale');
  var M: TMatch:= TRegEx.Match(pOut, 'hashes to @([0-9a-f]{4})');
  Result.Want:= (if M.Success then M.Groups[1].Value else '');
  M:= TRegEx.Match(pOut, 'nests control structures (\d+) deep');
  Result.Metric:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
end;

function LegacyHash(pMetric: Integer): string;
begin
  var Norm: string:= 'procedure Deep(A, B, C, D, E, F, G: Boolean);'.Replace(' ', '').Replace(#9, '').ToLower;
  var H1: string:= THashSHA2.GetHashString(Norm);
  Result:= THashSHA2.GetHashString(H1.Substring(0, 4) + '|' + IntToStr(pMetric)).Substring(0, 4);  // dl:ok magic-literal@de4d -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
end;

procedure TDLT4bs4MarkMetricAlgoVersionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4mrk');
  try
    var Pas: string:= Fx.P('uAlgoProbe.pas');
    var Db: string:= Fx.P('probe.sqlite');
    var Probe: TProc<string, Boolean, Boolean>:=
      procedure(pMarker: string; pEditBody, pDeeper: Boolean)
      begin
        var Hdr: string:= 'procedure Deep(A, B, C, D, E, F, G: Boolean);';
        if pMarker <> '' then
          Hdr:= Hdr + '  // dl:ok deep-nesting@' + pMarker + ' -- probe';
        var Leaf: string:= (if pEditBody then 'Inc(N, 2)' else 'Inc(N)');
        if pDeeper then
          Leaf:= 'if G then ' + Leaf;
        var Src: string:= 'unit uAlgoProbe;'#13#10'interface'#13#10'procedure Deep(A, B, C, D, E, F, G: Boolean);'#13#10'implementation'#13#10'var N: Integer;'#13#10#13#10 + Hdr + #13#10'begin'#13#10 +
          '  if A then'#13#10'    if B then'#13#10'      if C then'#13#10'        if D then'#13#10'          if E then'#13#10'            if F then'#13#10'              ' + Leaf + ';'#13#10'end;'#13#10'end.';
        TFile.WriteAllText(Pas, Src, TEncoding.ASCII);
      end;
    var Lint: TFunc<string, TS4Lint>:=
      function(pBump: string): TS4Lint
      begin
        if pBump <> '' then
          SetEnvironmentVariable('DRAGLINT_TEST_METRIC_ALGO_BUMP', PChar(pBump));
        try
          Result:= LintOne(TT3.Go(Fx, ['lint', Pas, '--db', Db, '--rule', 'deep-nesting']).StdOut);
        finally
          SetEnvironmentVariable('DRAGLINT_TEST_METRIC_ALGO_BUMP', nil);
        end;
      end;
    Probe('', False, False);
    TT3.Go(Fx, ['index', Fx.Work, '--db', Db]);
    var R: TS4Lint:= Lint('');
    FRec.Add('1 deep-nesting fires on the unmarked probe', R.Finding and (R.Metric = 6), 'metric=' + IntToStr(R.Metric));  // dl:ok magic-literal@980d -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    Probe('0001', False, False);
    R:= Lint('');
    var Want: string:= R.Want;
    FRec.Add('2 a wrong marker is stale and names the expected hash', R.Stale and (Want <> ''), 'want=' + Want);
    Probe(Want, False, False);
    R:= Lint('');
    FRec.Add('3 the expected hash verifies', (not R.Finding) and (not R.Stale));
    Probe(Want, True, False);
    R:= Lint('');
    FRec.Add('4 metric-neutral body edit stays verified (T3)', (not R.Finding) and (not R.Stale));
    Probe(Want, False, True);
    R:= Lint('');
    FRec.Add('5 metric growth under the same algorithm is stale', R.Stale, 'metric=' + IntToStr(R.Metric));
    Probe(Want, True, False);
    R:= Lint('deep-nesting:+1');
    FRec.Add('6 algorithm change + edited body -> stale', R.Stale);
    Probe(Want, False, False);
    R:= Lint('deep-nesting:+1');
    FRec.Add('7 algorithm change + unchanged body -> re-measured, not stale', (not R.Finding) and (not R.Stale));
    var Legacy: string:= LegacyHash(6);  // dl:ok magic-literal@22a9 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    Probe(Legacy, False, False);
    R:= Lint('');
    FRec.Add('8 legacy marker verifies as before', (not R.Finding) and (not R.Stale), 'legacy=' + Legacy);
    Probe(Legacy, False, True);
    R:= Lint('');
    FRec.Add('9 legacy marker + growth -> stale', R.Stale);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4MarkMetricAlgoVersionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4MarkMetricAlgoVersionTest.T1MarkMetricAlgoVersionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MarkMetricAlgoVersionCheck', ['1 deep-nesting fires on the unmarked probe',
    '2 a wrong marker is stale and names the expected hash',
    '3 the expected hash verifies',
    '4 metric-neutral body edit stays verified (T3)',
    '5 metric growth under the same algorithm is stale',
    '6 algorithm change + edited body -> stale',
    '7 algorithm change + unchanged body -> re-measured, not stale',
    '8 legacy marker verifies as before',
    '9 legacy marker + growth -> stale']);
  TDUnitX.RegisterTestFixture(TDLT4bs4MarkMetricAlgoVersionTest);

end.