unit DLT.V313codepage.Declared;

/// <summary>Stage 1 of the code page design: a project says in which code page its files are, the index follows it, and the writers leave a file
/// alone that they would write in another page.</summary>
/// <remarks>The texts are made of numbers: no letter outside ASCII stands in this unit. Every write is judged by the bytes. Category v313codepage.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  /// <summary>A small project whose text files are in one page.</summary>
  [TestFixture]
  [Category('v313codepage')]
  TDLTV313DeclaredTest = class
  strict private
    FWork: string;
    FIndex: string;
    function Engine(const pArgs: TArray<string>; pExit: Integer = 0): string;
    function Index(const pMore: TArray<string> = []; pExit: Integer = 0): string;
    function Hits: Integer;
    procedure Store(const pUnit: string; pPage: Integer; const pHead: string = '');
    procedure StoreText(const pName, pText: string);
    procedure StoreProject(const pBase: string; const pConfig: string = '');
    procedure Settings(const pSource: string);
    function BytesOf(const pName: string): string;
    function PageOf(const pName: string): string;
  public
    /// <summary>A folder with one ASCII unit and one with a Russian word in Windows-1251.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Nothing declared: the word is not found, as before; one note counts the files, names 1251 and the setting; 1252 ends it.</summary>
    [Test] procedure NothingDeclared_OneNote;
    /// <summary>The word is found once the page is declared; the run parses only the file whose page changed, and the next one parses nothing.</summary>
    /// <param name="pWhere">dproj, config, cfg, setting, mask or option.</param>
    /// <param name="pOrigin">What the index says about where the page comes from.</param>
    [Test]
    [TestCase('Project', 'dproj,dproj')]
    [TestCase('ProjectConfiguration', 'config,dproj')]
    [TestCase('Cfg', 'cfg,cfg')]
    [TestCase('CfgEqualSign', 'cfg=,cfg')]
    [TestCase('Switches', 'switches,dproj')]
    [TestCase('SwitchesInherited', 'inherited,dproj')]
    [TestCase('Setting', 'setting,setting')]
    [TestCase('Mask', 'mask,file-setting')]
    [TestCase('Option', 'option,setting')]
    procedure Declared_TheWordIsFound(const pWhere, pOrigin: string);
    /// <summary>What the compiler of RAD Studio does with DCC_AdditionalSwitches, measured on 2026-12-29: they stand after the page of DCC_CodePage and the
    /// last --codepage wins, with ':' or '=', in quotes or not; a configuration that does not name the inherited switches replaces them.</summary>
    /// <param name="pBase">Switches of the base; '' = none.</param>
    /// <param name="pConfig">Switches of the configuration; '' = none.</param>
    /// <param name="pPage">The page of the project, whose DCC_CodePage is 1250.</param>
    [Test]
    [TestCase('Plain', '--codepage:1251;;1251', ';')]
    [TestCase('EqualSignAndCase', '-W --CodePage=1251 -H;;1251', ';')]
    [TestCase('Quoted', '"--codepage:1251";;1251', ';')]
    [TestCase('TheLastOne', '--codepage:1252 --codepage:1251;;1251', ';')]
    [TestCase('Replaced', '--codepage:1251;-W;1250', ';')]
    [TestCase('Inherited', '--codepage:1251;$(DCC_AdditionalSwitches) -W;1251', ';')]
    [TestCase('OnlyInTheConfiguration', ';--codepage:1251;1251', ';')]
    [TestCase('NoSuchSwitch', '--codepage1251 -codepage:1251 --codepage:x;;1250', ';')]
    procedure AdditionalSwitches(const pBase, pConfig: string; pPage: Integer);
    /// <summary>A mask goes before the page of the project, also for bytes that are UTF-8 by chance; the setting goes before the .dproj.</summary>
    [Test] procedure TheNearerOneWins;
    /// <summary>A UTF-8 unit and a unit with a mark stay what they are when the project declares 1251.</summary>
    [Test] procedure Utf8AndMarksStay;
    /// <summary>The CODEPAGE directive of Free Pascal goes before the page of the project.</summary>
    [Test] procedure TheDirectiveOfFreePascal;
    /// <summary>info says how many files wait for another page, and lists each file with its page and what decided it.</summary>
    [Test] procedure InfoCountsAndLists;
    /// <summary>An index made before 2.13 has no page of its files: nothing is parsed again until a page is declared, then only those files.</summary>
    [Test] procedure AnOlderIndex;
    /// <summary>A two-byte page with a broken pair: the file is indexed, the index says so, and no writer touches it.</summary>
    [Test] procedure ABrokenPair;
    /// <summary>A page that is none: an error, nothing is indexed.</summary>
    [Test] procedure APageThatIsNone;
    /// <summary>The writers leave a file of another page alone, say why, and still write the same file when nothing is declared.</summary>
    [Test] procedure WritersLeaveItAlone;
    /// <summary>A folder index: the settings of the folder count, an include file and a form that the project does not list are read in its page.</summary>
    [Test] procedure AFolderWithIncludeAndForm;
    /// <summary>The guess about bytes: Russian in 1251, 866 and KOI8-R, Japanese in 932; French, German, Polish and single signs give no guess.</summary>
    /// <param name="pLetters">Unicode numbers of a text, with blanks between them.</param>
    /// <param name="pPage">The page the bytes are in.</param>
    /// <param name="pHint">The expected answer; 0 = no guess.</param>
    [Test]
    [TestCase('Russian1251', '041F 043B 0430 0442 0435 0436 043D 043E 0435,1251,1251')]
    [TestCase('Russian866', '041F 043B 0430 0442 0435 0436 043D 043E 0435,866,866')]
    [TestCase('RussianKoi8', '041F 043B 0430 0442 0435 0436 043D 043E 0435,20866,20866')]
    [TestCase('Japanese', '65E5 672C 8A9E 30C6 30B9 30C8,932,932')]
    [TestCase('Copyright', '00A9 0032 0030 0030 0031,1252,0')]
    [TestCase('German', '0047 0072 00F6 00DF 0065 0020 0066 00FC 0072,1252,0')]
    [TestCase('French', '00E9 0074 00E9 0020 00E0 0020 0070 0072 00E9 0063 00E9 0064 0065 006E 0074,1252,0')]
    procedure TheGuess(const pLetters: string; pPage, pHint: Integer);
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  FireDAC.Comp.Client,
  DRagLint.Core.Encoding,
  DRagLint.Core.PageHint,
  DRagLint.Core.SourcePages,
  DRagLint.Preprocess.Profile,
  DRagLint.Refactor.TextEdit,
  DRagLint.Report.CyclePlan,
  DRagLint.Storage.FileMembership,
  DLT.Engine,
  DLT.WorkDir;

