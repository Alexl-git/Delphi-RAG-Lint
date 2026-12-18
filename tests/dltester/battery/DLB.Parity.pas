unit DLB.Parity;

/// <summary>Parity gate tooling of DLBattery.exe (DTEST-PARITY plan, sections 2.2 and 2.3):
/// --harvest-labels writes one .labels file per PowerShell runner (static labels from the script, runtime
/// labels from seed run logs); --match-parity &lt;area&gt; proposes PARITY.tsv rows for an area's twins.</summary>
/// <remarks>Pure Delphi, no PowerShell. The file formats are DLT.Parity.Core's. The matcher is a proposal:
/// rows are written with note=auto, everything it cannot place one-to-one goes to UNMATCHED.tsv for the
/// owning lane. Not thread-safe.</remarks>

interface

uses
  System.SysUtils,
  DLT.Parity.Core;  // dl:ok uses-global-census@a850 -- REVIEWED 2026-12-08 GATE-A: the layout constants of DLT.Parity.Core travel together with it by design

type
  /// <summary>One [PASS] / [FAIL] / [SKIP] line of a runner log.</summary>
  TDLBRuntimeLine = record
    /// <summary>PASS, FAIL or SKIP.</summary>
    Status: string;
    /// <summary>The normalised label.</summary>
    Text: string;
    /// <summary>The whole normalised name of a bare PASS / FAIL / ok line before the detail cut (Text is cut at the first run of two blanks; a label may itself hold two blanks); empty for a bracketed line.</summary>
    Full: string;
  end;

  /// <summary>Counts of one harvest run.</summary>
  TDLBHarvestStats = record
    /// <summary>Runner scripts (run_*.ps1) found under tests\.</summary>
    Runners: Integer;
    /// <summary>Runners that got a seed log.</summary>
    WithLog: Integer;
    /// <summary>Runners with no label at all (no Check literal, no [PASS] line): the lane maps them by hand.</summary>
    Empty: Integer;
    /// <summary>Labels written over all files.</summary>
    Labels: Integer;
  end;

  /// <summary>Label harvest from runner scripts and seed logs.</summary>
  TDLBHarvest = class  // dl:ok high-response@bad3 -- REVIEWED 2026-12-18 MATCHPARITY: RFC 54 vs 50, RTL regex/collection/string calls of the harvest steps; splitting would scatter one file format
  public
    /// <summary>The static labels of a runner script: Check 'lit' / Check "interp" and Assert-* / Expect-* first literals.</summary>
    /// <param name="pScript">The .ps1 text.</param>
    /// <returns>Normalised labels in script order, duplicates dropped; $x / $(..) / ${..} become &lt;*&gt;.</returns>
    class function StaticLabels(const pScript: string): TArray<string>;
    /// <summary>The [PASS] / [FAIL] / [SKIP] lines of a runner log (leading blanks allowed).</summary>
    /// <param name="pLog">The log text.</param>
    /// <returns>One entry per line, in order.</returns>
    class function RuntimeLabels(const pLog: string): TArray<TDLBRuntimeLine>;
    /// <summary>The check count of a runner that prints no per-check lines (it only builds and runs a .dpr): its exit code is ONE check.</summary>
    /// <param name="pLog">The runner log text.</param>
    /// <returns>One entry (Text "runner exit code 0", Status PASS or FAIL) for the LAST bare PASS / FAIL line of the log; empty when the log has none.</returns>
    /// <remarks>Contract of the dpr-only runners (v154_PARAMMODES, v154_SQLTEXT): the .dpr's own [PASS] / [FAIL] lines are labels when the log carries them (RuntimeLabels); only a log with no label line at all falls back to this single exit-code check.</remarks>
    class function ExitContract(const pLog: string): TArray<TDLBRuntimeLine>;
    /// <summary>Union of the static and runtime labels with multiplicity and flags.</summary>
    /// <param name="pStatic">StaticLabels of the script.</param>
    /// <param name="pRuntime">RuntimeLabels of the seed log.</param>
    /// <param name="pHasLog">True when a seed log was read (then a static label that never printed is SKIP-ARM).</param>
    /// <returns>Static labels first (script order), then runtime-only labels (log order).</returns>
    class function Merge(const pStatic: TArray<string>; const pRuntime: TArray<TDLBRuntimeLine>; pHasLog: Boolean): TArray<TDLPLabel>;
    /// <summary>The runner key of a battery log name: tests__a__run_b.ps1.log gives a__run_b.</summary>
    /// <param name="pLogName">File name of the log.</param>
    /// <returns>The key; empty when the name is not a runner log.</returns>
    class function KeyOfLog(const pLogName: string): string;
    /// <summary>Writes &lt;pOutDir&gt;\&lt;key&gt;.labels for every tests\**\run_*.ps1 of pRoot.</summary>
    /// <param name="pRoot">Repo root.</param>
    /// <param name="pLogDirs">Seed log folders (*.ps1.log); for a key in several, the log with the most label lines wins.</param>
    /// <param name="pOutDir">Output folder (created).</param>
    /// <returns>The counts.</returns>
    class function Run(const pRoot: string; const pLogDirs: TArray<string>; const pOutDir: string): TDLBHarvestStats;
    /// <summary>Why a harvest must not run: the seed logs it needs are not there. A harvest without them is static-only (every
    /// runtime-only label is lost and no SKIP-ARM can be flagged), so a lane that forgot --log-dir would silently overwrite good .labels files.</summary>
    /// <param name="pLogDirs">The --log-dir folders given on the command line.</param>
    /// <returns>Empty when at least one folder was given, every given folder exists and one of them holds a *.ps1.log; otherwise the reason.</returns>
    /// <remarks>The CLI checks this BEFORE Run, prints "DLBattery: HARVEST FAILED: reason" and exits 3; nothing is written.</remarks>
    class function SeedLogProblem(const pLogDirs: TArray<string>): string;
  end;

  /// <summary>One candidate twin test of the matcher.</summary>
  TDLBTarget = record
    /// <summary>Fixture.Test.</summary>
    FixtureTest: string;
    /// <summary>Text the tokens come from (method name, summary, literals).</summary>
    Text: string;
    /// <summary>For a provider case: the literal case label; empty for a plain test.</summary>
    CaseLabel: string;
    /// <summary>Whole phrases (summary, literals, case label), lower case, trailing period dropped: a label equal to one is an exact match.</summary>
    Phrases: TArray<string>;
  end;

  /// <summary>One proposed PARITY row.</summary>
  TDLBMatch = record
    /// <summary>The label.</summary>
    LabelText: string;
    /// <summary>Fixture.Test.</summary>
    FixtureTest: string;
    /// <summary>Score in 0..1.</summary>
    Score: Double;
  end;

  /// <summary>Counts of one area match.</summary>
  TDLBMatchStats = record
    /// <summary>Runners named in the area's TWINNED.txt.</summary>
    Runners: Integer;
    /// <summary>Runners without a .labels file.</summary>
    NoLabels: Integer;
    /// <summary>Labels over the runners that have one.</summary>
    Labels: Integer;
    /// <summary>Labels the matcher placed one-to-one.</summary>
    Matched: Integer;
  end;

  /// <summary>The auto-matcher: runner labels against the twin tests of an area.</summary>
  TDLBMatcher = class  // dl:ok high-response@960e -- REVIEWED 2026-12-08 GATE-A: RFC 51 vs 50, mostly RTL regex/collection calls of one scoring routine
  public
    /// <summary>Lower-case word tokens: CamelCase and punctuation split, stop words dropped, a plural s stripped.</summary>
    /// <param name="pText">Any text.</param>
    /// <returns>Distinct tokens.</returns>
    class function Tokens(const pText: string): TArray<string>;
    /// <summary>The candidate targets of one twin unit: each [Test] method (name + summary + body literals) and each
    /// provider case (X.Add('label', ...) of a unit with a [TestCaseProvider] test, and every item of TC4Registry.Add('Test', [...]),
    /// owned by that test); a case given as a string constant counts with the constant's value.</summary>
    /// <param name="pUnitText">The .pas text.</param>
    /// <returns>The targets.</returns>
    class function Targets(const pUnitText: string): TArray<TDLBTarget>;
    /// <summary>Greedy one-to-one assignment by score: a pair is taken when its score reaches the threshold and
    /// beats the label's second-best target by the margin (an exact literal always wins).</summary>
    /// <param name="pLabels">Labels of one runner.</param>
    /// <param name="pTargets">Targets of its twin unit(s).</param>
    /// <param name="pUnmatched">Labels left for the lane.</param>
    /// <returns>The proposed rows.</returns>
    class function MatchOneToOne(const pLabels: TArray<string>; const pTargets: TArray<TDLBTarget>; out pUnmatched: TArray<string>): TArray<TDLBMatch>;
    /// <summary>Matches every runner of one area and writes PARITY.tsv (note=auto) and UNMATCHED.tsv to pOutDir.</summary>
    /// <param name="pRoot">Repo root.</param>
    /// <param name="pArea">Area folder name under tests\dltester\areas.</param>
    /// <param name="pLabelsDir">Folder of the .labels files.</param>
    /// <param name="pOutDir">Output folder (created).</param>
    /// <returns>The counts.</returns>
    class function RunArea(const pRoot, pArea, pLabelsDir, pOutDir: string): TDLBMatchStats;
  end;

  /// <summary>Command line of the two modes: DLBattery.exe --harvest-labels ... / --match-parity &lt;area&gt; ...</summary>
  TDLBParityCli = class
  public
    /// <summary>True when the first argument selects a parity mode.</summary>
    /// <param name="pArgs">The arguments.</param>
    /// <returns>True for --harvest-labels or --match-parity.</returns>
    class function Wants(const pArgs: TArray<string>): Boolean;
    /// <summary>Runs the selected mode and prints one summary line.</summary>
    /// <param name="pArgs">The arguments.</param>
    /// <returns>Exit code: 0 done, 2 bad arguments.</returns>
    class function Main(const pArgs: TArray<string>): Integer;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Types,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions;

