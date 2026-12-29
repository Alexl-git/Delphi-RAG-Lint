unit DLT.V312stylefix.Fixes;

/// <summary>The fixes `X.Items[I]` to `X[I]` and `if not C then A else B` to `if C then B else A` (2.12 STYLEFIX312).</summary>
/// <remarks>The units are in tests\autofix\v312-style: NAME.pas and NAME.expected, the text after one plain `--fix --apply`. Each is
/// compiled and run before and after. Both rules are enabled by name, so their defaults do not matter here. The compiler checks pass as
/// skipped without rsvars.bat.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>What each fix writes, what it refuses, and why.</summary>
  [TestFixture]
  [Category('v312stylefix')]
  TStyleFixTest = class
  public
    /// <summary>One run gives the expected text, the program prints the same, and a second run changes nothing.</summary>
    /// <param name="pCase">Base name of the unit: the rule id, `~` and a word.</param>
    /// <param name="pCertain">How many fixes are certain in it.</param>
    [Test]
    [TestCase('default property, places', 'explicit-default-property-reference~places,18')]
    [TestCase('default property, refused', 'explicit-default-property-reference~refused,0')]
    [TestCase('negated condition, layouts', 'negated-condition-with-else~layout,29')]
    [TestCase('negated condition, refused', 'negated-condition-with-else~refused,0')]
    [TestCase('empty argument list, where the value goes', 'empty-argument-list~targets,13')]
    [TestCase('is not, names of classes', 'is-not-operator~names,4')]
    [TestCase('collapsible if, comment over lines', 'collapsible-if~comment,2')]
    [TestCase('if expression, types of the branches', 'ifthen-to-if-expression~types,6')]
    [TestCase('parentheses between words', 'redundant-parentheses~words,15')]
    procedure FixGivesTheExpectedText(const pCase: string; pCertain: Integer);
    /// <summary>A place where `X[I]` is another property, or no code, is refused with the reason, also with --fix-rule.</summary>
    [Test]
    procedure WrongShortFormIsRefusedOnRequestToo;
    /// <summary>Every shape of an if statement that stays says why.</summary>
    [Test]
    procedure IfThatStaysSaysWhy;
    /// <summary>A condition that may be a Variant is written only with --fix-rule.</summary>
    [Test]
    procedure VariantConditionNeedsFixRule;
    /// <summary>The default property of a type of the library is proved from its index; a helper of the library takes it over.</summary>
    [Test]
    procedure LibraryTypeCounts;
    /// <summary>A pointer type of the same name in a unit that the file does not use never decides what `P^` is.</summary>
    [Test]
    procedure PointerTypeOfAStrangerDecidesNothing;
    /// <summary>`()` stays in front of a parameter or a target that can take a method reference, and the output names it.</summary>
    [Test]
    procedure EmptyListThatStaysSaysWhy;
    /// <summary>`not (X is C)` is a finding only where C can be the name of a class, and it says when that is not known.</summary>
    [Test]
    procedure ClassReferenceIsNoFinding;
    /// <summary>Branches whose types do not fit stay two assignments, and the output says why.</summary>
    [Test]
    procedure MisfitOfBranchesSaysWhy;
    /// <summary>`rules --json` lists both as fixable, certain at the proved places.</summary>
    [Test]
    procedure RulesListShowsBothFixable;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.Fix.Common;

const
  UNITS = 'tests\autofix\v312-style\';
  AREA = 'v312stylefix';
  RULE_DEFAULT = 'explicit-default-property-reference';
  RULE_NEGATED = 'negated-condition-with-else';
  RULE_EMPTY = 'empty-argument-list';
  RULE_IS_NOT = 'is-not-operator';
  RULE_ARMS = 'ifthen-to-if-expression';
  RUN_TIMEOUT_MS = 60000;
  BUILD_FAILED = 'BUILD FAILED ';
  NO_LIBRARY = 'none';
  MAIN_DPR = 'program Main;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses'#13#10'  Fixture in ''Fixture.pas'';'#13#10'begin'#13#10'  Run;'#13#10'end.'#13#10;

function FixtureIn(const pWork: string): string;
begin
  Result:= TPath.Combine(pWork, 'Fixture.pas');
end;

