unit DLT.V314codepage.Forms;

/// <summary>Stage 3 of the code page design: a form file is read and written in the page of its project, as text and as a binary stream.</summary>
/// <remarks>The forms are made of numbers and written byte by byte. Category v314codepage.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DRagLint.Refactor.DfmValueEdit;

type
  /// <summary>A form with a Russian caption.</summary>
  [TestFixture]
  [Category('v314codepage')]
  TDLTV314FormsTest = class
  strict private
    FWork: string;
    FForm: string;
    procedure Declare(pPage: Integer; pOldForms: Boolean);
    function Change(const pBytes: TBytes; const pOld, pNew: string): string;
    function Refusal(const pBytes: TBytes; const pOld, pNew: string): string;
    function Hits(const pIndex: string): Integer;
    function Index(const pProject, pIndex: string): string;
  public
    /// <summary>A folder; the machine page is 1252.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes it and the injected pages.</summary>
    [TearDown] procedure TearDown;
    /// <summary>#207 is the letter of the byte in a project of Delphi 2007 or older, the character U+00CF in a newer one. A second reading changes
    /// nothing, and a value with a number above 255 is one of characters.</summary>
    [Test] procedure NumbersOfAnOldForm;
    /// <summary>A pair of Japanese as two numbers is one character; numbers that are no letters stay.</summary>
    [Test] procedure NumbersOfTwoBytes;
    /// <summary>The new caption is written as the old one stands there: bytes, numbers of bytes, numbers of characters.</summary>
    [Test] procedure TextForm_KeepsItsNotation;
    /// <summary>A letter the page does not have: refused in an old form with line and page; a newer form gets its number.</summary>
    [Test] procedure TextForm_ALetterThatIsNotInThePage;
    /// <summary>A binary form: the caption is read in the page, whatever the PC, and written back as bytes of the page; the rest is unchanged.</summary>
    [Test] procedure BinaryForm;
    /// <summary>The writer of whole forms (grids, fields): a new letter of an old form becomes the byte of the page. A letter below 256 that the page
    /// does not have is refused and never written as the number of another letter; the items that were there keep their numbers.</summary>
    [Test] procedure TheDocumentWriter;
    /// <summary>Without a declared page everything is written as before.</summary>
    [Test] procedure Undeclared_AsBefore;
    /// <summary>The index of an old project finds the caption in the text form and in the binary one once the .cfg names the page; only the two
    /// forms are parsed again.</summary>
    [Test] procedure TheIndexFindsTheCaption;
    /// <summary>A .dproj of Delphi 2009 or newer: the numbers are characters, nothing is parsed again for them.</summary>
    [Test] procedure TheIndexOfANewerProject;
    /// <summary>An index made by 2.13 that nobody touched for an hour: a binary form with letters has no page there although the project declares
    /// one. The next run judges it by its bytes and parses it again, only it.</summary>
    [Test] procedure AnIndexOf213_BinaryForm;
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  FireDAC.Comp.Client,
  DRagLint.Core.Encoding,
  DRagLint.Core.SourcePages,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.FieldRepo.GridWriteProps,
  DRagLint.Storage.FileMembership,
  DLT.Engine,
  DLT.WorkDir;

const
  AREA = 'v314codepage';
  EOL = #13#10;
  CYRILLIC = 1251;
  WESTERN = 1252;
  JAPANESE = 932;
  CAPTION_LINE = 2;
  { 'Plat' and 'Schet' in Russian, and the numbers of their bytes in 1251 }
  OLD_LETTERS = #$041F#$043B#$0430#$0442;
  NEW_LETTERS = #$0421#$0447#$0435#$0442;
  OLD_CODES = '#207#235#224#242';
  NEW_CODES = '#209#247#229#242';
  FORM_TEXT = 'object Form1: TForm1' + EOL + '  Caption = %s' + EOL + '  Hint = ''plain''' + EOL + 'end' + EOL;

function Raw(const pBytes: TBytes): string;
begin
  Result:= '';
  for var One: Byte in pBytes do Result:= Result + Char(One);
end;

