unit DLT.V314codepage.Writers;

/// <summary>Stage 2 of the code page design: whatever writes a source writes it in the page its project declares, byte for byte outside the
/// changed place, and refuses with the line what that page cannot hold.</summary>
/// <remarks>The texts are made of numbers: no letter outside ASCII stands in this unit. Every write is judged by the bytes, on a PC with another
/// page. Category v314codepage.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DRagLint.Refactor.TextEdit;

type
  /// <summary>One unit in a declared page.</summary>
  [TestFixture]
  [Category('v314codepage')]
  TDLTV314WritersTest = class
  strict private
    FWork: string;
    FPath: string;
    procedure Declare(pPage: Integer);
    procedure Store(const pLetters: string; pPage: Integer);
    function Bytes: string;
    function Edit(const pText: string): TTextEdit;
    function Refusal(const pEdit: TTextEdit): string;
  public
    /// <summary>A folder; the machine page is 1252.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes it and the injected pages.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A repair of one word: every other byte is the old one, on a PC with the page 1252, 1251 or 932.</summary>
    /// <param name="pLetters">Unicode numbers of the text in the unit.</param>
    /// <param name="pPage">Its page.</param>
    /// <param name="pMachine">The page of the PC.</param>
    [Test]
    [TestCase('Russian', '041F 043B 0430 0442,1251,1252')]
    [TestCase('RussianOnARussianPc', '041F 043B 0430 0442,1251,1251')]
    [TestCase('RussianDos', '041F 043B 0430 0442,866,1252')]
    [TestCase('Polish', '0141 00F3 0064 017A,1250,1252')]
    [TestCase('PolishOnAJapanesePc', '0141 00F3 0064 017A,1250,932')]
    [TestCase('Japanese', '65E5 672C 8A9E,932,1252')]
    [TestCase('German', '00FC 00DF 20AC,1252,1251')]
    procedure ARepairKeepsTheBytes(const pLetters: string; pPage, pMachine: Integer);
    /// <summary>New text with letters of the page is written as bytes of the page, into a unit in ASCII too.</summary>
    /// <param name="pLetters">Unicode numbers of the new text.</param>
    /// <param name="pPage">The declared page.</param>
    /// <param name="pOld">Unicode numbers of the text before; '' = the unit is ASCII.</param>
    [Test]
    [TestCase('Russian', '041F 0440,1251,041F 043B')]
    [TestCase('RussianIntoAscii', '041F 0440,1251,')]
    [TestCase('Polish', '0141 017A,1250,00F3')]
    [TestCase('Japanese', '65E5,932,672C')]
    procedure NewLettersAreWrittenInThePage(const pLetters: string; pPage: Integer; const pOld: string);
    /// <summary>A letter that the page does not have is refused with its line and the page; the file keeps its bytes.</summary>
    [Test] procedure ALetterThatIsNotInThePage;
    /// <summary>Nobody declared the page and the bytes look like 1251: a change in ASCII is written, a new letter is refused with the command
    /// that names the page.</summary>
    [Test] procedure UndeclaredAndDoubtful;
    /// <summary>A byte that is none of the page is named with its line; nothing is written.</summary>
    [Test] procedure AByteThatIsNoneOfThePage;
    /// <summary>The cycle fixes and the documenter write in the page too.</summary>
    [Test] procedure TheOtherWriters;
    /// <summary>The check of a file that another program wrote: spaces may change, letters may not, UTF-8 for the same letters is fine.</summary>
    [Test] procedure ALetterThatAnotherProgramChanged;
    /// <summary>The text of an editor: UTF-8 from RAD Studio, bytes of the PC from Delphi 7. It is the saved one when the IDE read the file in the
    /// page of the PC or of the project, or by its mark; and it goes to another program as UTF-8 with a mark.</summary>
    [Test] procedure TheTextOfAnEditor;
    /// <summary>An index made anew with another page is noticed: the text of its rule is not the one this process answers by.</summary>
    [Test] procedure TheRuleOfAnIndex;
    /// <summary>A text that depends on the PC is reported, unless the project gives the compiler the page; the setting of drag-lint does not.</summary>
    [Test] procedure ATextThatDependsOnThePc;
  end;