{ builds and runs Fixture.pas: its output, or the compiler errors behind BUILD_FAILED; '' without a compiler }
function OutputOf(const pWork: string): string;
begin
  var Exe: string:= TPath.Combine(pWork, 'Main.exe');
  if TFile.Exists(Exe) then TFile.Delete(Exe);
  TFile.WriteAllText(TPath.Combine(pWork, 'Main.dpr'), MAIN_DPR, TEncoding.ASCII);
  var Detail: string;
  if not TFix.Compiles(pWork, 'Main.dpr', '-B -Q', Detail) then Exit(BUILD_FAILED + Detail);
  if not TFile.Exists(Exe) then Exit('');
  Result:= TDLProcess.Run(Exe, [], pWork, RUN_TIMEOUT_MS).StdOut;
end;

{ indexes the folder pWork\src and fixes the one rule in it; pMore: further arguments }
function ApplyFix(const pWork, pRule: string; const pMore: TArray<string> = nil; const pLibrary: string = NO_LIBRARY): string;
begin
  var Source: string:= TPath.Combine(pWork, 'src');
  var Db: string:= TPath.Combine(pWork, 'i.sqlite');
  if TFile.Exists(Db) then TFile.Delete(Db);
  TDLEngine.Run(['index', Source, '--db', Db, '--library-db', pLibrary], pWork);
  Result:= TDLEngine.Run(TArray<string>.Create('lint-all', '--db', Db, '--library-db', pLibrary, '--rule', pRule, '--enable', pRule, '--fix',
    '--apply', '--no-backup', '--no-compile-gate') + pMore, pWork).Both;
end;

{ a new work folder; its src holds pText as Fixture.pas }
function NewWork(const pText: string): string;
begin
  Result:= TDLWorkDir.New(AREA);
  var Source: string:= TPath.Combine(Result, 'src');
  TDirectory.CreateDirectory(Source);
  TFile.WriteAllText(FixtureIn(Source), pText, TEncoding.ASCII);
end;

function FixtureText(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo(UNITS + pName));
end;

procedure TStyleFixTest.FixGivesTheExpectedText(const pCase: string; pCertain: Integer);
begin
  var Rule: string:= pCase.Split(['~'])[0];
  var Work: string:= NewWork(FixtureText(pCase + '.pas'));
  var Source: string:= TPath.Combine(Work, 'src');
  try
    var Before: string:= OutputOf(Source);
    Assert.DoesNotContain(Before, BUILD_FAILED, 'the unit itself');
    var Log: string:= ApplyFix(Work, Rule);
    Assert.Contains(Log, Format('fix: %d certain (applied)', [pCertain]));
    Assert.AreEqual(FixtureText(pCase + '.expected'), TFile.ReadAllText(FixtureIn(Source)), 'the engine said: ' + Log);
    Assert.AreEqual(Before, OutputOf(Source), 'the program after the fix');
    Log:= ApplyFix(Work, Rule);
    Assert.Contains(Log, 'fix: 0 certain (applied)', False, 'the second run');
    Assert.AreEqual(FixtureText(pCase + '.expected'), TFile.ReadAllText(FixtureIn(Source)), 'after the second run');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TStyleFixTest.WrongShortFormIsRefusedOnRequestToo;
begin
  var Text: string:= FixtureText(RULE_DEFAULT + '~refused.pas');
  var Work: string:= NewWork(Text);
  var Source: string:= TPath.Combine(Work, 'src');
  try
    var Before: string:= OutputOf(Source);
    Assert.DoesNotContain(Before, BUILD_FAILED, 'the unit itself');
    var Log: string:= ApplyFix(Work, RULE_DEFAULT, ['--fix-rule', RULE_DEFAULT]);
    for var Why: string in ['the default property of TOther is Others', 'a helper of THelped has a default property of its own',
      'LAt is a pointer: `LAt[...]` does not compile', 'a comment stands in the access', 'the access goes over a line break'] do
      Assert.Contains(Log, RULE_DEFAULT + ' not fixed: ' + Why);
    Assert.DoesNotContain(Log, 'no object stands before the property', '`inherited Items[I]` has no short form and is no finding');
    { inside a with only the proof is missing: it is written on request, and here it is right }
    Assert.AreEqual(Text.Replace('Write(Inner.Items[4]', 'Write(Inner[4]'), TFile.ReadAllText(FixtureIn(Source)));
    Assert.AreEqual(Before, OutputOf(Source), 'the program after the fix');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TStyleFixTest.IfThatStaysSaysWhy;
