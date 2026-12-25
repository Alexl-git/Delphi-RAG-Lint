unit DLT.Parity.Core;

/// <summary>The parity gate's data model and rules (DTEST-PARITY plan, section 2): the frozen runner label
/// lists (tests\dltester\parity\labels\*.labels), the per-area PARITY.tsv / RED.tsv maps, AGREE.tsv, the
/// DELETED rows of the areas' TWINNED.txt and PS-COUNT.txt, plus the mechanical checks P1, P2, P3, P6, P7
/// and P8 over them.</summary>
/// <remarks>Pure file reading under one root (the repo root, or a planted fixture root in the self-tests):
/// no engine, no process, no writes. Test existence (P2 / P3) is asked through a TDLPTestLookup, so the
/// checks run against the DUnitX registry inside DLTester1 and against a fake registry in the planted RED
/// controls. Shared with DLBattery.exe (--harvest-labels / --match-parity) and with lane GATE-B (P4 / P5),
/// which may call ReadTsv, AreaFiles and LoadRows. Not thread-safe; one checker per thread.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections;

const
  /// <summary>Folder of the frozen .labels files, relative to the repo root.</summary>
  DLP_LABELS_DIR = 'tests\dltester\parity\labels';
  /// <summary>Folder of the DLTester areas, relative to the repo root.</summary>
  DLP_AREAS_DIR = 'tests\dltester\areas';
  /// <summary>The same-build exe-mode verdict pairs, relative to the repo root.</summary>
  DLP_AGREE_FILE = 'tests\dltester\parity\AGREE.tsv';
  /// <summary>The PowerShell file-count ratchet, relative to the repo root.</summary>
  DLP_PSCOUNT_FILE = 'tests\dltester\parity\PS-COUNT.txt';
  /// <summary>The scripts below tests\ that stay, one per line: path TAB reason TAB owner TAB references.</summary>
  DLP_PSKEEP_FILE = 'tests\PS-KEEP.txt';

