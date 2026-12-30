unit DLT.V311speed.Answers;

/// <summary>2.11: object-leak for a source no index holds; the answers of rules whose search was made shorter.</summary>
/// <remarks>Sources are written by the test, ~ stands for a line break. Category v311speed.</remarks>

interface

uses
  DLT.Json,
  DUnitX.TestFramework;

type
  /// <summary>Lints small sources written by the test, with and without an index.</summary>
  [TestFixture]
  [Category('v311speed')]
  TDLTV311SpeedTest = class
  strict private
    FWork: string;
    function Put(const pName, pText: string): string;
    function LinesOf(const pArgs: TArray<string>; const pRule: string): string;
    function LintAllLines(const pRule: string): string;
    function LeakLines(const pUses, pText: string): string;
    procedure PutElevenKinds;
    function LintAll(const pMore: TArray<string>): TDLFindings;
    class function LinesAbout(const pFound: TDLFindings; const pRule: string): string;
  public
    /// <summary>Makes the work folder and an empty lint configuration.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>object-leak on a file that no index holds: the well-known classes are judged, nothing else is.</summary>
    /// <param name="pUses">The uses clause of the unit.</param>
    /// <param name="pText">The code behind `implementation`; its first line is line 5.</param>
    /// <param name="pLines">Expected lines, '-' for none.</param>
    [Test]
    [TestCase('NeverFreed', 'Classes|procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  L.Add(''a'');~end;|8', '|')]
    [TestCase('ScopedUnit', 'System.Classes|procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  L.Add(''a'');~end;|8', '|')]
    [TestCase('Freed', 'Classes|procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  L.Add(''a'');~  L.Free;~end;|-', '|')]
    [TestCase('HandedOver', 'Classes|procedure P(A: TList);~var L: TStringList;~begin~  L := TStringList.Create;~  A.Add(L);~end;|-', '|')]
    [TestCase('Discarded', 'Classes|procedure P;~begin~  TStringList.Create;~end;|7', '|')]
    [TestCase('ComponentWithOwner', 'Classes, ExtCtrls|procedure P(A: TComponent);~var T: TTimer;~begin~  T := TTimer.Create(A);~  T.Tag := 1;~end;|-', '|')]
    [TestCase('UnitNotUsed', 'SysUtils|procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  L.Add(''a'');~end;|-', '|')]
    [TestCase('OwnClassOfTheName', 'Classes|type~  TStringList = class(TOther)~  end;~procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  L.Add(''a'');~end;|-', '|')]
    [TestCase('HelperInTheUnit', 'Classes|type~  TH = class helper for TStringList~    procedure Keep;~  end;~procedure TH.Keep;~begin~  Held := Self;~end;~procedure P;~var L: TStringList;~begin~  L := TStringList.Create;~  L.Keep;~end;|-', '|')]
    [TestCase('UnknownClass', 'Classes|procedure P;~var L: TOther;~begin~  L := TOther.Create;~  L.Add(''a'');~end;|-', '|')]
    procedure LeakWithoutIndex(const pUses, pText, pLines: string);
    /// <summary>low-cohesion counts methods joined by a field, by a call in either direction and by the name of an overload.</summary>
    [Test]
    procedure CohesionByNames;
    /// <summary>local-hides-unit-level-name names the own unit before a used one, and of two used units the one indexed first.</summary>
    [Test]
    procedure HiddenNameOfTheNearestUnit;
    /// <summary>lint-all --rule X gives exactly the findings of X in a run with all rules, with the review-marker hints about X,
    /// for eleven rules that take their answer from different places: the tree, the index, the uses graph, the form, the texts.</summary>
    [Test]
    procedure OneRuleIsItsPartOfTheWholeRun;
    /// <summary>--rule review-marker-unused runs the rules the markers name: a marker that still suppresses a finding is not called unused.</summary>
    [Test]
    procedure MarkerRuleRunsTheMarkedRules;
    /// <summary>A name that a hundred units declare is read once: the rule cache of such a project is filled within half a minute (2.10: over 110 s of
    /// processor time), and the rule still names the declaration that only one unit's implementation holds.</summary>
    [Test]
    procedure ManyUnitsWithTheSameNames;
    /// <summary>A review marker for a rule that is off is not called unused: the rule did not run. A run that switches the rule on does call it unused.</summary>
    [Test]
    procedure MarkerOfARuleThatIsOff;
    /// <summary>The references found by name carry the library routine they were bound to; a name nobody declares carries none.</summary>
    [Test]
    procedure NamedReferencesKnowTheirLibraryRoutine;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Storage.SQLite,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  RULE_LEAK     = 'object-leak';
  RULE_COHESION = 'low-cohesion';
  RULE_HIDES    = 'local-hides-unit-level-name';
  RULE_UNUSED   = 'review-marker-unused';
  CONFIG_NAME   = 'lint.json';
  NO_LINES      = '-';
  ELEVEN_KINDS: array[0..10] of string = ('goto-statement', 'with-statement', 'empty-except', 'unused-local', 'unused-private-member', 'circular-uses',
    'local-hides-unit-level-name', 'dfm-default-component-name', 'sql-select-star', 'missing-doc', 'unused-unit-in-uses');
  LEAK_UNIT     = 'unit U;~interface~uses %s;~implementation~%s~end.~';
  { A-B share FOne, C calls D, E names an overload of F, G stands alone: 4 parts }
  COHESION_UNIT = 'unit U;~interface~type~  TParts = class~  private~    FOne, FTwo: Integer;~  public~    procedure A;~    procedure B;~    procedure C;~' +
    '    procedure D;~    procedure E;~    procedure F(X: Integer); overload;~    procedure F(X: string); overload;~    procedure G;~  end;~implementation~' +
    'procedure TParts.A;~begin~  FOne := 1;~end;~procedure TParts.B;~begin~  Writeln(FONE);~end;~procedure TParts.C;~begin~  d;~end;~procedure TParts.D;~begin~end;~' +
    'procedure TParts.E;~begin~  F(1);~end;~procedure TParts.F(X: Integer);~begin~end;~procedure TParts.F(X: string);~begin~end;~procedure TParts.G;~begin~  FTwo := 2;~end;~end.~';