begin
  var Work: string:= NewWork(FixtureText(RULE_NEGATED + '~refused.pas'));
  try
    var Log: string:= ApplyFix(Work, RULE_NEGATED);
    for var Why: string in ['the `not` stands before a pointer access', 'a compiler directive stands in the statement',
      'the else would belong to the if at the end of the moved branch', 'the then branch is empty', 'the else branch is empty',
      'a comment before the else may belong to either branch', 'the comment behind the last end speaks of the branch',
      'a comment stands between the `not` and its operand'] do
      Assert.Contains(Log, RULE_NEGATED + ' not fixed: ' + Why);
    Assert.DoesNotContain(Log, 'belongs to the left operand only', '`not A = B` is no plain negation and no finding');
    Assert.Contains(Log, RULE_NEGATED + ': possible, not written: the type of V is not known to be a Boolean');
    Assert.Contains(Log, RULE_NEGATED + ': possible, not written: the type of F is not known to be a Boolean');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TStyleFixTest.VariantConditionNeedsFixRule;
const
  UNIT_TEXT = 'unit Fixture;'#13#10'interface'#13#10'procedure P(const V: Variant);'#13#10'implementation'#13#10'procedure P(const V: Variant);'#13#10 +
    'begin'#13#10'  if not V then Writeln(1) else Writeln(2);'#13#10'end;'#13#10'end.'#13#10;
begin
  var Work: string:= NewWork(UNIT_TEXT);
  var Source: string:= FixtureIn(TPath.Combine(Work, 'src'));
  try
    ApplyFix(Work, RULE_NEGATED);
    Assert.AreEqual(UNIT_TEXT, TFile.ReadAllText(Source), 'a plain run');
    ApplyFix(Work, RULE_NEGATED, ['--fix-rule', RULE_NEGATED]);
    Assert.Contains(TFile.ReadAllText(Source), 'if V then Writeln(2) else Writeln(1);');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TStyleFixTest.LibraryTypeCounts;
