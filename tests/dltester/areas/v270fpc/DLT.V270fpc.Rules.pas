unit DLT.V270fpc.Rules;

/// <summary>2.7: findings that were wrong, each with the control that the rule still sees the real defect.
/// Rules that read source text do not look inside a multi-line string literal; string-equality-comparison knows a text compared
/// with its own folded form, the codes a routine of the unit answers and a test unit; repeated-string-literal does not count a
/// test unit whatever its file name; side-effect-in-short-circuit accepts a fetch through an out parameter that calls only
/// library routines which leave nothing behind.</summary>
/// <remarks>Spawned engine runs. The multi-line checks take shipped rule fixtures: wrapped whole into a constant they must be
/// silent, and with a hostile constant in front of their code they must report what they report without it.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Checks of the area; every test spawns the engine on its own scratch folder.</summary>
  [TestFixture]
  [Category('v270fpc')]
  TDLV270FpcRulesTest = class
  strict private
    FFx: TC4Fx;
    function Findings(const pUnit, pText, pRule: string): TArray<Integer>;
    function LintWithFault(const pFault: string): TDLProcResult;
    procedure CheckMarked(const pUnit, pRule: string);
  public
    /// <summary>Creates the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A fixture that fires, put whole into a multi-line constant, reports nothing (RED on the base).</summary>
    /// <param name="pRule">The rule.</param>
    /// <param name="pFixture">Its fixture, below tests\.</param>
    [Test]
    [TestCase('rtti', 'rtti-unavailable,lint-project\rtti-unavailable\uRttiObjects.pas')]
    [TestCase('rsa', 'rsa-key-too-short,lint\sonar4\rsa-key-too-short.pas')]
    [TestCase('threadvar', 'threadvar-managed,lint\threadvar-managed.pas')]
    [TestCase('tickcount', 'gettickcount-wraparound,lint\now-for-elapsed-time.pas')]
    [TestCase('threadloop', 'thread-loop-without-terminated,lint\thread-loop-without-terminated.pas')]
    [TestCase('unsorted', 'stringlist-unsorted,lint\stringlist-unsorted.pas')]
    [TestCase('nullcompare', 'null-compare,lint\null-compare.pas')]
    [TestCase('label', 'unused-label,fixtures\v166\r4\file\Labels.pas')]
    [TestCase('hklm', 'registry-hklm-write,lint\registry-hklm-write.pas')]
    [TestCase('order', 'method-order,lint-project\rtti-unavailable\uRttiObjects.pas')]
    procedure MultiLineTextIsNotCode(const pRule, pFixture: string);
    /// <summary>A multi-line constant with an apostrophe, an open brace and code words hides nothing that stands after it.</summary>
    /// <param name="pRule">The rule.</param>
    /// <param name="pFixture">Its fixture, below tests\.</param>
    [Test]
    [TestCase('rtti', 'rtti-unavailable,lint-project\rtti-unavailable\uRttiObjects.pas')]
    [TestCase('rsa', 'rsa-key-too-short,lint\sonar4\rsa-key-too-short.pas')]
    [TestCase('tickcount', 'gettickcount-wraparound,lint\now-for-elapsed-time.pas')]
    [TestCase('threadloop', 'thread-loop-without-terminated,lint\thread-loop-without-terminated.pas')]
    [TestCase('unsorted', 'stringlist-unsorted,lint\stringlist-unsorted.pas')]
    [TestCase('nullcompare', 'null-compare,lint\null-compare.pas')]
    [TestCase('label', 'unused-label,fixtures\v166\r4\file\Labels.pas')]
    [TestCase('hklm', 'registry-hklm-write,lint\registry-hklm-write.pas')]
    procedure CodeAfterMultiLineTextStillReports(const pRule, pFixture: string);
    /// <summary>Marked lines of StrExact.pas: own folded form and answered codes silent (RED on the base), the rest reported.</summary>
    [Test] procedure StringComparisonExactByDesign;
    /// <summary>StrExpect.pas, a test unit, is silent (RED on the base).</summary>
    [Test] procedure StringComparisonInTestUnit;
    /// <summary>Marked lines of SqlConst.pas: a constant of the file spliced into a statement is silent (RED on the base), a
    /// variable or parameter is reported, also behind a constant.</summary>
    [Test] procedure SqlConstantIsNoInput;
    /// <summary>SqlConstCallers.pas: every FIRE line reports (a constant that is written, belongs to another routine or to a class,
    /// or a parameter one caller fills from outside), no NEAR-MISS line does. A MAY-DROP line is left open.</summary>
    [Test] procedure SqlConstantAndCallersKeepInjections;
    /// <summary>`lint FILE` does not call a marker unused when only lint-all evaluates its rule (RED on the base); lint-all does, and
    /// `lint FILE` still judges the marker of a rule it runs.</summary>
    [Test] procedure MarkerOfLintAllRuleIsLeftToLintAll;
    /// <summary>One text typed six times in a DUnitX unit named without `test` is no finding (RED on the base).</summary>
    [Test] procedure RepeatedLiteralInTestUnit;
    /// <summary>Control: the same text six times in a product unit is reported.</summary>
    [Test] procedure RepeatedLiteralInProductUnit;
    /// <summary>HugeLiterals.pas, literals at the ends of their type: the marked lines report and no rule fails on the file
    /// (RED on the base, where the overflow check stops the rule or the whole file).</summary>
    [Test]
    [TestCase('enum', 'enum-explicit-values-no-rtti')]
    [TestCase('consts', 'const-group-enum')]
    [TestCase('loop', 'query-in-loop')]
    [TestCase('stack', 'large-stack-local')]
    [TestCase('counter', 'hand-kept-loop-counter')]
    procedure LiteralsAtTheEndsOfTheirType(const pRule: string);
    /// <summary>rtti-unavailable on an enum with the largest Int64 as a value: the run ends normally and reports the enum (RED on
    /// the base: the project run stopped with an overflow).</summary>
    [Test] procedure EnumWithLargestValueHasNoTypeInfo;
    /// <summary>One failing rule group: the note names its rules, the findings of the other rules are there.</summary>
    [Test] procedure FailingRuleIsNamedAndOthersReport;
    /// <summary>One failing rule of a group: only it is named and without findings; a rule of the same group reports.</summary>
    [Test] procedure FailingRuleKeepsItsGroup;
    /// <summary>Marked lines of FetchUse.pas: the callee that frees only its own store is silent (RED on the base); one that
    /// frees its parameter, calls a virtual library routine, prints, or fills a container it did not make is reported.</summary>
    [Test] procedure FetchThroughOutParameter;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Generics.Collections,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.TwinKit,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4as5.Common,
  DLT.T4fs1.Common,
  DLT.T4bs6.Rcg;

