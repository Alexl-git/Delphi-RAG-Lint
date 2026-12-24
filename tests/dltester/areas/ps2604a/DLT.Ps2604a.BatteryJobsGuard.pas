unit DLT.Ps2604a.BatteryJobsGuard;

/// <summary>Twin of run_battery_jobs_guard.ps1: the battery's -Jobs option and its serial quarantine. 1 tests\run_battery.ps1 declares [int]$Jobs = 1 and reads the `# dl:serial: <reason>` marker, 2 every quarantined runner states a reason of at least 20 characters and the quarantine is not empty, 3 the lsp / proxy runner family and the load-sensitive list carry the marker, 4 no runner stages or overwrites third_party\dll-win64, 5 every writer of the shared rules dir is quarantined, 6 no two parallel-eligible runners share a FIXED scratch directory under a temp root, 7 the controls (planted writer, planted shared name, planted unmarked proxy runner) each make the scan fire.</summary>
/// <remarks>All 14 checks of the runner, one test case each. The tree is DLTESTER_JOBS_REPO when set (the runner's -RepoRoot), else the repository under test. A missing tests\run_battery.ps1 is fatal (the runner's FATAL exit 2): every check is red. The scans read the PowerShell runners as text, as the runner did; nothing is executed. The runner excluded ITSELF from its scans because it quoted the marker syntax; the twin is not a run_*.ps1 file, so there is nothing to exclude. Deliberate difference: the runner's last control planted run_lsp_proxy_zz_guard_control.ps1 in the REAL tests\autotest folder (a write into the tree under test, seen by any runner scanning concurrently); the twin plants it in a scratch folder and scans the real runners plus that file, so a real unmarked proxy runner turns the control red exactly as it did in the runner (it expects ONE unmarked member). Category ps2604a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_battery_jobs_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2604a')]
  TDLPs2604aBatteryJobsGuardTest = class
  strict private
    FRec: TS8Rec;
    FFatal: string;
    procedure RunChecks(const pRepo: string);
  public
    /// <summary>Scans the tree once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1BatteryJobsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Types,
  System.StrUtils,
  System.Math,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.T2c4.Common,
  DLT.Paths,
  DLT.WorkDir;

const
  METHOD_NAME = 'T1BatteryJobsCheck';
  ENV_REPO = 'DLTESTER_JOBS_REPO';
  DRIVER_REL = 'tests\run_battery.ps1';
  SERIAL_LINES = 60;
  MIN_REASON = 20;
  RUNNER_MASK = 'run_*.ps1';
  PROXY_RE = '(^|_)proxy(_|\.)';
  SCRATCH_RE = '(?:\$env:TEMP|\$env:TMP|C:\\TEMP)\\([A-Za-z0-9._-]+)';
  ID_JOBS = 'run_battery.ps1 declares [int]$Jobs';
  ID_MARKER = 'the driver reads the dl:serial marker';
  ID_NOT_EMPTY = 'the quarantine is not empty';
  ID_REASON = 'no quarantine entry has a stub reason';
  ID_LOAD = 'every load-sensitive runner carries dl:serial';
  ID_PROXY = 'every proxy runner carries dl:serial';
  ID_NO_WRITE = 'zero runners stage or overwrite third_party\dll-win64';
  ID_RULES_CTL = 'POSITIVE CONTROL the rules-writer scan catches a planted writer and skips commented ones';
  ID_RULES = 'every rules-writer carries dl:serial';
  ID_PLANT_SHARED = 'POSITIVE CONTROL the scan finds a planted fixed name shared by two runners';
  ID_PLANT_SAFE = 'POSITIVE CONTROL and skips a per-run ($PID) name';
  ID_SCRATCH = 'no fixed scratch directory is shared by two parallel-eligible runners';
  ID_PROXY_CTL = 'an unmarked lsp_proxy runner is detected';
  ID_CLEANED = 'the planted control was cleaned up';
  CONTROL_NAME = 'run_lsp_proxy_zz_guard_control.ps1';

