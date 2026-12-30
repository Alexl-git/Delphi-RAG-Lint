unit DRagLint.V167.RCF3;

{ Wave v167 (1.67) lane RC-F3 -- the CODED declaration-section rules of PLAN-RULES-167 section P1.3 (the fourth rule,
  legacy-initialization-section, is rules\legacy-initialization-section.scm). All three read ONE unit's parse tree: no
  index, no library, no extractor fact. All ship OFF. Fixers: DRagLint.Fix.V167.RCF3.

  The lint walk parses PREPROCESSED text (directives and dead branches blanked to spaces), so the tree carries no pp node.
  Every "nothing sits between" test therefore reads the ON-DISK bytes (TParsedFile.RawSrc, offsets identical): a comment,
  a directive or a dead conditional branch between two nodes makes the gap non-blank, and the rules stay silent there.

  consecutive-declaration-section (F3.1, structure, hint): two ADJACENT named siblings of the same section kind with the
    same opening keyword(s) -- declVars / declConsts / declTypes at unit level (interface, implementation) and in a routine's
    local list, declSection pairs inside one class / record. var vs threadvar, const vs resourcestring, private vs strict
    private never pair. Class-level var / class var sections are not scanned. Finding on the SECOND section's keyword(s).
  empty-declaration-section (F3.2, structure, hint): (a) a visibility section with no member, followed directly by the next
    section or the class's end (a comment after the keyword -- the IDE template's Private declarations comment -- keeps
    it silent); (b) a unit whose interface and implementation hold nothing but their keyword, an optional INTERFACE uses
    clause and comments, with no initialization / finalization / legacy block and no directive anywhere -> finding on the
    unit header (an implementation uses clause marks an aggregator unit that links others for their initialization);
    (c) a class-level `var` / `class var` with no field. Empty interfaces, records and classes are not reported.
  uses-not-alphabetical (F3.4, structure, hint, OFF -- a style policy): per uses clause of a UNIT (never a program /
    library / package), units in one GROUP compared case-insensitively (CompareText, blanks removed); the first unit of a
    group that sorts below its predecessor gets the finding. A group (1.70.1 USESALPHA) is a run of entries separated by a
    bare comma -- a comment, a directive, a dead branch or a BLANK LINE ends it -- whose names share one namespace root
    (the text before the first dot; undotted names share the empty root): RTL / VCL / third-party / own groups are never
    compared with each other. A group is not reported when the index shows the order matters: two units it would swap
    both make one name visible (the last unit wins a clash) or both declare a helper for one type (only the last helper
    is active). Intent gate (threshold, default 80): a unit is reported only when at least that % of its adjacent
    same-group pairs is already in order -- the unit keeps its uses sorted and one slipped; 0 = the strict policy.

  Called by DRagLint.V151.Dispatch (the ONE provider mechanism; INT adds the RuleCatalog row and HelpText) and by the fixer
  unit DRagLint.Fix.V167.RCF3 (SectionPairs, KeywordText, BlankGap, UnitNode, LegacyBlock, UsesKey). }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Interfaces
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a declaration section that directly follows one of the same kind and keyword.</summary>
  RULE_CONSECUTIVE_SECTION = 'consecutive-declaration-section';
  /// <summary>Rule id: an empty visibility section, an empty class-level var section, or an empty unit.</summary>
  RULE_EMPTY_SECTION = 'empty-declaration-section';
  /// <summary>Rule id: a unit's uses clause whose units are not in alphabetical order.</summary>
  RULE_USES_NOT_ALPHA = 'uses-not-alphabetical';
  /// <summary>Rule id of the .scm rule rules\legacy-initialization-section (its fixer lives in DRagLint.Fix.V167.RCF3).</summary>
  RULE_LEGACY_INIT = 'legacy-initialization-section';