type
  /// <summary>One line of a .labels file: one assertion label of a PowerShell runner.</summary>
  TDLPLabel = record
    /// <summary>The label as printed or written by the runner (normalised: see TDLParity.NormLabel).</summary>
    Text: string;
    /// <summary>static, runtime or static+runtime.</summary>
    Source: string;
    /// <summary>How often the label printed in one run (a loop prints it n times); at least 1.</summary>
    Multiplicity: Integer;
    /// <summary>Free flags: KNOWN-RED &lt;defect id&gt;, SKIP-ARM &lt;why&gt;, SEED-FAIL; empty when none.</summary>
    Flags: string;
  end;

  /// <summary>One PARITY.tsv row: a runner label mapped to one twin test.</summary>
  TDLPRow = record
    /// <summary>The runner key (see TDLParity.RunnerKey).</summary>
    RunnerKey: string;
    /// <summary>The label text, as in the .labels file.</summary>
    LabelText: string;
    /// <summary>Fixture.Test (DUnitX fixture class name, dot, test method name).</summary>
    FixtureTest: string;
    /// <summary>exe or none.</summary>
    Mode: string;
    /// <summary>Free note; auto for an auto-matcher row.</summary>
    Note: string;
    /// <summary>The area folder the row was read from (not a file column).</summary>
    Area: string;
  end;

  /// <summary>One RED.tsv row: the flip-build-run proof of one twin test.</summary>
  TDLPRed = record
    /// <summary>Fixture.Test.</summary>
    FixtureTest: string;
    /// <summary>The expectation that was flipped for the RED build.</summary>
    Flipped: string;
    /// <summary>The failure text the flipped build printed.</summary>
    Observed: string;
    /// <summary>The area folder the row was read from (not a file column).</summary>
    Area: string;
    /// <summary>Number of TAB-separated fields on the line.</summary>
    FieldCount: Integer;
  end;

  /// <summary>One DELETED row of an area's TWINNED.txt.</summary>
  TDLPDeleted = record
    /// <summary>The runner file name, e.g. run_doc_cap.ps1.</summary>
    Runner: string;
    /// <summary>The whole TWINNED.txt line.</summary>
    Row: string;
    /// <summary>The area folder.</summary>
    Area: string;
  end;

  /// <summary>What the test registry knows about one Fixture.Test.</summary>
  TDLPTestInfo = record
    /// <summary>True when the fixture is registered and has a [Test] method of that name.</summary>
    Found: Boolean;
    /// <summary>True when the test is [Ignore]d or [Test(False)].</summary>
    Ignored: Boolean;
    /// <summary>0 = a plain test; n = n [TestCase] attributes; -1 = a [TestCaseProvider] (count known only at run time).</summary>
    Cases: Integer;
  end;

  /// <summary>Answers TDLPTestInfo for a Fixture.Test name.</summary>
  TDLPTestLookup = reference to function(const pFixtureTest: string): TDLPTestInfo;

  /// <summary>File formats and repo layout of the parity gate.</summary>
  TDLParity = class
  public
    /// <summary>Reads an ASCII TSV file into rows of fields.</summary>
    /// <param name="pPath">The file; a missing file gives no rows.</param>
    /// <returns>One array of fields per line; blank lines and lines starting with # are skipped.</returns>
    class function ReadTsv(const pPath: string): TArray<TArray<string>>;
    /// <summary>Every tests\dltester\areas\*\&lt;pFileName&gt; that exists.</summary>
    /// <param name="pRoot">Repo (or fixture) root.</param>
    /// <param name="pFileName">PARITY.tsv, RED.tsv, TWINNED.txt, ...</param>
    /// <returns>Full paths, sorted.</returns>
    class function AreaFiles(const pRoot, pFileName: string): TArray<string>;
    /// <summary>Every PARITY.tsv row of every area.</summary>
    /// <param name="pRoot">Repo (or fixture) root.</param>
    /// <returns>The rows, with Area filled; a line with fewer than 3 fields is kept with empty fields.</returns>
    class function LoadRows(const pRoot: string): TArray<TDLPRow>;
    /// <summary>Every RED.tsv row of every area.</summary>
    /// <param name="pRoot">Repo (or fixture) root.</param>
    /// <returns>The rows, with Area and FieldCount filled.</returns>
    class function LoadReds(const pRoot: string): TArray<TDLPRed>;
    /// <summary>Every TWINNED.txt line of every area whose first word is a .ps1 runner and that carries the word DELETED.</summary>
    /// <param name="pRoot">Repo (or fixture) root.</param>
    /// <returns>The deleted rows.</returns>
    class function LoadDeleted(const pRoot: string): TArray<TDLPDeleted>;
    /// <summary>Normalises a label: TABs become spaces, whitespace runs collapse to one space, ends trimmed.</summary>
    /// <param name="pText">Raw label.</param>
    /// <returns>The normalised label.</returns>
    class function NormLabel(const pText: string): string;
    /// <summary>Parses the text of a .labels file.</summary>
    /// <param name="pText">File text (CRLF or LF).</param>
    /// <returns>The labels; a missing or bad multiplicity reads as 1.</returns>
    class function ParseLabels(const pText: string): TArray<TDLPLabel>;
    /// <summary>Formats labels as .labels lines (TAB-separated, CRLF, no header).</summary>
    /// <param name="pLabels">The labels.</param>
    /// <returns>The text.</returns>
    class function FormatLabels(const pLabels: TArray<TDLPLabel>): string;
    /// <summary>The runner keys that have a .labels file.</summary>
    /// <param name="pRoot">Repo (or fixture) root.</param>
    /// <returns>Keys, sorted.</returns>
    class function LabelKeys(const pRoot: string): TArray<string>;
    /// <summary>The runner key of a runner path: tests\autodoc\run_doc_cap.ps1 gives autodoc__run_doc_cap.</summary>
    /// <param name="pRelPath">Path relative to the repo root (a leading tests\ is dropped; / and \ both separate).</param>
    /// <returns>The key.</returns>
    class function RunnerKey(const pRelPath: string): string;
    /// <summary>The runner path of a key (the inverse of RunnerKey).</summary>
    /// <param name="pRoot">Repo (or fixture) root.</param>
    /// <param name="pKey">Runner key.</param>
    /// <returns>The full path of tests\...\&lt;runner&gt;.ps1 (it need not exist).</returns>
    class function RunnerPath(const pRoot, pKey: string): string;
    /// <summary>Counts the *.ps1 files under tests\ (exact extension; .ps1xml is not counted).</summary>
    /// <param name="pRoot">Repo (or fixture) root.</param>
    /// <returns>The count.</returns>
    class function CountPs1(const pRoot: string): Integer;
  end;

  /// <summary>The parity checks over one root. Each Check* returns one message per violation (empty = green).</summary>
  /// <remarks>Scope: the runner keys that have a .labels file (P1), every PARITY.tsv / RED.tsv row (P2, P3),
  /// every TWINNED.txt DELETED row (P6, P8) and the whole tests\ tree (P7). Loads the files once, in Create.</remarks>
  TDLParityChecker = class
  strict private
    FRoot: string;
    FLookup: TDLPTestLookup;
    FKeys: TArray<string>;
    FRows: TArray<TDLPRow>;
    FReds: TArray<TDLPRed>;
    FDeleted: TArray<TDLPDeleted>;
    function KeyOfRunner(const pRunner: string; out pKey: string): Boolean;
    function RedFor(const pFixtureTest, pArea: string; out pRed: TDLPRed): Boolean;
  public
    /// <summary>Loads every gate file under pRoot.</summary>
    /// <param name="pRoot">Repo (or fixture) root.</param>
    /// <param name="pLookup">The test registry; must not be nil.</param>
    constructor Create(const pRoot: string; const pLookup: TDLPTestLookup);
    /// <summary>P1 coverage: every label maps to a PARITY row; a label printed n times maps to tests with n cases in all, or to a loop test (RED row says loop).</summary>
    /// <returns>Violations.</returns>
    function CheckP1: TArray<string>;
    /// <summary>P2 existence: every mapped Fixture.Test is a registered [Test] and not ignored.</summary>
    /// <returns>Violations.</returns>
    function CheckP2: TArray<string>;
    /// <summary>P3 RED: every mapped test has a RED.tsv row in its area with three non-empty fields, and every RED row names a registered test.</summary>
    /// <returns>Violations.</returns>
    function CheckP3: TArray<string>;
    /// <summary>P6 AGREE / deletion: a DELETED runner is gone from disk, has a .labels file and an exe-mode AGREE row (PASS/PASS or the same KNOWN-RED on both sides).</summary>
    /// <returns>Violations.</returns>
    function CheckP6: TArray<string>;
    /// <summary>P7 ratchet: the number of tests\**\*.ps1 is at most PS-COUNT.txt.</summary>
    /// <returns>Violations.</returns>
    function CheckP7: TArray<string>;
    /// <summary>P8 no partial words: a DELETED runner's TWINNED row and the Mode / Note of its PARITY rows hold no PARTIAL, EDITOR-ONLY, UNTWINNED or NOT twinned.</summary>
    /// <returns>Violations.</returns>
    function CheckP8: TArray<string>;
    /// <summary>P9 AGREE uniqueness: no two AGREE.tsv rows share the same runner key and mode (a merge union can append a second row for a key; the P6 lookup then silently accepts either).</summary>
    /// <returns>Violations, one per duplicated key.</returns>
    function CheckP9: TArray<string>;
    /// <summary>P10 keep list: the .ps1 files below tests\ are exactly those of PS-KEEP.txt, and each has a reason.</summary>
    /// <returns>Violations: a script that is not listed, a listed one that is gone, a row without a reason, a path given twice, a missing list.</returns>
    function CheckP10: TArray<string>;
    /// <summary>The runner keys in scope (those with a .labels file).</summary>
    property Keys: TArray<string> read FKeys;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Types,
  System.StrUtils,
  System.RegularExpressions;

