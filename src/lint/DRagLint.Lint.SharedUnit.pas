unit DRagLint.Lint.SharedUnit;

{ The `dl:shared` unit marker: a unit compiled by more than one project says so
  in its own source.

    unit YADF.Options;   // dl:shared YADF, YADFOT, YADFSetup

  WHY A MARKER AND NOT DERIVATION. `resolve-dbs --in <file>` answers with the
  OWNING database, one path -- measured 2026-08-13, it returns only YADF.sqlite
  for a unit that YADFOT.dproj and YADFSetup.dproj also compile. Deriving the SET
  would mean opening every index in the manifest on every run, to learn a fact
  that changes about once a year.

  WHY THE PROJECT LIST IS IN THE MARKER. It is not needed by the staleness rule,
  which only asks "is this unit shared". It is there so the blast radius is
  readable in the source without running the tool -- the case that motivated the
  whole feature -- and so `check-shared` can verify the claim instead of trusting
  it. A marker nobody checks decays into a lie, and this one decides staleness.

  WHY THE READER IS A COMMENT-STATE SCANNER AND NOT A LINE SPLIT. Line 1 of a
  unit here is frequently the brace that opens a header block comment -- the same
  anchoring trap already recorded for `unit-too-large` and for `allow` writing a
  `dl:ok` into a block comment where the reader could not see it
  (`CLI.pas:15322`). Splitting on lines and matching text answers "does the
  string appear", which is a different question from "is there a marker here":
  it accepts `dl:shared` inside a string literal and it rejects a marker on the
  second line of a braced block. The scanner below tracks brace, star-paren and
  slash-slash comments plus string state, so both cases come out right.

  (This comment names those delimiters in prose rather than showing them: a
  closing brace inside a braced comment ends it early, which is the same trap one
  level up, and it cost a build today.)

  SCOPE. Only the HEADER REGION is scanned: everything up to and including the
  line that carries the `interface` keyword. A `dl:shared` further down the file
  is not a unit-level declaration and is ignored. }

interface

