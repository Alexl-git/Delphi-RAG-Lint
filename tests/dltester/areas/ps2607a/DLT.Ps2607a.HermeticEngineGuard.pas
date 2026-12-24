unit DLT.Ps2607a.HermeticEngineGuard;

/// <summary>Twin of run_hermetic_engine_guard.ps1 (1.52 HG1, static: no engine is run). A PowerShell guard that takes -Exe and relies on an ABSENT manifest ("no / without / absent ... drag-lint.json | manifest") must call Get-HermeticEngine (tests\autotest\lib\HermeticEngine.ps1), because a machine drag-lint.json beside the exe outranks its fixtures (H1, H2, controls P1, P2); no list, skipped.lst or fixture comment names a retired runner as if it were live (N1, N2, N4, controls N3, N5).</summary>
/// <remarks>All 9 checks the runner prints, one test case each (the ids are the runner's messages), plus H2c, a control for H2. The runner's C1 loop is left out: the three runners it names are retired, so it printed nothing. It also is the B27 check of run_v152_BK-TOOLING.ps1 (that runner only asked for this guard's exit code). RATCHET: a new flagged guard fails H1 until it calls Get-HermeticEngine or is reviewed into REPORTED with a one-line reason. Only scratch folders are written. Category ps2607a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_hermetic_engine_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2607a')]
  TDLPs2607aHermeticEngineGuardTest = class
  strict private
    FRec: TS8Rec;
    procedure CheckTree;
    procedure CheckFlagControls;
    procedure CheckNameControls;  // dl:ok feature-envy@d43a -- REVIEWED 2026-12-23 PS26-07A: test arrangement by design: the control writes its fixture files through the scratch folder helper TC4Fx and records two verdicts
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]  // dl:ok repeated-string-literal@5cbb -- REVIEWED 2026-12-23 PS26-07A: the DUnitX provider name every DLTester twin writes in its own attribute; the areas stay independent
    procedure T1HermeticEngineGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T2c4.Common;

const
  ID_H1 = 'H1 no unreviewed guard relies on an absent manifest without Get-HermeticEngine';
  ID_H2 = 'H2 every reported guard is still flagged (list stays honest)';
  ID_H2C = 'H2c CONTROL a live reported guard that is no longer flagged is stale; a flagged one and a retired one are not';
  ID_P1 = 'P1 POSITIVE CONTROL fixture without the call is flagged';
  ID_P2 = 'P2 CONTROL fixture with the call / without the phrase is not flagged';
  ID_N1 = 'N1 every runner named in the Reported list exists';
  ID_N2 = 'N2 every runner named in a skipped.lst exists';
  ID_N3 = 'N3 POSITIVE CONTROL a planted missing runner name is reported, a present one and a DLTester entry are not';
  ID_N4 = 'N4 no fixture comment names a retired runner as if it were live';
  ID_N5 = 'N5 POSITIVE CONTROL a planted bare dead runner name in a fixture comment is reported; a live one and a "retired runner" one are not';
  /// <summary>Guards reviewed as not needing Get-HermeticEngine: a runner file name (run_x.ps1), or 'DLTester DLT.Unit' for the twin that took it over.</summary>
  REPORTED: array[0..1] of string = (
    'DLTester DLT.T4gs3.RunFlagVerbMap',    // names '--no-manifest' in its no-TArgs-field flag list; source scan + --help only (help text reads no config)
    'DLTester DLT.T170a.LintDisablePrunes'  // the phrase is a comment saying the ratio no longer depends on the exe-side drag-lint.json
  );
  MAX_SHOWN = 8;

/// <summary>The pReported runner files that exist below pRoot but are not in pFlagged any more (a retired one cannot be flagged and is not stale).</summary>
function StaleReported(const pReported, pFlagged: TArray<string>; const pRoot: string): TArray<string>;
begin
  Result:= nil;
  for var Name: string in TTwinKit.Minus(pReported, pFlagged) do
    if Name.StartsWith('run_') and (Length(TDirectory.GetFiles(pRoot, Name, TSearchOption.soAllDirectories)) > 0) then  // dl:ok taint-path-traversal@16c9 -- REVIEWED 2026-12-23 PS26-07A: test harness reads the repo named by DLTESTER_REPO (the tester own repo root); no untrusted input
      Result:= Result + [Name];
end;

/// <summary>The run_*.ps1 names below pRoot that take [string]$Exe, speak of an absent manifest and do not call Get-HermeticEngine.</summary>
function FlaggedGuards(const pRoot: string): TArray<string>;
begin
  Result:= nil;
  var ExeParam: TRegEx:= TRegEx.Create('\[string\]\s*\$Exe\b', [roIgnoreCase]);
  var Phrase: TRegEx:= TRegEx.Create('\b(no|without|absent)\b[^\r\n]{0,30}(drag-lint\.json|manifest)', [roIgnoreCase]);
  for var F: string in TDirectory.GetFiles(pRoot, 'run_*.ps1', TSearchOption.soAllDirectories) do  // dl:ok taint-path-traversal@1074 -- REVIEWED 2026-12-23 PS26-07A: test harness reads the repo named by DLTESTER_REPO (the tester own repo root); no untrusted input
  begin
    var T: string:= TFile.ReadAllText(F, TEncoding.ANSI);
    if ExeParam.IsMatch(T) and Phrase.IsMatch(T) and not ContainsText(T, 'Get-HermeticEngine') then
      Result:= Result + [ExtractFileName(F)];
  end;
