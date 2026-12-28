unit DRagLint.Doc.ProjectTags;

{ Project tags on inbound doc facts -- the entry grammar `[A,B]entry` and the
  text-only operations `doc-forget` performs on it.

  WHAT A TAG IS. The set of projects whose index RENDERED an inbound entry the
  last time each of them wrote the block. Owner rulings 2026-09-16 (per-entry,
  merged set, name = the project DB's base name) and 2026-09-22/23 (lenient
  names, no header rewrite, a reaping command). It buys REAPING: a project
  removes only its OWN tag from an entry it no longer renders, and the entry
  goes when its set empties -- which the untagged union could never do,
  because "deleted in another project" and "invisible to this project" read
  the same. See docs\INBOX-document-apply-drops-facts-outside-the-db.md.

  WHO DECIDES WHAT. DRagLint.Doc.SharedFacts decides WHEN a block carries tags
  and what a run writes (ReconcileContent); this unit only knows how a tag is
  spelled, split and rewritten. Split out of SharedFacts on 2026-09-23 so the
  reconciliation unit stays one concern. }

interface

const
  { The inbound labels -- the only facts whose contents depend on WHICH project
    is looking. Everything else in the block is computed from the unit's own
    code and is identical under every index.

    'Used in units:' IS here, but it was EXCLUDED for several hours and the
    reason is worth keeping. Documenting YADF.Tokens under YADFOT rendered

        Used in units: dxXMLWriter, FireDAC.Comp.QBE, Spring.Data.ExpressionParser,
                       System.Bindings.Evaluator, System.JSON, XPTestedUnitParser, ...

    where the project itself renders four real units -- and none of those names
    exist in YADFOT's own index. They arrived through the facts builder's
    NAME-BASED extra-store fan-out, which `document --project` was feeding with
    every database in the manifest, library index included (CLI.OpenExtraStores;
    its 'Used in units:' bucket at Doc.Facts.pas:1947 has NO ambiguity gate at
    all, unlike the CalledFrom sibling at :1669). Forgiving those entries would
    have welded library noise permanently into every shared unit's source -- the
    accumulate-only cost, spent on entries that were never trustworthy.

    That was fixed at the source rather than worked around here: the fan-out is
    now explicit-`--db` only. With it gone, every entry on this line comes from
    the project's own index, so the label is as trustworthy as the other two and
    belongs in the feature. It is the reason YADF still drifted by 7 while it sat
    outside.

    ONE ASYMMETRY REMAINS, and it is why the 'Used in units:' entries are bare names: this
    label renders through JoinEsc, not JoinRefs, so it carries no ' ?' marker at
    all. IsUncertainEntry is therefore always False for it. That is now sound --
    the unverifiable producer is gone -- but if a future change re-introduces any
    unverified contributor to this list, this is the line that stops screening
    it. (Moved here from DRagLint.Doc.SharedFacts with the tag grammar,
    2026-09-23: `doc-forget` rewrites exactly these lines.)

    'Covered by:' JOINED ON 2026-09-24 (D28). It names the TESTS that reach a
    routine, which is the most project-dependent fact there is: a production
    closure holds no test unit, so only the test project's index can render it.
    It used to live outside this list, preserved WHOLE by SharedFacts'
    UNVOUCHABLE_LABELS carry-over -- which kept every line for ever, so a
    deleted test was never reaped and no line said which project wrote it. Its
    entries are bare qualified names with no `(file.pas)` part, optionally
    suffixed ` (unverified)`; SharedFacts keys them on the name without the
    suffix, and UnitVouchable resolves their unit through the dotted prefix. }
  /// <summary>The fact labels whose entries depend on which project is looking,
  /// and so carry project tags.</summary>
  /// <remarks>'Used in:' (wave 147, E-USE-EDGES-PHASE2): a property/field's resolved
  /// uses, entries 'Routine (file.pas) [r|w|rw]'; inbound like 'Used by:', which it replaces.</remarks>
  INBOUND_LABELS: array[0..4] of string = ('Called from:', 'Used by:', 'Used in units:', 'Covered by:', 'Used in:');
  /// <summary>Wave 149 LX: the fixed prefix of the accessor echo label (wave 148 UP)
  /// 'Used in (via property X):' -- a getter / setter's line per property it serves. The
  /// property name and VIA_PROPERTY_LABEL_END follow, so the label is VARIABLE and cannot sit
  /// in INBOUND_LABELS (every reader there matches a fixed string); FindInboundLabel matches it
  /// whole, and each property's line is its own inbound key.</summary>
  VIA_PROPERTY_LABEL_PREFIX = 'Used in (via property ';
  /// <summary>Wave 149 LX: what closes an accessor echo label after the property name.</summary>
  VIA_PROPERTY_LABEL_END    = '):';
  { Q21 (1.54.1): the DI fact. Tagged per project on a unit another project is
    seen in, like the inbound labels, but reconciled by DRagLint.Doc.SharedWiring:
    its entries (`IFoo (transient)`) name no unit, so the inbound rule "keep what
    names a unit this index does not hold" cannot judge them. }
  WIRING_LABEL = 'Registered as:';
  /// <summary>The text between a `Registered as:` entry and the units that register it
  /// (`IFoo (transient) in uA, uB`).</summary>
  WIRING_UNITS_MARK = ' in ';

type
  /// <summary>What one `doc-forget` pass does to the project tags on inbound
  /// fact entries.</summary>
  /// <remarks>
  /// Exactly one of the three operations is normally set. Project alone
  /// REMOVES that tag (the entry goes when its set empties); Project with
  /// RenameTo RENAMES it; Untagged drops every UNTAGGED entry in a block that
  /// already carries tags -- the legacy lines no project claims. Tag names
  /// match case-insensitively, the same leniency the writer uses.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.Support.pas) ?, [drag-lint]declaration (DRagLint.Doc.ProjectTags.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocForget (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.Support.DocForgetOptions (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.Doc.ProjectTags.ForgetEntry (DRagLint.Doc.ProjectTags.pas) ?, [drag-lint]DRagLint.Doc.ProjectTags.ForgetTags (DRagLint.Doc.ProjectTags.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.DocVerbs, DRagLint.CLI.Support, DRagLint.Doc.ProjectTags</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocForgetOptions = record
    /// <summary>The tag to remove, or the OLD name when RenameTo is set.</summary>
    Project : string;
    /// <summary>Non-empty: rename Project to this instead of removing it.</summary>
    RenameTo: string;
    /// <summary>Also drop untagged entries in blocks that carry any tag.</summary>
    Untagged: Boolean;
  end;

  /// <summary>Counts reported by one `doc-forget` pass over one text.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Doc.ProjectTags.pas) ?, DRagLint.CLI.DocVerbs.DoDocForget (DRagLint.CLI.DocVerbs.pas), DRagLint.Doc.ProjectTags.ForgetEntry (DRagLint.Doc.ProjectTags.pas) ?, DRagLint.Doc.ProjectTags.ForgetTags (DRagLint.Doc.ProjectTags.pas)</para>
  /// <para>Used in units: DRagLint.CLI.DocVerbs, DRagLint.Doc.ProjectTags</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocForgetStats = record
    /// <summary>Tags removed from an entry's set.</summary>
    TagsRemoved   : Integer;
    /// <summary>Tags renamed in place.</summary>
    TagsRenamed   : Integer;
    /// <summary>Entries deleted outright (their set emptied, or untagged and
    /// Untagged was set).</summary>
    EntriesDropped: Integer;
    /// <summary>Whole fact lines deleted because no entry survived.</summary>
    LinesDropped  : Integer;
  end;

/// <summary>Splits an inbound fact's content into entries, collapsing runs of
/// whitespace first.</summary>
/// <param name="AContent">The text after the label, e.g.
/// `[A,B]X.Y (X.pas), Z.W (Z.pas)`.</param>
/// <returns>The trimmed, non-empty entries, in order.</returns>
/// <remarks>
/// Entry text never contains a comma -- a qualified name cannot, and the
/// parenthesised location is a file name -- so a comma split is exact OUTSIDE a
/// tag set. A tag set is the one place a comma is not a separator: `[A,B]X.Y
/// (X.pas)` is ONE entry.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.ProjectTags.ParseFactLine (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.SharedFacts.BlockCarriesTags (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.BlockHoldsUnvouchable (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.KeepUsedInClassesText (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.ReconcileContent (DRagLint.Doc.SharedFacts.pas) (+6 more)</para>
/// <para>Calls: DRagLint.Doc.ProjectTags.SplitTopLevel</para>
/// <para>Returns: SplitTopLevel(AContent, TAG_OPEN, TAG_CLOSE)</para>
/// <seealso cref="DRagLint.Doc.ProjectTags.SplitTopLevel"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SplitEntries(const AContent: string): TArray<string>;

/// <summary>Splits the content of a `Registered as:` fact into entries.</summary>
/// <param name="AContent">The text after the label, XML-escaped or not, e.g.
/// `[A,B]IFoo (transient), IPair&lt;string, Integer&gt; (singleton)`.</param>
/// <returns>The trimmed, non-empty entries, in order, spelled as given.</returns>
/// <remarks>
/// Unlike SplitEntries a comma inside `&lt;...&gt;` or `(...)` is not a
/// separator: an entry is an interface TYPE, which may be a generic of several
/// arguments.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.ProjectTags.ParseFactLine (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.SharedWiring.FileNamesOtherProject (DRagLint.Doc.SharedWiring.pas), DRagLint.Doc.SharedWiring.ReconcileWiring (DRagLint.Doc.SharedWiring.pas), DRagLint.Doc.SharedWiring.WithPresentWiringSpelling (DRagLint.Doc.SharedWiring.pas)</para>
/// <para>Calls: DRagLint.Doc.ProjectTags.IsUnitName, DRagLint.Doc.ProjectTags.SplitTopLevel, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.Last, System.Generics.Collections.TList.SetItem, System.Generics.Collections.TList.ToArray, System.SysUtils.TStringHelper.Replace/2</para>
/// <para>Returns: Merged.ToArray</para>
/// <seealso cref="DRagLint.Doc.ProjectTags.IsUnitName"/>
/// <seealso cref="DRagLint.Doc.ProjectTags.SplitTopLevel"/>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.Last"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SplitWiringEntries(const AContent: string): TArray<string>;

/// <summary>Splits `[A,B]rest` into its tags and the bare entry.</summary>
/// <param name="AEntry">One entry.</param>
/// <param name="ATags">The tags in written order; nil for an untagged entry.</param>
/// <param name="ABare">The entry without its tag set, trimmed.</param>
/// <remarks>
/// An untagged entry -- every entry written before tags existed --
/// yields no tags and itself.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.ProjectTags.AnyTagged (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.ProjectTags.BareEntry (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.ProjectTags.ForgetEntry (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.ProjectTags.ListTags (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.SharedFacts.EntryNorm (DRagLint.Doc.SharedFacts.pas) (+6 more)</para>
/// <para>Calls: Copy, Pos, System.SysUtils.Trim, System.SysUtils.TStringHelper.Split/1</para>
/// <para>Mutates: ATags (out), ABare (out)</para>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure SplitTagged(const AEntry: string; out ATags: TArray<string>; out ABare: string);

/// <summary>AEntry without its tag set.</summary>
/// <param name="AEntry">One entry, tagged or not.</param>
/// <returns>The bare entry, trimmed.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.SharedFacts.CalleeVouchable (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.EntryKey (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.EntryQName (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.EntryUnitKey (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.KeepUsedInClassesText (DRagLint.Doc.SharedFacts.pas) (+4 more)</para>
/// <para>Calls: DRagLint.Doc.ProjectTags.SplitTagged</para>
/// <seealso cref="DRagLint.Doc.ProjectTags.SplitTagged"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BareEntry(const AEntry: string): string;

/// <summary>True when ATags holds AName, compared case-insensitively.</summary>
/// <param name="ATags">A tag set.</param>
/// <param name="AName">A project name.</param>
/// <returns>True on a case-insensitive match.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.ProjectTags.ForgetEntry (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.ProjectTags.FormatTagged (DRagLint.Doc.ProjectTags.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: False</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function HasTag(const ATags: TArray<string>; const AName: string): Boolean;

/// <summary>ATags without AName, compared case-insensitively.</summary>
/// <param name="ATags">A tag set.</param>
/// <param name="AName">The project name to drop; '' drops nothing.</param>
/// <returns>The remaining tags, in order.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.ProjectTags.ForgetEntry (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.SharedFacts.ReconcileContent (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.StripOwnTag (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.TSharedFacts.HoldsForeignInboundEntries (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedWiring.MergedEntries (DRagLint.Doc.SharedWiring.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function WithoutTag(const ATags: TArray<string>; const AName: string): TArray<string>;

/// <summary>The entry in its one canonical spelling.</summary>
/// <param name="ATags">The tag set, in any order, duplicates allowed.</param>
/// <param name="ABare">The bare entry.</param>
/// <returns>`[A,B]bare` -- tags de-duplicated case-insensitively (first
/// spelling wins), sorted, joined by a bare comma, no blank before the name;
/// ABare unchanged when there is no tag.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.ProjectTags.ForgetEntry (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.SharedFacts.EntryNorm (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.ReconcileContent (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.StripOwnTag (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedWiring.MergedEntries (DRagLint.Doc.SharedWiring.pas)</para>
/// <para>Calls: DRagLint.Doc.ProjectTags.HasTag, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.Sort/1, System.Generics.Collections.TList.ToArray, System.SysUtils.CompareText/2, System.SysUtils.TStringHelper.Join/2</para>
/// <para>Returns: TAG_OPEN + string.Join(',', L.ToArray) + TAG_CLOSE + ABare</para>
/// <seealso cref="DRagLint.Doc.ProjectTags.HasTag"/>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.Sort"/>
/// <seealso cref="System.Generics.Collections.TList.ToArray"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FormatTagged(const ATags: TArray<string>; const ABare: string): string;

/// <summary>True when any of AEntries carries a tag.</summary>
/// <param name="AEntries">Entries as SplitEntries returns them.</param>
/// <returns>True on the first tagged entry.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.ProjectTags.FenceCarriesTags (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.SharedFacts.BlockCarriesTags (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.ReconcileContent (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedWiring.FileNamesOtherProject (DRagLint.Doc.SharedWiring.pas), DRagLint.Doc.SharedWiring.ReconcileWiring (DRagLint.Doc.SharedWiring.pas)</para>
/// <para>Calls: DRagLint.Doc.ProjectTags.SplitTagged</para>
/// <para>Returns: False</para>
/// <seealso cref="DRagLint.Doc.ProjectTags.SplitTagged"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AnyTagged(const AEntries: TArray<string>): Boolean;

/// <summary>AContent with a trailing `(+N more)` window marker removed.</summary>
/// <param name="AContent">An inbound fact's content.</param>
/// <returns>The content without the marker, right-trimmed.</returns>
/// <remarks>
/// The marker is not an entry. Split in as one, `X (+3 more)` read as
/// naming a unit called `+3 more` that no index holds.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.ProjectTags.ParseFactLine (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.ProjectTags.TryWindowHiddenCount (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.SharedFacts.BlockHoldsUnvouchable (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.KeepUsedInClassesText (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.ReconcileContent (DRagLint.Doc.SharedFacts.pas) (+2 more)</para>
/// <para>Calls: Copy, System.StrUtils.EndsText, System.SysUtils.TrimRight, System.SysUtils.TStringHelper.LastIndexOf/1</para>
/// <seealso cref="System.StrUtils.EndsText"/>
/// <seealso cref="System.SysUtils.TrimRight"/>
/// <seealso cref="System.SysUtils.TStringHelper.LastIndexOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function WithoutMoreSuffix(const AContent: string): string;

/// <summary>The N of a trailing `(+N more)` window marker on AContent.</summary>
/// <param name="AContent">An inbound fact's content.</param>
/// <param name="ACount">N; 0 when AContent carries no marker.</param>
/// <returns>False when a marker is present but its N does not read as a
/// non-negative number.</returns>
/// <remarks>
/// An unreadable count is UNKNOWN, not zero: a caller that judges a loss
/// from the count must treat False as a possible loss.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.SharedFacts.UnmarkedRegenerationDropsUnvouchable (DRagLint.Doc.SharedFacts.pas)</para>
/// <para>Calls: Copy, DRagLint.Doc.ProjectTags.WithoutMoreSuffix, System.SysUtils.Trim, System.SysUtils.TrimRight, System.SysUtils.TryStrToInt</para>
/// <para>Mutates: ACount (out)</para>
/// <seealso cref="DRagLint.Doc.ProjectTags.WithoutMoreSuffix"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TrimRight"/>
/// <seealso cref="System.SysUtils.TryStrToInt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TryWindowHiddenCount(const AContent: string; out ACount: Integer): Boolean;

/// <summary>AText with the project tags on its inbound fact entries removed,
/// renamed, or its untagged entries dropped, inside managed fences only.</summary>
/// <param name="AText">A whole unit's text, any line endings; they are kept.</param>
/// <param name="AOptions">What to do.</param>
/// <param name="AStats">What was done.</param>
/// <returns>The rewritten text; AText unchanged when nothing matched.</returns>
/// <remarks>
/// An entry whose tag set empties is deleted, and a fact line with no entry
/// left is deleted whole. Lines outside a managed fence (the engine's BEGIN/END
/// marker pair) are never touched -- a label outside the fence is prose. A line
/// nothing changed on is kept byte for byte. Pure: no I/O.
/// v(1.20.5): works on LOGICAL fact lines -- a list the writer split over
/// several `///` lines is read whole (FoldFactLine), a changed one
/// is written back through WrapFactLine with its first line's line
/// ending on every line it emits, and "deleted whole" means every physical
/// line of it (LinesDropped still counts one).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DocVerbs.DoDocForget (DRagLint.CLI.DocVerbs.pas)</para>
/// <para>Calls: Default, DRagLint.Doc.ProjectTags.AddWrappedFact, DRagLint.Doc.ProjectTags.FenceCarriesTags, DRagLint.Doc.ProjectTags.ForgetEntry, DRagLint.Doc.ProjectTags.ParseFactLine, DRagLint.Doc.Regions.FoldFactLine, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Clear, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.StrUtils.EndsStr, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.Join/2, System.SysUtils.TStringHelper.Split/1</para>
/// <para>Returns: string.Join(#10, Kept.ToArray)</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 58 lines (full implementation)</para>
/// <para>Mutates: AStats (out)</para>
/// <seealso cref="DRagLint.Doc.ProjectTags.AddWrappedFact"/>
/// <seealso cref="DRagLint.Doc.ProjectTags.FenceCarriesTags"/>
/// <seealso cref="DRagLint.Doc.ProjectTags.ForgetEntry"/>
/// <seealso cref="DRagLint.Doc.ProjectTags.ParseFactLine"/>
/// <seealso cref="DRagLint.Doc.Regions.FoldFactLine"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ForgetTags(const AText: string; const AOptions: TDocForgetOptions;
  out AStats: TDocForgetStats): string;