const
  TAB = #9;
  CRLF = #13#10;
  KEY_SEP = '__';
  LABELS_EXT = '.labels';
  PS1_EXT = '.ps1';
  /// PARITY.tsv / AGREE.tsv / .labels column numbers (0-based)
  COL_2 = 2;
  COL_3 = 3;
  COL_4 = 4;
  /// a RED.tsv row has three fields: Fixture.Test, flipped expectation, observed failure
  RED_FIELDS = 3;

{ TDLParity }

class function TDLParity.ReadTsv(const pPath: string): TArray<TArray<string>>;
begin
  Result:= nil;
  if not TFile.Exists(pPath) then Exit;
  for var Line: string in TFile.ReadAllLines(pPath, TEncoding.ANSI) do  // dl:ok taint-path-traversal@3cfc -- REVIEWED 2026-12-08 GATE-A: test harness reads the repo named by DLTESTER_REPO (the tester's own repo root); no untrusted input
  begin
    var S: string:= Line.TrimRight([#13, #10]);
    if (S.Trim = '') or S.StartsWith('#') then Continue;
    Result:= Result + [S.Split([TAB])];
  end;
end;

class function TDLParity.AreaFiles(const pRoot, pFileName: string): TArray<string>;
begin
  Result:= nil;
  var Areas: string:= TPath.Combine(pRoot, DLP_AREAS_DIR);
  if not TDirectory.Exists(Areas) then Exit;
  for var D: string in TDirectory.GetDirectories(Areas) do
  begin
    var F: string:= TPath.Combine(D, pFileName);
    if TFile.Exists(F) then Result:= Result + [F];
  end;
  TArray.Sort<string>(Result);
end;

function Field(const pFields: TArray<string>; pIndex: Integer): string;
begin
  Result:= if (pIndex >= 0) and (pIndex < Length(pFields)) then pFields[pIndex].Trim else '';
end;

function AreaOf(const pFile: string): string;
begin
  Result:= ExtractFileName(ExcludeTrailingPathDelimiter(ExtractFilePath(pFile)));
end;

class function TDLParity.LoadRows(const pRoot: string): TArray<TDLPRow>;
begin
  Result:= nil;
  for var F: string in AreaFiles(pRoot, 'PARITY.tsv') do
    for var Fs: TArray<string> in ReadTsv(F) do
    begin
      var R: TDLPRow;
      R.RunnerKey:= Field(Fs, 0);
      R.LabelText:= NormLabel(Field(Fs, 1));
      R.FixtureTest:= Field(Fs, COL_2);
      R.Mode:= Field(Fs, COL_3);
      R.Note:= Field(Fs, COL_4);
      R.Area:= AreaOf(F);
      Result:= Result + [R];
    end;
end;

class function TDLParity.LoadReds(const pRoot: string): TArray<TDLPRed>;
begin
  Result:= nil;
  for var F: string in AreaFiles(pRoot, 'RED.tsv') do
    for var Fs: TArray<string> in ReadTsv(F) do
    begin
      var R: TDLPRed;
      R.FixtureTest:= Field(Fs, 0);
      R.Flipped:= Field(Fs, 1);
      R.Observed:= Field(Fs, COL_2);
      R.FieldCount:= Length(Fs);
      R.Area:= AreaOf(F);
      Result:= Result + [R];
    end;
end;

class function TDLParity.LoadDeleted(const pRoot: string): TArray<TDLPDeleted>;
begin
  Result:= nil;
  for var F: string in AreaFiles(pRoot, 'TWINNED.txt') do
    for var Line: string in TFile.ReadAllLines(F, TEncoding.ANSI) do
    begin
      var M: TMatch:= TRegEx.Match(Line, '^\s*(\S+\.ps1)\b.*\bDELETED\b', [roIgnoreCase]);
      if not M.Success then Continue;
      var D: TDLPDeleted;
      D.Runner:= M.Groups[1].Value;
      D.Row:= Line.Trim;
      D.Area:= AreaOf(F);
      Result:= Result + [D];
    end;
end;

class function TDLParity.NormLabel(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText.Replace(TAB, ' '), '\s+', ' ').Trim;
end;

class function TDLParity.ParseLabels(const pText: string): TArray<TDLPLabel>;
begin
  Result:= nil;
  for var Line: string in pText.Replace(#13, '').Split([#10]) do
  begin
    if (Line.Trim = '') or Line.StartsWith('#') then Continue;
    var Fs: TArray<string>:= Line.Split([TAB]);
    var L: TDLPLabel;
    L.Text:= NormLabel(Field(Fs, 0));
    L.Source:= Field(Fs, 1);
    L.Multiplicity:= StrToIntDef(Field(Fs, COL_2), 1);
    if L.Multiplicity < 1 then L.Multiplicity:= 1;
    L.Flags:= Field(Fs, COL_3);
    Result:= Result + [L];
  end;
end;

class function TDLParity.FormatLabels(const pLabels: TArray<TDLPLabel>): string;
begin
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    for var L: TDLPLabel in pLabels do
      SB.Append(NormLabel(L.Text)).Append(TAB).Append(L.Source).Append(TAB)
        .Append(IntToStr(L.Multiplicity)).Append(TAB).Append(NormLabel(L.Flags)).Append(CRLF);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

class function TDLParity.LabelKeys(const pRoot: string): TArray<string>;
begin
  Result:= nil;
  var Dir: string:= TPath.Combine(pRoot, DLP_LABELS_DIR);
  if not TDirectory.Exists(Dir) then Exit;
  for var F: string in TDirectory.GetFiles(Dir, '*' + LABELS_EXT) do  // dl:ok taint-path-traversal@c3cf -- REVIEWED 2026-12-08 GATE-A: test harness reads the repo named by DLTESTER_REPO (the tester's own repo root); no untrusted input
    if SameText(ExtractFileExt(F), LABELS_EXT) then
      Result:= Result + [ChangeFileExt(ExtractFileName(F), '')];
  TArray.Sort<string>(Result);
end;

class function TDLParity.RunnerKey(const pRelPath: string): string;
begin
  var S: string:= pRelPath.Replace('/', '\').Trim;
  if S.StartsWith('tests\', True) then S:= S.Substring(Length('tests\'));
  if SameText(ExtractFileExt(S), PS1_EXT) then S:= ChangeFileExt(S, '');
  Result:= S.Replace('\', KEY_SEP);
end;

class function TDLParity.RunnerPath(const pRoot, pKey: string): string;
begin
  Result:= TPath.Combine(pRoot, 'tests\' + pKey.Replace(KEY_SEP, '\') + PS1_EXT);
end;

class function TDLParity.CountPs1(const pRoot: string): Integer;
begin
  Result:= 0;
  var Dir: string:= TPath.Combine(pRoot, 'tests');
  if not TDirectory.Exists(Dir) then Exit;
  for var F: string in TDirectory.GetFiles(Dir, '*' + PS1_EXT, TSearchOption.soAllDirectories) do  // dl:ok taint-path-traversal@fe05 -- REVIEWED 2026-12-08 GATE-A: test harness reads the repo named by DLTESTER_REPO (the tester's own repo root); no untrusted input
    if SameText(ExtractFileExt(F), PS1_EXT) then Inc(Result);
end;

{ TDLParityChecker }

function TDLParityChecker.KeyOfRunner(const pRunner: string; out pKey: string): Boolean;
begin
  pKey:= '';
  var Base: string:= ChangeFileExt(pRunner, '');
  var Hits: Integer:= 0;
  for var K: string in FKeys do
    if SameText(K, Base) or K.EndsWith(KEY_SEP + Base, True) then
    begin
      pKey:= K;
      Inc(Hits);
    end;
  Result:= Hits = 1;
end;

function TDLParityChecker.RedFor(const pFixtureTest, pArea: string; out pRed: TDLPRed): Boolean;
begin
  pRed:= Default(TDLPRed);
  for var R: TDLPRed in FReds do
    if SameText(R.FixtureTest, pFixtureTest) and SameText(R.Area, pArea) then
    begin
      pRed:= R;
      Exit(True);
    end;
  Result:= False;
end;

constructor TDLParityChecker.Create(const pRoot: string; const pLookup: TDLPTestLookup);
begin
  inherited Create;
  FRoot:= pRoot;
  FLookup:= pLookup;
  FKeys:= TDLParity.LabelKeys(pRoot);
  FRows:= TDLParity.LoadRows(pRoot);
  FReds:= TDLParity.LoadReds(pRoot);
  FDeleted:= TDLParity.LoadDeleted(pRoot);
end;

function TDLParityChecker.CheckP1: TArray<string>;
begin
  Result:= nil;
  for var K: string in FKeys do
  begin
    var Path: string:= TPath.Combine(TPath.Combine(FRoot, DLP_LABELS_DIR), K + LABELS_EXT);
    for var L: TDLPLabel in TDLParity.ParseLabels(TFile.ReadAllText(Path, TEncoding.ANSI)) do  // dl:ok taint-path-traversal@c576 -- REVIEWED 2026-12-08 GATE-A: test harness reads the repo named by DLTESTER_REPO (the tester's own repo root); no untrusted input
    begin
      var Mapped: Integer:= 0;
      var Capacity: Int64:= 0;
      var Loop: Boolean:= False;
      for var R: TDLPRow in FRows do
      begin
        if not (SameText(R.RunnerKey, K) and (R.LabelText = L.Text)) then Continue;
        Inc(Mapped);
        var Info: TDLPTestInfo:= FLookup(R.FixtureTest);
        Capacity:= Capacity + (if Info.Cases < 0 then L.Multiplicity else if Info.Cases > 0 then Info.Cases else 1);
        var Red: TDLPRed;
        if RedFor(R.FixtureTest, R.Area, Red) and (ContainsText(Red.Flipped, 'loop') or ContainsText(Red.Observed, 'loop')) then
          Loop:= True;
      end;
      if Mapped = 0 then
        Result:= Result + [K + ': label "' + L.Text + '" maps to no PARITY.tsv row']
      else if (Capacity < L.Multiplicity) and not Loop then
        Result:= Result + [Format('%s: label "%s" printed %d times, mapped tests have %d case(s) and no RED row shows a loop',
          [K, L.Text, L.Multiplicity, Capacity])];
    end;
  end;
end;

function TDLParityChecker.CheckP2: TArray<string>;
begin
  Result:= nil;
  for var R: TDLPRow in FRows do
  begin
    var Info: TDLPTestInfo:= FLookup(R.FixtureTest);
    if not Info.Found then
      Result:= Result + [R.Area + ': ' + R.RunnerKey + ' maps "' + R.LabelText + '" to ' + R.FixtureTest + ', which is not a registered test']
    else if Info.Ignored then
      Result:= Result + [R.Area + ': ' + R.RunnerKey + ' maps "' + R.LabelText + '" to ' + R.FixtureTest + ', which is ignored'];
  end;
end;

function TDLParityChecker.CheckP3: TArray<string>;
begin
  Result:= nil;
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var R: TDLPRow in FRows do
    begin
      var Id: string:= UpperCase(R.Area + '|' + R.FixtureTest);
      if Seen.ContainsKey(Id) then Continue;
      Seen.Add(Id, True);
      var Red: TDLPRed;
      if not RedFor(R.FixtureTest, R.Area, Red) then
        Result:= Result + [R.Area + ': ' + R.FixtureTest + ' has no RED.tsv row']
      else if (Red.FieldCount < RED_FIELDS) or (Red.Flipped = '') or (Red.Observed = '') then
        Result:= Result + [R.Area + ': ' + R.FixtureTest + ' RED.tsv row needs Fixture.Test, flipped expectation and observed failure (3 non-empty fields)'];
    end;
  finally
    Seen.Free;
  end;
  for var Red: TDLPRed in FReds do
    if not FLookup(Red.FixtureTest).Found then
      Result:= Result + [Red.Area + ': RED.tsv names ' + Red.FixtureTest + ', which is not a registered test'];
end;

function TDLParityChecker.CheckP6: TArray<string>;
begin
  Result:= nil;
  var Agree: TArray<TArray<string>>:= TDLParity.ReadTsv(TPath.Combine(FRoot, DLP_AGREE_FILE));
  for var D: TDLPDeleted in FDeleted do
  begin
    var K: string;
    if not KeyOfRunner(D.Runner, K) then
    begin
      Result:= Result + [D.Area + ': DELETED ' + D.Runner + ' has no (or no unique) .labels file in ' + DLP_LABELS_DIR];
      Continue;
    end;
    if TFile.Exists(TDLParity.RunnerPath(FRoot, K)) then
      Result:= Result + [D.Area + ': DELETED ' + D.Runner + ' still exists (' + TDLParity.RunnerPath(FRoot, K) + ')'];
    var Ok: Boolean:= False;
    for var Fs: TArray<string> in Agree do
    begin
      if not SameText(Field(Fs, 0), K) or not SameText(Field(Fs, COL_4), 'exe') then Continue;
      var Rv: string:= Field(Fs, COL_2);
      var Tv: string:= Field(Fs, COL_3);
      if (SameText(Rv, 'PASS') and SameText(Tv, 'PASS')) or (Rv.StartsWith('KNOWN-RED', True) and SameText(Rv, Tv)) then
        Ok:= True;
    end;
    if not Ok then
      Result:= Result + [D.Area + ': DELETED ' + K + ' has no exe-mode AGREE.tsv row with PASS/PASS or the same KNOWN-RED on both sides'];
  end;
end;

function TDLParityChecker.CheckP9: TArray<string>;
begin
  Result:= nil;
  var Seen: TStringList:= TStringList.Create;
  try
    Seen.CaseSensitive:= False;
    for var Fs: TArray<string> in TDLParity.ReadTsv(TPath.Combine(FRoot, DLP_AGREE_FILE)) do
    begin
      var Id: string:= Field(Fs, 0) + TAB + Field(Fs, COL_4);
      if Seen.IndexOf(Id) >= 0 then
        Result:= Result + ['AGREE.tsv: duplicate key ' + Field(Fs, 0) + ' (mode ' + Field(Fs, COL_4) + ')']
      else
        Seen.Add(Id);
    end;
  finally
    Seen.Free;
  end;
end;

function TDLParityChecker.CheckP7: TArray<string>;
begin
  Result:= nil;
  var F: string:= TPath.Combine(FRoot, DLP_PSCOUNT_FILE);
  if not TFile.Exists(F) then
  begin
    Result:= [DLP_PSCOUNT_FILE + ' is missing (the .ps1 ratchet)'];
    Exit;
  end;
  var Limit: Integer:= StrToIntDef(TFile.ReadAllText(F, TEncoding.ANSI).Trim, -1);  // dl:ok taint-path-traversal@829e -- REVIEWED 2026-12-08 GATE-A: test harness reads the repo named by DLTESTER_REPO (the tester's own repo root); no untrusted input
  if Limit < 0 then
  begin
    Result:= [DLP_PSCOUNT_FILE + ' does not hold a number'];
    Exit;
  end;
  var N: Integer:= TDLParity.CountPs1(FRoot);
  if N > Limit then
    Result:= [Format('tests\ holds %d .ps1 file(s), the ratchet %s allows %d: new tests are DLTester tests', [N, DLP_PSCOUNT_FILE, Limit])];
end;

function TDLParityChecker.CheckP10: TArray<string>;
begin
  Result:= nil;
  var F: string:= TPath.Combine(FRoot, DLP_PSKEEP_FILE);
  if not TFile.Exists(F) then Exit(TArray<string>.Create(DLP_PSKEEP_FILE + ' is missing'));
  var Keep: TStringList:= TStringList.Create;
  try
    Keep.CaseSensitive:= False;
    for var Fs: TArray<string> in TDLParity.ReadTsv(F) do
    begin
      var P: string:= Field(Fs, 0).Trim.Replace('/', '\');
      if Keep.IndexOf(P) >= 0 then Result:= Result + [DLP_PSKEEP_FILE + ': given twice: ' + P];
      Keep.Add(P);
      if Field(Fs, 1).Trim = '' then Result:= Result + [DLP_PSKEEP_FILE + ': no reason for ' + P];
      if not TFile.Exists(TPath.Combine(FRoot, P)) then Result:= Result + [DLP_PSKEEP_FILE + ': the file is gone, delete the row: ' + P];
    end;
    for var S: string in TDirectory.GetFiles(TPath.Combine(FRoot, 'tests'), '*.ps1', TSearchOption.soAllDirectories) do
    begin
      var Rel: string:= S.Substring(Length(IncludeTrailingPathDelimiter(FRoot)));
      if Keep.IndexOf(Rel) < 0 then Result:= Result + [Rel + ' is not in ' + DLP_PSKEEP_FILE + ': write the test in Delphi (tests\dltester\README.md)'];
    end;
  finally
    Keep.Free;
  end;
end;

function PartialWord(const pText: string): string;
begin
  Result:= '';
  for var W: string in ['PARTIAL', 'EDITOR-ONLY', 'UNTWINNED'] do
    if pText.Contains(W) then Exit(W);
  if ContainsText(pText, 'NOT twinned') then Result:= 'NOT twinned';
end;

function TDLParityChecker.CheckP8: TArray<string>;
begin
  Result:= nil;
  for var D: TDLPDeleted in FDeleted do
  begin
    var W: string:= PartialWord(D.Row);
    if W <> '' then Result:= Result + [D.Area + ': DELETED ' + D.Runner + ' TWINNED.txt row says ' + W];
    var K: string;
    if not KeyOfRunner(D.Runner, K) then Continue;
    for var R: TDLPRow in FRows do
      if SameText(R.RunnerKey, K) then
      begin
        W:= PartialWord(R.Mode + ' ' + R.Note);
        if W <> '' then Result:= Result + [R.Area + ': DELETED ' + K + ' PARITY row "' + R.LabelText + '" says ' + W];
      end;
  end;
end;
end.