type
  /// <summary>Two adjacent declaration sections of the same kind and keyword(s).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V167.RCF3.pas) ?, DRagLint.Fix.V167.RCF3.FixConsecutiveSection (DRagLint.Fix.V167.RCF3.pas), DRagLint.V167.RCF3.TRcf3Checks.ConsecutiveSections (DRagLint.V167.RCF3.pas) ?, DRagLint.V167.RCF3.TRcf3Checks.SectionPairs (DRagLint.V167.RCF3.pas) ?, DRagLint.V167.RCF3.TRcf3Checks.SectionPairs.Walk (DRagLint.V167.RCF3.pas) ?</para>
  /// <para>Used in units: DRagLint.Fix.V167.RCF3, DRagLint.V167.RCF3</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcf3SectionPair = record
    /// <summary>The section that stays.</summary>
    First: TTSNode;
    /// <summary>The section whose keyword(s) the finding (and the fix) names.</summary>
    Second: TTSNode;
  end;

  /// <summary>The RC-F3 coded checks over one unit, plus the tree facts the RC-F3 fixers re-derive.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index. ARaw is the on-disk text (TParsedFile.RawSrc, or Src
  /// when the walk did not preprocess); ASrc is the text the tree was parsed from. Both share byte offsets.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Fix.V167.RCF3.ClassMergeSafe (DRagLint.Fix.V167.RCF3.pas), DRagLint.Fix.V167.RCF3.FixConsecutiveSection (DRagLint.Fix.V167.RCF3.pas), DRagLint.Fix.V167.RCF3.FixLegacyInitialization (DRagLint.Fix.V167.RCF3.pas), DRagLint.Fix.V167.RCF3.FixUsesNotAlphabetical (DRagLint.Fix.V167.RCF3.pas), DRagLint.Fix.V167.RCF3.SameGroup (DRagLint.Fix.V167.RCF3.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.Fix.V167.RCF3, DRagLint.V167.RCF3</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcf3Checks = class
  public
    /// <summary>True when ARaw[AFrom, ATo) holds only blanks (space, tab, CR, LF).</summary>
    /// <param name="ARaw">On-disk bytes.</param>
    /// <param name="AFrom">First byte offset of the gap.</param>
    /// <param name="ATo">Byte offset just after the gap.</param>
    /// <returns>True for an empty gap; False when a comment, a directive or any token sits in it.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Fix.V167.RCF3.FixLegacyInitialization (DRagLint.Fix.V167.RCF3.pas), DRagLint.V167.RCF3.TRcf3Checks.EmptySections.Empty (DRagLint.V167.RCF3.pas), DRagLint.V167.RCF3.TRcf3Checks.SectionPairs.Walk (DRagLint.V167.RCF3.pas)</para>
    /// <para>Calls: DRagLint.V167.RCF3.IsBlankByte, Integer, UInt32</para>
    /// <para>Returns: True</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCF3.IsBlankByte"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.ConsecutiveSections"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.EmptySections"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.KeywordText"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.LegacyBlock"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function BlankGap(const ARaw: TBytes; AFrom, ATo: UInt32): Boolean; static;
    /// <summary>The opening keyword(s) of a section node, lower-cased and joined by one blank.</summary>
    /// <param name="ASrc">The parsed text.</param>
    /// <param name="ASection">A declVars / declConsts / declTypes / declSection node.</param>
    /// <returns>E.g. 'var', 'threadvar', 'resourcestring', 'strict private', 'class var'; '' when it has none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Fix.V167.RCF3.FixConsecutiveSection (DRagLint.Fix.V167.RCF3.pas), DRagLint.V167.RCF3.EndsNestedSection (DRagLint.V167.RCF3.pas), DRagLint.V167.RCF3.TRcf3Checks.ConsecutiveSections (DRagLint.V167.RCF3.pas), DRagLint.V167.RCF3.TRcf3Checks.EmptySections.Walk (DRagLint.V167.RCF3.pas), DRagLint.V167.RCF3.TRcf3Checks.SectionPairs.Walk (DRagLint.V167.RCF3.pas)</para>
    /// <para>Calls: DRagLint.V151.CMP.Support.CmpText, DRagLint.V167.RCF3.IsKeyword, System.SysUtils.LowerCase/1, System.SysUtils.Trim, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpText"/>
    /// <seealso cref="DRagLint.V167.RCF3.IsKeyword"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function KeywordText(const ASrc: TBytes; const ASection: TTSNode): string; static;
    /// <summary>Every pair of adjacent sections consecutive-declaration-section reports, in source order.</summary>
    /// <param name="ASrc">The parsed text.</param>
    /// <param name="ARaw">On-disk bytes (gap test).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>The pairs; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Fix.V167.RCF3.FixConsecutiveSection (DRagLint.Fix.V167.RCF3.pas), DRagLint.V167.RCF3.TRcf3Checks.ConsecutiveSections (DRagLint.V167.RCF3.pas)</para>
    /// <para>Calls: BlankGap, DRagLint.V167.RCF3.TRcf3Checks.SectionPairs.Walk, EndsNestedSection, KeywordText, PairKind, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: LOut.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.SectionPairs.Walk"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.BlankGap"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.ConsecutiveSections"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function SectionPairs(const ASrc, ARaw: TBytes; const ARoot: TTSNode): TArray<TRcf3SectionPair>; static;
    /// <summary>The `unit` node under the root.</summary>
    /// <param name="ARoot">Root node of the parse tree.</param>
    /// <returns>The unit node; a null node for a program, library or package.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Fix.V167.RCF3.FixUsesNotAlphabetical (DRagLint.Fix.V167.RCF3.pas), DRagLint.V167.RCF3.TRcf3Checks.EmptySections (DRagLint.V167.RCF3.pas), DRagLint.V167.RCF3.TRcf3Checks.LegacyBlock (DRagLint.V167.RCF3.pas), DRagLint.V167.RCF3.TRcf3Checks.UsesNotAlphabetical (DRagLint.V167.RCF3.pas)</para>
    /// <para>Calls: Default, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Returns: Default(TTSNode)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.BlankGap"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function UnitNode(const ARoot: TTSNode): TTSNode; static;
    /// <summary>The legacy `begin .. end.` block of a unit (a block that is a direct child of `unit`).</summary>
    /// <param name="ARoot">Root node of the parse tree.</param>
    /// <returns>The block; a null node when the unit has none or the file is not a unit.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Fix.V167.RCF3.FixLegacyInitialization (DRagLint.Fix.V167.RCF3.pas)</para>
    /// <para>Calls: Default, DRagLint.V167.RCF3.TRcf3Checks.UnitNode, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Returns: Default(TTSNode)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.UnitNode"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function LegacyBlock(const ARoot: TTSNode): TTSNode; static;
    /// <summary>The sort key of one uses entry: its module name with blanks removed.</summary>
    /// <param name="ASrc">The parsed text.</param>
    /// <param name="AUsesUnit">A declUsesUnit node.</param>
    /// <returns>The key; compare keys with CompareText.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCF3.TRcf3Checks.UsesNotAlphabetical (DRagLint.V167.RCF3.pas), DRagLint.V167.RCF3.TRcf3Checks.UsesNotAlphabetical.Report (DRagLint.V167.RCF3.pas)</para>
    /// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.Replace/4, DRagLint.V151.CMP.Support.CmpText</para>
    /// <para>Returns: TRegEx.Replace(CmpText(ASrc, AUsesUnit), '\s+', '')</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Replace"/>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpText"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.BlankGap"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.ConsecutiveSections"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.EmptySections"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function UsesKey(const ASrc: TBytes; const AUsesUnit: TTSNode): string; static;
    /// <summary>The namespace root of a uses key: the text before its first dot, lower-cased.</summary>
    /// <param name="AKey">A uses key (UsesKey) or a unit name.</param>
    /// <returns>'system' for System.SysUtils, 'vcl' for VCL.Forms; '' for an undotted name.</returns>
    /// <remarks>
    /// Two uses entries with different roots belong to different groups (RTL / VCL / third-party / own)
    /// and are never compared by uses-not-alphabetical nor reordered by its fixer.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Fix.V167.RCF3.SameGroup (DRagLint.Fix.V167.RCF3.pas), DRagLint.V167.RCF3.TRcf3Checks.UsesNotAlphabetical (DRagLint.V167.RCF3.pas)</para>
    /// <para>Calls: Copy, Pos, System.SysUtils.LowerCase/1</para>
    /// <para>Returns: if P = 0 then ''</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.BlankGap"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.ConsecutiveSections"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.EmptySections"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.KeywordText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function UsesRoot(const AKey: string): string; static;
    /// <summary>The members of a section: its named children after the opening keyword(s), comments left out.</summary>
    /// <param name="ASection">A declVars / declConsts / declTypes / declSection node.</param>
    /// <returns>The member nodes in source order; empty for an empty section.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Fix.V167.RCF3.ClassMergeSafe (DRagLint.Fix.V167.RCF3.pas), DRagLint.Fix.V167.RCF3.TypeMergeSafe (DRagLint.Fix.V167.RCF3.pas), DRagLint.V167.RCF3.EndsNestedSection (DRagLint.V167.RCF3.pas), DRagLint.V167.RCF3.TRcf3Checks.EmptySections.Empty (DRagLint.V167.RCF3.pas)</para>
    /// <para>Calls: DRagLint.V167.RCF3.IsKeyword, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCF3.IsKeyword"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.BlankGap"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Members(const ASection: TTSNode): TArray<TTSNode>; static;
    /// <summary>F3.1: consecutive sections of the same kind and keyword(s).</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The parsed text.</param>
    /// <param name="ARaw">On-disk bytes.</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One finding per second section, on its keyword(s), in source order; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCF3.TV167RCF3Rules.CheckFile (DRagLint.V167.RCF3.pas)</para>
    /// <para>Calls: DRagLint.V151.CMP.Support.CmpFinding, DRagLint.V167.RCF3.LastKeyword, DRagLint.V167.RCF3.TRcf3Checks.KeywordText, DRagLint.V167.RCF3.TRcf3Checks.SectionPairs, System.SysUtils.Format/2</para>
    /// <para>Returns: nil</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpFinding"/>
    /// <seealso cref="DRagLint.V167.RCF3.LastKeyword"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.KeywordText"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.SectionPairs"/>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ConsecutiveSections(const AFile: string; const ASrc, ARaw: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
    /// <summary>F3.2: empty visibility sections, empty class-level var sections and an empty unit.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The parsed text.</param>
    /// <param name="ARaw">On-disk bytes.</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>Findings on the empty section's keyword(s) or on the unit header; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCF3.TV167RCF3Rules.CheckFile (DRagLint.V167.RCF3.pas)</para>
    /// <para>Calls: BlankGap, DRagLint.V151.CMP.Support.CmpFinding, DRagLint.V167.RCF3.TRcf3Checks.EmptySections.Walk, DRagLint.V167.RCF3.TRcf3Checks.UnitNode, DRagLint.V167.RCF3.UnitIsEmpty, Empty, Format, HasCommentChild, KeywordText, LastKeyword (+10 more)</para>
    /// <para>Returns: LOut.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpFinding"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.EmptySections.Walk"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.UnitNode"/>
    /// <seealso cref="DRagLint.V167.RCF3.UnitIsEmpty"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function EmptySections(const AFile: string; const ASrc, ARaw: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
    /// <summary>F3.4: the first out-of-order unit of each group of a unit's uses clauses.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The parsed text.</param>
    /// <param name="ARaw">On-disk bytes.</param>
    /// <param name="ARoot">Root node of the parse tree.</param>
    /// <param name="AStores">Indexes that may declare the used units (project, library); nil entries are skipped.
    /// Nil (a loose file) or a unit no store knows proves no clash, and the group is reported.</param>
    /// <param name="AMinSortedPercent">The intent gate: the unit is reported only when at least this percentage of its
    /// adjacent same-group pairs is already in order (the unit evidently keeps its uses sorted and one slipped).
    /// 0 reports every unsorted group (the strict policy).</param>
    /// <returns>Findings on uses entries; nil for a program / library / package, when every group is sorted, when the
    /// unit misses the intent gate, or when every unsorted group holds an order-dependent pair.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCF3.TV167RCF3Rules.CheckFile (DRagLint.V167.RCF3.pas)</para>
    /// <para>Calls: CmpFinding, DRagLint.V151.CMP.Support.CmpCollect, DRagLint.V167.RCF3.CommaGap, DRagLint.V167.RCF3.TRcf3Checks.UnitNode, DRagLint.V167.RCF3.TRcf3Checks.UsesKey, DRagLint.V167.RCF3.TRcf3Checks.UsesNotAlphabetical.Flush, DRagLint.V167.RCF3.TRcf3Checks.UsesNotAlphabetical.Report, DRagLint.V167.RCF3.TRcf3Checks.UsesRoot, ExportsOf, Format (+18 more)</para>
    /// <para>Returns: nil; LFindings.ToArray</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 109 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpCollect"/>
    /// <seealso cref="DRagLint.V167.RCF3.CommaGap"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.UnitNode"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.UsesKey"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.UsesNotAlphabetical.Flush"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function UsesNotAlphabetical(const AFile: string; const ASrc, ARaw: TBytes; const ARoot: TTSNode;
      const AStores: TArray<ISymbolStore> = nil; AMinSortedPercent: Integer = 0): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v167 lane RC-F3; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV167RCF3Rules = class
  public
    /// <summary>Declares the three coded rule ids (structure / hint, default OFF).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: Default, DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add, System.SysUtils.IntToStr/1</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.SysUtils.IntToStr"/>
    /// <seealso cref="DRagLint.V167.RCF3.TV167RCF3Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCF3.TV167RCF3Rules.CheckFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: the rules this run enabled, from the parse tree.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when no RC-F3 rule is enabled or the file does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.Lint.Config.TLintConfig.ThresholdFor, DRagLint.V167.RCF3.TRcf3Checks.ConsecutiveSections, DRagLint.V167.RCF3.TRcf3Checks.EmptySections, DRagLint.V167.RCF3.TRcf3Checks.UsesNotAlphabetical, DRagLint.V167.RCF3.TV167RCF3Rules.CheckFile.Enabled, SameText, TreeSitter.TTSTree.RootNode</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 22 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ThresholdFor"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.ConsecutiveSections"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.EmptySections"/>
    /// <seealso cref="DRagLint.V167.RCF3.TRcf3Checks.UsesNotAlphabetical"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling form file; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCF3.TV167RCF3Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCF3.TV167RCF3Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCF3.TV167RCF3Rules.CheckProject"/>
    /// <seealso cref="DRagLint.V167.RCF3.TV167RCF3Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCF3.TV167RCF3Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCF3.TV167RCF3Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCF3.TV167RCF3Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCF3.TV167RCF3Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; the lane has none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCF3.TV167RCF3Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCF3.TV167RCF3Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCF3.TV167RCF3Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCF3.TV167RCF3Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.RuleCatalog
  , DRagLint.V151.CMP.Support
  ;

