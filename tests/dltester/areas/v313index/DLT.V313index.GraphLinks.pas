unit DLT.V313index.GraphLinks;

/// <summary>graph draws an arrow between two units only when the one can mean the other.</summary>
/// <remarks>Before 2.13 every equal name of two units gave an arrow "inferred 0.25", and a form an arrow to itself. Category v313index.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V313index.CommonUQ;

type
  /// <summary>uReport uses uOrders and calls Load; uOther has a Load too and nobody uses it; uGone is no file; uForm has a form.</summary>
  [TestFixture]
  [Category('v313index')]
  TGraphLinksTest = class(TIndexUQTest)
  strict private
    function Links(const pFormat: string): string;
  public
    /// <summary>Writes and indexes the units.</summary>
    [Setup] procedure Setup; override;
    /// <summary>The unit that is not used gets no arrow; the used one keeps its certain one (control).</summary>
    [Test] procedure UnusedUnit_NoArrow;
    /// <summary>A form and its unit are one node without an arrow to itself.</summary>
    [Test] procedure Form_NoSelfArrow;
    /// <summary>Two forms with a handler of the same name and no uses between their units: no arrow (demo OrderDesk).
    /// Control: the unit of a form has an open uses entry, so the handler name in the form file keeps its arrow.</summary>
    [Test] procedure SameHandlerName_NoArrow;
    /// <summary>Control: a uses entry without a file may be the unit of that last name, so the arrow by name stays.</summary>
    [Test] procedure OpenUsesEntry_KeepsTheArrow;
    /// <summary>The drawing follows the same rule.</summary>
    [Test] procedure Dot_SameRule;
  end;

  /// <summary>lint says which settings file it took, and that it stands above the project.</summary>
  [TestFixture]
  [Category('v313index')]
  TSettingsFileTest = class(TIndexUQTest)
  strict private
    function Said(const pArgs: TArray<string>): string;
  public
    /// <summary>A project in a sub-folder; the settings file is one folder up.</summary>
    [Setup] procedure Setup; override;
    /// <summary>lint and lint-all name the file and where it stands.</summary>
    /// <param name="pVerb">lint of one file, or lint-all.</param>
    [Test]
    [TestCase('Lint', 'lint')]
    [TestCase('LintAll', 'lint-all')]
    procedure Inherited_IsNamed(const pVerb: string);
    /// <summary>A file beside the project: named, not called one of a folder above.</summary>
    /// <param name="pVerb">lint of one file, or lint-all.</param>
    [Test]
    [TestCase('Lint', 'lint')]
    [TestCase('LintAll', 'lint-all')]
    procedure Own_IsNamed(const pVerb: string);
    /// <summary>--quiet and --json leave the line of lint out.</summary>
    [Test] procedure Quiet_NoLine;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.SysUtils,
  DLT.Engine;

const
  ABOVE = 'of a folder above the project';
  SETTINGS_FILE = 'drag-lint-lint.json';
  OWN_INDEX = 'src\_D-RAG\App.sqlite';

procedure TGraphLinksTest.Setup;
const
  WITH_LOAD = 'unit %s;|interface|procedure Load;|implementation|procedure Load; begin end;|end.';
begin
  inherited Setup;
  Write('src\uOrders.pas', Format(WITH_LOAD, ['uOrders']));
  Write('src\uOther.pas', Format(WITH_LOAD, ['uOther']));
  Write('src\uReport.pas', 'unit uReport;|interface|uses uOrders;|procedure Print;|implementation|procedure Print; begin Load; end;|end.');
  Write('src\A.Far.pas', 'unit A.Far;|interface|procedure FarAway;|implementation|procedure FarAway; begin end;|end.');
  Write('src\B.Far.pas', 'unit B.Far;|interface|implementation|end.');
  Write('src\uOpen.pas', 'unit uOpen;|interface|uses Far;|procedure Go;|implementation|procedure Go; begin FarAway; end;|end.');
  Write('src\uForm.pas', 'unit uForm;|interface|uses Vcl.Forms;|type|  TMain = class(TForm)|    procedure MainShow(Sender: TObject);|  end;|var Main: TMain;|' +
    'implementation|{$R *.dfm}|procedure TMain.MainShow(Sender: TObject); begin end;|end.');
  Write('src\uForm.dfm', 'object Main: TMain|  OnShow = MainShow|end');
  Write('src\uTwin.pas', 'unit uTwin;|interface|uses Vcl.Forms, Far;|type|  TTwin = class(TForm)|    procedure MainShow(Sender: TObject);|  end;|var Twin: TTwin;|' +
    'implementation|{$R *.dfm}|procedure TTwin.MainShow(Sender: TObject); begin end;|end.');
  Write('src\uTwin.dfm', 'object Twin: TTwin|  OnShow = MainShow|  OnHide = FarAway|end');
  Index;