/// <summary>One element per inbound entry, in every managed fence of AText that
/// carries at least one project tag: the entry's tag, or '' for an untagged
/// entry in such a block. An entry with two tags yields two.</summary>
/// <param name="AText">A whole unit's text.</param>
/// <returns>The tags, unaggregated; the caller counts them.</returns>
/// <remarks>
/// Exists so a mistyped or retired project name is discoverable
/// (`doc-forget --list-tags`) instead of silent: the writer is lenient about
/// names by design, because one project cannot know what others exist.
/// v(1.20.5): reads LOGICAL fact lines, so the entries on the continuation
/// lines of a wrapped list are listed too.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Support.DocForgetListTags (DRagLint.CLI.Support.pas)</para>
/// <para>Calls: DRagLint.Doc.ProjectTags.FenceCarriesTags, DRagLint.Doc.ProjectTags.ParseFactLine, DRagLint.Doc.ProjectTags.SplitTagged, DRagLint.Doc.Regions.FoldFactLine, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.AddRange/1, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.Split/1</para>
/// <para>Returns: L.ToArray</para>
/// <seealso cref="DRagLint.Doc.ProjectTags.FenceCarriesTags"/>
/// <seealso cref="DRagLint.Doc.ProjectTags.ParseFactLine"/>
/// <seealso cref="DRagLint.Doc.ProjectTags.SplitTagged"/>
/// <seealso cref="DRagLint.Doc.Regions.FoldFactLine"/>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ListTags(const AText: string): TArray<string>;

