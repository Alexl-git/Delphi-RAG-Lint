unit DLT.Dlbattery.Harvest;

/// <summary>Unit tests of the parity harvest and auto-matcher (DLB.Parity): runner label extraction
/// (static and runtime), the merge into .labels lines, and the one-to-one label-to-test matcher.</summary>
/// <remarks>DTEST-PARITY plan sections 2.2 and 2.3. Pure text in, records out: no files, no engine.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Label harvest: static Check / Assert-* / Expect-* literals, runtime [PASS]/[FAIL]/[SKIP] lines, merge.</summary>
  [TestFixture]
  [Category('dlbattery')]
  THarvestTests = class
  public
    /// <summary>Check 'literal' with a doubled quote is read; the quote is undoubled.</summary>
    [Test] procedure StaticSingleQuoted;
    /// <summary>Check "..$x..$($o.n).." becomes a template with &lt;*&gt; placeholders.</summary>
    [Test] procedure StaticInterpolated;
    /// <summary>Assert-* and Expect-* first literal arguments are labels too.</summary>
    [Test] procedure StaticAssertExpect;
    /// <summary>The definition function Check($n,$ok) is not a label.</summary>
    [Test] procedure FunctionDefinitionIgnored;
    /// <summary>[PASS] / [FAIL] / [SKIP] lines are read with their status; other lines are not.</summary>
    [Test] procedure RuntimeLines;
    /// <summary>Runtime lines that fit a static template count toward its multiplicity.</summary>
    [Test] procedure MergeTemplateMultiplicity;
    /// <summary>A static label that never printed while a log exists is flagged SKIP-ARM.</summary>
    [Test] procedure MergeStaticNotRunIsSkipArm;
    /// <summary>A runtime-only label is kept with source runtime.</summary>
    [Test] procedure MergeRuntimeOnly;
    /// <summary>A label that printed [FAIL] in the seed run is flagged SEED-FAIL.</summary>
    [Test] procedure MergeFailIsFlagged;
    /// <summary>tests__autodoc__run_doc_cap.ps1.log gives the key autodoc__run_doc_cap.</summary>
    [Test] procedure KeyOfLog;
    /// <summary>A runtime line that is a static label plus a detail suffix counts for that label (the longest prefix wins).</summary>
    [Test] procedure MergeDetailSuffix;
    /// <summary>Bare PASS / FAIL lines (no brackets) are labels too; a detail after two or more blanks is cut; a lone PASS is not a label.</summary>
    [Test] procedure RuntimeBareWords;
    /// <summary>No --log-dir at all is a harvest problem (it would be static-only).</summary>
    [Test] procedure SeedLogNoDirFails;
    /// <summary>A given --log-dir that does not exist is a harvest problem and is named.</summary>
    [Test] procedure SeedLogMissingDirFails;
    /// <summary>An existing folder with no *.ps1.log is a harvest problem.</summary>
    [Test] procedure SeedLogEmptyDirFails;
    /// <summary>Positive control: a folder holding a runner log passes.</summary>
    [Test] procedure SeedLogPresentPasses;
    /// <summary>Plain `ok   label` lines (runners that print only ok / FAIL) are PASS labels; `okay x` and a capital OK are not.</summary>
    [Test] procedure RuntimeOkLines;
    /// <summary>A static Check template is credited by `ok` lines: multiplicity = lines printed, no SKIP-ARM flag.</summary>
    [Test] procedure MergeOkLinesCredited;
    /// <summary>A bracketed [PASS] / [FAIL] with no name is still one check (label "(unnamed)"); a lone bare PASS is not.</summary>
    [Test] procedure RuntimeUnnamedBracket;
    /// <summary>A runner that only builds and runs a .dpr and prints no check lines counts its exit code as ONE check: the last bare PASS / FAIL line.</summary>
    [Test] procedure ExitContractVerdict;
    /// <summary>Run writes the exit-code label for a script with no Check literal and a log with only a verdict; a script with real labels does not get it.</summary>
    [Test] procedure RunUsesExitContract;
    /// <summary>A label with two blanks INSIDE it (run_v156_TSN T-A5: `<file>:0:0  [repo/caption]  <text>`) is not cut at the first double blank: the printed line credits the static label, no runtime-only prefix label appears.</summary>
    [Test] procedure MergeDoubleBlankInsideLabel;
    /// <summary>An ok-line-only runner whose labels start with a variable (run_v156_VCS1: Check "$pTool index ...", `  ok    git index ...`) is credited per tool; a FAIL line with a detail too.</summary>
    [Test] procedure MergeOkLinesLeadingTemplate;
  end;
  /// <summary>Auto-matcher: tokens, twin targets read from a unit, one-to-one assignment.</summary>
  [TestFixture]
  [Category('dlbattery')]
  TMatcherTests = class
  public
    /// <summary>CamelCase and punctuation split into lower-case tokens; stop words dropped.</summary>
    [Test] procedure TokensSplitCamelCase;
    /// <summary>[Test] methods, their summary and the provider case literals become targets.</summary>
    [Test] procedure TargetsFromUnit;
    /// <summary>Each label goes to its own test; a label that fits two tests equally is left unmatched.</summary>
    [Test] procedure OneToOne;
    /// <summary>A label with nothing in common stays unmatched (positive control of the threshold).</summary>
    [Test] procedure BelowThresholdUnmatched;
    /// <summary>A provider case literal equal to the label matches the provider test.</summary>
    [Test] procedure ProviderCaseExact;
    /// <summary>Provider cases given as string CONSTANTS (TC4Registry.Add('Test', [ID_A, ...]) and recorder adds by constant, the shape of every TC4 twin) are read through the constant's value: each label matches the provider test, the registry's test-name argument is not a case.</summary>
    [Test] procedure ProviderCaseConstants;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Parity.Core,
  DLT.Temp,
  DLB.Parity;