end;

/// <summary>The runner names of pNames (with or without .ps1) that no .ps1 below pRoot has; a 'DLTester DLT.x' entry or a prose row names no runner.</summary>
function MissingRunnerNames(const pNames: TArray<string>; const pRoot: string): TArray<string>;
begin
  Result:= nil;
  var Runner: TRegEx:= TRegEx.Create('^run_[A-Za-z0-9_\-]+(\.ps1)?$', [roIgnoreCase]);
  var Have: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var F: string in TDirectory.GetFiles(pRoot, '*.ps1', TSearchOption.soAllDirectories) do  // dl:ok taint-path-traversal@2118 -- REVIEWED 2026-12-23 PS26-07A: test harness reads the repo named by DLTESTER_REPO (the tester own repo root); no untrusted input
      Have.AddOrSetValue(LowerCase(ExtractFileName(F)), True);
    for var N: string in pNames do
    begin
      var Leaf: string:= N.Trim;
      if not Runner.IsMatch(Leaf) then
        Continue;
      if not EndsText('.ps1', Leaf) then
        Leaf:= Leaf + '.ps1';
      if not Have.ContainsKey(LowerCase(Leaf)) then
        Result:= Result + [Leaf];
    end;
  finally
    Have.Free;
  end;
end;

/// <summary>The first column of every skipped.lst row below pAreas (a row means "this runner still exists and was left PowerShell").</summary>
function SkippedNames(const pAreas: string): TArray<string>;
begin
  Result:= nil;
  for var F: string in TDirectory.GetFiles(pAreas, 'skipped.lst', TSearchOption.soAllDirectories) do  // dl:ok taint-path-traversal@68e8 -- REVIEWED 2026-12-23 PS26-07A: test harness reads the repo named by DLTESTER_REPO (the tester own repo root); no untrusted input
    for var L: string in TFile.ReadAllLines(F, TEncoding.ANSI) do
      if (L.Trim <> '') and not StartsText('#', L.Trim) and not StartsText('(', L.Trim) then
        Result:= Result + [L.Split([#9])[0]];
end;

/// <summary>Base names (lower case) of every run_* script (.ps1, .bat, .cmd) below pRoot. The caller frees the dictionary.</summary>
function LiveRunners(const pRoot: string): TDictionary<string, Boolean>;
begin
  Result:= TDictionary<string, Boolean>.Create;
  for var F: string in TDirectory.GetFiles(pRoot, 'run_*', TSearchOption.soAllDirectories) do  // dl:ok taint-path-traversal@fc5c -- REVIEWED 2026-12-23 PS26-07A: test harness reads the repo named by DLTESTER_REPO (the tester own repo root); no untrusted input
    if MatchText(ExtractFileExt(F), ['.ps1', '.bat', '.cmd']) then
      Result.AddOrSetValue(LowerCase(TPath.GetFileNameWithoutExtension(F)), True);
end;

/// <summary>'file:runner' for every comment line of the Pascal / SQL fixtures below pFixRoot that names a run_* script not found below pRoot, unless the text reads "retired runner run_x".</summary>
function StaleFixtureNames(const pFixRoot, pRoot: string): TArray<string>;
begin
  Result:= nil;
  var Comment: TRegEx:= TRegEx.Create('(\{|//|\(\*|^\s*--)');
  var Token: TRegEx:= TRegEx.Create('(?<!retired runner )\b(run_[A-Za-z0-9_]+(?:-[A-Za-z0-9]+)*)(?:\.ps1|\.bat|\.cmd)?');
  var Live: TDictionary<string, Boolean>:= LiveRunners(pRoot);
  try
    for var F: string in TDirectory.GetFiles(pFixRoot, '*', TSearchOption.soAllDirectories) do  // dl:ok taint-path-traversal@1292 -- REVIEWED 2026-12-23 PS26-07A: test harness reads the repo named by DLTESTER_REPO (the tester own repo root); no untrusted input
      if MatchText(ExtractFileExt(F), ['.pas', '.dpr', '.inc', '.sql']) then
        for var L: string in TFile.ReadAllLines(F, TEncoding.ANSI) do
          if L.Contains('run_') and Comment.IsMatch(L) then
            for var M: TMatch in Token.Matches(L) do
            begin
              var N: string:= M.Groups[1].Value;
              if not Live.ContainsKey(LowerCase(N)) and not Live.ContainsKey(LowerCase(N.Split(['-'])[0])) then
                Result:= Result + [ExtractFileName(F) + ':' + N];
            end;
  finally
    Live.Free;
  end;
end;

/// <summary>'label=[a,b]', the runner's detail text (at most MAX_SHOWN names).</summary>
function Shown(const pLabel: string; const pNames: TArray<string>): string;
begin
  Result:= Format('%s=%d [%s]', [pLabel, Length(pNames), string.Join(',', Copy(pNames, 0, MAX_SHOWN))]);
end;

procedure TDLPs2607aHermeticEngineGuardTest.CheckTree;
begin
  var Root: string:= TDLPaths.Repo('tests');
  var Reviewed: TArray<string>:= nil;
  for var R: string in REPORTED do
    Reviewed:= Reviewed + [R];
  var Flagged: TArray<string>:= FlaggedGuards(Root);
  var Fresh: TArray<string>:= TTwinKit.Minus(Flagged, Reviewed);
  FRec.Add(ID_H1, Length(Fresh) = 0, Shown('flagged-new', Fresh));
  var Stale: TArray<string>:= StaleReported(Reviewed, Flagged, Root);
  FRec.Add(ID_H2, Length(Stale) = 0, Shown('no-longer-flagged', Stale));
  var MissReported: TArray<string>:= MissingRunnerNames(Reviewed, Root);
  FRec.Add(ID_N1, Length(MissReported) = 0, Shown('missing', MissReported));
  var MissSkipped: TArray<string>:= MissingRunnerNames(SkippedNames(TPath.Combine(Root, 'dltester\areas')), Root);
  FRec.Add(ID_N2, Length(MissSkipped) = 0, Shown('missing', MissSkipped));
  var StaleFx: TArray<string>:= StaleFixtureNames(TPath.Combine(Root, 'fixtures'), Root);
  FRec.Add(ID_N4, Length(StaleFx) = 0, Shown('stale', StaleFx));
end;

procedure TDLPs2607aHermeticEngineGuardTest.CheckFlagControls;
begin
  var Fx: TC4Fx:= TC4Fx.Create('ps2607a-flag');
  try
    Fx.Put('run_bad.ps1', 'param([string]$Exe = ''x'')'#13#10'# Default -Exe has no drag-lint.json beside it.'#13#10);
    Fx.Put('run_good.ps1', 'param([string]$Exe = ''x'')'#13#10'# no drag-lint.json'#13#10'$Exe = Get-HermeticEngine $Exe'#13#10);
    Fx.Put('run_unrelated.ps1', 'param([string]$Exe = ''x'')'#13#10'# plain'#13#10);
    var Flagged: TArray<string>:= FlaggedGuards(Fx.Work);
    FRec.Add(ID_P1, TTwinKit.Has(Flagged, 'run_bad.ps1'), Shown('flagged', Flagged));
    FRec.Add(ID_P2, not TTwinKit.Has(Flagged, 'run_good.ps1') and not TTwinKit.Has(Flagged, 'run_unrelated.ps1'), Shown('flagged', Flagged));
    var Stale: TArray<string>:= StaleReported(['run_bad.ps1', 'run_good.ps1', 'run_retired.ps1'], Flagged, Fx.Work);
    FRec.Add(ID_H2C, string.Join(',', Stale) = 'run_good.ps1', Shown('stale', Stale));
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2607aHermeticEngineGuardTest.CheckNameControls;
begin
  var Fx: TC4Fx:= TC4Fx.Create('ps2607a-names');
  try
    Fx.Put('run_present.ps1', '# x'#13#10);
    var Missing: TArray<string>:= MissingRunnerNames(['run_present', 'run_planted_missing.ps1', 'DLTester DLT.X.Y'], Fx.Work);
    FRec.Add(ID_N3, string.Join(',', Missing) = 'run_planted_missing.ps1', Shown('missing', Missing));
    Fx.Put('run_alive.ps1', '# x'#13#10);
    Fx.Put('fixtures\a\u1.pas', '{ Fixture of run_alive.ps1 }'#13#10'{ Fixture of retired runner run_gone_ok }'#13#10 +
      '{ Fixture of tests\autotest\run_planted_gone.ps1 }'#13#10);
    var Stale: TArray<string>:= StaleFixtureNames(Fx.P('fixtures'), Fx.Work);
    FRec.Add(ID_N5, string.Join(',', Stale) = 'u1.pas:run_planted_gone', Shown('stale', Stale));
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2607aHermeticEngineGuardTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1HermeticEngineGuardCheck');
  CheckTree;
  CheckFlagControls;
  CheckNameControls;
end;

procedure TDLPs2607aHermeticEngineGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2607aHermeticEngineGuardTest.T1HermeticEngineGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HermeticEngineGuardCheck', [ID_H1, ID_H2, ID_H2C, ID_P1, ID_P2, ID_N1, ID_N2, ID_N3, ID_N4, ID_N5]);
  TDUnitX.RegisterTestFixture(TDLPs2607aHermeticEngineGuardTest);

end.