unit DLT.Ps2604a.BacklogIndexGuard;

/// <summary>Twin of run_backlog_index_guard.ps1: the backlog is a database, so enumerate docs\INBOX-*.md and docs\BACKLOG-*.md and fail when the counts the INBOX index states disagree with what is on disk. 1 every note carries a `dl:backlog status=` header with a known value,
/// 2 the editor-integration folder is represented by an INBOX pointer,
/// 3 INBOX-INDEX.md states total / open / retired three times (dl:counts comment, two headlines, the status table) and all must equal the enumeration,.
/// 4 two controls: a planted unstamped note makes the guard red, and the update writer rewrites drifted counts back.</summary>
/// <remarks>All 16 checks of the runner, one test case each.
/// The docs root is DLTESTER_BACKLOG_DOCS when set (the runner's -Root), else docs\ of the repo under test.
/// The whole backlog is gitignored: a clean checkout has none, and then every test is a SKIP (the runner exited 0 with SKIP), exactly as the runner. Against the owner's real tree the twin is NOT a skip and is red when the index counts drifted - the same verdict as the runner.
/// DLTESTER_BACKLOG_UPDATE=1 is the runner's -Update: it rewrites the derived numbers of INBOX-INDEX.md in the docs root from the enumeration before checking (the one writer of those counts; point DLTESTER_BACKLOG_DOCS at a COPY unless the real index is meant). The runner's self-test respawned itself with pwsh; the twin evaluates the same rules in process on a scratch copy.
/// Deliberate sharpening: the planted-note control asserts that the HEADER check names the planted note (the runner only asked for any failure, and its scratch copy has no INBOX-Done, so the control could pass without the plant).
/// A check the runner printed only on a mismatch (the two "checkable form" lines and the dl:counts line) is recorded green when the pattern is found. Category ps2604a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_backlog_index_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2604a')]
  TDLPs2604aBacklogIndexGuardTest = class
  strict private
    FRec: TS8Rec;
    FSkip: string;
  public
    /// <summary>Evaluates the guard once over the docs root.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1BacklogIndexCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Types,
  System.Math,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.T2c4.Common,
  DLT.Paths,
  DLT.WorkDir;

type
  /// <summary>Receives one check of the guard: id, verdict, detail.</summary>
  TCheckSink = reference to procedure(const pId: string; pOk: Boolean; const pDetail: string);

const
  METHOD_NAME = 'T1BacklogIndexCheck';
  ENV_DOCS = 'DLTESTER_BACKLOG_DOCS';
  ENV_UPDATE = 'DLTESTER_BACKLOG_UPDATE';
  INDEX_FILE = 'INBOX-INDEX.md';
  DONE_DIR = 'INBOX-Done';
  EDITOR_DIR = 'BACKLOG-editor-integration';
  HEADER_LINES = 3;
  DRIFT = '9999';
  ID_HEADER = 'every backlog note carries a dl:backlog status header';
  ID_VALID = 'every status is one of the known values';
  ID_POINTER = 'the editor-integration folder (<*> note(s)) is represented by an INBOX pointer';
  ID_TOTAL = 'INBOX-INDEX total matches the enumeration (<*>)';
  ID_OPEN = 'INBOX-INDEX open count matches (<*>)';
  ID_RETIRED = 'INBOX-INDEX retired count matches (<*>)';
  ID_BL_TOTAL = 'the BACKLOG INDEX headline states the real total (<*>)';
  ID_BL_OPEN = 'the BACKLOG INDEX headline states the real open count (<*>)';
  ID_BL_FORM = 'the BACKLOG INDEX headline states its counts in a checkable form';
  ID_IN_TOTAL = 'the INBOX index headline states the real note count (<*>)';
  ID_IN_OPEN = 'the INBOX index headline states the real open count (<*>)';
  ID_IN_FORM = 'the INBOX index headline states its counts in a checkable form';
  ID_TABLE = 'the status table''s per-status counts match (<*> row(s) checked)';
  ID_COUNTS = 'INBOX-INDEX.md carries a dl:counts line';
  ID_PLANT = 'POSITIVE CONTROL: a planted unstamped note makes this guard FAIL';
  ID_UPDATE = 'UPDATE CONTROL: -Update rewrites drifted counts in a scratch index back to the enumeration';
  PAT_COUNTS = 'dl:counts\s+total=(\d+)\s+open=(\d+)\s+retired=(\d+)';
  PAT_BL_HEAD = '(?m)^#\s+BACKLOG INDEX\s+--\s+(\d+)\s+notes on disk,\s+(\d+)\s+of them\s+`open`';
  PAT_IN_HEAD = '(?m)^#\s+INBOX index\s+--\s+(\d+)\s+notes,\s+(\d+)\s+of them\s+`open`';
  SKIP_NOTE = 'SKIP: an earlier check failed, the runner printed nothing for this one';
  PLANT_NAME = 'INBOX-zz-synthetic-unstamped.md';
  PLANT_TEXT = '# a planted note with no dl:backlog header';