const
  LIB = 'unit ListLib;'#13#10'interface'#13#10'type'#13#10'  TLibList = class'#13#10'  private'#13#10'    function GetItem(I: Integer): Integer;'#13#10 +
    '  public'#13#10'    property Items[I: Integer]: Integer read GetItem; default;'#13#10'  end;'#13#10'%s'#13#10'implementation'#13#10 +
    'function TLibList.GetItem(I: Integer): Integer;'#13#10'begin'#13#10'  Result:= I;'#13#10'end;'#13#10'%s'#13#10'end.'#13#10;
  HELPER = '  TLibHelper = class helper for TLibList'#13#10'    function GetMore(I: Integer): Integer;'#13#10 +
    '    property More[I: Integer]: Integer read GetMore; default;'#13#10'  end;';
  HELPER_CODE = 'function TLibHelper.GetMore(I: Integer): Integer;'#13#10'begin'#13#10'  Result:= -I;'#13#10'end;';
  { two more units of the library: another class of the name, without a default property, and an alias of the same name }
  OTHER = 'unit OtherLib;'#13#10'interface'#13#10'type'#13#10'  TLibList = class'#13#10'    Count: Integer;'#13#10'  end;'#13#10 +
    '  TLibList<T> = class'#13#10'    function GetMore(I: Integer): T;'#13#10'    property More[I: Integer]: T read GetMore; default;'#13#10'  end;'#13#10 +
    '  TLibItems = TLibList<TObject>;'#13#10'implementation'#13#10'function TLibList<T>.GetMore(I: Integer): T;'#13#10'begin'#13#10'  Result:= Default(T);'#13#10 +
    'end;'#13#10'end.'#13#10;
  { and an alias of the name for a class that has nothing to do with it }
  THIRD = 'unit ThirdLib;'#13#10'interface'#13#10'type'#13#10'  TPlain = class'#13#10'    Count: Integer;'#13#10'  end;'#13#10'  TLibList = TPlain;'#13#10'implementation'#13#10'end.'#13#10;
  ALIAS = 'unit AliasLib;'#13#10'interface'#13#10'uses ListLib;'#13#10'type'#13#10'  TLibList = ListLib.TLibList;'#13#10'  TLibFlag = AliasFlag.TLibFlag;'#13#10 +
    'implementation'#13#10'end.'#13#10;
  { the second function stands in the implementation without its parameters and result, as in Winapi.Windows }
  FLAG = 'unit AliasFlag;'#13#10'interface'#13#10'type'#13#10'  TLibFlag = LongBool;'#13#10'function LibAsk(A: Integer): TLibFlag;'#13#10 +
    'function LibApi(A: Integer): TLibFlag; stdcall;'#13#10'implementation'#13#10'function LibApi; external ''api.dll'';'#13#10'function LibAsk(A: Integer): TLibFlag;'#13#10'begin'#13#10'  Result:= A > 0;'#13#10'end;'#13#10'end.'#13#10;
  ASK_TEXT = 'unit Fixture;'#13#10'interface'#13#10'uses AliasFlag;'#13#10'procedure P;'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10 +
    '  if not LibAsk(1) then Writeln(1) else Writeln(2);'#13#10'  if not LibApi(1) then Writeln(3) else Writeln(4);'#13#10'end;'#13#10'end.'#13#10;
  UNIT_TEXT = 'unit Fixture;'#13#10'interface'#13#10'uses ListLib;'#13#10'type'#13#10'  TMine = class(TLibList)'#13#10'  end;'#13#10 +
    'function P(A: TLibList; B: TMine): Integer;'#13#10'implementation'#13#10'function P(A: TLibList; B: TMine): Integer;'#13#10'begin'#13#10 +
    '  Result:= A.Items[1] + B.Items[2];'#13#10'end;'#13#10'end.'#13#10;

  { the unit after a fix with that library }
  function FixedWith(const AHelper, ACode: string; out ALog: string; const ARule: string = RULE_DEFAULT; const AText: string = UNIT_TEXT): string;
  begin
    var Work: string:= NewWork(AText);
    try
      var Folder: string:= TPath.Combine(Work, 'lib');
      var Db: string:= TPath.Combine(Work, 'lib.sqlite');
      TDirectory.CreateDirectory(Folder);
      TFile.WriteAllText(TPath.Combine(Folder, 'ListLib.pas'), Format(LIB, [AHelper, ACode]), TEncoding.ASCII);
      TFile.WriteAllText(TPath.Combine(Folder, 'OtherLib.pas'), OTHER, TEncoding.ASCII);
      TFile.WriteAllText(TPath.Combine(Folder, 'ThirdLib.pas'), THIRD, TEncoding.ASCII);
      TFile.WriteAllText(TPath.Combine(Folder, 'AliasLib.pas'), ALIAS, TEncoding.ASCII);
      TFile.WriteAllText(TPath.Combine(Folder, 'AliasFlag.pas'), FLAG, TEncoding.ASCII);
      TDLEngine.Run(['index', Folder, '--db', Db, '--library-db', NO_LIBRARY], Work);
      ALog:= ApplyFix(Work, ARule, nil, Db);
      Result:= TFile.ReadAllText(FixtureIn(TPath.Combine(Work, 'src')));
    finally
      TDLWorkDir.Drop(Work);
    end;
  end;

begin
  var Log: string;
  Assert.Contains(FixedWith('', '', Log), 'Result:= A[1] + B[2];', False, 'the engine said: ' + Log);
  Assert.AreEqual(UNIT_TEXT, FixedWith(HELPER, HELPER_CODE, Log), 'with a helper: ' + Log);
  Assert.Contains(Log, 'a helper of TLibList has a default property of its own');
  var Asked: string:= FixedWith('', '', Log, RULE_NEGATED, ASK_TEXT);
  Assert.Contains(Asked, 'if LibAsk(1) then Writeln(2) else Writeln(1);', False, 'a Boolean of the library: ' + Log);
  Assert.Contains(Asked, 'if LibApi(1) then Writeln(4) else Writeln(3);', False, 'a Boolean of an imported function: ' + Log);
end;