/// <summary>Wave 149 LX: the earliest INBOUND fact label in AText at or after AFrom -- one of
/// INBOUND_LABELS, or an accessor echo label 'Used in (via property X):' taken WHOLE (prefix,
/// property name, '):').</summary>
/// <param name="AText">The text searched.</param>
/// <param name="AFrom">1-based start position.</param>
/// <param name="ALabel">Receives the label exactly as it appears; '' when there is none.</param>
/// <returns>The 1-based position of the label; 0 when AText holds none at or after AFrom.</returns>
/// <remarks>
/// A via prefix not followed by a name (letters, digits, '_', '.') and '):' is not a
/// label and is passed over. 'Used in:' and the via prefix differ at their 9th character, so no
/// two labels start at one position.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.ProjectTags.FindTaggedLabel (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.SharedFacts.InboundLabelsInText (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.MergedFactLine (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.ParseBlock (DRagLint.Doc.SharedFacts.pas)</para>
/// <para>Calls: DRagLint.Doc.ProjectTags.ViaLabelAt, System.StrUtils.PosEx</para>
/// <para>Returns: 0; P; ViaAt</para>
/// <para>Mutates: ALabel (out)</para>
/// <seealso cref="DRagLint.Doc.ProjectTags.ViaLabelAt"/>
/// <seealso cref="System.StrUtils.PosEx"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindInboundLabel(const AText: string; AFrom: Integer; out ALabel: string): Integer;


