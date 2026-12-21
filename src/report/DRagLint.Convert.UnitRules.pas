unit DRagLint.Convert.UnitRules;

{
  convert-apply's UNIT RULES (1.20.6): a rule book's #unuse / #use / #useswap
  lines applied to ONE unit's uses clauses.

  The parser has read the three directives since 1.14 (DRagLint.Convert.Rules,
  rkUnuse / rkUse / rkUseSwap), but nothing on the convert-apply path consumed
  them, so a book of #useswap lines validated, ran and changed nothing. This
  unit is the missing step; convert-apply calls PlanUnitRules for the unit it
  converts and folds the edits into the same plan as the #convert surfaces.

  THE CONTRACT (the converter/editor team reads exactly this):
    * #unuse Old                     -- remove Old from whichever clause holds it;
    * #use New                       -- add New to the IMPLEMENTATION uses when it
                                        is absent from BOTH clauses (a clause is
                                        created when the unit has none);
    * #useswap Old -> New1[, New2]   -- when the unit uses Old: remove Old and add
                                        each New that is absent from both clauses,
                                        into the section Old was in. A unit that
                                        does not use Old gets NO edit from the swap.
  Names compare case-insensitively. A unit the book both adds and removes is
  KEPT (ADD wins), the same normalisation the editor's
  ConvRules.Units.NormalizeUnitSets applies, #convert block units included.

  WHY THE SOURCE TEXT AND NOT THE INDEX. The index stores each uses entry's
  name span and section (TUnitUse), but not the commas, the comments, the
  "in '...'" paths or the conditional directives between entries -- which are
  exactly what a byte-preserving removal has to see. So the unit's own bytes,
  read at plan time, are lexed here; that also makes the plan immune to a
  stale index.

  LAYOUT. Every byte outside the removed entries and their one adjacent comma
  is kept. A line left holding only whitespace is dropped; removing a clause's
  last entry drops the whole 'uses ... ;' (and one of two blank lines that
  would otherwise pile up around it). An added name is appended after the
  clause's last unconditional entry, as find-unit does.

  REFUSAL, never a guess: an entry inside a $IF / $IFDEF region, or a removal
  whose comma lies across a conditional directive, refuses the WHOLE unit with
  a named reason (Ok=False) and plans no edit at all.
}

interface

uses
  System.Generics.Collections,
  DRagLint.Convert.Rules,
  DRagLint.Refactor.TextEdit;