const
  SEV_HINT = 'hint';
  CATEGORY = 'structure';
  { uses-not-alphabetical intent gate (threshold): a unit is reported when >= this % of its pairs are in order }
  DEFAULT_USES_SORTED_PERCENT = 80;
  PERCENT = 100;
  N_UNIT = 'unit';
  N_INTERFACE = 'interface';
  N_IMPLEMENTATION = 'implementation';
  N_ROUTINE = 'defProc';
  N_CLASS = 'declClass';
  N_SECTION = 'declSection';
  N_VARS = 'declVars';
  N_CONSTS = 'declConsts';
  N_TYPES = 'declTypes';
  N_USES = 'declUses';
  N_USES_UNIT = 'declUsesUnit';
  N_MODULE_NAME = 'moduleName';
  N_BLOCK = 'block';
  N_COMMENT = 'comment';
  N_KW_UNIT = 'kUnit';
  N_KW_USES = 'kUses';
  KEYWORD_PREFIX = 'k';
  RX_VISIBILITY = '^(strict )?(private|protected|public|published)$';
  RX_EMPTY_VARS = '^(class )?var$';
  BYTE_TAB = 9;
  BYTE_LF = 10;
  BYTE_CR = 13;
  BYTE_SPACE = 32;
  BYTE_COMMA = 44;
  BYTE_DOLLAR = 36;
  BYTE_BRACE = 123;
  BYTE_PAREN = 40;
  BYTE_STAR = 42;