const
  AREA = 'v313codepage';
  EOL = #13#10;
  CYRILLIC = 1251;
  WESTERN = 1252;
  UTF8 = 65001;
  { 'Payment' in Russian }
  WORD_LETTERS = '041F 043B 0430 0442 0435 0436';
  UNIT_TEXT = 'unit %s;' + EOL + 'interface' + EOL + 'const' + EOL + '  C%0:s = ''%s'';' + EOL + 'procedure P%0:s;' + EOL + 'implementation' + EOL +
    'procedure P%0:s;' + EOL + 'begin' + EOL + 'end;' + EOL + 'end.' + EOL;
  PROJECT = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>App.dpr</MainSource>' +
    '<Config Condition="''$(Config)''==''''">Debug</Config><Platform Condition="''$(Platform)''==''''">Win32</Platform></PropertyGroup>' +
    '<PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''"><Base>true</Base></PropertyGroup>' +
    '<PropertyGroup Condition="''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''"><Cfg_1>true</Cfg_1><CfgParent>Base</CfgParent><Base>true</Base></PropertyGroup>' +
    '<PropertyGroup Condition="''$(Base)''!=''''">%s</PropertyGroup><PropertyGroup Condition="''$(Cfg_1)''!=''''">%s</PropertyGroup>' +
    '<ItemGroup><DCCReference Include="Cyr.pas"/><DCCReference Include="Plain.pas"/></ItemGroup></Project>';
  PAGE_1251 = '<DCC_CodePage>1251</DCC_CodePage>';
  SWITCHES  = '<DCC_AdditionalSwitches>%s</DCC_AdditionalSwitches>';

{ Letters from their numbers. }
function Letters(const pNumbers: string): string;
begin
  Result:= '';
  for var Number: string in pNumbers.Split([' ']) do Result:= Result + Char(StrToInt('$' + Number));
end;

function BytesIn(const pText: string; pPage: Integer): TBytes;
begin
  Result:= TSourcePage.Shared(pPage).GetBytes(pText);
