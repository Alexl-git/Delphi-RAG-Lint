unit DLT.V312fontsize.Rules;

/// <summary>The four rules on tests\lint-project\fontsizes, the agreed list of a team, and what form-check and font-report say.</summary>
/// <remarks>A control whose name starts with Hit takes part in a finding, one that starts with Ok must not. Runs without a library index, as for
/// a Delphi 5 program. Category v312fontsize.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Findings and messages.</summary>
  [TestFixture]
  [Category('v312fontsize')]
  TDLTV312FontRulesTest = class
  strict private
    FWork: string;
    FAll: string;
    function LintAll(const pRules: string; const pConfig: string = 'empty.json'): string;
    function Controls(const pRule: string): string;
    function MessageWith(const pRule, pPart: string): string;
    function Report(const pMore: TArray<string>): string;
    function FormCheck(const pMore: TArray<string>): string;
  public
    /// <summary>Copies and indexes the project, makes the font file the program loads, and runs lint-all with the four rules.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>font-too-small-to-read: one finding per font and size. Silent: 9 pt Calibri, a copyright line, a sign font, capitals that are high
    /// enough, a hidden label, a sign, a label whose
    /// font code sets, one that follows its form, and 8 points in a form saved at 120 dpi.</summary>
    [Test]
    procedure TooSmall;
    /// <summary>The same rule in code: a size on its own, and one inside `with` beside the name; not the canvas.</summary>
    [Test]
    procedure TooSmallInCode;
    /// <summary>font-size-not-in-font: MS Sans Serif in 9 and 16 points, not in 8.</summary>
    [Test]
    procedure SizeNotInFont;
    /// <summary>font-not-made-for-size: a heading font small, a caption font large, a light font small.</summary>
    [Test]
    procedure NotMadeForSize;
    /// <summary>The messages name the size to take, the command that shows what then no longer fits, and what Windows draws.</summary>
    [Test]
    [TestCase('Advice', 'font-too-small-to-read|HitCalibri,|Calibri 9 pt gives 6.', '|')]
    [TestCase('Command', 'font-too-small-to-read|HitCalibri,|--font-change "Calibri:8=Calibri:9"', '|')]
    [TestCase('OnePixel', 'font-too-small-to-read|HitTenPixels|Font.Height is -10 at 96 dpi; 8 pt is -11.', '|')]
    [TestCase('NoSize', 'font-too-small-to-read|HitGhostTiny|Take a font with larger letters', '|')]
    [TestCase('Nearest', 'font-size-not-in-font|HitNine|Windows draws its letters of 8 pt.', '|')]
    [TestCase('Coarse', 'font-size-not-in-font|HitSixteen|Windows enlarges smaller letters', '|')]
    [TestCase('Text', 'font-not-made-for-size|HitHeading|Take Segoe UI Variable Text for texts below 12 pt', '|')]
    procedure Messages(const pRule, pPart, pExpected: string);
    /// <summary>font-not-on-this-pc: one finding per font with its places in forms and code. Silent: aliases, Default, a bitmap font, an @ name,
    /// and a font the code asks for first. A font the program loads itself is said to be so.</summary>
    [Test]
    procedure NotOnThisPC;
    /// <summary>All four rules are OFF and of the category visual.</summary>
    [Test]
    procedure OffAndVisual;
    /// <summary>The list a team agrees on: with allowed_fonts a font in it is silent and one outside is reported, whether it is installed or
    /// not; the message names other developers and customers.</summary>
    [Test]
    procedure AgreedList;
    /// <summary>font-report writes that list once and does not change a file that is there.</summary>
    [Test]
    procedure ListIsWrittenOnce;
    /// <summary>font-report: letters in each size, the fonts colleagues need, and on the page a drawn line only for a font that is here.</summary>
    [Test]
    procedure FontReport;
    /// <summary>form-check says at the top which font is missing, also for the font a change brings in; without one it says nothing.</summary>
    [Test]
    procedure FormCheckWarns;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  AREA = 'v312fontsize';
  FIXTURE = 'tests\lint-project\fontsizes';
  RULE_SMALL = 'font-too-small-to-read';
  RULE_SIZE = 'font-size-not-in-font';
  RULE_MADE = 'font-not-made-for-size';
  RULE_HERE = 'font-not-on-this-pc';
  RULE_WINDOWS = 'font-not-from-windows';
  ALL_RULES: array[0..3] of string = (RULE_SMALL, RULE_SIZE, RULE_MADE, RULE_HERE);
  NOWHERE = 'No Such Font 312';
  BROUGHT = 'Own Font 312';
  SHOWN = 200;

function Big16(pValue: Integer): TBytes;
begin
  Result:= [Byte(pValue shr 8), Byte(pValue)];
end;

{ A TrueType file that holds its family name and no letter. }
function FontBytes(const pFamily: string): TBytes;
const
  HEADER = 28;
