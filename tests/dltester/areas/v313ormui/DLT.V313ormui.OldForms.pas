unit DLT.V313ormui.OldForms;

/// <summary>Two rules for forms that are modernised: dfm-old-bevel on tests\lint-project\oldbevels and font-not-allowed on
/// tests\lint-project\allowedfonts.</summary>
/// <remarks>The names in the fixtures say what is expected: Hit... is a finding, Quiet... is none.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>dfm-old-bevel, with a small library index that has the classes of the VCL.</summary>
  [TestFixture]
  [Category('v313ormui')]
  TDLTV313OldBevelTest = class
  strict private
    FWork: string;
    FFound: string;
    function LintAll(const pLibrary: string; const pMore: TArray<string>): string;
    procedure MakeLibrary(const pFolder, pDb: string);
  public
    /// <summary>Indexes the library and the project once and runs the rule.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>Every control with a 3D border is found, and no other one: with the value in the form or as the default of the class or of an
    /// ancestor; silent for another default, a constructor that disagrees, a class that paints itself, a class no index has, a control whose
    /// BevelKind draws nothing, and a property that code sets.</summary>
    [Test]
    procedure MainForm;
    /// <summary>What a form inherits is reported in the form it comes from; the inherited form only for what it writes itself.</summary>
    [Test]
    procedure InheritedForm;
    /// <summary>A panel of a frame is reported in the frame, not on the form that holds the frame.</summary>
    [Test]
    procedure Frame;
    /// <summary>The message names the property, its value, whether the form or the class says so, and what removes the border.</summary>
    [Test]
    [TestCase('Default', 'HitDefault (TPanel) has the 3D border of old Windows: the form does not set BevelOuter, and bvRaised is the default of the class. BevelOuter = bvNone removes it.', '|')]
    [TestCase('Written', 'HitLowered (TPanel) has the 3D border of old Windows: BevelOuter = bvLowered. BevelOuter = bvNone removes it.', '|')]
    [TestCase('Kind', 'HitMemo (TMemo) has the 3D border of old Windows: BevelKind = bkTile. BevelKind = bkNone removes it.', '|')]
    [TestCase('Raize', 'HitRaizeDefault (TRzPanel) has the 3D border of old Windows: the form does not set BorderOuter, and fsRaised is the default of the class. BorderOuter = fsNone removes it.', '|')]
    [TestCase('Named', 'HitNamed (TNamedPanel) has the 3D border of old Windows: the form does not set BevelOuter, and bvRaised is the default of the class. BevelOuter = bvNone removes it.', '|')]
    [TestCase('Line', 'HitOwnLine (TOwnBevel) draws a 3D line of old Windows.', '|')]
    procedure Messages(const pText: string);
    /// <summary>Constants of the name of a panel's default in a unit that no form and no panel uses change nothing: the same findings, and no
    /// message names the stranger.</summary>
    /// <param name="pFolder">The folder of oldbevels\foreign: alias has `fsNone = TGridStretch.fsNone`, number has `fsNone = 20`.</param>
    /// <param name="pStranger">What a wrong message would show.</param>
    /// <param name="pControl">The control that shows the fault.</param>
    /// <param name="pReported">Is the control reported?</param>
    [Test]
    [TestCase('Alias, Raize without a border', 'alias,TGridStretch,QuietRaize,False')]
    [TestCase('Alias, Raize with its raised default', 'alias,TGridStretch,HitRaizeDefault,True')]
    [TestCase('Alias, TPanel with its raised default', 'alias,TGridStretch,HitDefault,True')]
    [TestCase('Alias, TPanel without a border', 'alias,TGridStretch,QuietFlat,False')]
    [TestCase('Number, Raize without a border', 'number, 20 is,QuietRaize,False')]
    [TestCase('Number, Raize with its raised default', 'number, 23 is,HitRaizeDefault,True')]
    [TestCase('Number, TPanel with its raised default', 'number, 12 is,HitDefault,True')]
    procedure ForeignConstant(const pFolder, pStranger, pControl: string; pReported: Boolean);
    /// <summary>Without the index of the library the classes are not known: no finding.</summary>
    [Test]
    procedure WithoutLibrary;
    /// <summary>The rule is OFF: without --enable it says nothing.</summary>
    [Test]
    procedure OffByDefault;
  end;

  /// <summary>font-not-allowed.</summary>
  [TestFixture]
  [Category('v313ormui')]
  TDLTV313AllowedFontTest = class
  strict private
    FWork: string;
    function Lint(const pSettings: string; const pMore: TArray<string>): string;
  public
    /// <summary>Indexes the project once.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>Each place that sets another font is one finding, in forms and code; a font that is taken from the parent or from the ancestor form is
    /// reported once, where it is set. Silent: an allowed font in any case, a font line that ParentFont = True undoes, a computed name, a sheet
    /// of Office, the first font of a font dialog.</summary>
    [Test]
    procedure PlacesOutsideTheList;
    /// <summary>A * at the end of a name allows any rest.</summary>
    [Test]
    procedure AnyRest;
    /// <summary>Without the list, and with an empty one, the rule reports nothing.</summary>
    [Test]
    [TestCase('NoSetting', '{}', '|')]
    [TestCase('EmptyList', '{ "allowed_fonts": [] }', '|')]
    procedure WithoutList(const pSettings: string);
    /// <summary>`explain` says that the rule needs the list, and which setting it is.</summary>
    [Test]
    procedure Explain;
    /// <summary>`lint` of one unit reads the form beside it, without an index.</summary>
    [Test]
    procedure OneFile;
    /// <summary>The rule is OFF, also with a list.</summary>
    [Test]
    procedure OffByDefault;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v313ormui';
  // positive-control: dfm-old-bevel
  RULE_BEVEL = 'dfm-old-bevel';
  // positive-control: font-not-allowed
  RULE_FONT = 'font-not-allowed';
  NO_LIBRARY = 'none';
  ONE_FONT = '{ "allowed_fonts": "Inter Text" }';
  SHOWN = 300;

