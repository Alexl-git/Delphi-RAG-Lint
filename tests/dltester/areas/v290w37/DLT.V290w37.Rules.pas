unit DLT.V290w37.Rules;

/// <summary>The rules about names, parameters, calls and directives of one unit that came with 2.9, on the project tests\lint-project\localrules.</summary>
/// <remarks>A line marked // HIT must carry the rule of its unit in the lint of the unit with the index and in lint-all; every other line must not. A mark // HIT+2 means the line two below it, // HERE an
/// interface name that only its own unit uses. The unmarked lines are the counter-cases. Category v290w37.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of the local rules of 2.9.</summary>
  [TestFixture]
  [Category('v290w37')]
  TDLTV290LocalRulesTest = class
  strict private
    var
      FWork: string;
      FAll : string;
    procedure CheckUnit(const pUnit, pRule: string);
    function LintAllOf(const pSource, pDb: string): string;
  public
    /// <summary>Copies and indexes the project once and runs lint-all with the OFF rules named.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>mixed-and-or-without-brackets reports a Boolean and inside an or; silent with brackets, for one word only and for bits.</summary>
    [Test]
    procedure MixedAndOr;
    /// <summary>same-call-twice-in-a-row reports a repeated load or assign; silent for Add, Delete, SetTab, BeginUpdate, another argument, an
    /// argument that is a call, and a remark beside the call.</summary>
    [Test]
    procedure SameCallTwice;
    /// <summary>inline-body-after-call reports the first call above the body; silent for overloads, virtual methods and names a parameter hides.</summary>
    [Test]
    procedure InlineTooLate;
    /// <summary>warning-message-off-not-restored reports a message that stays off below a routine; silent for DEFAULT, ON, ERROR, for a
    /// directive above the first or below the last routine.</summary>
    [Test]
    procedure WarnOff;
    /// <summary>warning-message-off-not-restored is silent when the unit saves and restores its options with $PUSHOPT and $POPOPT.</summary>
    [Test]
    procedure WarnOffWithPopOpt;
    /// <summary>var-param-could-be-out reports a parameter that every path writes first; silent for a read, a partial write, text and records
    /// with text, and signatures that an interface, an event or a virtual method dictates.</summary>
    [Test]
    procedure VarCouldBeOut;
    /// <summary>local-hides-unit-level-name reports names of the unit and of the units it uses; silent for a unit it does not use, a constant
    /// that stands below, and a function with parameters.</summary>
    [Test]
    procedure LocalHidesUnitName;
    /// <summary>interface-name-used-only-here reports a name no unit of the program uses; silent for a list of constants with one used name,
    /// a name an interface type or inline or generic code needs, one named in inactive code, overloads and Register.</summary>
    [Test]
    procedure OnlyOwnUnit;
    /// <summary>interface-name-used-only-here is silent in an index without a program: a library has users the index does not know.</summary>
    [Test]
    procedure OnlyOwnUnitInALibrary;
    /// <summary>interface-name-used-only-here is silent for a unit that another program lists whose index the run does not have.</summary>
    [Test]
    procedure OnlyOwnUnitWithASecondProgram;
    /// <summary>A lint-all without --enable reports var-param-could-be-out and none of the other new rules.</summary>
    [Test]
    procedure DefaultsOfTheNewRules;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA          = 'v290w37';
  FIXTURE       = 'tests\lint-project\localrules';
  RULE_MIXED    = 'mixed-and-or-without-brackets';
  RULE_TWICE    = 'same-call-twice-in-a-row';
  RULE_INLINE   = 'inline-body-after-call';
  RULE_WARN_OFF = 'warning-message-off-not-restored';
  RULE_OUT      = 'var-param-could-be-out';
  RULE_HIDES    = 'local-hides-unit-level-name';
  RULE_ONLY     = 'interface-name-used-only-here';
  ALL_RULES: array[0..6] of string = (RULE_MIXED, RULE_TWICE, RULE_INLINE, RULE_WARN_OFF, RULE_OUT, RULE_HIDES, RULE_ONLY);
  { the units whose interface holds a name that only they use }
  ONLY_UNITS: array[0..3] of string = ('uKeep', 'uKeepOther', 'uInline', 'uHidden');
  MARK_HIT     = '// HIT';
  MARK_HERE    = '// HERE';
  MARK_BELOW   = '+2';
  LINES_BELOW  = 2;
  SHOWN_CHARS  = 200;