{ A named keyword token node: kVar, kPrivate, kStrict, ... (named, `k` + an upper-case letter). }
function IsKeyword(const N: TTSNode): Boolean;
begin
  var T: string:= N.NodeType;
  Result:= N.IsNamed and (Length(T) > 1) and (T[1] = KEYWORD_PREFIX) and CharInSet(T[2], ['A'..'Z']);
end;

class function TRcf3Checks.Members(const ASection: TTSNode): TArray<TTSNode>;
begin
  Result:= nil;
  var LPastKeywords: Boolean:= False;
  for var I: Integer:= 0 to ASection.NamedChildCount - 1 do
  begin
    var C: TTSNode:= ASection.NamedChild(I);
    if not LPastKeywords and IsKeyword(C) then Continue;
    LPastKeywords:= True;
    if C.NodeType <> N_COMMENT then Result:= Result + [C];
  end;
end;

{ The last opening keyword node of ASection (the finding's end); ASection itself when it has none. }
function LastKeyword(const ASection: TTSNode): TTSNode;
begin
  Result:= ASection;
  for var I: Integer:= 0 to ASection.NamedChildCount - 1 do
  begin
    var C: TTSNode:= ASection.NamedChild(I);
    if not IsKeyword(C) then Break;
    Result:= C;
  end;
end;

{ Whatever follows N: its next named sibling, else its parent's, climbing; a null node when nothing does. }
function NextNode(const N: TTSNode): TTSNode;
begin
  var LCur: TTSNode:= N;
  while not LCur.IsNull do
  begin
    Result:= LCur.NextNamedSibling;
    if not Result.IsNull then Exit;
    LCur:= LCur.Parent;
  end;
  Result:= Default(TTSNode);
end;

{ True when N has a comment child (a comment written after the keyword, inside the section node). }
function HasCommentChild(const N: TTSNode): Boolean;
begin
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if N.NamedChild(I).NodeType = N_COMMENT then Exit(True);
  Result:= False;
end;

{ True when ARaw holds a compiler directive opener (brace-dollar or paren-star-dollar) anywhere. }
function HasDirective(const ARaw: TBytes): Boolean;
begin
  for var I: Integer:= 0 to Length(ARaw) - 2 do
  begin
    if (ARaw[I] = BYTE_BRACE) and (ARaw[I + 1] = BYTE_DOLLAR) then Exit(True);
    if (I < Length(ARaw) - 2) and (ARaw[I] = BYTE_PAREN) and (ARaw[I + 1] = BYTE_STAR) and (ARaw[I + 2] = BYTE_DOLLAR) then Exit(True);
  end;
  Result:= False;
end;

{ A blank byte: space, tab, CR or LF. }
function IsBlankByte(B: Byte): Boolean;
begin
  Result:= B in [BYTE_TAB, BYTE_LF, BYTE_CR, BYTE_SPACE];
end;

{ True when ARaw[AFrom, ATo) is blanks around exactly one comma, with no blank line: two uses entries of one run. A
  blank line (two line feeds) separates groups the way a comment does (1.70.1 USESALPHA). }
function CommaGap(const ARaw: TBytes; AFrom, ATo: UInt32): Boolean;
begin
  var LCommas: Integer:= 0;
  var LFeeds: Integer:= 0;
  if (ATo <= AFrom) or (ATo > UInt32(Length(ARaw))) then Exit(False);
  for var I: Integer:= Integer(AFrom) to Integer(ATo) - 1 do
    if ARaw[I] = BYTE_COMMA then Inc(LCommas)
    else if ARaw[I] = BYTE_LF then Inc(LFeeds)
    else if not IsBlankByte(ARaw[I]) then Exit(False);
  Result:= (LCommas = 1) and (LFeeds < 2);
end;

class function TRcf3Checks.BlankGap(const ARaw: TBytes; AFrom, ATo: UInt32): Boolean;
begin
  if ATo > UInt32(Length(ARaw)) then Exit(False);
  for var I: Integer:= Integer(AFrom) to Integer(ATo) - 1 do
    if not IsBlankByte(ARaw[I]) then Exit(False);
  Result:= True;
end;

class function TRcf3Checks.KeywordText(const ASrc: TBytes; const ASection: TTSNode): string;
begin
  Result:= '';
  for var I: Integer:= 0 to ASection.NamedChildCount - 1 do
  begin
    var C: TTSNode:= ASection.NamedChild(I);
    if not IsKeyword(C) then Break;
    Result:= Result + (if Result = '' then '' else ' ') + LowerCase(Trim(CmpText(ASrc, C)));
  end;
end;

{ 1.70 SMALLROWS: True when ASecond's visibility keyword is what ENDS a nested section that closes AFirst --
  a nested `type`, `const` or `class var` section -- and ASecond does not open a nested section of its own.
  Deleting that keyword would move ASecond's fields into the nested section (a type or const section does
  not compile with fields; a class var section turns them into class fields), so the pair is not a merge.
  Measured on the DL index before the fix: 10 of 12 consecutive-declaration-section findings were this shape. }
function EndsNestedSection(const ASrc: TBytes; const AFirst, ASecond: TTSNode): Boolean;
const
  CLASS_KEYWORD = 'class';
begin
  var LFirst: TArray<TTSNode>:= TRcf3Checks.Members(AFirst);
  if Length(LFirst) = 0 then Exit(False);
  var LLast: TTSNode:= LFirst[High(LFirst)];
  var LType: string:= LLast.NodeType;
  Result:= (LType = N_TYPES) or (LType = N_CONSTS) or
           ((LType = N_VARS) and TRcf3Checks.KeywordText(ASrc, LLast).StartsWith(CLASS_KEYWORD));
  if not Result then Exit;
  var LSecond: TArray<TTSNode>:= TRcf3Checks.Members(ASecond);
  if Length(LSecond) > 0 then
  begin
    var LNext: string:= LSecond[0].NodeType;
    Result:= not ((LNext = N_TYPES) or (LNext = N_CONSTS) or (LNext = N_VARS));
  end;
end;

class function TRcf3Checks.SectionPairs(const ASrc, ARaw: TBytes; const ARoot: TTSNode): TArray<TRcf3SectionPair>;
var
  LOut: TList<TRcf3SectionPair>;

  function PairKind(const AParent, AChild: string): Boolean;
  begin
    Result:= if AParent = N_CLASS then AChild = N_SECTION else (AChild = N_VARS) or (AChild = N_CONSTS) or (AChild = N_TYPES);
  end;

  procedure Walk(const N: TTSNode);
  begin
    var LType: string:= N.NodeType;
    if (LType = N_INTERFACE) or (LType = N_IMPLEMENTATION) or (LType = N_ROUTINE) or (LType = N_CLASS) then
      for var I: Integer:= 1 to N.NamedChildCount - 1 do
      begin
        var A: TTSNode:= N.NamedChild(I - 1);
        var B: TTSNode:= N.NamedChild(I);
        if (A.NodeType <> B.NodeType) or not PairKind(LType, B.NodeType) then Continue;
        var LKey: string:= KeywordText(ASrc, B);
        if (LKey = '') or (LKey <> KeywordText(ASrc, A)) or not BlankGap(ARaw, A.EndByte, B.StartByte) then Continue;
        if (LType = N_CLASS) and EndsNestedSection(ASrc, A, B) then Continue;
        var P: TRcf3SectionPair;
        P.First:= A;
        P.Second:= B;
        LOut.Add(P);
      end;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;

begin
  LOut:= TList<TRcf3SectionPair>.Create;
  try
    Walk(ARoot);
    Result:= LOut.ToArray;
  finally
    LOut.Free;
  end;
end;

class function TRcf3Checks.UnitNode(const ARoot: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  if ARoot.IsNull then Exit;
  if ARoot.NodeType = N_UNIT then Exit(ARoot);
  for var I: Integer:= 0 to ARoot.NamedChildCount - 1 do
    if ARoot.NamedChild(I).NodeType = N_UNIT then Exit(ARoot.NamedChild(I));
end;

class function TRcf3Checks.LegacyBlock(const ARoot: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LUnit: TTSNode:= UnitNode(ARoot);
  if LUnit.IsNull then Exit;
  for var I: Integer:= 0 to LUnit.NamedChildCount - 1 do
    if LUnit.NamedChild(I).NodeType = N_BLOCK then Exit(LUnit.NamedChild(I));
end;

class function TRcf3Checks.UsesKey(const ASrc: TBytes; const AUsesUnit: TTSNode): string;
begin
  Result:= TRegEx.Replace(CmpText(ASrc, AUsesUnit), '\s+', '');
end;

class function TRcf3Checks.UsesRoot(const AKey: string): string;
begin
  var P: Integer:= Pos('.', AKey);
  Result:= if P = 0 then '' else LowerCase(Copy(AKey, 1, P - 1));
end;

{ What unit AUnit makes visible to a user, lower-cased: the names of its top-level interface declarations, plus one
  'helper for <target>' key per helper type (only the LAST helper of a type in scope is active). Read from the first
  store that indexes the unit; AKnown is False when none does. }
function UnitExports(const AStores: TArray<ISymbolStore>; const AUnit: string; out AKnown: Boolean): TArray<string>;
begin
  Result:= nil;
  AKnown:= False;
  for var LStore: ISymbolStore in AStores do
  begin
    if LStore = nil then Continue;
    for var U: TSymbol in LStore.FindSymbolsByExactName(AUnit) do
    begin
      if (U.Kind <> skUnit) or not SameText(U.Name, AUnit) then Continue;
      AKnown:= True;
      for var S: TSymbol in LStore.FindSymbolsByFile(LStore.GetFilePath(U.FileId)) do
      begin
        if (S.ParentId <> U.Id) or not SameText(S.Section, N_INTERFACE) then Continue;
        Result:= Result + [LowerCase(S.Name)];
        if S.IsHelper then Result:= Result + ['helper for ' + LowerCase(HelpedTypeText(S.Heritage))];
      end;
      Exit;
    end;
  end;
end;

class function TRcf3Checks.ConsecutiveSections(const AFile: string; const ASrc, ARaw: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
begin
  Result:= nil;
  for var P: TRcf3SectionPair in SectionPairs(ASrc, ARaw, ARoot) do
  begin
    var LKey: string:= KeywordText(ASrc, P.Second);
    Result:= Result + [CmpFinding(AFile, RULE_CONSECUTIVE_SECTION, SEV_HINT,
      Format('A second "%s" section right after another one: merge them (delete this "%s")', [LKey, LKey]),
      P.Second, LastKeyword(P.Second))];
  end;
end;

{ (b): the unit declares nothing and runs nothing; any directive anywhere keeps it silent (a dead branch or an include),
  and so does an implementation uses clause (an aggregator unit). }
function UnitIsEmpty(const ARaw: TBytes; const AUnit: TTSNode): Boolean;
begin
  Result:= False;
  if HasDirective(ARaw) then Exit;
  for var I: Integer:= 0 to AUnit.NamedChildCount - 1 do
  begin
    var C: TTSNode:= AUnit.NamedChild(I);
    var T: string:= C.NodeType;
    if (T = N_INTERFACE) or (T = N_IMPLEMENTATION) then
    begin
      for var J: Integer:= 0 to C.NamedChildCount - 1 do
      begin
        var D: TTSNode:= C.NamedChild(J);
        { an implementation uses clause in a unit that declares nothing exists to link those units (their
          initialization registers something: the aggregator idiom) -> not empty }
        if (D.NodeType = N_USES) and (T = N_IMPLEMENTATION) then Exit;
        if not (IsKeyword(D) or (D.NodeType = N_USES) or (D.NodeType = N_COMMENT)) then Exit;
      end;
    end
    else if not (IsKeyword(C) or (T = N_MODULE_NAME) or (T = N_COMMENT)) then Exit;
  end;
  Result:= True;
end;

class function TRcf3Checks.EmptySections(const AFile: string; const ASrc, ARaw: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
var
  LOut: TList<TLintFinding>;

  { the section / var node has no member and nothing (no comment, no directive) sits between it and what follows }
  function Empty(const N: TTSNode): Boolean;
  begin
    Result:= False;
    if (Length(Members(N)) > 0) or HasCommentChild(N) then Exit;
    var LNext: TTSNode:= NextNode(N);
    if LNext.IsNull or (LNext.NodeType = N_COMMENT) then Exit;
    Result:= BlankGap(ARaw, N.EndByte, LNext.StartByte);
  end;

  procedure Walk(const N: TTSNode);
  begin
    var LType: string:= N.NodeType;
    var LParent: string:= if N.Parent.IsNull then '' else N.Parent.NodeType;
    if (LType = N_SECTION) and (LParent = N_CLASS) and Empty(N)
      and TRegEx.IsMatch(KeywordText(ASrc, N), RX_VISIBILITY) then
      LOut.Add(CmpFinding(AFile, RULE_EMPTY_SECTION, SEV_HINT,
        Format('The "%s" section is empty: delete it', [KeywordText(ASrc, N)]), N, LastKeyword(N)))
    else if (LType = N_VARS) and ((LParent = N_CLASS) or (LParent = N_SECTION)) and Empty(N)
      and TRegEx.IsMatch(KeywordText(ASrc, N), RX_EMPTY_VARS) then
      LOut.Add(CmpFinding(AFile, RULE_EMPTY_SECTION, SEV_HINT,
        Format('The "%s" section declares no field: delete it', [KeywordText(ASrc, N)]), N, LastKeyword(N)));
    for var I: Integer:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;

begin
  LOut:= TList<TLintFinding>.Create;
  try
    var LUnit: TTSNode:= UnitNode(ARoot);
    if (not LUnit.IsNull) and UnitIsEmpty(ARaw, LUnit) then
    begin
      var LHead: TTSNode:= LUnit;
      for var I: Integer:= 0 to LUnit.NamedChildCount - 1 do
        if LUnit.NamedChild(I).NodeType = N_MODULE_NAME then LHead:= LUnit.NamedChild(I);
      var LFrom: TTSNode:= LUnit.Child(0);
      if LFrom.NodeType <> N_KW_UNIT then LFrom:= LHead;
      LOut.Add(CmpFinding(AFile, RULE_EMPTY_SECTION, SEV_HINT,
        'The unit declares nothing and has no initialization: delete it and its uses entries', LFrom, LHead));
    end;
    Walk(ARoot);
    Result:= LOut.ToArray;
  finally
    LOut.Free;
  end;
end;

class function TRcf3Checks.UsesNotAlphabetical(const AFile: string; const ASrc, ARaw: TBytes; const ARoot: TTSNode;
  const AStores: TArray<ISymbolStore>; AMinSortedPercent: Integer): TArray<TLintFinding>;
var
  LGroup: TList<TTSNode>;
  LGroups: TList<TArray<TTSNode>>;
  LExports: TDictionary<string, TArray<string>>;
  LFindings: TList<TLintFinding>;

  { the exports of one used unit, cached per file; nil when no store knows the unit }
  function ExportsOf(const AUnit: string): TArray<string>;
  begin
    var LKey: string:= LowerCase(AUnit);
    if LExports.TryGetValue(LKey, Result) then Exit;
    var LKnown: Boolean;
    Result:= UnitExports(AStores, AUnit, LKnown);
    LExports.Add(LKey, Result);
  end;

  { True when swapping the two units can change what an identifier binds to }
  function OrderMatters(const AEarlier, ALater: string): Boolean;
  begin
    Result:= False;
    var LA: TArray<string>:= ExportsOf(AEarlier);
    var LB: TArray<string>:= ExportsOf(ALater);
    if (LA = nil) or (LB = nil) then Exit;
    var LSet: THashSet<string>:= THashSet<string>.Create;
    try
      for var S: string in LA do LSet.Add(S);
      for var S: string in LB do
        if LSet.Contains(S) then Exit(True);
    finally
      LSet.Free;
    end;
  end;

  { ends the current group }
  procedure Flush;
  begin
    if LGroup.Count > 1 then LGroups.Add(LGroup.ToArray);
    LGroup.Clear;
  end;

  { reports the group's first unit that sorts below its predecessor, unless sorting it would swap an order-dependent
    pair (an inverted pair the index shows to clash) }
  procedure Report(const AGroup: TArray<TTSNode>);
  begin
    var LFirst: Integer:= -1;
    for var I: Integer:= 1 to High(AGroup) do
      if (LFirst < 0) and (CompareText(UsesKey(ASrc, AGroup[I]), UsesKey(ASrc, AGroup[I - 1])) < 0) then LFirst:= I;
    if LFirst < 0 then Exit;
    if AStores <> nil then
      for var I: Integer:= 0 to High(AGroup) - 1 do
        for var J: Integer:= I + 1 to High(AGroup) do
          if (CompareText(UsesKey(ASrc, AGroup[J]), UsesKey(ASrc, AGroup[I])) < 0)
            and OrderMatters(UsesKey(ASrc, AGroup[I]), UsesKey(ASrc, AGroup[J])) then Exit;
    LFindings.Add(CmpFinding(AFile, RULE_USES_NOT_ALPHA, SEV_HINT,
      Format('%s should come before %s: the uses clause is not in alphabetical order',
        [UsesKey(ASrc, AGroup[LFirst]), UsesKey(ASrc, AGroup[LFirst - 1])]), AGroup[LFirst], AGroup[LFirst]));
  end;

begin
  Result:= nil;
  var LUnit: TTSNode:= UnitNode(ARoot);
  if LUnit.IsNull then Exit;
  var LClauses: TList<TTSNode>:= TList<TTSNode>.Create;
  LGroup:= TList<TTSNode>.Create;
  LGroups:= TList<TArray<TTSNode>>.Create;
  LExports:= TDictionary<string, TArray<string>>.Create;
  LFindings:= TList<TLintFinding>.Create;
  try
    CmpCollect(LUnit, N_USES, LClauses);
    for var LClause: TTSNode in LClauses do
    begin
      for var I: Integer:= 0 to LClause.NamedChildCount - 1 do
      begin
        var C: TTSNode:= LClause.NamedChild(I);
        if C.NodeType = N_USES_UNIT then
        begin
          if LGroup.Count > 0 then
          begin
            var LPrev: TTSNode:= LGroup.Last;
            if not CommaGap(ARaw, LPrev.EndByte, C.StartByte)
              or (UsesRoot(UsesKey(ASrc, C)) <> UsesRoot(UsesKey(ASrc, LPrev))) then Flush;
          end;
          LGroup.Add(C);
        end
        else if C.NodeType <> N_KW_USES then Flush;
      end;
      Flush;
    end;
    { the intent gate: the unit's adjacent same-group pairs must already be at least AMinSortedPercent in order }
    var LPairs: Integer:= 0;
    var LInOrder: Integer:= 0;
    for var G: TArray<TTSNode> in LGroups do
      for var I: Integer:= 1 to High(G) do
      begin
        Inc(LPairs);
        if CompareText(UsesKey(ASrc, G[I]), UsesKey(ASrc, G[I - 1])) >= 0 then Inc(LInOrder);
      end;
    if (LPairs = 0) or (LInOrder * PERCENT < AMinSortedPercent * LPairs) then Exit;
    for var G: TArray<TTSNode> in LGroups do Report(G);
    Result:= LFindings.ToArray;
  finally
    LFindings.Free;
    LExports.Free;
    LGroups.Free;
    LGroup.Free;
    LClauses.Free;
  end;
end;

class procedure TV167RCF3Rules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_CONSECUTIVE_SECTION, CATEGORY, SEV_HINT, 'A var / const / type section, or a visibility section of ' +
    'a class, directly after one of the same kind and keyword (var vs threadvar, const vs resourcestring and private vs ' +
    'strict private never pair; a comment or a directive between keeps them apart). Merge them', False)); { OFF since 2.12, profile style }
  ADecls.Add(V151Rule(RULE_EMPTY_SECTION, CATEGORY, SEV_HINT, 'An empty visibility section (no comment after it), an ' +
    'empty class-level var / class var section, or a unit that declares nothing and has no initialization. Delete it', False)); { OFF since 2.13 }
  var P: TRuleParam:= Default(TRuleParam);
  P.Name      := 'threshold';
  P.ParamType := 'int';
  P.DefaultVal:= IntToStr(DEFAULT_USES_SORTED_PERCENT);
  ADecls.Add(V151Rule(RULE_USES_NOT_ALPHA, CATEGORY, SEV_HINT, 'A unit''s uses clause not in alphabetical order inside ' +
    'one group (a comment, a directive or a blank line starts a new group, and so does a change of namespace root: ' +
    'Winapi / System / Vcl / own units are never compared; programs, libraries and packages are not checked; silent ' +
    'when the index shows two units it would swap declare one name or a helper for one type). Reported only in a unit ' +
    'whose same-group pairs are already at least threshold % in order (a slip in a sorted unit); threshold 0 reports ' +
    'every unsorted group. Style policy, OFF by default; the fix is risky (the last unit wins a name clash, and the ' +
    'order is the initialization order) and manual-only', False, [P]));
end;

class function TV167RCF3Rules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  var LCons: Boolean:= Enabled(RULE_CONSECUTIVE_SECTION);
  var LEmpty: Boolean:= Enabled(RULE_EMPTY_SECTION);
  var LUses: Boolean:= Enabled(RULE_USES_NOT_ALPHA);
  if not (LCons or LEmpty or LUses) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LRaw: TBytes:= if LParsed.RawSrc <> nil then LParsed.RawSrc else LParsed.Src;
  var LRoot: TTSNode:= LParsed.Tree.RootNode;
  if LCons then Result:= Result + TRcf3Checks.ConsecutiveSections(ACtx.Path, LParsed.Src, LRaw, LRoot);
  if LEmpty then Result:= Result + TRcf3Checks.EmptySections(ACtx.Path, LParsed.Src, LRaw, LRoot);
  if LUses then
    Result:= Result + TRcf3Checks.UsesNotAlphabetical(ACtx.Path, LParsed.Src, LRaw, LRoot, [ACtx.Store, ACtx.LibStore],
      ACtx.Cfg.ThresholdFor(RULE_USES_NOT_ALPHA, DEFAULT_USES_SORTED_PERCENT));
end;

class function TV167RCF3Rules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@ae56 -- REVIEWED 2026-12-05 v167 RC-F3: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV167RCF3Rules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@ca79 -- REVIEWED 2026-12-05 v167 RC-F3: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV167RCF3Rules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@ea7f -- REVIEWED 2026-12-05 v167 RC-F3: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