begin
  var Family:= TEncoding.BigEndianUnicode.GetBytes(pFamily);
  var Names: TBytes:= Big16(0) + Big16(1) + Big16(18) + Big16(3) + Big16(1) + Big16($409) + Big16(1) + Big16(Length(Family)) + Big16(0) + Family;
  Result:= Big16(1) + Big16(0) + Big16(1) + Big16(0) + Big16(0) + Big16(0) + TEncoding.ASCII.GetBytes('name') + Big16(0) + Big16(0) + Big16(0) + Big16(HEADER) +
    Big16(0) + Big16(Length(Names)) + Names;
end;

function TDLTV312FontRulesTest.LintAll(const pRules, pConfig: string): string;
begin
  var Arguments: TArray<string>:= ['lint-all', '--quiet', '--db', TPath.Combine(FWork, 'app.sqlite'), '--json', '--config', TPath.Combine(FWork, pConfig), '--rules-dir',
    TDLPaths.Repo('rules'), '--library-db', 'none'];
  if pRules <> '' then
    Arguments:= Arguments + ['--enable', pRules];
  Result:= TDLEngine.Run(Arguments, FWork).StdOut;
end;

function TDLTV312FontRulesTest.Report(const pMore: TArray<string>): string;
begin
  var Arguments: TArray<string>:= ['font-report', '--root', TPath.Combine(FWork, 'src')];
  Result:= TDLEngine.Run(Arguments + pMore, FWork).StdOut;
end;

function TDLTV312FontRulesTest.FormCheck(const pMore: TArray<string>): string;
begin
  var Arguments: TArray<string>:= ['form-check', '--db', TPath.Combine(FWork, 'app.sqlite'), '--library-db', 'none'];
  Result:= TDLProcess.Run(TDLPaths.EngineExe, Arguments + pMore, FWork).StdOut; { it starts itself for lint-all }
end;

procedure TDLTV312FontRulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllBytes(TPath.Combine(FWork, 'src\OwnFont.ttf'), FontBytes(BROUGHT));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FWork, 'agreed.json'), '{"allowed_fonts": ["' + NOWHERE + '"]}', TEncoding.ASCII);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'app.sqlite')], FWork);
  FAll:= LintAll(string.Join(',', ALL_RULES));
end;

procedure TDLTV312FontRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The controls in the findings of a rule in a form file, sorted. }
function TDLTV312FontRulesTest.Controls(const pRule: string): string;
begin
  var Doc:= TJSONObject.ParseJSONValue(FAll);
  var Names:= TList<string>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + FAll.Substring(0, SHOWN));
    for var Item in TJSONArray(Doc) do
      if (Item.GetValue<string>('rule', '') = pRule) and Item.GetValue<string>('file_path', '').EndsWith('.dfm', True) then
        for var Name in TRegEx.Matches(Item.GetValue<string>('message', ''), '\b(?:Hit|Ok)\w+') do
          Names.Add(Name.Value);
    Names.Sort;
    Result:= string.Join(' ', Names.ToArray);
  finally
    Names.Free;
    Doc.Free;
  end;
end;

function TDLTV312FontRulesTest.MessageWith(const pRule, pPart: string): string;
begin
  Result:= '';
  var Doc:= TJSONObject.ParseJSONValue(FAll);
  try
    for var Item in TJSONArray(Doc) do
      if (Item.GetValue<string>('rule', '') = pRule) and Item.GetValue<string>('message', '').Contains(pPart) then
        Exit(Item.GetValue<string>('message', ''));
  finally
    Doc.Free;
  end;
end;

procedure TDLTV312FontRulesTest.TooSmall;
begin
  // positive-control: font-too-small-to-read
  Assert.AreEqual('HitCalibri HitCalibriToo HitCourier HitGhostTiny HitSevenPoints HitTenPixels', Controls(RULE_SMALL));
end;

procedure TDLTV312FontRulesTest.TooSmallInCode;
begin
  var Expected: TArray<string>:= nil;
  var Text:= TFile.ReadAllLines(TPath.Combine(FWork, 'src\uSizes.pas'));
  for var I:= 0 to High(Text) do
    if Text[I].Contains('// Hit') then
      Expected:= Expected + [(I + 1).ToString];
  var Found: TArray<string>:= nil;
  var Doc:= TJSONObject.ParseJSONValue(FAll);
  try
    for var Item in TJSONArray(Doc) do
      if (Item.GetValue<string>('rule', '') = RULE_SMALL) and Item.GetValue<string>('file_path', '').EndsWith('.pas', True) then
        Found:= Found + [Item.GetValue<string>('start_line', '')];
  finally
    Doc.Free;
  end;
  Assert.AreEqual(2, Integer(Length(Expected)), 'marks in the fixture');
  Assert.AreEqual(string.Join(',', Expected), string.Join(',', Found));
end;

procedure TDLTV312FontRulesTest.SizeNotInFont;
begin
  // positive-control: font-size-not-in-font
  Assert.AreEqual('HitNine HitSixteen', Controls(RULE_SIZE));
end;

procedure TDLTV312FontRulesTest.NotMadeForSize;
begin
  // positive-control: font-not-made-for-size
  Assert.AreEqual('HitHeading HitLight HitSmall', Controls(RULE_MADE));
end;