function InPage(const pText: string; pPage: Integer = CYRILLIC): TBytes;
begin
  Result:= TSourcePage.Shared(pPage).GetBytes(pText);
end;

function FormWith(const pLiteral: string): TBytes;
begin
  Result:= InPage(Format(FORM_TEXT, [pLiteral]));
end;

{ A form as Delphi 7 saves it: a bare stream, the caption a short string of bytes. }
function BinaryForm(const pCaption: string): TBytes;

  function Short(const pText: string): TBytes;
  begin
    var Text: TBytes:= InPage(pText);
    Result:= [Byte(Length(Text))];
    Result:= Result + Text;
  end;

const
  STRING_KIND = 6; { vaString }
begin
  Result:= TEncoding.ASCII.GetBytes('TPF0') + Short('TForm1') + Short('Form1') + Short('Caption') + [Byte(STRING_KIND)] + Short(pCaption);
  Result:= Result + Short('Hint') + [Byte(STRING_KIND)] + Short('plain') + [Byte(0), Byte(0)];
end;

procedure TDLTV314FormsTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  FForm:= TPath.Combine(FWork, 'Main.dfm');
  TSourcePage.SetMachinePage(WESTERN);
end;

procedure TDLTV314FormsTest.TearDown;
begin
  TSourcePages.EndRun;
  TSourcePage.SetMachinePage(0);
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV314FormsTest.Declare(pPage: Integer; pOldForms: Boolean);
begin
  var Rule: TPageRule:= Default(TPageRule);
  Rule.Root    := FWork;
  Rule.Page    := pPage;
  Rule.Origin  := spoCfg;
  Rule.OldForms:= pOldForms;
  TSourcePages.BeginRun(Rule);
end;

{ The form with another caption, one letter a byte. }
function TDLTV314FormsTest.Change(const pBytes: TBytes; const pOld, pNew: string): string;
begin
  var Edit: TDfmValueEdit:= Default(TDfmValueEdit);
  Edit.Line    := CAPTION_LINE;
  Edit.Prop    := 'Caption';
  Edit.OldValue:= pOld;
  Edit.NewValue:= pNew;
  Result:= Raw(EditDfmValues(pBytes, [Edit], FForm));
end;

function TDLTV314FormsTest.Refusal(const pBytes: TBytes; const pOld, pNew: string): string;
begin
  Result:= '';
  try
    Change(pBytes, pOld, pNew);
  except
    on E: EDfmValueEdit do Result:= E.Message;
  end;
end;

procedure TDLTV314FormsTest.NumbersOfAnOldForm;
begin
  var Form: TBytes:= FormWith(OLD_CODES + ''' 1''');
  Declare(CYRILLIC, True);
  var Read: TBytes:= EnsureUtf8Bytes(Form, FForm);
  Assert.AreEqual(Format(FORM_TEXT, ['#01055#01083#01072#01090'' 1''']), Raw(Read));
  Assert.AreEqual(Raw(Read), Raw(EnsureUtf8Bytes(Read, FForm)), 'read twice');
  { the sign of a copyright is below 256 as a character too }
  Read:= EnsureUtf8Bytes(FormWith('#169#207'), FForm);
  Assert.AreEqual(Format(FORM_TEXT, ['#0169#01055']), Raw(Read));
  Assert.AreEqual(Raw(Read), Raw(EnsureUtf8Bytes(Read, FForm)));
  Assert.AreEqual(Raw(FormWith('#207#1055')), Raw(EnsureUtf8Bytes(FormWith('#207#1055'), FForm)), 'a wide string');
  Declare(CYRILLIC, False);
  Assert.AreEqual(Raw(Form), Raw(EnsureUtf8Bytes(Form, FForm)), 'Delphi 2009 and newer');
  Declare(0, True);
  Assert.AreEqual(Raw(Form), Raw(EnsureUtf8Bytes(Form, FForm)), 'nobody declared a page');
end;