end;

procedure TDLTV313DeclaredTest.StoreText(const pName, pText: string);
begin
  TFile.WriteAllText(TPath.Combine(FWork, pName), pText, TEncoding.ASCII);
end;

procedure TDLTV313DeclaredTest.Store(const pUnit: string; pPage: Integer; const pHead: string);
begin
  TFile.WriteAllBytes(TPath.Combine(FWork, pUnit + '.pas'), BytesIn(pHead + Format(UNIT_TEXT, [pUnit, Letters(WORD_LETTERS)]), pPage));
end;

procedure TDLTV313DeclaredTest.StoreProject(const pBase, pConfig: string);
begin
  StoreText('App.dproj', Format(PROJECT, [pBase, pConfig]));
end;

procedure TDLTV313DeclaredTest.Settings(const pSource: string);
begin
  ForceDirectories(TPath.Combine(FWork, '_D-RAG'));
  StoreText('_D-RAG\drag-lint-project.json', '{"schemaVersion":1,"source":{' + pSource + '}}');
end;

procedure TDLTV313DeclaredTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  FIndex:= TPath.Combine(FWork, '_D-RAG\App.sqlite');
  ForceDirectories(ExtractFileDir(FIndex));
  Store('Cyr', CYRILLIC);
  StoreText('Plain.pas', Format(UNIT_TEXT, ['Plain', 'plain']));
  StoreText('App.dpr', 'program App;' + EOL + 'uses Cyr in ''Cyr.pas'', Plain in ''Plain.pas'';' + EOL + 'begin' + EOL + 'end.' + EOL);
  StoreProject('');
end;

procedure TDLTV313DeclaredTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV313DeclaredTest.Engine(const pArgs: TArray<string>; pExit: Integer): string;
begin
  var Run:= TDLEngine.Run(pArgs, FWork);
  Assert.AreEqual(pExit, Run.ExitCode, Run.Both);
  Result:= Run.Both;
end;

function TDLTV313DeclaredTest.Index(const pMore: TArray<string>; pExit: Integer): string;
begin
  Result:= Engine(['index', '--project', TPath.Combine(FWork, 'App.dproj'), '--db', FIndex] + pMore, pExit);
end;