end;

{ from>to:provenance of every edge, joined by a comma }
function TGraphLinksTest.Links(const pFormat: string): string;
begin
  var Answer: TDLRunResult:= Run(['graph', '--db', Path('idx.sqlite'), '--format', pFormat]);
  Assert.AreEqual(0, Answer.ExitCode, Answer.StdOut + Answer.StdErr);
  if pFormat <> 'json' then Exit(Answer.StdOut);
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Answer.StdOut);
  try
    var Found: TArray<string>:= nil;
    for var Edge: TJSONValue in Root.GetValue<TJSONArray>('edges') do
      Found:= Found + [Format('%s>%s:%s', [Edge.GetValue<string>('from'), Edge.GetValue<string>('to'), Edge.GetValue<string>('provenance')])];
    Result:= string.Join(',', Found);
  finally
    Root.Free;
  end;
end;

procedure TGraphLinksTest.UnusedUnit_NoArrow;
begin
  var Said: string:= Links('json');
  Assert.IsFalse(Said.Contains('>uOther'), Said);
  Assert.IsFalse(Said.Contains('uOther>'), Said);
  Assert.Contains(Said, 'uReport>uOrders:EXTRACTED');
end;

procedure TGraphLinksTest.Form_NoSelfArrow;
begin
  var Said: string:= Links('json');
  Assert.IsFalse(Said.Contains('uForm>uForm'), Said);
end;

procedure TGraphLinksTest.SameHandlerName_NoArrow;
begin
  var Said: string:= Links('json');
  Assert.IsFalse(Said.Contains('uForm>uTwin'), Said);
  Assert.IsFalse(Said.Contains('uTwin>uForm'), Said);
  Assert.Contains(Said, 'uTwin>A.Far:INFERRED');
end;

procedure TGraphLinksTest.OpenUsesEntry_KeepsTheArrow;
begin
  Assert.Contains(Links('json'), 'uOpen>A.Far:INFERRED');
end;

procedure TGraphLinksTest.Dot_SameRule;
begin
  var Said: string:= Links('dot');
  Assert.IsFalse(Said.Contains('uOther'), Said);
  Assert.Contains(Said, 'uOrders');
end;

procedure TSettingsFileTest.Setup;
begin
  inherited Setup;
  Write(SETTINGS_FILE, '{"disabled": ["empty-method"]}');
  Write('src\uOne.pas', 'unit uOne;|interface|implementation|end.');
  Write('src\App.dpr', 'program App;|uses uOne in ''uOne.pas'';|begin|end.');
  Index('App.dpr');
  TDirectory.CreateDirectory(ExtractFilePath(Path(OWN_INDEX)));
  TFile.Copy(Path('idx.sqlite'), Path(OWN_INDEX));
end;

function TSettingsFileTest.Said(const pArgs: TArray<string>): string;
begin
  var Args: TArray<string>:= pArgs;
  if pArgs[0] = 'lint' then Args:= Args + [Path('src\uOne.pas')];
  Args:= Args + ['--db', Path(OWN_INDEX), '--library-db', 'none'];
  var Answer: TDLRunResult:= Run(Args);
  Result:= Answer.StdErr + Answer.StdOut;
end;

procedure TSettingsFileTest.Inherited_IsNamed(const pVerb: string);
begin
  var Text: string:= Said([pVerb]);
  Assert.Contains(Text, Format('%s: settings: %s (%s', [pVerb, Path(SETTINGS_FILE), ABOVE]));
  Assert.AreEqual(Text.IndexOf('settings: '), Text.LastIndexOf('settings: '), 'said once');
end;

procedure TSettingsFileTest.Own_IsNamed(const pVerb: string);
begin
  Write('src\' + SETTINGS_FILE, '{}');
  var Text: string:= Said([pVerb]);
  Assert.Contains(Text, Format('%s: settings: %s', [pVerb, Path('src\' + SETTINGS_FILE)]));
  Assert.IsFalse(Text.Contains(ABOVE), Text);
end;

procedure TSettingsFileTest.Quiet_NoLine;
begin
  Assert.IsFalse(Said(['lint', '--quiet']).Contains('settings:'));
  Assert.IsFalse(Said(['lint', '--json']).Contains('settings:'));
end;

initialization
  TDUnitX.RegisterTestFixture(TGraphLinksTest);
  TDUnitX.RegisterTestFixture(TSettingsFileTest);

end.