implementation

uses
  System.IOUtils,
  DRagLint.Core.Encoding,
  DRagLint.Core.SourcePages,
  DRagLint.Report.CyclePlan,
  DRagLint.V300.CodePageText,
  DLT.WorkDir;

const
  AREA = 'v314codepage';
  EOL = #13#10;
  CYRILLIC = 1251;
  WESTERN = 1252;
  { line 5 is the one the tests change }
  UNIT_TEXT = 'unit U;' + EOL + 'interface' + EOL + 'const' + EOL + '  C = ''%s'';' + EOL + 'procedure P; // %0:s' + EOL + 'implementation' + EOL +
    'end.' + EOL;
  CHANGED_LINE = 5;

{ Letters from their numbers. }
function Letters(const pNumbers: string): string;
begin
  Result:= '';
  for var Number: string in pNumbers.Split([' ']) do
    if Number <> '' then Result:= Result + Char(StrToInt('$' + Number));
end;

{ One letter for a byte, whatever the page of this PC. }
function Raw(const pBytes: TBytes): string;
begin
  Result:= '';
  for var One: Byte in pBytes do Result:= Result + Char(One);
end;

function RawIn(const pText: string; pPage: Integer): string;
begin
  Result:= Raw(TSourcePage.Shared(pPage).GetBytes(pText));
end;

procedure TDLTV314WritersTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  FPath:= TPath.Combine(FWork, 'U.pas');
  TSourcePage.SetMachinePage(WESTERN);
end;

procedure TDLTV314WritersTest.TearDown;
begin
  TSourcePages.EndRun;
  TSourcePage.SetMachinePage(0);
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV314WritersTest.Declare(pPage: Integer);
begin
  var Rule: TPageRule:= Default(TPageRule);
  Rule.Root  := FWork;
  Rule.Page  := pPage;
  Rule.Origin:= if pPage = 0 then spoDefault else spoSetting;
  TSourcePages.BeginRun(Rule);
end;

procedure TDLTV314WritersTest.Store(const pLetters: string; pPage: Integer);
begin
  TFile.WriteAllBytes(FPath, TSourcePage.Shared(pPage).GetBytes(Format(UNIT_TEXT, [Letters(pLetters)])));
end;

function TDLTV314WritersTest.Bytes: string;
begin
  Result:= Raw(TFile.ReadAllBytes(FPath));
end;

{ Another word for the name of the procedure. }
function TDLTV314WritersTest.Edit(const pText: string): TTextEdit;
const
  AT_NAME = 11;
begin
  Result:= Default(TTextEdit);
  Result.FilePath  := FPath;
  Result.Kind      := tekReplaceInLine;
  Result.Line      := CHANGED_LINE;
  Result.Col       := AT_NAME;
  Result.EndCol    := AT_NAME + 1;
  Result.Text      := pText;
  Result.OwnWords  := pText;
  Result.ExpectText:= 'P';
end;

{ What the writer says; '' = written. }
function TDLTV314WritersTest.Refusal(const pEdit: TTextEdit): string;
begin
  Result:= '';
  try
    TTextEditApplier.Apply([pEdit], False);
  except
    on E: ETextNotWritten do Result:= E.Message;
  end;
end;

procedure TDLTV314WritersTest.ARepairKeepsTheBytes(const pLetters: string; pPage, pMachine: Integer);
begin
  TSourcePage.SetMachinePage(pMachine);
  Declare(pPage);
  Store(pLetters, pPage);
  var Before: string:= Bytes;
  Assert.Contains(Before, RawIn(Letters(pLetters), pPage));
  Assert.AreEqual('', Refusal(Edit('Pay')));
  Assert.AreEqual(Before.Replace('procedure P;', 'procedure Pay;'), Bytes);
