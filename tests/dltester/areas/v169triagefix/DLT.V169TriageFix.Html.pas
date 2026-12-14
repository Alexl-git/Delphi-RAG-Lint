unit DLT.V169TriageFix.Html;

/// <summary>1.69 TRIAGE-FIX D-10: every HTML page the engine writes carries a Content-Security-Policy meta whose
/// directives include `form-action 'none'` and `base-uri 'none'` (default-src does not cover either), and the
/// graph page still escapes its edge text and the inlined JSON.</summary>
/// <remarks>One 2-unit fixture indexed once (in-process engine, --library-db none). Category v169triagefix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>HTML export hardening tests.</summary>
  [TestFixture]
  [Category('v169triagefix')]
  TDLV169TriageFixHtmlTest = class
  strict private
    FWork: string;
    FDb: string;
  public
    /// <summary>Writes and indexes the fixture.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>graph --format html: a CSP meta with form-action and base-uri 'none'.</summary>
    [Test] procedure GraphHtmlCspHasFormActionAndBaseUri;
    /// <summary>graph --format html: the inlined JSON never holds a raw '&lt;' (no early script end).</summary>
    [Test] procedure GraphHtmlJsonHasNoRawLessThan;
    /// <summary>arch-diagram --output: a CSP meta with form-action and base-uri 'none'.</summary>
    [Test] procedure ArchDiagramHtmlCspHasFormActionAndBaseUri;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir;

const
  FORM_ACTION = 'form-action ''none''';
  BASE_URI = 'base-uri ''none''';
  CSP_NAME = 'Content-Security-Policy';

procedure TDLV169TriageFixHtmlTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v169-triagefix-html');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'hbase.pas'), '''
      unit hbase;

      interface

      procedure Leaf;

      implementation

      procedure Leaf;
      begin
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'hcaller.pas'), '''
      unit hcaller;

      interface

      procedure Run;

      implementation

      uses
        hbase;

      procedure Run;
      begin
        Leaf;
      end;

      end.
      ''');
  FDb:= TPath.Combine(FWork, 'h.sqlite');
  TDLEngine.Run(['index', Src, '--db', FDb, '--library-db', 'none', '--quiet'], FWork);
end;

procedure TDLV169TriageFixHtmlTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV169TriageFixHtmlTest.GraphHtmlCspHasFormActionAndBaseUri;
begin
  var R: TDLRunResult:= TDLEngine.Run(['graph', '--db', FDb, '--format', 'html'], FWork);
  Assert.AreEqual(0, R.ExitCode, 'exit code; stderr: ' + R.StdErr);
  Assert.IsTrue(R.StdOut.Contains(CSP_NAME), 'a CSP meta is present');
  Assert.IsTrue(R.StdOut.Contains(FORM_ACTION), 'form-action ''none''');
  Assert.IsTrue(R.StdOut.Contains(BASE_URI), 'base-uri ''none''');
end;

procedure TDLV169TriageFixHtmlTest.GraphHtmlJsonHasNoRawLessThan;
begin
  var R: TDLRunResult:= TDLEngine.Run(['graph', '--db', FDb, '--format', 'html'], FWork);
  Assert.AreEqual(0, R.ExitCode, 'exit code; stderr: ' + R.StdErr);
  var P: Integer:= R.StdOut.IndexOf('id="graph">');
  Assert.IsTrue(P > 0, 'the JSON island is present');
  var Json: string:= R.StdOut.Substring(P, R.StdOut.IndexOf('</script>', P) - P);
  Assert.IsFalse(Json.Contains('<'), 'no raw < inside the JSON island');
end;

procedure TDLV169TriageFixHtmlTest.ArchDiagramHtmlCspHasFormActionAndBaseUri;
begin
  var Page: string:= TPath.Combine(FWork, 'arch.html');
  var R: TDLRunResult:= TDLEngine.Run(['arch-diagram', '--db', FDb, '--output', Page], FWork);
  Assert.AreEqual(0, R.ExitCode, 'exit code; stderr: ' + R.StdErr + ' stdout: ' + R.StdOut);
  var H: string:= TFile.ReadAllText(Page);
  Assert.IsTrue(H.Contains(CSP_NAME), 'a CSP meta is present');
  Assert.IsTrue(H.Contains(FORM_ACTION), 'form-action ''none''');
  Assert.IsTrue(H.Contains(BASE_URI), 'base-uri ''none''');
  var P: Integer:= H.IndexOf('id="graph">');
  Assert.IsTrue(P > 0, 'the JSON island is present');
  Assert.IsFalse(H.Substring(P, H.IndexOf('</script>', P) - P).Contains('<'), 'no raw < inside the JSON island');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169TriageFixHtmlTest);

end.