var
  GValid: TArray<string>;
  GTerminal: TArray<string>;

/// <summary>Whether a string is one of the array's elements.</summary>
/// <param name="pArr">The strings.</param>
/// <param name="pValue">The value.</param>
/// <returns>True when found (ordinal).</returns>
function InArr(const pArr: TArray<string>; const pValue: string): Boolean;
begin
  Result:= False;
  for var S: string in pArr do
    if S = pValue then
      Exit(True);
end;

/// <summary>The first lines of a file joined with LF (Get-Content -TotalCount n).</summary>
/// <param name="pPath">The file.</param>
/// <param name="pCount">Lines wanted.</param>
/// <returns>The text; empty when the file cannot be read.</returns>
function HeadOf(const pPath: string; pCount: Integer): string;
begin
  Result:= '';
  try
    var Rd: TStreamReader:= TStreamReader.Create(pPath, TEncoding.UTF8);
    try
      var N: Integer:= 0;
      while (N < pCount) and not Rd.EndOfStream do
      begin
        if N > 0 then
          Result:= Result + #10;
        Result:= Result + Rd.ReadLine;
        Inc(N);
      end;
    finally
      Rd.Free;
    end;
  except
    on EInOutError do
      Result:= '';
  end;
end;

/// <summary>Markdown files directly inside a folder that match a mask (Get-ChildItem -Filter -File, not recursive).</summary>
/// <param name="pDir">The folder.</param>
/// <param name="pMask">The mask.</param>
/// <returns>Full paths; empty when the folder is absent.</returns>
function FilesIn(const pDir, pMask: string): TArray<string>;
begin
  Result:= [];
  if TDirectory.Exists(pDir) then
    Result:= TDirectory.GetFiles(pDir, pMask);
end;

/// <summary>The numbers of a PowerShell-style `-match` on group 1..3.</summary>
/// <param name="pText">Input.</param>
/// <param name="pPattern">Pattern.</param>
/// <param name="pMatch">Receives the match.</param>
/// <returns>True when the pattern matched.</returns>
function Hit(const pText, pPattern: string; out pMatch: TMatch): Boolean;
begin
  pMatch:= TRegEx.Match(pText, pPattern, [roIgnoreCase]);
  Result:= pMatch.Success;
end;

/// <summary>Rewrites capture groups of every match of a pattern whose groups tile the whole match.</summary>
/// <param name="pText">The text.</param>
/// <param name="pPattern">Pattern; every character of a match belongs to a numbered group.</param>
/// <param name="pValues">New text per group (index 0 = group 1); an empty entry keeps the group.</param>
/// <returns>The rewritten text.</returns>
function RewriteGroups(const pText, pPattern: string; const pValues: array of string): string;
begin
  Result:= pText;
  var Ms: TMatchCollection:= TRegEx.Matches(pText, pPattern, [roIgnoreCase]);
  for var I: Integer:= Ms.Count - 1 downto 0 do
  begin
    var M: TMatch:= Ms[I];
    var Rep: string:= '';
    for var G: Integer:= 1 to M.Groups.Count - 1 do
      Rep:= Rep + if (G - 1 <= High(pValues)) and (pValues[G - 1] <> '') then pValues[G - 1] else M.Groups[G].Value;
    Result:= Copy(Result, 1, M.Index - 1) + Rep + Copy(Result, M.Index + M.Length, MaxInt);
  end;