type
  /// <summary>The kind of one significant token TUsesLexer returns.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.UnitRules.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTokKind = (tkIdent, tkString, tkSym, tkEof);

  /// <summary>One significant token of TUsesLexer: an identifier, a string
  /// literal or one symbol character (a number lexes as tkSym).</summary>
  /// <remarks>
  /// Start / Stop are 1-based offsets into the lexer's text; Stop is
  /// exclusive. Depth counts the $IF / $IFDEF / $IFNDEF / $IFOPT regions open
  /// at the token. Escaped marks an '&amp;ident' (an identifier, never a
  /// keyword); Start then points past the ampersand.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.UnitRules.pas) ?, DRagLint.Convert.UnitRules.IsSym (DRagLint.Convert.UnitRules.pas) ?, DRagLint.Convert.UnitRules.IsWord (DRagLint.Convert.UnitRules.pas) ?, DRagLint.Convert.UnitRules.ParseClause (DRagLint.Convert.UnitRules.pas) ?, DRagLint.Convert.UnitRules.TUsesLexer.Next (DRagLint.Convert.UnitRules.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.Convert.UnitRules, DRagLint.Diagnostics.CloneChecks, DRagLint.Diagnostics.DisallowedChecks, DRagLint.FieldRepo.FbDdl, DRagLint.Refactor.RenameProof, DRagLint.Report.CyclePlan, DRagLint.V152.RTTI5.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTok = record
    Kind : TTokKind;
    Start: Integer;
    Stop : Integer;
    Text : string;
    Depth: Integer;
    Escaped: Boolean;  { an '&ident': an identifier, never a keyword }
  end;

  /// <summary>One entry of a uses clause: 'Name[.Name...] [in 'path']'.</summary>
  /// <remarks>
  /// Start / Stop span the whole entry (the path literal included),
  /// 1-based, Stop exclusive; Depth is the conditional-region depth at its
  /// first token (see TTok).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.UnitRules.pas) ?, DRagLint.Convert.UnitRules.ParseClause (DRagLint.Convert.UnitRules.pas), DRagLint.Convert.UnitRules.TUnitRulePlanner.IsPresent (DRagLint.Convert.UnitRules.pas) ?, DRagLint.Convert.UnitRules.TUnitRulePlanner.RecordKeeps (DRagLint.Convert.UnitRules.pas) ?, DRagLint.Convert.UnitRules.TUnitRulePlanner.SectionOf (DRagLint.Convert.UnitRules.pas) ? (+8 more)</para>
  /// <para>Used in units: DRagLint.Convert.UnitRules, DRagLint.FieldRepo.OrmUses, DRagLint.Report.CyclePlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesEntry = record
    Name : string;
    Start: Integer;
    Stop : Integer;
    Depth: Integer;
    Escaped: Boolean;  { first token was '&ident': its '&' sits at Start - 1 }
  end;

  /// <summary>One section's uses clause as ParseClause reads it.</summary>
  /// <remarks>
  /// Commas[i] sits between Entries[i] and Entries[i + 1]. Start is
  /// the `uses` token's start, Stop the `;` token's stop (exclusive); UsesTok
  /// and Semi are those two tokens (Semi.Depth tells whether the `;` sits in a
  /// conditional region). Section / Present / KwLine are filled by the caller
  /// (KwLine: the section keyword's line, kept for a clause that has to be
  /// created).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.UnitRules.pas) ?, DRagLint.Convert.UnitRules.ParseClause (DRagLint.Convert.UnitRules.pas) ?, DRagLint.Convert.UnitRules.TUnitRulePlanner.Create (DRagLint.Convert.UnitRules.pas), DRagLint.Convert.UnitRules.TUnitRulePlanner.RemovalSpans (DRagLint.Convert.UnitRules.pas) ?, DRagLint.Report.CyclePlan.ScanClause (DRagLint.Report.CyclePlan.pas) (+13 more)</para>
  /// <para>Used in units: DRagLint.Convert.UnitRules, DRagLint.Report.CyclePlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesClause = record
    Section: string;
    Present: Boolean;
    KwLine : Integer;
    Start  : Integer;
    Stop   : Integer;
    Entries: TArray<TUsesEntry>;
    Commas : TArray<TTok>;
    UsesTok: TTok;
    Semi   : TTok;
  end;

  /// <summary>A small Pascal lexer for uses clauses: skips whitespace and
  /// comments, records every compiler directive and tracks the
  /// conditional-region depth.</summary>
  /// <remarks>
  /// <para>Comments and directives are trivia: Next never returns them, so a
  /// caller that must keep a comment finds it as non-blank text BETWEEN two
  /// tokens, and a directive with DirectiveIn.</para>
  /// <para>The text may use LF or CRLF line breaks (a CR is whitespace).
  /// It lexes only as far as the caller asks; DirectiveIn knows only the
  /// directives lexed so far. Not thread-safe; one instance per text. Shared
  /// with DRagLint.Report.CyclePlan (E18 T3a: minimal uses-clause edits).</para>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Convert.UnitRules.ImplementationKeywordLine (DRagLint.Convert.UnitRules.pas), DRagLint.Convert.UnitRules.TUnitRulePlanner.Create (DRagLint.Convert.UnitRules.pas), DRagLint.Report.CyclePlan.ClauseEdit (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.ClauseKeepsOthers (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.EntryHasTrivia (DRagLint.Report.CyclePlan.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.Convert.UnitRules, DRagLint.Report.CyclePlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesLexer = class
  private
    FText      : string;
    FPos       : Integer;
    FDepth     : Integer;
    FDirectives: TList<Integer>;
    /// <param name="AStart"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="ABodyStart"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="ACloser"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.UnitRules.TUsesLexer.SkipTrivia (DRagLint.Convert.UnitRules.pas)</para>
    /// <para>Calls: Copy, DRagLint.Convert.UnitRules.IsIdentChar, DRagLint.Convert.UnitRules.TUsesLexer.SkipTo, Pos, System.Generics.Collections.TList.Add, System.SysUtils.UpperCase/1</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 16 lines (full implementation)</para>
    /// <para>Reads: FText, FDirectives, FDepth   Writes: FDepth, FPos</para>
    /// <seealso cref="DRagLint.Convert.UnitRules.IsIdentChar"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.SkipTo"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.SysUtils.UpperCase"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Directive(AStart, ABodyStart: Integer; const ACloser: string);
    /// <param name="ACloser"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.UnitRules.TUsesLexer.Directive (DRagLint.Convert.UnitRules.pas), DRagLint.Convert.UnitRules.TUsesLexer.ReadString (DRagLint.Convert.UnitRules.pas), DRagLint.Convert.UnitRules.TUsesLexer.SkipTrivia (DRagLint.Convert.UnitRules.pas)</para>
    /// <para>Calls: Pos</para>
    /// <para>Reads: FText, FPos   Writes: FPos</para>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Create"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Destroy"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Directive"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.DirectiveIn"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.IsMultiLineOpener"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SkipTo(const ACloser: string);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.UnitRules.TUsesLexer.Next (DRagLint.Convert.UnitRules.pas)</para>
    /// <para>Calls: Copy, DRagLint.Convert.UnitRules.TUsesLexer.Directive, DRagLint.Convert.UnitRules.TUsesLexer.SkipTo</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 26 lines (full implementation)</para>
    /// <para>Reads: FPos, FText   Writes: FPos</para>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Directive"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.SkipTo"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Create"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Destroy"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.DirectiveIn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SkipTrivia;
    /// <summary><!-- drag-lint:auto sum -->A Delphi 12+ multi-line string opens with
    /// three quotes and NOTHING but blanks after them on the line. Four quotes ('''') is
    /// the ordinary literal holding one quote, and '''abc' a literal starting with one --
    /// neither opens a multi-line string.</summary>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (P &gt; Length(FText)) or
    /// (FText[P] = LF).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.UnitRules.TUsesLexer.ReadString (DRagLint.Convert.UnitRules.pas)</para>
    /// <para>Calls: Copy, System.SysUtils.CharInSet/2</para>
    /// <para>Reads: FText, FPos</para>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Create"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Destroy"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Directive"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.DirectiveIn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsMultiLineOpener: Boolean;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.UnitRules.TUsesLexer.Next (DRagLint.Convert.UnitRules.pas)</para>
    /// <para>Calls: DRagLint.Convert.UnitRules.TUsesLexer.IsMultiLineOpener, DRagLint.Convert.UnitRules.TUsesLexer.SkipTo</para>
    /// <para>Reads: FPos, FText   Writes: FPos</para>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.IsMultiLineOpener"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.SkipTo"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Create"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Destroy"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Directive"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ReadString;
  public
    /// <summary>Starts lexing AText at its first character.</summary>
    /// <param name="AText">The text to lex; the lexer keeps its own copy.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.UnitRules.ImplementationKeywordLine (DRagLint.Convert.UnitRules.pas), DRagLint.Convert.UnitRules.TUnitRulePlanner.Create (DRagLint.Convert.UnitRules.pas), DRagLint.Report.CyclePlan.ClauseEdit (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.ClauseKeepsOthers (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.EntryHasTrivia (DRagLint.Report.CyclePlan.pas) (+1 more)</para>
    /// <para>Calls: System.Generics.Collections.TList.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FText, FPos, FDirectives</para>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Destroy"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Directive"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.DirectiveIn"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.IsMultiLineOpener"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const AText: string);
    /// <summary>Frees the directive list.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FDirectives</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Create"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Directive"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.DirectiveIn"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.IsMultiLineOpener"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Next"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>The next significant token after any whitespace, comment or
    /// directive.</summary>
    /// <returns>The token; Kind = tkEof (Start = Stop = Length + 1) at the
    /// end of the text, and on every call after it.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.UnitRules.ImplementationKeywordLine (DRagLint.Convert.UnitRules.pas), DRagLint.Convert.UnitRules.ParseClause (DRagLint.Convert.UnitRules.pas), DRagLint.Convert.UnitRules.TUnitRulePlanner.ReadUnit (DRagLint.Convert.UnitRules.pas), DRagLint.Report.CyclePlan.EntryHasTrivia (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.ScanClause (DRagLint.Report.CyclePlan.pas) (+22 more)</para>
    /// <para>Calls: Copy, Default, DRagLint.Convert.UnitRules.IsIdentChar, DRagLint.Convert.UnitRules.IsIdentStart, DRagLint.Convert.UnitRules.TUsesLexer.ReadString, DRagLint.Convert.UnitRules.TUsesLexer.SkipTrivia, System.SysUtils.CharInSet/2</para>
    /// <para>Returns: Default(TTok)</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 43 lines (full implementation)</para>
    /// <para>Reads: FPos, FDepth, FText   Writes: FPos</para>
    /// <seealso cref="DRagLint.Convert.UnitRules.IsIdentChar"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.IsIdentStart"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.ReadString"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.SkipTrivia"/>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Next: TTok;
    /// <summary>True when a compiler directive lexed so far STARTS at an
    /// offset in [AFrom, ATo).</summary>
    /// <param name="AFrom">First offset, 1-based, inclusive.</param>
    /// <param name="ATo">Last offset, exclusive.</param>
    /// <returns>Whether such a directive exists.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.UnitRules.TUnitRulePlanner.PlanClause (DRagLint.Convert.UnitRules.pas), DRagLint.Convert.UnitRules.TUnitRulePlanner.RemovalSpans.TryFollow (DRagLint.Convert.UnitRules.pas), DRagLint.Convert.UnitRules.TUnitRulePlanner.RemovalSpans.TryPrecede (DRagLint.Convert.UnitRules.pas), DRagLint.Report.CyclePlan.AddClauseEntry (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.PrevAdjacent (DRagLint.Report.CyclePlan.pas) (+1 more)</para>
    /// <para>Calls: System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator</para>
    /// <para>Returns: False</para>
    /// <para>Reads: FDirectives</para>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Create"/>
    /// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DirectiveIn(AFrom, ATo: Integer): Boolean;
  end;

  /// <summary>One reason a uses entry is still needed, or still referenced:
  /// a name and where it sits (C9, apply/1 uses[].needed_by).</summary>
  /// <remarks>
  /// For a `kept` row Name is a .dfm component, 'Name: Class', and
  /// Line its object header line in the .dfm; for a reconcile `add` it is the
  /// introduced name and its line in the converted .pas; for a `remove` row it
  /// is a .pas reference the removal leaves dangling (owner ruling 1: the
  /// compile error is the intended signal). Section is the .pas section of the
  /// reference ('interface' / 'implementation'), or 'dfm'.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.ConvertApplyJson.EmitApplyJson (DRagLint.CLI.ConvertApplyJson.pas), DRagLint.CLI.ConvertApplyJson.PrintApplyReport (DRagLint.CLI.ConvertApplyJson.pas), DRagLint.Convert.Apply.DemoteOnlySkips (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.NeedInstance (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.NeedNames (DRagLint.Convert.Apply.pas) (+6 more)</para>
  /// <para>Used in units: DRagLint.CLI.ConvertApplyJson, DRagLint.Convert.Apply, DRagLint.Convert.UnitRules, DRagLint.Convert.UsesReconcile</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesNeed = record
    Name   : string;
    Line   : Integer;
    Section: string;
  end;

  /// <summary>One uses-clause change convert-apply makes, or decides not to
  /// make, to the unit being converted -- one row of apply/1 'uses'.</summary>
  /// <remarks>
  /// Action is one of:
  /// 'remove' -- an entry taken out (a #unuse / #useswap Old, or a C9 watched
  /// unit nothing the converted .dfm streams still needs);
  /// 'add' -- an entry written (a #use / #useswap New, or a C9 reconcile add);
  /// 'kept' (C9) -- a watched entry NOT removed: Reason says why (a .dfm
  /// component still needs it, no --db indexes it, or the re-index failed),
  /// NeededBy names the components; no edit behind the row;
  /// 'moved' (C9) -- the C13 move of an entry from the implementation to the
  /// interface uses, Section 'interface';
  /// 'skipped' (1.23.0, C13 N4) -- a removal NOT made because it would strand
  /// instances --only left out; no edit behind it, Line/Section are the kept
  /// entry's, Reason 'would leave N unconverted instance(s) of T'.
  /// Section is 'interface' or 'implementation'. Line is 1-based in the unit
  /// AS READ, before any edit: a removed or kept entry's own line; for an add,
  /// the line the name is written onto (the entry it is appended after, or the
  /// first entry it replaces), or the section keyword's line when a new uses
  /// clause is created. Rule is the book line behind the row, normalised to
  /// '#unuse Old', '#use New' or '#useswap Old -&gt; New1, New2', '#convert'
  /// (C9) for a unit the #convert surface adds, '' for a row no rule asked for. UnitName is spelled as written in the unit for a
  /// removal, kept or moved row and as written in the book for an add.
  /// Reason is '' unless kept or skipped. Source (C9) says what produced the
  /// row: 'rule' (a book line), 'reconcile' (a name the conversion introduced)
  /// or 'convert' (the #convert surface's own To-type add, reported only when
  /// it MOVES a unit). NeededBy (C9) is why the row exists -- see TUsesNeed.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.ConvertApplyJson.PrintApplyReport (DRagLint.CLI.ConvertApplyJson.pas) ?, DRagLint.Convert.Apply.DemoteOnlySkips (DRagLint.Convert.Apply.pas), DRagLint.Convert.UnitRules.TUnitRulePlanner.RecordChanges (DRagLint.Convert.UnitRules.pas), DRagLint.Convert.UnitRules.TUnitRulePlanner.RecordKeeps (DRagLint.Convert.UnitRules.pas), DRagLint.Convert.UnitRules.TUnitRulePlanner.RequestAdd (DRagLint.Convert.UnitRules.pas) (+12 more)</para>
  /// <para>Used in units: DRagLint.CLI.ConvertApplyJson, DRagLint.Convert.Apply, DRagLint.Convert.UnitRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesChange = record
    Action  : string;
    UnitName: string;
    Section : string;
    Line    : Integer;
    Rule    : string;
    Reason  : string;
    /// <summary>C9: 'rule' (a book line asked for it), 'reconcile' (a name the
    /// conversion introduced needs it) or 'convert' (the #convert surface's own
    /// To-type add, reported only when it MOVES a unit).</summary>
    Source  : string;
    /// <summary>C9: why the row exists -- see TUsesNeed. Empty unless kept,
    /// a reconcile add, or a removal that leaves references dangling.</summary>
    NeededBy: TArray<TUsesNeed>;
  end;

  /// <summary>True when two uses-entry spellings name ONE unit (C9 R9: scope
  /// aliases, 'DB' and 'Data.DB').</summary>
  /// <param name="A"><!-- drag-lint:auto type -->const string</param>
  /// <param name="B"><!-- drag-lint:auto type -->const string</param>
  /// <returns><!-- drag-lint:auto type -->Boolean</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.UnitRules.pas), DRagLint.Convert.Apply.BookChosenUnits (DRagLint.Convert.Apply.pas), DRagLint.Convert.UnitRules.UnitRuleWatchList (DRagLint.Convert.UnitRules.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSameUnitFunc = reference to function(const A, B: string): Boolean;

  /// <summary>A watched entry the reconciler decided to KEEP (C9).</summary>
  /// <remarks>
  /// UnitName is the entry as written in the unit. Action is 'kept'
  /// or 'skipped' (the C13 N4 --only shape, kept byte-compatible). NeededBy is
  /// the DISPLAY list (capped at NEEDED_BY_MAX); Keepers is every keeping .dfm
  /// component, uncapped -- a decision about the row reads Keepers (C9 A7-6).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.UnitRules.pas) ?, DRagLint.Convert.Apply.DemoteOnlySkips (DRagLint.Convert.Apply.pas) ?, DRagLint.Convert.UnitRules.TUnitRulePlanner.IsKept (DRagLint.Convert.UnitRules.pas) ?, DRagLint.Convert.UsesReconcile.TReconciler.DecideWatch (DRagLint.Convert.UsesReconcile.pas), DRagLint.Convert.UsesReconcile.TReconciler.PlanDangling (DRagLint.Convert.UsesReconcile.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Convert.UnitRules, DRagLint.Convert.UsesReconcile</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesKeep = record
    UnitName: string;
    Action  : string;
    Reason  : string;
    NeededBy: TArray<TUsesNeed>;
    /// <summary>C9 A7-6: every .dfm component that keeps the unit, uncapped
    /// (same shape as NeededBy); empty unless Reason is the .dfm reason.</summary>
    Keepers : TArray<TUsesNeed>;
  end;

  /// <summary>A unit the reconciler adds because a name the conversion
  /// introduced resolves to it (C9 R7).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.UnitRules.pas) ?, DRagLint.Convert.UnitRules.TUnitRulePlanner.PlanMoves (DRagLint.Convert.UnitRules.pas) ?, DRagLint.Convert.UnitRules.TUnitRulePlanner.RecordChanges (DRagLint.Convert.UnitRules.pas) ?, DRagLint.Convert.UnitRules.TUnitRulePlanner.RequestAdds (DRagLint.Convert.UnitRules.pas) ?, DRagLint.Convert.UsesReconcile.TReconciler.PlanNewNames (DRagLint.Convert.UsesReconcile.pas)</para>
  /// <para>Used in units: DRagLint.Convert.UnitRules, DRagLint.Convert.UsesReconcile</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesReconAdd = record
    UnitName : string;
    ToInterface: Boolean;
    NeededBy   : TArray<TUsesNeed>;
  end;

  /// <summary>The reconciler's verdicts, handed to PlanUnitRules (C9).</summary>
  /// <remarks>
  /// Enabled=False (Default) is the 1.26 planner exactly. With
  /// Enabled: a watched entry named in Keeps is not removed and gets a row of
  /// its own; Adds are requested like #use (into their section, a move when
  /// present in the implementation only); Dangling carries the needed_by of
  /// remove rows (UnitName = entry); SameUnit makes presence, removal and the
  /// ADD-wins normalisation scope-alias aware (nil = case-insensitive equality).
  /// A C13 move is reported as a 'moved' row.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.UnitRules.pas) ?, DRagLint.Convert.Apply.DemoteOnlySkips (DRagLint.Convert.Apply.pas) ?, DRagLint.Convert.UnitRules.PlanUnitRules/5 (DRagLint.Convert.UnitRules.pas), DRagLint.Convert.UnitRules.ReadUsesEntries (DRagLint.Convert.UnitRules.pas), DRagLint.Convert.UnitRules.UnitRuleWatchList (DRagLint.Convert.UnitRules.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Convert.UnitRules, DRagLint.Convert.UsesReconcile</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesNeeds = record
    Enabled : Boolean;
    SameUnit: TSameUnitFunc;
    Keeps   : TArray<TUsesKeep>;
    Adds    : TArray<TUsesReconAdd>;
    Dangling: TArray<TUsesKeep>;
  end;

  /// <summary>One entry of a unit's uses clauses as the planner reads it.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Convert.UnitRules.pas) ?, [drag-lint]declaration (DRagLint.Convert.UsesReconcile.pas) ?, [drag-lint]DRagLint.CLI.ReconcileUnusedUnitsWithBuffer (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.Convert.Apply.DemoteOnlySkips (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.ReconcileUnitUses (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.UnitRules.ReadUsesEntries (DRagLint.Convert.UnitRules.pas) ?, [drag-lint]DRagLint.Convert.UnitRules.TUnitRulePlanner.Entries (DRagLint.Convert.UnitRules.pas), [drag-lint]DRagLint.Convert.UsesReconcile.TReconciler.BuildPostPlan (DRagLint.Convert.UsesReconcile.pas) ?, [drag-lint]DRagLint.Convert.UsesReconcile.TReconciler.DecideWatch (DRagLint.Convert.UsesReconcile.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.Convert.Apply, DRagLint.Convert.UnitRules, DRagLint.Convert.UsesReconcile</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesEntryInfo = record
    Name       : string;
    Section    : string;
    Line       : Integer;
    Conditional: Boolean;
  end;

  /// <summary>One unit the book removes (the WATCH LIST, C9) and the rule
  /// text that removes it, after the ADD-wins normalisation.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.UnitRules.pas), DRagLint.Convert.Apply.BookChosenUnits (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.DemoteOnlySkips (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.ReconcileUnitUses (DRagLint.Convert.Apply.pas), DRagLint.Convert.UnitRules.TUnitRulePlanner.WatchList (DRagLint.Convert.UnitRules.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Convert.UnitRules, DRagLint.Convert.UsesReconcile</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TWatchUnit = record
    UnitName: string;
    Rule    : string;
  end;

  /// <summary>The outcome of PlanUnitRules for one unit.</summary>
  /// <remarks>
  /// Ok=False means the unit is REFUSED: Error names the reason, and Edits and
  /// Changes are both empty -- nothing is planned for the unit at all. Refused
  /// is True for every such deliberate refusal (the unit cannot be rewritten
  /// safely -- apply/1 refused=true) and False only for the planner's own
  /// internal defect (an edit it failed to produce). Ok=True
  /// with no Edits is the normal answer for a unit the book does not touch.
  /// Edits target the unit only, in the whole-line shape TTextEditApplier
  /// applies (a tekDeleteLines of each changed clause's lines plus a
  /// tekInsertLines of its new text, or a tekInsertLines for a created clause).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.Apply.pas) ?, DRagLint.Convert.Apply.BuildApplyPlan.PlanUsesAdditions (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.BuildUnitRulesOnlyPlan (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.ReconcileUnitUses (DRagLint.Convert.Apply.pas), DRagLint.Convert.UnitRules.TUnitRulePlanner.Run (DRagLint.Convert.UnitRules.pas) (+4 more)</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Convert.UnitRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesPlan = record
    Ok     : Boolean;
    Refused: Boolean;
    Error  : string;
    Edits  : TArray<TTextEdit>;
    Changes: TArray<TUsesChange>;
  end;