procedure TStyleFixTest.PointerTypeOfAStrangerDecidesNothing;
const
  UNIT_TEXT = 'unit Fixture;'#13#10'interface'#13#10'type'#13#10'  PFlag = ^%s;'#13#10'procedure P(F: PFlag);'#13#10'implementation'#13#10 +
    'procedure P(F: PFlag);'#13#10'begin'#13#10'  if not (F^) then Writeln(1) else Writeln(2);'#13#10'end;'#13#10'end.'#13#10;
  STRANGER = 'unit %s;'#13#10'interface'#13#10'type'#13#10'  PFlag = ^Boolean;'#13#10'implementation'#13#10'end.'#13#10;

  { the unit after a fix beside two strangers, one in front of it in the index and one behind it }
  function FixedFor(const ATarget: string; out ALog: string): string;
  begin
    var Work: string:= NewWork(Format(UNIT_TEXT, [ATarget]));
    var Source: string:= TPath.Combine(Work, 'src');
    try
      for var Name: string in ['AStranger', 'ZStranger'] do
        TFile.WriteAllText(TPath.Combine(Source, Name + '.pas'), Format(STRANGER, [Name]), TEncoding.ASCII);
      ALog:= ApplyFix(Work, RULE_NEGATED);
      Result:= TFile.ReadAllText(FixtureIn(Source));
    finally
      TDLWorkDir.Drop(Work);
    end;
  end;

begin
  var Log: string;
  Assert.AreEqual(Format(UNIT_TEXT, ['Variant']), FixedFor('Variant', Log), 'the engine said: ' + Log);
  Assert.Contains(FixedFor('Boolean', Log), 'if F^ then Writeln(2) else Writeln(1);', False, 'all agree: ' + Log);
end;

procedure TStyleFixTest.EmptyListThatStaysSaysWhy;
begin
  var Work: string:= NewWork(FixtureText(RULE_EMPTY + '~targets.pas'));
  try
    var Log: string:= ApplyFix(Work, RULE_EMPTY);
    for var Why: string in ['Start can take a method reference (TWork)', 'Take can take a method reference (TWork)',
      'the type of a parameter of Put is not known (T)', 'P can take a method reference'] do
      Assert.Contains(Log, RULE_EMPTY + ': possible, not written: ' + Why);
    { a declaration and a call of another name have no fix at all, so no one is offered }
    Assert.Contains(Log, 'fix: 13 certain (applied), 7 possible (declined=2, result-may-differ=5)');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TStyleFixTest.ClassReferenceIsNoFinding;
begin
  var Work: string:= NewWork(FixtureText(RULE_IS_NOT + '~names.pas'));
  try
    { four are fixed, the fifth is a class that no index knows: no fix, also on request }
    var Log: string:= ApplyFix(Work, RULE_IS_NOT, ['--fix-rule', RULE_IS_NOT]);
    Assert.Contains(Log, 'fix: 4 certain (applied), 1 possible (declined=1)');
    Assert.Contains(Log, RULE_IS_NOT + ' not fixed: Exception is not known to be a class');
    Assert.AreEqual(FixtureText(RULE_IS_NOT + '~names.expected'), TFile.ReadAllText(FixtureIn(TPath.Combine(Work, 'src'))));
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TStyleFixTest.MisfitOfBranchesSaysWhy;
begin
  var Work: string:= NewWork(FixtureText(RULE_ARMS + '~types.pas'));
  try
    var Log: string:= ApplyFix(Work, RULE_ARMS);
    for var Why: string in ['tcat and pointer', 'variant and number', 'text and variant', 'ivoice and tvoice', 'text and text', 'string and string', 'pnumber and tcat'] do
      Assert.Contains(Log, RULE_ARMS + ': possible, not written: the branches are not known to fit: ' + Why);
    Assert.Contains(Log, 'dcc32 can stop with an internal error at the cast Pointer(W) in an if expression');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TStyleFixTest.RulesListShowsBothFixable;
begin
  var Work: string:= TDLWorkDir.New(AREA);
  try
    var Json: TJSONValue:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json'], Work).StdOut);
    try
      Assert.IsNotNull(Json, 'rules --json');
      var Rows: TJSONArray:= if Json is TJSONArray then TJSONArray(Json) else Json.GetValue<TJSONArray>('rules');
      var Seen: Integer:= 0;
      for var Row: TJSONValue in Rows do
      begin
        var Id: string:= Row.GetValue<string>('id', '');
        if (Id <> RULE_DEFAULT) and (Id <> RULE_NEGATED) then Continue;
        Inc(Seen);
        Assert.IsTrue(Row.GetValue<Boolean>('fixable', False), Id + ' fixable');
        Assert.AreEqual('auto-guarded', Row.GetValue<string>('fix_tier', ''), Id + ' fix_tier');
      end;
      Assert.AreEqual(2, Seen, 'both rules are listed');
    finally
      Json.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TStyleFixTest);

end.
