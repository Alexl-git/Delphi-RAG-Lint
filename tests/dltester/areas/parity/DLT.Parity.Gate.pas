unit DLT.Parity.Gate;

/// <summary>Area parity: the mechanical parity gate (DTEST-PARITY plan, section 2.4, rules P1, P2, P3, P6,
/// P7 and P8) run against this repo, plus one planted RED control per rule and a positive control.</summary>
/// <remarks>The repo checks read tests\dltester\parity\ and every areas\*\PARITY.tsv / RED.tsv / TWINNED.txt
/// (DLT.Parity.Core) and ask the DUnitX registry of THIS exe (RTTI) whether a mapped Fixture.Test exists.
/// The planted controls build a small fixture root in a scratch folder and a fake registry, so each rule is
/// shown to fire on its own defect and to stay quiet on the clean fixture. P4 and P5 belong to lane GATE-B.
/// Category parity.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Parity.Core;

type
  /// <summary>Answers TDLPTestInfo from the DUnitX fixtures registered in this exe (RTTI).</summary>
  TDLParityRegistry = class
  public
    /// <summary>Looks a Fixture.Test up among the registered [TestFixture] classes.</summary>
    /// <param name="pFixtureTest">ClassName.Method or Unit.ClassName.Method.</param>
    /// <returns>Found / Ignored / Cases (see TDLPTestInfo).</returns>
    class function Lookup(const pFixtureTest: string): TDLPTestInfo;
  end;

  /// <summary>The parity rules against this repo: every rule must report no violation.</summary>
  [TestFixture]
  [Category('parity')]
  TDLParityRepoTest = class
  strict private
    FChecker: TDLParityChecker;
  public
    /// <summary>Loads the gate files of the repo once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the checker.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1: every label of every .labels file maps to a twin test (multiplicity included).</summary>
    [Test] procedure RepoP1Coverage;
    /// <summary>P2: every mapped test is registered in this exe and not ignored.</summary>
    [Test] procedure RepoP2Existence;
    /// <summary>P3: every mapped test has a well-formed RED.tsv row.</summary>
    [Test] procedure RepoP3Red;
    /// <summary>P6: every DELETED runner is gone, kept its labels and has an exe-mode AGREE row.</summary>
    [Test] procedure RepoP6Agree;
    /// <summary>P9: AGREE.tsv holds no duplicate runner key.</summary>
    [Test] procedure RepoP9AgreeUnique;
    /// <summary>P7: tests\ holds no more .ps1 files than PS-COUNT.txt.</summary>
    [Test] procedure RepoP7Ratchet;
    /// <summary>P10: the .ps1 files below tests\ are exactly those of PS-KEEP.txt, each with a reason.</summary>
    [Test] procedure RepoP10KeepList;
    /// <summary>P8: no partial word on a DELETED runner's rows.</summary>
    [Test] procedure RepoP8NoPartialWords;
  end;

  /// <summary>Planted controls: a clean fixture root is green on every rule; each planted defect turns exactly its rule red.</summary>
  [TestFixture]
  [Category('parity')]
  TDLParitySelfTest = class
  strict private
    FRoot: string;
    function Checker: TDLParityChecker;
    procedure Put(const pRel, pText: string);
    procedure Kill(const pRel: string);
  public
    /// <summary>Builds a clean fixture root (see the unit remarks).</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the fixture root.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Positive control: the clean fixture is green on P1, P2, P3, P6, P7 and P8.</summary>
    [Test] procedure CleanFixtureIsGreen;
    /// <summary>P1 RED: a label with no PARITY row.</summary>
    [Test] procedure P1UnmappedLabel;
    /// <summary>P1 RED: a label printed 3 times mapped to one plain test.</summary>
    [Test] procedure P1MultiplicityShort;
    /// <summary>P1 control: the same mapping passes when the test's RED row shows the loop.</summary>
    [Test] procedure P1LoopRedRowSatisfies;
    /// <summary>P2 RED: a mapped test that is not registered.</summary>
    [Test] procedure P2MissingTest;
    /// <summary>P2 RED: a mapped test that is [Ignore]d.</summary>
    [Test] procedure P2IgnoredTest;
    /// <summary>P3 RED: a mapped test without a RED row.</summary>
    [Test] procedure P3NoRedRow;
    /// <summary>P3 RED: a RED row with only two fields.</summary>
    [Test] procedure P3MalformedRedRow;
    /// <summary>P3 RED: a RED row naming an unregistered test.</summary>
    [Test] procedure P3RedRowUnknownTest;
    /// <summary>P6 RED: a DELETED runner still on disk.</summary>
    [Test] procedure P6RunnerStillThere;
    /// <summary>P6 RED: a DELETED runner without an AGREE row.</summary>
    [Test] procedure P6NoAgreeRow;
    /// <summary>P6 RED: an AGREE row from an in-process run.</summary>
    [Test] procedure P6AgreeNotExe;
    /// <summary>P6 RED: an AGREE row whose verdicts differ.</summary>
    [Test] procedure P6AgreeVerdictsDiffer;
    /// <summary>P6 control: both sides KNOWN-RED with the same defect id is an agreement.</summary>
    [Test] procedure P6SameKnownRedAgrees;
    /// <summary>P6 RED: a DELETED runner whose .labels file is missing.</summary>
    [Test] procedure P6LabelsMissing;
    /// <summary>P9 RED: a second AGREE row for the same key and mode.</summary>
    [Test] procedure P9DuplicateAgreeKey;
    /// <summary>P9 control: the same key in another mode is not a duplicate.</summary>
    [Test] procedure P9SameKeyOtherModeIsFine;
    /// <summary>P7 RED: one .ps1 more than PS-COUNT.txt.</summary>
    [Test] procedure P7OneMorePs1;
    /// <summary>P7 RED: PS-COUNT.txt missing.</summary>
    [Test] procedure P7CountFileMissing;
    /// <summary>P10 RED: a stray script, one with another name than run_* too.</summary>
    [Test] procedure P10StrayScript;
    /// <summary>P10 RED: a listed script that is gone.</summary>
    [Test] procedure P10ListedScriptGone;
    /// <summary>P10 RED: a row without a reason.</summary>
    [Test] procedure P10NoReason;
    /// <summary>P10 RED: PS-KEEP.txt missing.</summary>
    [Test] procedure P10ListMissing;
    /// <summary>P8 RED: PARTIAL on a DELETED runner's TWINNED row.</summary>
    [Test] procedure P8PartialOnTwinnedRow;
    /// <summary>P8 RED: EDITOR-ONLY in a PARITY note of a DELETED runner.</summary>
    [Test] procedure P8EditorOnlyNote;
  end;

  /// <summary>The RTTI registry lookup, checked on planted fixtures of this unit.</summary>
  [TestFixture]
  [Category('parity')]
  TDLParityRegistryTest = class
  public
    /// <summary>A registered plain test is found, not ignored, 0 cases.</summary>
    [Test] procedure FindsPlainTest;
    /// <summary>A planted [Ignore]d test is found and reported ignored.</summary>
    [Test] procedure ReportsIgnored;
    /// <summary>A planted test with two [TestCase]s reports 2 cases.</summary>
    [Test] procedure CountsTestCases;
    /// <summary>An unknown method or fixture is not found.</summary>
    [Test] procedure UnknownNotFound;
  end;

  /// <summary>Planted registry entries for TDLParityRegistryTest (an [Ignore]d test and a two-case test).</summary>
  [TestFixture]
  [Category('parity')]
  TDLParityPlantedTest = class
  public
    /// <summary>Planted: ignored on purpose (the registry test reads the attribute).</summary>
    [Test]
    [Ignore('planted RED control of the parity registry lookup')]
    procedure PlantedIgnored;
    /// <summary>Planted: two cases (the registry test counts them).</summary>
    /// <param name="pValue">Any value.</param>
    [Test]
    [TestCase('one', '1')]
    [TestCase('two', '2')]
    procedure PlantedTwoCases(const pValue: Integer);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Rtti,
  System.Generics.Collections,
  DLT.Paths,
  DLT.WorkDir;