/// <summary>True when ARules holds at least one unit rule (#unuse, #use or
/// #useswap).</summary>
/// <param name="ARules">The parsed rule book.</param>
/// <returns>True when convert-apply has uses clauses to change for any unit
/// it is run on; False for a book of #convert blocks alone.</returns>
/// <remarks>
/// Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConvertApply.DoConvertApply (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.ConvertApply.DoConvertApply.RunUnit (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.ConvertApplyJson.ConvertApplyComponentPart (DRagLint.CLI.ConvertApplyJson.pas), DRagLint.Convert.Apply.BuildApplyPlan.PlanUsesAdditions (DRagLint.Convert.Apply.pas)</para>
/// <para>Returns: False</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BookHasUnitRules(const ARules: TConversionRuleSet): Boolean;

/// <summary>Plans the uses-clause edits ARules' unit rules make to one unit,
/// folding in the units convert-apply's #convert blocks add, so every uses
/// change to the unit comes from one planner and no unit is added twice.</summary>
/// <param name="AUnitPas">The unit's path; the edits' FilePath, and the name
/// used in a refusal message.</param>
/// <param name="AText">The unit's full text as read from disk (any mix of
/// CRLF / LF / CR line breaks; line numbers are counted the way
/// TTextEditApplier counts them).</param>
/// <param name="ARules">The parsed rule book. Only #unuse / #use / #useswap
/// act; #convert blocks' trailing units count as ADDS for the ADD-wins
/// normalisation but are not added by this routine.</param>
/// <param name="AExtraAdds">Units a #convert block needs added (the To
/// types' declaring units). Added once each, like #use, but into the
/// implementation uses when the unit has one, else the interface uses, else a
/// new implementation clause -- the section TFindUnitRefactoring.Build picks.
/// They produce edits but no TUsesChange row: they are the #convert surface,
/// not a unit rule. (The C9 overload with ANeeds.Enabled reports each one
/// actually added as an 'add' row, rule '#convert', source 'rule'.)</param>
/// <param name="AInterfaceAdds">The units of AExtraAdds that must go to the
/// INTERFACE uses because a retyped field of their To type is declared in the
/// interface section (C13 a). Requested first, so a #use of the same unit does
/// not pull it into the implementation; one the unit uses ONLY in its
/// implementation clause is MOVED (removed there, added to the interface; no
/// TUsesChange row). Default nil: every extra add takes the section rule
/// above.</param>
/// <returns>The plan; see TUsesPlan. Ok=False (with Error) when the text is
/// not a unit with interface and implementation sections, when a clause
/// cannot be read, when an entry to remove sits in a conditional region, when
/// a removal would cross a conditional directive, or when an add has no
/// unconditional entry to follow.</returns>
/// <remarks>
/// Pure: reads nothing but its arguments and writes nothing. The
/// contract (remove Old, add each New once in any case, keep Old's section) is
/// pinned by DLTester DLT.T2c4.UnitRules.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.Apply.BuildApplyPlan (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.BuildApplyPlan.PlanUsesAdditions (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.BuildUnitRulesOnlyPlan (DRagLint.Convert.Apply.pas)</para>
/// <para>Calls: Default, DRagLint.Convert.UnitRules.PlanUnitRules/6</para>
/// <para>Returns: PlanUnitRules(AUnitPas, AText, ARules, AExtraAdds, AInterfaceAdds, Default(TUsesNeeds))</para>
/// <para>Overload 1 of 2</para>
/// <para>Directives: overload</para>
/// <seealso cref="DRagLint.Convert.UnitRules.PlanUnitRules"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanUnitRules(const AUnitPas, AText: string; const ARules: TConversionRuleSet;
  const AExtraAdds: TArray<string>; const AInterfaceAdds: TArray<string> = nil): TUsesPlan; overload;

/// <summary>PlanUnitRules with the C9 reconciler's verdicts (see TUsesNeeds).</summary>
/// <param name="AUnitPas">As the other overload.</param>
/// <param name="AText">As the other overload.</param>
/// <param name="ARules">As the other overload.</param>
/// <param name="AExtraAdds">As the other overload.</param>
/// <param name="AInterfaceAdds">As the other overload.</param>
/// <param name="ANeeds">The verdicts; Default(TUsesNeeds) is the other overload.</param>
/// <returns>The plan. Rows gain Source / NeededBy; a kept entry plans no edit
/// and never refuses (a {$IF} entry included).</returns>
/// <remarks>
/// Pure. Pinned by tests\autotest\run_convert_apply_uses_reconcile.ps1.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.Apply.ReconcileUnitUses (DRagLint.Convert.Apply.pas), DRagLint.Convert.UnitRules.PlanUnitRules/5 (DRagLint.Convert.UnitRules.pas)</para>
/// <para>Calls: DRagLint.Convert.UnitRules.TUnitRulePlanner.Create, DRagLint.Convert.UnitRules.TUnitRulePlanner.Run</para>
/// <para>Returns: Planner.Run(ARules, AExtraAdds, AInterfaceAdds)</para>
/// <para>Overload 2 of 2</para>
/// <para>Directives: overload</para>
/// <seealso cref="DRagLint.Convert.UnitRules.TUnitRulePlanner.Create"/>
/// <seealso cref="DRagLint.Convert.UnitRules.TUnitRulePlanner.Run"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanUnitRules(const AUnitPas, AText: string; const ARules: TConversionRuleSet;
  const AExtraAdds, AInterfaceAdds: TArray<string>; const ANeeds: TUsesNeeds): TUsesPlan; overload;