end;

procedure TDLTV314WritersTest.NewLettersAreWrittenInThePage(const pLetters: string; pPage: Integer; const pOld: string);
begin
  Declare(pPage);
  Store(pOld, pPage);
  var Before: string:= Bytes;
  Assert.AreEqual('', Refusal(Edit('P{' + Letters(pLetters) + '}')));
  Assert.AreEqual(Before.Replace('procedure P;', 'procedure P{' + RawIn(Letters(pLetters), pPage) + '};'), Bytes);
end;

procedure TDLTV314WritersTest.ALetterThatIsNotInThePage;
begin
  Declare(CYRILLIC);
  Store('041F', CYRILLIC);
  var Before: string:= Bytes;
  var Said: string:= Refusal(Edit('P{' + Letters('65E5') + '}'));
  Assert.Contains(Said, 'U+65E5');
  Assert.Contains(Said, 'line 5');
  Assert.Contains(Said, '1251');
  Assert.Contains(Said, 'U.pas');
  Assert.AreEqual(Before, Bytes);
end;

procedure TDLTV314WritersTest.UndeclaredAndDoubtful;
const
  PAYMENT = '041F 043B 0430 0442 0435 0436 043D 043E 0435';
begin
  Declare(0);
  Store(PAYMENT, CYRILLIC);
  var Before: string:= Bytes;
  Assert.Contains(Refusal(Edit('P{' + #$00E9 + '}')), 'settings set source.codePage 1251');
  Assert.AreEqual(Before, Bytes);
  Assert.AreEqual('', Refusal(Edit('Pay')));
  Assert.AreEqual(Before.Replace('procedure P;', 'procedure Pay;'), Bytes);
end;

procedure TDLTV314WritersTest.AByteThatIsNoneOfThePage;
const
  JAPANESE = 932;
  { the first byte of a pair before the closing quote }
  BROKEN = 'unit U;' + EOL + 'interface' + EOL + 'const' + EOL + '  C = ''%s'';' + EOL + 'procedure P;' + EOL + 'implementation' + EOL + 'end.' + EOL;
begin
  Declare(JAPANESE);
  var Content: TBytes:= TEncoding.ASCII.GetBytes(Format(BROKEN, ['?']));
  Content[Pos('?', Format(BROKEN, ['?'])) - 1]:= $81;
  TFile.WriteAllBytes(FPath, Content);
  var Before: string:= Bytes;
  var Said: string:= Refusal(Edit('Pay'));
  Assert.Contains(Said, 'line 4');
  Assert.Contains(Said, '$81');
  Assert.Contains(Said, '932');
  Assert.AreEqual(Before, Bytes);
end;

procedure TDLTV314WritersTest.TheOtherWriters;
begin
  Declare(CYRILLIC);
  Store('041F 043B', CYRILLIC);
  var Page: TEncoding;
  var Text: string:= DecodeSource(TFile.ReadAllBytes(FPath), Page, FPath);
  Assert.Contains(Text, Letters('041F 043B'), 'the cycle fixes read it');
  Assert.AreEqual(RawIn(Text + '// ' + Letters('0436'), CYRILLIC), Raw(EncodeSource(Text + '// ' + Letters('0436'), Page, FPath)), 'the cycle fixes');
  var Shown: string;
  var FileFormat: TTextFileFormat:= TTextFileFormat.ReadFile(FPath, Shown);
  Assert.AreEqual(Text, Shown);
  Assert.AreEqual(RawIn(Text + '// ' + Letters('0436'), CYRILLIC), Raw(FileFormat.Encode(Text + '// ' + Letters('0436'), FPath)), 'the documenter');
end;

procedure TDLTV314WritersTest.ALetterThatAnotherProgramChanged;

  function Changed(const pNew: string; pPage: Integer): string;
  begin
    var Old: TBytes:= TSourcePage.Shared(CYRILLIC).GetBytes('a'#10'//' + Letters('041F 043B'));
    Result:= TSourceWrite.LettersChanged(Old, TSourcePage.Shared(pPage).GetBytes(pNew), FPath);
  end;

begin
  Declare(CYRILLIC);
  Assert.AreEqual('', Changed('a'#10#10'  // ' + Letters('041F 043B'), CYRILLIC));
  Assert.AreEqual('', Changed('a'#10'//' + Letters('041F 043B'), TEncoding.UTF8.CodePage));
  Assert.Contains(Changed('a'#10#10'//' + Letters('041F 0436'), CYRILLIC), 'line 3');
  Assert.Contains(Changed('a'#10'//' + Letters('041F'), CYRILLIC), 'letters outside ASCII were changed');
end;

procedure TDLTV314WritersTest.TheTextOfAnEditor;
begin
  var Text: string:= 'C = ''' + Letters('041F 043B') + ''';';
  Assert.AreEqual(Text, TSourcePage.EditorText(TEncoding.UTF8.GetBytes(Text)));
  Assert.AreEqual('a' + #$00E9, TSourcePage.EditorText([Ord('a'), $E9]));
  Declare(CYRILLIC);
  var Disk: TBytes:= TSourcePage.Shared(CYRILLIC).GetBytes(Text);
  Assert.IsTrue(TSourcePage.IsSaved(Text, Disk, FPath), 'read in the page of the project');
  Assert.IsTrue(TSourcePage.IsSaved(TSourcePage.Shared(WESTERN).GetString(Disk), Disk, FPath), 'read in the page of the PC');
  Assert.IsTrue(TSourcePage.IsSaved(Text, TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(Text), FPath), 'with a mark');
  Assert.IsFalse(TSourcePage.IsSaved(Text + ' ', Disk, FPath));
  Assert.AreEqual('abc', Raw(TSourcePage.ForAnotherProgram('abc')));
  Assert.AreEqual(Text, TSourceFile.DecodeText(TSourcePage.ForAnotherProgram(Text), FPath));
end;

procedure TDLTV314WritersTest.ATextThatDependsOnThePc;
begin
  Store('041F 043B', CYRILLIC);
  var Source: TBytes:= TFile.ReadAllBytes(FPath);
  Assert.AreEqual<Integer>(1, Length(CodePageLiterals(FPath, Source)), 'nothing declared');
  Declare(CYRILLIC);
  Assert.AreEqual<Integer>(1, Length(CodePageLiterals(FPath, Source)), 'the compiler does not know the setting');
  var Rule: TPageRule:= Default(TPageRule);
  Rule.Root  := FWork;
  Rule.Page  := CYRILLIC;
  Rule.Origin:= spoProject;
  TSourcePages.EndRun;
  TSourcePages.BeginRun(Rule);
  Assert.AreEqual<Integer>(0, Length(CodePageLiterals(FPath, Source)), 'the project says it to the compiler');
end;

procedure TDLTV314WritersTest.TheRuleOfAnIndex;
begin
  var Rule: TPageRule:= Default(TPageRule);
  Rule.Root    := FWork;
  Rule.Page    := CYRILLIC;
  Rule.Origin  := spoProject;
  Rule.OldForms:= True;
  var Index: string:= TPath.Combine(FWork, 'App.sqlite');
  Assert.AreEqual('', TSourcePages.RuleTextOf(Index));
  TSourcePages.SetIndex(Index, Rule, nil);
  try
    Assert.AreEqual(Rule.AsText, TSourcePages.RuleTextOf(Index));
    var Read: TPageRule:= TPageRule.OfText(Rule.AsText);
    Assert.AreEqual(Rule.AsText, Read.AsText);
    Assert.IsTrue(Read.OldForms);
    Rule.OldForms:= False;
    Assert.DoesNotContain(Rule.AsText, 'oldForms', 'the text of 2.13 for all others: no index is read anew');
  finally
    TSourcePages.SetIndex(Index, Default(TPageRule), nil);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV314WritersTest);

end.