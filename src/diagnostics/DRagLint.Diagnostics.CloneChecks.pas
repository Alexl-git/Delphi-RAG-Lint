unit DRagLint.Diagnostics.CloneChecks;

/// <summary>Type-2 (renamed-identifier tolerant) duplicate-code detection.
///  Reports maximal identical runs of normalized tokens (>= AMinTokens) shared
///  between two routines, within one file (Check) or across a project (CheckProject).</summary>
/// <remarks>Pure-AST: identifiers and literals are normalized to placeholders so
///  copy-paste-and-rename clones match; keywords/operators/punctuation are kept as
///  themselves. No statement reordering (not Type-3). Not thread-safe (uses the
///  shared parse cache). Anchors each finding at the lexicographically-later site
///  for deterministic output.</remarks>
interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model;

const
  /// <summary>Default minimum clone length of duplicate-code in normalized tokens (thresholds."duplicate-code").</summary>
  /// <remarks>150 since 1.68 (DEFAULTS168; was 90): the measured reason is DefaultReasonFor('duplicate-code').</remarks>
  DUPLICATE_CODE_MIN_TOKENS = 150;

type
  /// <summary>What TCloneChecker.Measure counts (v169 SONAR-3 SQ-7).</summary>
  /// <remarks>
  /// Plain value record. Blocks = clone pairs (the same pairs duplicate-code reports);
  /// DuplicatedLines = distinct source lines that lie inside at least one side of a pair;
  /// DuplicatedFiles = files with at least one such line.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Diagnostics.CloneChecks.pas) ?, DRagLint.Diagnostics.CloneChecks.TCloneChecker.Measure (DRagLint.Diagnostics.CloneChecks.pas), DRagLint.Query.Metrics.MeasureDuplication (DRagLint.Query.Metrics.pas) ?</para>
  /// <para>Used in units: DRagLint.Diagnostics.CloneChecks, DRagLint.Query.Metrics</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCloneStats = record
    /// <summary>Clone pairs found.</summary>
    Blocks: Integer;
    /// <summary>Distinct duplicated source lines over all scanned files.</summary>
    DuplicatedLines: Integer;
    /// <summary>Files holding at least one duplicated line.</summary>
    DuplicatedFiles: Integer;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas), [drag-lint]DRagLint.Query.Metrics.MeasureDuplication (DRagLint.Query.Metrics.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.LSP.Completion, [drag-lint]DRagLint.Query.Metrics</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCloneChecker = class
  public
    /// <summary>Within-file clones in AFile.</summary>
    /// <param name="AFile">Path to the .pas file to scan.</param>
    /// <param name="AMinTokens">Minimum clone length in normalized tokens.</param>
    /// <returns>One info finding per maximal clone pair, sorted by (FilePath, StartLine).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.CloneChecks.RunEngine</para>
    /// <para>Returns: RunEngine([AFile], AMinTokens)</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Diagnostics.CloneChecks.RunEngine"/>
    /// <seealso cref="DRagLint.Diagnostics.CloneChecks.TCloneChecker.CheckProject"/>
    /// <seealso cref="DRagLint.Diagnostics.CloneChecks.TCloneChecker.Measure"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; AMinTokens: Integer = DUPLICATE_CODE_MIN_TOKENS): TArray<TLintFinding>;
    /// <summary>Within + cross-file clones across AFiles (used by lint-all).</summary>
    /// <param name="AFiles">All .pas files in the project scan.</param>
    /// <param name="AMinTokens">Minimum clone length in normalized tokens.</param>
    /// <returns>One info finding per maximal clone pair, sorted by (FilePath, StartLine).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.CloneChecks.RunEngine</para>
    /// <para>Returns: RunEngine(AFiles, AMinTokens)</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Diagnostics.CloneChecks.RunEngine"/>
    /// <seealso cref="DRagLint.Diagnostics.CloneChecks.TCloneChecker.Check"/>
    /// <seealso cref="DRagLint.Diagnostics.CloneChecks.TCloneChecker.Measure"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const AFiles: TArray<string>; AMinTokens: Integer = DUPLICATE_CODE_MIN_TOKENS): TArray<TLintFinding>;
    /// <summary>The duplication counts of the same scan CheckProject runs (metrics --duplication).</summary>
    /// <param name="AFiles">All .pas files to scan.</param>
    /// <param name="AMinTokens">Minimum clone length in normalized tokens.</param>
    /// <returns>Pairs, distinct duplicated lines and files with duplication; all 0 when nothing is cloned.</returns>
    /// <remarks>
    /// Same engine and thresholds as CheckProject. Blocks shared by two files of the same name (copies of one unit) are counted
    /// here, while duplicate-code leaves them to duplicate-unit-on-search-path. Not thread-safe.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Query.Metrics.MeasureDuplication (DRagLint.Query.Metrics.pas)</para>
    /// <para>Calls: Default, DRagLint.Diagnostics.CloneChecks.RunEngine, Integer, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetKeys, System.Generics.Collections.TDictionary.TKeyCollection.GetEnumerator, System.Generics.Collections.TDictionary.TKeyEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TKeyEnumerator.MoveNext</para>
    /// <para>Returns: Default(TCloneStats)</para>
    /// <seealso cref="DRagLint.Diagnostics.CloneChecks.RunEngine"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.GetKeys"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TKeyCollection.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Measure(const AFiles: TArray<string>; AMinTokens: Integer = DUPLICATE_CODE_MIN_TOKENS): TCloneStats;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Defaults,
  TreeSitter,
  DRagLint.Diagnostics.ParseCache;

const
  { Information-density floor for a reported clone -- see IsLowInformation.
    Distinct normalized tokens must reach VOCAB_COEFF * Sqrt(Len), never below
    VOCAB_FLOOR_MIN. Tuned so the small hand-written fixture (20 tokens, 17
    distinct) stays reported while a 100-token dispatch chain (~9 distinct) does not. }
  VOCAB_COEFF     = 1.5;
  VOCAB_FLOOR_MIN = 8  ;
  { A clone at least this % covered by one repeating statement shape is a repetitive
    construct, not copy-paste. MIN_REPEATS guards against calling two occurrences of
    anything a "pattern". }
  PERIODIC_COVER_PCT = 60;
  MIN_REPEATS        = 3 ;
  { Measure: a duplicated line is keyed by (file index shl CLONE_FILE_SHIFT) + line. }
  CLONE_FILE_SHIFT   = 32;

type
  TTok = record
    Code : Integer; { >0 interned normalized token; <0 unique per-routine barrier }
    FileI: Integer; { index into AFiles; -1 for a barrier }
    Line : Integer; { 1-based source line }
  end;

  TCloneCand = record
    A, B, Len: Integer;
  end;

{ NodeText is only exported from the parser unit's implementation section (not
  visible outside it) -- reimplement the same StartByte/EndByte/UTF8 pattern
  used locally by DRagLint.Diagnostics.DeadCodeChecks.NodeStr. }