/// <summary>The entries of a unit's interface and implementation uses
/// clauses, read with the planner's own lexer (C9).</summary>
/// <param name="AUnitPas">The unit's path (for the error text only).</param>
/// <param name="AText">The unit's text.</param>
/// <param name="AEntries">Out: every entry, interface first, in order.</param>
/// <returns>False when the text cannot be read as a unit (AEntries empty).</returns>
/// <remarks>
/// Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ReconcileUnusedUnitsWithBuffer (DRagLint.CLI.pas), DRagLint.Convert.Apply.ReconcileUnitUses (DRagLint.Convert.Apply.pas), DRagLint.Convert.UsesReconcile.TReconciler.Reconcile (DRagLint.Convert.UsesReconcile.pas)</para>
/// <para>Calls: Default, DRagLint.Convert.UnitRules.TUnitRulePlanner.Create, DRagLint.Convert.UnitRules.TUnitRulePlanner.Entries</para>
/// <para>Returns: Planner.Entries(AEntries)</para>
/// <seealso cref="DRagLint.Convert.UnitRules.TUnitRulePlanner.Create"/>
/// <seealso cref="DRagLint.Convert.UnitRules.TUnitRulePlanner.Entries"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadUsesEntries(const AUnitPas, AText: string; out AEntries: TArray<TUsesEntryInfo>): Boolean;

/// <summary>The units ARules removes -- every #unuse and #useswap Old -- after
/// the ADD-wins normalisation PlanUnitRules applies (C9 watch list).</summary>
/// <param name="ARules">The parsed rule book.</param>
/// <param name="AExtraAdds">Units the #convert surface adds (never watched).</param>
/// <param name="ASameUnit">Alias predicate for ADD wins; nil = equality.</param>
/// <returns>One entry per watched unit, book spelling, in book order.</returns>
/// <remarks>
/// Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.Apply.BookChosenUnits (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.DemoteOnlySkips (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.ReconcileUnitUses (DRagLint.Convert.Apply.pas), DRagLint.Convert.UsesReconcile.TReconciler.Degrade (DRagLint.Convert.UsesReconcile.pas), DRagLint.Convert.UsesReconcile.TReconciler.Reconcile (DRagLint.Convert.UsesReconcile.pas)</para>
/// <para>Calls: Default, DRagLint.Convert.UnitRules.TUnitRulePlanner.Create, DRagLint.Convert.UnitRules.TUnitRulePlanner.WatchList</para>
/// <para>Returns: Planner.WatchList(ARules, AExtraAdds)</para>
/// <seealso cref="DRagLint.Convert.UnitRules.TUnitRulePlanner.Create"/>
/// <seealso cref="DRagLint.Convert.UnitRules.TUnitRulePlanner.WatchList"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UnitRuleWatchList(const ARules: TConversionRuleSet; const AExtraAdds: TArray<string>;
  const ASameUnit: TSameUnitFunc): TArray<TWatchUnit>;

/// <summary>The 1-based line of a unit's 'implementation' keyword, found
/// TOKEN by token with the planner's own lexer (C9 A8-3), so a comment glued
/// to it ('implementation{...}', 'implementation(*...*)') or the word inside
/// a comment or string elsewhere does not mislead it.</summary>
/// <param name="AText">The unit's text (any mix of CRLF / LF / CR).</param>
/// <returns>The keyword's line, or 0 when the text has none.</returns>
/// <remarks>
/// Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.Apply.BuildApplyPlan.FoldGlyphOutcome (DRagLint.Convert.Apply.pas), DRagLint.Convert.UsesReconcile.ImplementationLine (DRagLint.Convert.UsesReconcile.pas)</para>
/// <para>Calls: DRagLint.Convert.UnitRules.IsWord, DRagLint.Convert.UnitRules.TUnitText.Create, DRagLint.Convert.UnitRules.TUnitText.LineOf, DRagLint.Convert.UnitRules.TUsesLexer.Create, DRagLint.Convert.UnitRules.TUsesLexer.Next</para>
/// <para>Returns: 0; Txt.LineOf(T.Start)</para>
/// <seealso cref="DRagLint.Convert.UnitRules.IsWord"/>
/// <seealso cref="DRagLint.Convert.UnitRules.TUnitText.Create"/>
/// <seealso cref="DRagLint.Convert.UnitRules.TUnitText.LineOf"/>
/// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Create"/>
/// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Next"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ImplementationKeywordLine(const AText: string): Integer;

/// <summary>Reads one uses clause, 'Name[.Name...] [in 'path']' (, ...) ';',
/// after an already-consumed `uses` token.</summary>
/// <param name="ALex">The lexer, positioned just after AUsesTok; it is left
/// just after the `;`, and its DirectiveIn then knows every directive up to
/// there.</param>
/// <param name="AUsesTok">The `uses` token ALex returned.</param>
/// <param name="AClause">Receives Start, Stop, Entries, Commas, UsesTok,
/// Semi and Present = True on success; Section and KwLine are untouched.</param>
/// <returns>False on any other shape (AClause then partly filled; ignore it).</returns>
/// <remarks>
/// Shared by the unit-rule planner and DRagLint.Report.CyclePlan
/// (E18 T3a), so the uses grammar lives in one place.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.UnitRules.TUnitRulePlanner.ReadUnit (DRagLint.Convert.UnitRules.pas), DRagLint.Report.CyclePlan.ScanClause (DRagLint.Report.CyclePlan.pas)</para>
/// <para>Calls: Default, DRagLint.Convert.UnitRules.IsSym, DRagLint.Convert.UnitRules.IsWord, DRagLint.Convert.UnitRules.TUsesLexer.Next, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
/// <para>Returns: False; True</para>
/// <seealso cref="DRagLint.Convert.UnitRules.IsSym"/>
/// <seealso cref="DRagLint.Convert.UnitRules.IsWord"/>
/// <seealso cref="DRagLint.Convert.UnitRules.TUsesLexer.Next"/>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseClause(ALex: TUsesLexer; const AUsesTok: TTok; var AClause: TUsesClause): Boolean;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Defaults;

