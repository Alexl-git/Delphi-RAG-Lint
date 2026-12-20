unit DLT.V200rulesec1.Rules;

/// <summary>credential-in-url-or-header (CWE-798), credential-exposure (CWE-532 / 209 / 312) and the SQL macro and raw
/// SQL line sinks of taint-sql-injection (CWE-89), each over a fixture of marked lines.</summary>
/// <remarks>Fixture tests\fixtures\v200\rulesec1\Sec. A line marked `{ name-bad }` must carry exactly one finding of the
/// unit's rule, every other line none, so a new false alarm fails the same test as a lost finding. The credential rule
/// reports at the line that passes the credential on, not inside the log routine. Category v200rulesec1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>The three security rules of this area.</summary>
  [TestFixture]
  [Category('v200rulesec1')]
  TDLV200Rulesec1Test = class
  strict private
    FFx: TC4Fx;
    FAll: TArray<TTwinFind>;
    function Hits(const pRule: string; pLine: Integer; const pUnit: string): Integer;
  public
    /// <summary>Indexes the fixture once (no library index) and runs lint-all with the default rules.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Every `-bad` line of the unit carries exactly one finding of the rule, every other line none.</summary>
    /// <param name="pUnit">Fixture unit file name.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pExpected">Number of `-bad` lines in the unit (guards against an empty run).</param>
    [Test]
    [TestCase('UrlAndHeader', 'uSecUrl.pas,credential-in-url-or-header,7')]
    [TestCase('Exposure', 'uSecCred.pas,credential-exposure,14')]
    [TestCase('SqlMacro', 'uSecMacro.pas,taint-sql-injection,11')]
    procedure MarkedLines(const pUnit, pRule: string; pExpected: Integer);
    /// <summary>The message names the weakness of its sink: log CWE-532, exception text CWE-209, file CWE-312.</summary>
    /// <param name="pMarker">Marker of the line.</param>
    /// <param name="pCwe">Expected CWE id.</param>
    [Test]
    [TestCase('Log', 'cred-param-bad,CWE-532')]
    [TestCase('Exception', 'cred-exception-bad,CWE-209')]
    [TestCase('File', 'cred-file-bad,CWE-312')]
    procedure ExposureNamesCwe(const pMarker, pCwe: string);
    /// <summary>No finding of the URL and header rule repeats the literal it found.</summary>
    [Test] procedure MessageHidesTheValue;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

// positive-control: credential-in-url-or-header, credential-exposure, taint-sql-injection
const
  RULE_URL = 'credential-in-url-or-header';
  RULE_EXPOSURE = 'credential-exposure';
  BAD_MARK = '-bad }';

function TDLV200Rulesec1Test.Hits(const pRule: string; pLine: Integer; const pUnit: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in FAll do
    if (F.Rule = pRule) and (F.Line = pLine) and SameText(F.FileName, pUnit) then
      Inc(Result);
end;

procedure TDLV200Rulesec1Test.SetupFixture;
begin
  FFx:= TC4Fx.Create('v200rulesec1');
  TT4s.CopyTop(FFx, 'tests\fixtures\v200\rulesec1\Sec', 'fx');
  var LDb: string:= FFx.P('fx.sqlite');
  TT3.Go(FFx, ['index', FFx.P('fx'), '--db', LDb, '--library-db', 'none']);
  FAll:= TT3.Finds(FFx, ['lint-all', '--db', LDb, '--quiet', '--library-db', 'none']);
end;

procedure TDLV200Rulesec1Test.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLV200Rulesec1Test.MarkedLines(const pUnit, pRule: string; pExpected: Integer);
begin
  var LLines: TArray<string>:= TFile.ReadAllLines(FFx.P('fx\' + pUnit));
  var LBad: Integer:= 0;
  var LWrong: string:= '';
  for var I: Integer:= 0 to High(LLines) do
  begin
    var LWant: Integer:= if LLines[I].Contains(BAD_MARK) then 1 else 0;
    Inc(LBad, LWant);
    var LGot: Integer:= Hits(pRule, I + 1, pUnit);
    if LGot <> LWant then
      LWrong:= LWrong + sLineBreak + Format('want %d got %d: %s', [LWant, LGot, Trim(LLines[I])]);
  end;
  Assert.AreEqual(pExpected, LBad, 'marked lines in ' + pUnit);
  Assert.AreEqual('', LWrong, pRule);
end;

procedure TDLV200Rulesec1Test.ExposureNamesCwe(const pMarker, pCwe: string);
begin
  var LLines: TArray<string>:= TFile.ReadAllLines(FFx.P('fx\uSecCred.pas'));
  var LSeen: Boolean:= False;
  for var F: TTwinFind in FAll do
    if (F.Rule = RULE_EXPOSURE) and LLines[F.Line - 1].Contains('{ ' + pMarker + ' }') then
    begin
      LSeen:= True;
      Assert.AreEqual('warning', F.Severity, 'severity');
      Assert.IsTrue(F.Msg.Contains(pCwe), F.Msg);
    end;
  Assert.IsTrue(LSeen, 'no finding on ' + pMarker);
end;

procedure TDLV200Rulesec1Test.MessageHidesTheValue;
begin
  var LSeen: Integer:= 0;
  for var F: TTwinFind in FAll do
    if F.Rule = RULE_URL then
    begin
      Inc(LSeen);
      Assert.IsFalse(F.Msg.Contains('Zq81x') or F.Msg.Contains('c3ZjOlpxODF4'), 'the message repeats the credential');
    end;
  Assert.IsTrue(LSeen > 0, 'no finding to check');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV200Rulesec1Test);

end.