/// <summary>The numbers as a comma list.</summary>
function Joined(const pLines: TList<Integer>): string;
begin
  var Texts: TArray<string>:= nil;
  SetLength(Texts, pLines.Count);
  for var I: Integer:= 0 to pLines.Count - 1 do Texts[I]:= IntToStr(pLines[I]);
  Result:= string.Join(',', Texts);
end;

/// <summary>The finding lines of pRule in pUnit of a findings array, sorted, each line once, as a comma list. pUnit '' = in all units.</summary>
function FindingLines(const pJson, pRule, pUnit: string): string;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  var Lines: TList<Integer>:= TList<Integer>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
    begin
      var Line: Integer:= F.GetValue<Integer>('start_line', 0);
      if (F.GetValue<string>('rule', '') = pRule) and ((pUnit = '') or F.GetValue<string>('file_path', '').EndsWith('\' + pUnit + '.pas', True)) and
        not Lines.Contains(Line) then Lines.Add(Line);
    end;
    Lines.Sort;
    Result:= Joined(Lines);
  finally
    Lines.Free;
    Doc.Free;
  end;
end;

/// <summary>The numbers of the lines of pUnit that pMark means, as a comma list.</summary>
function MarkedLines(const pUnit, pMark: string): string;
begin
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pUnit + '.pas'));
  var Lines: TList<Integer>:= TList<Integer>.Create;
  try
    for var I: Integer:= 0 to High(Text) do
      if Text[I].Contains(pMark) then Lines.Add(I + 1 + (if Text[I].Contains(pMark + MARK_BELOW) then LINES_BELOW else 0));
    Result:= Joined(Lines);
  finally
    Lines.Free;
  end;
  Assert.IsTrue(Result <> '', pUnit + ' has marks ' + pMark);
end;

function TDLTV290LocalRulesTest.LintAllOf(const pSource, pDb: string): string;
begin
  TDLEngine.Run(['index', pSource, '--db', pDb], FWork);
  Result:= TDLEngine.Run(['lint-all', '--db', pDb, '--json', '--quiet', '--library-db', 'none', '--config', TPath.Combine(FWork, 'empty.json'),
    '--rules-dir', TDLPaths.Repo('rules'), '--enable', string.Join(',', ALL_RULES)], FWork).StdOut;
end;

procedure TDLTV290LocalRulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  FAll:= LintAllOf(TPath.Combine(FWork, 'src'), TPath.Combine(FWork, 'm.sqlite'));
end;