procedure TDLTV314FormsTest.NumbersOfTwoBytes;
begin
  Declare(JAPANESE, True);
  Assert.AreEqual(Format(FORM_TEXT, ['#026085''A''']), Raw(EnsureUtf8Bytes(FormWith('#147#250''A'''), FForm)));
  Assert.AreEqual(Raw(FormWith('#129''A''#13')), Raw(EnsureUtf8Bytes(FormWith('#129''A''#13'), FForm)), 'half a pair');
end;

procedure TDLTV314FormsTest.TextForm_KeepsItsNotation;
begin
  Declare(CYRILLIC, True);
  Assert.AreEqual(Raw(FormWith(NEW_CODES)), Change(FormWith(OLD_CODES), OLD_LETTERS, NEW_LETTERS), 'numbers of bytes');
  Assert.AreEqual(Raw(FormWith(NEW_CODES)), Change(FormWith('''Pay'''), 'Pay', NEW_LETTERS), 'the first letter of an old form');
  Assert.AreEqual(Raw(FormWith('''' + NEW_LETTERS + '''''s''')), Change(FormWith('''' + OLD_LETTERS + ''''), OLD_LETTERS, NEW_LETTERS + '''s'), 'bytes');
  Declare(CYRILLIC, False);
  Assert.AreEqual(Raw(FormWith('''' + NEW_LETTERS + '''')), Change(FormWith('''' + OLD_LETTERS + ''''), OLD_LETTERS, NEW_LETTERS), 'bytes in a newer project');
  Assert.AreEqual(Raw(FormWith('#1057#1095#1077#1090')), Change(FormWith('#1055'), #$041F, NEW_LETTERS), 'numbers of characters');
  Assert.AreEqual(Raw(FormWith('''Pay''')), Change(FormWith('''' + OLD_LETTERS + ''''), OLD_LETTERS, 'Pay'));
end;

procedure TDLTV314FormsTest.TextForm_ALetterThatIsNotInThePage;
begin
  Declare(CYRILLIC, True);
  var Said: string:= Refusal(FormWith(OLD_CODES), OLD_LETTERS, #$65E5);
  Assert.Contains(Said, 'line 2');
  Assert.Contains(Said, '1251');
  Assert.Contains(Said, 'U+65E5');
  Declare(CYRILLIC, False);
  Assert.AreEqual(Raw(FormWith('#26085')), Change(FormWith('''' + OLD_LETTERS + ''''), OLD_LETTERS, #$65E5));
end;

procedure TDLTV314FormsTest.BinaryForm;
begin
  Declare(CYRILLIC, True);
  Assert.AreEqual(Raw(DLT.V314codepage.Forms.BinaryForm(NEW_LETTERS)), Change(DLT.V314codepage.Forms.BinaryForm(OLD_LETTERS), OLD_LETTERS, NEW_LETTERS));
  Assert.AreEqual(Raw(DLT.V314codepage.Forms.BinaryForm('Pay')), Change(DLT.V314codepage.Forms.BinaryForm(OLD_LETTERS), OLD_LETTERS, 'Pay'));
  TFile.WriteAllBytes(FForm, DLT.V314codepage.Forms.BinaryForm(OLD_LETTERS));
  Assert.Contains(ReadSourceFileText(FForm), '#01055#01083#01072#01090');
end;

procedure TDLTV314FormsTest.TheDocumentWriter;
const
  GRID_TEXT = 'object Form1: TForm1' + EOL + '  Columns = <' + EOL + '    item' + EOL + '      Caption = ' + OLD_CODES + EOL + '    end>' + EOL + 'end' + EOL;
  U_UMLAUT = #$00FC;

  { The form with another caption or, for an empty name, with one more item in the grid; '!' and the text of the refusal. }
  function Written(const pForm: TBytes; const pProp, pText: string): string;
  begin
    var Doc: TDfmDocument:= TDfmDocument.Create(pForm, 'Main.dfm', FForm);
    try
      try
        if pProp <> '' then Doc.SetProp(0, pProp, DfmStringLiteral(pText), nil)
        else Doc.SetProp(0, 'Columns', ColumnsLiteral(pForm, Doc, 0, 'Columns', nil, ['item', '  Caption =' + DfmStringLiteral(pText), 'end']), nil, True);
        Result:= Raw(Doc.Output);
      except
        on E: EDfmWriteRefusal do Result:= '!' + E.Message;
      end;
    finally
      Doc.Free;
    end;
  end;

begin
  Declare(CYRILLIC, True);
  Assert.AreEqual(Raw(FormWith(NEW_CODES)), Written(FormWith(OLD_CODES), 'Caption', NEW_LETTERS));
  Assert.AreEqual(Raw(FormWith('#169')), Written(FormWith(OLD_CODES), 'Caption', #169), 'the same number as a letter and as a byte');
  Assert.AreEqual(Raw(FormWith('#169' + NEW_CODES)), Written(FormWith(OLD_CODES), 'Caption', #169 + NEW_LETTERS));
  var Said: string:= Written(FormWith(OLD_CODES), 'Caption', U_UMLAUT);
  Assert.StartsWith('!', Said, 'the byte 252 is another letter in 1251');
  Assert.Contains(Said, 'U+00FC');
  Assert.StartsWith('!', Written(FormWith(OLD_CODES), 'Caption', U_UMLAUT + NEW_LETTERS));
  var Grid: TBytes:= InPage(GRID_TEXT);
  Assert.AreEqual(GRID_TEXT.Replace('    end>', '    end' + EOL + '    item' + EOL + '      Caption = ' + NEW_CODES + EOL + '    end>'), Written(Grid, '', NEW_LETTERS), 'a new item');
  Assert.StartsWith('!', Written(Grid, '', U_UMLAUT), 'a new item');
  Declare(CYRILLIC, False);
  Assert.AreEqual(Raw(FormWith('#252')), Written(FormWith('''Pay'''), 'Caption', U_UMLAUT), 'since Delphi 2009 a number is a character');
end;

procedure TDLTV314FormsTest.Undeclared_AsBefore;
begin
  Declare(0, False);
  Assert.AreEqual(Raw(FormWith('#1057#1095#1077#1090')), Change(FormWith('''Pay'''), 'Pay', NEW_LETTERS));
  Assert.AreEqual(Raw(FormWith('''Pay''')), Change(FormWith('#200'), #200, 'Pay'));
end;

{ How many captions and hints hold the old caption. }
function TDLTV314FormsTest.Hits(const pIndex: string): Integer;
begin
  var Reader: TFDConnection:= TFDConnection.Create(nil);
  try
    ConnectReadOnly(Reader, pIndex);
    Result:= Reader.ExecSQLScalar('SELECT COUNT(*) FROM string_literals WHERE instr(text, ''' + OLD_LETTERS + ''') > 0');
  finally
    Reader.Free;
  end;
end;

function TDLTV314FormsTest.Index(const pProject, pIndex: string): string;
begin
  var Run:= TDLEngine.Run(['index', '--project', pProject, '--db', pIndex, '--library-db', 'none'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Result:= Run.Both;
end;

const
  FORM_UNIT = 'unit %s;' + EOL + 'interface' + EOL + 'uses Forms;' + EOL + 'type' + EOL + '  TForm1 = class(TForm)' + EOL + '  end;' + EOL +
    'implementation' + EOL + '{$R *.dfm}' + EOL + 'end.' + EOL;
  PROGRAM_TEXT = 'program App;' + EOL + 'uses Main in ''Main.pas'', Other in ''Other.pas'';' + EOL + 'begin' + EOL + 'end.' + EOL;

procedure TDLTV314FormsTest.TheIndexFindsTheCaption;
begin
  TFile.WriteAllText(TPath.Combine(FWork, 'Main.pas'), Format(FORM_UNIT, ['Main']), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FWork, 'Other.pas'), Format(FORM_UNIT, ['Other']), TEncoding.ASCII);
  TFile.WriteAllBytes(FForm, FormWith(OLD_CODES));
  TFile.WriteAllBytes(TPath.Combine(FWork, 'Other.dfm'), DLT.V314codepage.Forms.BinaryForm(OLD_LETTERS));
  var Main: string:= TPath.Combine(FWork, 'App.dpr');
  TFile.WriteAllText(Main, PROGRAM_TEXT, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FWork, 'App.cfg'), '-$A8' + EOL, TEncoding.ASCII);
  var Store: string:= TPath.Combine(FWork, 'App.sqlite');
  Index(Main, Store);
  Assert.AreEqual(0, Hits(Store), 'control: undeclared');
  TFile.WriteAllText(TPath.Combine(FWork, 'App.cfg'), '-$A8' + EOL + '--codepage:1251' + EOL, TEncoding.ASCII);
  var Said: string:= Index(Main, Store);
  Assert.AreEqual(2, Hits(Store), Said);
  Assert.Contains(Said, 'skipped 3 up-to-date');
  Assert.Contains(Index(Main, Store), 'skipped 5 up-to-date', 'and then nothing');
end;

const
  PROJECT = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>App.dpr</MainSource>' +
    '<ProjectVersion>%s</ProjectVersion><Base>true</Base></PropertyGroup><PropertyGroup Condition="''$(Base)''!=''''">%s</PropertyGroup>' +
    '<ItemGroup><DCCReference Include="Main.pas"/></ItemGroup></Project>';

procedure TDLTV314FormsTest.TheIndexOfANewerProject;
begin
  TFile.WriteAllText(TPath.Combine(FWork, 'Main.pas'), Format(FORM_UNIT, ['Main']), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FWork, 'App.dpr'), PROGRAM_TEXT.Replace(', Other in ''Other.pas''', ''), TEncoding.ASCII);
  TFile.WriteAllBytes(FForm, FormWith(OLD_CODES));
  var Main: string:= TPath.Combine(FWork, 'App.dproj');
  var Store: string:= TPath.Combine(FWork, 'App.sqlite');
  TFile.WriteAllText(Main, Format(PROJECT, ['20.4', '']), TEncoding.ASCII);
  Index(Main, Store);
  TFile.WriteAllText(Main, Format(PROJECT, ['20.4', '<DCC_CodePage>1251</DCC_CodePage>']), TEncoding.ASCII);
  Assert.Contains(Index(Main, Store), 'skipped 3 up-to-date');
  Assert.AreEqual(0, Hits(Store));
end;

procedure TDLTV314FormsTest.AnIndexOf213_BinaryForm;
const
  PAGE_OF_FORM = 'SELECT code_page FROM files WHERE path LIKE ''%Main.dfm''';
begin
  TFile.WriteAllText(TPath.Combine(FWork, 'Main.pas'), Format(FORM_UNIT, ['Main']), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FWork, 'App.dpr'), PROGRAM_TEXT.Replace(', Other in ''Other.pas''', ''), TEncoding.ASCII);
  TFile.WriteAllBytes(FForm, DLT.V314codepage.Forms.BinaryForm(OLD_LETTERS));
  var Main: string:= TPath.Combine(FWork, 'App.dproj');
  TFile.WriteAllText(Main, Format(PROJECT, ['20.4', '<DCC_CodePage>1251</DCC_CodePage>']), TEncoding.ASCII);
  for var Path: string in TDirectory.GetFiles(FWork) do TFile.SetLastWriteTime(Path, Now - 1 / 24); { a stamp of this second is never trusted }
  var Store: string:= TPath.Combine(FWork, 'App.sqlite');
  Index(Main, Store);
  var Writer: TFDConnection:= TFDConnection.Create(nil);
  try
    Writer.Params.DriverID:= 'SQLite';
    Writer.Params.Database:= Store;
    Assert.AreEqual(CYRILLIC, Integer(Writer.ExecSQLScalar(PAGE_OF_FORM)), 'control: a new index');
    Writer.ExecSQL('UPDATE files SET code_page = 0, cp_source = ''binary'' WHERE path LIKE ''%Main.dfm''');
    Writer.Close;
    Assert.Contains(Index(Main, Store), 'skipped 2 up-to-date');
    Assert.AreEqual(CYRILLIC, Integer(Writer.ExecSQLScalar(PAGE_OF_FORM)));
    Writer.Close;
    Assert.Contains(Index(Main, Store), 'skipped 3 up-to-date', 'and then nothing');
  finally
    Writer.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV314FormsTest);

end.