function TDLTV313DeclaredTest.Hits: Integer;
begin
  var Reader: TFDConnection:= TFDConnection.Create(nil);
  try
    ConnectReadOnly(Reader, FIndex);
    Result:= Reader.ExecSQLScalar('SELECT COUNT(*) FROM string_literals WHERE instr(text, ''' + Letters(WORD_LETTERS) + ''') > 0') { a parameter would go through the page of this PC };
  finally
    Reader.Free;
  end;
end;

{ 'page origin' of a unit in the index. }
function TDLTV313DeclaredTest.PageOf(const pName: string): string;
begin
  var Reader: TFDConnection:= TFDConnection.Create(nil);
  try
    ConnectReadOnly(Reader, FIndex);
    Result:= Reader.ExecSQLScalar('SELECT code_page || '' '' || cp_source FROM files WHERE path LIKE :p', ['%\' + pName]);
  finally
    Reader.Free;
  end;
end;

{ One letter for a byte, whatever the page of this PC. }
function TDLTV313DeclaredTest.BytesOf(const pName: string): string;
begin
  Result:= '';
  for var One: Byte in TFile.ReadAllBytes(TPath.Combine(FWork, pName)) do Result:= Result + Char(One);
end;

procedure TDLTV313DeclaredTest.NothingDeclared_OneNote;
begin
  var Said: string:= Index;
  Assert.AreEqual(0, Hits, 'as before 2.13');
  Assert.Contains(Said, 'code-pages= 1252 (default): 1 file, bytes look like 1251');
  Assert.AreEqual<Integer>(1, Length(Said.Split(['note: '])) - 1, 'one note: ' + Said);
  Assert.Contains(Said, 'settings set source.codePage 1251 --project');
  Settings('"codePage":"1252"');
  Said:= Index;
  Assert.DoesNotContain(Said, 'note: ');
  Assert.Contains(Said, 'skipped 3 up-to-date', 'the same page: nothing to parse');
end;

procedure TDLTV313DeclaredTest.Declared_TheWordIsFound(const pWhere, pOrigin: string);
begin
  var IsCfg: Boolean:= pWhere.StartsWith('cfg');
  if IsCfg then System.SysUtils.DeleteFile(TPath.Combine(FWork, 'App.dproj'));
  var Target: string:= TPath.Combine(FWork, if IsCfg then 'App.dpr' else 'App.dproj');
  var Args: TArray<string>:= ['index', '--project', Target, '--db', FIndex];
  Engine(Args);
  Assert.AreEqual(0, Hits, 'control: undeclared, the word is not there');
  var More: TArray<string>:= nil;
  case IndexStr(pWhere, ['dproj', 'config', 'cfg', 'setting', 'mask', 'option', 'cfg=', 'switches', 'inherited']) of
    0: StoreProject(PAGE_1251);
    1: StoreProject('<DCC_CodePage>1250</DCC_CodePage>', PAGE_1251);
    2: StoreText('App.cfg', '-$A8' + EOL + '--codepage:1251' + EOL);
    3: Settings('"codePage":"1251"');
    4: Settings('"codePageFiles":{"C*.pas":1251}');
    5: More:= ['--codepage', '1251'];
    6: StoreText('App.cfg', '--codepage=1251' + EOL);
    7: StoreProject('<DCC_CodePage>1250</DCC_CodePage>', Format(SWITCHES, ['--codepage:1251']));
    8: StoreProject(Format(SWITCHES, ['--codepage:1251']), Format(SWITCHES, ['$(DCC_AdditionalSwitches) -W']));
  end;
  var Said: string:= Engine(Args + More);
  Assert.AreEqual(1, Hits);
  Assert.AreEqual('1251 ' + pOrigin, PageOf('Cyr.pas'));
  Assert.AreEqual('0 ascii', PageOf('Plain.pas'));
  Assert.Contains(Said, 'skipped 2 up-to-date', 'only the file of another page is parsed');
  Assert.Contains(Said, 'code-pages= 1251 (' + pOrigin + '): 1 file');
  Assert.DoesNotContain(Said, 'note: ');
  Assert.Contains(Engine(Args + More), 'skipped 3 up-to-date', 'and then nothing');
end;

procedure TDLTV313DeclaredTest.AdditionalSwitches(const pBase, pConfig: string; pPage: Integer);

  function Written(const pText: string): string;
  begin
    Result:= if pText = '' then '' else Format(SWITCHES, [pText]);
  end;

begin
  Assert.AreEqual(pPage, DprojCodePage(Format(PROJECT, ['<DCC_CodePage>1250</DCC_CodePage>' + Written(pBase), Written(pConfig)]), 'Win32', 'Debug'));
end;

procedure TDLTV313DeclaredTest.TheNearerOneWins;
begin
  { these two bytes are a letter of UTF-8, and two of 1251 }
  TFile.WriteAllBytes(TPath.Combine(FWork, 'Plain.pas'), TEncoding.ASCII.GetBytes('unit Plain; interface const C = ''') + [$D0, $9F] +
    TEncoding.ASCII.GetBytes('''; implementation end.'));
  StoreProject('<DCC_CodePage>1250</DCC_CodePage>');
  Settings('"codePage":"1253","codePageFiles":{"Plain.pas":1251}');
  Index;
  Assert.AreEqual('1253 setting', PageOf('Cyr.pas'));
  Assert.AreEqual('1251 file-setting', PageOf('Plain.pas'));
  Settings('"codePageFiles":{}');
  Index;
  Assert.AreEqual('1250 dproj', PageOf('Cyr.pas'));
  Assert.AreEqual('65001 utf8', PageOf('Plain.pas'));
end;

procedure TDLTV313DeclaredTest.Utf8AndMarksStay;
begin
  Store('Cyr', UTF8);
  TFile.WriteAllBytes(TPath.Combine(FWork, 'Plain.pas'), TEncoding.UTF8.GetPreamble + BytesIn(Format(UNIT_TEXT, ['Plain', Letters(WORD_LETTERS)]), UTF8));
  StoreProject(PAGE_1251);
  Index;
  Assert.AreEqual('65001 utf8', PageOf('Cyr.pas'));
  Assert.AreEqual('65001 bom', PageOf('Plain.pas'));
  Assert.AreEqual(2, Hits);
end;

procedure TDLTV313DeclaredTest.TheDirectiveOfFreePascal;
begin
  Store('Cyr', CYRILLIC, '{$CODEPAGE cp1251}' + EOL);
  StoreProject('<DCC_CodePage>1250</DCC_CodePage>');
  Index;
  Assert.AreEqual('1251 directive', PageOf('Cyr.pas'));
  Assert.AreEqual(1, Hits);
end;

procedure TDLTV313DeclaredTest.InfoCountsAndLists;
begin
  Index;
  Assert.Contains(Engine(['info', '--db', FIndex]), 'verdict: current');
  StoreProject(PAGE_1251);
  var Said: string:= Engine(['info', '--db', FIndex, '--code-pages']);
  Assert.Contains(Said, 'verdict: reparse-owed');
  Assert.Contains(Said, '1 file(s) are read in another code page now');
  Assert.Contains(Said, '1252 (default)  ' + TPath.Combine(FWork, 'Cyr.pas') + '   bytes look like 1251');
  Index;
  Said:= Engine(['info', '--db', FIndex, '--code-pages', '--json']);
  Assert.Contains(Said, '"reparse_owed":0');
  Assert.Contains(Said, '"page":1251,"source":"dproj"');
  Assert.Contains(Said, '"verdict":"current"');
end;

procedure TDLTV313DeclaredTest.AnOlderIndex;
begin
  Index;
  var Store: TFDConnection:= TFDConnection.Create(nil);
  try
    Store.DriverName:= 'SQLite';
    Store.Params.Database:= FIndex;
    Store.Open;
    Store.ExecSQL('UPDATE files SET code_page = NULL, cp_source = NULL, cp_lossy = NULL, cp_hint = NULL');
    Store.ExecSQL('DELETE FROM schema_meta WHERE key = ''source_pages''');
  finally
    Store.Free;
  end;
  Assert.Contains(Engine(['info', '--db', FIndex]), 'verdict: current', 'nothing declared: nothing owed');
  Assert.Contains(Index, 'skipped 3 up-to-date');
  Assert.AreEqual('1252 default', PageOf('Cyr.pas'), 'the page is stored without a parse');
  StoreProject(PAGE_1251);
  Assert.Contains(Index, 'skipped 2 up-to-date');
  Assert.AreEqual(1, Hits);
