unit DLT.V319trans.Suspects;

/// <summary>2.19 TRANS319: a password under a name that says nothing stands in the table as it is. export-texts lists such texts at the end of
/// its answer, with the place and without the password.</summary>
/// <remarks>Spec: docs\wiki\export-texts.md. Category v319trans. Every test works on a private project made here.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.Engine;

type
  /// <summary>The end of the answer of export-texts.</summary>
  [TestFixture]
  [Category('v319trans')]
  TDLV319SuspectsTest = class
  strict private
    FWork: string;
    function P(const pName: string): string;
    function Export(const pWords: TArray<string>; const pMore: TArray<string> = nil): TDLRunResult;
  public
    /// <summary>A new folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>What can be a password is listed with its file and line.</summary>
    [Test]
    [TestCase('Default', 'masterkey')]
    [TestCase('WordAndNumber', 'sommer2024')]
    [TestCase('Mixed', 'Jjd8fhHS8df')]
    [TestCase('Replaced', 's3cret')]
    [TestCase('Signs', 'blue!sky7')]
    procedure Listed(const pWord: string);
    /// <summary>Names, versions and words that only have a digit are not listed.</summary>
    [Test]
    [TestCase('Component', 'cxLabel24')]
    [TestCase('Type', 'Real48')]
    [TestCase('System', 'win2019')]
    [TestCase('OneDigit', 'Digit1')]
    [TestCase('Field', 'PART_NO22')]
    [TestCase('Word', 'Secret')]
    [TestCase('Exclamation', 'Welcome!')]
    [TestCase('Format', 'row%d#12x')]
    [TestCase('Hex', '0x12019B7F')]
    [TestCase('Sentence', 'Order sommer2024 was sent')]
    procedure NotListed(const pWord: string);
    /// <summary>Words that differ in their number only are a series: room101, room102.</summary>
    [Test] procedure Series;
    /// <summary>The list never holds the whole word, and is the end of the answer.</summary>
    [Test] procedure NeverInFull;
    /// <summary>The list says the place only: words with another beginning, length and shape give the same answer, letter for letter.</summary>
    /// <remarks>Decision of the owner, 1 January 2027: by place only, without the text, not masked.</remarks>
    [Test] procedure PlaceOnly;
    /// <summary>What is masked already, or left out of the table by --skip-marked, is not listed.</summary>
    [Test] procedure OnlyWhatTheTableShows;
  end;

implementation

uses
  System.IOUtils, System.SysUtils, DLT.WorkDir;

const
  HEAD_LINE = 'can be a password';

function TDLV319SuspectsTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLV319SuspectsTest.Setup;
begin
  FWork:= TDLWorkDir.New('v319susp');
end;

procedure TDLV319SuspectsTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ Each word is shown from line 7 on, one line each. }
function TDLV319SuspectsTest.Export(const pWords, pMore: TArray<string>): TDLRunResult;
var
  Args: TArray<string>;
begin
  TDLWorkDir.WriteAsciiCrlf(P('App.dpr'), 'program App;'#10'uses'#10'  uA in ''uA.pas'';'#10'begin'#10'end.'#10);
  var Body: string:= '  ShowMessage(''' + string.Join(''');'#10'  ShowMessage(''', pWords) + ''');'#10;
  TDLWorkDir.WriteAsciiCrlf(P('uA.pas'), 'unit uA;'#10'interface'#10'implementation'#10'const DB_PASSWORD = ''herbst2025'';'#10'procedure Go;'#10'begin'#10 + Body + 'end;'#10'end.'#10);
  Args:= ['export-texts', '--project', P('App.dpr'), '--output', P('texts.csv')];
  Result:= TDLEngine.Run(Args + pMore, FWork);
  Assert.AreEqual(0, Result.ExitCode, Result.StdErr);
end;

procedure TDLV319SuspectsTest.Listed(const pWord: string);
begin
  var Answer: TDLRunResult:= Export(['Order was sent', pWord]);
  Assert.Contains(Answer.StdErr, '1 text(s) of the table ' + HEAD_LINE);
  Assert.Contains(Answer.StdErr, '  uA.pas:8  it looks like a password'#13#10);
end;

procedure TDLV319SuspectsTest.NotListed(const pWord: string);
begin
  Assert.DoesNotContain(Export([pWord]).StdErr, HEAD_LINE);
  Assert.Contains(Export([pWord, 'masterkey']).StdErr, '1 text(s) of the table ' + HEAD_LINE, 'control: the other word is listed');
end;

procedure TDLV319SuspectsTest.Series;
begin
  Assert.DoesNotContain(Export(['room101', 'room102', 'Room 7']).StdErr, HEAD_LINE);
  Assert.Contains(Export(['room101', 'room101', 'Room 7']).StdErr, '2 text(s) of the table ' + HEAD_LINE, 'control: one number only');
end;

procedure TDLV319SuspectsTest.NeverInFull;
begin
  var Answer: TDLRunResult:= Export(['sommer2024', 'masterkey', 'Order was sent']);
  for var Word: string in ['sommer2024', 'masterkey', 'herbst2025'] do
    Assert.DoesNotContain(Answer.StdErr + Answer.StdOut, Word, True);
  Assert.Contains(TFile.ReadAllText(P('texts.csv')), 'sommer2024', 'control: the table has it');
  Assert.IsTrue(Answer.StdErr.IndexOf('for the user') < Answer.StdErr.IndexOf(HEAD_LINE), 'it is the end of the answer');
  Assert.Contains(Answer.StdErr, '<masked>', 'it says what to do');
end;

procedure TDLV319SuspectsTest.PlaceOnly;
const
  WORDS: array[0..4] of string = ('masterkey', 'sommer2024', 'Jjd8fhHS8df', 's3cret', 'blue!sky7');

  function ListOf(const pWord: string): string;
  begin
    var Answer: TDLRunResult:= Export(['Order was sent', pWord]);
    Assert.AreEqual('', Answer.StdOut.Trim, pWord);
    Assert.Contains(TFile.ReadAllText(P('texts.csv')), pWord, 'the row of the table is not masked');
    Result:= Answer.StdErr.Substring(Answer.StdErr.IndexOf(HEAD_LINE));
  end;

begin
  var First: string:= ListOf(WORDS[0]);
  Assert.Contains(First, 'uA.pas:8', 'control: it is listed');
  for var Word: string in WORDS do
    Assert.AreEqual(First, ListOf(Word), False, Word);
  Assert.DoesNotContain(First, 'characters');
end;

procedure TDLV319SuspectsTest.OnlyWhatTheTableShows;
begin
  Assert.DoesNotContain(Export(['Order was sent']).StdErr, HEAD_LINE, 'DB_PASSWORD is masked');
  TFile.AppendAllText(P('uA.pas'), '');
  var Source: string:= TFile.ReadAllText(P('uA.pas')).Replace('ShowMessage(''Order was sent'')', 'Ini.WriteString(''a'', ''b'', ''sommer2024'')');
  TFile.WriteAllText(P('uA.pas'), Source, TEncoding.ASCII);
  var Args: TArray<string>:= ['export-texts', '--project', P('App.dpr'), '--output', P('texts.csv')];
  Assert.Contains(TDLEngine.Run(Args, FWork).StdErr, HEAD_LINE, 'control: a marked text is in the table');
  Assert.DoesNotContain(TDLEngine.Run(Args + ['--skip-marked'], FWork).StdErr, HEAD_LINE);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV319SuspectsTest);
end.