type
  /// <summary>Reads and writes the `dl:shared` unit marker.</summary>
  /// <remarks>
  /// Stateless; every entry point re-reads the file, except IsShared inside a run memo
  /// (BeginRunMemo, 2.1 N27), which reads each unit once. All text handling
  /// is 7-bit ASCII and the file's original line endings are preserved -- only
  /// the single marker line is ever rewritten.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.DeriveSharedPeers (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSharedUnit (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.Doc.Drift.TDocDrift.BeginRunMemo (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.Doc.Drift.TDocDrift.EndRunMemo (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.Doc.Facts.DemoteForeignSummary (DRagLint.Doc.Facts.pas), [drag-lint]DRagLint.Doc.Facts.UnitIsShared (DRagLint.Doc.Facts.pas), [drag-lint]DRagLint.Doc.SharedFacts.Participates (DRagLint.Doc.SharedFacts.pas), [drag-lint]DRagLint.Doc.SharedFacts.TSharedFacts.RegenerationDropsUnvouchable (DRagLint.Doc.SharedFacts.pas), [drag-lint]DRagLint.Doc.SharedWiring.SeenElsewhere (DRagLint.Doc.SharedWiring.pas), [drag-lint]DRagLint.Fix.Store.IsDeletableRoutine (DRagLint.Fix.Store.pas),
  /// [drag-lint]DRagLint.Lint.ProjectRules.CollectDependentProjectNotRecompiled (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.SharedScope.TSharedScope.ResolvePath (DRagLint.Lint.SharedScope.pas), [drag-lint]DRagLint.Lint.UnusedGlobal.CollectUnusedGlobal (DRagLint.Lint.UnusedGlobal.pas), [drag-lint]DRagLint.V152.ATLB.Support.TMemberPrivacy.Find (DRagLint.V152.ATLB.Support.pas), [drag-lint]DRagLint.V152.ATLB.Support.TMemberPrivacy.FindTighter (DRagLint.V152.ATLB.Support.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Doc.Drift, [drag-lint]DRagLint.Doc.Facts, [drag-lint]DRagLint.Doc.SharedFacts, [drag-lint]DRagLint.Doc.SharedWiring, [drag-lint]DRagLint.Fix.Store, [drag-lint]DRagLint.Lint.ProjectRules, [drag-lint]DRagLint.Lint.SharedScope, [drag-lint]DRagLint.Lint.UnusedGlobal, [drag-lint]DRagLint.V152.ATLB.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSharedUnit = class
  public
    /// <summary>True when the unit carries a `dl:shared` marker.</summary>
    /// <param name="AUnitPath">Path to a `.pas` file. A missing file is False,
    /// not an error.</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed:
    /// IsSharedText(ReadUnitText(AUnitPath)).</returns>
    /// <remarks>
    /// Scans the unit's HEADER REGION, not line 1 alone: line 1 of a
    /// unit here is frequently the `{` of a block comment, which is the same
    /// anchoring trap already recorded for unit-too-large and
    /// compiler-magic-comments.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Facts.DemoteForeignSummary (DRagLint.Doc.Facts.pas), DRagLint.Doc.Facts.UnitIsShared (DRagLint.Doc.Facts.pas), DRagLint.Doc.SharedFacts.Participates (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.TSharedFacts.RegenerationDropsUnvouchable (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedWiring.SeenElsewhere (DRagLint.Doc.SharedWiring.pas) (+1 more)</para>
    /// <para>Calls: DRagLint.Lint.SharedUnit.ReadUnitText, DRagLint.Lint.SharedUnit.TSharedUnit.IsSharedText, System.Classes.TThread.GetCurrentThread, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Lint.SharedUnit.ReadUnitText"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.TSharedUnit.IsSharedText"/>
    /// <seealso cref="System.Classes.TThread.GetCurrentThread"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsShared(const AUnitPath: string): Boolean;

    /// <summary>Starts keeping IsShared's answer per unit path on the calling thread, for one sweep
    /// over many declarations (2.1 N27: doc-drift read the whole unit once per declaration).</summary>
    /// <remarks>Pair with EndRunMemo in a finally. Only while no unit is rewritten: a kept answer is
    /// not read again. Another thread, and every other entry point, still reads the file. Opening a
    /// memo drops an open one.</remarks>
    class procedure BeginRunMemo; static;

    /// <summary>Drops what BeginRunMemo kept; does nothing without one.</summary>
    class procedure EndRunMemo; static;

    /// <summary>The project names listed on the marker, in written order.</summary>
    /// <param name="AUnitPath">Path to a `.pas` file.</param>
    /// <returns>Empty when the unit is unmarked, when the file is missing, or
    /// when the marker carries no names.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas), DRagLint.Fix.Store.IsDeletableRoutine (DRagLint.Fix.Store.pas), DRagLint.Lint.ProjectRules.CollectDependentProjectNotRecompiled (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.SharedScope.TSharedScope.ResolvePath (DRagLint.Lint.SharedScope.pas) (+3 more)</para>
    /// <para>Calls: DRagLint.Lint.SharedUnit.ReadUnitText, DRagLint.Lint.SharedUnit.TSharedUnit.ProjectsOfText</para>
    /// <para>Returns: ProjectsOfText(ReadUnitText(AUnitPath))</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Lint.SharedUnit.ReadUnitText"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.TSharedUnit.ProjectsOfText"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.TSharedUnit.AddProject"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.TSharedUnit.AddProjectToText"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.TSharedUnit.BeginRunMemo"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ProjectsOf(const AUnitPath: string): TArray<string>;

    /// <summary>Adds AProject to the marker, creating the marker when absent.</summary>
    /// <param name="AUnitPath">Path to a `.pas` file. Never written by this
    /// call -- the caller decides whether to persist ANewText.</param>
    /// <param name="AProject">Project name, e.g. `YADFOT`. Compared
    /// case-insensitively against the names already listed.</param>
    /// <param name="ANewText">The whole file text as it would stand after the
    /// edit. Set to the CURRENT text (unchanged) whenever the result is False,
    /// so a caller that writes unconditionally still cannot corrupt the file.</param>
    /// <returns>False when AProject is already listed -- an idempotent no-op, so
    /// the IDE menu item is safe to press twice. Also False when AProject is
    /// blank, when the file is missing, or when the unit has no `unit` line to
    /// anchor a new marker to.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Lint.SharedUnit.ReadUnitText, DRagLint.Lint.SharedUnit.TSharedUnit.AddProjectToText</para>
    /// <para>Returns: False; AddProjectToText(OldText, AProject, ANewText)</para>
    /// <para>Mutates: ANewText (out)</para>
    /// <seealso cref="DRagLint.Lint.SharedUnit.ReadUnitText"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.TSharedUnit.AddProjectToText"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.TSharedUnit.BeginRunMemo"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.TSharedUnit.EndRunMemo"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.TSharedUnit.IsShared"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function AddProject(const AUnitPath, AProject: string; out ANewText: string): Boolean;

    /// <summary>The name under which a marker lists a project.</summary>
    /// <param name="AProject">A project name, or the file name or path of its .dproj, .dpr or .dpk.</param>
    /// <returns>For such a file its name without folder and extension; else the text, trimmed.</returns>
    /// <remarks>lint-all looks up the index of a listed project by this name; it never found a path. Thread-safe.</remarks>
    class function ProjectName(const AProject: string): string;

    /// <summary>IsShared, against text already in memory.</summary>
    /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: ScanHeader(AText,
    /// swMarkInComment) &gt; 0.</returns>
    /// <remarks>
    /// The IDE plugin holds an unsaved editor buffer; making it write a
    /// temp file just to ask this question is the kind of round-trip that goes
    /// stale.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.OtherVerbs.DoSharedUnit (DRagLint.CLI.OtherVerbs.pas), DRagLint.Lint.SharedUnit.TSharedUnit.IsShared (DRagLint.Lint.SharedUnit.pas)</para>
    /// <para>Calls: DRagLint.Lint.SharedUnit.ScanHeader</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Lint.SharedUnit.ScanHeader"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.TSharedUnit.AddProject"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.TSharedUnit.AddProjectToText"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.TSharedUnit.BeginRunMemo"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.TSharedUnit.EndRunMemo"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsSharedText(const AText: string): Boolean;

    /// <summary>ProjectsOf, against text already in memory.</summary>
    /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: nil;
    /// Names.ToArray.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DeriveSharedPeers (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.DoSharedUnit (DRagLint.CLI.OtherVerbs.pas), DRagLint.Lint.SharedUnit.TSharedUnit.AddProjectToText (DRagLint.Lint.SharedUnit.pas), DRagLint.Lint.SharedUnit.TSharedUnit.ProjectsOf (DRagLint.Lint.SharedUnit.pas)</para>
    /// <para>Calls: Copy, DRagLint.Lint.SharedUnit.LineRangeAt, DRagLint.Lint.SharedUnit.ScanHeader, DRagLint.Lint.SharedUnit.SplitCommentTail, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.Trim, System.SysUtils.TStringHelper.Split/1</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Lint.SharedUnit.LineRangeAt"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.ScanHeader"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.SplitCommentTail"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ProjectsOfText(const AText: string): TArray<string>;

    /// <summary>AddProject, against text already in memory.</summary>
    /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AProject"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ANewText"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// This is the seam the round-trip check uses: the caller re-reads
    /// ANewText with ProjectsOfText and refuses to write anything that does not
    /// parse back. A marker that does not parse back reads as "declared shared"
    /// while behaving as unshared, which is worse than no marker at all.
    /// A new marker goes on the `unit` line as `   // dl:shared P`; when that
    /// line already ends in a line comment, the marker LEADS it instead
    /// (`// dl:shared P // note`), because the reader accepts the tag only as
    /// the first token of a comment.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.OtherVerbs.DoSharedUnit (DRagLint.CLI.OtherVerbs.pas), DRagLint.Lint.SharedUnit.TSharedUnit.AddProject (DRagLint.Lint.SharedUnit.pas)</para>
    /// <para>Calls: Copy, DRagLint.Lint.SharedUnit.LineRangeAt, DRagLint.Lint.SharedUnit.ScanHeader, DRagLint.Lint.SharedUnit.SplitCommentTail, DRagLint.Lint.SharedUnit.TSharedUnit.ProjectsOfText, System.SysUtils.SameText/2, System.SysUtils.Trim, System.SysUtils.TrimLeft, System.SysUtils.TrimRight</para>
    /// <para>Mutates: ANewText (out)</para>
    /// <seealso cref="DRagLint.Lint.SharedUnit.LineRangeAt"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.ScanHeader"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.SplitCommentTail"/>
    /// <seealso cref="DRagLint.Lint.SharedUnit.TSharedUnit.ProjectsOfText"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function AddProjectToText(const AText, AProject: string; out ANewText: string): Boolean;  // dl:ok shared-marker-legacy-shape@5423 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  end;

implementation

uses
  System.Classes, { 2.1 N27: TThread -- the thread an IsShared run memo belongs to }
  DRagLint.Core.Encoding, System.SysUtils, System.StrUtils
  , System.Generics.Collections
  , DRagLint.Lint.ReviewMarker  // SHARED_MARK
  ;

const
  EOL_CHARS   = [#13, #10];
  BLANK_CHARS = [' ', #9, #13, #10];

type
  { What one pass of the header scanner is looking for. Every question needs
    the identical comment/string state machine, and copies of it would drift.
    swLineCommentOpen finds the `//` that OPENS a line comment in code state --
    the writer asks it about the unit line alone. }
  TScanWant = (swMarkInComment, swUnitKeyword, swLineCommentOpen);

{ ---------------------------------------------------------------------------
  The header scanner
  --------------------------------------------------------------------------- }

/// <summary>Scans the header region and returns the 1-based position of what
/// AWant asks for, or 0.</summary>
/// <remarks>swMarkInComment matches SHARED_MARK only while inside a comment
/// AND only as that comment's FIRST TOKEN (blanks and line breaks before it are
/// allowed): prose that merely mentions the tag -- "the unit is marked
/// dl:shared" -- is not a marker (D26, 2026-09-24). A `//` INSIDE a line
/// comment does not open a new comment: `// see // dl:shared below` is prose,
/// and it is syntactically identical to `// note // dl:shared A`, so no rule
/// could accept one and refuse the other (ruling R12). The writer therefore
/// never produces that shape -- see AddProjectToText. swUnitKeyword matches
/// the `unit` keyword only while in code; swLineCommentOpen matches a `//` that
/// opens a comment from code. The region ends with the line carrying the
/// `interface` keyword -- scanning continues to that line's end, so a marker
/// parked after the keyword is still seen.</remarks>
function ScanHeader(const AText: string; AWant: TScanWant): Integer;
var
  N, I, StopAt, Skip: Integer;
  InBrace, InParen, InLineCmt, InStr, AtCmtStart: Boolean;
  Ch: Char;

  function AtText(const AWhat: string): Boolean;
  begin
    Result:= (I + Length(AWhat) - 1 <= N) and SameText(Copy(AText, I, Length(AWhat)), AWhat);
  end;

  function AtWord(const AWord: string): Boolean;
  var
    E: Integer;
  begin
    Result:= False;
    if not AtText(AWord) then Exit;
    if (I > 1) and IsNameChar(AText[I - 1]) then Exit;
    E:= I + Length(AWord);
    if (E <= N) and IsNameChar(AText[E]) then Exit;
    Result:= True;
  end;

  { In code state: opens a comment at I when one starts there, arming the
    first-token position. Returns the characters the opener consumes, or 0. }
  function OpenComment: Integer;
  begin
    Result:= 0;
    if Ch = '{' then
    begin
      InBrace:= True;
      Result := 1;
    end
    else if AtText('(*') then
    begin
      InParen:= True;
      Result := 2;
    end
    else if AtText('//') then
    begin
      InLineCmt:= True;
      Result   := 2;
    end;
    if Result > 0 then AtCmtStart:= True;
  end;

  { In comment state: advances the comment/first-token state over the
    character at I. Returns the characters consumed (1, or 2 for a star-paren
    closer). A `//` inside a line comment is ordinary comment text. }
  function CommentStep: Integer;
  begin
    Result:= 1;
    if not CharInSet(Ch, BLANK_CHARS) then AtCmtStart:= False;
    if InLineCmt then
      InLineCmt:= not CharInSet(Ch, EOL_CHARS)
    else if InBrace then
      InBrace:= Ch <> '}'
    else if AtText('*)') then
    begin
      InParen:= False;
      Result := 2;
    end;
  end;

begin
  Result    := 0;
  N         := Length(AText);
  StopAt    := N;
  InBrace   := False;
  InParen   := False;
  InLineCmt := False;
  InStr     := False;
  AtCmtStart:= False;
  I         := 1;

  while (I <= N) and (I <= StopAt) do
  begin
    Ch:= AText[I];

    if InLineCmt or InBrace or InParen then
    begin
      if (AWant = swMarkInComment) and AtCmtStart and AtText(SHARED_MARK) then Exit(I);
      Inc(I, CommentStep);
      Continue;
    end;

    if InStr then
    begin
      { A doubled quote inside a literal re-opens it on the next pass, which is
        the same net state -- no special case needed. }
      if Ch = '''' then InStr:= False;
      Inc(I);
      Continue;
    end;

    { code }
    if Ch = '''' then
    begin
      InStr:= True;
      Inc(I);
      Continue;
    end;
    Skip:= OpenComment;
    if (AWant = swLineCommentOpen) and InLineCmt then Exit(I);
    if Skip > 0 then
    begin
      Inc(I, Skip);
      Continue;
    end;

    if (AWant = swUnitKeyword) and AtWord('unit') then Exit(I);

    if (StopAt = N) and AtWord('interface') then
    begin
      StopAt:= I;
      while (StopAt <= N) and not CharInSet(AText[StopAt], EOL_CHARS) do Inc(StopAt);
    end;

    Inc(I);
  end;
end;

/// <summary>The 1-based bounds of the line containing APos, EOL excluded.</summary>
procedure LineRangeAt(const AText: string; APos: Integer; out ALineStart, ALineStop: Integer);
begin
  ALineStart:= APos;
  while (ALineStart > 1) and not CharInSet(AText[ALineStart - 1], EOL_CHARS) do Dec(ALineStart);
  ALineStop:= APos;
  while (ALineStop < Length(AText)) and not CharInSet(AText[ALineStop + 1], EOL_CHARS) do Inc(ALineStop);
end;

/// <summary>Splits the text after the marker tag into the project list and the
/// comment terminator that follows it, if any.</summary>
/// <remarks>`{ dl:shared YADF, YADFOT }` must not parse its last project as
/// "YADFOT }". A `//` also ends the list: the writer leads an existing
/// unit-line comment with the marker (`// dl:shared A, B // note`), and the
/// note is not a project.</remarks>
function SplitCommentTail(const ARest: string; out ATail: string): string;  // dl:ok shared-marker-legacy-shape@c291 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
var
  I: Integer;
begin
  ATail:= '';
  I    := 1;
  while I <= Length(ARest) do
  begin
    if ARest[I] = '}' then Break;
    if (ARest[I] = '*') and (I < Length(ARest)) and (ARest[I + 1] = ')') then Break;
    if (ARest[I] = '/') and (I < Length(ARest)) and (ARest[I + 1] = '/') then Break;
    Inc(I);
  end;
  if I <= Length(ARest) then
  begin
    ATail := Copy(ARest, I, MaxInt);
    Result:= Copy(ARest, 1, I - 1);
  end
  else
    Result:= ARest;
end;

/// <summary>Reads a source file as ANSI, or '' when it is not there.</summary>
/// <remarks>ANSI, not the BOM-sniffing default: these files are strict 7-bit
/// ASCII and this unit rewrites one line of them, so read and write must be the
/// same encoding or the untouched bytes do not round-trip.</remarks>
function ReadUnitText(const AUnitPath: string): string;
begin
  Result:= '';
  if (AUnitPath = '') or (not FileExists(AUnitPath)) then Exit;
  Result:= ReadSourceFileText(AUnitPath);
end;

{ ---------------------------------------------------------------------------
  TSharedUnit
  --------------------------------------------------------------------------- }

class function TSharedUnit.IsSharedText(const AText: string): Boolean;
begin
  Result:= ScanHeader(AText, swMarkInComment) > 0;
end;

{ The open IsShared memo (TSharedUnit.BeginRunMemo): its thread (0 = none) and the answers by lower-case path. }
var
  GSharedRunThread: TThreadID;
  GSharedRunKept  : TDictionary<string, Boolean>;

class function TSharedUnit.IsShared(const AUnitPath: string): Boolean;
begin
  var InRun: Boolean:= (GSharedRunKept <> nil) and (GSharedRunThread = TThread.CurrentThread.ThreadID);
  var Key: string:= if InRun then LowerCase(AUnitPath) else '';
  if InRun and GSharedRunKept.TryGetValue(Key, Result) then Exit;
  Result:= IsSharedText(ReadUnitText(AUnitPath));
  if InRun then GSharedRunKept.Add(Key, Result);
end;

class procedure TSharedUnit.BeginRunMemo;
begin
  EndRunMemo;
  GSharedRunKept  := TDictionary<string, Boolean>.Create;
  GSharedRunThread:= TThread.CurrentThread.ThreadID;
end;

class procedure TSharedUnit.EndRunMemo;
begin
  GSharedRunThread:= 0;
  FreeAndNil(GSharedRunKept);
end;

class function TSharedUnit.ProjectName(const AProject: string): string;
begin
  Result:= AProject.Trim;
  if MatchText(ExtractFileExt(Result), ['.dproj', '.dpr', '.dpk']) then
    Result:= ChangeFileExt(ExtractFileName(Result.Replace('/', PathDelim)), '');
end;

class function TSharedUnit.ProjectsOfText(const AText: string): TArray<string>;
var
  MarkPos, LineStart, LineStop: Integer;
  Rest, Body, Tail, Tok: string;
  Names: TList<string>;
begin
  Result := nil;
  MarkPos:= ScanHeader(AText, swMarkInComment);
  if MarkPos = 0 then Exit;

  LineRangeAt(AText, MarkPos, LineStart, LineStop);
  Rest:= Copy(AText, MarkPos + Length(SHARED_MARK),
              LineStop - (MarkPos + Length(SHARED_MARK)) + 1);
  Body:= SplitCommentTail(Rest, Tail);

  Names:= TList<string>.Create;
  try
    for Tok in Body.Split([',']) do
      if Trim(Tok) <> '' then Names.Add(ProjectName(Tok));
    Result:= Names.ToArray;
  finally
    Names.Free;
  end;
end;

class function TSharedUnit.ProjectsOf(const AUnitPath: string): TArray<string>;
begin
  Result:= ProjectsOfText(ReadUnitText(AUnitPath));
end;

class function TSharedUnit.AddProjectToText(const AText, AProject: string;
  out ANewText: string): Boolean;
var
  Proj, Rest, Body, Tail, NewLine, Note: string;
  MarkPos, UnitPos, CmtPos, LineStart, LineStop: Integer;
  Existing: TArray<string>;
begin
  ANewText:= AText;
  Result  := False;

  Proj:= ProjectName(AProject);
  if Proj = '' then Exit;

  MarkPos:= ScanHeader(AText, swMarkInComment);
  if MarkPos > 0 then
  begin
    Existing:= ProjectsOfText(AText);
    for var Item in Existing do
      if SameText(Item, Proj) then Exit;  { already listed -- idempotent no-op }

    LineRangeAt(AText, MarkPos, LineStart, LineStop);
    Rest:= Copy(AText, MarkPos + Length(SHARED_MARK),
                LineStop - (MarkPos + Length(SHARED_MARK)) + 1);
    Body:= SplitCommentTail(Rest, Tail);

    Body:= if Trim(Body) = '' then ' ' + Proj else TrimRight(Body) + ', ' + Proj;
    if Tail <> '' then
      Body:= Body + ' ' + TrimLeft(Tail);

    { The tag's own spelling is copied out of the source rather than re-emitted
      from SHARED_MARK, so a marker written `DL:Shared` keeps its casing and the
      edit stays a one-token append. }
    NewLine := Copy(AText, LineStart, MarkPos - LineStart + Length(SHARED_MARK)) + Body;
    ANewText:= Copy(AText, 1, LineStart - 1) + NewLine + Copy(AText, LineStop + 1, MaxInt);
    Exit(True);
  end;

  { No marker yet: anchor a new one on the `unit` declaration line. The scanner
    finds that keyword in CODE state only, so a `unit` mentioned inside the
    header block comment cannot be mistaken for the declaration. }
  UnitPos:= ScanHeader(AText, swUnitKeyword);
  if UnitPos = 0 then Exit;

  LineRangeAt(AText, UnitPos, LineStart, LineStop);
  { A unit line that already ends in a line comment: appending a second `//`
    would park the marker mid-comment, where the first-token reader cannot see
    it (`// note // dl:shared A` is indistinguishable from prose). Lead the
    existing comment with the marker instead; SplitCommentTail ends the
    project list at the `//` that re-introduces the note. Scanned from the
    `unit` keyword, which is code state by construction. }
  CmtPos:= ScanHeader(Copy(AText, UnitPos, LineStop - UnitPos + 1), swLineCommentOpen);
  if CmtPos > 0 then
  begin
    CmtPos := UnitPos + CmtPos - 1;
    Note   := Trim(Copy(AText, CmtPos + 2, LineStop - CmtPos - 1));
    NewLine:= Copy(AText, LineStart, CmtPos + 2 - LineStart) + ' ' + SHARED_MARK + ' ' + Proj;
    if Note <> '' then NewLine:= NewLine + ' // ' + Note;
  end
  else
    NewLine:= TrimRight(Copy(AText, LineStart, LineStop - LineStart + 1)) +
              '   // ' + SHARED_MARK + ' ' + Proj;
  ANewText:= Copy(AText, 1, LineStart - 1) + NewLine + Copy(AText, LineStop + 1, MaxInt);
  Result  := True;
end;

class function TSharedUnit.AddProject(const AUnitPath, AProject: string;
  out ANewText: string): Boolean;
var
  OldText: string;
begin
  OldText:= ReadUnitText(AUnitPath);
  ANewText:= OldText;
  Result  := False;
  if OldText = '' then Exit;
  Result:= AddProjectToText(OldText, AProject, ANewText);
end;

end.
