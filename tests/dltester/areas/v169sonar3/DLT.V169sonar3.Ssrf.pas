unit DLT.V169sonar3.Ssrf;

/// <summary>1.69 SONAR-3 SQ-10 family 1: taint-ssrf (CWE-918) -- a tainted value reaches the URL argument of
/// TIdHTTP.Get / Post, THTTPClient.Get / Head, TNetHTTPClient.Get or the TNetHTTPRequest.URL write.</summary>
/// <remarks>Fixture tests\fixtures\v169\sonar3\Ssrf169 over the built-in rules\taint-sinks.json (no --config).
/// The seven positives are RED before the catalogue rows exist (the rule id is unknown); the six near-misses
/// (constant URL, body-only taint, local constant) must stay silent; the rule is OFF by default.
/// Every engine call is a spawned engine (DLT.T3s1.Common). Category v169sonar3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>The taint-ssrf catalogue rows.</summary>
  [TestFixture]
  [Category('v169sonar3')]
  TDLV169sonar3SsrfTest = class
  strict private
    FFx: TC4Fx;
    FSrc: TArray<string>;
    FAll: TArray<TTwinFind>;
    FDefaultCount: Integer;
    FRules: string;
    function LineOf(const pMarker: string): Integer;
    function At(pLine: Integer): TArray<TTwinFind>;
  public
    /// <summary>Indexes the fixture once and runs lint-all with the rule named, by default and disabled.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>S1: every positive marker line carries exactly one taint-ssrf warning naming CWE-918.</summary>
    /// <param name="pMarker">Marker text of the line.</param>
    [Test]
    [TestCase('IdGet', 'ssrf-idhttp-get-bad')]
    [TestCase('IdPost', 'ssrf-idhttp-post-bad')]
    [TestCase('ClientGet', 'ssrf-httpclient-get-bad')]
    [TestCase('ClientHead', 'ssrf-httpclient-head-bad')]
    [TestCase('NetGet', 'ssrf-nethttpclient-get-bad')]
    [TestCase('NetUrl', 'ssrf-nethttprequest-url-bad')]
    [TestCase('Helper', 'ssrf-helper-sink')]
    procedure S1_Positive(const pMarker: string);
    /// <summary>S2: a constant URL, a body-only taint, a local constant and the uncatalogued Delete verb stay silent.</summary>
    /// <param name="pMarker">Marker text of the line.</param>
    [Test]
    [TestCase('IdConst', 'ssrf-idhttp-const-near')]
    [TestCase('IdBody', 'ssrf-idhttp-body-near')]
    [TestCase('ClientConst', 'ssrf-httpclient-const-near')]
    [TestCase('NetConst', 'ssrf-nethttpclient-const-near')]
    [TestCase('IdLocal', 'ssrf-idhttp-localconst-near')]
    [TestCase('IdDelete', 'ssrf-idhttp-delete-near')]
    procedure S2_Negative(const pMarker: string);
    /// <summary>S3: exactly the seven positives, no other taint-ssrf finding.</summary>
    [Test] procedure S3_ExactCount;
    /// <summary>S4: OFF by default -- without --enable the rule reports nothing, and rules --json lists it.</summary>
    [Test] procedure S4_OffByDefault;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

// positive-control: taint-ssrf
const
  RULE = 'taint-ssrf';

function TDLV169sonar3SsrfTest.LineOf(const pMarker: string): Integer;
begin
  for var I: Integer:= 0 to High(FSrc) do
    if FSrc[I].Contains('{ ' + pMarker + ' }') then
      Exit(I + 1);
  raise EArgumentException.Create('marker not found: ' + pMarker);
end;

function TDLV169sonar3SsrfTest.At(pLine: Integer): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in FAll do
    if (F.Rule = RULE) and (F.Line = pLine) then
      Result:= Result + [F];
end;

procedure TDLV169sonar3SsrfTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169sonar3ssrf');
  TT4s.CopyTop(FFx, 'tests\fixtures\v169\sonar3\Ssrf169', 'fx');
  FSrc:= TFile.ReadAllLines(FFx.P('fx\uSsrf169.pas'));
  var Db: string:= FFx.P('fx.sqlite');
  TT3.Go(FFx, ['index', FFx.P('fx'), '--db', Db]);
  FAll:= TT3.Finds(FFx, ['lint-all', '--db', Db, '--quiet', '--enable', RULE]);
  FDefaultCount:= 0;
  for var F: TTwinFind in TT3.Finds(FFx, ['lint-all', '--db', Db, '--quiet']) do
    if F.Rule = RULE then
      Inc(FDefaultCount);
  FRules:= TT3.Go(FFx, ['rules', '--json']).StdOut;
end;

procedure TDLV169sonar3SsrfTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLV169sonar3SsrfTest.S1_Positive(const pMarker: string);
begin
  var H: TArray<TTwinFind>:= At(LineOf(pMarker));
  Assert.IsTrue(Length(H) = 1, pMarker + ': findings on line ' + IntToStr(LineOf(pMarker)) + ' = ' + IntToStr(Length(H)));
  Assert.AreEqual('warning', H[0].Severity, 'severity');
  Assert.IsTrue(H[0].Msg.Contains('CWE-918'), 'message names CWE-918: ' + H[0].Msg);
end;

procedure TDLV169sonar3SsrfTest.S2_Negative(const pMarker: string);
begin
  Assert.IsTrue(Length(At(LineOf(pMarker))) = 0, pMarker + ': a taint-ssrf finding fired');
end;

procedure TDLV169sonar3SsrfTest.S3_ExactCount;
begin
  var N: Integer:= 0;
  for var F: TTwinFind in FAll do
    if F.Rule = RULE then
      Inc(N);
  Assert.AreEqual(7, N, 'taint-ssrf findings on the fixture');
end;

procedure TDLV169sonar3SsrfTest.S4_OffByDefault;
begin
  Assert.AreEqual(0, FDefaultCount, 'taint-ssrf is OFF by default');
  Assert.IsTrue(FRules.Contains('"taint-ssrf"'), 'rules --json lists taint-ssrf');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169sonar3SsrfTest);

end.