const
  KEY_X = 'autodoc__run_x';
  KEY_GONE = 'autodoc__run_gone';
  LABELS_X = 'tests\dltester\parity\labels\autodoc__run_x.labels';
  LABELS_GONE = 'tests\dltester\parity\labels\autodoc__run_gone.labels';
  PARITY_FX = 'tests\dltester\areas\fx\PARITY.tsv';
  RED_FX = 'tests\dltester\areas\fx\RED.tsv';
  TWINNED_FX = 'tests\dltester\areas\fx\TWINNED.txt';
  RUNNER_X = 'tests\autodoc\run_x.ps1';
  RUNNER_GONE = 'tests\autodoc\run_gone.ps1';
  ROW_ONE = KEY_X + #9'label one'#9'TFake.One'#9'exe'#9'auto';
  ROW_LOOP = KEY_X + #9'loop label'#9'TFake.Cases'#9'exe'#9'auto';
  ROW_GONE = KEY_GONE + #9'gone label'#9'TFake.One'#9'exe'#9'auto';
  RED_ONE = 'TFake.One'#9'expected 1 -> 2'#9'Expected 2 but got 1';
  RED_CASES = 'TFake.Cases'#9'expected ok -> bad'#9'Expected bad';
  AGREE_PASS = KEY_GONE + #9'abc123'#9'PASS'#9'PASS'#9'exe';
  TWINNED_GONE = 'run_gone.ps1 -> DLT.Fx.Gone   DELETED 2026-12-09 labels=1 mapped=1';
  CASES_THREE = 3;