const
  FIX_DIR = 'tests\fixtures\v270\fpc\';
  RULE_STREQ = 'string-equality-comparison';
  RULE_REPEAT = 'repeated-string-literal';
  RULE_SQL = 'sql-injection-concat';
  RULE_SHORT = 'side-effect-in-short-circuit';
  UNIT_HEAD_RX = '(?im)^(\s*unit\s+)[\w.]+(\s*;)';
  HOSTILE = '''''''';

{ The lines pRule reports on pText, saved as unit pUnit, indexed and linted alone. }
function TDLV270FpcRulesTest.Findings(const pUnit, pText, pRule: string): TArray<Integer>;
begin
  FFx.Put(pUnit + '\' + pUnit + '.pas', pText);
  var Db: string:= FFx.P(pUnit + '.sqlite');
  var Ix: TDLProcResult:= TT45.Go(FFx, ['index', FFx.P(pUnit), '--db', Db]);
  Assert.AreEqual(0, Ix.ExitCode, 'index exits 0');
  Result:= nil;
  for var F: TTwinFind in TT3.Finds(FFx, ['lint-all', '--db', Db, '--library-db', 'none', '--rule', pRule]) do
    if SameText(F.Rule, pRule) then Result:= Result + [F.Line];
end;

procedure TDLV270FpcRulesTest.CheckMarked(const pUnit, pRule: string);
begin
  var Text: string:= TFile.ReadAllText(TDLPaths.Repo(FIX_DIR + pUnit + '.pas'));
  var Want: TArray<Integer>:= nil;
  var N: Integer:= 0;
  for var L: string in Text.Split([#10]) do
  begin
    Inc(N);
    if L.Contains('// FIRE ' + pRule) then Want:= Want + [N];
  end;
  Assert.AreEqual(TT6Rcg.Show(Want), TT6Rcg.Show(Findings(pUnit, Text, pRule)));
end;

procedure TDLV270FpcRulesTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v270fpc');
end;

procedure TDLV270FpcRulesTest.TearDownFixture;
begin
  FFx.Free;
end;

{ A shipped fixture as unit pUnit. }
function FixtureAs(const pUnit, pFixture: string): string;
begin
  var Text: string:= TFile.ReadAllText(TDLPaths.Repo('tests\' + pFixture)).Replace(#13#10, #10).Replace(#10, #13#10);
  Result:= TRegEx.Create(UNIT_HEAD_RX).Replace(Text, '${1}' + pUnit + '$2', 1);
end;

procedure TDLV270FpcRulesTest.MultiLineTextIsNotCode(const pRule, pFixture: string);
begin
  var Stem: string:= 'Ml' + pRule.Replace('-', '');
  var Code: string:= FixtureAs(Stem + 'Code', pFixture);
  Assert.IsTrue(Length(Findings(Stem + 'Code', Code, pRule)) > 0, 'control: the fixture itself reports');
  var Quoted: string:= 'unit ' + Stem + ';'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  SAMPLE = ' + HOSTILE + #13#10'    ' +
    Code.TrimRight.Replace(#13#10, #13#10'    ') + #13#10'    ' + HOSTILE + ';'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  Assert.AreEqual(0, Integer(Length(Findings(Stem, Quoted, pRule))), 'findings inside the text');
end;

procedure TDLV270FpcRulesTest.CodeAfterMultiLineTextStillReports(const pRule, pFixture: string);
begin
  var Stem: string:= 'Af' + pRule.Replace('-', '');
  var Code: string:= FixtureAs(Stem, pFixture);
  var Block: TArray<string>:= ['const', '  HOSTILE_TEXT = ' + HOSTILE, '    it''s { open (* begin procedure Broken; var A: Integer;',
    '    ' + HOSTILE + ';', ''];
  var M: TMatch:= TRegEx.Match(Code, '(?im)^implementation[ \t]*\r\n(\s*uses\b[^;]*;[^\r\n]*\r\n)?');
  Assert.IsTrue(M.Success, 'the fixture has an implementation section');
  var At: Integer:= M.Index + M.Length;
  var Before: Integer:= Length(Copy(Code, 1, At - 1).Split([#10])) - 1;
  var Want: TArray<Integer>:= Findings(Stem, Code, pRule);
  Assert.IsTrue(Length(Want) > 0, 'control: the fixture itself reports');
  for var I: Integer:= 0 to High(Want) do
    if Want[I] > Before then Want[I]:= Want[I] + Length(Block);
  Assert.AreEqual(TT6Rcg.Show(Want), TT6Rcg.Show(Findings(Stem, Code.Insert(At - 1, string.Join(#13#10, Block) + #13#10), pRule)));
end;

procedure TDLV270FpcRulesTest.StringComparisonExactByDesign;
begin
  CheckMarked('StrExact', RULE_STREQ);
end;

procedure TDLV270FpcRulesTest.StringComparisonInTestUnit;
begin
  CheckMarked('StrExpect', RULE_STREQ);
end;

procedure TDLV270FpcRulesTest.SqlConstantIsNoInput;
begin
  CheckMarked('SqlConst', RULE_SQL);
end;

procedure TDLV270FpcRulesTest.SqlConstantAndCallersKeepInjections;
const
  CUnit = 'SqlConstCallers';
begin
  var Text: string:= TFile.ReadAllText(TDLPaths.Repo(FIX_DIR + CUnit + '.pas'));
  var Lines: TArray<string>:= Text.Split([#10]);
  var Want: TArray<Integer>:= nil;
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].Contains('// FIRE ' + RULE_SQL) then Want:= Want + [I + 1];
  Assert.IsTrue(Length(Want) > 0, 'the fixture marks no FIRE line');
  var Got: TArray<Integer>:= nil;
  for var Line: Integer in Findings(CUnit, Text, RULE_SQL) do
    if not Lines[Line - 1].Contains('// MAY-DROP') then Got:= Got + [Line];
  Assert.AreEqual(TT6Rcg.Show(Want), TT6Rcg.Show(Got));
end;

procedure TDLV270FpcRulesTest.MarkerOfLintAllRuleIsLeftToLintAll;
const
  CMarkerRule = 'review-marker-unused';
  CRules: array[0..3] of string = (RULE_REPEAT, 'member-could-be-private', 'lock-order-inversion', 'null-compare');

  { The marked rules a run calls unused, comma separated. }
  function Unused(const pArgs: array of string): string;
  begin
    var Named: TArray<string>:= nil;
    for var F: TTwinFind in TT3.Finds(FFx, pArgs) do
      if SameText(F.Rule, CMarkerRule) then
        for var Id: string in CRules do
          if F.Msg.Contains('"' + Id + '"') then Named:= Named + [Id];
    Result:= string.Join(',', Named);
  end;

begin
  var Text: string:= 'unit Markers;'#13#10'interface'#13#10'const'#13#10;
  for var I: Integer:= 0 to High(CRules) do
    Text:= Text + '  C' + IntToStr(I) + ' = ' + IntToStr(I) + ';  // dl:ok ' + CRules[I] + ' -- REVIEWED 2026-12-24: probe'#13#10;
  FFx.Put('markers\Markers.pas', Text + 'implementation'#13#10'end.'#13#10);
  var Db: string:= FFx.P('markers.sqlite');
  Assert.AreEqual(0, TT45.Go(FFx, ['index', FFx.P('markers'), '--db', Db]).ExitCode, 'index exits 0');
  var Enabled: string:= string.Join(',', CRules);
  Assert.AreEqual('null-compare', Unused(['lint', FFx.P('markers\Markers.pas'), '--db', Db, '--library-db', 'none', '--enable', Enabled]), 'lint');
  Assert.AreEqual(Enabled, Unused(['lint-all', '--db', Db, '--library-db', 'none', '--enable', Enabled]), 'lint-all');
end;

{ A unit that types one long text six times. }
function SixTimes(const pUnit, pUses: string): string;
begin
  Result:= 'unit ' + pUnit + ';'#13#10'interface'#13#10 + pUses + 'procedure P;'#13#10'implementation'#13#10 +
    'procedure Show(const S: string);'#13#10'begin'#13#10'end;'#13#10'procedure P;'#13#10'begin'#13#10;
  for var I: Integer:= 1 to 6 do Result:= Result + '  Show(''quarterly balance'');'#13#10;
  Result:= Result + 'end;'#13#10'end.'#13#10;
end;

procedure TDLV270FpcRulesTest.RepeatedLiteralInTestUnit;
begin
  Assert.AreEqual(0, Integer(Length(Findings('RepChecks', SixTimes('RepChecks', 'uses DUnitX.TestFramework;'#13#10), RULE_REPEAT))));
end;

procedure TDLV270FpcRulesTest.RepeatedLiteralInProductUnit;
begin
  Assert.AreEqual(1, Integer(Length(Findings('RepProduct', SixTimes('RepProduct', ''), RULE_REPEAT))));
end;

procedure TDLV270FpcRulesTest.LiteralsAtTheEndsOfTheirType(const pRule: string);
begin
  CheckMarked('HugeLiterals', pRule);
end;

procedure TDLV270FpcRulesTest.EnumWithLargestValueHasNoTypeInfo;
const
  CUnit = 'HugeEnum';
  CDeclLine = 4;  { the rule reports where the enum is declared }
begin
  Assert.AreEqual(TT6Rcg.Show([CDeclLine]), TT6Rcg.Show(Findings(CUnit, string.Join(#13#10, ['unit HugeEnum;', 'interface',
    'type', '  TTop = (tpFirst, tpTop = 9223372036854775807, tpNext);', 'function Info: Pointer;', 'implementation', 'uses',
    '  System.TypInfo;', 'function Info: Pointer;', 'begin', '  Result:= TypeInfo(TTop);', 'end;', 'end.', '']),
    'rtti-unavailable')));
end;

function TDLV270FpcRulesTest.LintWithFault(const pFault: string): TDLProcResult;
const
  CFaultEnv = 'DRAGLINT_TEST_FAULT';
begin
  FFx.Put('fault\HugeLiterals.pas', TFile.ReadAllText(TDLPaths.Repo(FIX_DIR + 'HugeLiterals.pas')));
  var Db: string:= FFx.P('fault.sqlite');
  Assert.AreEqual(0, TT45.Go(FFx, ['index', FFx.P('fault'), '--db', Db]).ExitCode, 'index exits 0');
  SetEnvironmentVariable(CFaultEnv, PChar(pFault));
  try
    Result:= TT45.Go(FFx, ['lint', FFx.P('fault\HugeLiterals.pas'), '--db', Db, '--library-db', 'none', '--json',
      '--enable', 'enum-explicit-values-no-rtti,const-group-enum']);
  finally
    SetEnvironmentVariable(CFaultEnv, nil);
  end;
end;

{ How many rows of the JSON answer are of that rule. }
function RowsOf(const pJson, pRule: string): Integer;
begin
  Result:= 0;
  var Keep: TJSONValue:= nil;
  try
    for var Row: TJSONValue in TT4s1.Rows(pJson, Keep) do
      if TT4s1.Str(Row, 'rule') = pRule then Inc(Result);
  finally
    Keep.Free;
  end;
end;

procedure TDLV270FpcRulesTest.FailingRuleIsNamedAndOthersReport;
begin
  var Res: TDLProcResult:= LintWithFault('ENUMRULES');
  Assert.IsTrue(Res.StdErr.Contains('rules enum-raw-literal, enum-explicit-values-no-rtti, const-group-enum: skipped for HugeLiterals.pas ('),
    'the note names the rules: ' + Res.StdErr);
  Assert.AreEqual(1, RowsOf(Res.StdOut, 'rule-skipped-error'), 'one row says so: ' + Res.StdOut);
  Assert.AreEqual(0, RowsOf(Res.StdOut, 'const-group-enum'), 'the group has no findings');
  Assert.IsTrue(RowsOf(Res.StdOut, 'large-stack-local') > 0, 'another rule still reports');
end;

procedure TDLV270FpcRulesTest.FailingRuleKeepsItsGroup;
begin
  var Res: TDLProcResult:= LintWithFault('enum-explicit-values-no-rtti');
  Assert.IsTrue(Res.StdErr.Contains('rule enum-explicit-values-no-rtti: skipped for HugeLiterals.pas (EInvalidOpException'),
    'the note names the rule: ' + Res.StdErr);
  Assert.AreEqual(1, RowsOf(Res.StdOut, 'rule-skipped-error'), 'one row says so: ' + Res.StdOut);
  Assert.AreEqual(0, RowsOf(Res.StdOut, 'enum-explicit-values-no-rtti'), 'it has no findings');
  Assert.IsTrue(RowsOf(Res.StdOut, 'const-group-enum') > 0, 'a rule of the same group reports');
end;

procedure TDLV270FpcRulesTest.FetchThroughOutParameter;
begin
  FFx.CopyFixture(FIX_DIR + 'fetch', '');
  var Lib: string:= FFx.P('fetchlib.sqlite');
  var Db: string:= FFx.P('fetch.sqlite');
  Assert.AreEqual(0, TT45.Go(FFx, ['index', FFx.P('lib'), '--db', Lib]).ExitCode, 'library index exits 0');
  Assert.AreEqual(0, TT45.Go(FFx, ['index', FFx.P('proj'), '--db', Db, '--library-db', Lib]).ExitCode, 'project index exits 0');
  var Want: TArray<Integer>:= nil;
  var Lines: TArray<string>:= TFile.ReadAllLines(FFx.P('proj\FetchUse.pas'));
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].Contains('// FIRE ' + RULE_SHORT) then Want:= Want + [I + 1];
  var Got: TArray<Integer>:= nil;
  for var F: TTwinFind in TT3.Finds(FFx, ['lint-all', '--db', Db, '--library-db', Lib, '--rule', RULE_SHORT]) do
    if SameText(F.Rule, RULE_SHORT) then Got:= Got + [F.Line];
  TArray.Sort<Integer>(Got); { the rule reports routine by routine, not from top to bottom }
  Assert.AreEqual(TT6Rcg.Show(Want), TT6Rcg.Show(Got));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270FpcRulesTest);

end.