end;
/// <summary>Rewrites the derived numbers of the index text from the enumeration (the runner's -Update).</summary>
/// <param name="pText">The index text.</param>
/// <param name="pTotal">Notes enumerated (INBOX + BACKLOG).</param>
/// <param name="pInbox">INBOX notes (without the index itself).</param>
/// <param name="pOpen">Open notes.</param>
/// <param name="pRetired">Retired notes (terminal + INBOX-Done).</param>
/// <param name="pTerm">Terminal notes (the table's closed row).</param>
/// <param name="pByStatus">Count per status.</param>
/// <returns>The rewritten text.</returns>
function UpdatedText(const pText: string; pTotal, pInbox, pOpen, pRetired, pTerm: Integer; const pByStatus: TDictionary<string, Integer>): string;
begin
  Result:= TRegEx.Replace(pText, 'dl:counts\s+total=\d+\s+open=\d+\s+retired=\d+',
    Format('dl:counts total=%d open=%d retired=%d', [pTotal, pOpen, pRetired]), [roIgnoreCase]);
  Result:= RewriteGroups(Result, '(?m)^(#\s+BACKLOG INDEX\s+--\s+)(\d+)(\s+notes on disk,\s+)(\d+)(\s+of them\s+`open`)', ['', IntToStr(pTotal), '', IntToStr(pOpen), '']);
  Result:= RewriteGroups(Result, '(?m)^(#\s+INBOX index\s+--\s+)(\d+)(\s+notes,\s+)(\d+)(\s+of them\s+`open`)', ['', IntToStr(pInbox), '', IntToStr(pOpen), '']);
  for var V: string in GValid do
    Result:= RewriteGroups(Result, '(?m)^(>?\s*\|\s*`' + TRegEx.Escape(V) + '`\s*\|[^|]*\|\s*)(\d+)', ['', IntToStr(pByStatus[V])]);  // dl:ok dictionary-get-without-check@e09f -- REVIEWED 2026-12-24 PS26-04A: every status of GValid was added to the dictionary by RunGuard before UpdatedText runs
  Result:= RewriteGroups(Result, '(?m)^(>?\s*\|\s*`closed`[^|]*\|[^|]*\|\s*)(\d+)', ['', IntToStr(pTerm)]);
end;