procedure TDLTV312FontRulesTest.Messages(const pRule, pPart, pExpected: string);
begin
  Assert.Contains(MessageWith(pRule, pPart), pExpected);
end;

procedure TDLTV312FontRulesTest.NotOnThisPC;
begin
  // positive-control: font-not-on-this-pc
  Assert.Contains(MessageWith(RULE_HERE, NOWHERE), '3 place(s) in 2 form(s) or unit(s): AbsentForm, uAbsent.');
  Assert.Contains(MessageWith(RULE_HERE, BROUGHT), 'the program loads it itself');
  Assert.DoesNotContain(MessageWith(RULE_HERE, NOWHERE), 'loads it itself');
  Assert.AreEqual(2, Integer(TRegEx.Matches(FAll, '"rule":\s*"' + RULE_HERE + '"').Count), 'one finding per font, no other font');
end;

procedure TDLTV312FontRulesTest.OffAndVisual;
begin
  var Plain:= LintAll('');
  for var Rule in ALL_RULES do
    Assert.DoesNotContain(Plain, Rule);
  var Doc:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json', '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  try
    var Rows: TJSONArray:= if Doc is TJSONArray then TJSONArray(Doc) else (Doc as TJSONObject).GetValue<TJSONArray>('rules');
    var Found:= 0;
    for var Row in Rows do
      if TArray.Contains<string>(ALL_RULES, Row.GetValue<string>('id', '')) then
      begin
        Inc(Found);
        Assert.AreEqual('visual', Row.GetValue<string>('category', ''));
      end;
    Assert.AreEqual(Integer(Length(ALL_RULES)), Found, 'rows of rules --json');
  finally
    Doc.Free;
  end;
end;

procedure TDLTV312FontRulesTest.AgreedList;
begin
  var Before:= LintAll(RULE_WINDOWS);
  Assert.Contains(Before, NOWHERE);
  Assert.Contains(Before, 'Other developers and customers may not have it');
  var Agreed:= LintAll(RULE_WINDOWS, 'agreed.json');
  Assert.DoesNotContain(Agreed, NOWHERE);
  Assert.Contains(Agreed, BROUGHT);
end;

procedure TDLTV312FontRulesTest.ListIsWrittenOnce;
begin
  var Target:= TPath.Combine(FWork, 'team.json');
  Report(['--allowed-fonts', Target]);
  var Doc:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Target));
  try
    var Names:= (Doc as TJSONObject).GetValue<TJSONArray>('allowed_fonts').ToJSON;
    Assert.Contains(Names, NOWHERE);
    Assert.Contains(Names, BROUGHT);
    Assert.DoesNotContain(Names, 'Tahoma');
  finally
    Doc.Free;
  end;
  TFile.WriteAllText(Target, '{"mine": 1}');
  Report(['--allowed-fonts', Target]);
  Assert.AreEqual('{"mine": 1}', TFile.ReadAllText(Target));
end;

procedure TDLTV312FontRulesTest.FontReport;
begin
  var Text:= Report([]);
  Assert.Contains(Text, 'Calibri 8: 5 6 7 10  [smaller than Tahoma 8; 9 pt reaches it]');
  Assert.Contains(Text, NOWHERE + ': ');
  Assert.IsTrue(TRegEx.IsMatch(Text, 'fonts your colleagues need[\s\S]*' + NOWHERE + ': [^\r\n]*on this PC: no'), 'colleagues');
  Assert.IsFalse(TRegEx.IsMatch(Text, 'fonts your colleagues need[^\r\n]*\r?\n(  [^\r\n]*\r?\n)*  Tahoma:'), 'Tahoma comes with Windows');
  var Page:= Report(['--html']);
  Assert.IsTrue(TRegEx.IsMatch(Page, 'alt="Calibri 8" src="data:image/png;base64,[A-Za-z0-9+/=]{200,}"'), 'a drawn line');
  Assert.DoesNotContain(Page, 'alt="' + NOWHERE);
  Assert.Contains(Page, '--font-change "Calibri:8=Calibri:9"');
end;

procedure TDLTV312FontRulesTest.FormCheckWarns;
const
  WARNING = 'warning: the font ';
begin
  var All:= FormCheck([]);
  Assert.IsTrue((All.IndexOf(WARNING) >= 0) and (All.IndexOf(WARNING) < All.IndexOf('AbsentForm (')), 'above the forms: ' + All.Substring(0, SHOWN));
  Assert.DoesNotContain(All, '[dfm-font-too-small]', 'the measured rule says it once');
  Assert.DoesNotContain(All, 'font Default is not installed', 'one font check for the whole program');
  Assert.DoesNotContain(FormCheck(['--form', 'uSizes']), WARNING);
  Assert.Contains(FormCheck(['--form', 'uSizes', '--font-change', 'Calibri=Absent Font 313']), WARNING + 'Absent Font 313 is not on this PC');
  Assert.IsTrue(TRegEx.IsMatch(FormCheck(['--json']), '"missing_fonts":\s*\[\s*"the font '), 'JSON');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312FontRulesTest);

end.