{ `file: a b c` for the findings of one rule in one file, sorted; pWhat finds the word of a finding: its line of the file and its message are given. }
function FoundIn(const pJson, pRule, pFile: string; const pWhat: TFunc<string, string, string>): string;
begin
  var Doc:= TJSONObject.ParseJSONValue(pJson);
  var Words:= TList<string>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN));
    for var Item in TJSONArray(Doc) do
    begin
      var Path:= Item.GetValue<string>('file_path', '');
      if (Item.GetValue<string>('rule', '') = pRule) and SameText(TPath.GetFileName(Path), pFile) then
        Words.Add(pWhat(TFile.ReadAllLines(Path)[Item.GetValue<Integer>('start_line', 0) - 1].Trim, Item.GetValue<string>('message', '')));
    end;
    Words.Sort;
    Result:= string.Join(' ', Words.ToArray);
  finally
    Words.Free;
    Doc.Free;
  end;
end;

{ ---------- TDLTV313OldBevelTest ---------- }

function TDLTV313OldBevelTest.LintAll(const pLibrary: string; const pMore: TArray<string>): string;
begin
  var Arguments: TArray<string>:= ['lint-all', '--quiet', '--db', TPath.Combine(FWork, 'app.sqlite'), '--json', '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir',
    TDLPaths.Repo('rules'), '--library-db', pLibrary];
  Result:= TDLEngine.Run(Arguments + pMore, FWork).StdOut;
end;