/// <summary>Runs the guard over a docs root and reports every check to the sink.</summary>
/// <param name="pRoot">The docs folder.</param>
/// <param name="pUpdate">True = rewrite the index counts first (the runner's -Update).</param>
/// <param name="pSink">Receives each check.</param>
/// <param name="pWriteControls">True = also run the two controls on a scratch copy (the runner's non-quiet run).</param>
/// <returns>The SKIP reason; empty when the guard ran.</returns>
function RunGuard(const pRoot: string; pUpdate: Boolean; const pSink: TCheckSink; pWriteControls: Boolean): string;  // dl:ok boolean-flag-parameter@c37e, data-clump@c37e -- REVIEWED 2026-12-24 PS26-04A: mirrors the runner's -Update and non-quiet (self-test) switches one to one; REVIEWED 2026-12-24 SELFLZ26: the parts of one call of a test helper; a record would be filled and read once
begin
  Result:= '';
  if not TDirectory.Exists(pRoot) then
    Exit('no docs dir at ' + pRoot);
  var Notes: TArray<string>:= [];
  for var F: string in FilesIn(pRoot, 'INBOX-*.md') do
    if not SameText(ExtractFileName(F), INDEX_FILE) then
      Notes:= Notes + [F];
  if Length(Notes) = 0 then
    Exit('no docs\INBOX-*.md on disk (the whole backlog is gitignored, so a clean checkout has none)');
  var All: TArray<string>:= Notes + FilesIn(pRoot, 'BACKLOG-*.md');
  var ByStatus: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var V: string in GValid + GTerminal do
      ByStatus.Add(V, 0);
    var Missing: string:= '';
    var Bad: string:= '';
    for var F: string in All do
    begin
      var M: TMatch;
      if Hit(HeadOf(F, HEADER_LINES), 'dl:backlog\s+status=([a-z-]+)', M) then
      begin
        var St: string:= M.Groups[1].Value;
        if InArr(GValid, St) or InArr(GTerminal, St) then
          ByStatus[St]:= ByStatus[St] + 1
        else
          Bad:= Bad + IfThen(Bad = '', '', ', ') + Format('%s (status=%s)', [ExtractFileName(F), St]);
      end
      else
        Missing:= Missing + IfThen(Missing = '', '', ', ') + ExtractFileName(F);
    end;
    pSink(ID_HEADER, Missing = '', 'missing on: ' + Missing);
    pSink(ID_VALID, Bad = '', Bad + '  valid: ' + string.Join('|', GValid + GTerminal));

    var EiDir: string:= TPath.Combine(pRoot, EDITOR_DIR);
    if TDirectory.Exists(EiDir) then
    begin
      var Pointers: Integer:= 0;
      for var N: string in Notes do
        if TRegEx.IsMatch(ExtractFileName(N), 'editor-integration', [roIgnoreCase]) then  // dl:ok regex-created-in-loop@0beb -- REVIEWED 2026-12-24 SELFLZ26: a few hundred short lines, read once per guard run
          Inc(Pointers);
      var EiN: Integer:= 0;
      for var E: string in FilesIn(EiDir, '*.md') do
        if not SameText(ExtractFileName(E), 'README.md') then
          Inc(EiN);
      pSink(ID_POINTER, Pointers >= 1, Format('docs\BACKLOG-editor-integration\ exists (%d note(s)) but no INBOX-*editor-integration* note enumerates it', [EiN]));
    end
    else
      pSink(ID_POINTER, True, 'SKIP: the editor-integration folder is absent, the runner printed nothing');

    var Idx: string:= TPath.Combine(pRoot, INDEX_FILE);
    var Term: Integer:= 0;
    for var V: string in GTerminal do
      Inc(Term, ByStatus[V]);
    var Done: string:= TPath.Combine(pRoot, DONE_DIR);
    var Retired: Integer:= Term + Length(FilesIn(Done, '*.md'));
    var Open: Integer:= ByStatus['open'];
    var Total: Integer:= Length(All);
    if pUpdate and TFile.Exists(Idx) then
      TFile.WriteAllText(Idx, UpdatedText(TFile.ReadAllText(Idx, TEncoding.UTF8), Total, Length(Notes), Open, Retired, Term, ByStatus), TUTF8Encoding.Create(False));
    if TFile.Exists(Idx) then
    begin
      var Head: string:= TFile.ReadAllText(Idx, TEncoding.UTF8);
      var C: TMatch;
      if Hit(Head, PAT_COUNTS, C) then
      begin
        pSink(ID_TOTAL, StrToInt(C.Groups[1].Value) = Total, Format('index says %s, on disk %d', [C.Groups[1].Value, Total]));
        pSink(ID_OPEN, StrToInt(C.Groups[2].Value) = Open, Format('index says %s, on disk %d', [C.Groups[2].Value, Open]));
        pSink(ID_RETIRED, StrToInt(C.Groups[3].Value) = Retired, Format('index says %s, on disk %d', [C.Groups[3].Value, Retired]));
        pSink(ID_COUNTS, True, '');
        var H: TMatch;
        if Hit(Head, PAT_BL_HEAD, H) then
        begin
          pSink(ID_BL_TOTAL, StrToInt(H.Groups[1].Value) = Total, Format('headline says %s, on disk %d', [H.Groups[1].Value, Total]));
          pSink(ID_BL_OPEN, StrToInt(H.Groups[2].Value) = Open, Format('headline says %s, on disk %d', [H.Groups[2].Value, Open]));
          pSink(ID_BL_FORM, True, '');
        end
        else
        begin
          pSink(ID_BL_FORM, False, 'expected: # BACKLOG INDEX -- N notes on disk, M of them `open`');
          pSink(ID_BL_TOTAL, True, SKIP_NOTE);
          pSink(ID_BL_OPEN, True, SKIP_NOTE);
        end;
        if Hit(Head, PAT_IN_HEAD, H) then
        begin
          pSink(ID_IN_TOTAL, StrToInt(H.Groups[1].Value) = Length(Notes), Format('headline says %s, on disk %d', [H.Groups[1].Value, Length(Notes)]));
          pSink(ID_IN_OPEN, StrToInt(H.Groups[2].Value) = Open, Format('headline says %s, on disk %d', [H.Groups[2].Value, Open]));
          pSink(ID_IN_FORM, True, '');
        end
        else
        begin
          pSink(ID_IN_FORM, False, 'expected: # INBOX index -- N notes, M of them `open`');
          pSink(ID_IN_TOTAL, True, SKIP_NOTE);
          pSink(ID_IN_OPEN, True, SKIP_NOTE);
        end;
        // The table sits inside a blockquote, so every row starts "> |"; a regex that matches nothing must FAIL.
        var Rows: Integer:= 0;
        var TableBad: string:= '';
        var T: TMatch;
        for var V: string in GValid do
          if Hit(Head, '(?m)^>?\s*\|\s*`' + TRegEx.Escape(V) + '`\s*\|[^|]*\|\s*(\d+)\s*\|', T) then
          begin
            Inc(Rows);
            if StrToInt(T.Groups[1].Value) <> ByStatus[V] then
              TableBad:= TableBad + IfThen(TableBad = '', '', '; ') + Format('%s: table %s, on disk %d', [V, T.Groups[1].Value, ByStatus[V]]);
          end;
        Inc(Rows);
        if Hit(Head, '(?m)^>?\s*\|\s*`closed`[^|]*\|[^|]*\|\s*(\d+)\s*\|', T) then
        begin
          if StrToInt(T.Groups[1].Value) <> Term then
            TableBad:= TableBad + IfThen(TableBad = '', '', '; ') + Format('closed (terminal): table %s, on disk %d', [T.Groups[1].Value, Term]);
        end
        else
          Dec(Rows);
        var Want: Integer:= Length(GValid) + 1;
        if Rows <> Want then
          TableBad:= Format('only %d of %d status rows matched in the table', [Rows, Want]);
        pSink(ID_TABLE, (TableBad = '') and (Rows = Want), TableBad);
      end
      else
      begin
        pSink(ID_COUNTS, False, 'expected: <!-- dl:counts total=N open=N retired=N --> so the counts can be CHECKED rather than trusted');
        for var S: string in [ID_TOTAL, ID_OPEN, ID_RETIRED, ID_BL_TOTAL, ID_BL_OPEN, ID_BL_FORM, ID_IN_TOTAL, ID_IN_OPEN, ID_IN_FORM, ID_TABLE] do
          pSink(S, True, SKIP_NOTE);
      end;
    end
    else
      for var S: string in [ID_TOTAL, ID_OPEN, ID_RETIRED, ID_BL_TOTAL, ID_BL_OPEN, ID_BL_FORM, ID_IN_TOTAL, ID_IN_OPEN, ID_IN_FORM, ID_TABLE, ID_COUNTS] do
        pSink(S, True, 'SKIP: no INBOX-INDEX.md, the runner printed nothing');

    if pWriteControls then
    begin
      var Scratch: string:= TDLWorkDir.New('ps2604a-backlog');
      try
        for var F: string in All do
          TFile.Copy(F, TPath.Combine(Scratch, ExtractFileName(F)), True);
        if TFile.Exists(Idx) then
          TFile.Copy(Idx, TPath.Combine(Scratch, INDEX_FILE), True);  // dl:ok taint-path-traversal@f3ce -- REVIEWED 2026-12-24 PS26-04A: test harness reads the tree named by DLTESTER_BACKLOG_DOCS / DLTESTER_JOBS_REPO (the runner's -Root / -RepoRoot, set by the tester's own caller); read-only, no untrusted input
        TFile.WriteAllText(TPath.Combine(Scratch, PLANT_NAME), PLANT_TEXT, TEncoding.ASCII);
        var Planted: Boolean:= False;
        RunGuard(Scratch, False,  // dl:ok function-result-ignored@5557 -- REVIEWED 2026-12-24 SELFLZ26: the result is for the other callers; this check reads the files or the sink afterwards
          procedure(const pId: string; pOk: Boolean; const pDetail: string)
          begin
            if (pId = ID_HEADER) and not pOk and pDetail.Contains(PLANT_NAME) then
              Planted:= True;
          end, False);
        TFile.Delete(TPath.Combine(Scratch, PLANT_NAME));
        pSink(ID_PLANT, Planted, 'the guard passed against a deliberately broken tree - it cannot detect drift (the planted note was not named by the header check)');
        var SIdx: string:= TPath.Combine(Scratch, INDEX_FILE);
        if TFile.Exists(SIdx) then
        begin
          var T: string:= TFile.ReadAllText(SIdx, TEncoding.UTF8);
          T:= TRegEx.Replace(T, 'dl:counts\s+total=\d+\s+open=\d+\s+retired=\d+', 'dl:counts total=' + DRIFT + ' open=' + DRIFT + ' retired=' + DRIFT, [roIgnoreCase]);
          T:= RewriteGroups(T, '(?m)^(>?\s*\|\s*`open`\s*\|[^|]*\|\s*)(\d+)', ['', DRIFT]);
          TFile.WriteAllText(SIdx, T, TUTF8Encoding.Create(False));
          RunGuard(Scratch, True, procedure(const pId: string; pOk: Boolean; const pDetail: string) begin end, False);  // dl:ok function-result-ignored@173d -- REVIEWED 2026-12-24 SELFLZ26: the result is for the other callers; this check reads the files or the sink afterwards
          var U: string:= TFile.ReadAllText(SIdx, TEncoding.UTF8);
          // retired = terminal notes only here: the scratch copy has no INBOX-Done folder
          var OkU: Boolean:= TRegEx.IsMatch(U, Format('dl:counts\s+total=%d\s+open=%d\s+retired=%d\b', [Total, Open, Term]), [roIgnoreCase])
            and TRegEx.IsMatch(U, Format('(?m)^>?\s*\|\s*`open`\s*\|[^|]*\|\s*%d\s*\|', [Open]), [roIgnoreCase])
            and not U.Contains(DRIFT);
          pSink(ID_UPDATE, OkU, 'after -Update the scratch index still disagrees with the enumeration');
        end;
      finally
        TDLWorkDir.Drop(Scratch);
      end;
    end;
  finally
    ByStatus.Free;
  end;