const
  /// a pair below this score is never proposed
  MATCH_THRESHOLD = 0.6;
  /// the best target must beat the label's second-best by this much (exact literals excepted)
  MATCH_MARGIN = 0.15;
  EXACT = 1.0;
  EXIT_OK = 0;
  EXIT_USAGE = 2;
  EXIT_NOSEED = 3;
  PERCENT = 100.0;
  MIN_PLURAL_LEN = 4;
  STOP_WORDS: array[0..21] of string = ('a', 'an', 'the', 'is', 'are', 'of', 'to', 'in', 'on', 'for', 'and', 'or',
    'with', 'by', 'be', 'it', 'its', 'as', 'at', 'from', 'that', 'this');
  RE_SQ = '''((?:[^'']|'''')*)''';
  RE_DQ = '"((?:[^"`]|`.)*)"';

{ TDLBHarvest }

function Interp(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '\$\([^)]*\)', '<*>');
  Result:= TRegEx.Replace(Result, '\$\{[^}]*\}', '<*>');
  Result:= TRegEx.Replace(Result, '\$[A-Za-z_][\w:]*', '<*>');
  Result:= TRegEx.Replace(Result, '`(.)', '$1');
end;

class function TDLBHarvest.StaticLabels(const pScript: string): TArray<string>;
begin
  Result:= nil;
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    var Re: TRegEx:= TRegEx.Create('(?<![\w-])(?:Check|(?:Assert|Expect)-\w+)[ \t]*\(?[ \t]*(?:-\w+[ \t]+)?(?:' + RE_SQ + '|' + RE_DQ + ')');
    for var M: TMatch in Re.Matches(pScript) do
    begin
      var S: string:= if M.Value.EndsWith('''') then M.Groups[1].Value.Replace('''''', '''') else Interp(M.Groups[M.Groups.Count - 1].Value);
      S:= TDLParity.NormLabel(S);
      if (S = '') or Seen.ContainsKey(S) then Continue;
      Seen.Add(S, True);
      Result:= Result + [S];
    end;
  finally
    Seen.Free;
  end;
end;

const
  GROUP_BRACKET_NAME = 2;  { regex group of the name after [PASS] }
  GROUP_BARE_NAME = 4;  { regex group of the name after bare PASS / ok }

class function TDLBHarvest.RuntimeLabels(const pLog: string): TArray<TDLBRuntimeLine>;
begin
  Result:= nil;
  { bracketed [PASS] / [FAIL] / [SKIP] (the name may be empty), or the bare words PASS / FAIL / SKIP / ok followed by a name }
  for var M: TMatch in TRegEx.Matches(pLog, '(?m)^[ \t]*(?:(\[(?:PASS|FAIL|SKIP)\])(?:[ \t:]+(.*\S))?|((?:PASS|FAIL|SKIP|ok)(?=[ \t:]))[ \t:]+(.*\S))[ \t]*\r?$') do
  begin
    var R: TDLBRuntimeLine:= Default(TDLBRuntimeLine);
    var Bracket: Boolean:= M.Groups[1].Value <> '';
    var Head: string:= if Bracket then M.Groups[1].Value else M.Groups[3].Value;
    R.Status:= if Head = 'ok' then 'PASS' else Head.Trim(['[', ']']);
    var Name: Integer:= if Bracket then GROUP_BRACKET_NAME else GROUP_BARE_NAME;  { Delphi drops trailing groups that did not take part }
    var S: string:= if M.Groups.Count > Name then M.Groups[Name].Value else '';
    { bare form: PASS  <label>  <detail> -- the detail follows two or more blanks }
    if not Bracket then
    begin
      R.Full:= TDLParity.NormLabel(S);
      S:= TRegEx.Split(S.Trim, '\s{2,}')[0];
    end;
    R.Text:= TDLParity.NormLabel(S);
    if R.Text = '' then R.Text:= '(unnamed)';
    Result:= Result + [R];
  end;
end;

class function TDLBHarvest.ExitContract(const pLog: string): TArray<TDLBRuntimeLine>;
begin
  Result:= nil;
  var Verdict: string:= '';
  for var M: TMatch in TRegEx.Matches(pLog, '(?m)^[ \t]*(PASS|FAIL)[ \t]*\r?$') do
    Verdict:= M.Groups[1].Value;
  if Verdict = '' then Exit;
  var R: TDLBRuntimeLine;
  R.Status:= Verdict;
  R.Text:= 'runner exit code 0';
  Result:= [R];
end;
function TemplateRegex(const pLabel: string): string;
begin
  var Parts: TArray<string>:= pLabel.Split(['<*>']);
  for var I: Integer:= 0 to High(Parts) do Parts[I]:= TRegEx.Escape(Parts[I]);
  Result:= '^' + string.Join('.*?', Parts) + '(?:\s.*)?$';
end;

class function TDLBHarvest.Merge(const pStatic: TArray<string>; const pRuntime: TArray<TDLBRuntimeLine>; pHasLog: Boolean): TArray<TDLPLabel>;  // dl:ok boolean-flag-parameter@7c35 -- REVIEWED 2026-12-08 GATE-A: pHasLog is data (was a seed log read), not a mode switch; one merge rule set
begin
  Result:= nil;
  var Idx: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var Hits: TList<Integer>:= TList<Integer>.Create;
  var Fails: TList<Boolean>:= TList<Boolean>.Create;
  var Skips: TList<Integer>:= TList<Integer>.Create;
  try
    for var S: string in pStatic do
    begin
      var L: TDLPLabel:= Default(TDLPLabel);
      L.Text:= S;
      L.Source:= 'static';
      Idx.AddOrSetValue(S, Length(Result));
      Result:= Result + [L];
      Hits.Add(0);
      Fails.Add(False);
      Skips.Add(0);
    end;
    for var R: TDLBRuntimeLine in pRuntime do
    begin
      var At: Integer;
      if not Idx.TryGetValue(R.Text, At) and ((R.Full = '') or not Idx.TryGetValue(R.Full, At)) then
      begin
        At:= -1;
        var Longest: Integer:= 0;
        for var I: Integer:= 0 to High(pStatic) do
        begin
          var Fits: Boolean:= if pStatic[I].Contains('<*>') then TRegEx.IsMatch(R.Text, TemplateRegex(pStatic[I]))
            else R.Text.StartsWith(pStatic[I] + ' ') or R.Full.StartsWith(pStatic[I] + ' ');
          if Fits and (Length(pStatic[I]) > Longest) then
          begin
            At:= I;
            Longest:= Length(pStatic[I]);
          end;
        end;
      end;
      if At < 0 then
      begin
        var L: TDLPLabel:= Default(TDLPLabel);
        L.Text:= R.Text;
        L.Source:= 'runtime';
        At:= Length(Result);
        Idx.Add(R.Text, At);
        Result:= Result + [L];
        Hits.Add(0);
        Fails.Add(False);
        Skips.Add(0);
      end
      else if Result[At].Source = 'static' then
        Result[At].Source:= 'static+runtime';
      Hits[At]:= Hits[At] + 1;
      if R.Status = 'FAIL' then Fails[At]:= True;
      if R.Status = 'SKIP' then Skips[At]:= Skips[At] + 1;
    end;
    for var I: Integer:= 0 to High(Result) do
    begin
      Result[I].Multiplicity:= Max(1, Hits[I]);
      var Flags: TArray<string>;
      if Fails[I] then Flags:= Flags + ['SEED-FAIL'];
      if (Hits[I] > 0) and (Skips[I] = Hits[I]) then Flags:= Flags + ['SKIP-ARM skipped in the seed run'];
      if pHasLog and (Hits[I] = 0) then Flags:= Flags + ['SKIP-ARM not printed in the seed run'];
      Result[I].Flags:= string.Join('; ', Flags);
    end;
  finally
    Skips.Free;
    Fails.Free;
    Hits.Free;
    Idx.Free;
  end;
end;

class function TDLBHarvest.KeyOfLog(const pLogName: string): string;
begin
  Result:= '';
  var S: string:= ExtractFileName(pLogName);
  if not S.EndsWith('.ps1.log', True) then Exit;
  S:= S.Substring(0, Length(S) - Length('.ps1.log'));
  if S.StartsWith('tests__', True) then S:= S.Substring(Length('tests__'));
  Result:= S;
end;

class function TDLBHarvest.Run(const pRoot: string; const pLogDirs: TArray<string>; const pOutDir: string): TDLBHarvestStats;
begin
  Result:= Default(TDLBHarvestStats);
  TDirectory.CreateDirectory(pOutDir);
  var Logs: TDictionary<string, string>:= TDictionary<string, string>.Create;
  var LogLines: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var D: string in pLogDirs do
    begin
      if not TDirectory.Exists(D) then Continue;
      for var F: string in TDirectory.GetFiles(D, '*.ps1.log') do
      begin
        var K: string:= LowerCase(KeyOfLog(F));
        if K = '' then Continue;
        var N: Integer:= Length(RuntimeLabels(TFile.ReadAllText(F)));
        var Old: Integer;
        if LogLines.TryGetValue(K, Old) and (Old >= N) then Continue;
        LogLines.AddOrSetValue(K, N);
        Logs.AddOrSetValue(K, F);
      end;
    end;
    var Tests: string:= TPath.Combine(pRoot, 'tests');
    for var F: string in TDirectory.GetFiles(Tests, 'run_*.ps1', TSearchOption.soAllDirectories) do
    begin
      if not SameText(ExtractFileExt(F), '.ps1') then Continue;
      var Key: string:= TDLParity.RunnerKey(F.Substring(Length(IncludeTrailingPathDelimiter(pRoot))));
      Inc(Result.Runners);
      var LogFile: string;
      var HasLog: Boolean:= Logs.TryGetValue(LowerCase(Key), LogFile);
      if HasLog then Inc(Result.WithLog);
      var LogText: string:= if HasLog then TFile.ReadAllText(LogFile) else '';
      var Rt: TArray<TDLBRuntimeLine>:= if HasLog then RuntimeLabels(LogText) else nil;
      var St: TArray<string>:= StaticLabels(TFile.ReadAllText(F));
      if (Length(St) = 0) and (Length(Rt) = 0) then Rt:= ExitContract(LogText);
      var L: TArray<TDLPLabel>:= Merge(St, Rt, HasLog);
      if Length(L) = 0 then Inc(Result.Empty);
      Inc(Result.Labels, Length(L));
      var Head: string:= '# ' + Key + #9'static+runtime labels; seed log: ' + (if HasLog then LogFile else '(none)') + #13#10;
      TFile.WriteAllText(TPath.Combine(pOutDir, Key + '.labels'), Head + TDLParity.FormatLabels(L), TEncoding.ANSI);
    end;
  finally
    LogLines.Free;
    Logs.Free;
  end;
end;

class function TDLBHarvest.SeedLogProblem(const pLogDirs: TArray<string>): string;
begin
  if Length(pLogDirs) = 0 then
    Exit('no --log-dir given: a harvest without seed logs is static-only and would drop every runtime-only label (pass the folder of tests__*__run_*.ps1.log files)');
  var Seen: Boolean:= False;
  for var D: string in pLogDirs do
  begin
    if not TDirectory.Exists(D) then
      Exit('seed log folder not found: ' + D);
    for var F: string in TDirectory.GetFiles(D, '*.ps1.log') do
      if KeyOfLog(F) <> '' then
      begin
        Seen:= True;
        Break;
      end;
  end;
  Result:= if Seen then '' else 'no *.ps1.log seed log in ' + string.Join(', ', pLogDirs);
end;

{ TDLBMatcher }

class function TDLBMatcher.Tokens(const pText: string): TArray<string>;
begin
  Result:= nil;
  var S: string:= TRegEx.Replace(pText, '([a-z])([A-Z])', '$1 $2');
  S:= TRegEx.Replace(S, '([A-Z]+)([A-Z][a-z])', '$1 $2');
  S:= TRegEx.Replace(S, '([A-Za-z])([0-9])', '$1 $2');
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var M: TMatch in TRegEx.Matches(LowerCase(S), '[a-z0-9]+') do
    begin
      var W: string:= M.Value;
      if MatchStr(W, STOP_WORDS) then Continue;
      if (Length(W) >= MIN_PLURAL_LEN) and W.EndsWith('s') and not W.EndsWith('ss') then W:= W.Substring(0, Length(W) - 1);
      if Seen.ContainsKey(W) then Continue;
      Seen.Add(W, True);
      Result:= Result + [W];
    end;
  finally
    Seen.Free;
  end;
end;

function Phrase(const pText: string): string;
begin
  Result:= LowerCase(TDLParity.NormLabel(pText)).TrimRight(['.', ' ']);
end;

function Literals(const pText: string; var pPhrases: TArray<string>): string;
begin
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    for var M: TMatch in TRegEx.Matches(pText, RE_SQ) do
    begin
      var S: string:= M.Groups[1].Value.Replace('''''', '''');
      pPhrases:= pPhrases + [Phrase(S)];
      SB.Append(S).Append(' | ');
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

/// <summary>The simple string constants of a unit: NAME = 'literal'; (or NAME: string = 'literal';), quotes undoubled.</summary>
/// <remarks>The caller owns the dictionary. Keys are case-insensitive like Pascal identifiers.</remarks>
function StringConsts(const pText: string): TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  for var M: TMatch in TRegEx.Matches(pText, '(?m)^\s*(\w+)\s*(?::\s*string\s*)?=\s*' + RE_SQ + '\s*;') do
    Result.AddOrSetValue(LowerCase(M.Groups[1].Value), M.Groups[2].Value.Replace('''''', ''''));
end;

/// <summary>A provider case argument: a quoted literal (undoubled) or the value of a known string constant; empty otherwise.</summary>
function CaseValue(const pArg: string; const pConsts: TDictionary<string, string>): string;
begin
  if pArg.StartsWith('''') then Exit(pArg.Substring(1, pArg.Length - 2).Replace('''''', ''''));
  if not pConsts.TryGetValue(LowerCase(pArg), Result) then Result:= '';
end;

/// <summary>Appends one provider case target unless it is empty or already there for the same test.</summary>
procedure AddCase(var pTargets: TArray<TDLBTarget>; const pFixtureTest, pValue: string);
begin
  if pValue = '' then Exit;
  var T: TDLBTarget:= Default(TDLBTarget);
  T.FixtureTest:= pFixtureTest;
  T.CaseLabel:= TDLParity.NormLabel(pValue);
  for var X: TDLBTarget in pTargets do
    if (X.FixtureTest = T.FixtureTest) and (X.CaseLabel = T.CaseLabel) then Exit;
  T.Text:= T.CaseLabel;
  T.Phrases:= [Phrase(T.CaseLabel)];
  pTargets:= pTargets + [T];
end;

class function TDLBMatcher.Targets(const pUnitText: string): TArray<TDLBTarget>;
begin
  Result:= nil;
  var Impl: Integer:= TRegEx.Match(pUnitText, '(?mi)^implementation\b').Index;
  var Decl: string:= if Impl > 0 then pUnitText.Substring(0, Impl - 1) else pUnitText;
  var Body: string:= if Impl > 0 then pUnitText.Substring(Impl - 1) else '';
  var Provider: string:= '';
  for var C: TMatch in TRegEx.Matches(Decl, '(?ms)^\s*(T\w+)\s*=\s*class\b(.*?)^\s*end;') do
  begin
    var Cls: string:= C.Groups[1].Value;
    var Pending: string:= '';
    for var Line: string in C.Groups[2].Value.Replace(#13, '').Split([#10]) do
    begin
      var Pm: TMatch:= TRegEx.Match(Line, '\b(?:procedure|function)\s+(\w+)');
      if not Pm.Success then
      begin
        Pending:= Pending + ' ' + Line;
        Continue;
      end;
      var Attrs: string:= Pending + ' ' + Line.Substring(0, Pm.Index - 1);
      Pending:= '';
      if not TRegEx.IsMatch(Attrs, '\[\s*Test\s*[\](]', [roIgnoreCase]) then Continue;
      var T: TDLBTarget:= Default(TDLBTarget);
      T.FixtureTest:= Cls + '.' + Pm.Groups[1].Value;
      var Summary: string:= TRegEx.Replace(Attrs, '<[^>]*>|///|\[[^\]]*\]', ' ');
      var Sm: TMatch:= TRegEx.Match(Attrs, '<summary>(.*?)</summary>');
      if Sm.Success then T.Phrases:= [Phrase(Sm.Groups[1].Value)];
      var Bm: TMatch:= TRegEx.Match(Body, '(?msi)^procedure\s+' + Cls + '\.' + Pm.Groups[1].Value + '\b.*?^end;');
      T.Text:= Pm.Groups[1].Value + ' | ' + Summary + ' | ' + (if Bm.Success then Literals(Bm.Value, T.Phrases) else '');
      Result:= Result + [T];
      if (Provider = '') and ContainsText(Attrs, 'TestCaseProvider') then Provider:= T.FixtureTest;
    end;
  end;
  var Consts: TDictionary<string, string>:= StringConsts(pUnitText);
  try
    for var R: TMatch in TRegEx.Matches(Body, 'TC4Registry\.Add\(\s*''(\w+)''\s*,\s*\[(.*?)\]', [roSingleLine]) do
    begin
      var Owner: string:= Provider;
      for var X: TDLBTarget in Result do
        if (X.CaseLabel = '') and X.FixtureTest.EndsWith('.' + R.Groups[1].Value, True) then Owner:= X.FixtureTest;
      if Owner = '' then Continue;
      for var V: TMatch in TRegEx.Matches(R.Groups[2].Value, RE_SQ + '|\w+') do
        AddCase(Result, Owner, CaseValue(V.Value, Consts));
    end;
    if Provider = '' then Exit;
    for var M: TMatch in TRegEx.Matches(Body, '(?<!TC4Registry)\.Add\(\s*(' + RE_SQ + '|\w+)') do
      AddCase(Result, Provider, CaseValue(M.Groups[1].Value, Consts));
  finally
    Consts.Free;
  end;
end;

function Score(const pLabel: string; const pLabelTokens: TArray<string>; const pTarget: TDLBTarget; const pTargetTokens: TDictionary<string, Boolean>): Double;
begin
  if MatchStr(Phrase(pLabel), pTarget.Phrases) then Exit(EXACT);
  if Length(pLabelTokens) = 0 then Exit(0);
  var Hit: Integer:= 0;
  for var W: string in pLabelTokens do
    if pTargetTokens.ContainsKey(W) then Inc(Hit);
  Result:= Hit / Length(pLabelTokens);
  if pTarget.CaseLabel <> '' then Result:= Result * (2 * Hit / (Length(pLabelTokens) + pTargetTokens.Count));
end;

type
  TPair3 = record
    L, T: Integer;
    S: Double;
  end;

class function TDLBMatcher.MatchOneToOne(const pLabels: TArray<string>; const pTargets: TArray<TDLBTarget>; out pUnmatched: TArray<string>): TArray<TDLBMatch>;
begin
  Result:= nil;
  pUnmatched:= nil;
  var TT: TObjectList<TDictionary<string, Boolean>>:= TObjectList<TDictionary<string, Boolean>>.Create;
  var Pairs: TList<TPair3>:= TList<TPair3>.Create;
  try
    for var T: TDLBTarget in pTargets do
    begin
      var D: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
      for var W: string in Tokens(T.Text) do D.AddOrSetValue(W, True);
      TT.Add(D);
    end;
    var Second: TArray<Double>;
    SetLength(Second, Length(pLabels));
    var Best: TArray<Double>;
    SetLength(Best, Length(pLabels));
    var Exacts: TArray<Integer>;
    SetLength(Exacts, Length(pLabels));
    for var I: Integer:= 0 to High(pLabels) do
    begin
      var LT: TArray<string>:= Tokens(pLabels[I]);
      for var J: Integer:= 0 to High(pTargets) do
      begin
        var P: TPair3;
        P.L:= I;
        P.T:= J;
        P.S:= Score(pLabels[I], LT, pTargets[J], TT[J]);
        if P.S >= EXACT then Inc(Exacts[I]);
        if P.S > Best[I] then
        begin
          Second[I]:= Best[I];
          Best[I]:= P.S;
        end
        else if P.S > Second[I] then
          Second[I]:= P.S;
        Pairs.Add(P);
      end;
    end;
    Pairs.Sort(TComparer<TPair3>.Construct(
      function(const A, B: TPair3): Integer
      begin
        Result:= CompareValue(B.S, A.S);
        if Result = 0 then Result:= A.L - B.L;
        if Result = 0 then Result:= A.T - B.T;
      end));
    var LDone: TArray<Boolean>;
    SetLength(LDone, Length(pLabels));
    var TDone: TArray<Boolean>;
    SetLength(TDone, Length(pTargets));
    for var P: TPair3 in Pairs do
    begin
      if LDone[P.L] or TDone[P.T] or (P.S < MATCH_THRESHOLD) then Continue;
      if P.S >= EXACT then
      begin
        if Exacts[P.L] > 1 then Continue;
      end
      else if P.S - Second[P.L] < MATCH_MARGIN then
        Continue;
      LDone[P.L]:= True;
      TDone[P.T]:= True;
      var M: TDLBMatch;
      M.LabelText:= pLabels[P.L];
      M.FixtureTest:= pTargets[P.T].FixtureTest;
      M.Score:= P.S;
      Result:= Result + [M];
    end;
    for var I: Integer:= 0 to High(pLabels) do
      if not LDone[I] then pUnmatched:= pUnmatched + [pLabels[I]];
  finally
    Pairs.Free;
    TT.Free;
  end;
end;

class function TDLBMatcher.RunArea(const pRoot, pArea, pLabelsDir, pOutDir: string): TDLBMatchStats;
begin
  Result:= Default(TDLBMatchStats);
  var AreaDir: string:= TPath.Combine(TPath.Combine(pRoot, DLP_AREAS_DIR), pArea);
  var Rows: TStringBuilder:= TStringBuilder.Create;
  var Un: TStringBuilder:= TStringBuilder.Create;
  try
    for var Line: string in TFile.ReadAllLines(TPath.Combine(AreaDir, 'TWINNED.txt')) do
    begin
      var M: TMatch:= TRegEx.Match(Line, '^\s*(run_\S+?\.ps1)\s*->\s*(DLT\.[\w\.]+)');
      if not M.Success then Continue;
      Inc(Result.Runners);
      var Base: string:= ChangeFileExt(M.Groups[1].Value, '');
      var LabelsFile: string:= '';
      for var F: string in TDirectory.GetFiles(pLabelsDir, '*' + Base + '.labels') do
        if SameText(ChangeFileExt(ExtractFileName(F), ''), Base) or ChangeFileExt(ExtractFileName(F), '').EndsWith('__' + Base, True) then
          LabelsFile:= F;
      var UnitFile: string:= TPath.Combine(AreaDir, M.Groups[2].Value + '.pas');
      if (LabelsFile = '') or not TFile.Exists(UnitFile) then
      begin
        Inc(Result.NoLabels);
        Un.Append(Base).Append(#9'(no .labels file or no twin unit)'#9#9'0'#13#10);
        Continue;
      end;
      var Key: string:= ChangeFileExt(ExtractFileName(LabelsFile), '');
      var Labels: TArray<string>;
      for var L: TDLPLabel in TDLParity.ParseLabels(TFile.ReadAllText(LabelsFile)) do Labels:= Labels + [L.Text];
      Inc(Result.Labels, Length(Labels));
      var Runner: string:= TDLParity.RunnerPath(pRoot, Key);
      var Mode: string:= if TFile.Exists(Runner) and ContainsText(TFile.ReadAllText(Runner), 'drag-lint') then 'exe' else 'none';
      var Left: TArray<string>;
      for var X: TDLBMatch in MatchOneToOne(Labels, Targets(TFile.ReadAllText(UnitFile)), Left) do
      begin
        Inc(Result.Matched);
        Rows.Append(Key).Append(#9).Append(X.LabelText).Append(#9).Append(X.FixtureTest).Append(#9).Append(Mode)
          .Append(#9'auto ').Append(FormatFloat('0.00', X.Score, TFormatSettings.Invariant)).Append(#13#10);
      end;
      for var S: string in Left do Un.Append(Key).Append(#9).Append(S).Append(#9#9'0'#13#10);
    end;
    TDirectory.CreateDirectory(pOutDir);
    TFile.WriteAllText(TPath.Combine(pOutDir, 'PARITY.tsv'), Rows.ToString, TEncoding.ANSI);
    TFile.WriteAllText(TPath.Combine(pOutDir, 'UNMATCHED.tsv'), Un.ToString, TEncoding.ANSI);
  finally
    Un.Free;
    Rows.Free;
  end;
end;

{ TDLBParityCli }

class function TDLBParityCli.Wants(const pArgs: TArray<string>): Boolean;
begin
  Result:= (Length(pArgs) > 0) and (SameText(pArgs[0], '--harvest-labels') or SameText(pArgs[0], '--match-parity'));
end;

function FindRepo: string;
begin
  Result:= ExtractFileDir(ParamStr(0));
  while Result <> '' do
  begin
    if TFile.Exists(TPath.Combine(Result, 'src\cli\drag-lint.dpr')) then Exit;
    var Up: string:= ExtractFileDir(Result);
    if SameText(Up, Result) then Break;
    Result:= Up;
  end;
  Result:= '';
end;

class function TDLBParityCli.Main(const pArgs: TArray<string>): Integer;
begin
  var Repo: string:= '';
  var OutDir: string:= '';
  var LabelsDir: string:= '';
  var Area: string:= '';
  var LogDirs: TArray<string>;
  var I: Integer:= 1;
  if SameText(pArgs[0], '--match-parity') then
  begin
    if Length(pArgs) < 2 then
    begin
      Writeln('DLBattery: --match-parity needs an area name');
      Exit(EXIT_USAGE);
    end;
    Area:= pArgs[1];
    I:= 2;
  end;
  while I < Length(pArgs) do
  begin
    var A: string:= pArgs[I];
    var V: string:= if I + 1 < Length(pArgs) then pArgs[I + 1] else '';
    if SameText(A, '--repo') then Repo:= V
    else if SameText(A, '--out') then OutDir:= V
    else if SameText(A, '--labels') then LabelsDir:= V
    else if SameText(A, '--log-dir') then LogDirs:= LogDirs + [V]
    else
    begin
      Writeln('DLBattery: unknown parity argument ', A);
      Exit(EXIT_USAGE);
    end;
    Inc(I, 2);
  end;
  if Repo = '' then Repo:= FindRepo;
  if Repo = '' then
  begin
    Writeln('DLBattery: repo root not found (pass --repo)');
    Exit(EXIT_USAGE);
  end;
  if LabelsDir = '' then LabelsDir:= TPath.Combine(Repo, DLP_LABELS_DIR);
  if Area = '' then
  begin
    var Why: string:= TDLBHarvest.SeedLogProblem(LogDirs);
    if Why <> '' then
    begin
      Writeln('DLBattery: HARVEST FAILED: ', Why);
      Exit(EXIT_NOSEED);
    end;
    var St: TDLBHarvestStats:= TDLBHarvest.Run(Repo, LogDirs, if OutDir = '' then LabelsDir else OutDir);
    Writeln(Format('HARVEST runners=%d with_log=%d empty=%d labels=%d out=%s',
      [St.Runners, St.WithLog, St.Empty, St.Labels, if OutDir = '' then LabelsDir else OutDir]));
  end
  else
  begin
    if OutDir = '' then OutDir:= TPath.Combine(TPath.Combine(Repo, DLP_AREAS_DIR), Area);
    var Ms: TDLBMatchStats:= TDLBMatcher.RunArea(Repo, Area, LabelsDir, OutDir);
    Writeln(Format('MATCH area=%s runners=%d no_labels=%d labels=%d matched=%d rate=%s%% out=%s',
      [Area, Ms.Runners, Ms.NoLabels, Ms.Labels, Ms.Matched,
       FormatFloat('0.0', if Ms.Labels = 0 then 0.0 else PERCENT * Ms.Matched / Ms.Labels, TFormatSettings.Invariant), OutDir]));
  end;
  Result:= EXIT_OK;
end;

end.