procedure TDLTV311SpeedTest.Setup;
begin
  FWork:= TDLWorkDir.New('v311speed');
  Put(CONFIG_NAME, '{}');
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'src'));
end;

procedure TDLTV311SpeedTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV311SpeedTest.Put(const pName, pText: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
  TFile.WriteAllText(Result, pText.Replace('~', #13#10), TEncoding.ASCII);
end;

{ The lines of the findings of pRule, with the message behind it when pRule is not object-leak. }
function TDLTV311SpeedTest.LinesOf(const pArgs: TArray<string>; const pRule: string): string;
begin
  var Found: TDLFindings:= TDLJson.Findings(TDLEngine.Run(pArgs + ['--library-db', 'none', '--json', '--rule', pRule,
    '--config', TPath.Combine(FWork, CONFIG_NAME), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  Assert.IsTrue(Found.Parsed, 'lint gave no JSON');
  Result:= '';
  for var Item: TDLFinding in Found.Items do
    if Item.Rule = pRule then
      Result:= Result + (if Result = '' then '' else #10) + Item.StartLine.ToString + (if pRule = RULE_LEAK then '' else ' ' + Item.Message);
  if Result = '' then Result:= NO_LINES;
end;

function TDLTV311SpeedTest.LeakLines(const pUses, pText: string): string;
begin
  TDLProcess.PlainDefaults:= True;  { else maybe-object-leak would count as object-leak }
  try
    Result:= LinesOf(['lint', Put('U.pas', Format(LEAK_UNIT, [pUses, pText]))], RULE_LEAK);
  finally
    TDLProcess.PlainDefaults:= False;
  end;
end;

{ The findings of lint-all on an index of the folder src. }
function TDLTV311SpeedTest.LintAllLines(const pRule: string): string;
begin
  var Db: string:= TPath.Combine(FWork, 'u.sqlite');
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', Db], FWork);
  Assert.IsTrue(TFile.Exists(Db), 'no index');
  Result:= LinesOf(['lint-all', '--db', Db, '--quiet'], pRule);
end;

procedure TDLTV311SpeedTest.LeakWithoutIndex(const pUses, pText, pLines: string);
begin
  // positive-control: object-leak
  Assert.AreEqual(pLines, LeakLines(pUses, pText));
end;

procedure TDLTV311SpeedTest.CohesionByNames;
begin
  // positive-control: low-cohesion
  Put('src\U.pas', COHESION_UNIT);
  Put(CONFIG_NAME, '{"thresholds": {"low-cohesion": 1}}');
  Assert.Contains(LintAllLines(RULE_COHESION), 'TParts has LCOM4=4 ');
end;

procedure TDLTV311SpeedTest.HiddenNameOfTheNearestUnit;
begin
  // positive-control: local-hides-unit-level-name
  Put('src\UA.pas', 'unit UA;~interface~var~  Total, Both: Integer;~implementation~end.~');
  Put('src\UB.pas', 'unit UB;~interface~var~  Both, Other: Integer;~implementation~end.~');
  Put('src\UC.pas', 'unit UC;~interface~uses UB, UA;~implementation~var~  Total: Integer;~procedure P;~var~  Total, Both, Other, Below, None: Integer;~begin~' +
    '  Total := 1; Both := Total; Other := Both; Below := Other; None := Below; Writeln(None);~end;~var~  Below: Integer;~end.~');
  var Text: string:= LintAllLines(RULE_HIDES);
  Assert.Contains(Text, '9 ');
  Assert.AreEqual<Integer>(3, Length(Text.Split([#10])), Text);
  Assert.IsFalse(Text.Contains('Below'), Text);
end;

{ One finding or more for each of ELEVEN_KINDS; the dl:ok markers of goto-statement and empty-except match nothing, that of writeln-in-gui-app does. }
procedure TDLTV311SpeedTest.PutElevenKinds;
begin
  Put('src\UA.pas', 'unit UA;~interface~uses UB;~var~  Total: Integer;~implementation~end.~');
  Put('src\UB.pas', 'unit UB;~interface~uses UA;~const~  SIZE_B = 1;~implementation~end.~');
  Put('src\UF.dfm', 'object Form1: TForm1~  Caption = ''F''~  object Button1: TButton~    Left = 8~    Top = 8~    Width = 75~    Height = 25~' +
    '    Caption = ''Button1''~  end~end~');
  Put('src\UF.pas', 'unit UF;~interface~uses Classes, Forms, StdCtrls, UA;~type~  TForm1 = class(TForm)~    Button1: TButton;~  private~' +
    '    FOne, FTwo: Integer;~    procedure Lost;~  public~    procedure A;~    procedure B;~    function Change: Boolean;~  end;~implementation~{$R *.dfm}~' +
    'procedure TForm1.Lost;~begin~end;~procedure TForm1.A;~label~  Out1;~var~  L: TStringList;~  Total, Never: Integer;~begin~  FOne := 1;~' +
    '  Total := FOne; Writeln(Total);~  L := TStringList.Create;~  L.Add(''select * from ORDERS'');~  goto Out1;~  Out1:~' +
    '  Writeln(''x'');  // dl:ok goto-statement -- no longer here~  Writeln(''y'');  // dl:ok empty-except -- no longer here~end;~' +
    'procedure TForm1.B;~begin~  FTwo := 2;~  try~    Writeln(FTwo);  // dl:ok writeln-in-gui-app -- still here~  except~  end;~  with Button1 do Caption := ''a'';~' +
    '  if (FTwo > 1) and Change then  // dl:ok side-effect-in-short-circuit -- the rule is off~    FTwo := 3;~end;~' +
    'function TForm1.Change: Boolean;~begin~  FOne := FOne + 1;~  Result := FOne > 2;~end;~end.~');
end;

function TDLTV311SpeedTest.LintAll(const pMore: TArray<string>): TDLFindings;
begin
  var Args: TArray<string>:= ['lint-all', '--db', TPath.Combine(FWork, 'u.sqlite'), '--library-db', 'none', '--quiet', '--json',
    '--config', TPath.Combine(FWork, CONFIG_NAME), '--rules-dir', TDLPaths.Repo('rules')];
  Result:= TDLJson.Findings(TDLEngine.Run(Args + pMore, FWork).StdOut);
  Assert.IsTrue(Result.Parsed, 'lint-all gave no JSON');
end;

{ The findings of pRule and the marker hints that name it ('' = all), one a line with place and message, in the order of the report. }
class function TDLTV311SpeedTest.LinesAbout(const pFound: TDLFindings; const pRule: string): string;
begin
  Result:= '';
  for var Item: TDLFinding in pFound.Items do
    if (pRule = '') or (Item.Rule = pRule) or (Item.Rule.StartsWith('review-marker-') and Item.Message.Contains('"' + pRule + '"')) then
      Result:= Result + Format('%s %s %d %s', [Item.Rule, TPath.GetFileName(Item.FilePath), Item.StartLine, Item.Message]) + #10;
end;

procedure TDLTV311SpeedTest.OneRuleIsItsPartOfTheWholeRun;
begin
  // positive-control: goto-statement
  PutElevenKinds;
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'u.sqlite')], FWork);
  var Whole: TDLFindings:= LintAll(['--enable', string.Join(',', ELEVEN_KINDS)]);
  for var Rule: string in ELEVEN_KINDS do
  begin
    var Part: string:= LinesAbout(Whole, Rule);
    Assert.Contains(Part, Rule + ' ', Rule + ' has no finding in the whole run');
    Assert.AreEqual(Part, LinesAbout(LintAll(['--rule', Rule]), ''), Rule);
  end;
  Assert.Contains(LinesAbout(Whole, ELEVEN_KINDS[0]), RULE_UNUSED, 'no hint about the asked rule');
end;

procedure TDLTV311SpeedTest.MarkerRuleRunsTheMarkedRules;
begin
  // positive-control: review-marker-unused
  PutElevenKinds;
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'u.sqlite')], FWork);
  var Part: string:= LinesAbout(LintAll(['--rule', RULE_UNUSED, '--enable', ELEVEN_KINDS[0]]), '');
  Assert.AreEqual(LinesAbout(LintAll([]), RULE_UNUSED), Part);
  Assert.Contains(Part, '"goto-statement"');
  Assert.IsFalse(Part.Contains('side-effect-in-short-circuit'), 'the marker of a rule that is off cannot be judged: ' + Part);
  Assert.IsFalse(Part.Contains('writeln-in-gui-app'), 'a marker that suppresses a finding is called unused: ' + Part);
end;

procedure TDLTV311SpeedTest.ManyUnitsWithTheSameNames;
const
  UNITS    = 100;
  ROUTINES = 40;
  LIMIT_MS = 30000;
begin
  // positive-control: duplicate-global-decl
  for var U: Integer:= 1 to UNITS do
  begin
    var Heads: string:= '';
    var Bodies: string:= '';
    for var R: Integer:= 1 to ROUTINES do
    begin
      Heads := Heads  + Format('procedure Show%d(AItem, AOther, AThird: TObject; ACount: Integer);~', [R]);
      Bodies:= Bodies + Format('procedure Show%d(AItem, AOther, AThird: TObject; ACount: Integer);~begin~  if ACount > %d then Writeln(AItem.ClassName, AOther.ClassName, AThird.ClassName);~end;~', [R, R]);
    end;
    Put(Format('src\U%d.pas', [U]), Format('unit U%d;~interface~%simplementation~%s%send.~', [U, Heads, if U = UNITS then 'var ACOUNT: Integer;~' else '', Bodies]));
  end;
  var Db: string:= TPath.Combine(FWork, 'u.sqlite');
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', Db, '--rule-cache-warm', 'off'], FWork);
  var Watch: TStopwatch:= TStopwatch.StartNew;
  TDLEngine.Run(['warm-rule-cache', '--db', Db, '--library-db', 'none'], FWork);
  Assert.IsTrue(Watch.ElapsedMilliseconds < LIMIT_MS, Format('%d ms', [Watch.ElapsedMilliseconds]));
  var Text: string:= LinesAbout(LintAll(['--rule', 'duplicate-global-decl']), '');
  Assert.AreEqual<Integer>(ROUTINES, Length(Text.TrimRight([#10]).Split([#10])), Copy(Text, 1, 1000));
  Assert.Contains(Text, 'ACOUNT');
end;

procedure TDLTV311SpeedTest.MarkerOfARuleThatIsOff;
const
  OFF_RULES: array[0..7] of string = ('assert-with-side-effect', 'dfm-class-not-component', 'dfm-invalid-property-value', 'lookup-source-filtered',
    'override-changes-default-param', 'query-name-with-effect', 'reset-misses-field', 'side-effect-in-short-circuit');
begin
  // positive-control: goto-statement
  var Text: string:= 'unit UM;~interface~var~  GFirst: Integer;  // dl:ok goto-statement -- nothing here~';
  for var Rule: string in OFF_RULES do Text:= Text + Format('  G%s: Integer;  // dl:ok %s -- nothing here~', [Rule.Replace('-', ''), Rule]);
  Put('src\UM.pas', Text + 'implementation~end.~');
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'u.sqlite')], FWork);
  var Usual: string:= LinesAbout(LintAll([]), RULE_UNUSED);
  var AllOn: string:= LinesAbout(LintAll(['--enable', string.Join(',', OFF_RULES)]), RULE_UNUSED);
  Assert.Contains(Usual, '"goto-statement"');
  for var Rule: string in OFF_RULES do
  begin
    Assert.IsFalse(Usual.Contains('"' + Rule + '"'), Rule + ' did not run: ' + Usual);
    Assert.Contains(AllOn, '"' + Rule + '"');
  end;
end;

procedure TDLTV311SpeedTest.NamedReferencesKnowTheirLibraryRoutine;
begin
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'lib'));
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'src'));
  Put('lib\LibU.pas', 'unit LibU;~interface~type~  TThing = class~  public~    procedure Go;~  end;~implementation~procedure TThing.Go;~begin~end;~end.~');
  Put('src\UP.pas', 'unit UP;~interface~uses LibU;~procedure P(T: TThing);~implementation~procedure P(T: TThing);~begin~  T.Go;~  Nobody;~end;~end.~');
  var Lib: string:= TPath.Combine(FWork, 'lib.sqlite');
  var Db: string:= TPath.Combine(FWork, 'u.sqlite');
  TDLEngine.Run(['index', TPath.Combine(FWork, 'lib'), '--db', Lib, '--library-db', 'none'], FWork);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', Db, '--library-db', Lib], FWork);
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(Db, True);
  var Said: string:= '';
  for var Ref: TReference in Store.FindRefsNamingInFiles(Store.GetAllFileIds, ['go', 'nobody']) do
    if Ref.Kind = REF_KIND_CALL then Said:= Said + Ref.NameText + '=' + Ref.ExternalTarget + ';';
  Assert.AreEqual('Go=LibU.TThing.Go;Nobody=;', Said);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311SpeedTest);

end.