end;

procedure TDLTV313DeclaredTest.AFolderWithIncludeAndForm;
begin
  var Word: string:= Letters(WORD_LETTERS);
  TFile.WriteAllBytes(TPath.Combine(FWork, 'Words.inc'), BytesIn('const CWord = ''' + Word + ''';' + EOL, CYRILLIC));
  StoreText('Plain.pas', 'unit Plain;' + EOL + 'interface' + EOL + '{$I Words.inc}' + EOL + 'implementation' + EOL + 'end.' + EOL);
  TFile.WriteAllBytes(TPath.Combine(FWork, 'Cyr.dfm'), BytesIn('object Form1: TForm1' + EOL + '  Caption = ''' + Word + '''' + EOL + 'end' + EOL, CYRILLIC));
  var Args: TArray<string>:= ['index', FWork, '--db', FIndex, '--library-db', 'none'];
  Engine(Args);
  Assert.AreEqual(0, Hits, 'control: undeclared');
  Settings('"codePage":"1251"');
  Engine(Args);
  Assert.AreEqual('1251 setting', PageOf('Cyr.pas'));
  Assert.AreEqual('1251 setting', PageOf('Cyr.dfm'));
  Assert.AreEqual(3, Hits, 'the unit, the form and the include file');
end;

procedure TDLTV313DeclaredTest.ABrokenPair;
const
  JAPANESE = '932';
begin
  { the first byte of a pair, then the end of the literal }
  TFile.WriteAllBytes(TPath.Combine(FWork, 'Cyr.pas'), TEncoding.ASCII.GetBytes('unit Cyr;' + EOL + 'interface' + EOL + 'const C = ''') + [$93, $FA, $81] +
    TEncoding.ASCII.GetBytes(''';' + EOL + 'const D = 1;' + EOL + 'implementation' + EOL + 'end.' + EOL));
  var Before: string:= BytesOf('Cyr.pas');
  Settings('"codePage":"' + JAPANESE + '"');
  Assert.Contains(Index, '1 with bytes outside the page');
  Assert.AreEqual(JAPANESE + ' setting', PageOf('Cyr.pas'));
  Assert.Contains(Engine(['query', '--name', 'D', '--db', FIndex]), 'Cyr.pas', 'what follows the broken pair is read');
  var Rule: TPageRule:= Default(TPageRule);
  Rule.Root  := FWork;
  Rule.Page  := JAPANESE.ToInteger;
  Rule.Origin:= spoSetting;
  TSourcePage.SetMachinePage(Rule.Page);
  TSourcePages.BeginRun(Rule);
  try
    Assert.Contains(TSourcePage.WriteRefusal(TPath.Combine(FWork, 'Cyr.pas'), TFile.ReadAllBytes(TPath.Combine(FWork, 'Cyr.pas'))), 'would lose it',
      'also on a Japanese PC');
  finally
    TSourcePages.EndRun;
    TSourcePage.SetMachinePage(0);
  end;
  Assert.AreEqual(Before, BytesOf('Cyr.pas'));
end;

procedure TDLTV313DeclaredTest.APageThatIsNone;
begin
  Assert.Contains(Index(['--codepage', '77'], 2), 'is no code page');
  Settings('"codePage":"Russian"');
  Assert.Contains(Index([], 2), 'source.codePage');
end;

procedure TDLTV313DeclaredTest.WritersLeaveItAlone;
begin
  var Path: string:= TPath.Combine(FWork, 'Cyr.pas');
  var Before: string:= BytesOf('Cyr.pas');
  var Edit: TTextEdit:= Default(TTextEdit);
  Edit.FilePath  := Path;
  Edit.Kind      := tekReplaceInLine;
  Edit.Line      := 5;
  Edit.Col       := 1;
  Edit.EndCol    := 10;
  Edit.Text      := 'PROCEDURE';
  Edit.ExpectText:= 'procedure';
  var Rule: TPageRule:= Default(TPageRule);
  Rule.Root  := FWork;
  Rule.Page  := CYRILLIC;
  Rule.Origin:= spoSetting;
  TSourcePage.SetMachinePage(WESTERN);
  try
    TSourcePages.BeginRun(Rule);
    try
      Assert.Contains(TSourcePage.WriteRefusal(Path, TFile.ReadAllBytes(Path)), 'code page 1251');
      Assert.WillRaise(procedure begin TTextEditApplier.Apply([Edit], False); end, ETextNotWritten, 'the fixers');
      Assert.WillRaise(
        procedure
        begin
          var Page: TEncoding;
          var Text: string:= DecodeSource(TFile.ReadAllBytes(Path), Page, Path);
          EncodeSource(Text, Page, Path);
        end, ETextNotWritten, 'the cycle fixes');
      Assert.WillRaise(
        procedure
        begin
          var Text: string;
          TTextFileFormat.ReadFile(Path, Text).Encode(Text, Path);
        end, ETextNotWritten, 'the documenter');
      Assert.WillRaise(
        procedure
        begin
          var Plain: string:= TPath.Combine(FWork, 'Plain.pas');
          var Text: string;
          TTextFileFormat.ReadFile(Plain, Text).Encode(Text + '// ' + #$00E9, Plain);
        end, ETextNotWritten, 'a letter of this PC in a file of the project');
      Assert.AreEqual(Before, BytesOf('Cyr.pas'));
      { the PC has the page of the project: written, and the word keeps its bytes }
      TSourcePage.SetMachinePage(CYRILLIC);
      Assert.AreEqual(1, TTextEditApplier.Apply([Edit], False), 'a Russian PC');
      Assert.AreEqual(Before.Replace('procedure PCyr;'#13#10'impl', 'PROCEDURE PCyr;'#13#10'impl'), BytesOf('Cyr.pas'));
      TSourcePage.SetMachinePage(WESTERN);
    finally
      TSourcePages.EndRun;
    end;
    { nothing declared: written as before 2.13 }
    Edit.ExpectText:= 'PROCEDURE';
    Edit.Text:= 'procedure';
    Assert.AreEqual(1, TTextEditApplier.Apply([Edit], False), 'nothing declared');
    Assert.AreEqual(Before, BytesOf('Cyr.pas'));
  finally
    TSourcePage.SetMachinePage(0);
  end;
end;

procedure TDLTV313DeclaredTest.TheGuess(const pLetters: string; pPage, pHint: Integer);
begin
  Assert.AreEqual(pHint, PageHint(BytesIn('S:= ''' + Letters(pLetters) + ''';', pPage)));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV313DeclaredTest);

end.