{ The library with the units of a folder of oldbevels\foreign; '' = without. }
procedure TDLTV313OldBevelTest.MakeLibrary(const pFolder, pDb: string);
begin
  var Lib:= ChangeFileExt(pDb, '');
  TDirectory.Copy(TPath.Combine(FWork, 'src\lib'), Lib);
  if pFolder <> '' then
    TDirectory.Copy(TPath.Combine(FWork, 'src\foreign\' + pFolder), TPath.Combine(Lib, pFolder));
  Assert.AreEqual(0, TDLEngine.Run(['index', Lib, '--db', pDb], FWork).ExitCode, 'library indexed');
end;

procedure TDLTV313OldBevelTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\oldbevels'), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  var LibraryDb:= TPath.Combine(FWork, 'lib.sqlite');
  MakeLibrary('', LibraryDb);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src\app'), '--db', TPath.Combine(FWork, 'app.sqlite'), '--library-db', LibraryDb], FWork);
  FFound:= LintAll(LibraryDb, ['--enable', RULE_BEVEL]);
end;

procedure TDLTV313OldBevelTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The control a message begins with. }
function BevelsIn(const pJson, pFile: string): string;
begin
  Result:= FoundIn(pJson, RULE_BEVEL, pFile,
    function(pLine, pMessage: string): string
    begin
      Result:= pMessage.Substring(0, pMessage.IndexOf(' '));
      Assert.IsTrue(ContainsText(pLine, Result) or TRegEx.IsMatch(pLine, '^(Bevel|Border)\w+ = '), 'the finding stands at the control or its border: ' + pLine);
    end);
end;

procedure TDLTV313OldBevelTest.MainForm;
begin
  Assert.AreEqual('HitBar HitDefault HitFlatRaised HitFramed HitInner HitKindOfPanel HitLine HitLoud HitLowered HitMemo HitNamed HitOwnLine HitPlain HitRaize HitRaizeDefault',
    BevelsIn(FFound, 'uMain.dfm'));
end;

procedure TDLTV313OldBevelTest.InheritedForm;
begin
  Assert.AreEqual('QuietNone', BevelsIn(FFound, 'uChild.dfm'));
end;

procedure TDLTV313OldBevelTest.Frame;
begin
  Assert.AreEqual('HitInPart', BevelsIn(FFound, 'uPart.dfm'));
end;

procedure TDLTV313OldBevelTest.Messages(const pText: string);
begin
  Assert.Contains(FFound, pText);
end;

procedure TDLTV313OldBevelTest.ForeignConstant(const pFolder, pStranger, pControl: string; pReported: Boolean);
begin
  var LibraryDb:= TPath.Combine(FWork, 'foreign-' + pFolder + '.sqlite');
  if not FileExists(LibraryDb) then
    MakeLibrary(pFolder, LibraryDb);
  Assert.Contains(TDLEngine.Run(['query', '--name', 'fsNone', '--db', LibraryDb], FWork).StdOut, if pFolder = 'alias' then 'uGridForm' else 'uOldHeader',
    'control: the library has the stranger');
  var Found:= LintAll(LibraryDb, ['--enable', RULE_BEVEL]);
  Assert.AreEqual(pReported, MatchText(pControl, BevelsIn(Found, 'uMain.dfm').Split([' '])), pControl + ' is reported');
  Assert.DoesNotContain(Found, pStranger);
  Assert.AreEqual(BevelsIn(FFound, 'uMain.dfm'), BevelsIn(Found, 'uMain.dfm'), 'the same findings as without the stranger');
end;

procedure TDLTV313OldBevelTest.WithoutLibrary;
begin
  Assert.Contains(FFound, RULE_BEVEL, 'control: the rule runs');
  Assert.DoesNotContain(LintAll(NO_LIBRARY, ['--enable', RULE_BEVEL]), RULE_BEVEL);
end;

procedure TDLTV313OldBevelTest.OffByDefault;
begin
  Assert.Contains(FFound, RULE_BEVEL, 'control: the rule runs');
  Assert.DoesNotContain(LintAll(TPath.Combine(FWork, 'lib.sqlite'), []), RULE_BEVEL);
end;

{ ---------- TDLTV313AllowedFontTest ---------- }

procedure TDLTV313AllowedFontTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\allowedfonts'), TPath.Combine(FWork, 'src'));
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'app.sqlite')], FWork);
end;