/// <summary>Wave 149 LX: True for an accessor echo label 'Used in (via property X):'.</summary>
/// <param name="ALabel">A label as FindInboundLabel returns it.</param>
/// <returns>True when ALabel starts with VIA_PROPERTY_LABEL_PREFIX and ends with
/// VIA_PROPERTY_LABEL_END.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.SharedFacts.InboundKeys (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.InboundLabelsInText (DRagLint.Doc.SharedFacts.pas)</para>
/// <para>Calls: System.StrUtils.EndsStr, System.StrUtils.StartsStr</para>
/// <para>Returns: StartsStr(VIA_PROPERTY_LABEL_PREFIX, ALabel) and EndsStr(VIA_PROPERTY_LABEL_END, ALabel)</para>
/// <seealso cref="System.StrUtils.EndsStr"/>
/// <seealso cref="System.StrUtils.StartsStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsViaPropertyLabel(const ALabel: string): Boolean;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , System.Generics.Defaults
  , DRagLint.Doc.Regions // dl:unit DRagLint.Doc.Regions accepted -- AUTO_BEGIN/AUTO_END/AUTO_MARK are the managed-block fence TDocRegions writes and parses; every reader and writer of a block must share them (B-33 item 1)
  ;

const
  TAG_OPEN   = '[';
  TAG_CLOSE  = ']';
  MORE_OPEN  = ' (+';
  MORE_CLOSE = ' more)';
  PARA_CLOSE = '</para>';