const
  UNIT_CONST =
    'type'#13#10 +
    '  [TestFixture]'#13#10 +
    '  TDLGateTest = class'#13#10 +
    '  public'#13#10 +
    '    [SetupFixture] procedure SetupFixture;'#13#10 +
    '    [Test]'#13#10 +
    '    [TestCaseProvider(''DLTC4Checks'')]'#13#10 +
    '    procedure T1GateCheck(const pId: string);'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'const'#13#10 +
    '  ID_S1 = ''S1 ControlChannelEnabledFor names ''''lint --fix'''''';'#13#10 +
    '  ID_P1B = ''P1b shutdown stops it: exit 1 (rolled back), not killed'';'#13#10 +
    '  ID_G1B = ''G1b shutdown stops it: exit 1 (rolled back), not killed'';'#13#10 +
    'procedure TDLGateTest.SetupFixture;'#13#10 +
    'begin'#13#10 +
    '  FRec.Add(ID_S1, True, '''');'#13#10 +
    '  FRec.Add(ID_P1B, True, '''');'#13#10 +
    'end;'#13#10 +
    'initialization'#13#10 +
    '  TC4Registry.Add(''T1GateCheck'', [ID_S1, ID_P1B, ID_G1B]);'#13#10;
  UNIT_TEXT =
    'type'#13#10 +
    '  [TestFixture]'#13#10 +
    '  TDLCapTest = class'#13#10 +
    '  public'#13#10 +
    '    /// <summary>cap: Caller01 shown (first).</summary>'#13#10 +
    '    [Test] procedure Caller01Shown;'#13#10 +
    '    /// <summary>cap: Caller05 shown (last kept).</summary>'#13#10 +
    '    [Test] procedure Caller05Shown;'#13#10 +
    '    /// <summary>json: action = created.</summary>'#13#10 +
    '    [Test]'#13#10 +
    '    procedure JsonActionCreated;'#13#10 +
    '    [SetupFixture] procedure SetupFixture;'#13#10 +
    '  end;'#13#10 +
    '  [TestFixture]'#13#10 +
    '  TDLProvTest = class'#13#10 +
    '  public'#13#10 +
    '    [Test]'#13#10 +
    '    [TestCaseProvider(''P'')]'#13#10 +
    '    procedure Check(const pId: string);'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'procedure TDLProvTest.Setup;'#13#10 +
    'begin'#13#10 +
    '  FRec.Add(''the stray was not even OPENED'', True, '''');'#13#10 +
    'end;'#13#10 +
    'procedure TDLCapTest.Caller01Shown;'#13#10 +
    'begin'#13#10 +
    '  Assert.IsTrue(M(FLine, ''cap_callers\.Caller01\b''), FLine);'#13#10 +
    'end;'#13#10;