procedure TDLTV313AllowedFontTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV313AllowedFontTest.Lint(const pSettings: string; const pMore: TArray<string>): string;
begin
  var Settings:= TPath.Combine(FWork, 'settings.json');
  TFile.WriteAllText(Settings, pSettings, TEncoding.ASCII);
  var Arguments: TArray<string>:= ['lint-all', '--quiet', '--db', TPath.Combine(FWork, 'app.sqlite'), '--json', '--config', Settings, '--rules-dir', TDLPaths.Repo('rules'),
    '--library-db', NO_LIBRARY];
  Result:= TDLEngine.Run(Arguments + pMore, FWork).StdOut;
end;

{ The fonts, without blanks. }
function FontsIn(const pJson, pFile: string): string;
begin
  Result:= FoundIn(pJson, RULE_FONT, pFile,
    function(pLine, pMessage: string): string
    begin
      Result:= TRegEx.Match(pMessage, '^Font ''([^'']*)''').Groups[1].Value;
      Assert.IsTrue(pLine.Contains(Result) or pLine.Contains('FIXED_FONT'), 'the finding stands where the font is set: ' + pLine);
      Result:= Result.Replace(' ', '');
    end);
end;

procedure TDLTV313AllowedFontTest.PlacesOutsideTheList;
begin
  var Found:= Lint(ONE_FONT, ['--enable', RULE_FONT]);
  Assert.AreEqual('Arial Georgia InterDisplay SegoeUI Tahoma', FontsIn(Found, 'uMain.dfm'), 'the form');
  Assert.AreEqual('Consolas CourierNew', FontsIn(Found, 'uMain.pas'), 'the code');
  Assert.AreEqual('Impact', FontsIn(Found, 'uChild.dfm'), 'the inherited form');
  Assert.Contains(Found, 'Font ''Tahoma'' (MainForm) is not in \"allowed_fonts\": Inter Text. Controls with ParentFont take it from here.');
end;

procedure TDLTV313AllowedFontTest.AnyRest;
begin
  Assert.AreEqual('Arial Georgia SegoeUI', FontsIn(Lint('{ "allowed_fonts": ["Inter*", "Tahoma"] }', ['--enable', RULE_FONT]), 'uMain.dfm'));
end;

procedure TDLTV313AllowedFontTest.WithoutList(const pSettings: string);
begin
  Assert.Contains(Lint(ONE_FONT, ['--enable', RULE_FONT]), RULE_FONT, 'control: with a list the rule reports');
  Assert.DoesNotContain(Lint(pSettings, ['--enable', RULE_FONT]), RULE_FONT);
end;

procedure TDLTV313AllowedFontTest.Explain;
begin
  var Text:= TDLEngine.Run(['explain', RULE_FONT, '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut;
  Assert.Contains(Text, 'allowed_fonts');
  Assert.Contains(Text, 'without this list the rule reports nothing');
end;

procedure TDLTV313AllowedFontTest.OneFile;
begin
  var Settings:= TPath.Combine(FWork, 'one.json');
  TFile.WriteAllText(Settings, ONE_FONT, TEncoding.ASCII);
  var Found:= TDLEngine.Run(['lint', TPath.Combine(FWork, 'src\uMain.pas'), '--json', '--config', Settings, '--enable', RULE_FONT, '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut;
  Assert.AreEqual('Arial Georgia InterDisplay SegoeUI Tahoma', FontsIn(Found, 'uMain.dfm'), 'the form');
  Assert.AreEqual('CourierNew', FontsIn(Found, 'uMain.pas'), 'the constant of another unit is not known without an index');
end;

procedure TDLTV313AllowedFontTest.OffByDefault;
begin
  Assert.Contains(Lint(ONE_FONT, ['--enable', RULE_FONT]), RULE_FONT, 'control: the rule runs');
  Assert.DoesNotContain(Lint(ONE_FONT, []), RULE_FONT);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV313OldBevelTest);
  TDUnitX.RegisterTestFixture(TDLTV313AllowedFontTest);

end.