procedure TDLTV290LocalRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV290LocalRulesTest.CheckUnit(const pUnit, pRule: string);
begin
  var Expected: string:= MarkedLines(pUnit, MARK_HIT);
  var Alone: string:= TDLEngine.Run(['lint', TPath.Combine(FWork, 'src\' + pUnit + '.pas'), '--db', TPath.Combine(FWork, 'm.sqlite'), '--json', '--rule', pRule, '--library-db', 'none',
    '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut;
  Assert.AreEqual(Expected, FindingLines(Alone, pRule, pUnit), pRule + ': lint of the unit alone');
  Assert.AreEqual(Expected, FindingLines(FAll, pRule, pUnit), pRule + ': lint-all');
end;

procedure TDLTV290LocalRulesTest.MixedAndOr;
begin
  // positive-control: mixed-and-or-without-brackets
  CheckUnit('uMixed', RULE_MIXED);
end;

procedure TDLTV290LocalRulesTest.SameCallTwice;
begin
  // positive-control: same-call-twice-in-a-row
  CheckUnit('uTwice', RULE_TWICE);
end;

procedure TDLTV290LocalRulesTest.InlineTooLate;
begin
  // positive-control: inline-body-after-call
  CheckUnit('uInline', RULE_INLINE);
end;

procedure TDLTV290LocalRulesTest.WarnOff;
begin
  // positive-control: warning-message-off-not-restored
  CheckUnit('uWarnOff', RULE_WARN_OFF);
end;

// positive-control: WarnOff sees the same directive in the same run, in a unit without $POPOPT
procedure TDLTV290LocalRulesTest.WarnOffWithPopOpt;
begin
  Assert.AreEqual('', FindingLines(FAll, RULE_WARN_OFF, 'uWarnWhole'));
end;

procedure TDLTV290LocalRulesTest.VarCouldBeOut;
begin
  // positive-control: var-param-could-be-out
  CheckUnit('uOutParam', RULE_OUT);
end;

procedure TDLTV290LocalRulesTest.LocalHidesUnitName;
begin
  // positive-control: local-hides-unit-level-name
  CheckUnit('uHidden', RULE_HIDES);
end;

procedure TDLTV290LocalRulesTest.OnlyOwnUnit;
begin
  // positive-control: interface-name-used-only-here
  for var U: string in ONLY_UNITS do
    Assert.AreEqual(MarkedLines(U, if U = 'uKeep' then MARK_HIT else MARK_HERE), FindingLines(FAll, RULE_ONLY, U), U);
  Assert.AreEqual('', FindingLines(FAll, RULE_ONLY, 'uKeepUser'), 'every name of uKeepUser is used in the program file');
end;

// positive-control: OnlyOwnUnit sees findings in the same sources with the program file
procedure TDLTV290LocalRulesTest.OnlyOwnUnitInALibrary;
begin
  var Folder: string:= TPath.Combine(FWork, 'library');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), Folder);
  TFile.Delete(TPath.Combine(Folder, 'LocalRules.dpr'));
  var Found: string:= LintAllOf(Folder, TPath.Combine(FWork, 'library.sqlite'));
  Assert.AreEqual('', FindingLines(Found, RULE_ONLY, ''));
  Assert.AreEqual(MarkedLines('uMixed', MARK_HIT), FindingLines(Found, RULE_MIXED, 'uMixed'), 'the run judged the units');
end;

// positive-control: uInline of the same run, which the second program does not list
procedure TDLTV290LocalRulesTest.OnlyOwnUnitWithASecondProgram;
begin
  var Root: string:= TPath.Combine(FWork, 'two');
  TDirectory.CreateDirectory(TPath.Combine(Root, '.git'));  { other programs are looked for in the repository of the program }
  var Folder: string:= TPath.Combine(Root, 'first');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), Folder);
  var Other: string:= TPath.Combine(Root, 'second');
  TDirectory.CreateDirectory(Other);
  TFile.WriteAllText(TPath.Combine(Other, 'Second.dpr'), 'program Second;'#13#10'uses uKeep in ''..\first\uKeep.pas'';'#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Other, 'Second.dproj'), '<Project><PropertyGroup><MainSource>Second.dpr</MainSource></PropertyGroup><ItemGroup>' +
    '<DCCReference Include="..\first\uKeep.pas"/></ItemGroup></Project>', TEncoding.ASCII);
  var Found: string:= LintAllOf(Folder, TPath.Combine(FWork, 'first.sqlite'));
  Assert.AreEqual('', FindingLines(Found, RULE_ONLY, 'uKeep'));
  Assert.AreEqual(MarkedLines('uInline', MARK_HERE), FindingLines(Found, RULE_ONLY, 'uInline'));
end;

// positive-control: the other tests see the findings of the same project with the rules named
procedure TDLTV290LocalRulesTest.DefaultsOfTheNewRules;
begin
  var Plain: string:= TDLEngine.Run(['lint-all', '--db', TPath.Combine(FWork, 'm.sqlite'), '--json', '--quiet', '--library-db', 'none', '--config',
    TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut;
  for var R: string in ALL_RULES do
    if R = RULE_OUT then Assert.AreNotEqual('', FindingLines(Plain, R, ''), R + ' is ON since 2.9')
    else Assert.AreEqual('', FindingLines(Plain, R, ''), R);
  Assert.IsTrue(Length(Plain) > SHOWN_CHARS, 'the default run reports something');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290LocalRulesTest);

end.
