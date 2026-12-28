unit DLT.V290w43.FormFiles;

/// <summary>2.9.0: no command and no quick fix writes a review marker into a form file, because a comment there breaks the form.</summary>
/// <remarks>New tests, not twins of a PowerShell runner. Category v290w43.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Asks for a review marker on a line of a form file and reads the file afterwards.</summary>
  [TestFixture]
  [Category('v290w43')]
  TDLTV290W43FormFilesTest = class
  strict private
    FWork: string;
    function PutForm(const pName, pTail: string): string;
    procedure CheckRefused(const pName: string; const pVerb: TArray<string>);
    function ReviewActions(const pName: string): Integer;
  public
    /// <summary>Makes the work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>`allow` on a form file ends with 2, names the unit and changes nothing.</summary>
    /// <param name="pName">Name of the form file.</param>
    [Test]
    [TestCase('Vcl', 'Fm.dfm')]
    [TestCase('Capitals', 'FM.DFM')]
    [TestCase('FireMonkey', 'Fm.fmx')]
    [TestCase('MixedCase', 'Fm.Fmx')]
    [TestCase('Kylix', 'Fm.xfm')]
    procedure Allow(const pName: string);
    /// <summary>The preview of `allow` is refused as well: it would show a line that must not be written.</summary>
    [Test] procedure AllowPreview;
    /// <summary>`rules disable --scope line` on a form file ends with 2, names the unit and changes nothing.</summary>
    /// <param name="pName">Name of the form file.</param>
    [Test]
    [TestCase('Vcl', 'Fm.dfm')]
    [TestCase('Capitals', 'FM.DFM')]
    [TestCase('FireMonkey', 'Fm.fmx')]
    [TestCase('Kylix', 'Fm.XFM')]
    procedure DisableLine(const pName: string);
    /// <summary>`rules enable --scope line` still takes a marker out of a form file: that repairs a form an older version wrote to.</summary>
    [Test] procedure EnableRepairs;
    /// <summary>The editor offers "Mark as reviewed" for a unit, never for a form file.</summary>
    [Test] procedure QuickFix;
    /// <summary>A unit is marked by both commands as before.</summary>
    [Test] procedure UnitIsStillMarked;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.WorkDir,
  DRagLint.LSP.Completion;

const
  AREA      = 'v290w43';
  RULE      = 'dfm-duplicate-tab-order';
  MARK_LINE = '4';
  FORM_TEXT = 'object Fm1: TFm1~  object EditB: TEdit~    Left = 8~    TabOrder = 0%s~    Text = ''b''~  end~end~';
  UNIT_TEXT = 'unit Fm;~interface~implementation~var A: Integer = 1;~end.~';
  MARKER    = '  // dl:ok dfm-duplicate-tab-order@255a';
  EXIT_REFUSED = 2;

procedure TDLTV290W43FormFilesTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
end;