var
  GFixtures: TDictionary<string, TRttiInstanceType>;
  GContext: TRttiContext;

function FakeLookup(const pFixtureTest: string): TDLPTestInfo;
begin
  Result:= Default(TDLPTestInfo);
  Result.Found:= SameText(pFixtureTest, 'TFake.One') or SameText(pFixtureTest, 'TFake.Cases') or SameText(pFixtureTest, 'TFake.Ignored');
  Result.Ignored:= SameText(pFixtureTest, 'TFake.Ignored');
  if SameText(pFixtureTest, 'TFake.Cases') then Result.Cases:= CASES_THREE;
end;

function Joined(const pLines: TArray<string>): string;
begin
  Result:= string.Join(#13#10, pLines);
end;

procedure ExpectRed(const pViolations: TArray<string>; const pNeedle, pRule: string);
begin
  var All: string:= Joined(pViolations);
  Assert.IsTrue(Length(pViolations) > 0, pRule + ' stayed green on its planted defect');
  Assert.IsTrue(All.Contains(pNeedle), pRule + ' fired, but not on "' + pNeedle + '":'#13#10 + All);
end;

{ TDLParityRegistry }

class function TDLParityRegistry.Lookup(const pFixtureTest: string): TDLPTestInfo;
begin
  Result:= Default(TDLPTestInfo);
  var Dot: Integer:= pFixtureTest.LastIndexOf('.');
  if Dot <= 0 then Exit;
  var Cls: string:= pFixtureTest.Substring(0, Dot);
  Cls:= Cls.Substring(Cls.LastIndexOf('.') + 1);
  var Meth: string:= pFixtureTest.Substring(Dot + 1);
  if GFixtures = nil then
  begin
    GFixtures:= TDictionary<string, TRttiInstanceType>.Create;
    for var T: TRttiType in GContext.GetTypes do
      if (T is TRttiInstanceType) and (T.GetAttribute(TestFixtureAttribute) <> nil) then
        GFixtures.AddOrSetValue(UpperCase(T.Name), TRttiInstanceType(T));
  end;
  var Fx: TRttiInstanceType;
  if not GFixtures.TryGetValue(UpperCase(Cls), Fx) then Exit;
  var M: TRttiMethod:= Fx.GetMethod(Meth);
  if M = nil then Exit;
  var TA: TCustomAttribute:= M.GetAttribute(TestAttribute);
  if TA = nil then Exit;
  Result.Found:= True;
  Result.Ignored:= (M.GetAttribute(IgnoreAttribute) <> nil) or not TestAttribute(TA).Enabled;
  for var A: TCustomAttribute in M.GetAttributes do
    if A is TestCaseAttribute then Inc(Result.Cases);
  if M.GetAttribute(TestCaseProviderAttribute) <> nil then Result.Cases:= -1;
end;

{ TDLParityRepoTest }

procedure TDLParityRepoTest.SetupFixture;
begin
  FChecker:= TDLParityChecker.Create(TDLPaths.RepoRoot, TDLParityRegistry.Lookup);
end;

procedure TDLParityRepoTest.TearDownFixture;
begin
  FreeAndNil(FChecker);
end;

procedure TDLParityRepoTest.RepoP1Coverage;
begin
  var V: TArray<string>:= FChecker.CheckP1;
  Assert.AreEqual('', Joined(V), 'P1 over ' + IntToStr(Length(FChecker.Keys)) + ' key(s):'#13#10 + Joined(V));
end;

procedure TDLParityRepoTest.RepoP2Existence;
begin
  var V: TArray<string>:= FChecker.CheckP2;
  Assert.AreEqual('', Joined(V), 'P2:'#13#10 + Joined(V));
end;

procedure TDLParityRepoTest.RepoP3Red;
begin
  var V: TArray<string>:= FChecker.CheckP3;
  Assert.AreEqual('', Joined(V), 'P3:'#13#10 + Joined(V));
end;

procedure TDLParityRepoTest.RepoP6Agree;
begin
  var V: TArray<string>:= FChecker.CheckP6;
  Assert.AreEqual('', Joined(V), 'P6:'#13#10 + Joined(V));
end;

procedure TDLParityRepoTest.RepoP9AgreeUnique;
begin
  var V: TArray<string>:= FChecker.CheckP9;
  Assert.AreEqual('', Joined(V), 'P9:'#13#10 + Joined(V));
end;

procedure TDLParityRepoTest.RepoP7Ratchet;
begin
  var V: TArray<string>:= FChecker.CheckP7;
  Assert.AreEqual('', Joined(V), 'P7:'#13#10 + Joined(V));
end;

procedure TDLParityRepoTest.RepoP10KeepList;
begin
  var V: TArray<string>:= FChecker.CheckP10;
  Assert.AreEqual('', Joined(V), 'P10:'#13#10 + Joined(V));
end;

procedure TDLParityRepoTest.RepoP8NoPartialWords;
begin
  var V: TArray<string>:= FChecker.CheckP8;
  Assert.AreEqual('', Joined(V), 'P8:'#13#10 + Joined(V));
end;

{ TDLParitySelfTest }

function TDLParitySelfTest.Checker: TDLParityChecker;
begin
  Result:= TDLParityChecker.Create(FRoot, FakeLookup);
end;

procedure TDLParitySelfTest.Put(const pRel, pText: string);
begin
  var P: string:= TPath.Combine(FRoot, pRel);
  TDirectory.CreateDirectory(ExtractFilePath(P));
  TDLWorkDir.WriteAsciiCrlf(P, pText);
end;

procedure TDLParitySelfTest.Kill(const pRel: string);
begin
  TFile.Delete(TPath.Combine(FRoot, pRel));
end;

procedure TDLParitySelfTest.Setup;
begin
  FRoot:= TDLWorkDir.New('parity-fx');
  Put(LABELS_X, 'label one'#9'static'#9'1'#9#13#10'loop label'#9'runtime'#9'3'#9#13#10);
  Put(LABELS_GONE, 'gone label'#9'static+runtime'#9'1'#9#13#10);
  Put(PARITY_FX, ROW_ONE + #13#10 + ROW_LOOP + #13#10 + ROW_GONE + #13#10);
  Put(RED_FX, RED_ONE + #13#10 + RED_CASES + #13#10);
  Put(TWINNED_FX, 'run_x.ps1 -> DLT.Fx.X'#13#10 + TWINNED_GONE + #13#10);
  Put('tests\dltester\parity\AGREE.tsv', AGREE_PASS + #13#10);
  Put(RUNNER_X, 'Check ''label one'' $true'#13#10);
  Put('tests\dltester\parity\PS-COUNT.txt', '1'#13#10);
  Put(DLP_PSKEEP_FILE, '# path, reason'#13#10 + RUNNER_X + #9'tests a script'#9'ENGINE'#13#10);
end;

procedure TDLParitySelfTest.TearDown;
begin
  TDLWorkDir.Drop(FRoot);
end;

procedure TDLParitySelfTest.CleanFixtureIsGreen;
begin
  var C: TDLParityChecker:= Checker;
  try
    Assert.AreEqual('autodoc__run_gone,autodoc__run_x', string.Join(',', C.Keys), 'fixture keys');
    Assert.AreEqual('', Joined(C.CheckP1), 'P1');
    Assert.AreEqual('', Joined(C.CheckP2), 'P2');
    Assert.AreEqual('', Joined(C.CheckP3), 'P3');
    Assert.AreEqual('', Joined(C.CheckP6), 'P6');
    Assert.AreEqual('', Joined(C.CheckP7), 'P7');
    Assert.AreEqual('', Joined(C.CheckP8), 'P8');
    Assert.AreEqual('', Joined(C.CheckP9), 'P9');
    Assert.AreEqual('', Joined(C.CheckP10), 'P10');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P1UnmappedLabel;
begin
  Put(PARITY_FX, ROW_LOOP + #13#10 + ROW_GONE + #13#10);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP1, 'label one', 'P1');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P1MultiplicityShort;
begin
  Put(PARITY_FX, ROW_ONE + #13#10 + KEY_X + #9'loop label'#9'TFake.One'#9'exe'#9 + #13#10 + ROW_GONE + #13#10);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP1, 'loop label', 'P1');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P1LoopRedRowSatisfies;
begin
  Put(PARITY_FX, ROW_ONE + #13#10 + KEY_X + #9'loop label'#9'TFake.One'#9'exe'#9 + #13#10 + ROW_GONE + #13#10);
  Put(RED_FX, 'TFake.One'#9'loop over 3 fixtures: expected 1 -> 2'#9'Expected 2 but got 1' + #13#10 + RED_CASES + #13#10);
  var C: TDLParityChecker:= Checker;
  try
    Assert.AreEqual('', Joined(C.CheckP1), 'P1 with the loop shown in RED.tsv');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P2MissingTest;
begin
  Put(PARITY_FX, ROW_ONE + #13#10 + ROW_LOOP + #13#10 + KEY_GONE + #9'gone label'#9'TFake.Missing'#9'exe'#9 + #13#10);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP2, 'TFake.Missing', 'P2');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P2IgnoredTest;
begin
  Put(PARITY_FX, ROW_ONE + #13#10 + ROW_LOOP + #13#10 + KEY_GONE + #9'gone label'#9'TFake.Ignored'#9'exe'#9 + #13#10);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP2, 'TFake.Ignored', 'P2');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P3NoRedRow;
begin
  Put(RED_FX, RED_CASES + #13#10);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP3, 'TFake.One', 'P3');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P3MalformedRedRow;
begin
  Put(RED_FX, 'TFake.One'#9'expected 1 -> 2' + #13#10 + RED_CASES + #13#10);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP3, 'TFake.One', 'P3');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P3RedRowUnknownTest;
begin
  Put(RED_FX, RED_ONE + #13#10 + RED_CASES + #13#10 + 'TFake.Nope'#9'a'#9'b' + #13#10);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP3, 'TFake.Nope', 'P3');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P6RunnerStillThere;
begin
  Put(RUNNER_GONE, 'Check ''gone label'' $true'#13#10);
  Put('tests\dltester\parity\PS-COUNT.txt', '2'#13#10);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP6, 'run_gone.ps1', 'P6');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P6NoAgreeRow;
begin
  Kill('tests\dltester\parity\AGREE.tsv');
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP6, KEY_GONE, 'P6');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P6AgreeNotExe;
begin
  Put('tests\dltester\parity\AGREE.tsv', KEY_GONE + #9'abc123'#9'PASS'#9'PASS'#9'none' + #13#10);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP6, KEY_GONE, 'P6');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P6AgreeVerdictsDiffer;
begin
  Put('tests\dltester\parity\AGREE.tsv', KEY_GONE + #9'abc123'#9'PASS'#9'FAIL'#9'exe' + #13#10);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP6, KEY_GONE, 'P6');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P6SameKnownRedAgrees;
begin
  Put('tests\dltester\parity\AGREE.tsv', KEY_GONE + #9'abc123'#9'KNOWN-RED D-17'#9'KNOWN-RED D-17'#9'exe' + #13#10);
  var C: TDLParityChecker:= Checker;
  try
    Assert.AreEqual('', Joined(C.CheckP6), 'P6 with the same KNOWN-RED on both sides');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P6LabelsMissing;
begin
  Kill(LABELS_GONE);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP6, 'run_gone.ps1', 'P6');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P7OneMorePs1;
begin
  Put('tests\other\run_new.ps1', 'Write-Host hi'#13#10);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP7, '2', 'P7');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P7CountFileMissing;
begin
  Kill('tests\dltester\parity\PS-COUNT.txt');
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP7, 'PS-COUNT.txt', 'P7');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P10StrayScript;
begin
  Put('tests\autotest\helper.ps1', 'Write-Host hi'#13#10);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP10, 'tests\autotest\helper.ps1 is not in', 'P10');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P10ListedScriptGone;
begin
  Kill(RUNNER_X);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP10, 'the file is gone', 'P10');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P10NoReason;
begin
  Put(DLP_PSKEEP_FILE, RUNNER_X + #9#9'ENGINE'#13#10);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP10, 'no reason for', 'P10');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P10ListMissing;
begin
  Kill(DLP_PSKEEP_FILE);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP10, 'is missing', 'P10');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P9DuplicateAgreeKey;
begin
  Put('tests\dltester\parity\AGREE.tsv', KEY_GONE + #9'abc123'#9'PASS'#9'PASS'#9'exe' + #13#10 + KEY_GONE + #9'def456'#9'PASS'#9'PASS'#9'exe' + #13#10);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP9, KEY_GONE, 'P9');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P9SameKeyOtherModeIsFine;
begin
  Put('tests\dltester\parity\AGREE.tsv', KEY_GONE + #9'abc123'#9'PASS'#9'PASS'#9'exe' + #13#10 + KEY_GONE + #9'abc123'#9'PASS'#9'PASS'#9'none' + #13#10);
  var C: TDLParityChecker:= Checker;
  try
    Assert.AreEqual('', Joined(C.CheckP9), 'P9');
    Assert.AreEqual('', Joined(C.CheckP10), 'P10');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P8PartialOnTwinnedRow;
begin
  Put(TWINNED_FX, 'run_x.ps1 -> DLT.Fx.X'#13#10 + TWINNED_GONE + ' PARTIAL: dcc arm'#13#10);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP8, 'PARTIAL', 'P8');
  finally
    C.Free;
  end;
end;

procedure TDLParitySelfTest.P8EditorOnlyNote;
begin
  Put(PARITY_FX, ROW_ONE + #13#10 + ROW_LOOP + #13#10 + KEY_GONE + #9'gone label'#9'TFake.One'#9'exe'#9'EDITOR-ONLY arm' + #13#10);
  var C: TDLParityChecker:= Checker;
  try
    ExpectRed(C.CheckP8, 'EDITOR-ONLY', 'P8');
  finally
    C.Free;
  end;
end;

{ TDLParityRegistryTest }

procedure TDLParityRegistryTest.FindsPlainTest;
begin
  var I: TDLPTestInfo:= TDLParityRegistry.Lookup('TDLParitySelfTest.CleanFixtureIsGreen');
  Assert.IsTrue(I.Found, 'found');
  Assert.IsFalse(I.Ignored, 'not ignored');
  Assert.AreEqual(0, I.Cases, 'cases');
  Assert.IsTrue(TDLParityRegistry.Lookup('DLT.Parity.Gate.TDLParitySelfTest.CleanFixtureIsGreen').Found, 'unit-qualified name');
end;

procedure TDLParityRegistryTest.ReportsIgnored;
begin
  var I: TDLPTestInfo:= TDLParityRegistry.Lookup('TDLParityPlantedTest.PlantedIgnored');
  Assert.IsTrue(I.Found, 'found');
  Assert.IsTrue(I.Ignored, 'ignored');
end;

procedure TDLParityRegistryTest.CountsTestCases;
begin
  Assert.AreEqual(2, TDLParityRegistry.Lookup('TDLParityPlantedTest.PlantedTwoCases').Cases, 'cases');
end;

procedure TDLParityRegistryTest.UnknownNotFound;
begin
  Assert.IsFalse(TDLParityRegistry.Lookup('TDLParitySelfTest.NoSuchTest').Found, 'unknown method');
  Assert.IsFalse(TDLParityRegistry.Lookup('TNoSuchFixture.CleanFixtureIsGreen').Found, 'unknown fixture');
  Assert.IsFalse(TDLParityRegistry.Lookup('TDLParitySelfTest.Setup').Found, 'a [Setup] method is not a test');
end;

{ TDLParityPlantedTest }

procedure TDLParityPlantedTest.PlantedIgnored;
begin
  Assert.Fail('planted: never runs (ignored)');
end;

procedure TDLParityPlantedTest.PlantedTwoCases(const pValue: Integer);
begin
  Assert.IsTrue(pValue > 0, 'planted case value');
end;

initialization
  GContext:= TRttiContext.Create;
  TDUnitX.RegisterTestFixture(TDLParityRepoTest);
  TDUnitX.RegisterTestFixture(TDLParitySelfTest);
  TDUnitX.RegisterTestFixture(TDLParityRegistryTest);
  TDUnitX.RegisterTestFixture(TDLParityPlantedTest);

finalization
  GFixtures.Free;

end.
