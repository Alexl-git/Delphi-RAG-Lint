unit DLT.V210n42b.Sinkfam;

/// <summary>N42B: taint-ssrf rows for the indexed Embarcadero HTTP families beyond Indy / THTTPClient: REST.Client
/// (TRESTClient.BaseURL, TRESTHTTP.Execute), System.Net.URLClient (TNetHTTPClient.Execute, TURI.Create), SOAP
/// (THTTPRIO.URL / WSDLLocation, THTTPReqResp.URL), WinInet (InternetOpenUrlW), and the TRESTResponse.Content source.</summary>
/// <remarks>Fixture tests\fixtures\v210\n42b\Fam210 over the built-in rules (no --config). The nine positives are RED
/// before the catalogue rows exist; the near-misses (constant URL, tainted method argument) must stay silent.
/// Category v210n42b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>The N42B catalogue rows.</summary>
  [TestFixture]
  [Category('v210n42b')]
  TDLV210n42bSinkfamTest = class
  strict private
    FFx: TC4Fx;
    FSrc: TArray<string>;
    FAll: TArray<TTwinFind>;
    function LineOf(const pMarker: string): Integer;
    function At(pLine: Integer): TArray<TTwinFind>;
  public
    /// <summary>Indexes the fixture once and runs lint-all with taint-ssrf enabled.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>S1: every positive marker line carries exactly one taint-ssrf warning naming CWE-918.</summary>
    /// <param name="pMarker">Marker text of the line.</param>
    [Test]
    [TestCase('RestBase', 'n42b-rest-baseurl-bad')]
    [TestCase('RestHttp', 'n42b-resthttp-bad')]
    [TestCase('NetExec', 'n42b-netexec-bad')]
    [TestCase('Uri', 'n42b-uri-bad')]
    [TestCase('RioUrl', 'n42b-rio-url-bad')]
    [TestCase('RioWsdl', 'n42b-rio-wsdl-bad')]
    [TestCase('ReqRespUrl', 'n42b-reqresp-url-bad')]
    [TestCase('WinInet', 'n42b-wininet-bad')]
    [TestCase('RestSource', 'n42b-restsource-bad')]
    procedure S1_Positive(const pMarker: string);
    /// <summary>S2: a constant URL or a tainted non-URL argument stays silent.</summary>
    /// <param name="pMarker">Marker text of the line.</param>
    [Test]
    [TestCase('RestBase', 'n42b-rest-baseurl-near')]
    [TestCase('RestHttp', 'n42b-resthttp-near')]
    [TestCase('NetExec', 'n42b-netexec-near')]
    [TestCase('NetMethod', 'n42b-netexec-method-near')]
    [TestCase('Uri', 'n42b-uri-near')]
    [TestCase('Rio', 'n42b-rio-near')]
    [TestCase('WinInet', 'n42b-wininet-near')]
    procedure S2_Negative(const pMarker: string);
    /// <summary>S3: exactly the nine positives, no other taint-ssrf finding.</summary>
    [Test] procedure S3_ExactCount;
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

function TDLV210n42bSinkfamTest.LineOf(const pMarker: string): Integer;
begin
  for var I: Integer:= 0 to High(FSrc) do
    if FSrc[I].Contains('{ ' + pMarker + ' }') then
      Exit(I + 1);
  raise EArgumentException.Create('marker not found: ' + pMarker);
end;

function TDLV210n42bSinkfamTest.At(pLine: Integer): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in FAll do
    if (F.Rule = RULE) and (F.Line = pLine) then
      Result:= Result + [F];
end;

procedure TDLV210n42bSinkfamTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v210n42b');
  TT4s.CopyTop(FFx, 'tests\fixtures\v210\n42b\Fam210', 'fx');
  FSrc:= TFile.ReadAllLines(FFx.P('fx\uFam210.pas'));
  var Db: string:= FFx.P('fx.sqlite');
  TT3.Go(FFx, ['index', FFx.P('fx'), '--db', Db]);
  FAll:= TT3.Finds(FFx, ['lint-all', '--db', Db, '--quiet', '--enable', RULE]);
end;

procedure TDLV210n42bSinkfamTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLV210n42bSinkfamTest.S1_Positive(const pMarker: string);
begin
  var H: TArray<TTwinFind>:= At(LineOf(pMarker));
  Assert.IsTrue(Length(H) = 1, pMarker + ': findings on line ' + IntToStr(LineOf(pMarker)) + ' = ' + IntToStr(Length(H)));
  Assert.AreEqual('warning', H[0].Severity, 'severity');
  Assert.IsTrue(H[0].Msg.Contains('CWE-918'), 'message names CWE-918: ' + H[0].Msg);
end;

procedure TDLV210n42bSinkfamTest.S2_Negative(const pMarker: string);
begin
  Assert.IsTrue(Length(At(LineOf(pMarker))) = 0, pMarker + ': a taint-ssrf finding fired');
end;

procedure TDLV210n42bSinkfamTest.S3_ExactCount;
begin
  var N: Integer:= 0;
  for var F: TTwinFind in FAll do
    if F.Rule = RULE then
      Inc(N);
  Assert.AreEqual(9, N, 'taint-ssrf findings on the fixture');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210n42bSinkfamTest);

end.