const
  SECTION_INTF = 'interface';
  SECTION_IMPL = 'implementation';
  LF           = #10;
  CRLF         = #13#10;
  QUOTE        = '''';
  TRIPLE_QUOTE = '''''''';
  DIR_OPEN_LEN = 2;  // brace + dollar
  { C9 review: uses[].rule of a unit the #convert surface adds (a To type's unit or a block's
    trailing unit) -- reported as an add row like any rule add, source 'rule' }
  CONVERT_ADD_RULE = '#convert';
  PAR_OPEN_LEN = 3;  // paren + star + dollar

type
  TSpan = record
    Start: Integer;
    Stop : Integer;
  end;

function IsIdentStart(C: Char): Boolean;
begin
  Result:= CharInSet(C, ['A'..'Z', 'a'..'z', '_']);
end;

function IsIdentChar(C: Char): Boolean;
begin
  Result:= CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

function IsBlank(const S: string): Boolean;
var
  C: Char;
begin
  for C in S do
    if C > ' ' then Exit(False);
  Result:= True;
end;

constructor TUsesLexer.Create(const AText: string);
begin
  inherited Create;
  FText      := AText;
  FPos       := 1;
  FDirectives:= TList<Integer>.Create;
end;

destructor TUsesLexer.Destroy;
begin
  FDirectives.Free;
  inherited Destroy;
end;

procedure TUsesLexer.SkipTo(const ACloser: string);
var
  P: Integer;
begin
  P:= Pos(ACloser, FText, FPos);
  FPos:= if P = 0 then Length(FText) + 1 else P + Length(ACloser);
end;

procedure TUsesLexer.Directive(AStart, ABodyStart: Integer; const ACloser: string);
var
  P   : Integer;
  Name: string;
begin
  P:= ABodyStart;
  while (P <= Length(FText)) and IsIdentChar(FText[P]) do Inc(P);
  Name:= UpperCase(Copy(FText, ABodyStart, P - ABodyStart));
  { W6 C5: a non-conditional directive neither selects text nor changes it -- trivia, like a comment }
  if Pos(' ' + Name + ' ', ' REGION ENDREGION WARN HINTS MESSAGE ') = 0 then FDirectives.Add(AStart);
  if (Name = 'IF') or (Name = 'IFDEF') or (Name = 'IFNDEF') or (Name = 'IFOPT') then
    Inc(FDepth)
  else if ((Name = 'ENDIF') or (Name = 'IFEND')) and (FDepth > 0) then
    Dec(FDepth);
  FPos:= ABodyStart;
  SkipTo(ACloser);
end;

procedure TUsesLexer.SkipTrivia;
var
  C, D: Char;
begin
  while FPos <= Length(FText) do
  begin
    C:= FText[FPos];
    D:= if FPos < Length(FText) then FText[FPos + 1] else #0;
    if C <= ' ' then
      Inc(FPos)
    else if (C = '/') and (D = '/') then
      SkipTo(LF)
    else if (C = '{') and (D = '$') then
      Directive(FPos, FPos + DIR_OPEN_LEN, '}')
    else if C = '{' then
      SkipTo('}')
    else if (C = '(') and (D = '*') then
    begin
      if Copy(FText, FPos, PAR_OPEN_LEN) = '(*$' then
        Directive(FPos, FPos + PAR_OPEN_LEN, '*)')
      else
        SkipTo('*)');
    end
    else
      Break;
  end;
end;

{ A Delphi 12+ multi-line string opens with three quotes and NOTHING but
  blanks after them on the line. Four quotes ('''') is the ordinary literal
  holding one quote, and '''abc' a literal starting with one -- neither opens
  a multi-line string. }
function TUsesLexer.IsMultiLineOpener: Boolean;
var
  P: Integer;
begin
  if Copy(FText, FPos, Length(TRIPLE_QUOTE)) <> TRIPLE_QUOTE then Exit(False);
  P:= FPos + Length(TRIPLE_QUOTE);
  while (P <= Length(FText)) and CharInSet(FText[P], [' ', #9]) do Inc(P);
  Result:= (P > Length(FText)) or (FText[P] = LF);
end;

procedure TUsesLexer.ReadString;
begin
  if IsMultiLineOpener then
  begin
    { Delphi 12+ multi-line string: runs to the next triple quote. }
    Inc(FPos, Length(TRIPLE_QUOTE));
    SkipTo(TRIPLE_QUOTE);
    Exit;
  end;
  Inc(FPos);
  while FPos <= Length(FText) do
  begin
    if FText[FPos] = LF then Break;  { unterminated: stop at the line end }
    if FText[FPos] = QUOTE then
    begin
      if (FPos < Length(FText)) and (FText[FPos + 1] = QUOTE) then
        Inc(FPos, Length(QUOTE + QUOTE))
      else
      begin
        Inc(FPos);
        Break;
      end;
    end
    else
      Inc(FPos);
  end;
end;

function TUsesLexer.Next: TTok;
var
  C: Char;
begin
  SkipTrivia;
  Result:= Default(TTok);
  Result.Start:= FPos;
  Result.Depth:= FDepth;
  if FPos > Length(FText) then
  begin
    Result.Kind:= tkEof;
    Result.Stop:= FPos;
    Exit;
  end;
  C:= FText[FPos];
  if (C = '&') and (FPos < Length(FText)) and IsIdentStart(FText[FPos + 1]) then
  begin
    Inc(FPos);
    Result.Escaped:= True;
  end;
  if IsIdentStart(FText[FPos]) then
  begin
    Result.Kind:= tkIdent;
    Result.Start:= FPos;
    while (FPos <= Length(FText)) and IsIdentChar(FText[FPos]) do Inc(FPos);
  end
  else if C = QUOTE then
  begin
    Result.Kind:= tkString;
    ReadString;
  end
  else if CharInSet(C, ['0'..'9']) then
  begin
    Result.Kind:= tkSym;
    while (FPos <= Length(FText)) and IsIdentChar(FText[FPos]) do Inc(FPos);
  end
  else
  begin
    Result.Kind:= tkSym;
    Inc(FPos);
  end;
  Result.Stop:= FPos;
  Result.Text:= Copy(FText, Result.Start, Result.Stop - Result.Start);
end;

function TUsesLexer.DirectiveIn(AFrom, ATo: Integer): Boolean;
var
  P: Integer;
begin
  for P in FDirectives do
    if (P >= AFrom) and (P < ATo) then Exit(True);
  Result:= False;
end;

function IsWord(const T: TTok; const AWord: string): Boolean;
begin
  Result:= (T.Kind = tkIdent) and not T.Escaped and SameText(T.Text, AWord);
end;

function IsSym(const T: TTok; const ASym: string): Boolean;
begin
  Result:= (T.Kind = tkSym) and (T.Text = ASym);
end;

function ParseClause(ALex: TUsesLexer; const AUsesTok: TTok; var AClause: TUsesClause): Boolean;
var
  T      : TTok;
  E      : TUsesEntry;
  Entries: TList<TUsesEntry>;
  Commas : TList<TTok>;
begin
  Result := False;
  Entries:= TList<TUsesEntry>.Create;
  Commas := TList<TTok>.Create;
  try
    AClause.Start  := AUsesTok.Start;
    AClause.UsesTok:= AUsesTok;
    repeat
      T:= ALex.Next;
      if T.Kind <> tkIdent then Exit;
      E:= Default(TUsesEntry);
      E.Name := T.Text;
      E.Start:= T.Start;
      E.Stop := T.Stop;
      E.Depth:= T.Depth;
      E.Escaped:= T.Escaped;
      T:= ALex.Next;
      while IsSym(T, '.') do
      begin
        T:= ALex.Next;
        if T.Kind <> tkIdent then Exit;
        E.Name:= E.Name + '.' + T.Text;
        E.Stop:= T.Stop;
        T:= ALex.Next;
      end;
      if IsWord(T, 'in') then
      begin
        T:= ALex.Next;
        if T.Kind <> tkString then Exit;
        E.Stop:= T.Stop;
        T:= ALex.Next;
      end;
      Entries.Add(E);
      if IsSym(T, ',') then
        Commas.Add(T)
      else if not IsSym(T, ';') then
        Exit;
    until IsSym(T, ';');
    AClause.Stop   := T.Stop;
    AClause.Semi   := T;
    AClause.Present:= True;
    AClause.Entries:= Entries.ToArray;
    AClause.Commas := Commas.ToArray;
    Result:= True;
  finally
    Commas.Free;
    Entries.Free;
  end;
end;

type
  { The unit's text, LF-normalised, and its line starts: every line question
    the planner asks, and the rebuild of one uses clause's lines into edits. }
  TUnitText = class
  private
    FFilePath  : string;
    FText      : string;
    FLineStarts: TList<Integer>;
  public
    constructor Create(const AFilePath, AText: string);
    destructor Destroy; override;
    function LineOf(AOfs: Integer): Integer;
    function LineStop(ALine: Integer): Integer;
    function LineIsBlank(ALine: Integer): Boolean;
    function EmitRegion(const AC: TUsesClause; ASpans: TList<TSpan>; AInsAt: Integer;
      const AInsText: string; AWhole: Boolean; AEdits: TList<TTextEdit>): Integer;
    property Text: string read FText;
  end;

  { One planning run. A class so the many small steps share the lexed unit
    and the accumulating plan instead of passing a dozen parameters. }
  TUnitRulePlanner = class  // dl:ok high-response@7a45 -- REVIEWED 2026-10-06: 51 since PlanMoves (C13 a) joined; one uses-clause rewrite whose steps share the parsed clauses -- splitting it would pass that state between classes
  private
    FUnitPas   : string;
    FUnitName  : string;
    FUnit      : TUnitText;
    FText      : string;
    FLex       : TUsesLexer;
    FClauses   : array[0..1] of TUsesClause;
    FEdits     : TList<TTextEdit>;
    FChanges   : TList<TUsesChange>;
    FRemoveRule: TDictionary<string, string>;
    FAddSet    : TDictionary<string, Boolean>;
    FAdds      : array[0..1] of TList<TUsesChange>;
    FError     : string;
    FRefused   : Boolean;
    FNeeds     : TUsesNeeds;                    { C9; Enabled=False = the 1.26 planner }
    FMoved     : TDictionary<string, Boolean>;  { C9: units a C13 move relocates }
    function ReadUnit: Boolean;
    procedure Normalise(const ARules: TConversionRuleSet; const AExtraAdds: TArray<string>);
    function Same(const A, B: string): Boolean;
    function InAddSet(const AName: string): Boolean;
    function RuleFor(const AEntry: string; out ARule: string): Boolean;
    function IsKept(const AEntry: string): Boolean;
    function DanglingOf(const AEntry: string): TArray<TUsesNeed>;
    procedure RecordKeeps;
    function IsPresent(const AName: string): Boolean;
    function SectionOf(const AName: string): Integer;
    procedure RequestAdd(const AName: string; ASection: Integer; const ARule: string;
      const ASource: string = ''; const ANeededBy: TArray<TUsesNeed> = nil);
    procedure RequestAdds(const ARules: TConversionRuleSet; const AExtraAdds, AInterfaceAdds: TArray<string>);
    procedure PlanMoves(const AInterfaceAdds: TArray<string>);
    function Refuse(const AMsg: string): Boolean;
    function RemovalSpans(const AC: TUsesClause; AIdx, ALastKept: Integer;
      AClaimed: TList<Integer>; ASpans: TList<TSpan>): Boolean;
    function MarkRemovals(const AC: TUsesClause; out ARemoved: TArray<Boolean>;
      out ALastKept: Integer): Boolean;
    function RecordChanges(const AC: TUsesClause; const ARemoved: TArray<Boolean>;
      AAdds: TList<TUsesChange>; AAddLine, AEmitted: Integer): Boolean;
    function PlanClause(AIdx: Integer): Boolean;
  public
    constructor Create(const AUnitPas, AText: string; const ANeeds: TUsesNeeds);
    destructor Destroy; override;
    function Run(const ARules: TConversionRuleSet; const AExtraAdds, AInterfaceAdds: TArray<string>): TUsesPlan;
    function Entries(out AEntries: TArray<TUsesEntryInfo>): Boolean;
    function WatchList(const ARules: TConversionRuleSet; const AExtraAdds: TArray<string>): TArray<TWatchUnit>;
  end;

function SwapRuleText(const R: TConversionRule): string;
begin
  Result:= '#useswap ' + R.UnitName + ' -> ' + String.Join(', ', R.UnitsAdd);
end;

constructor TUnitRulePlanner.Create(const AUnitPas, AText: string; const ANeeds: TUsesNeeds);
begin
  inherited Create;
  FNeeds  := ANeeds;
  FMoved  := TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  FUnitPas:= AUnitPas;
  FUnit   := TUnitText.Create(AUnitPas, AText);
  FText   := FUnit.Text;
  FLex    := TUsesLexer.Create(FText);
  FEdits  := TList<TTextEdit>.Create;
  FChanges:= TList<TUsesChange>.Create;
  FRemoveRule:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  FAddSet    := TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  FAdds[0]:= TList<TUsesChange>.Create;
  FAdds[1]:= TList<TUsesChange>.Create;
  FClauses[0]:= Default(TUsesClause);
  FClauses[1]:= Default(TUsesClause);
  FClauses[0].Section:= SECTION_INTF;
  FClauses[1].Section:= SECTION_IMPL;
end;

destructor TUnitRulePlanner.Destroy;
begin
  FAdds[1].Free;
  FAdds[0].Free;
  FMoved.Free;
  FAddSet.Free;
  FRemoveRule.Free;
  FChanges.Free;
  FEdits.Free;
  FLex.Free;
  FUnit.Free;
  inherited Destroy;
end;

constructor TUnitText.Create(const AFilePath, AText: string);
var
  I: Integer;
begin
  inherited Create;
  FFilePath  := AFilePath;
  FText      := AText.Replace(#13#10, LF).Replace(#13, LF);
  FLineStarts:= TList<Integer>.Create;
  FLineStarts.Add(1);
  for I:= 1 to Length(FText) do
    if FText[I] = LF then FLineStarts.Add(I + 1);
end;

destructor TUnitText.Destroy;
begin
  FLineStarts.Free;
  inherited Destroy;
end;

function TUnitText.LineOf(AOfs: Integer): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  Lo:= 0;
  Hi:= FLineStarts.Count - 1;
  while Lo < Hi do
  begin
    Mid:= (Lo + Hi + 1) div 2;
    if FLineStarts[Mid] <= AOfs then Lo:= Mid else Hi:= Mid - 1;
  end;
  Result:= Lo + 1;
end;

{ Offset of the LF ending ALine (or Length + 1 for the last line). }
function TUnitText.LineStop(ALine: Integer): Integer;
begin
  Result:= if ALine < FLineStarts.Count then FLineStarts[ALine] - 1 else Length(FText) + 1;
end;

function TUnitText.LineIsBlank(ALine: Integer): Boolean;
begin
  if (ALine < 1) or (ALine > FLineStarts.Count) then Exit(False);
  Result:= IsBlank(Copy(FText, FLineStarts[ALine - 1], LineStop(ALine) - FLineStarts[ALine - 1]));
end;

{ A deliberate refusal: the unit cannot be rewritten safely (apply/1
  refused=true). Always returns False, for Exit(Refuse(...)). }
function TUnitRulePlanner.Refuse(const AMsg: string): Boolean;
begin
  FError  := Format('%s: %s -- unit rules not applied to this unit', [ExtractFileName(FUnitPas), AMsg]);
  FRefused:= True;
  Result  := False;
end;

{ Finds 'unit', 'interface', 'implementation' and the uses clause straight
  after each section keyword. }
function TUnitRulePlanner.ReadUnit: Boolean;
var
  T: TTok;
begin
  T:= FLex.Next;
  if not IsWord(T, 'unit') then Exit(Refuse('not a unit (unit rules apply to a unit''s interface and implementation uses)'));
  T:= FLex.Next;
  FUnitName:= T.Text;
  T:= FLex.Next;
  while IsSym(T, '.') do
  begin
    T:= FLex.Next;
    FUnitName:= FUnitName + '.' + T.Text;
    T:= FLex.Next;
  end;
  while (T.Kind <> tkEof) and not IsWord(T, SECTION_INTF) do T:= FLex.Next;
  if T.Kind = tkEof then Exit(Refuse('no interface section found'));
  FClauses[0].KwLine:= FUnit.LineOf(T.Start);
  T:= FLex.Next;
  if IsWord(T, 'uses') then
  begin
    if not ParseClause(FLex, T, FClauses[0]) then
      Exit(Refuse(Format('could not read the interface uses clause (line %d)', [FUnit.LineOf(T.Start)])));
    T:= FLex.Next;
  end;
  while (T.Kind <> tkEof) and not IsWord(T, SECTION_IMPL) do T:= FLex.Next;
  if T.Kind = tkEof then Exit(Refuse('no implementation section found'));
  FClauses[1].KwLine:= FUnit.LineOf(T.Start);
  T:= FLex.Next;
  if IsWord(T, 'uses') and not ParseClause(FLex, T, FClauses[1]) then
    Exit(Refuse(Format('could not read the implementation uses clause (line %d)', [FUnit.LineOf(T.Start)])));
  Result:= True;
end;

{ ADD wins: every unit the book adds anywhere -- #use, a #useswap New, a
  #convert block's trailing units, the #convert To types' units -- is never
  removed, exactly as the editor's NormalizeUnitSets folds them. }
procedure TUnitRulePlanner.Normalise(const ARules: TConversionRuleSet; const AExtraAdds: TArray<string>);
var
  R: TConversionRule;
  U: string;
begin
  for R in ARules.Rules do
    case R.Kind of
      rkUse    : FAddSet.AddOrSetValue(R.UnitName, True);
      rkUseSwap, rkConvert:
        for U in R.UnitsAdd do FAddSet.AddOrSetValue(U, True);
    end;
  for U in AExtraAdds do FAddSet.AddOrSetValue(U, True);
  for R in ARules.Rules do
    if (R.UnitName <> '') and not InAddSet(R.UnitName) and not FRemoveRule.ContainsKey(R.UnitName) then
      case R.Kind of
        rkUnuse  : FRemoveRule.Add(R.UnitName, '#unuse ' + R.UnitName);
        rkUseSwap: FRemoveRule.Add(R.UnitName, SwapRuleText(R));
      end;
end;

{ C9: two spellings name one unit -- scope-alias aware when the reconciler
  handed a predicate, plain case-insensitive equality otherwise (1.26). }
function TUnitRulePlanner.Same(const A, B: string): Boolean;
begin
  Result:= if FNeeds.Enabled and Assigned(FNeeds.SameUnit) then FNeeds.SameUnit(A, B) else SameText(A, B);
end;

function TUnitRulePlanner.InAddSet(const AName: string): Boolean;
begin
  Result:= FAddSet.ContainsKey(AName);
  if Result or not FNeeds.Enabled then Exit;
  for var K: string in FAddSet.Keys do
    if Same(K, AName) then Exit(True);
end;

{ The removal rule that names the entry AEntry -- the exact spelling first (a
  C13 move is keyed by the entry itself, rule ''), then, under C9, any watched
  unit the entry is an alias of. False when nothing removes it. }
function TUnitRulePlanner.RuleFor(const AEntry: string; out ARule: string): Boolean;
begin
  Result:= FRemoveRule.TryGetValue(AEntry, ARule);
  if Result or not FNeeds.Enabled then Exit;
  for var P: TPair<string, string> in FRemoveRule do
    if (P.Value <> '') and Same(P.Key, AEntry) then
    begin
      ARule:= P.Value;
      Exit(True);
    end;
end;

function TUnitRulePlanner.IsKept(const AEntry: string): Boolean;
begin
  if FNeeds.Enabled then
    for var K: TUsesKeep in FNeeds.Keeps do
      if SameText(K.UnitName, AEntry) then Exit(True);
  Result:= False;
end;

function TUnitRulePlanner.DanglingOf(const AEntry: string): TArray<TUsesNeed>;
begin
  Result:= nil;
  for var D: TUsesKeep in FNeeds.Dangling do
    if SameText(D.UnitName, AEntry) then Exit(D.NeededBy);
end;

{ C9: one row per watched entry the reconciler KEPT -- no edit behind it,
  Line/Section the entry's own, after every edit-backed row. }
procedure TUnitRulePlanner.RecordKeeps;
var
  Rule: string;
begin
  for var K: TUsesKeep in FNeeds.Keeps do
    for var S: Integer:= 0 to 1 do
      for var E: TUsesEntry in FClauses[S].Entries do
        if SameText(E.Name, K.UnitName) and RuleFor(E.Name, Rule) and (Rule <> '') then
        begin
          var Ch: TUsesChange:= Default(TUsesChange);
          Ch.Action  := K.Action;
          Ch.UnitName:= E.Name;
          Ch.Section := FClauses[S].Section;
          Ch.Line    := FUnit.LineOf(E.Start);
          Ch.Rule    := Rule;
          Ch.Reason  := K.Reason;
          Ch.Source  := 'rule';
          Ch.NeededBy:= K.NeededBy;
          FChanges.Add(Ch);
        end;
end;

function TUnitRulePlanner.IsPresent(const AName: string): Boolean;
var
  S   : Integer;
  E   : TUsesEntry;
  C   : TUsesChange;
  Rule: string;
begin
  for S:= 0 to 1 do
  begin
    for E in FClauses[S].Entries do
      if Same(E.Name, AName) and (IsKept(E.Name) or not RuleFor(E.Name, Rule)) then Exit(True);
    for C in FAdds[S] do
      if Same(C.UnitName, AName) then Exit(True);
  end;
  Result:= False;
end;

{ The section AName is used in: 0 interface (preferred when in both), 1
  implementation, -1 absent. }
function TUnitRulePlanner.SectionOf(const AName: string): Integer;
var
  S: Integer;
  E: TUsesEntry;
begin
  for S:= 0 to 1 do
    for E in FClauses[S].Entries do
      if Same(E.Name, AName) then Exit(S);
  Result:= -1;
end;

procedure TUnitRulePlanner.RequestAdd(const AName: string; ASection: Integer; const ARule: string;
  const ASource: string; const ANeededBy: TArray<TUsesNeed>);
var
  C: TUsesChange;
begin
  if (Trim(AName) = '') or SameText(AName, FUnitName) then Exit;
  if IsPresent(AName) then
  begin
    { C9 A8-1: a book rule asking for a unit the #convert surface already
      requested is that add's reason -- its row keeps the section the unit is
      written to and takes the rule's text }
    if FNeeds.Enabled and (ARule <> '') then
      for var S: Integer:= 0 to 1 do
        for var I: Integer:= 0 to FAdds[S].Count - 1 do
          if Same(FAdds[S][I].UnitName, AName) and (FAdds[S][I].Rule = CONVERT_ADD_RULE) then
          begin
            C:= FAdds[S][I];
            C.Rule  := ARule;
            C.Source:= 'rule';
            FAdds[S][I]:= C;
          end;
    Exit;
  end;
  C:= Default(TUsesChange);
  C.Action  := 'add';
  C.UnitName:= Trim(AName);
  C.Section := FClauses[ASection].Section;
  C.Rule    := ARule;
  C.Source  := if (ASource = '') and (ARule <> '') then 'rule' else ASource;
  C.NeededBy:= ANeededBy;
  FAdds[ASection].Add(C);
end;

{ C13 a: a unit an INTERFACE declaration needs that the unit uses only in its
  implementation clause is MOVED -- removed there (a removal with no rule, so
  no uses[] row) and then added to the interface by RequestAdds. Left where it
  is, the interface declaration fails E2003. }
procedure TUnitRulePlanner.PlanMoves(const AInterfaceAdds: TArray<string>);
var
  U: string;

  procedure Move(const AUnit: string);
  begin
    if SectionOf(AUnit) <> 1 then Exit;
    for var E: TUsesEntry in FClauses[1].Entries do
      if Same(E.Name, AUnit) then
      begin
        FRemoveRule.AddOrSetValue(E.Name, '');
        FMoved.AddOrSetValue(AUnit, True);
      end;
  end;

begin
  for U in AInterfaceAdds do Move(U);
  { C9: a reconcile add an interface declaration needs moves the same way.
    Unreachable through convert-apply since 1.27.0: no .pas surface writes a
    name the reconciler adds (see UsesReconcile.TReconciler.PlanNewNames) }
  if FNeeds.Enabled then
    for var A: TUsesReconAdd in FNeeds.Adds do
      if A.ToInterface then Move(A.UnitName);
end;

procedure TUnitRulePlanner.RequestAdds(const ARules: TConversionRuleSet; const AExtraAdds, AInterfaceAdds: TArray<string>);
var
  R: TConversionRule;
  U: string;
  S: Integer;
begin
  { C9 review: under C9 the #convert surface's adds are uses[] rows too (rule
    '#convert', source 'rule'), so an editor counts every unit written;
    the 1.26 planner (Enabled=False) keeps them silent }
  var ConvertRule  : string:= if FNeeds.Enabled then CONVERT_ADD_RULE else '';
  var ConvertSource: string:= if FNeeds.Enabled then 'rule' else '';
  { C13 a: a To type whose retyped field is declared in the interface needs
    its unit THERE -- requested before any rule, so IsPresent then keeps a
    #use or the section rule below from adding it a second time }
  for U in AInterfaceAdds do RequestAdd(U, 0, ConvertRule, ConvertSource);
  for R in ARules.Rules do
    case R.Kind of
      rkUse: RequestAdd(R.UnitName, 1, '#use ' + R.UnitName);
      rkUseSwap:
      begin
        { a swap depends on Old: a unit that does not use it is not touched }
        S:= SectionOf(R.UnitName);
        if S < 0 then Continue;
        for U in R.UnitsAdd do RequestAdd(U, S, SwapRuleText(R));
      end;
    end;
  { the #convert surface's own uses-add: TFindUnitRefactoring's section rule }
  S:= 1;
  if (Length(FClauses[1].Entries) = 0) and (Length(FClauses[0].Entries) > 0) then S:= 0;
  for U in AExtraAdds do RequestAdd(U, S, ConvertRule, ConvertSource);
  { C9 R7: units a name the conversion introduced resolves to }
  if FNeeds.Enabled then
    for var A: TUsesReconAdd in FNeeds.Adds do
      RequestAdd(A.UnitName, if A.ToInterface then 0 else 1, '', 'reconcile', A.NeededBy);
end;

{ The spans that remove entry AIdx and ONE adjacent comma: the following comma
  when a kept entry comes later, else the preceding one -- falling back to the
  other side when the preferred comma is conditional, already taken, or has a
  directive between it and the entry. False when neither side is safe. }
function TUnitRulePlanner.RemovalSpans(const AC: TUsesClause; AIdx, ALastKept: Integer;
  AClaimed: TList<Integer>; ASpans: TList<TSpan>): Boolean;
var
  E: TUsesEntry;

  function Span(AStart, AStop: Integer): TSpan;
  begin
    Result.Start:= AStart;
    Result.Stop := AStop;
  end;

  function TryFollow: Boolean;
  var
    Cm: TTok;
    P : Integer;
  begin
    Result:= False;
    if AIdx >= Length(AC.Commas) then Exit;
    Cm:= AC.Commas[AIdx];
    if (Cm.Depth > 0) or AClaimed.Contains(AIdx) or FLex.DirectiveIn(E.Start, Cm.Start) then Exit;
    P:= Cm.Stop;
    while (P <= Length(FText)) and CharInSet(FText[P], [' ', #9]) do Inc(P);
    if IsBlank(Copy(FText, E.Stop, Cm.Start - E.Stop)) then
      ASpans.Add(Span(E.Start, P))
    else
    begin
      ASpans.Add(Span(E.Start, E.Stop));
      ASpans.Add(Span(Cm.Start, P));
    end;
    AClaimed.Add(AIdx);
    Result:= True;
  end;

  function TryPrecede: Boolean;
  var
    Cm: TTok;
    P : Integer;
  begin
    Result:= False;
    if AIdx = 0 then Exit;
    Cm:= AC.Commas[AIdx - 1];
    if (Cm.Depth > 0) or AClaimed.Contains(AIdx - 1) or FLex.DirectiveIn(Cm.Start, E.Stop) then Exit;
    if IsBlank(Copy(FText, Cm.Stop, E.Start - Cm.Stop)) then
      ASpans.Add(Span(Cm.Start, E.Stop))
    else
    begin
      P:= E.Start;
      while (P > 1) and CharInSet(FText[P - 1], [' ', #9]) do Dec(P);
      if (P = 1) or (FText[P - 1] = LF) then P:= E.Start;  { keep a line's indent }
      ASpans.Add(Span(Cm.Start, Cm.Stop));
      ASpans.Add(Span(P, E.Stop));
    end;
    AClaimed.Add(AIdx - 1);
    Result:= True;
  end;

begin
  E:= AC.Entries[AIdx];
  Result:= if AIdx < ALastKept then TryFollow or TryPrecede else TryPrecede or TryFollow;
end;

{ Rebuilds the clause's lines with ASpans deleted and AInsText inserted at
  AInsAt (0 = none), then emits one delete + insert pair for those lines. A
  line whose every non-blank character was deleted is dropped whole. AWhole:
  the whole clause goes; when it owns its lines they are simply deleted. }
function TUnitText.EmitRegion(const AC: TUsesClause; ASpans: TList<TSpan>; AInsAt: Integer;
  const AInsText: string; AWhole: Boolean; AEdits: TList<TTextEdit>): Integer;
var
  FirstLine, LastLine, RegStart, RegStop, L, P, LS, LE, Kept: Integer;
  Mask   : TArray<Boolean>;
  Sp     : TSpan;
  Dropped: Boolean;
  SB     : TStringBuilder;
  E      : TTextEdit;
  AllGone: Boolean;
begin
  Result   := AEdits.Count;
  FirstLine:= LineOf(AC.Start);
  LastLine := LineOf(AC.Stop - 1);
  RegStart := FLineStarts[FirstLine - 1];
  RegStop  := LineStop(LastLine);
  E:= Default(TTextEdit);
  E.FilePath:= FFilePath;
  if AWhole and IsBlank(Copy(FText, RegStart, AC.Start - RegStart)) and IsBlank(Copy(FText, AC.Stop, RegStop - AC.Stop)) then
  begin
    E.Kind   := tekDeleteLines;
    E.Line   := FirstLine;
    E.EndLine:= LastLine;
    if LineIsBlank(FirstLine - 1) and LineIsBlank(LastLine + 1) then E.EndLine:= LastLine + 1;
    AEdits.Add(E);
    Exit(AEdits.Count - Result);
  end;
  SetLength(Mask, RegStop - RegStart + 1);
  for Sp in ASpans do
    for P:= Max(Sp.Start, RegStart) to Min(Sp.Stop, RegStop + 1) - 1 do Mask[P - RegStart]:= True;
  SB:= TStringBuilder.Create;
  try
    Kept:= 0;
    for L:= FirstLine to LastLine do
    begin
      LS:= FLineStarts[L - 1];
      LE:= LineStop(L);
      { drop a line emptied by the deletions, unless it merges into a neighbour }
      AllGone:= not IsBlank(Copy(FText, LS, LE - LS)) and not InRange(AInsAt, LS, LE);
      for P:= LS to LE - 1 do
        if (FText[P] > ' ') and not Mask[P - RegStart] then AllGone:= False;
      Dropped:= AllGone and ((L = FirstLine) or not Mask[LS - 1 - RegStart]) and
                ((L = LastLine) or not Mask[LE - RegStart]);
      if Dropped then Continue;
      for P:= LS to LE - 1 do
      begin
        if P = AInsAt then SB.Append(AInsText);
        if not Mask[P - RegStart] then SB.Append(FText[P]);
      end;
      if LE = AInsAt then SB.Append(AInsText);
      Inc(Kept);
      if (L < LastLine) and not Mask[LE - RegStart] then SB.Append(LF);
    end;
    if SB.ToString <> Copy(FText, RegStart, RegStop - RegStart) then
    begin
      E.Kind   := tekDeleteLines;
      E.Line   := FirstLine;
      E.EndLine:= LastLine;
      AEdits.Add(E);
      if Kept > 0 then
      begin
        E.Kind   := tekInsertLines;
        E.Line   := FirstLine - 1;
        E.EndLine:= 0;
        E.Text   := SB.ToString.Replace(LF, CRLF);
        AEdits.Add(E);
      end;
    end;
  finally
    SB.Free;
  end;
  Result:= AEdits.Count - Result;
end;

{ Marks the clause's entries the book removes and finds the last KEPT one
  (-1 when every entry goes). False -- refused -- when an entry to remove sits
  inside a conditional region: whether it is compiled in is not knowable here. }
function TUnitRulePlanner.MarkRemovals(const AC: TUsesClause; out ARemoved: TArray<Boolean>;
  out ALastKept: Integer): Boolean;
var
  I   : Integer;
  Rule: string;
begin
  SetLength(ARemoved, Length(AC.Entries));
  ALastKept:= -1;
  for I:= 0 to High(AC.Entries) do
  begin
    { C9 R12: an entry the reconciler KEEPS plans no edit, so it never refuses }
    ARemoved[I]:= RuleFor(AC.Entries[I].Name, Rule) and not IsKept(AC.Entries[I].Name);
    if ARemoved[I] and (AC.Entries[I].Depth > 0) then
      Exit(Refuse(Format('"%s" sits inside a conditional ({$IF...}) region of the %s uses clause',
        [AC.Entries[I].Name, AC.Section])));
    if not ARemoved[I] then ALastKept:= I;
  end;
  Result:= True;
end;

{ Records the clause's change rows. THE INVARIANT: a row never exists without
  an edit that realises it -- AEmitted = 0 with rows to report is a planner
  defect, so the unit is refused rather than reported with a phantom change. }
function TUnitRulePlanner.RecordChanges(const AC: TUsesClause; const ARemoved: TArray<Boolean>;
  AAdds: TList<TUsesChange>; AAddLine, AEmitted: Integer): Boolean;
var
  I   : Integer;
  Ch  : TUsesChange;
  A   : TUsesChange;
  Rule: string;
begin
  if AEmitted = 0 then
  begin
    { a planner defect, NOT a refusal: the message is Refuse's, the flag is not }
    Result  := Refuse(Format('internal: the %s uses change produced no edit', [AC.Section]));
    FRefused:= False;
    Exit;
  end;
  for I:= 0 to High(AC.Entries) do
  begin
    if not ARemoved[I] then Continue;
    RuleFor(AC.Entries[I].Name, Rule);
    Ch:= Default(TUsesChange);
    Ch.UnitName:= AC.Entries[I].Name;
    Ch.Section := AC.Section;
    Ch.Line    := FUnit.LineOf(AC.Entries[I].Start);
    Ch.Rule    := Rule;
    if Rule <> '' then
    begin
      Ch.Action  := 'remove';
      Ch.Source  := 'rule';
      Ch.NeededBy:= DanglingOf(Ch.UnitName);
      FChanges.Add(Ch);
    end
    else if FNeeds.Enabled then
    begin
      { C9 R10: the C13 move is reported -- a 'moved' row naming its
        destination; 1.26 kept it silent as the #convert surface }
      Ch.Action := 'moved';
      Ch.Section:= SECTION_INTF;
      Ch.Source := 'convert';
      for var RA: TUsesReconAdd in FNeeds.Adds do
        if RA.ToInterface and Same(RA.UnitName, Ch.UnitName) then
        begin
          Ch.Source  := 'reconcile';
          Ch.NeededBy:= RA.NeededBy;
        end;
      FChanges.Add(Ch);
    end;
  end;
  for Ch in AAdds do
    if ((Ch.Rule <> '') or (Ch.Source = 'reconcile')) and not FMoved.ContainsKey(Ch.UnitName) then
    begin
      A:= Ch;
      A.Line:= AAddLine;
      FChanges.Add(A);
    end;
  Result:= True;
end;

function TUnitRulePlanner.PlanClause(AIdx: Integer): Boolean;
var
  C       : TUsesClause;
  Adds    : TList<TUsesChange>;
  Names   : TList<string>;
  Spans   : TList<TSpan>;
  Claimed : TList<Integer>;
  I, LastKept, Anchor, AddLine: Integer;
  Removed   : TArray<Boolean>;
  AnyRemoved: Boolean;
  Emitted   : Integer;  { edits EmitRegion / the clause insert produced }
  Ch        : TUsesChange;
  E         : TTextEdit;
  Sp        : TSpan;
begin
  C   := FClauses[AIdx];
  Adds:= FAdds[AIdx];
  if not MarkRemovals(C, Removed, LastKept) then Exit(False);
  Result    := True;
  AnyRemoved:= False;
  for I:= 0 to High(Removed) do AnyRemoved:= AnyRemoved or Removed[I];
  if (Adds.Count = 0) and not AnyRemoved then Exit;  { this clause is untouched }

  Names  := TList<string>.Create;
  Spans  := TList<TSpan>.Create;
  Claimed:= TList<Integer>.Create;
  try
    for Ch in Adds do Names.Add(Ch.UnitName);
    AddLine:= C.KwLine;
    if not C.Present then
    begin
      { no clause: nothing to remove, so there are adds -- create the clause }
      E:= Default(TTextEdit);
      E.FilePath:= FUnitPas;
      E.Kind    := tekInsertLines;
      E.Line    := C.KwLine;
      E.Text    := CRLF + 'uses ' + String.Join(', ', Names.ToArray) + ';';
      FEdits.Add(E);
      Emitted:= 1;
    end
    else if LastKept < 0 then
    begin
      if FLex.DirectiveIn(C.Start, C.Stop) then
        Exit(Refuse(Format('the %s uses clause holds a compiler directive, so it cannot be rewritten whole', [C.Section])));
      if Adds.Count = 0 then
      begin
        { the whole 'uses ... ;' goes. When it owns its lines EmitRegion deletes
          them; when it shares a line (a trailing comment, 'implementation
          uses X;') this span removes it and the rest of the line stays. }
        Sp.Start:= C.Start;
        Sp.Stop := C.Stop;
        I:= C.Start;
        while (I > 1) and CharInSet(FText[I - 1], [' ', #9]) do Dec(I);
        if (I > 1) and (FText[I - 1] <> LF) then Sp.Start:= I;  { 'implementation uses X;' }
        Spans.Add(Sp);
        Emitted:= FUnit.EmitRegion(C, Spans, 0, '', True, FEdits);
      end
      else
      begin
        { every entry goes and the adds take their place }
        Sp.Start:= C.Entries[0].Start;
        Sp.Stop := C.Entries[High(C.Entries)].Stop;
        Spans.Add(Sp);
        AddLine:= FUnit.LineOf(Sp.Start);
        Emitted:= FUnit.EmitRegion(C, Spans, Sp.Start, String.Join(', ', Names.ToArray), False, FEdits);
      end;
    end
    else
    begin
      for I:= 0 to High(C.Entries) do
        if Removed[I] and not RemovalSpans(C, I, LastKept, Claimed, Spans) then
          Exit(Refuse(Format('removing "%s" from the %s uses clause would cross a conditional directive ({$IF...})',
            [C.Entries[I].Name, C.Section])));
      Anchor:= -1;
      for I:= 0 to High(C.Entries) do
        if not Removed[I] and (C.Entries[I].Depth = 0) then Anchor:= I;
      if (Adds.Count > 0) and (Anchor < 0) then
        Exit(Refuse(Format('the %s uses clause has no unconditional entry to add "%s" after', [C.Section, Names[0]])));
      if Adds.Count > 0 then
      begin
        AddLine:= FUnit.LineOf(C.Entries[Anchor].Start);
        Emitted:= FUnit.EmitRegion(C, Spans, C.Entries[Anchor].Stop, ', ' + String.Join(', ', Names.ToArray), False, FEdits);
      end
      else
        Emitted:= FUnit.EmitRegion(C, Spans, 0, '', False, FEdits);
    end;

    Result:= RecordChanges(C, Removed, Adds, AddLine, Emitted);
  finally
    Claimed.Free;
    Spans.Free;
    Names.Free;
  end;
end;

function TUnitRulePlanner.Run(const ARules: TConversionRuleSet; const AExtraAdds, AInterfaceAdds: TArray<string>): TUsesPlan;
begin
  Result:= Default(TUsesPlan);
  if ReadUnit then
  begin
    Normalise(ARules, AExtraAdds);
    PlanMoves(AInterfaceAdds);
    RequestAdds(ARules, AExtraAdds, AInterfaceAdds);
    if PlanClause(0) and PlanClause(1) then
    begin
      if FNeeds.Enabled then RecordKeeps;
      Result.Ok     := True;
      Result.Edits  := FEdits.ToArray;
      Result.Changes:= FChanges.ToArray;
      Exit;
    end;
  end;
  Result.Error  := FError;
  Result.Refused:= FRefused;
end;

function BookHasUnitRules(const ARules: TConversionRuleSet): Boolean;
var
  R: TConversionRule;
begin
  for R in ARules.Rules do
    if R.Kind in [rkUnuse, rkUse, rkUseSwap] then Exit(True);
  Result:= False;
end;

function TUnitRulePlanner.Entries(out AEntries: TArray<TUsesEntryInfo>): Boolean;
begin
  AEntries:= nil;
  if not ReadUnit then Exit(False);
  for var S: Integer:= 0 to 1 do
    for var E: TUsesEntry in FClauses[S].Entries do
    begin
      var Info: TUsesEntryInfo:= Default(TUsesEntryInfo);
      Info.Name       := E.Name;
      Info.Section    := FClauses[S].Section;
      Info.Line       := FUnit.LineOf(E.Start);
      Info.Conditional:= E.Depth > 0;
      AEntries:= AEntries + [Info];
    end;
  Result:= True;
end;

function TUnitRulePlanner.WatchList(const ARules: TConversionRuleSet; const AExtraAdds: TArray<string>): TArray<TWatchUnit>;
begin
  Result:= nil;
  Normalise(ARules, AExtraAdds);
  { book order: FRemoveRule is a dictionary, so walk the rules again }
  for var R: TConversionRule in ARules.Rules do
    if (R.Kind in [rkUnuse, rkUseSwap]) and FRemoveRule.ContainsKey(R.UnitName) then
    begin
      var W: TWatchUnit;
      W.UnitName:= R.UnitName;
      W.Rule    := FRemoveRule[R.UnitName];
      var Dup: Boolean:= False;
      for var X: TWatchUnit in Result do
        if SameText(X.UnitName, W.UnitName) then Dup:= True;
      if not Dup then Result:= Result + [W];
    end;
end;

function PlanUnitRules(const AUnitPas, AText: string; const ARules: TConversionRuleSet;
  const AExtraAdds: TArray<string>; const AInterfaceAdds: TArray<string>): TUsesPlan;
begin
  Result:= PlanUnitRules(AUnitPas, AText, ARules, AExtraAdds, AInterfaceAdds, Default(TUsesNeeds));
end;

function PlanUnitRules(const AUnitPas, AText: string; const ARules: TConversionRuleSet;
  const AExtraAdds, AInterfaceAdds: TArray<string>; const ANeeds: TUsesNeeds): TUsesPlan;
var
  Planner: TUnitRulePlanner;
begin
  Planner:= TUnitRulePlanner.Create(AUnitPas, AText, ANeeds);
  try
    Result:= Planner.Run(ARules, AExtraAdds, AInterfaceAdds);
  finally
    Planner.Free;
  end;
end;

function ReadUsesEntries(const AUnitPas, AText: string; out AEntries: TArray<TUsesEntryInfo>): Boolean;
var
  Planner: TUnitRulePlanner;
begin
  Planner:= TUnitRulePlanner.Create(AUnitPas, AText, Default(TUsesNeeds));
  try
    Result:= Planner.Entries(AEntries);
  finally
    Planner.Free;
  end;
end;

function ImplementationKeywordLine(const AText: string): Integer;
var
  Txt: TUnitText;
  Lex: TUsesLexer;
  T  : TTok;
begin
  Result:= 0;
  Txt:= TUnitText.Create('', AText);
  try
    Lex:= TUsesLexer.Create(Txt.Text);
    try
      { IsWord: an escaped identifier '&implementation' is not the keyword }
      repeat
        T:= Lex.Next;
      until (T.Kind = tkEof) or IsWord(T, SECTION_IMPL);
      if T.Kind <> tkEof then Result:= Txt.LineOf(T.Start);
    finally
      Lex.Free;
    end;
  finally
    Txt.Free;
  end;
end;

function UnitRuleWatchList(const ARules: TConversionRuleSet; const AExtraAdds: TArray<string>;
  const ASameUnit: TSameUnitFunc): TArray<TWatchUnit>;
var
  Planner: TUnitRulePlanner;
  Needs  : TUsesNeeds;
begin
  Needs:= Default(TUsesNeeds);
  Needs.Enabled := Assigned(ASameUnit);
  Needs.SameUnit:= ASameUnit;
  Planner:= TUnitRulePlanner.Create('', '', Needs);
  try
    Result:= Planner.WatchList(ARules, AExtraAdds);
  finally
    Planner.Free;
  end;
end;

end.