end;

procedure TDLPs2604aBacklogIndexGuardTest.SetupFixture;
begin
  FRec:= TS8Rec.Create(METHOD_NAME);
  var Root: string:= GetEnvironmentVariable(ENV_DOCS);
  if Root = '' then
    Root:= TDLPaths.Repo('docs');
  FSkip:= RunGuard(Root, GetEnvironmentVariable(ENV_UPDATE) = '1',
    procedure(const pId: string; pOk: Boolean; const pDetail: string)
    begin
      FRec.Add(pId, pOk, pDetail);
    end, True);
end;

procedure TDLPs2604aBacklogIndexGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2604aBacklogIndexGuardTest.T1BacklogIndexCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass('SKIP: ' + FSkip)
  else
    FRec.AssertCheck(pId);
end;

initialization
  GValid:= ['open', 'parked-owner', 'parked-ide-bound', 'parked-extractor-batch', 'blocked-repro', 'ideas'];
  GTerminal:= ['closed', 'fixed', 'fixed-on-branch', 'fixed-in-branch'];
  TC4Registry.Add(METHOD_NAME, [ID_HEADER, ID_VALID, ID_POINTER, ID_TOTAL, ID_OPEN, ID_RETIRED, ID_BL_TOTAL, ID_BL_OPEN, ID_BL_FORM,
    ID_IN_TOTAL, ID_IN_OPEN, ID_IN_FORM, ID_TABLE, ID_COUNTS, ID_PLANT, ID_UPDATE]);
  TDUnitX.RegisterTestFixture(TDLPs2604aBacklogIndexGuardTest);

end.