function Has(const pArr: TArray<string>; const pItem: string): Boolean;
begin
  for var S: string in pArr do
    if S = pItem then Exit(True);
  Result:= False;
end;

function LabelOf(const pLabels: TArray<TDLPLabel>; const pText: string; out pLabel: TDLPLabel): Boolean;
begin
  pLabel:= Default(TDLPLabel);
  for var L: TDLPLabel in pLabels do
    if L.Text = pText then
    begin
      pLabel:= L;
      Exit(True);
    end;
  Result:= False;
end;

{ THarvestTests }

procedure THarvestTests.StaticSingleQuoted;
begin
  var S: TArray<string>:= TDLBHarvest.StaticLabels('Check ''preview: a "Called from:" line'' ($x)'#13#10'Check ''it''''s ok'' $true'#13#10);
  Assert.AreEqual('preview: a "Called from:" line|it''s ok', string.Join('|', S));
end;

procedure THarvestTests.StaticInterpolated;
begin
  var S: TArray<string>:= TDLBHarvest.StaticLabels('Check "fixture $f ok" $true'#13#10'Check "x $($o.n) y" $true'#13#10);
  Assert.AreEqual('fixture <*> ok|x <*> y', string.Join('|', S));
end;

procedure THarvestTests.StaticAssertExpect;
begin
  var S: TArray<string>:= TDLBHarvest.StaticLabels('Assert-True ''one ok'' $x'#13#10'Expect-Equal "two" 1 1'#13#10);
  Assert.IsTrue(Has(S, 'one ok'), 'got [' + string.Join('|', S) + ']');
  Assert.IsTrue(Has(S, 'two'), string.Join('|', S));
end;

procedure THarvestTests.FunctionDefinitionIgnored;
begin
  var S: TArray<string>:= TDLBHarvest.StaticLabels('function Check($n,$ok){ Write-Host $n }'#13#10);
  Assert.AreEqual(0, Integer(Length(S)), string.Join('|', S));
end;

procedure THarvestTests.RuntimeLines;
begin
  var R: TArray<TDLBRuntimeLine>:= TDLBHarvest.RuntimeLabels('[PASS] a'#13#10'  [FAIL] b  '#13#10'[SKIP] c'#13#10'PASS'#13#10'junk [PASS] d'#13#10);
  Assert.AreEqual(3, Integer(Length(R)), 'lines');
  Assert.AreEqual('a', R[0].Text);
  Assert.AreEqual('FAIL', R[1].Status);
  Assert.AreEqual('b', R[1].Text);
  Assert.AreEqual('SKIP', R[2].Status);
end;

procedure THarvestTests.MergeTemplateMultiplicity;
begin
  var L: TArray<TDLPLabel>:= TDLBHarvest.Merge(['fixture <*> ok'],
    TDLBHarvest.RuntimeLabels('[PASS] fixture a.pas ok'#13#10'[PASS] fixture b.pas ok'#13#10), True);
  Assert.AreEqual(1, Integer(Length(L)), 'one label');
  Assert.AreEqual('fixture <*> ok', L[0].Text);
  Assert.AreEqual(2, L[0].Multiplicity, 'multiplicity');
  Assert.AreEqual('static+runtime', L[0].Source);
end;

procedure THarvestTests.MergeStaticNotRunIsSkipArm;
begin
  var L: TArray<TDLPLabel>:= TDLBHarvest.Merge(['ran', 'never ran'], TDLBHarvest.RuntimeLabels('[PASS] ran'#13#10), True);
  var X: TDLPLabel;
  Assert.IsTrue(LabelOf(L, 'never ran', X), 'kept');
  Assert.IsTrue(X.Flags.StartsWith('SKIP-ARM'), X.Flags);
  Assert.IsTrue(LabelOf(L, 'ran', X), 'ran kept');
  Assert.AreEqual('', X.Flags, 'ran has no flag');
end;

procedure THarvestTests.MergeRuntimeOnly;
begin
  var L: TArray<TDLPLabel>:= TDLBHarvest.Merge([], TDLBHarvest.RuntimeLabels('[PASS] only at run time'#13#10), True);
  var X: TDLPLabel;
  Assert.IsTrue(LabelOf(L, 'only at run time', X), 'kept');
  Assert.AreEqual('runtime', X.Source);
end;

procedure THarvestTests.MergeFailIsFlagged;
begin
  var L: TArray<TDLPLabel>:= TDLBHarvest.Merge(['b'], TDLBHarvest.RuntimeLabels('[FAIL] b'#13#10), True);
  Assert.IsTrue(L[0].Flags.Contains('SEED-FAIL'), L[0].Flags);
end;

procedure THarvestTests.KeyOfLog;
begin
  Assert.AreEqual('autodoc__run_doc_cap', TDLBHarvest.KeyOfLog('tests__autodoc__run_doc_cap.ps1.log'));
  Assert.AreEqual('run_top', TDLBHarvest.KeyOfLog('tests__run_top.ps1.log'));
end;

procedure THarvestTests.MergeDetailSuffix;
begin
  var L: TArray<TDLPLabel>:= TDLBHarvest.Merge(['and it is MARKED', 'and it is MARKED unverified', 'fixture <*> ok'],
    TDLBHarvest.RuntimeLabels('[PASS] and it is MARKED unverified x.Beta (unverified)'#13#10'[PASS] fixture a ok count=3'#13#10), True);
  Assert.AreEqual(3, Integer(Length(L)), 'no runtime-only duplicate');
  Assert.AreEqual(1, L[1].Multiplicity, 'longest prefix');
  Assert.AreEqual('static+runtime', L[1].Source);
  Assert.AreEqual('static', L[0].Source, 'shorter prefix not credited');
  Assert.AreEqual('static+runtime', L[2].Source, 'template prefix');
end;

procedure THarvestTests.RuntimeBareWords;
begin
  var R: TArray<TDLBRuntimeLine>:= TDLBHarvest.RuntimeLabels('  PASS  fixture indexed  Done. Files: 1'#13#10'FAIL IR2 config B gets the default'#13#10'PASS'#13#10'PASSED all'#13#10);
  Assert.AreEqual(2, Integer(Length(R)), 'lines');
  Assert.AreEqual('fixture indexed', R[0].Text);
  Assert.AreEqual('FAIL', R[1].Status);
  Assert.AreEqual('IR2 config B gets the default', R[1].Text);
end;

procedure THarvestTests.SeedLogNoDirFails;
begin
  Assert.IsNotEmpty(TDLBHarvest.SeedLogProblem(nil), 'no --log-dir must be refused');
end;

procedure THarvestTests.SeedLogMissingDirFails;
begin
  var Gone: string:= TPath.Combine(TDLTemp.NewTestDir('Dlbattery', 'harvest'), 'dlb-seed-gone-' + TGUID.NewGuid.ToString);
  var Why: string:= TDLBHarvest.SeedLogProblem([Gone]);
  Assert.IsTrue(Why.Contains(Gone), 'names the missing folder: [' + Why + ']');
end;

procedure THarvestTests.SeedLogEmptyDirFails;
begin
  var D: string:= TPath.Combine(TDLTemp.NewTestDir('Dlbattery', 'harvest'), 'dlb-seed-empty-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(D);
  try
    Assert.IsNotEmpty(TDLBHarvest.SeedLogProblem([D]), 'a folder with no *.ps1.log must be refused');
  finally
    TDirectory.Delete(D, True);
  end;
end;

procedure THarvestTests.SeedLogPresentPasses;
begin
  var D: string:= TPath.Combine(TDLTemp.NewTestDir('Dlbattery', 'harvest'), 'dlb-seed-ok-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(D);
  try
    TFile.WriteAllText(TPath.Combine(D, 'tests__autotest__run_x.ps1.log'), '[PASS] a'#13#10, TEncoding.ASCII);
    Assert.AreEqual('', TDLBHarvest.SeedLogProblem([D]), 'a folder with a runner log is fine');
  finally
    TDirectory.Delete(D, True);
  end;
end;

procedure THarvestTests.RuntimeOkLines;
begin
  var R: TArray<TDLBRuntimeLine>:= TDLBHarvest.RuntimeLabels('  ok   help lists repo gen-orm'#13#10'  FAIL README names x  detail'#13#10'okay fine'#13#10'  OK shouting'#13#10'  ok'#13#10);
  Assert.AreEqual(2, Integer(Length(R)), 'only ok <label> and FAIL lines');
  Assert.AreEqual('PASS', R[0].Status);
  Assert.AreEqual('help lists repo gen-orm', R[0].Text);
  Assert.AreEqual('FAIL', R[1].Status);
end;

procedure THarvestTests.MergeOkLinesCredited;
begin
  var L: TArray<TDLPLabel>:= TDLBHarvest.Merge(['help lists repo <*>'],
    TDLBHarvest.RuntimeLabels('  ok   help lists repo gen-orm'#13#10'  ok   help lists repo update-orm'#13#10), True);
  Assert.AreEqual(1, Integer(Length(L)), 'one label');
  Assert.AreEqual(2, L[0].Multiplicity, 'multiplicity');
  Assert.AreEqual('', L[0].Flags, 'printed, so no SKIP-ARM');
end;

procedure THarvestTests.RuntimeUnnamedBracket;
begin
  var R: TArray<TDLBRuntimeLine>:= TDLBHarvest.RuntimeLabels('  [PASS] '#13#10'  [PASS]'#13#10'  [PASS] ()'#13#10'PASS'#13#10);
  Assert.AreEqual(3, Integer(Length(R)), 'three bracketed lines, the lone PASS is not one');
  Assert.AreEqual('(unnamed)', R[0].Text);
  Assert.AreEqual('(unnamed)', R[1].Text);
  Assert.AreEqual('()', R[2].Text);
end;

procedure THarvestTests.ExitContractVerdict;
begin
  var R: TArray<TDLBRuntimeLine>:= TDLBHarvest.ExitContract('compiling'#13#10'all passed'#13#10'PASS'#13#10);
  Assert.AreEqual(1, Integer(Length(R)), 'one check');
  Assert.AreEqual('PASS', R[0].Status);
  Assert.AreEqual('runner exit code 0', R[0].Text);
  R:= TDLBHarvest.ExitContract('2 FAILED'#13#10'FAIL'#13#10);
  Assert.AreEqual('FAIL', R[0].Status, 'a FAIL verdict');
  Assert.AreEqual(0, Integer(Length(TDLBHarvest.ExitContract('no verdict line'#13#10))), 'no verdict, no check');
end;

procedure THarvestTests.RunUsesExitContract;
begin
  var D: string:= TPath.Combine(TDLTemp.NewTestDir('Dlbattery', 'harvest'), 'dlb-exitc-' + TGUID.NewGuid.ToString);
  var Tests: string:= TPath.Combine(D, 'tests\autotest');
  var Logs: string:= TPath.Combine(D, 'logs');
  var Outd: string:= TPath.Combine(D, 'out');
  TDirectory.CreateDirectory(Tests);
  TDirectory.CreateDirectory(Logs);
  try
    TFile.WriteAllText(TPath.Combine(Tests, 'run_dpronly.ps1'), '& $exe'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Tests, 'run_checks.ps1'), 'Check ''one'' $true'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Logs, 'tests__autotest__run_dpronly.ps1.log'), 'all passed'#13#10'PASS'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Logs, 'tests__autotest__run_checks.ps1.log'), '  ok   one'#13#10'PASS'#13#10, TEncoding.ASCII);
    var St: TDLBHarvestStats:= TDLBHarvest.Run(D, [Logs], Outd);
    Assert.AreEqual(0, St.Empty, 'neither runner is empty');
    Assert.IsTrue(TFile.ReadAllText(TPath.Combine(Outd, 'autotest__run_dpronly.labels')).Contains('runner exit code 0'), 'exit-code label');
    Assert.IsFalse(TFile.ReadAllText(TPath.Combine(Outd, 'autotest__run_checks.labels')).Contains('runner exit code 0'), 'real labels win');
  finally
    TDirectory.Delete(D, True);
  end;
end;
procedure THarvestTests.MergeDoubleBlankInsideLabel;
begin
  var St: TArray<string>:= TDLBHarvest.StaticLabels('Check ''T-A5 text line: <file>:0:0  [repo/caption]  <text> -> C.N place=repository'' ($ok) "d"');
  var L: TArray<TDLPLabel>:= TDLBHarvest.Merge(St,
    TDLBHarvest.RuntimeLabels('  PASS  T-A5 text line: <file>:0:0  [repo/caption]  <text> -> C.N place=repository'#13#10 +
      '  FAIL  T-A5 text line: <file>:0:0  [repo/caption]  <text> -> C.N place=repository  (got x | y)'#13#10), True);
  Assert.AreEqual(1, Integer(Length(L)), 'no runtime-only prefix label: ' + L[High(L)].Text);
  Assert.AreEqual('static+runtime', L[0].Source);
  Assert.AreEqual(2, L[0].Multiplicity, 'both printed lines credited');
end;

procedure THarvestTests.MergeOkLinesLeadingTemplate;
begin
  var St: TArray<string>:= TDLBHarvest.StaticLabels('function Check([string]$pName, [bool]$pOk) { }'#13#10 +
    'Check "$pTool index of the working copy" ($ix.Code -eq 0) "exit $($ix.Code)"'#13#10 +
    'Check "hg a revset naming two changesets: exit 2, not the first one" ($r.Code -eq 2)'#13#10);
  var L: TArray<TDLPLabel>:= TDLBHarvest.Merge(St,
    TDLBHarvest.RuntimeLabels('-- git --'#13#10'  ok    git index of the working copy'#13#10'-- hg --'#13#10 +
      '  FAIL  hg index of the working copy  exit 1'#13#10'  ok    hg a revset naming two changesets: exit 2, not the first one'#13#10), True);
  Assert.AreEqual(2, Integer(Length(L)), 'labels: ' + L[High(L)].Text);
  Assert.AreEqual(2, L[0].Multiplicity, 'git and hg');
  Assert.AreEqual('SEED-FAIL', L[0].Flags);
  Assert.AreEqual('', L[1].Flags);
end;

{ TMatcherTests }
procedure TMatcherTests.TokensSplitCamelCase;
begin
  var T: TArray<string>:= TDLBMatcher.Tokens('PreviewHasCalledFrom: the JSON_action');
  Assert.IsTrue(Has(T, 'preview') and Has(T, 'called') and Has(T, 'json') and Has(T, 'action'), string.Join('|', T));
  Assert.IsFalse(Has(T, 'the'), 'stop word');
end;

procedure TMatcherTests.TargetsFromUnit;
begin
  var T: TArray<TDLBTarget>:= TDLBMatcher.Targets(UNIT_TEXT);
  var Names: TArray<string>;
  for var X: TDLBTarget in T do Names:= Names + [X.FixtureTest];
  Assert.IsTrue(Has(Names, 'TDLCapTest.Caller01Shown'), string.Join('|', Names));
  Assert.IsTrue(Has(Names, 'TDLCapTest.JsonActionCreated'), string.Join('|', Names));
  Assert.IsTrue(Has(Names, 'TDLProvTest.Check'), string.Join('|', Names));
  Assert.IsFalse(Has(Names, 'TDLCapTest.SetupFixture'), 'SetupFixture is not a test');
end;

procedure TMatcherTests.OneToOne;
begin
  var Un: TArray<string>;
  var M: TArray<TDLBMatch>:= TDLBMatcher.MatchOneToOne(
    ['cap: Caller01 shown (first)', 'json: action = created', 'cap: caller shown'],
    TDLBMatcher.Targets(UNIT_TEXT), Un);
  var Got: TArray<string>;
  for var X: TDLBMatch in M do Got:= Got + [X.LabelText + '=' + X.FixtureTest];
  Assert.IsTrue(Has(Got, 'cap: Caller01 shown (first)=TDLCapTest.Caller01Shown'), string.Join('|', Got));
  Assert.IsTrue(Has(Got, 'json: action = created=TDLCapTest.JsonActionCreated'), string.Join('|', Got));
  Assert.IsTrue(Has(Un, 'cap: caller shown'), 'ambiguous label left for the lane: ' + string.Join('|', Un) + ' got ' + string.Join('|', Got));
end;

procedure TMatcherTests.BelowThresholdUnmatched;
begin
  var Un: TArray<string>;
  var M: TArray<TDLBMatch>:= TDLBMatcher.MatchOneToOne(['zebra crossing quietly'], TDLBMatcher.Targets(UNIT_TEXT), Un);
  Assert.AreEqual(0, Integer(Length(M)), 'no match');
  Assert.AreEqual('zebra crossing quietly', string.Join('|', Un));
end;

procedure TMatcherTests.ProviderCaseExact;
begin
  var Un: TArray<string>;
  var M: TArray<TDLBMatch>:= TDLBMatcher.MatchOneToOne(['the stray was not even OPENED'], TDLBMatcher.Targets(UNIT_TEXT), Un);
  Assert.AreEqual(1, Integer(Length(M)), 'matched: ' + string.Join('|', Un));
  Assert.AreEqual('TDLProvTest.Check', M[0].FixtureTest);
end;

procedure TMatcherTests.ProviderCaseConstants;
begin
  var Un: TArray<string>;
  var Labels: TArray<string>:= ['S1 ControlChannelEnabledFor names ''lint --fix''',
    'P1b shutdown stops it: exit 1 (rolled back), not killed', 'G1b shutdown stops it: exit 1 (rolled back), not killed'];
  var M: TArray<TDLBMatch>:= TDLBMatcher.MatchOneToOne(Labels, TDLBMatcher.Targets(UNIT_CONST), Un);
  Assert.AreEqual(Integer(Length(Labels)), Integer(Length(M)), 'unmatched: ' + string.Join('|', Un));
  for var X: TDLBMatch in M do
    Assert.AreEqual('TDLGateTest.T1GateCheck', X.FixtureTest, X.LabelText);
  for var T: TDLBTarget in TDLBMatcher.Targets(UNIT_CONST) do
    Assert.AreNotEqual('T1GateCheck', T.CaseLabel, 'the registry test-name argument is not a case');
end;

initialization
  TDUnitX.RegisterTestFixture(THarvestTests);
  TDUnitX.RegisterTestFixture(TMatcherTests);

end.