{ Runs of blanks, tabs and line breaks become one blank; the ends are trimmed. }
function CollapseBlanks(const S: string): string;
var
  Sb  : TStringBuilder;
  C   : Char;
  Prev: Boolean;
begin
  Sb:= TStringBuilder.Create;
  try
    Prev:= False;
    for C in S do
      if CharInSet(C, [' ', #9, #13, #10]) then
      begin
        if not Prev then Sb.Append(' ');
        Prev:= True;
      end
      else
      begin
        Sb.Append(C);
        Prev:= False;
      end;
    Result:= Trim(Sb.ToString);
  finally
    Sb.Free;
  end;
end;

{ The comma-separated parts of AContent, blanks collapsed, not splitting between
  a character of AOpens and one of ACloses. }
function SplitTopLevel(const AContent, AOpens, ACloses: string): TArray<string>;
var
  L    : TList<string>;
  S    : string;
  I    : Integer;
  Start: Integer;
  Depth: Integer;

  procedure AddTok(const ATok: string);
  begin
    if Trim(ATok) <> '' then L.Add(Trim(ATok));
  end;

begin
  L:= TList<string>.Create;
  try
    S    := CollapseBlanks(AContent);
    Start:= 1;
    Depth:= 0;
    for I:= 1 to Length(S) do
      if AOpens.Contains(S[I]) then Inc(Depth)
      else if ACloses.Contains(S[I]) and (Depth > 0) then Dec(Depth)
      else if (S[I] = ',') and (Depth = 0) then
      begin
        AddTok(Copy(S, Start, I - Start));
        Start:= I + 1;
      end;
    AddTok(Copy(S, Start, MaxInt));
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function SplitEntries(const AContent: string): TArray<string>;
begin
  Result:= SplitTopLevel(AContent, TAG_OPEN, TAG_CLOSE);
end;


{ Is AWord one Delphi unit name (identifiers joined by dots, no blank, no bracket)? }
function IsUnitName(const AWord: string): Boolean;
begin
  Result:= AWord <> '';
  for var Ch: Char in AWord do
    if not (CharInSet(Ch, ['A'..'Z', 'a'..'z', '0'..'9', '_', '.'])) then Exit(False);
end;
function SplitWiringEntries(const AContent: string): TArray<string>;
const
  { One-character stand-ins for the entities while splitting, restored after, so
    an entry keeps the spelling it came with. }
  LT_STAND_IN = #1;
  GT_STAND_IN = #2;
var
  I   : Integer;
  Parts: TArray<string>;
  Merged: TList<string>;
begin
  Parts:= SplitTopLevel(AContent.Replace('&lt;', LT_STAND_IN).Replace('&gt;', GT_STAND_IN),
    TAG_OPEN + '(<' + LT_STAND_IN, TAG_CLOSE + ')>' + GT_STAND_IN);
  { N04: IFoo (transient) in uA, uB names the units that register one entry; its comma is
    not a separator. A bare word after an entry that already says  in  belongs to it. }
  Merged:= TList<string>.Create;
  try
    for I:= 0 to High(Parts) do
      if (Merged.Count > 0) and Merged.Last.Contains(WIRING_UNITS_MARK) and IsUnitName(Parts[I]) then
        Merged[Merged.Count - 1]:= Merged.Last + ', ' + Parts[I]
      else Merged.Add(Parts[I]);
    Result:= Merged.ToArray;
  finally
    Merged.Free;
  end;
  for I:= 0 to High(Result) do
    Result[I]:= Result[I].Replace(LT_STAND_IN, '&lt;').Replace(GT_STAND_IN, '&gt;');
end;

procedure SplitTagged(const AEntry: string; out ATags: TArray<string>; out ABare: string);
var
  S    : string;
  Close: Integer;
  T    : string;
begin
  ATags:= nil;
  S    := Trim(AEntry);
  ABare:= S;
  if (S = '') or (S[1] <> TAG_OPEN) then Exit;
  Close:= Pos(TAG_CLOSE, S);
  if Close = 0 then Exit;
  for T in Copy(S, 2, Close - 2).Split([',']) do
    if Trim(T) <> '' then ATags:= ATags + [Trim(T)];
  ABare:= Trim(Copy(S, Close + 1, MaxInt));
end;

function BareEntry(const AEntry: string): string;
var
  Tags: TArray<string>;
begin
  SplitTagged(AEntry, Tags, Result);
end;

function HasTag(const ATags: TArray<string>; const AName: string): Boolean;
var
  T: string;
begin
  Result:= False;
  for T in ATags do
    if SameText(T, AName) then Exit(True);
end;

function WithoutTag(const ATags: TArray<string>; const AName: string): TArray<string>;
var
  T: string;
begin
  Result:= nil;
  for T in ATags do
    if not SameText(T, AName) then Result:= Result + [T];
end;

function FormatTagged(const ATags: TArray<string>; const ABare: string): string;
var
  L: TList<string>;
  T: string;
begin
  L:= TList<string>.Create;
  try
    for T in ATags do
      if not HasTag(L.ToArray, T) then L.Add(T);
    if L.Count = 0 then Exit(ABare);
    L.Sort(TComparer<string>.Construct(
      function(const X, Y: string): Integer
      begin
        Result:= CompareText(X, Y);
      end));
    Result:= TAG_OPEN + string.Join(',', L.ToArray) + TAG_CLOSE + ABare;
  finally
    L.Free;
  end;
end;

function AnyTagged(const AEntries: TArray<string>): Boolean;
var
  E   : string;
  Tags: TArray<string>;
  Bare: string;
begin
  Result:= False;
  for E in AEntries do
  begin
    SplitTagged(E, Tags, Bare);
    if Length(Tags) > 0 then Exit(True);
  end;
end;

function WithoutMoreSuffix(const AContent: string): string;
var
  P: Integer;
begin
  Result:= TrimRight(AContent);
  if not EndsText(MORE_CLOSE, Result) then Exit;
  P:= Result.LastIndexOf(MORE_OPEN) + 1;
  if P > 0 then Result:= TrimRight(Copy(Result, 1, P - 1));
end;

function TryWindowHiddenCount(const AContent: string; out ACount: Integer): Boolean;
var
  Marker: string;
begin
  ACount:= 0;
  Marker:= Trim(Copy(TrimRight(AContent), Length(WithoutMoreSuffix(AContent)) + 1, MaxInt));
  if Marker = '' then Exit(True);
  { Marker is exactly '(+N more)' here -- WithoutMoreSuffix only cuts a tail
    opening with MORE_OPEN and closing with MORE_CLOSE -- so N starts where
    MORE_OPEN's leading blank would end. }
  Result:= TryStrToInt(Copy(Marker, Length(MORE_OPEN),
    Length(Marker) - Length(MORE_OPEN) - Length(MORE_CLOSE) + 1), ACount) and (ACount >= 0);
end;

{ The first well-formed 'Used in (via property X):' at or after AFrom; ALabel is all of it. }
function ViaLabelAt(const AText: string; AFrom: Integer; out ALabel: string): Integer;
begin
  ALabel:= '';
  Result:= PosEx(VIA_PROPERTY_LABEL_PREFIX, AText, AFrom);
  while Result > 0 do
  begin
    var NameAt: Integer:= Result + Length(VIA_PROPERTY_LABEL_PREFIX);
    var N: Integer:= NameAt;
    while (N <= Length(AText)) and CharInSet(AText[N], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) do Inc(N);
    if (N > NameAt) and (Copy(AText, N, Length(VIA_PROPERTY_LABEL_END)) = VIA_PROPERTY_LABEL_END) then
    begin
      ALabel:= Copy(AText, Result, N + Length(VIA_PROPERTY_LABEL_END) - Result);
      Exit;
    end;
    Result:= PosEx(VIA_PROPERTY_LABEL_PREFIX, AText, Result + 1);
  end;
end;

function FindInboundLabel(const AText: string; AFrom: Integer; out ALabel: string): Integer;
begin
  Result:= 0;
  ALabel:= '';
  for var Lab: string in INBOUND_LABELS do
  begin
    var P: Integer:= PosEx(Lab, AText, AFrom);
    if (P > 0) and ((Result = 0) or (P < Result)) then
    begin
      Result:= P;
      ALabel:= Lab;
    end;
  end;
  var ViaLab: string;
  var ViaAt: Integer:= ViaLabelAt(AText, AFrom, ViaLab);
  if (ViaAt > 0) and ((Result = 0) or (ViaAt < Result)) then
  begin
    Result:= ViaAt;
    ALabel:= ViaLab;
  end;
end;

/// <summary>The first label whose entries can carry project tags at or after
/// AFrom: an inbound label or `Registered as:`.</summary>
/// <param name="AText">Text to search.</param>
/// <param name="AFrom">1-based start position.</param>
/// <param name="ALabel">The whole label found, or empty.</param>
/// <returns>Its 1-based position, or 0 when there is none.</returns>
function FindTaggedLabel(const AText: string; AFrom: Integer; out ALabel: string): Integer;
var
  WiringAt: Integer;
begin
  Result  := FindInboundLabel(AText, AFrom, ALabel);
  WiringAt:= PosEx(WIRING_LABEL, AText, AFrom);
  if (WiringAt > 0) and ((Result = 0) or (WiringAt < Result)) then
  begin
    Result:= WiringAt;
    ALabel:= WIRING_LABEL;
  end;
end;

function IsViaPropertyLabel(const ALabel: string): Boolean;
begin
  Result:= StartsStr(VIA_PROPERTY_LABEL_PREFIX, ALabel) and EndsStr(VIA_PROPERTY_LABEL_END, ALabel);
end;

{ Takes one source line apart if it is a fact line that can carry tags (an inbound
  one, or since 1.54.1 `Registered as:`): AHead is everything
  up to and including the label, AEntries its entries, and the three tails --
  a `(+N more)` marker, a closing </para>, a CR -- are held aside so a rewrite
  puts them back exactly. False for any other line. }
function ParseFactLine(const ALine: string; out AHead: string; out AEntries: TArray<string>;
  out AMore, ATail, ACR: string): Boolean;
var
  Lab : string;
  P   : Integer;
  Rest: string;
  Bare: string;
begin
  Result  := False;
  AHead   := '';
  AEntries:= nil;
  AMore   := '';
  ATail   := '';
  ACR     := '';
  { 149 LX: FindInboundLabel, so an accessor echo line ('Used in (via property X):') is one too. }
  P:= FindTaggedLabel(ALine, 1, Lab);
  if P > 0 then
  begin
    AHead:= Copy(ALine, 1, P + Length(Lab) - 1);
    Rest := Copy(ALine, P + Length(Lab), MaxInt);
    if EndsStr(#13, Rest) then
    begin
      ACR := #13;
      Rest:= Copy(Rest, 1, Length(Rest) - 1);
    end;
    Rest:= TrimRight(Rest);
    if EndsText(PARA_CLOSE, Rest) then
    begin
      ATail:= PARA_CLOSE;
      Rest := TrimRight(Copy(Rest, 1, Length(Rest) - Length(PARA_CLOSE)));
    end;
    Bare:= WithoutMoreSuffix(Rest);
    if Bare <> Rest then AMore:= Copy(Rest, Length(Bare) + 1, MaxInt);
    AEntries:= if Lab = WIRING_LABEL then SplitWiringEntries(Bare) else SplitEntries(Bare);
    Exit(True);
  end;
end;

{ Does the fence opening after line AFrom carry any tagged inbound entry?
  v(1.20.5): reads LOGICAL fact lines (FoldFactLine), so a tag on
  the continuation line of a wrapped list counts. }
function FenceCarriesTags(const ALines: TArray<string>; AFrom: Integer): Boolean;
var
  I, Last: Integer;
  Head   : string;
  Entries: TArray<string>;
  More, Tail, CR: string;
begin
  Result:= False;
  I:= AFrom;
  while I <= High(ALines) do
  begin
    if ALines[I].Contains(AUTO_END) then Exit;
    if ParseFactLine(FoldFactLine(ALines, I, Last), Head, Entries, More, Tail, CR)
       and AnyTagged(Entries) then Exit(True);
    I:= Last + 1;
  end;
end;

{ v(1.20.5): appends ALogical to AKept as the physical lines
  WrapFactLine makes of it, each ending in ACR -- the line ending of
  the fact's original first line, so a CRLF file gets no bare-LF line. }
procedure AddWrappedFact(const AKept: TList<string>; const ALogical, ACR: string);
var
  Prefix: string;
  S     : string;
begin
  Prefix:= FactLinePrefix(ALogical);
  for S in WrapFactLine(Prefix, Copy(ALogical, Length(Prefix) + 1, MaxInt)) do
    AKept.Add(S + ACR);
end;

{ One entry under AOptions: appended to AKeep unless it is dropped, with AStats
  counting what happened. True when the entry changed or went. }
function ForgetEntry(const AEntry: string; const AOptions: TDocForgetOptions; ABlockTagged: Boolean;
  const AKeep: TList<string>; var AStats: TDocForgetStats): Boolean;
var
  Tags: TArray<string>;
  Bare: string;
begin
  Result:= False;
  SplitTagged(AEntry, Tags, Bare);
  if Length(Tags) = 0 then
  begin
    Result:= AOptions.Untagged and ABlockTagged;
    if Result then Inc(AStats.EntriesDropped) else AKeep.Add(AEntry);
    Exit;
  end;
  if (AOptions.Project = '') or not HasTag(Tags, AOptions.Project) then
  begin
    AKeep.Add(AEntry);
    Exit;
  end;
  Tags:= WithoutTag(Tags, AOptions.Project);
  if AOptions.RenameTo <> '' then
  begin
    Inc(AStats.TagsRenamed);
    AKeep.Add(FormatTagged(Tags + [AOptions.RenameTo], Bare));
  end
  else
  begin
    Inc(AStats.TagsRemoved);
    if Length(Tags) = 0 then Inc(AStats.EntriesDropped)
    else AKeep.Add(FormatTagged(Tags, Bare));
  end;
  Result:= True;
end;

function ForgetTags(const AText: string; const AOptions: TDocForgetOptions;
  out AStats: TDocForgetStats): string;
var
  Lines  : TArray<string>;
  Kept   : TList<string>;
  Keep   : TList<string>;
  I, K   : Integer;
  Last   : Integer;   { the last physical line of the logical line at I }
  InFence: Boolean;
  Tagged : Boolean;
  Head, More, Tail, CR: string;
  Entries: TArray<string>;
  E      : string;
  Changed: Boolean;
begin
  AStats := Default(TDocForgetStats);
  Lines  := AText.Split([#10]);   { each element keeps its own #13 }
  Kept   := TList<string>.Create;
  Keep   := TList<string>.Create;
  try
    InFence:= False;
    Tagged := False;
    I      := 0;
    { v(1.20.5): walks LOGICAL fact lines -- a wrapped list is folded, rewritten
      as one, and re-wrapped; an unchanged one keeps all its physical lines. }
    while I <= High(Lines) do
    begin
      Last:= I;
      if Lines[I].Contains(AUTO_BEGIN) then
      begin
        InFence:= True;
        Tagged := FenceCarriesTags(Lines, I + 1);
      end
      else if Lines[I].Contains(AUTO_END) then InFence:= False
      else if InFence and ParseFactLine(FoldFactLine(Lines, I, Last), Head, Entries, More, Tail, CR) then
      begin
        Keep.Clear;
        Changed:= False;
        for E in Entries do
          if ForgetEntry(E, AOptions, Tagged, Keep, AStats) then Changed:= True;
        if Changed then
        begin
          { an emptied list drops its whole physical range, counted once }
          if Keep.Count = 0 then Inc(AStats.LinesDropped)
          else AddWrappedFact(Kept, Head + ' ' + string.Join(', ', Keep.ToArray) + More + Tail,
                 if EndsStr(#13, Lines[I]) then #13 else '');
          I:= Last + 1;
          Continue;
        end;
      end;
      for K:= I to Last do Kept.Add(Lines[K]);
      I:= Last + 1;
    end;
    Result:= string.Join(#10, Kept.ToArray);
  finally
    Keep.Free;
    Kept.Free;
  end;
end;

function ListTags(const AText: string): TArray<string>;
var
  Lines  : TArray<string>;
  I, Last: Integer;
  InFence: Boolean;
  Tagged : Boolean;
  Head, More, Tail, CR: string;
  Entries: TArray<string>;
  E, Bare: string;
  Tags   : TArray<string>;
  L      : TList<string>;
begin
  Lines  := AText.Split([#10]);
  InFence:= False;
  Tagged := False;
  L      := TList<string>.Create;
  try
    I:= 0;
    { v(1.20.5): LOGICAL fact lines, so the tags on a wrapped list's
      continuation lines are listed too. }
    while I <= High(Lines) do
    begin
      Last:= I;
      if Lines[I].Contains(AUTO_BEGIN) then
      begin
        InFence:= True;
        Tagged := FenceCarriesTags(Lines, I + 1);
      end
      else if Lines[I].Contains(AUTO_END) then InFence:= False
      else if InFence and Tagged and ParseFactLine(FoldFactLine(Lines, I, Last), Head, Entries, More, Tail, CR) then
        for E in Entries do
        begin
          SplitTagged(E, Tags, Bare);
          if Length(Tags) = 0 then L.Add('') else L.AddRange(Tags);
        end;
      I:= Last + 1;
    end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

end.