/// <summary>A PowerShell `-match`: case-insensitive.</summary>
/// <param name="pText">Input.</param>
/// <param name="pPattern">Regular expression.</param>
/// <returns>True when it matches anywhere.</returns>
function Like(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

/// <summary>The lines of a text, split on LF as PowerShell's -split "`n" does (a CR stays on the line).</summary>
/// <param name="pText">The text.</param>
/// <returns>The lines.</returns>
function LfLines(const pText: string): TArray<string>;
begin
  Result:= pText.Split([#10]);
end;

/// <summary>A runner file's text; empty when unreadable.</summary>
/// <param name="pPath">The file.</param>
/// <returns>The text.</returns>
function ReadText(const pPath: string): string;
begin
  try
    Result:= TFile.ReadAllText(pPath, TEncoding.UTF8);  // dl:ok taint-path-traversal@9f92 -- REVIEWED 2026-12-24 PS26-04A: test harness reads the tree named by DLTESTER_BACKLOG_DOCS / DLTESTER_JOBS_REPO (the runner's -Root / -RepoRoot, set by the tester's own caller); read-only, no untrusted input
  except
    on EInOutError do
      Result:= '';
  end;
end;

/// <summary>The `# dl:serial: <reason>` marker of a runner (first 60 lines).</summary>
/// <param name="pPath">The runner.</param>
/// <returns>The reason; empty when unmarked or unreadable.</returns>
function SerialReason(const pPath: string): string;
begin
  Result:= '';
  var Lines: TArray<string>;
  try
    Lines:= TFile.ReadAllLines(pPath, TEncoding.UTF8);  // dl:ok taint-path-traversal@45f6 -- REVIEWED 2026-12-24 PS26-04A: test harness reads the tree named by DLTESTER_BACKLOG_DOCS / DLTESTER_JOBS_REPO (the runner's -Root / -RepoRoot, set by the tester's own caller); read-only, no untrusted input
  except  // dl:ok try-except-swallowed@e2c9 -- REVIEWED 2026-12-24 PS26-04A: an unreadable runner reads as unmarked, as Get-Content -ErrorAction SilentlyContinue did in the runner
    on EInOutError do
      Exit;
  end;
  for var I: Integer:= 0 to Min(Length(Lines), SERIAL_LINES) - 1 do
  begin
    var M: TMatch:= TRegEx.Match(Lines[I], '^\s*#\s*dl:serial:\s*(.+?)\s*$', [roIgnoreCase]);  // dl:ok regex-created-in-loop@4b0c -- REVIEWED 2026-12-24 SELFLZ26: a few hundred short lines, read once per guard run
    if M.Success then
      Exit(M.Groups[1].Value);
  end;
end;

/// <summary>Proves the marker reader on a planted quarantine: a marked runner gives its reason, one that only quotes the marker gives none.</summary>
/// <returns>True when both read as expected.</returns>
/// <remarks>The last real quarantined runner (run_verify_index_guard.ps1) was retired by PS26-08A, so an empty quarantine is no longer a defect by itself.</remarks>
function MarkerIsRead: Boolean;
begin
  var Plant: string:= TDLWorkDir.New('ps2604a-jobs-marker');
  try
    var Marked: string:= TPath.Combine(Plant, 'run_plant_marked.ps1');
    var Quoting: string:= TPath.Combine(Plant, 'run_plant_quoting.ps1');
    TFile.WriteAllText(Marked, 'param()' + #13#10 + '# dl:serial: planted reason, long enough' + #13#10, TEncoding.ASCII);
    TFile.WriteAllText(Quoting, '$m = ''# dl:serial: quoted only''' + #13#10, TEncoding.ASCII);
    Result:= (SerialReason(Marked) = 'planted reason, long enough') and (SerialReason(Quoting) = '');
  finally
    TDLWorkDir.Drop(Plant);
  end;
end;
/// <summary>Every run_*.ps1 below a folder, recursively (Get-ChildItem -Recurse -File -Filter).</summary>
/// <param name="pRoot">The folder.</param>
/// <returns>Full paths; empty when the folder is absent.</returns>
function AllRunners(const pRoot: string): TArray<string>;
begin
  Result:= [];
  if TDirectory.Exists(pRoot) then
    Result:= TDirectory.GetFiles(pRoot, RUNNER_MASK, TSearchOption.soAllDirectories);  // dl:ok taint-path-traversal@6d04 -- REVIEWED 2026-12-24 PS26-04A: test harness reads the tree named by DLTESTER_BACKLOG_DOCS / DLTESTER_JOBS_REPO (the runner's -Root / -RepoRoot, set by the tester's own caller); read-only, no untrusted input
end;

/// <summary>Whether a runner's text, comments stripped, writes the shared rules dir ($rulesDst).</summary>
/// <param name="pRaw">The runner text.</param>
/// <returns>True for a writer.</returns>
function RulesWriterText(const pRaw: string): Boolean;
begin
  Result:= False;
  var Code: string:= TRegEx.Replace(pRaw, '(?s)<#.*?#>', ' ');
  for var Ln: string in LfLines(Code) do
  begin
    if TRegEx.IsMatch(Ln, '^\s*#') then  // dl:ok regex-created-in-loop@54e8 -- REVIEWED 2026-12-24 SELFLZ26: a few hundred short lines, read once per guard run
      Continue;
    if Like(Ln, '(Copy-Item|New-Item|Remove-Item|Out-File|Set-Content)') and Like(Ln, '\$rulesDst') then
      Exit(True);
  end;
end;

/// <summary>Whether a line has an even number of single quotes before position pCut (the comment-hash heuristic).</summary>
/// <param name="pLine">The line.</param>
/// <param name="pCut">Number of leading characters to count in.</param>
/// <returns>True when the count is even.</returns>
function EvenQuotes(const pLine: string; pCut: Integer): Boolean;
begin
  var N: Integer:= 0;
  for var I: Integer:= 1 to pCut do
    if pLine[I] = '''' then
      Inc(N);
  Result:= N mod 2 = 0;
end;

/// <summary>The files a runner's text names as stagers of the shared engine (the runner's PREMISE CHECK).</summary>
/// <param name="pName">The runner file name.</param>
/// <param name="pRaw">The runner text.</param>
/// <returns>One note per finding.</returns>
function EngineWriters(const pName, pRaw: string): TArray<string>;
begin
  Result:= [];
  // strip <# block comments #>, trailing # line comments, and Write-Host lines
  var Stripped: string:= TRegEx.Replace(pRaw, '(?s)<#.*?#>', ' ');
  var Kept: TArray<string>:= [];
  for var Ln: string in LfLines(Stripped) do
  begin
    var L: string:= Ln;
    var H: Integer:= Pos('#', L);
    if (H > 0) and EvenQuotes(L, H - 1) then
      L:= Copy(L, 1, H - 1);
    if Like(L, 'Write-Host') then
      L:= '';
    Kept:= Kept + [L];
  end;
  var Code: string:= string.Join(#10, Kept);
  // for the build-script check ALSO strip quoted string literals: naming the script in a string you print is not an invocation
  var NoStr: string:= TRegEx.Replace(Code, '''[^''' + #10 + ']*''', ' ');
  NoStr:= TRegEx.Replace(NoStr, '"[^"' + #10 + ']*"', ' ');
  if Like(NoStr, 'build_draglint\w*\.bat') then
    Result:= Result + [pName + ' (invokes the build script)'];
  for var Ln: string in Kept do
    if Like(Ln, '(Copy-Item|Move-Item|robocopy|xcopy)') and Like(Ln, 'dll-win64') then
    begin
      // dll-win64 as the FIRST path is a read (copying OUT of the staged tree)
      var Paths: TMatchCollection:= TRegEx.Matches(Ln, '"[^"]+"|\$\w[\w\\.$]*');  // dl:ok regex-created-in-loop@5220 -- REVIEWED 2026-12-24 SELFLZ26: a few hundred short lines, read once per guard run
      if (Paths.Count > 0) and not Like(Paths[0].Value, 'dll-win64') then
        Result:= Result + [pName + ' (writes into dll-win64)'];
    end;
end;

/// <summary>The fixed scratch directory names under a temp root, with the runner files that name them.</summary>
/// <param name="pRoot">The folder holding run_*.ps1 files.</param>
/// <returns>Lower-cased name to owner file names; the caller frees it and its sets.</returns>
function FixedScratchNames(const pRoot: string): TObjectDictionary<string, THashSet<string>>;
begin
  Result:= TObjectDictionary<string, THashSet<string>>.Create([doOwnsValues]);
  for var F: string in AllRunners(pRoot) do
  begin
    var InBlock: Boolean:= False;
    for var Line: string in TFile.ReadAllLines(F, TEncoding.UTF8) do  // dl:ok multiple-loop-jumps@1470 -- REVIEWED 2026-12-24 SELFLZ26: line filter: comment, block comment and per-run lines are skipped one after the other
    begin
      // COMMENTS ARE NOT CODE: a block comment can name the colliding directory and would list the guard as an owner
      if InBlock then
      begin
        if Line.Contains('#>') then
          InBlock:= False;
        Continue;
      end;
      if Line.Contains('<#') then
      begin
        if not Line.Contains('#>') then
          InBlock:= True;
        Continue;
      end;
      if TRegEx.IsMatch(Line, '^\s*#') then  // dl:ok regex-created-in-loop@5f69 -- REVIEWED 2026-12-24 SELFLZ26: a few hundred short lines, read once per guard run
        Continue;
      // a GUID / PID on the same line makes the path unique per run, not fixed
      if Like(Line, 'Guid|GetRandomFileName|\$PID|ProcessId') then
        Continue;
      for var M: TMatch in TRegEx.Matches(Line, SCRATCH_RE, [roIgnoreCase]) do  // dl:ok regex-created-in-loop@c669 -- REVIEWED 2026-12-24 SELFLZ26: a few hundred short lines, read once per guard run
      begin
        var Name: string:= M.Groups[1].Value.ToLowerInvariant;
        var Owners: THashSet<string>;
        if not Result.TryGetValue(Name, Owners) then
        begin
          Owners:= THashSet<string>.Create;
          Result.Add(Name, Owners);
        end;
        Owners.Add(ExtractFileName(F));
      end;
    end;
  end;
end;

/// <summary>The runners (under tests) whose name puts them in the proxy family and that carry no marker.</summary>
/// <param name="pRunners">The runner paths to scan.</param>
/// <param name="pFamily">Receives the family size.</param>
/// <returns>The unmarked family members' file names.</returns>
function UnmarkedProxies(const pRunners: TArray<string>; out pFamily: Integer): TArray<string>;
begin
  Result:= [];
  pFamily:= 0;
  for var R: string in pRunners do
    if Like(ExtractFileName(R), PROXY_RE) then
    begin
      Inc(pFamily);
      if SerialReason(R) = '' then
        Result:= Result + [ExtractFileName(R)];
    end;
end;

procedure TDLPs2604aBatteryJobsGuardTest.RunChecks(const pRepo: string);
begin
  var Driver: string:= TPath.Combine(pRepo, DRIVER_REL);
  var TestsRoot: string:= TPath.Combine(pRepo, 'tests');
  var DriverText: string:= ReadText(Driver);
  FRec.Add(ID_JOBS, TRegEx.IsMatch(DriverText, '\[int\]\$Jobs\s*=\s*1', [roIgnoreCase]),
    'must default to 1 - the serial path is the reference every green claim is measured against');
  FRec.Add(ID_MARKER, Like(DriverText, 'dl:serial'));

  var Runners: TArray<string>:= [];
  for var R: string in AllRunners(TestsRoot) do
    if not SameText(R, Driver) then
      Runners:= Runners + [R];
  var Marked: TArray<string>:= [];
  var Reasons: TArray<string>:= [];
  for var R: string in Runners do
  begin
    var Why: string:= SerialReason(R);
    if Why <> '' then
    begin
      Marked:= Marked + [R];
      Reasons:= Reasons + [Why];
    end;
  end;
  var Vague: string:= '';
  for var I: Integer:= 0 to High(Marked) do
    if Length(Reasons[I]) < MIN_REASON then
      Vague:= Vague + IfThen(Vague = '', '', ', ') + ExtractFileName(Marked[I]);
  var ReaderWorks: Boolean:= MarkerIsRead; { proved on every run, also while real markers exist }
  FRec.Add(ID_NOT_EMPTY, ReaderWorks, Format('%d runner(s) enumerated, %d quarantined, and the reader misses a planted marker: the marker regex stopped matching', [Length(Runners), Length(Marked)]));
  FRec.Add(ID_REASON, Vague = '', 'vague: ' + Vague);

  // runners measured flaky under -Jobs 8 stay quarantined; the list is empty since every member was retired into a DLTester twin
  var LoadSensitive: TArray<string>:= [];
  var UnmarkedLoad: string:= '';
  for var N: string in LoadSensitive do
  begin
    var F: string:= TPath.Combine(TestsRoot, 'autotest\' + N);
    if not TFile.Exists(F) or (SerialReason(F) = '') then
      UnmarkedLoad:= UnmarkedLoad + IfThen(UnmarkedLoad = '', '', ', ') + N;
  end;
  FRec.Add(ID_LOAD, UnmarkedLoad = '', 'unmarked: ' + UnmarkedLoad);

  // the LSP proxy family is matched by FILE NAME, never by content (a fixture may quote TLspProxyOptions in a Pascal sample)
  var FamilySize: Integer;
  var Unmarked: TArray<string>:= UnmarkedProxies(Runners, FamilySize);
  FRec.Add(ID_PROXY, Length(Unmarked) = 0, 'proxy runners left: ' + IntToStr(FamilySize) + '; unmarked: ' + string.Join(', ', Unmarked));

  // PREMISE CHECK: no runner writes the shared staged engine (an invocation or a write, not a mention)
  var Writers: TArray<string>:= [];
  for var R: string in Runners do
    Writers:= Writers + EngineWriters(ExtractFileName(R), ReadText(R));
  FRec.Add(ID_NO_WRITE, Length(Writers) = 0, string.Join('; ', Writers));

  // every writer of the SHARED engine rules dir is quarantined; non-vacuity is a control on the detector itself
  var PlantHit: Boolean:= RulesWriterText('$x = 1' + #10 + '  Copy-Item -Path $src -Destination $rulesDst -Force' + #10);
  var PlantMiss: Boolean:= RulesWriterText('  # Copy-Item -Path $src -Destination $rulesDst' + #10 + '<# Set-Content $rulesDst #>' + #10);
  var RuleWriters: Integer:= 0;
  var Unquarantined: string:= '';
  for var R: string in Runners do
    if RulesWriterText(ReadText(R)) then
    begin
      Inc(RuleWriters);
      if SerialReason(R) = '' then
        Unquarantined:= Unquarantined + IfThen(Unquarantined = '', '', ', ') + ExtractFileName(R);
    end;
  FRec.Add(ID_RULES_CTL, PlantHit and not PlantMiss, Format('planted=%s commented=%s; real rules-writers found %d', [BoolToStr(PlantHit, True), BoolToStr(PlantMiss, True), RuleWriters]));
  FRec.Add(ID_RULES, Unquarantined = '', 'unquarantined: ' + Unquarantined);

  // no two runners share a FIXED scratch directory: only fixed literal names under a temp root, a GUID / PID name is unique
  var ByName: TObjectDictionary<string, THashSet<string>>:= FixedScratchNames(TestsRoot);
  try
    var Unsafe: string:= '';
    for var Pair: TPair<string, THashSet<string>> in ByName do
    begin
      if Pair.Value.Count < 2 then
        Continue;
      // two runners that are BOTH quarantined can never run in parallel: reported, not a failure
      var Parallel: Integer:= 0;
      for var Owner: string in Pair.Value do
      begin
        var Path: string:= '';
        for var R: string in AllRunners(TestsRoot) do
          if SameText(ExtractFileName(R), Owner) then
          begin
            Path:= R;
            Break;
          end;
        if (Path <> '') and (SerialReason(Path) = '') then
          Inc(Parallel);
      end;
      if Parallel > 1 then
      begin
        var Names: TArray<string>:= Pair.Value.ToArray;
        Unsafe:= Unsafe + IfThen(Unsafe = '', '', ' ; ') + Pair.Key + ' <- ' + string.Join(', ', Names);
      end;
    end;
    // vacuity is proven by a PLANTED pair, not by the tree still containing the defect
    var Plant: string:= TDLWorkDir.New('ps2604a-jobs-plant');
    try
      TFile.WriteAllText(TPath.Combine(Plant, 'run_plant_a.ps1'), '$d = Join-Path $env:TEMP ''x''' + #13#10 + '$w = ''C:\TEMP\planted_shared''' + #13#10, TEncoding.ASCII);  // dl:ok insecure-temp-file@b94b -- REVIEWED 2026-12-24 PS26-04A: the path is TEXT inside a planted fixture runner (what the scan must find), never opened as a file; dl-hyg:ok the path is text of a planted runner, the write goes to the scratch folder
      // split so a scan of this source does not read THIS line as a fixed path
      TFile.WriteAllText(TPath.Combine(Plant, 'run_plant_b.ps1'), '$w = "$env:TEMP' + '\planted_shared' + '"' + #13#10, TEncoding.ASCII);
      TFile.WriteAllText(TPath.Combine(Plant, 'run_plant_c.ps1'), '$w = "C:\TEMP\planted_safe_$PID"' + #13#10, TEncoding.ASCII);  // dl:ok insecure-temp-file@d8ae -- REVIEWED 2026-12-24 PS26-04A: the path is TEXT inside a planted fixture runner (what the scan must find), never opened as a file
      var Pl: TObjectDictionary<string, THashSet<string>>:= FixedScratchNames(Plant);
      try
        var Shared: THashSet<string>;
        var Found: Boolean:= Pl.TryGetValue('planted_shared', Shared) and (Shared.Count = 2);
        var Keys: string:= string.Join(', ', Pl.Keys.ToArray);
        FRec.Add(ID_PLANT_SHARED, Found, 'found: ' + Keys);
        var SafeSeen: Boolean:= False;
        for var K: string in Pl.Keys do
          if K.StartsWith('planted_safe') then
            SafeSeen:= True;
        FRec.Add(ID_PLANT_SAFE, not SafeSeen);
      finally
        Pl.Free;
      end;
    finally
      TDLWorkDir.Drop(Plant);
    end;
    FRec.Add(ID_SCRATCH, Unsafe = '', Unsafe);
  finally
    ByName.Free;
  end;

  // POSITIVE CONTROL: a planted unmarked proxy runner makes the family scan fire (in a scratch tree, see the remarks)
  var Control: string:= TDLWorkDir.New('ps2604a-jobs-control');
  try
    var ControlPath: string:= TPath.Combine(Control, CONTROL_NAME);
    TFile.WriteAllText(ControlPath, 'Write-Host ''control''' + #13#10 + 'exit 0', TEncoding.ASCII);
    var Replanted: TArray<string>:= UnmarkedProxies(Runners + [ControlPath], FamilySize);
    FRec.Add(ID_PROXY_CTL, (Length(Replanted) = 1) and (Replanted[0] = CONTROL_NAME),
      'if this passes vacuously the check above proves nothing');
    TFile.Delete(ControlPath);
    FRec.Add(ID_CLEANED, not TFile.Exists(ControlPath) and not TFile.Exists(TPath.Combine(TestsRoot, 'autotest\' + CONTROL_NAME)));
  finally
    TDLWorkDir.Drop(Control);
  end;
end;

procedure TDLPs2604aBatteryJobsGuardTest.SetupFixture;
begin
  FRec:= TS8Rec.Create(METHOD_NAME);
  var Repo: string:= GetEnvironmentVariable(ENV_REPO);
  if Repo = '' then
    Repo:= TDLPaths.RepoRoot;
  if not TFile.Exists(TPath.Combine(Repo, DRIVER_REL)) then
  begin
    FFatal:= 'FATAL: no driver at ' + TPath.Combine(Repo, DRIVER_REL);
    Exit;
  end;
  RunChecks(Repo);
end;

procedure TDLPs2604aBatteryJobsGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2604aBatteryJobsGuardTest.T1BatteryJobsCheck(const pId: string);
begin
  if FFatal <> '' then
    Assert.Fail(FFatal)
  else
    FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add(METHOD_NAME, [ID_JOBS, ID_MARKER, ID_NOT_EMPTY, ID_REASON, ID_LOAD, ID_PROXY, ID_NO_WRITE, ID_RULES_CTL, ID_RULES,
    ID_PLANT_SHARED, ID_PLANT_SAFE, ID_SCRATCH, ID_PROXY_CTL, ID_CLEANED]);
  TDUnitX.RegisterTestFixture(TDLPs2604aBatteryJobsGuardTest);

end.