procedure TDLTV290W43FormFilesTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ Writes the form with pTail behind its TabOrder line; returns the path. }
function TDLTV290W43FormFilesTest.PutForm(const pName, pTail: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
  TFile.WriteAllText(Result, Format(FORM_TEXT, [pTail]).Replace('~', #13#10), TEncoding.ASCII);
end;

procedure TDLTV290W43FormFilesTest.CheckRefused(const pName: string; const pVerb: TArray<string>);
begin
  var Before: string:= TFile.ReadAllText(TPath.Combine(FWork, pName));
  var Ran: TDLRunResult:= TDLEngine.Run(pVerb, FWork);
  Assert.AreEqual(Before, TFile.ReadAllText(TPath.Combine(FWork, pName)), 'the form file was changed');
  Assert.AreEqual(EXIT_REFUSED, Ran.ExitCode, Ran.StdOut);
  Assert.Contains(Ran.StdOut, TPath.Combine(FWork, ChangeFileExt(pName, '.pas')), 'the message names the unit');
end;

procedure TDLTV290W43FormFilesTest.Allow(const pName: string);
begin
  CheckRefused(pName, ['allow', PutForm(pName, ''), '--fix-line', MARK_LINE, '--fix-rule', RULE, '--apply']);
end;

procedure TDLTV290W43FormFilesTest.AllowPreview;
begin
  CheckRefused('Fm.dfm', ['allow', PutForm('Fm.dfm', ''), '--fix-line', MARK_LINE, '--fix-rule', RULE]);
end;

procedure TDLTV290W43FormFilesTest.DisableLine(const pName: string);
begin
  CheckRefused(pName, ['rules', 'disable', '--rule', RULE, '--scope', 'line', '--in', PutForm(pName, ''), '--line', MARK_LINE, '--reason', 'seen']);
end;

procedure TDLTV290W43FormFilesTest.EnableRepairs;
begin
  var Path: string:= PutForm('Fm.dfm', '');
  var Clean: string:= TFile.ReadAllText(Path);
  PutForm('Fm.dfm', MARKER);
  var Ran: TDLRunResult:= TDLEngine.Run(['rules', 'enable', '--rule', RULE, '--scope', 'line', '--in', Path, '--line', MARK_LINE], FWork);
  Assert.AreEqual(0, Ran.ExitCode, Ran.StdOut);
  Assert.AreEqual(Clean, TFile.ReadAllText(Path));
end;

{ Number of "Mark as reviewed" actions offered for line 4 of the file. }
function TDLTV290W43FormFilesTest.ReviewActions(const pName: string): Integer;
begin
  Result:= 0;
  var Diagnostics: TJSONArray:= TJSONObject.ParseJSONValue('[{"range":{"start":{"line":3,"character":0},"end":{"line":3,"character":5}},' +
    '"code":"' + RULE + '","source":"drag-lint","message":"seen"}]') as TJSONArray;
  try
    var Actions: TJSONArray:= TLspCompletion.BuildCodeActions(TPath.Combine(FWork, pName), 1, 0, 9, 0, Diagnostics);
    try
      Assert.IsTrue(Actions.Count >= 2, 'disabling the rule in the unit and in the project is always offered');
      for var Item: TJSONValue in Actions do
        if Item.GetValue<string>('title').StartsWith('Mark as reviewed') then Inc(Result);
    finally
      Actions.Free;
    end;
  finally
    Diagnostics.Free;
  end;
end;

procedure TDLTV290W43FormFilesTest.QuickFix;
begin
  TFile.WriteAllText(TPath.Combine(FWork, 'Fm.pas'), UNIT_TEXT.Replace('~', #13#10), TEncoding.ASCII);
  PutForm('Fm.dfm', '');
  PutForm('Fm.FMX', '');
  Assert.AreEqual(1, ReviewActions('Fm.pas'), 'the unit');
  Assert.AreEqual(0, ReviewActions('Fm.dfm'), 'a VCL form');
  Assert.AreEqual(0, ReviewActions('Fm.FMX'), 'a FireMonkey form');
end;

procedure TDLTV290W43FormFilesTest.UnitIsStillMarked;
const
  UNIT_RULE = 'magic-literal'; { a rule that has a finding in the unit }
begin
  var Path: string:= TPath.Combine(FWork, 'Fm.pas');
  for var Verb: TArray<string> in [
    TArray<string>.Create('allow', Path, '--fix-line', MARK_LINE, '--fix-rule', UNIT_RULE, '--apply'),
    TArray<string>.Create('rules', 'disable', '--rule', UNIT_RULE, '--scope', 'line', '--in', Path, '--line', MARK_LINE, '--reason', 'seen')] do
  begin
    TFile.WriteAllText(Path, UNIT_TEXT.Replace('var A: Integer = 1;', 'procedure P; begin Sleep(4711); end;').Replace('~', #13#10), TEncoding.ASCII);
    var Ran: TDLRunResult:= TDLEngine.Run(Verb, FWork);
    Assert.AreEqual(0, Ran.ExitCode, Ran.StdOut);
    Assert.Contains(TFile.ReadAllText(Path), 'dl:ok ' + UNIT_RULE);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290W43FormFilesTest);

end.