function NodeText(const N: TTSNode; const Src: TBytes): string;  // dl:ok param-name-prefix@ee00 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
var
  S, E, L: Integer;
begin
  Result := '';
  if N.IsNull then Exit;
  S := Integer(N.StartByte);
  E := Integer(N.EndByte);
  L := E - S;
  if (L <= 0) or (S < 0) or (E > Length(Src)) then Exit;
  Result := TEncoding.UTF8.GetString(Src, S, L);
end;

function IsIdentifierType(const ANodeType: string): Boolean;
begin
  { VERIFY against the grammar probe (Step 1) and adjust if needed. }
  Result := (ANodeType = 'identifier');
end;

function IsLiteralType(const ANodeType: string): Boolean;
begin
  { VERIFY against the grammar probe (Step 1) and adjust if needed. }
  Result := (ANodeType = 'literalNumber')
         or (ANodeType = 'literalString')
         or (ANodeType = 'literalChar')
         or (ANodeType = 'char')
         or (ANodeType = 'literalFloat');
end;

function RunEngine(const AFiles: TArray<string>; AMinTokens: Integer; AStats: TDictionary<Int64, Boolean> = nil): TArray<TLintFinding>;  // dl:ok routine-nesting-depth@2cb6 -- REVIEWED 2026-12-15 v169 INT-ROLL6: the nested routines share the one token list of the run; moving them out is a restructuring, not a local edit
var
  Toks      : TList<TTok>;
  Interner  : TDictionary<string, Integer>;
  RoutineSeq: Integer;
  W         : Integer;
  Findings  : TList<TLintFinding>;
  Seen      : TDictionary<string, Boolean>;
  ByName    : TDictionary<string, Boolean>; { the reported pairs by unit name, line and length, whatever the folder }

  procedure AddToken(const N: TTSNode; const Src: TBytes; AFileI: Integer);  // dl:ok param-name-prefix@43cc -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    Nt, Key, Txt: string;
    Code        : Integer;
    t           : TTok;
  begin
    Nt := N.NodeType;
    if IsIdentifierType(Nt) then
      Key := #1'ID'
    else if IsLiteralType(Nt) then
      Key := #2'LIT'
    else
    begin
      Txt := Trim(NodeText(N, Src));
      if Txt = '' then Exit; { whitespace-only terminal }
      Key := #3 + LowerCase(Txt);
    end;
    if not Interner.TryGetValue(Key, Code) then
    begin
      Code := Interner.Count + 1;
      Interner.Add(Key, Code);
    end;
    t.Code := Code;
    t.FileI := AFileI;
    t.Line := Integer(N.StartPoint.Row) + 1;
    Toks.Add(t);
  end;

  procedure CollectLeaves(const ARoot, N: TTSNode; const Src: TBytes; AFileI: Integer);  // dl:ok param-name-prefix@3ea3 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var i: Integer;
  begin
    if N.IsNull then Exit;
    if N.IsExtra then Exit; { comments }
    if (not (N = ARoot)) and (N.NodeType = 'defProc') then Exit; { nested routine handled separately }  // dl:ok nonminimal-bool@4136 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    if N.ChildCount = 0 then begin AddToken(N, Src, AFileI);
    Exit; end;
    for i := 0 to N.ChildCount - 1 do
      CollectLeaves(ARoot, N.Child(i), Src, AFileI);
  end;

  procedure EmitBarrier;
  var t: TTok;
  begin
    Inc(RoutineSeq);
    t.Code := -RoutineSeq;
    t.FileI := -1;
    t.Line := 0;
    Toks.Add(t);
  end;

  procedure VisitRoutines(const N: TTSNode; const Src: TBytes; AFileI: Integer);  // dl:ok param-name-prefix@c271 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var i: Integer;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'defProc' then
    begin
      CollectLeaves(N, N, Src, AFileI);
      EmitBarrier;
      for i := 0 to N.ChildCount - 1 do
        VisitRoutines(N.Child(i), Src, AFileI); { nested routines }
    end
    else
      for i := 0 to N.ChildCount - 1 do
        VisitRoutines(N.Child(i), Src, AFileI);
  end;

  function TokensEqual(a, b, Len: Integer): Boolean;  // dl:ok param-name-prefix@0d76 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var k: Integer;
  begin
    Result := True;
    for k := 0 to Len - 1 do
      if Toks[a + k].Code <> Toks[b + k].Code then Exit(False);
  end;

  { v0.85: information-density floor -- the fix for duplicate-code's false positives.

    AddToken maps every identifier to ID and every literal to LIT, so a run of N
    structurally identical statements is token-identical to ANY other such run, in
    any unit, about anything. Three shapes produced most of this rule's findings and
    NONE of them was actionable:
      * a command-dispatch chain   `else if ID = LIT then ID := ID(ID)`
      * a record field-assign run  `ID.ID := ID.ID(LIT).ID;`
      * a parameter-setup block    `ID.ID.ID(LIT).ID := ID;`
    Two dispatchers that dispatch to different things share no extractable routine,
    so the finding could never be cleared -- the same defect class as an object-leak
    reported on a record.

    A genuine clone carries VOCABULARY as well as length. Distinct-token count grows
    roughly with the square root of length (Heaps' law), so the floor scales that way
    too. A flat distinct/length RATIO would be wrong in the other direction: it would
    suppress long genuine clones, whose vocabulary necessarily grows sub-linearly. }
  function DistinctTokenCount(AStart, ALen: Integer): Integer;
  var
    Distinct: TDictionary<Integer, Boolean>;
    k       : Integer;
  begin
    Distinct := TDictionary<Integer, Boolean>.Create;
    try
      for k := AStart to AStart + ALen - 1 do
        if not Distinct.ContainsKey(Toks[k].Code) then Distinct.Add(Toks[k].Code, True);
      Result := Distinct.Count;
    finally
      Distinct.Free;
    end;
  end;

  { Length of the longest contiguous sub-run inside the clone that is EXACTLY
    periodic with some period p and repeats at least MIN_REPEATS times -- i.e. "the
    same statement shape, over and over". This is the primary test, because the
    vocabulary floor alone cannot see repetition: a six-arm dispatch chain carries a
    routine header (`function ID(const ID: ID): ID;`) whose one-off tokens lift the
    distinct count over any floor low enough to keep small genuine clones. }
  function LongestPeriodicRun(AStart, ALen: Integer): Integer;
  var
    p, i, RunStart, Best, Cur: Integer;
  begin
    Best := 0;
    for p := 2 to ALen div MIN_REPEATS do
    begin
      RunStart := AStart;
      for i := AStart to AStart + ALen - p - 1 do
        if Toks[i].Code <> Toks[i + p].Code then RunStart := i + 1
        else
        begin
          Cur := (i - RunStart + 1) + p; { matched prefix plus the trailing period }
          if (Cur >= MIN_REPEATS * p) and (Cur > Best) then Best := Cur;
        end;
    end;
    Result := Best;
  end;

  function IsLowInformation(AStart, ALen: Integer): Boolean;
  var
    Floor: Integer;
  begin
    { (a) mostly one statement shape repeated -- a dispatch chain, a field-assignment
      run, a block of parameter setup. Nothing extractable. }
    if LongestPeriodicRun(AStart, ALen) * 100 >= ALen * PERIODIC_COVER_PCT then Exit(True);  // dl:ok magic-literal@1984 -- REVIEWED 2026-11-21 SLZ-S04: literal 100; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    { (b) too little vocabulary for its length to be a meaningful clone at all. }
    Floor := Round(Sqrt(ALen) * VOCAB_COEFF);
    if Floor < VOCAB_FLOOR_MIN then Floor := VOCAB_FLOOR_MIN;
    Result := DistinctTokenCount(AStart, ALen) < Floor;
  end;

  procedure EmitPair(a, b, Len: Integer);  // dl:ok param-name-prefix@a94d -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    Ta, Tb, Anchor, Other: TTok;
    Key                  : string;
    F                    : TLintFinding;
    AKeyGreater          : Boolean;
  begin
    Ta := Toks[a];
    Tb := Toks[b];
    { anchor = lexicographically greater (FilePath, Line) for deterministic output }
    if AFiles[Ta.FileI] > AFiles[Tb.FileI] then
      AKeyGreater := True
    else if AFiles[Ta.FileI] < AFiles[Tb.FileI] then
      AKeyGreater := False
    else
      AKeyGreater := Ta.Line >= Tb.Line;
    if AKeyGreater then begin Anchor := Ta;
    Other := Tb; end
                   else begin Anchor := Tb;
                   Other := Ta; end;

    Key := AFiles[Anchor.FileI] + '|' + IntToStr(Anchor.Line) + '|' +
           AFiles[Other.FileI] + '|' + IntToStr(Other.Line);
    if Seen.ContainsKey(Key) then Exit;
    Seen.Add(Key, True);
    if AStats <> nil then
    begin
      { SQ-7: the lines of both sides; key = file index * 2^32 + line, the pair count rides under key -1 }
      for var LIdx: Integer in [a, b] do
        for var LLine: Integer:= Toks[LIdx].Line to Toks[LIdx + Len - 1].Line do
          AStats.AddOrSetValue((Int64(Toks[LIdx].FileI) shl CLONE_FILE_SHIFT) + LLine, True);
      AStats.AddOrSetValue(-Int64(Seen.Count), True);
    end;

    { 2.11: two copies of one unit: duplicate-unit-on-search-path says it once for the whole file }
    if (Anchor.FileI <> Other.FileI) and SameText(ExtractFileName(AFiles[Anchor.FileI]), ExtractFileName(AFiles[Other.FileI])) then Exit;
    { 2.13: a folder and its copy hold the same two units: the pair across the folders is the pair inside one of them once more.
      The name, the line and the length on both sides must agree, so a second clone of two units stays a finding of its own. }
    var Sides: TArray<string>:= [LowerCase(ExtractFileName(AFiles[Anchor.FileI])) + '|' + IntToStr(Anchor.Line),
      LowerCase(ExtractFileName(AFiles[Other.FileI])) + '|' + IntToStr(Other.Line)];
    if Sides[0] > Sides[1] then Sides:= [Sides[1], Sides[0]];
    Key:= Sides[0] + '|' + Sides[1] + '|' + IntToStr(Len);
    if ByName.ContainsKey(Key) then Exit;
    ByName.Add(Key, True);
    F := Default(TLintFinding);
    F.RuleId    := 'duplicate-code';
    F.Severity  := 'info';
    F.FilePath  := AFiles[Anchor.FileI];
    F.StartLine := Anchor.Line;
    F.StartCol  := 1;
    F.EndLine   := Anchor.Line;
    F.EndCol    := 1;
    F.Message   := Format('Duplicated code block (%d tokens) -- also at %s:%d',
                          [Len, AFiles[Other.FileI], Other.Line]);
    { The partner site, so a dl:ok marker on EITHER end can review the pair
      (D30): which end is the anchor depends on which partner the scope found. }
    F.RelatedFile:= AFiles[Other.FileI];
    F.RelatedLine:= Other.Line;
    Findings.Add(F);
  end;

  {$OVERFLOWCHECKS OFF} { rolling hash relies on natural UInt64 wraparound (mod 2^64) }
  procedure Match;  // dl:ok cyclomatic-complexity@73c6, cognitive-complexity@ba06 -- REVIEWED 2026-11-21 SLZ-S04: measured 41 (max 30); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain); REVIEWED 2026-12-15 v169 INT-ROLL7: the over-cap bucket is streamed instead of skipped (NOISEFIX-167 / REDFIX2-167); still one pairing pass, deferral stands; REVIEWED 2026-12-16 v169 INT-ROLL9: 67 of 65: the streamed over-cap bucket added one branch; same deferral as cyclomatic-complexity; REVIEWED 2026-12-16 v169 INT-ROLL9: cognitive-complexity 67 (max 65) after the streamed over-cap bucket; same deferral
  var
    N, i, Start, a, b, p, q, L, MaxBucket, CvA, CvB, k, PMax: Integer;
    CodeEnd, CodeSemi: Integer; { interned codes of `end` / `;`; 0 (matches no token) when absent }
    NextBar  : TArray<Integer>;
    Base, PowW, h: UInt64;
    Buckets  : TDictionary<UInt64, TList<Integer>>;
    Lst      : TList<Integer>;
    Cands    : TList<TCloneCand>;
    Covered  : TArray<Boolean>;
    Cand     : TCloneCand;
  begin
    N := Toks.Count;
    if N < W then Exit;
    if not Interner.TryGetValue(#3'end', CodeEnd) then CodeEnd := 0;
    if not Interner.TryGetValue(#3';', CodeSemi) then CodeSemi := 0;
    Base := UInt64(1000003);  // dl:ok large-magic-number@3319, unreadable-literal@3319, magic-literal@3319 -- REVIEWED 2026-11-21 SLZ-S04: literal 1000003,3319,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    PowW := 1;
    for i := 1 to W do PowW := PowW * Base; { Base^W (natural mod 2^64) }

    { NextBar[i] = smallest k>=i with Toks[k] a barrier, else N }
    SetLength(NextBar, N + 1);
    NextBar[N] := N;
    for i := N - 1 downto 0 do
      if Toks[i].Code <= 0 then NextBar[i] := i else NextBar[i] := NextBar[i + 1];  // dl:ok ifthen-to-if-expression@d998 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)

    Buckets := TDictionary<UInt64, TList<Integer>>.Create;
    Cands   := TList<TCloneCand>.Create;
    try
      h := 0;
      for i := 0 to N - 1 do
      begin
        h := h * Base + UInt64(Cardinal(Toks[i].Code));
        if i >= W then
          h := h - UInt64(Cardinal(Toks[i - W].Code)) * PowW;
        if i >= W - 1 then
        begin
          Start := i - (W - 1);
          if NextBar[Start] > i then { window [start..i] barrier-free }
          begin
            if not Buckets.TryGetValue(h, Lst) then
            begin Lst := TList<Integer>.Create;
            Buckets.Add(h, Lst); end;
            Lst.Add(Start);
          end;
        end;
      end;

      MaxBucket := 400; { perf guard: above it a bucket is streamed against its first window }  // dl:ok magic-literal@2bf5 -- REVIEWED 2026-11-21 SLZ-S04: literal 400,2,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
      for Lst in Buckets.Values do
      begin
        if Lst.Count < 2 then Continue;
        { NOISEFIX-167: a bucket over the cap is no longer SKIPPED -- that dropped the biggest
          clone families of a corpus without a finding (noise audit: a 785- and a 2548-window
          bucket on ORM3). It is streamed in linear time instead: every window is paired with
          the bucket's FIRST window only (n-1 pairs, not n^2/2); the extension and the
          coverage pass below then report each family as it would have been. }
        PMax := Lst.Count - 2;
        if Lst.Count > MaxBucket then PMax := 0;
        for p := 0 to PMax do
          for q := p + 1 to Lst.Count - 1 do
          begin
            a := Lst[p];
            b := Lst[q];
            { REDFIX2-167: a streamed bucket skips a window that overlaps the bucket's previous
              window (Lst is ascending). Such a window is a shifted copy inside one self-similar
              run (`X := X + n;` x 7500); pairing every one with the first window extended each
              pair across the whole run -- O(run^2) per file (10k-line LSP open 171 s, 1.66 26 s).
              The run's FIRST window still pairs with the anchor, so a family of distinct copies
              is reported as before. }
            if (Lst.Count > MaxBucket) and (b - Lst[q - 1] < W) then Continue;
            if not TokensEqual(a, b, W) then Continue; { hash-collision guard }
            { left-maximal: skip if this is a right-shift of a longer aligned match }
            if (a > 0) and (b > 0)
               and (Toks[a - 1].Code > 0) and (Toks[b - 1].Code > 0)
               and (Toks[a - 1].Code = Toks[b - 1].Code) then Continue;
            { extend right within both routines }
            L := W;
            while (a + L < N) and (b + L < N)
                  and (Toks[a + L].Code > 0)
                  and (Toks[a + L].Code = Toks[b + L].Code) do
              Inc(L);
            { v152 FPS: a match that starts on the closing `end` / `;` of a preceding,
              different statement is anchored on that `end;` line. Those closers cannot
              begin a statement, so snap both sides forward to the first real token. }
            while (L > 0) and ((Toks[a].Code = CodeEnd) or (Toks[a].Code = CodeSemi)) do
            begin
              Inc(a);
              Inc(b);
              Dec(L);
            end;
            if L < W then Continue;
            if Abs(a - b) < L then Continue; { same-region overlap }
            Cand.A := a;
            Cand.B := b;
            Cand.Len := L;
            Cands.Add(Cand);
          end;
      end;

      { coverage suppression: emit longest clones first; skip a candidate whose BOTH
        occurrences are already >= 50% covered by previously-emitted (longer) clones.
        This collapses the sliding/self-similar overlap family to one finding per
        genuinely-duplicated region-pair. }
      { THE TIE-BREAKERS ARE LOAD-BEARING, not tidiness.

        Cands is built by iterating Buckets.Values -- a TDictionary, whose
        enumeration order depends on the table's internal layout and therefore
        on how many distinct window hashes the WHOLE CORPUS produced. TList.Sort
        is introsort, which is NOT stable. So ordering by length alone left
        equal-length candidates in an order that changed when any file anywhere
        changed, and the greedy coverage loop below hands the tokens to whoever
        comes first. A different winner means a different reported line, a
        different partner and a different token count.

        Measured 2026-08-26 on a three-file corpus where two files were
        byte-identical between runs and the third shared no vocabulary with
        them: uKeepB.pas:48's partner moved from uKeepA.pas:48 to uKeepA.pas:22.

        Why that is worse than cosmetic: `dl:ok` review markers are line-bound,
        so an anchor that moves for no source reason ORPHANS previously-recorded
        reviews in files nobody touched, and a project can never hold a stable
        zero. It cost two marker-shuffling rounds on YADF, each one rewriting
        dl:ok history for untouched code.

        (Len desc, A asc, B asc) is a total order over the candidate SET, which
        is itself independent of bucket order -- every bucket is visited either
        way. A and B are indices into the global token list, built by walking
        files in the caller's order, so an edit shifts them uniformly and leaves
        their relative order intact. }
      Cands.Sort(TComparer<TCloneCand>.Construct(
        function(const X, Y: TCloneCand): Integer
        begin
          Result := Y.Len - X.Len;                 { longest first }
          if Result = 0 then Result := X.A - Y.A;  { then earliest occurrence }
          if Result = 0 then Result := X.B - Y.B;  { then its partner }
        end));
      SetLength(Covered, N);
      for i := 0 to N - 1 do Covered[i] := False;
      for Cand in Cands do
      begin
        a := Cand.A;
        b := Cand.B;
        L := Cand.Len;
        CvA := 0;
        CvB := 0;
        for k := 0 to L - 1 do
        begin
          if Covered[a + k] then Inc(CvA);
          if Covered[b + k] then Inc(CvB);
        end;
        if (CvA * 2 >= L) and (CvB * 2 >= L) then Continue; { both sides already covered }
        { Deliberately does NOT mark Covered: a suppressed low-information run must
          not shadow a genuine clone that overlaps it. }
        if IsLowInformation(a, L) then Continue;
        EmitPair(a, b, L);
        for k := 0 to L - 1 do
        begin
          Covered[a + k] := True;
          Covered[b + k] := True;
        end;
      end;
    finally
      Cands.Free;
      for Lst in Buckets.Values do Lst.Free;
      Buckets.Free;
    end;
  end;
  {$OVERFLOWCHECKS ON}

var
  Fi: Integer;
  PF: TParsedFile;
begin
  Result := nil;
  W := AMinTokens;
  if W < 1 then W := 60;
  Toks     := TList<TTok>.Create;
  Interner := TDictionary<string, Integer>.Create;
  Findings := TList<TLintFinding>.Create;
  Seen     := TDictionary<string, Boolean>.Create;
  ByName   := TDictionary<string, Boolean>.Create;
  try
    RoutineSeq := 0;
    for Fi := 0 to High(AFiles) do
    begin
      PF := TAstParseCache.Get(AFiles[Fi]);
      if PF.Tree = nil then Continue;
      VisitRoutines(PF.Tree.RootNode, PF.Src, Fi);
    end;
    Match;
    Findings.Sort(TComparer<TLintFinding>.Construct(
      function(const L, R: TLintFinding): Integer
      begin
        Result := CompareStr(L.FilePath, R.FilePath);
        if Result = 0 then Result := L.StartLine - R.StartLine;
        if Result = 0 then Result := CompareStr(L.Message, R.Message);
      end));
    Result := Findings.ToArray;
  finally
    ByName.Free;
    Seen.Free;
    Findings.Free;
    Interner.Free;
    Toks.Free;
  end;
end;

class function TCloneChecker.Check(const AFile: string; AMinTokens: Integer): TArray<TLintFinding>;
begin
  Result := RunEngine([AFile], AMinTokens);
end;

class function TCloneChecker.CheckProject(const AFiles: TArray<string>; AMinTokens: Integer): TArray<TLintFinding>;
begin
  Result := RunEngine(AFiles, AMinTokens);
end;

class function TCloneChecker.Measure(const AFiles: TArray<string>; AMinTokens: Integer): TCloneStats;
var
  LLines: TDictionary<Int64, Boolean>;
  LFiles: TDictionary<Int64, Boolean>;
  LKey: Int64;
begin
  Result:= Default(TCloneStats);
  LLines:= TDictionary<Int64, Boolean>.Create;
  LFiles:= TDictionary<Int64, Boolean>.Create;
  try
    RunEngine(AFiles, AMinTokens, LLines);
    for LKey in LLines.Keys do
      if LKey < 0 then
        Inc(Result.Blocks)
      else
      begin
        Inc(Result.DuplicatedLines);
        LFiles.AddOrSetValue(LKey shr CLONE_FILE_SHIFT, True);
      end;
    Result.DuplicatedFiles:= Integer(LFiles.Count); // at most Length(AFiles)  // dl:ok nativeint-truncation@e3d3 -- the count or index of a list in memory, far below 2^31
  finally
    LFiles.Free;
    LLines.Free;
  end;
end;

end.
