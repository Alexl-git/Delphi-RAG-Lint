unit DRagLint.Convert.DfmReemit;  // dl:ok unit-too-large@5756 -- REVIEWED 2026-11-22 SLZ-S07: unit-too-large measured 2873 lines (limit 2000), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)

{
  Track 3 (component conversion), Batch 2a-i -- the PURE DFM component re-emit
  engine. Given one F component's DFM `object` block text, a validated 1:1
  conversion rule set, and the F/T property trees, it parses the F block into an
  in-memory object model, remaps each scalar/event/sub-object/collection leaf to
  its T path (creating intermediate sub-objects for moved-depth), and
  re-serializes a well-formed T `object` block plus a structured report.

  PURE: no file I/O, no store, no CLI, no IDE, no LLM. Fully headless-testable.
  Reuses Batch 1's TConversionRuleSet (DRagLint.Convert.Rules) and TPropTree
  (DRagLint.Convert.PropTree). The only new DSL surface is #ignore (rkIgnore),
  added to DRagLint.Convert.Rules.

  Scope: 1:1 #link + #default + #ignore + #remove only. NO split/merge, NO
  expression interpreter, NO cross-type binary conversion (a binary/complex value
  is copied VERBATIM only when F and T leaf types resolve to the same type, else
  WARN). Those are deferred past 2a.
}

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DRagLint.Convert.Rules,
  DRagLint.Convert.CastLib,
  DRagLint.Convert.PropTree,
  DRagLint.Convert.PropCache;

type
  /// <summary>The kind of one leaf or sub-node of a parsed DFM object: a scalar
  /// property, an event binding, a nested sub-object, a collection (item list),
  /// or a binary/data blob.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.ClassifyValue (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.PlaceAtPath (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.WalkNodeInto (DRagLint.Convert.DfmReemit.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmNodeKind = (dnkScalar, dnkEvent, dnkSubObject, dnkCollection, dnkBinary);

  /// <summary>One node of the in-memory DFM object model: a property, event,
  /// nested object, or collection.</summary>
  /// <remarks>
  /// Name is the property/event name, or the nested object's instance
  /// name. ClassName_ is populated only for dnkSubObject nodes that are nested
  /// `object`s (the DFM class after the ':'). ValueText is the RAW property value
  /// text as it appears in the DFM (verbatim, for round-trip fidelity) and is ''
  /// ONLY for dnkSubObject nodes; dnkScalar/dnkEvent/dnkCollection/dnkBinary all
  /// carry their verbatim value in ValueText. Children are owned (freed with this
  /// node). A scalar/event/collection/binary node is a LEAF (no children); a
  /// dnkCollection's/dnkBinary's whole `&lt; ... &gt;` / `{ ... }` text is stored
  /// verbatim in ValueText, not modelled as child nodes. Only a dnkSubObject has
  /// children: its properties + nested objects.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Convert.DfmReemit.CloneNode (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.ParseDfmBlock (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.PlaceAtPath (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.ReemitBlock (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.WalkNodeInto (DRagLint.Convert.DfmReemit.pas) (+17 more)</para>
  /// <para>Used in units: DRagLint.Convert.DfmReemit, DRagLint.Convert.GlyphVacuum</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReemitDfmNode = class
  strict private
    FChildren: TObjectList<TReemitDfmNode>;
  public
    Name      : string;
    Kind      : TDfmNodeKind;  // dl:ok public-field@a23c -- internal parse-tree node, same rationale as Keyword below
    ValueText : string;  // dl:ok public-field@2fe3 -- internal parse-tree node, same rationale as Keyword below
    ClassName_: string;  // dl:ok public-field@dede -- internal parse-tree node, same rationale as Keyword below
    Keyword   : string; { 'object' | 'inherited' | 'inline' -- the object line's first token; '' for a property }  // dl:ok public-field@0660 -- TReemitDfmNode is an internal parse-tree node whose public fields ARE its data surface, same shape as the class's four original fields; consumers are this unit's re-emit engine and GlyphVacuum
    ChildPos  : string; { 1.26.5: the header's child-position marker as written, e.g. '[5]' (ffChildPos: where the parent loads this child); '' when it has none }  // dl:ok public-field@04e5 -- internal parse-tree node, same rationale as Keyword above
    /// <summary><!-- drag-lint:auto sum -->TReemitDfmNode</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.DfmReemit.CloneNode (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.ParseDfmBlock (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.PlaceAtPath (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.ReemitBlock (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.WalkNodeInto (DRagLint.Convert.DfmReemit.pas)</para>
    /// <para>Calls: System.Generics.Collections.TObjectList.Create/1</para>
    /// <para>constructor</para>
    /// <para>Writes: FChildren</para>
    /// <seealso cref="System.Generics.Collections.TObjectList.Create"/>
    /// <seealso cref="DRagLint.Convert.DfmReemit.TReemitDfmNode.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FChildren</para>
    /// <para>Pure</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Convert.DfmReemit.TReemitDfmNode.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>The owned child nodes (properties, nested objects, or items).</summary>
    property Children: TObjectList<TReemitDfmNode> read FChildren;
  end;

  /// <summary>One applied #mapping that matched NOTHING: the source leaf was
  /// present and carried a value, but no #when branch matched it and the
  /// mapping had no #else to fall back to.</summary>
  /// <remarks>
  /// This is REMAINDER, and the reason the type exists: the value is still in
  /// the F DFM, the operator asked for it to be mapped, and it was not. Left as
  /// prose it is indistinguishable from an ordinary note, so it carries the
  /// mapping's name, the #apply line that requested it, the source path and the
  /// unmatched value -- everything needed to fix the rule book.
  /// A source leaf that is absent AND has no usable default is NOT recorded
  /// here: there was nothing to map, which is an informational note
  /// (mapping-source-absent), not unfinished work. One that is absent because
  /// it sits at its declared default IS recorded, and Value carries that
  /// resolved default -- a value the operator asked to be mapped and which was
  /// not, even though it never appeared in the .dfm text.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.ReemitBlock.EvaluateMapping (DRagLint.Convert.DfmReemit.pas)</para>
  /// <para>Used in units: DRagLint.Convert.DfmReemit</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReemitNotApplied = record
    MapName : string;
    RuleLine: Integer; { the #apply line that requested the mapping }
    Path    : string;  { the F property path whose value went unmatched }
    Value   : string;  { that value, verbatim }
  end;

  /// <summary>One #default that did NOT fire because a #link or #mapping had
  /// already carried a value onto the same target path.</summary>
  /// <remarks>
  /// #default is a FALLBACK -- "set a target property WHEN NO SOURCE MAPS"
  /// (DRagLint.Convert.Rules, rkDefault). A rule book that states both
  /// `#link X &lt;- X` and `#default X = ...` is the natural way to write "use
  /// the source value, or this if there isn't one", and the source must win.
  /// It is recorded rather than skipped in silence for the same reason
  /// TReemitNotApplied exists: the operator wrote a rule that did nothing, and
  /// only the rule book can say which of the two they meant. Existing carries
  /// the value that WON so the report can be read without the .dfm to hand.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.DfmReemit.pas) ?, DRagLint.Convert.DfmReemit.ReemitBlock (DRagLint.Convert.DfmReemit.pas)</para>
  /// <para>Used in units: DRagLint.Convert.DfmReemit</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReemitDefaultSuperseded = record
    Path     : string;  { the T property path the #default named }
    Value    : string;  { the value the #default asked for, and did NOT write }
    Existing : string;  { the value already at that path, which WON }
    RuleLine : Integer; { the #default line, so the rule book can be fixed }
  end;

  /// <summary>One F property the block does not stream because it sits at its
  /// declared default, whose resolved value a rule carried into T anyway.</summary>
  /// <remarks>
  /// A `.dfm` is SPARSE, so this is a value that was always there to be read --
  /// not an invention. Before this existed the property simply vanished and the
  /// T side adopted T's OWN default, a DIFFERENT value that merely shares a
  /// name; that is what `defaults-may-diverge` warned about and could not fix.
  /// Reported because the value is written into the `.dfm` without appearing in
  /// the source `.dfm`, and an operator diffing the two would otherwise have no
  /// account of where it came from. Informational, not remainder: the work was
  /// DONE, this says so.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.DfmReemit.pas) ?, DRagLint.Convert.DfmReemit.ReemitBlock (DRagLint.Convert.DfmReemit.pas)</para>
  /// <para>Used in units: DRagLint.Convert.DfmReemit</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReemitDefaultResolved = record
    FromPath: string;  { the F property that was absent }
    ToPath  : string;  { where its resolved value was written }
    Value   : string;  { F's declared default, verbatim }
    RuleLine: Integer; { the #link that carried it }
  end;

  /// <summary>One value a named ENUM cast could not translate: no `map` pair
  /// matched it and the cast declares no `else`.</summary>
  /// <remarks>
  /// REMAINDER, and nothing is written for it. The alternative would be to copy
  /// the source member name straight through, which is worse than useless here:
  /// the target is a DIFFERENT enum type, so the name is either not a member of
  /// it at all (the form fails to load) or -- far worse -- happens to BE one and
  /// silently means something else.
  /// Carries the cast's name and the offending value so the fix is a one-line
  /// `map` addition to the .castlib, and the rule line so the operator can find
  /// the `#link ... : Cast` that asked for it.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.DfmReemit.pas) ?, DRagLint.Convert.DfmReemit.ReemitBlock (DRagLint.Convert.DfmReemit.pas) ?, DRagLint.Convert.DfmReemit.ReemitBlock.ApplyEnumCast (DRagLint.Convert.DfmReemit.pas)</para>
  /// <para>Used in units: DRagLint.Convert.DfmReemit</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReemitEnumUnmapped = record
    CastName: string;  { the enum cast named by the #link's ': Cast' suffix }
    FromPath: string;  { the F property whose value went untranslated }
    ToPath  : string;  { where it would have been written }
    Value    : string; { the source member name, verbatim }
    RuleLine: Integer; { the #link line }
  end;

  /// <summary>One value a VALUE cast (castlib `value`, 1.27.0 -- StripDB)
  /// looked at on the .dfm side.</summary>
  /// <remarks>
  /// Changed: the value was rewritten (OldValue -> NewValue, both
  /// literal texts as written). Not Changed: the value is not ONE string
  /// literal, so nothing was written and the operator checks it by hand. A
  /// literal the transform leaves as it is produces no record.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.DfmReemit.pas) ?, DRagLint.Convert.Apply.ValueCastDfmItems (DRagLint.Convert.Apply.pas) ?, DRagLint.Convert.DfmReemit.ReemitBlock (DRagLint.Convert.DfmReemit.pas) ?, DRagLint.Convert.DfmReemit.ReemitBlock.ApplyEnumCast (DRagLint.Convert.DfmReemit.pas)</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Convert.DfmReemit</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReemitValueCast = record
    CastName: string;
    FromPath: string;
    ToPath  : string;
    OldValue: string;
    NewValue: string;
    Changed : Boolean;
    RuleLine: Integer;
  end;

  /// <summary>One sub-leaf carried implicitly under a type-identity #link. See
  /// TReemitReport.Carried for why it is structured rather than prose: the
  /// converter team wants to dispatch on 'nobody typed this leaf'.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.Apply.BuildApplyPlan.FoldReemitReport (DRagLint.Convert.Apply.pas), DRagLint.Convert.DfmReemit.ReemitBlock.RemapLeaf (DRagLint.Convert.DfmReemit.pas)</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Convert.DfmReemit</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReemitCarried = record
    FromPath: string;  { the source leaf, dotted, as the .dfm spelled it (Font.Name) }
    ToPath  : string;  { where it landed on T (ToPrefix + '.' + remainder) }
    RuleLine: Integer; { 1-based line of the parent #link that carried it }
    TypeName: string;  { the shared property type, bare (TFont) }
  end;

  /// <summary>One fired '#warn' (1.26.3): the SOURCE block streams FromPath, so
  /// the book's text is reported, expanded, for this instance.</summary>
  /// <remarks>
  /// Value is the streamed value (a simple quoted string unquoted);
  /// Text the template with &lt;value&gt;, &lt;name&gt; and every brace
  /// placeholder replaced (an absent placeholder property expands to '').
  /// REMAINDER: convert-apply reports it as a warning.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.Apply.BuildApplyPlan.FoldBookChecks (DRagLint.Convert.Apply.pas), DRagLint.Convert.DfmReemit.ReemitBlock.ReportBookChecks (DRagLint.Convert.DfmReemit.pas)</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Convert.DfmReemit</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReemitBookWarning = record
    FromPath: string;
    Value   : string;
    Text    : string;
    RuleLine: Integer;
  end;

  /// <summary>One '#check-ref' value to verify (1.26.3): the CONVERTED block
  /// carries Value at ToPath. The re-emit is pure, so it only reports what it
  /// wrote; convert-apply checks it against the project index.</summary>
  /// <remarks>
  /// Value is unquoted like TReemitBookWarning.Value. RefTargets is
  /// the rule's 'Class.Prop' list.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.Apply.BuildApplyPlan.FoldBookChecks (DRagLint.Convert.Apply.pas), DRagLint.Convert.DfmReemit.ReemitBlock.ReportBookChecks (DRagLint.Convert.DfmReemit.pas)</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Convert.DfmReemit</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReemitRefCheck = record
    ToPath    : string;
    Value     : string;
    RefTargets: TArray<string>;
    RuleLine  : Integer;
  end;

  /// <summary>What happened to one image G-link on one instance (grammar 6).</summary>
  /// <remarks>
  /// Kind is 'glyph-stitched', or a to-do kind: 'glyph-no-alternative',
  /// 'glyph-format-unsupported', 'glyph-not-a-strip'. A to-do kind wrote neither the
  /// image nor its G[count] leaves. SourceN is 0 when the count was never read.
  /// DroppedSlots is named by the rule's chosen alternative, never inferred.
  /// Message is the sentence the report prints.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.Apply.pas) ?, declaration (DRagLint.Convert.DfmReemit.pas) ?, DRagLint.Convert.Apply.BuildApplyPlan.FoldGlyphOutcome (DRagLint.Convert.Apply.pas) ?, DRagLint.Convert.Apply.BuildApplyPlan.FoldReemitReport (DRagLint.Convert.Apply.pas) ?, DRagLint.Convert.DfmReemit.ReemitBlock.RealiseGlyphLink (DRagLint.Convert.DfmReemit.pas)</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Convert.DfmReemit</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReemitGlyph = record
    FromPath    : string;
    ToPath      : string;
    Kind        : string;
    SourceN     : Integer;
    Alternative : string;
    DroppedSlots: TArray<Integer>;
    RuleLine    : Integer;
    Message     : string;
  end;

  /// <summary>A structured report of what the re-emit did and what needs human
  /// attention. WARN-level: Dropped, Mismatched, OwnedParts. Silent: Ignored (an
  /// acknowledged #ignore).</summary>
  /// <remarks>
  /// Dropped=unmapped F props/events with a NON-default value (potential
  /// loss). Ignored=#ignore'd F props (acknowledged, no warn). Mismatched=binary/
  /// complex values whose F/T resolved types differ (WARN, not copied). Created=
  /// intermediate T sub-objects synthesized for moved-depth (Style/Active/Font).
  /// OwnedParts=nested owned parts (fields/columns) needing their own #convert
  /// rules (WARN). Stubs=#link targets still spelled '???' (an unfilled rule, so
  /// the F value was NOT carried over). Relocated=collections moved verbatim to a
  /// new ToPath (INFO). DefaultsSuperseded=#default rules that did NOT fire
  /// because a #link/#mapping had already carried a value onto that target path
  /// (WARN: a rule the operator wrote did nothing). DefaultsResolved=F
  /// properties absent from the block because they sit at their declared
  /// default, whose value was resolved and carried across explicitly (INFO: the
  /// work WAS done -- this is the only account of a value that appears in the
  /// output and not the input). MappingNotes=an applied #mapping whose source is
  /// absent AND has no usable default (INFO). NotApplied=an applied #mapping
  /// that matched nothing (REMAINDER). Notes=everything else, currently only the
  /// narrowed F/T default-divergence warning. Each string entry is ASCII and
  /// human-readable.
  /// This block was an ORPHAN until 2026-09-05: it sat above TReemitNotApplied's
  /// own doc comment, three records away from the type it describes, so Help
  /// Insight showed none of it on TReemitReport. If you add a record here, put
  /// it ABOVE this block, not between it and the record.
  /// Stubs/Relocated were split OUT of Notes so a consumer can assign each entry a
  /// stable kind without matching on its prose (DRagLint.Convert.Apply's typed
  /// TApplyItem). The convert-reemit JSON still emits 'notes' as the UNION of the
  /// three, so existing consumers keep seeing what they saw; 'stubs' and
  /// 'relocated' are additive keys.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.Apply.BuildApplyPlan.FoldBookChecks (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.BuildApplyPlan.FoldReemitReport (DRagLint.Convert.Apply.pas)</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Convert.DfmReemit</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReemitReport = record
    /// <summary>What happened to each image G-link of the block; see TReemitGlyph.</summary>
    Glyphs     : TArray<TReemitGlyph>;
    Dropped    : TArray<string>;
    Ignored    : TArray<string>;
    Mismatched : TArray<string>;
    Created    : TArray<string>;
    OwnedParts : TArray<string>;
    Stubs      : TArray<string>;
    Relocated  : TArray<string>;
    /// <summary>Informational: a sub-leaf carried IMPLICITLY under a #link between
    /// two class-typed properties of IDENTICAL type (#link Font &lt;- Font, both
    /// TFont), so the author did not have to spell every Charset/Color/Height/
    /// Name/Style line. One entry per carried leaf, naming the source leaf, the
    /// target leaf, the #link that carried it and its line, and the shared type.
    /// A leaf the author linked or ignored EXPLICITLY never appears here -- an
    /// explicit rule always wins over the carry. Kept apart from Created so a
    /// consumer can tell 'nobody typed this leaf' from 'this path was
    /// materialised', which is what the converter team asked for (2026-09-16):
    /// if implicit carry is ever wrong they want the report to say which leaves
    /// nobody typed.</summary>
    Carried    : TArray<TReemitCarried>;
    /// <summary>Informational: an applied mapping whose source path is not in
    /// this block AND has no usable default to resolve it to, so there was
    /// genuinely nothing to map.</summary>
    MappingNotes: TArray<string>;
    NotApplied  : TArray<TReemitNotApplied>;
    /// <summary>Remainder: #default rules skipped because the target path was
    /// already carried by a #link or #mapping.</summary>
    DefaultsSuperseded: TArray<TReemitDefaultSuperseded>;
    /// <summary>Informational: F properties absent from the block because they
    /// sit at their declared default, whose value was resolved and carried.</summary>
    DefaultsResolved  : TArray<TReemitDefaultResolved>;
    /// <summary>Remainder: values a named enum cast could not translate, so
    /// nothing was written for them.</summary>
    EnumUnmapped      : TArray<TReemitEnumUnmapped>;
    /// <summary>1.27.0: what a value cast did (TReemitValueCast).</summary>
    ValueCasts        : TArray<TReemitValueCast>;
    Notes       : TArray<string>;
    /// <summary>Remainder (1.26.3): the block's '#warn' rules whose source
    /// property this block streams.</summary>
    BookWarnings: TArray<TReemitBookWarning>;
    /// <summary>To verify (1.26.3): the block's '#check-ref' paths that carry a
    /// value in the converted block.</summary>
    RefChecks   : TArray<TReemitRefCheck>;
  end;

  /// <summary>The result of ReemitComponent: the emitted T object block plus the
  /// report, or a hard-failure flag.</summary>
  /// <remarks>
  /// DfmText is the well-formed T `object` block (2-space indentation),
  /// valid only when Ok. Ok is False only on a HARD failure: an unparseable F
  /// block, or no #convert header in the rules. Error carries the reason when Ok
  /// is False.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.DfmReemit.pas) ?, DRagLint.CLI.Convert.DoConvertReemit (DRagLint.CLI.Convert.pas) ?, DRagLint.Convert.Apply.BuildApplyPlan (DRagLint.Convert.Apply.pas) ?, DRagLint.Convert.Apply.BuildApplyPlan.SpliceIntoParent (DRagLint.Convert.Apply.pas) ?, DRagLint.Convert.DfmReemit.ReemitBlock (DRagLint.Convert.DfmReemit.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.CLI.Convert, DRagLint.Convert.Apply, DRagLint.Convert.DfmReemit</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReemitResult = record
    DfmText: string;
    Report : TReemitReport;
    Ok     : Boolean;
    Error  : string;
  end;

/// <summary>Parses one DFM `object` block into the in-memory model via
/// tree-sitter-dfm.</summary>
/// <param name="ABlockText">The raw text of ONE component's DFM object block,
/// from `object Name: TType` through its matching `end`.</param>
/// <param name="ARoot">Receives the root node (a dnkSubObject) on success; caller
/// OWNS and must Free it. Set to nil on failure.</param>
/// <returns>True when the block parsed into a single root object; False on a
/// binary DFM, an empty block, or a parse with no top-level object.</returns>
/// <exception cref="ETreeSitterException"><!-- drag-lint:auto exc -->via TreeSitter.TTSParser.SetLanguage: Failed to set parser language to 0x%p</exception>
/// <remarks>
/// Pure: no file I/O. Uses the same tree-sitter-dfm grammar the indexer
/// uses (node types object/property/identifier_value/qualified_identifier/
/// quoted_string/char_code/string), but captures property VALUES verbatim (the
/// indexer's TDFMParser is lossy -- symbols/refs only). Not thread-safe with
/// respect to the tree-sitter runtime if called concurrently.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.DfmReemit.ReemitBlock (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.ReemitBlock.HandleNested (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.ReemitComponent (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.GlyphVacuum.HarvestFile (DRagLint.Convert.GlyphVacuum.pas)</para>
/// <para>Calls: DRagLint.Convert.DfmReemit.ChildPosOf, DRagLint.Convert.DfmReemit.NodeText, DRagLint.Convert.DfmReemit.ObjectKeyword, DRagLint.Convert.DfmReemit.TReemitDfmNode.Create, DRagLint.Convert.DfmReemit.WalkNodeInto, DRagLint.Parser.DFM.tree_sitter_dfm, Integer, Move, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TEncoding.GetUTF8 (+10 more)</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 65 lines (full implementation)</para>
/// <para>Mutates: ARoot (out)</para>
/// <seealso cref="DRagLint.Convert.DfmReemit.ChildPosOf"/>
/// <seealso cref="DRagLint.Convert.DfmReemit.NodeText"/>
/// <seealso cref="DRagLint.Convert.DfmReemit.ObjectKeyword"/>
/// <seealso cref="DRagLint.Convert.DfmReemit.TReemitDfmNode.Create"/>
/// <seealso cref="DRagLint.Convert.DfmReemit.WalkNodeInto"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseDfmBlock(const ABlockText: string; out ARoot: TReemitDfmNode): Boolean;

/// <summary>Re-emit an F component's DFM object block as the T equivalent, driven
/// by a validated 1:1 rule set and the F/T classes' members. No file I/O.</summary>
/// <param name="AFromBlock">The raw F DFM `object` block text.</param>
/// <param name="ARules">The parsed+validated conversion rule set (must contain a
/// #convert F -&gt; T header; #link/#default/#ignore/#remove drive the remap).</param>
/// <param name="AFrom">The F class and the member cache of the store it resolved in.
/// Every leaf lookup (type, class-typedness, default) resolves a dotted path from it
/// segment by segment on the DFM surface (TPropMemberCache.ResolvePath, psDfm).</param>
/// <param name="ATo">The T class, likewise.</param>
/// <param name="ACastLib"><!-- drag-lint:auto type -->const TCastLib</param>
/// <param name="AUnreachable">The book's UNREACHABLE rule paths (validation's
/// records; empty = none). The block's own #convert is picked exactly as the
/// header gate below picks it, and the rules are run through
/// WithoutUnreachableRules for THAT block (owner ruling R12, T2h fix round 1):
/// an unreachable #link / #default is never applied, a #mapping target is
/// stripped from its branch without changing branch order, and a mapping whose
/// #when source is unreachable is skipped whole. An owned part re-enters with
/// the full book and picks its OWN block.</param>
/// <returns>A TReemitResult: on success, the emitted T block in DfmText plus the
/// structured Report; on hard failure, Ok=False with Error set.</returns>
/// <remarks>
/// Only MAPPED properties are assigned -- there is NO auto-carry by
/// same-name. Every property PRESENT in the F DFM is a non-default value (DFM
/// omits defaults); an unmapped present property with no rule goes to
/// Report.Dropped (WARN, a genuine potential loss); a #ignore'd property goes to
/// Report.Ignored (no warn). Moved-depth #link creates intermediate T
/// sub-objects (Report.Created). A binary/complex value is copied VERBATIM only
/// when F/T leaf types resolve to the same type, else Report.Mismatched (not
/// copied). A nested owned part (a non-Controls/Components child) without its own
/// #convert rules is left unconverted + Report.OwnedParts. A nested Controls/
/// Components child is left ALONE. Deterministic; no file I/O -- the index is read
/// through the caches (1.20.6, T2b: no property tree is built).
/// The block's header keyword is kept, nested blocks' too: an `inherited` /
/// `inline` block re-emits as `inherited X: T` / `inline X: T` (C8 N2, 1.26.0).
/// Such a block RE-OPENS an ancestor's component, so a property it does not
/// stream is inherited, not defaulted: for it no F default is resolved (no
/// Report.DefaultsResolved, no divergence note), no #default is written, and a
/// #mapping whose source it does not stream is skipped silently.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Convert.DoConvertReemit (DRagLint.CLI.Convert.pas), DRagLint.Convert.Apply.BuildApplyPlan (DRagLint.Convert.Apply.pas), DRagLint.Convert.DfmReemit.ReemitBlock.HandleNested (DRagLint.Convert.DfmReemit.pas)</para>
/// <para>Calls: DRagLint.Convert.DfmReemit.ConvertBlockFor, DRagLint.Convert.DfmReemit.ParseDfmBlock, DRagLint.Convert.DfmReemit.ReemitBlock, DRagLint.Convert.DfmReemit.RulesOfBlock, DRagLint.Convert.Rules.WithoutUnreachableRules</para>
/// <seealso cref="DRagLint.Convert.DfmReemit.ConvertBlockFor"/>
/// <seealso cref="DRagLint.Convert.DfmReemit.ParseDfmBlock"/>
/// <seealso cref="DRagLint.Convert.DfmReemit.ReemitBlock"/>
/// <seealso cref="DRagLint.Convert.DfmReemit.RulesOfBlock"/>
/// <seealso cref="DRagLint.Convert.Rules.WithoutUnreachableRules"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReemitComponent(const AFromBlock: string; const ARules: TConversionRuleSet;
  const AFrom, ATo: TClassRef;
  const ACastLib: TCastLib; const AUnreachable: TArray<TUnreachablePath>): TReemitResult;

/// <summary>The declared `default` value of the leaf named <paramref name="AName"/>
/// in a property tree.</summary>
/// <param name="ATree">A BuildPropTree result.</param>
/// <param name="AName">The dotted leaf path, compared case-insensitively.</param>
/// <param name="AValue">Receives the default's text; '' when the result is False.</param>
/// <returns>False when the declaration has no usable default (`nodefault`, a bare
/// `default;`, or no clause) -- such a property is always streamed, so its absence
/// is genuinely unknown and the caller must not invent a value.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.GlyphVacuum.AddRow (DRagLint.Convert.GlyphVacuum.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: False; True</para>
/// <para>Overload 1 of 2</para>
/// <para>Mutates: AValue (out)</para>
/// <para>Directives: overload</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LeafDefaultOf(const ATree: TPropTree; const AName: string;
  out AValue: string): Boolean; overload;

implementation

uses
  System.Classes,
  TreeSitter,
  TreeSitterLib,
  DRagLint.Parser.DFM, // for tree_sitter_dfm (external decl lives there)
  DRagLint.Convert.GlyphExpr,
  DRagLint.Convert.GlyphStrip;

const
  { glyph outcomes (apply/1 glyphs[].kind) and what a stitched leaf is called }
  GLYPH_STITCHED           = 'glyph-stitched';
  GLYPH_NO_ALTERNATIVE     = 'glyph-no-alternative';
  GLYPH_FORMAT_UNSUPPORTED = 'glyph-format-unsupported';
  GLYPH_NOT_A_STRIP        = 'glyph-not-a-strip';
  GLYPH_DATA_LEAF          = '.Data';
  FORMAT_BMP               = 'bmp';
  { .dfm block keywords, as ObjectKeyword spells them }
  KW_OBJECT    = 'object';
  KW_INHERITED = 'inherited';
  KW_INLINE    = 'inline';
  { the keyword that opens one element of a collection value }
  KW_ITEM = 'item';

{ TReemitDfmNode }

constructor TReemitDfmNode.Create;
begin
  inherited Create;
  FChildren:= TObjectList<TReemitDfmNode>.Create(True { owns });
end;

destructor TReemitDfmNode.Destroy;
begin
  FChildren.Free;
  inherited;
end;

// Verbatim UTF-8 slice of a node (mirrors DRagLint.Parser.DFM.NodeText).
function NodeText(const ANode: TTSNode; const ASource: TBytes): string;
var
  StartIdx, EndIdx, Len: Integer;
begin
  Result:= '';
  if ANode.IsNull then Exit;
  StartIdx:= Integer(ANode.StartByte);
  EndIdx  := Integer(ANode.EndByte  );
  Len:= EndIdx - StartIdx;
  if (Len <= 0) or (StartIdx < 0) or (EndIdx > Length(ASource)) then Exit;
  Result:= TEncoding.UTF8.GetString(ASource, StartIdx, Len);
end;

// Classify a property's value node into a TDfmNodeKind + capture verbatim text.
// Event bindings are recognized structurally (name starts with "On" + value
// node type identifier_value); collections/binary blobs are recognized by a
// TEXT-SHAPE fallback (leading '<' / '{') because the tree-sitter-dfm grammar's
// collection/binary node-type names are not documented -- DFM collection values
// always begin with '<' and data blocks with '{', so this is robust.
procedure ClassifyValue(const AName: string; const AValueNode: TTSNode;
  const ASource: TBytes; out AKind: TDfmNodeKind; out AValueText: string);
var
  Raw: string;
begin
  AValueText:= NodeText(AValueNode, ASource);
  Raw:= Trim(AValueText);
  if (Copy(AName, 1, 2) = 'On') and (not AValueNode.IsNull) and
     (AValueNode.NodeType = 'identifier_value') then
    AKind:= dnkEvent
  else if (Raw <> '') and (Raw[1] = '<') then
    AKind:= dnkCollection
  else if (Raw <> '') and (Raw[1] = '{') then
    AKind:= dnkBinary
  else
    AKind:= dnkScalar;
end;

// The object line's leading keyword. tree-sitter-dfm does not expose it as a
// field, so it is the first token of the node's own text.
function ObjectKeyword(const ANode: TTSNode; const ASource: TBytes): string;
var
  T: string;
  P: Integer;
begin
  T:= NodeText(ANode, ASource);
  P:= Pos(' ', T);
  Result:= if P > 0 then LowerCase(Copy(T, 1, P - 1)) else '';
end;

// 1.26.5: the `[n]` child-position marker after an object header's class
// (`inherited tblX: TStringField [5]`) -- the ffChildPos filer flag, which
// TReader.ReadComponent hands to Parent.SetChildOrder. Read from the header
// LINE (tree-sitter-dfm exposes no field for it); '' when the header has none.
// Dropping it re-orders the parent's children at load: a dataset's Fields come
// up in a different order, and code using Fields[i] breaks silently.
function ChildPosOf(const ANode: TTSNode; const ASource: TBytes): string;
var
  Head    : string;
  Colon   : Integer;
  Open, Cl: Integer;
begin
  Result:= '';
  Head:= NodeText(ANode, ASource);
  Cl:= Pos(#10, Head);
  if Cl > 0 then Head:= Copy(Head, 1, Cl - 1);
  Head := TrimRight(Head);
  Colon:= Pos(':', Head);
  Open := Pos('[', Head);
  if (Colon = 0) or (Open < Colon) or not Head.EndsWith(']') then Exit;
  Result:= Copy(Head, Open, MaxInt);
end;

// Walks the named children of a tree-sitter object/source node, appending a
// TReemitDfmNode (owned by AParent) per nested `object` (recursed) or `property`.
procedure WalkNodeInto(const ATsNode: TTSNode; const ASource: TBytes;
  const AParent: TReemitDfmNode);
var
  i        : Integer;
  Child    : TTSNode;
  NameNode : TTSNode;
  ValueNode: TTSNode;
  ClassNode: TTSNode;
  Sub      : TReemitDfmNode;
  Prop     : TReemitDfmNode;
  K        : TDfmNodeKind;
  VText    : string;
begin
  for i:= 0 to ATsNode.NamedChildCount - 1 do
  begin
    Child:= ATsNode.NamedChild(i);
    if Child.NodeType = 'object' then
    begin
      Sub:= TReemitDfmNode.Create;
      Sub.Kind:= dnkSubObject;
      Sub.Keyword:= ObjectKeyword(Child, ASource);
      Sub.ChildPos:= ChildPosOf(Child, ASource);
      NameNode := Child.ChildByField('name');
      ClassNode:= Child.ChildByField('class');
      if not NameNode.IsNull then Sub.Name:= NodeText(NameNode, ASource);
      if not ClassNode.IsNull then Sub.ClassName_:= NodeText(ClassNode, ASource);
      AParent.Children.Add(Sub);
      WalkNodeInto(Child, ASource, Sub); // recurse into the nested object
    end
    else if Child.NodeType = 'property' then
    begin
      NameNode := Child.ChildByField('name');
      ValueNode:= Child.ChildByField('value');
      if NameNode.IsNull then Continue;
      Prop:= TReemitDfmNode.Create;
      Prop.Name:= NodeText(NameNode, ASource);
      ClassifyValue(Prop.Name, ValueNode, ASource, K, VText);
      Prop.Kind     := K;
      Prop.ValueText:= VText;
      AParent.Children.Add(Prop);
    end;
  end;
end;

function ParseDfmBlock(const ABlockText: string; out ARoot: TReemitDfmNode): Boolean;
var
  Src      : TBytes;
  Parser   : TTSParser;
  Tree     : TTSTree;
  Root     : TTSNode;
  ObjNode  : TTSNode;
  NameNode : TTSNode;
  ClassNode: TTSNode;
  i        : Integer;
  Found    : Boolean;
begin
  ARoot := nil;
  Result:= False;
  if Trim(ABlockText) = '' then Exit;
  Src:= TEncoding.UTF8.GetBytes(ABlockText);
  if (Length(Src) > 0) and (Src[0] = $FF) then Exit; // binary DFM unsupported  // dl:ok magic-literal@0f62 -- REVIEWED 2026-11-22 SLZ-S07: magic-literal $FF is a length/offset/limit tied to the literal, format or loop on this line; kept inline under the SLZ batch default (Q10 a); where it repeats in the unit a shared named constant is a follow-up
  Parser:= nil;
  Tree:= nil;
  try
    Parser:= TTSParser.Create;
    Parser.Language:= tree_sitter_dfm;
    Tree:= Parser.Parse(
      function (AByteIndex: UInt32; APosition: TTSPoint; var ABytesRead: UInt32): TBytes
      var Remaining: Integer;
      begin
        Remaining:= Length(Src) - Integer(AByteIndex);
        if Remaining <= 0 then
        begin
          ABytesRead:= 0;
          SetLength(Result, 0);
          Exit;
        end;
        SetLength(Result, Remaining);
        Move(Src[AByteIndex], Result[0], Remaining);
        ABytesRead:= Remaining;
      end, TTSInputEncoding.TSInputEncodingUTF8);
    Root:= Tree.RootNode;
    // source_file -> [object ...]. Take the FIRST top-level object as the root.
    Found:= False;
    ObjNode:= Root; // placeholder assignment; overwritten below when Found
    for i:= 0 to Root.NamedChildCount - 1 do
    begin
      ObjNode:= Root.NamedChild(i);
      if ObjNode.NodeType = 'object' then
      begin
        Found:= True;
        Break;
      end;
    end;
    if not Found then Exit;
    ARoot:= TReemitDfmNode.Create;
    ARoot.Kind:= dnkSubObject;
    ARoot.Keyword:= ObjectKeyword(ObjNode, Src);
    ARoot.ChildPos:= ChildPosOf(ObjNode, Src);
    NameNode := ObjNode.ChildByField('name');
    ClassNode:= ObjNode.ChildByField('class');
    if not NameNode.IsNull then ARoot.Name:= NodeText(NameNode, Src);
    if not ClassNode.IsNull then ARoot.ClassName_:= NodeText(ClassNode, Src);
    WalkNodeInto(ObjNode, Src, ARoot);
    Result:= True;
  finally
    Tree.Free;
    Parser.Free;
  end;
end;

// Render a 2-space indent prefix.
function Ind(ALevel: Integer): string;
begin
  Result:= StringOfChar(' ', ALevel * 2);
end;

function EmitBlock(const ANode: TReemitDfmNode; AIndent: Integer): string; forward;

// Emit the leaves of a CLASSLESS sub-object as DOTTED property names, which is
// the only form a sub-property path may take in a .dfm.
//
// `object Name` with no `: TClass` is NOT a sub-property block. System.Classes'
// ConvertHeader reads the lone symbol as the CLASS NAME and leaves the object
// name EMPTY, so the text converts to binary with no error at all and then dies
// when the form is loaded:
//
//   object OptionsImage  ->  EClassNotFound: Class OptionsImage not found
//   OptionsImage.Glyph.Data = {...}  ->  loads, value carried
//
// (Both measured with a compiled Delphi 13 probe; the failure is invisible to
// every text-level check because the binary conversion SUCCEEDS.) Delphi's own
// writer emits sub-property paths dotted, and ConvertProperty parses them by
// looping on '.' to build `A.B.C`.
procedure EmitDotted(const ANode: TReemitDfmNode; const APrefix: string;
  AIndent: Integer; ASB: TStringBuilder);
var
  Child: TReemitDfmNode;
begin
  for Child in ANode.Children do
  begin
    case Child.Kind of
      dnkSubObject:
        if Child.ClassName_ <> '' then
          // A classed node is a real nested component, which cannot live under a
          // property path. Emit it as its own block rather than lose it.
          ASB.Append(EmitBlock(Child, AIndent))
        else
          EmitDotted(Child, APrefix + '.' + Child.Name, AIndent, ASB);
      dnkScalar, dnkEvent, dnkBinary, dnkCollection:
        ASB.Append(Ind(AIndent))
           .Append(APrefix).Append('.').Append(Child.Name)
           .Append(' = ').Append(Child.ValueText)
           .Append(#13#10);
    end;
  end;
end;

// Re-serialize a TReemitDfmNode sub-object tree to well-formed DFM text. Scalars/events
// emit `Name = Value`; a nested object WITH a class emits `object Name: TClass
// ... end`; a synthesized CLASSLESS sub-object is a property path and flattens to
// dotted leaf names (see EmitDotted -- emitting it as a block loads as a missing
// class); collections/binary values emit their verbatim ValueText (which already
// carries the `< ... >` / `{ ... }` structure). Indentation normalized to 2 spaces.
function EmitBlock(const ANode: TReemitDfmNode; AIndent: Integer): string;
var
  SB   : TStringBuilder;
  Child: TReemitDfmNode;
  Head : string;
  Kw   : string;
begin
  SB:= TStringBuilder.Create;
  try
    // Header line for a sub-object. The keyword is the parsed one (C8 N2,
    // 1.26.0): an `inherited` / `inline` block re-emits as such -- written as
    // `object` it would DECLARE a second component of that name, which fails
    // when the form loads. A synthesized node has none and is an `object`.
    Kw:= if ANode.Keyword <> '' then ANode.Keyword else KW_OBJECT;
    Head:= if ANode.ClassName_ <> '' then Format('%s %s: %s', [Kw, ANode.Name, ANode.ClassName_]) else Format('%s %s', [Kw, ANode.Name]);
    { 1.26.5: the child-position marker as parsed -- see ChildPosOf }
    if ANode.ChildPos <> '' then Head:= Head + ' ' + ANode.ChildPos;
    SB.Append(Ind(AIndent)).Append(Head).Append(#13#10);
    { 1.25.1: every PROPERTY first, then the nested components. The .dfm text
      reader reads a block's properties until the first nested object and
      after that accepts only objects -- a property written after one (a
      resolved default or a #default appended to a block that holds persistent
      fields) does not load, and the binary conversion fails. Order within
      each group is kept. }
    for Child in ANode.Children do
      case Child.Kind of
        dnkSubObject:
          if Child.ClassName_ = '' then EmitDotted(Child, Child.Name, AIndent + 1, SB);
        dnkScalar, dnkEvent, dnkBinary, dnkCollection:
          SB.Append(Ind(AIndent + 1))
            .Append(Child.Name).Append(' = ').Append(Child.ValueText)
            .Append(#13#10);
      end;
    for Child in ANode.Children do
      if (Child.Kind = dnkSubObject) and (Child.ClassName_ <> '') then
        SB.Append(EmitBlock(Child, AIndent + 1));
    SB.Append(Ind(AIndent)).Append('end').Append(#13#10);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

// Ensure the dotted ToPath exists under ARoot, creating intermediate dnkSubObject
// nodes for every segment but the last (each new intermediate recorded in
// ACreated by its dotted prefix). The final segment becomes/updates a leaf node
// of AKind with AValueText. Returns the leaf node.
function PlaceAtPath(const ARoot: TReemitDfmNode; const ADottedPath, AValueText: string;
  AKind: TDfmNodeKind; var ACreated: TArray<string>): TReemitDfmNode;
var
  Segs   : TArray<string>;
  Cur    : TReemitDfmNode;
  Child  : TReemitDfmNode;
  i, j   : Integer;
  Prefix : string;
  Found  : Boolean;
begin
  Segs:= ADottedPath.Split(['.']);
  Cur := ARoot;
  Prefix:= '';
  for i:= 0 to High(Segs) - 1 do // every segment EXCEPT the last -> sub-objects
  begin
    Prefix:= if Prefix = '' then Segs[i] else Prefix + '.' + Segs[i];
    Found:= False;
    for j:= 0 to Cur.Children.Count - 1 do
      if SameText(Cur.Children[j].Name, Segs[i]) and
         (Cur.Children[j].Kind = dnkSubObject) then
      begin
        Cur:= Cur.Children[j];
        Found:= True;
        Break;
      end;
    if not Found then
    begin
      Child:= TReemitDfmNode.Create;
      Child.Name:= Segs[i];
      Child.Kind:= dnkSubObject;
      // A synthesized intermediate has no DFM class of its own (it is a sub-property
      // object like Font/Style). It is a PATH, not a block: EmitBlock flattens a
      // classless sub-object to dotted leaf names, because `object Name` with no
      // class streams as a missing CLASS and fails at form load. 2a-i notes the
      // creation; the note is about the path being materialized, not a block.
      Cur.Children.Add(Child);
      ACreated:= ACreated + [Prefix];
      Cur:= Child;
    end;
  end;
  // Final segment -> the leaf.
  Found:= False;
  Child:= nil;
  for j:= 0 to Cur.Children.Count - 1 do
    if SameText(Cur.Children[j].Name, Segs[High(Segs)]) then
    begin
      Child:= Cur.Children[j];
      Found:= True;
      Break;
    end;
  if not Found then
  begin
    Child:= TReemitDfmNode.Create;
    Child.Name:= Segs[High(Segs)];
    Cur.Children.Add(Child);
  end;
  Child.Kind     := AKind;
  Child.ValueText:= AValueText;
  Result:= Child;
end;

// Return the node already sitting at ADottedPath under ARoot, or nil.
//
// The read-only twin of PlaceAtPath, and it must stay that way: #default asks
// "is this path already carried?" BEFORE deciding to write, so a lookup that
// created its intermediates would manufacture the very node it is testing for
// and every #default would then look superseded by itself.
function FindAtPath(const ARoot: TReemitDfmNode; const ADottedPath: string): TReemitDfmNode;
var
  Segs : TArray<string>;
  Cur  : TReemitDfmNode;
  i, j : Integer;
  Found: Boolean;
begin
  Result:= nil;
  Segs:= ADottedPath.Split(['.']);
  if Length(Segs) = 0 then Exit;
  Cur:= ARoot;
  for i:= 0 to High(Segs) - 1 do // intermediates must be sub-objects, as in PlaceAtPath
  begin
    Found:= False;
    for j:= 0 to Cur.Children.Count - 1 do
      if SameText(Cur.Children[j].Name, Segs[i]) and
         (Cur.Children[j].Kind = dnkSubObject) then
      begin
        Cur  := Cur.Children[j];
        Found:= True;
        Break;
      end;
    if not Found then Exit; // an absent intermediate means the leaf is absent too
  end;
  for j:= 0 to Cur.Children.Count - 1 do
    if SameText(Cur.Children[j].Name, Segs[High(Segs)]) then
      Exit(Cur.Children[j]);
end;

// The number of items in a collection value's verbatim text (1.25.1).
function CountCollectionItems(const AValueText: string): Integer;
begin
  Result:= 0;
  for var L: string in AValueText.Replace(#13#10, #10).Split([#10]) do
    if SameText(Trim(L), KW_ITEM) or SameText(Trim(L), '<' + KW_ITEM) then Inc(Result);
end;

// Deep-copy a TReemitDfmNode subtree (for verbatim copies of contained children /
// unconverted owned parts / relocated collections).
function CloneNode(const ASrc: TReemitDfmNode): TReemitDfmNode;
var C: TReemitDfmNode;
begin
  Result:= TReemitDfmNode.Create;
  Result.Name      := ASrc.Name;
  Result.Kind      := ASrc.Kind;
  Result.ValueText := ASrc.ValueText;
  Result.ClassName_:= ASrc.ClassName_;
  Result.Keyword   := ASrc.Keyword;
  Result.ChildPos  := ASrc.ChildPos;
  for C in ASrc.Children do
    Result.Children.Add(CloneNode(C));
end;

// Strips a leading 'Unit.' qualifier from a type name (e.g. 'LibA.TSrcBtn' ->
// 'TSrcBtn'; 'TSrcBtn' unchanged). Mirrors DRagLint.Convert.Apply's
// BareTypeTail (duplicated here rather than imported -- DRagLint.Convert.Apply
// already `uses` this unit, so importing back would be circular): a
// #convert rule's FromType/ToType may be written qualified, but a .dfm
// object's ClassName_ is always the bare tail, so every match/emit against it
// must compare/emit bare too (Bug 1 -- see DRagLint.Convert.Apply.
// BareTypeTail's own remarks).
function BareTypeTail(const AQName: string): string;
var
  DotAt: Integer;
begin
  DotAt:= LastDelimiter('.', AQName);
  Result:= if DotAt > 0 then Copy(AQName, DotAt + 1, MaxInt) else AQName;
end;

// Look up a #convert rule for a specific From part-type. 2a-i recurses with the
// SAME ARules (the nested #convert header for the part type is found by
// ReemitComponent itself). Returns True if ANY #convert names AFromType as its
// FromType (bare-tail compared -- see BareTypeTail).
function HasConvertFor(const ARules: TConversionRuleSet; const AFromType: string): Boolean;
var Q: TConversionRule;
begin
  Result:= False;
  for Q in ARules.Rules do
    if (Q.Kind = rkConvert) and SameText(BareTypeTail(Q.FromType), AFromType) then Exit(True);
end;

// A leaf's declared type, resolved from AClass by its dotted path (psDfm); ''
// when the path does not resolve.
function LeafTypeOf(const AClass: TClassRef; const AName: string): string;
var N: TPropNode;
begin
  Result:= '';
  if AClass.ResolvePath(AName, psDfm, N) then Result:= N.TypeName;
end;

// 1.25.2: True when every hop of the dotted AName is a PUBLISHED property --
// the only kind a .dfm streams, so the only path a value may be written to.
// psDfm resolution also passes a public class-typed hop (a collection's indexed
// Items, TFieldDefs.ParentDef), and a resolved default written through one
// ('FieldDefs.Items.Attributes = []') is a line the reader parses and the form
// then cannot load.
function PublishedChain(const AClass: TClassRef; const AName: string): Boolean;
const
  VIS_PUBLISHED = 'published';
var
  N   : TPropNode;
  Segs: TArray<string>;
begin
  Segs:= AName.Split(['.']);
  for var K: Integer:= 0 to High(Segs) do
    if not AClass.ResolvePath(string.Join('.', Segs, 0, K + 1), psDfm, N) or not SameText(N.Visibility, VIS_PUBLISHED) then
      Exit(False);
  Result:= Length(Segs) > 0;
end;

// True when the property at AName is CLASS-TYPED on ATree (Font: TFont). Such a
// property is a container: the .dfm never streams it as a leaf, only its
// sub-leaves, so 'absent from the block' says nothing about it.
function LeafIsClassTyped(const AClass: TClassRef; const AName: string): Boolean;
var N: TPropNode;
begin
  Result:= AClass.ResolvePath(AName, psDfm, N) and N.IsClassTyped;
end;

function LeafDefaultOf(const ATree: TPropTree; const AName: string;
  out AValue: string): Boolean;
var N: TPropNode;
begin
  Result:= False;
  AValue:= '';
  for N in ATree.Nodes do
    if SameText(N.Path, AName) then
    begin
      if not N.HasDefault then Exit(False);
      AValue:= N.DefaultValue;
      Exit(True);
    end;
end;

// LeafDefaultOf over a class: the dotted path is resolved from AClass (psDfm), any
// segment count; False when it does not resolve or has no usable default.
function LeafDefaultOf(const AClass: TClassRef; const AName: string;
  out AValue: string): Boolean; overload;
var N: TPropNode;
begin
  AValue:= '';
  if not (AClass.ResolvePath(AName, psDfm, N) and N.HasDefault) then Exit(False);
  AValue:= N.DefaultValue;
  Result:= True;
end;

// 2a-i deterministic owned-part signal: a `#note owned:<ClassName>` in the rules
// declares a nested class as an OWNED part (a field/column) that needs its own
// #convert. Without the full class graph, this is the explicit, testable marker;
// 2a-ii wires the index-based Controls/Components container check that replaces it.
function IsOwnedPartByRulesHint(const ARules: TConversionRuleSet; const AClass: string): Boolean;
var Q: TConversionRule;
begin
  Result:= False;
  for Q in ARules.Rules do
    if (Q.Kind = rkNote) and SameText(Trim(Q.Text), 'owned:' + AClass) then Exit(True);
end;

// The #convert block (ConvertBlocks numbering, 1 = the first #convert) that
// ReemitBlock's header gate picks for a .dfm object of class AClassName: the
// first #convert whose FromType's bare tail matches, else the first #convert;
// 0 when the book has none.
function ConvertBlockFor(const ARules: TConversionRuleSet; const AClassName: string): Integer;
var
  R    : TConversionRule;
  Block: Integer;
begin
  Result:= 0;
  Block := 0;
  for R in ARules.Rules do
    if R.Kind = rkConvert then
    begin
      Inc(Block);
      if Result = 0 then Result:= Block; // the fallback: the first #convert
      if SameText(BareTypeTail(R.FromType), AClassName) then Exit(Block);
    end;
end;

// 1.26.3: a .dfm value as a reader sees it -- one simple quoted string
// ('abc', 'it''s') unquoted, anything else (identifiers, numbers, sets,
// #-coded or '+'-joined strings) trimmed and kept verbatim.
function DfmValueText(const ARaw: string): string;
const
  QUOTE = '''';
begin
  Result:= Trim(ARaw);
  if (Length(Result) >= 2) and (Result[1] = QUOTE) and (Result[Length(Result)] = QUOTE) and
     (not Result.Contains(QUOTE + '#')) and (not Result.Contains(QUOTE + ' +')) then
    Result:= StringReplace(Copy(Result, 2, Length(Result) - 2), QUOTE + QUOTE, QUOTE, [rfReplaceAll]);
end;

// 1.26.3: a #warn template expanded in ONE left-to-right pass -- '<value>',
// '<name>' (case-insensitive) and '{Prop}' (a valid dotted identifier; its
// value is AVals at Prop's index in ANames, '' when not listed) are replaced
// where they occur in the TEMPLATE, and the text substituted is never scanned
// again, so a value that itself contains '<name>' or '{X}' is reported as it
// is. Anything else is copied.
function ExpandWarnText(const ATemplate, AValue, AName: string;
  const ANames, AVals: TArray<string>): string;
const
  PH_VALUE = '<value>';
  PH_NAME  = '<name>';
var
  SB  : TStringBuilder;
  I   : Integer;
  Prop: string;

  // The brace placeholder starting at AAt: its name and its closing brace,
  // or False when the text there is not one.
  function BraceAt(AAt: Integer; out AName: string; out AClose: Integer): Boolean;
  begin
    AName := '';
    AClose:= 0;
    if ATemplate[AAt] <> '{' then Exit(False);
    AClose:= Pos('}', ATemplate, AAt + 1);
    if AClose = 0 then Exit(False);
    AName:= Copy(ATemplate, AAt + 1, AClose - AAt - 1);
    Result:= IsValidIdent(AName, True);
  end;

  function ValueOf(const AProp: string): string;
  begin
    Result:= '';
    for var K: Integer:= 0 to High(ANames) do
      if SameText(ANames[K], AProp) then Exit(AVals[K]);
  end;

begin
  SB:= TStringBuilder.Create;
  try
    I:= 1;
    while I <= Length(ATemplate) do
    begin
      var Close: Integer;
      if SameText(Copy(ATemplate, I, Length(PH_VALUE)), PH_VALUE) then
      begin
        SB.Append(AValue);
        Inc(I, Length(PH_VALUE));
      end
      else if SameText(Copy(ATemplate, I, Length(PH_NAME)), PH_NAME) then
      begin
        SB.Append(AName);
        Inc(I, Length(PH_NAME));
      end
      else if BraceAt(I, Prop, Close) then
      begin
        SB.Append(ValueOf(Prop));
        I:= Close + 1;
      end
      else
      begin
        SB.Append(ATemplate[I]);
        Inc(I);
      end;
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

// 1.26.1 (F1): the rules ONE #convert block runs -- the file-scope rules
// before the first #convert, the block's own rules, and every #convert,
// #mapping and #note line of the book (the header gate and owned-part check
// read every #convert, a #mapping is named and #apply'd from any block, and
// `#note owned:` marks a class, not a block). Until 1.26.0 the whole book ran
// in every block: BDE-to-FireDAC.rules' TDatabase `#ignore ReadOnly`
// suppressed the TTable and TAutoIncField `#link ... <- ReadOnly`, and the
// first #link of a path in the book won in every block.
function RulesOfBlock(const ARules: TConversionRuleSet; ABlock: Integer): TConversionRuleSet;
var
  R    : TConversionRule;
  Block: Integer;
  Kept : TList<TConversionRule>;
begin
  Result:= ARules;
  Block := 0;
  Kept  := TList<TConversionRule>.Create;
  try
    for R in ARules.Rules do
    begin
      if R.Kind = rkConvert then Inc(Block);
      if (Block = 0) or (Block = ABlock) or (R.Kind in [rkConvert, rkMapping, rkNote]) then
        Kept.Add(R);
    end;
    Result.Rules:= Kept.ToArray;
  finally
    Kept.Free;
  end;
end;

{ The re-emit itself (ReemitComponent's documented behaviour). ARules is the
  rule set THIS block runs -- already through WithoutUnreachableRules;
  AAllRules / AUnreachable are the whole book and its records, handed on
  unchanged when an owned part re-enters ReemitComponent for its own block. }
function ReemitBlock(const AFromBlock: string; const ARules: TConversionRuleSet;  // dl:ok cognitive-complexity@1e19, cyclomatic-complexity@c499, method-too-long@01d5, routine-nesting-depth@4566, data-clump@4566 -- SLZ-S07: cognitive-complexity measured 76 (max 65), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a); cyclomatic-complexity measured cyclomatic complexity 43 (max 30), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a); method-too-long measured 318 lines (max 250), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a); REVIEWED 2026-12-06 INTFIX-167 ITEM2: carried: the nested routines share ReemitBlock's locals and result; hoisting them is a refactor of its own, out of scope for a lint pass
  const AFrom, ATo: TClassRef; const ACastLib: TCastLib;
  const AAllRules: TConversionRuleSet; const AUnreachable: TArray<TUnreachablePath>): TReemitResult;
var
  FRoot, TRoot: TReemitDfmNode;
  R           : TConversionRule;
  HaveConvert : Boolean;
  ToType      : string;
  Created     : TArray<string>;
  Dropped     : TArray<string>;
  Ignored     : TArray<string>;
  { F paths a #mapping has consumed -- see IsConsumed / ApplyMappings. }
  ConsumedPaths: TArray<string>;
  { Values an enum cast could not translate. An OUTER local because the nested
    ApplyEnumCast cannot reach the function Result; folded into the report at
    the end with Created/Dropped/Ignored. }
  EnumUnmapped : TArray<TReemitEnumUnmapped>;
  { 1.27.0: what a value cast did -- folded in like EnumUnmapped. }
  ValueCasts   : TArray<TReemitValueCast>;
  { True when AFrom/ATo actually describe THIS block's class pair.
    HandleNested re-enters this function for an owned part with the PARENT's
    classes, and a default read from the wrong class is a wrong VALUE, not a
    missing one -- so every default-resolution path is gated on this. Declared
    here, ahead of the nested routines, because ResolveLeafValue reads it. }
  TreesDescribeThisBlock: Boolean;
  { True when the block re-opens an ANCESTOR's component (`inherited` /
    `inline` header, C8 N2, 1.26.0). Its sparse form means something else
    there: a property the block does not stream is INHERITED from the
    ancestor, not at its declared default -- so no default is resolved for it
    and no #default is written into it. }
  InheritedRoot: Boolean;

  // Find a #link whose FromPath equals AFromPath (the dotted lookup key -- a
  // top-level F property name, OR a 'SubObj.Leaf' path when the leaf lives
  // inside a nested F sub-object with no #convert of its own; see
  // HandleNested's moved-depth-inside-a-sub-object branch below).
  function FindLinkFor(const AFromPath: string; out AToPath: string): Boolean;
  var Q: TConversionRule;
  begin
    Result:= False;
    AToPath:= '';
    for Q in ARules.Rules do
      if (Q.Kind = rkLink) and (Q.GlyphExpr = '') and SameText(Q.FromPath, AFromPath) then
      begin
        AToPath:= Q.ToPath;
        Exit(True);
      end;
  end;

  { TYPE-IDENTITY CARRY (converter team's rule, 2026-09-16, taken verbatim):

      A #link dst <- src between class-typed properties carries the source's
      sub-leaves automatically WHEN the two property types are identical. When
      the types differ, it carries nothing implicitly and every dotted leaf must
      be named.

    Why that line and not "always carry": identity is the only case where the
    sub-surfaces are GUARANTEED to correspond. Font: TFont -> Font: TFont is the
    same class on both sides, so carrying Charset/Color/Height/Name/Style cannot
    be wrong. Non-identity is TdxSmartGlyph <- TPicture, where an auto-carried
    leaf would invent a target path that may not exist -- and a .dfm path that
    does not exist is how a form stops loading (c5534245, the same morning).
    keep-bytes-if-compatible already refuses to guess across a type boundary
    and asks the castlib's accepts list instead; this is that rule one level up.

    Their clause "or the destination type is an ancestor of the source type"
    is NOT implemented: this unit is pure and has no class graph, and the
    flattened property trees carry no ancestry. An ancestor-typed target still
    needs explicit leaves, exactly as today. Recorded in the run log as an
    assumption so it can be revisited when a caller can supply ancestry.

    Types are compared by BARE TAIL because BuildPropTree may spell one side
    qualified (Vcl.Graphics.TFont) and the other not; a cast-bearing #link is
    excluded because a cast is the author saying the types are NOT the same.
    Gated on TreesDescribeThisBlock: an owned-part recursion is handed the
    PARENT's trees, and an identity read off the wrong class is not identity. }
  function IdentityLinkFor(const AFromPrefix: string; out AToPrefix, AType: string;
    out ARuleLine: Integer): Boolean;
  var
    Q    : TConversionRule;
    SrcT : string;
    DstT : string;
  begin
    Result   := False;
    AToPrefix:= '';
    AType    := '';
    ARuleLine:= 0;
    if not TreesDescribeThisBlock then Exit;
    for Q in ARules.Rules do
    begin
      if (Q.Kind <> rkLink) or (Q.Cast <> '') or (Q.GlyphExpr <> '') or not SameText(Q.FromPath, AFromPrefix) then Continue;
      if Trim(Q.ToPath) = '???' then Exit(False);
      SrcT:= LeafTypeOf(AFrom, Q.FromPath);
      DstT:= LeafTypeOf(ATo, Q.ToPath);
      if (SrcT = '') or (DstT = '') then Exit(False);
      if not SameText(BareTypeTail(SrcT), BareTypeTail(DstT)) then Exit(False);
      AToPrefix:= Q.ToPath;
      AType    := BareTypeTail(SrcT);
      ARuleLine:= Q.LineNo;
      Exit(True);
    end;
  end;

  // The identity #link whose FromPath is the LONGEST proper prefix of ALeafPath
  // ('Font' for 'Font.Name'), with the remainder split off. Longest wins for the
  // same reason as ClassCastUnderPath: a book linking both Style and Style.Font
  // resolves the more specific rule.
  function CarryLinkFor(const ALeafPath: string; out AToPrefix, ARemainder, AType: string;
    out ARuleLine: Integer): Boolean;
  var
    DotAt: Integer;
    Prefix: string;
  begin
    Result    := False;
    AToPrefix := '';
    ARemainder:= '';
    AType     := '';
    ARuleLine := 0;
    DotAt:= Length(ALeafPath);
    while DotAt > 1 do
    begin
      Dec(DotAt);
      if ALeafPath[DotAt] <> '.' then Continue;
      Prefix:= Copy(ALeafPath, 1, DotAt - 1);
      if IdentityLinkFor(Prefix, AToPrefix, AType, ARuleLine) then
      begin
        ARemainder:= Copy(ALeafPath, DotAt + 1, MaxInt);
        Exit(True);
      end;
    end;
  end;

  // The ': CastName' suffix on the #link that FindLinkFor would pick, or ''.
  // Deliberately repeats FindLinkFor's search rather than widening its
  // signature: both take the FIRST rkLink matching the path, so they cannot
  // disagree about which rule they are describing.
  function LinkCastFor(const AFromPath: string; out ARuleLine: Integer): string;
  var Q: TConversionRule;
  begin
    Result:= '';
    ARuleLine:= 0;
    for Q in ARules.Rules do
      if (Q.Kind = rkLink) and SameText(Q.FromPath, AFromPath) then
      begin
        ARuleLine:= Q.LineNo;
        Exit(Q.Cast);
      end;
  end;

  // The CLASS cast named by a #link whose FromPath is a PREFIX of ALeafPath,
  // i.e. the rule links `Picture` and the .dfm leaf is `Picture.Data`.
  //
  // WHY A PREFIX SEARCH AND NOT LinkCastFor. LinkCastFor matches the path
  // EXACTLY, which is right for a scalar. A class-valued property streams its
  // payload on a nested leaf that carries no rule of its own, so an exact match
  // finds nothing and the leaf falls through to Dropped. That is precisely how
  // twenty buttons' image bytes went missing under a report that said
  // `20 instance(s) converted`.
  //
  // Longest prefix wins, so a book linking both `Picture` and `Picture.Sub`
  // resolves the more specific rule rather than whichever was declared first.
  function ClassCastUnderPath(const ALeafPath: string; out ADef: TCastDef;
    out AToPrefix, ARemainder: string): Boolean;
  var
    Q   : TConversionRule;
    Best: Integer;
    CD  : TCastDef;
  begin
    Result    := False;
    AToPrefix := '';
    ARemainder:= '';
    ADef      := Default(TCastDef);
    Best      := 0;
    for Q in ARules.Rules do
    begin
      if (Q.Kind <> rkLink) or (Q.Cast = '') or (Q.GlyphExpr <> '') or (Q.FromPath = '') then Continue;
      if Length(Q.FromPath) <= Best then Continue;
      if not SameText(Copy(ALeafPath, 1, Length(Q.FromPath) + 1), Q.FromPath + '.') then Continue;
      if FindClassCast(ACastLib, Q.Cast, CD) then
      begin
        ADef      := CD;
        AToPrefix := Q.ToPath;
        ARemainder:= Copy(ALeafPath, Length(Q.FromPath) + 2, MaxInt);
        Best      := Length(Q.FromPath);
        Result    := True;
      end;
    end;
  end;

  // Is AItem one of the comma-separated entries of AList, case-insensitively?
  //
  // Local rather than CastLib's Has, which is implementation-only there. Adding
  // it to that unit's interface would mean editing the converter team's file
  // while they have uncommitted work in it; this is four lines.
  function CompatHas(const AList, AItem: string): Boolean;
  var S: string;
  begin
    Result:= False;
    if (Trim(AList) = '') or (Trim(AItem) = '') then Exit;
    for S in AList.Split([',']) do
      if SameText(Trim(S), Trim(AItem)) then Exit(True);
  end;

  // The whitespace a binary value's hex lines start with, so a re-encoded
  // value keeps the block's layout; two spaces when the value is one line.
  function HexIndentOf(const AValueText: string): string;
  var
    Start: Integer;
    P    : Integer;
  begin
    Start:= Pos(#10, AValueText) + 1;
    if Start = 1 then Exit('  ');
    P:= Start;
    while (P <= Length(AValueText)) and CharInSet(AValueText[P], [' ', #9]) do Inc(P);
    Result:= Copy(AValueText, Start, P - Start);
  end;

  // The filer format a keep-bytes cast's target reads: declared by the castlib's
  // dfmdata, else the framing of its single yields class when that is a VCL graphic.
  function CastTargetFraming(const ACast: TCastDef; out AFraming: TGraphicDataFraming; out AWhy: string): Boolean;
  begin
    AWhy:= '';
    AFraming:= if Trim(ACast.DfmData) <> '' then ParseDataFraming(ACast.DfmData)
      else if Length(ACast.Yields) = 1 then GraphicClassFraming(ACast.Yields[0])
      else gdfUnknown;
    Result:= AFraming <> gdfUnknown;
    if Result then Exit;
    AWhy:= if Trim(ACast.DfmData) <> '' then
        Format('dfmdata "%s" is not a filer format (graphic, bitmap, metafile, picture)', [Trim(ACast.DfmData)])
      else
        Format('the filer format of the cast target (%s) is not known to the engine -- ' +
          'declare it with dfmdata graphic|bitmap|metafile|picture', [string.Join(', ', ACast.Yields)]);
  end;

  (* THE KEPT BYTES ARE TRANSFORMED BETWEEN FILER FORMATS, NOT COPIED (1.26.2).

     A graphic property streams its image inside its OWN class's framing (see
     TGraphicDataFraming in Convert.GlyphStrip): TPicture.Data is [len]
     class-name, then that graphic's framing -- `07 'TBitmap' 76080000 424D...`
     on VARINSP -- while TdxSmartGlyph, which does not override
     TGraphic.ReadData, reads the bare image file. 1.25.2 carried the TPicture
     bytes verbatim: every converted glyph parsed, and every one raised
     `Unsupported image format.` when read (20 of 20 on VARINSP).

     So the payload is unwrapped to the bare file, its format is checked against
     the cast's compat list, and it is re-framed for the TARGET -- by the
     castlib's `dfmdata` when given, else by the framing of the cast's single
     yields class when that is a VCL graphic. VCL framing is fixed knowledge and
     lives in the engine; a third-party target's is DECLARED in the castlib,
     because the engine cannot know whether a class it never read overrides
     ReadData. Every failure is a reason and nothing is carried: an unknown
     wrapper class, a size field that disagrees with its bytes, a format outside
     compat, a target framing nobody declared. Bytes that come out identical
     (same framing both sides) keep their value text verbatim. *)
  function TranscodeKeptBytes(const AValueText: string; const ACast: TCastDef;
    out ACarry, AWhy: string): Boolean;
  var
    Payload: TBytes;
    Image  : TBytes;
    Framed : TBytes;
    Fmt    : string;
    Wrapper: string;
    Framing: TGraphicDataFraming;
  begin
    Result:= False;
    ACarry:= '';
    Payload:= DecodeDfmHex(AValueText);
    if not UnwrapGraphicData(Payload, Image, Fmt, Wrapper, AWhy) then Exit;
    if not CompatHas(ACast.Compat, Fmt) then
    begin
      AWhy:= Format('payload format %s is not in the compat list (%s)',
        [Fmt, if Trim(ACast.Compat) <> '' then ACast.Compat else 'none declared']);
      Exit;
    end;
    if not CastTargetFraming(ACast, Framing, AWhy) then Exit;
    if not WrapGraphicData(Image, Fmt, Framing, Framed, AWhy) then Exit;
    ACarry:= if (Length(Framed) = Length(Payload)) and CompareMem(Pointer(Framed), Pointer(Payload), Length(Framed)) then AValueText else EncodeDfmHex(Framed, HexIndentOf(AValueText));
    Result:= True;
  end;

  // Translate AValue through the ENUM cast named by a #link's ': Cast' suffix.
  //
  // Returns the value to write. AWrite is False when the cast is an enum cast
  // that could not translate this value -- no `map` matched and no `else` --
  // and the caller must then write NOTHING and let the recorded remainder speak.
  // Copying the source member through would be worse than useless: the target
  // is a different enum type, so the name either is not a member of it (the form
  // fails to load) or happens to be one and quietly means something else.
  //
  // A cast name that is not an enum block is left alone: it is a CLASS cast,
  // whose realization is still editor-side, and the value passes through exactly
  // as it did before enum casts existed.
  function ApplyEnumCast(const AFromPath, AToPath, AValue: string;
    out AWrite: Boolean): string;
  var
    CastName: string;
    RuleLine: Integer;
    Def     : TEnumDef;
    Mapped  : string;
    Rec     : TReemitEnumUnmapped;
  begin
    AWrite:= True;
    Result:= AValue;
    CastName:= LinkCastFor(AFromPath, RuleLine);
    if CastName = '' then Exit;
    if not FindEnumCast(ACastLib, CastName, Def) then
    begin
      { 1.27.0: a VALUE cast (castlib `value`, StripDB) rewrites a string
        literal, and only when that changes it; a CLASS cast, or an unknown
        name, passes the value through as before }
      var VDef: TCastDef;
      var NewLit: string;
      if not FindClassCast(ACastLib, CastName, VDef) or (VDef.Value = '') then Exit;
      var VC: TReemitValueCast:= Default(TReemitValueCast);
      VC.CastName:= CastName;
      VC.FromPath:= AFromPath;
      VC.ToPath  := AToPath;
      VC.OldValue:= AValue;
      VC.RuleLine:= RuleLine;
      case ApplyValueCast(VDef, AValue, NewLit) of
        vcoChanged:
          begin
            VC.Changed := True;
            VC.NewValue:= NewLit;
            Result     := NewLit;
          end;
        vcoUnchanged: Exit;
      end;
      ValueCasts:= ValueCasts + [VC];
      Exit;
    end;
    if EnumCastValue(Def, AValue, Mapped) then Exit(Mapped);
    Rec:= Default(TReemitEnumUnmapped);
    Rec.CastName:= CastName;
    Rec.FromPath:= AFromPath;
    Rec.ToPath  := AToPath;
    Rec.Value   := AValue;
    Rec.RuleLine:= RuleLine;
    { Accumulated in an OUTER local, not Result.Report: inside a nested routine
      `Result` is this function's own string result. Folded in at the end
      alongside Created/Dropped/Ignored. }
    EnumUnmapped:= EnumUnmapped + [Rec];
    AWrite:= False;
    Result:= '';
  end;

  function IsIgnored(const AFromPath: string): Boolean;
  var Q: TConversionRule;
  begin
    Result:= False;
    for Q in ARules.Rules do
      if (Q.Kind = rkIgnore) and SameText(Q.FromPath, AFromPath) then Exit(True);
  end;

  function IsRemoved(const APropName: string): Boolean;
  var Q: TConversionRule;
  begin
    Result:= False;
    for Q in ARules.Rules do
      if (Q.Kind = rkRemove) and SameText(Q.PropName, APropName) then Exit(True);
  end;

  // True when a #mapping already consumed this F path. Checked in RemapLeaf
  // exactly like IsIgnored: the mapping has ALREADY written the T side, so
  // re-emitting the raw F leaf would either duplicate it or, worse, overwrite
  // the mapped value with the unmapped one.
  function IsConsumed(const AFromPath: string): Boolean;
  var S: string;
  begin
    Result:= False;
    for S in ConsumedPaths do
      if SameText(S, AFromPath) then Exit(True);
  end;

  // Resolve a dotted F path ('Style.Active.Mode') against the parsed F tree.
  // Returns the leaf's verbatim ValueText. A dnkSubObject yields '' (it has no
  // value of its own), so callers get True with an empty value -- present, but
  // not a scalar.
  function FindLeafValue(const ADottedPath: string; out AValue: string): Boolean;
  var
    Segs : TArray<string>;
    Node : TReemitDfmNode      ;
    i, j : Integer       ;
    Found: Boolean       ;
  begin
    Result:= False;
    AValue:= '';
    if (ADottedPath = '') or (not Assigned(FRoot)) then Exit;
    Segs:= ADottedPath.Split(['.']);
    Node:= FRoot;
    for i:= 0 to High(Segs) do
    begin
      { A class-typed sub-property streams as a DOTTED leaf name (Font.Size = 9)
        in a real .dfm, not as a nested object -- so the child that answers
        'Font.Size' may be ONE node named 'Font.Size' rather than 'Font' then
        'Size'. Try the remaining path as one name first; until 2026-09-16 only
        the segment walk ran, and every explicitly linked sub-leaf of a VCL form
        was reported absent from the block it was plainly in. }
      Found:= False;
      for j:= 0 to Node.Children.Count - 1 do
        if SameText(Node.Children[j].Name, string.Join('.', Segs, i, Length(Segs) - i)) then
        begin
          AValue:= Node.Children[j].ValueText;
          Exit(True);
        end;
      for j:= 0 to Node.Children.Count - 1 do
        if SameText(Node.Children[j].Name, Segs[i]) then
        begin
          Node := Node.Children[j];
          Found:= True;
          Break;
        end;
      if not Found then Exit(False);
    end;
    AValue:= Node.ValueText;
    Result:= True;
  end;

  // FindLeafValue, plus the SPARSE-.dfm fallback (D2): when the block does not
  // carry the leaf, the value is the one its declaration defaults to.
  //
  // A #when/#else matches a resolved default exactly as it matches a streamed
  // value -- that is the point, and the reason a mapping over an enum finally
  // fires on the enum's own default. Callers deliberately CANNOT tell the two
  // apart: the only case that must behave differently is a leaf that is absent
  // AND has no `default` clause, which is not "at its default" but UNKNOWN, and
  // that is exactly what a False result already means.
  function ResolveLeafValue(const ADottedPath: string; out AValue: string): Boolean;
  begin
    if FindLeafValue(ADottedPath, AValue) then Exit(True);
    { Same gate as step 4b: in the owned-part recursion AFrom describes the
      PARENT, so resolving a default from it would answer with another class's
      value. Falling back to "absent" there is correct -- it is what the engine
      did before D2, and it reports rather than invents. }
    if not TreesDescribeThisBlock then Exit(False);
    { C8 N2: absent from an inherited block means inherited, not defaulted }
    if InheritedRoot then Exit(False);
    Result:= LeafDefaultOf(AFrom, ADottedPath, AValue);
  end;

  // The filer format a stitched image is framed in for this link's target. A cast
  // must be a keep-bytes one that accepts bmp; a link with no cast keeps the
  // source's own framing, which is only right when the leaf types are identical.
  function GlyphTargetFraming(const ALink: TConversionRule; out AFraming: TGraphicDataFraming; out AWhy: string): Boolean;
  var
    CD  : TCastDef;
    SrcT: string;
  begin
    Result  := False;
    AFraming:= gdfUnknown;
    AWhy    := '';
    if ALink.Cast <> '' then
    begin
      if not FindClassCast(ACastLib, ALink.Cast, CD) then
        AWhy:= Format('cast %s is not in the cast library (give --castlib)', [ALink.Cast])
      else if not SameText(Trim(CD.Dfm), 'keep-bytes-if-compatible') then
        AWhy:= Format('cast %s has no dfm keep-bytes-if-compatible, so stitched bytes have no way to land', [ALink.Cast])
      else if not CompatHas(CD.Compat, FORMAT_BMP) then
        AWhy:= Format('cast %s does not accept bmp (compat: %s)', [ALink.Cast, CD.Compat])
      else
        Result:= CastTargetFraming(CD, AFraming, AWhy);
      Exit;
    end;
    SrcT:= LeafTypeOf(AFrom, ALink.FromPath);
    if (SrcT = '') or not SameText(BareTypeTail(SrcT), BareTypeTail(LeafTypeOf(ATo, ALink.ToPath))) then
    begin
      AWhy:= Format('no cast on the link and the leaf types differ (%s, %s)', [SrcT, LeafTypeOf(ATo, ALink.ToPath)]);
      Exit;
    end;
    AFraming:= GraphicClassFraming(SrcT);
    Result  := AFraming <> gdfUnknown;
    if not Result then AWhy:= Format('the filer format of %s is not known to the engine', [SrcT]);
  end;

  // The instance's actual glyph count through the class table. A count the block
  // does not stream is the declared default, except in an inherited block, where
  // it is inherited and so unknown: never guessed. The count leaf is consumed when
  // no #link names it, since a G[count] replaces it.
  function ReadGlyphCount(out AN: Integer; out AWhy: string): Boolean;
  var
    Row  : Integer;
    Rd   : TGlyphCountReader;
    Value: string;
    Dummy: string;
  begin
    Result:= False;
    AN    := 0;
    AWhy  := '';
    Row   := GlyphReaderIndexFor(AFrom);
    if Row < 0 then
    begin
      AWhy:= Format('no glyph-count reader for %s', [AFrom.QName]);
      Exit;
    end;
    Rd:= GlyphCountReaders[Row];
    case Rd.Kind of
      gckSingle: AN:= 1;
      gckFixed : AN:= Rd.Value;
      gckProperty:
      begin
        if FindLeafValue(Rd.PropName, Value) then
        begin
          AN:= StrToIntDef(Trim(Value), 0);
          if AN < 1 then
          begin
            AWhy:= Format('%s = %s is not a glyph count', [Rd.PropName, Trim(Value)]);
            Exit;
          end;
        end
        else if InheritedRoot then
        begin
          AWhy:= Format('%s is not streamed in this inherited block, so the count is the ancestor''s and unknown here', [Rd.PropName]);
          Exit;
        end
        else
          AN:= Rd.Value;
        if not FindLinkFor(Rd.PropName, Dummy) then ConsumedPaths:= ConsumedPaths + [Rd.PropName];
      end;
    end;
    Result:= True;
  end;

  // One image G-link on this instance (grammar section 6). Writes the image and its
  // G[count] leaves, or reports a to-do kind and writes neither; never carries whole.
  procedure RealiseGlyphLink(const ALink: TConversionRule; const AExpr: TGlyphExpr);
  var
    Outcome  : TReemitGlyph;
    DataPath : string;
    ValueText: string;
    Image    : TBytes;
    Stitched : TBytes;
    Framed   : TBytes;
    Fmt      : string;
    Wrapper  : string;
    Why      : string;
    Sel      : TGlyphSelection;
    Framing  : TGraphicDataFraming;
    Check    : TGlyphStripFailure;
    Q        : TConversionRule;
    QExpr    : TGlyphExpr;

    procedure Fail(const AKind, AReason: string);
    begin
      Outcome.Kind   := AKind;
      Outcome.Message:= Format('%s: %s -> %s: %s (rule line %d)', [AKind, ALink.FromPath, ALink.ToPath, AReason, ALink.LineNo]);
      Result.Report.Glyphs:= Result.Report.Glyphs + [Outcome];
    end;

    function DroppedText: string;
    var
      Names: TArray<string>;
      Slot : Integer;
    begin
      Result:= '';
      if Length(Sel.Dropped) = 0 then Exit;
      Names:= nil;
      for Slot in Sel.Dropped do Names:= Names + [IntToStr(Slot)];
      Result:= Format(' (%s %s dropped by rule line %d)',
        [if Length(Names) = 1 then 'slot' else 'slots', string.Join(', ', Names), ALink.LineNo]);
    end;

    // The count, then the image, then whether it divides by the count. The count
    // comes first: reading it is what consumes the source's count leaf, and a to-do
    // outcome must not report that leaf dropped as well.
    function ReadStrip: Boolean;
    begin
      Check:= gsfFormat;
      if not ReadGlyphCount(Outcome.SourceN, Why) or
         not UnwrapGraphicData(DecodeDfmHex(ValueText), Image, Fmt, Wrapper, Why) then Exit(False);
      if not SameText(Fmt, FORMAT_BMP) then
      begin
        Why:= Format('a %s image is not a strip', [Fmt]);
        Exit(False);
      end;
      Check := CheckBitmapStrip(Image, Outcome.SourceN, Why);
      Result:= Check = gsfNone;
    end;

  begin
    DataPath:= ALink.FromPath + GLYPH_DATA_LEAF;
    if not FindLeafValue(DataPath, ValueText) then Exit; // an empty source glyph is not an error (ruled)
    ConsumedPaths:= ConsumedPaths + [DataPath];
    Outcome         := Default(TReemitGlyph);
    Outcome.FromPath:= ALink.FromPath;
    Outcome.ToPath  := ALink.ToPath;
    Outcome.RuleLine:= ALink.LineNo;
    if not ReadStrip then
    begin
      Fail(if Check = gsfNotAStrip then GLYPH_NOT_A_STRIP else GLYPH_FORMAT_UNSUPPORTED, Why);
      Exit;
    end;
    if not SelectGlyphAlternative(AExpr, Outcome.SourceN, Sel) then
    begin
      Fail(GLYPH_NO_ALTERNATIVE, Format('N=%d matches no alternative of "%s"', [Outcome.SourceN, AExpr.Text]));
      Exit;
    end;
    Outcome.Alternative := Sel.Text;
    Outcome.DroppedSlots:= Sel.Dropped;
    if not GlyphTargetFraming(ALink, Framing, Why) or
       not StitchBitmapSlots(Image, Outcome.SourceN, Sel.Slots, Stitched, Why) or
       not WrapGraphicData(Stitched, Fmt, Framing, Framed, Why) then
    begin
      Fail(GLYPH_FORMAT_UNSUPPORTED, Why);
      Exit;
    end;
    PlaceAtPath(TRoot, ALink.ToPath + GLYPH_DATA_LEAF, EncodeDfmHex(Framed, HexIndentOf(ValueText)), dnkBinary, Created);
    { G[count] AFTER its image leaf whatever the source order: NumGlyphs is declared
      "after picture!", order-dependent at stream time. The number is the chosen
      alternative's SLOTS: grammar table 3.4 gives G[*/4] a count of 4. }
    for Q in ARules.Rules do
      if (Q.Kind = rkLink) and (Q.GlyphExpr <> '') and SameText(Q.FromPath, ALink.FromPath) and
         (Length(ParseGlyphExpr(Q.GlyphExpr, QExpr)) = 0) and IsGlyphCountExpr(QExpr) then
        PlaceAtPath(TRoot, Q.ToPath, IntToStr(Length(Sel.Slots)), dnkScalar, Created);
    Outcome.Kind   := GLYPH_STITCHED;
    Outcome.Message:= Format('%s: %s N=%d -> %s %s%s',
      [GLYPH_STITCHED, ALink.FromPath, Outcome.SourceN, ALink.ToPath, Sel.Text, DroppedText]);
    Result.Report.Glyphs:= Result.Report.Glyphs + [Outcome];
  end;

  // Step 3c. An owned-part recursion has the parent's classes, so nothing is
  // stitched there: the leaf reaches RemapLeaf, and is reported dropped.
  procedure RealiseGlyphLinks;
  var
    Q   : TConversionRule;
    Expr: TGlyphExpr;
  begin
    if not TreesDescribeThisBlock then Exit;
    for Q in ARules.Rules do
      if (Q.Kind = rkLink) and (Q.GlyphExpr <> '') and (Length(ParseGlyphExpr(Q.GlyphExpr, Expr)) = 0) and
         not IsGlyphCountExpr(Expr) then
        RealiseGlyphLink(Q, Expr);
  end;

  // True when ANY #link/#ignore/#remove rule's FromPath/PropName references a
  // dotted path under APrefix + '.' (e.g. prefix 'Font' matches 'Font.Size').
  // Used by HandleNested to recognize a nested F sub-object (no #convert of its
  // own) whose CHILDREN are individually redirected by moved-depth #link rules,
  // as opposed to an ordinary contained child that must be copied verbatim.
  function HasDeepRuleUnder(const APrefix: string): Boolean;
  var
    Q     : TConversionRule;
    DotPfx: string;
  begin
    Result:= False;
    DotPfx:= APrefix + '.';
    for Q in ARules.Rules do
    begin
      case Q.Kind of
        rkLink  : if (Length(Q.FromPath) > Length(DotPfx)) and SameText(Copy(Q.FromPath, 1, Length(DotPfx)), DotPfx) then Exit(True);
        rkIgnore: if (Length(Q.FromPath) > Length(DotPfx)) and SameText(Copy(Q.FromPath, 1, Length(DotPfx)), DotPfx) then Exit(True);
        rkRemove: if (Length(Q.PropName) > Length(DotPfx)) and SameText(Copy(Q.PropName, 1, Length(DotPfx)), DotPfx) then Exit(True);
      end;
    end;
  end;

  // NOTE (Controller decision 1): there is NO IsDefaultValued check. DFM only
  // serializes NON-default values, so every property PRESENT in the F block is a
  // developer-set value that MUST be carried. An unmapped present property with
  // no rule is therefore a genuine potential loss -> Dropped (WARN), never a
  // silent default-drop.
  //
  // DEFAULT OVERLAY -- CLOSED, and NOT the way this seam predicted.
  //
  // This said Batch 2a-0 would teach the INDEXER to capture `default`
  // specifiers, after which the caller would inject synthetic leaves before
  // this loop. Neither happened, and neither was needed: BuildPropTree resolves
  // the clause at QUERY time from the declaring line (no extraction change, so
  // no DRAGLINT_EXTRACTOR_VERSION bump, which would re-parse every database),
  // and the values are carried by step 4b AFTER this loop rather than injected
  // before it -- so a STREAMED value always outranks a resolved default without
  // needing a precedence rule.
  //
  // This loop is therefore still correct as written: it sees only what is in
  // the DFM, which is exactly its job.

  // AFromPath is the dotted RULE-LOOKUP key ('Caption' for a top-level leaf,
  // 'Font.Size' for a leaf one level inside a moved-depth F sub-object); ALeaf
  // supplies the actual DFM Kind/ValueText and its bare Name for report text.
  { -- #mapping / #apply -------------------------------------------------------

    A #mapping is a named, reusable conditional value map, authored as THREE
    FLAT SIBLING line forms tied together only by its name:

      #mapping M from <EnumType> to <Class>[, ...]      (declaration)
      #mapping M #when <Path> = <Value> -> <ToPath> = <V>[, ...]
      #mapping M #else                  -> <ToPath> = <V>[, ...]

    and requested by '#apply M'. This pass runs BEFORE the step-4 leaf loop, not
    after: RemapLeaf would otherwise already have recorded the source leaf as
    Dropped, and a leaf cannot be un-dropped. }

  // Is this #apply in scope for THIS block? Scope is the nearest PRECEDING
  // #convert by line number: the apply belongs to that block, so it fires only
  // when that #convert's From type is this block's class. An #apply with no
  // preceding #convert at all is file-scope and applies to every block.
  // Bare-tail compare, for the same reason the #convert gate uses it: a rule may
  // write 'LibA.TSrcBtn' while the .dfm class token is always bare.
  function ApplyInScope(const AApply: TConversionRule): Boolean;
  var
    Q       : TConversionRule;
    BestLine: Integer        ;
    BestFrom: string         ;
  begin
    BestLine:= -1;
    BestFrom:= '';
    for Q in ARules.Rules do
      if (Q.Kind = rkConvert) and (Q.LineNo <= AApply.LineNo) and (Q.LineNo > BestLine) then
      begin
        BestLine:= Q.LineNo;
        BestFrom:= Q.FromType;
      end;
    if BestLine < 0 then Exit(True); { file-scope }
    Result:= SameText(BareTypeTail(BestFrom), FRoot.ClassName_);
  end;

  // Write one branch's assignments into the T tree. '???' is the scaffolder's
  // explicit-unfilled stub and is skipped here exactly as #default skips it.
  procedure ApplySets(const ASets: TArray<TMappingSetPair>);
  var SP: TMappingSetPair;
  begin
    for SP in ASets do
    begin
      if (SP.ToPath = '') or (Trim(SP.ToPath) = '???') then Continue;
      PlaceAtPath(TRoot, SP.ToPath, SP.Value, dnkScalar, Created);
    end;
  end;

  // Evaluate one applied mapping against this block.
  procedure EvaluateMapping(const AApply: TConversionRule);
  var
    Q       : TConversionRule ;
    ElseRule: TConversionRule ;
    SrcPath : string          ;
    LeafVal : string          ;
    Matched : Boolean         ;
    HaveElse: Boolean         ;
    NA      : TReemitNotApplied;
  begin
    SrcPath := '';
    Matched := False;
    HaveElse:= False;
    ElseRule:= Default(TConversionRule);

    { FIRST #when WINS -- branches are evaluated in source order and the search
      stops at the first match, so an author can order specific before general. }
    for Q in ARules.Rules do
    begin
      if (Q.Kind <> rkMapping) or (not SameText(Q.MapName, AApply.MapName)) then Continue;
      if Q.IsElse then
      begin
        ElseRule:= Q;
        HaveElse:= True;
        Continue;
      end;
      if Q.WhenFrom = '' then Continue; { the declaration line carries no condition }
      if SrcPath = '' then SrcPath:= Q.WhenFrom;
      if Matched then Continue;
      { D2: an ABSENT leaf resolves to its declared default before matching, so
        a #when written against an enum's own default finally fires. }
      if ResolveLeafValue(Q.WhenFrom, LeafVal) and
         SameText(Trim(LeafVal), Trim(Q.WhenValue)) then
      begin
        ApplySets(Q.Sets);
        ConsumedPaths:= ConsumedPaths + [Q.WhenFrom];
        Matched:= True;
      end;
    end;
    if Matched then Exit;

    { A declaration-only mapping (no #when at all) has no source path, so there
      is nothing to evaluate and nothing to report. }
    if SrcPath = '' then Exit;

    if not ResolveLeafValue(SrcPath, LeafVal) then
    begin
      { C8 N2: an inherited block that does not stream the source leaves the
        ancestor's mapped value in force -- nothing to map, nothing to say }
      if InheritedRoot then Exit;
      { UNKNOWN source: absent from the block AND with no `default` clause to
        resolve it to, so the property is always streamed and its absence really
        does mean "the form never set it". Informational, NOT remainder -- and
        the reason #else stays gated on this: firing #else here would invent a T
        value out of nothing.

        D2 NARROWED this. It used to fire for every absent leaf, which was wrong
        for the common case: a SPARSE .dfm omits a property sitting at its
        declared default, so most absent leaves DO have a value and now resolve
        to it above. What is left is the genuinely unknown remainder. }
      Result.Report.MappingNotes:= Result.Report.MappingNotes +
        [Format('mapping %s: source path %s is not in this block and its declaration has no default clause -- nothing to map',
          [AApply.MapName, SrcPath])];
      Exit;
    end;

    if HaveElse and (Length(ElseRule.Sets) > 0) then
    begin
      ApplySets(ElseRule.Sets);
      ConsumedPaths:= ConsumedPaths + [SrcPath];
      Exit;
    end;

    { Present, unmatched, no #else -- REMAINDER. The value is still in the F DFM
      and the operator asked for it to be mapped. }
    NA.MapName := AApply.MapName;
    NA.RuleLine:= AApply.LineNo;
    NA.Path    := SrcPath;
    NA.Value   := LeafVal;
    Result.Report.NotApplied:= Result.Report.NotApplied + [NA];
  end;

  procedure ApplyMappings;
  var Q: TConversionRule;
  begin
    for Q in ARules.Rules do
      if (Q.Kind = rkApply) and (Q.MapName <> '') and ApplyInScope(Q) then
        EvaluateMapping(Q);
  end;

  // 1.25.1 (DMREADINGS: 14 collections, 709 items gone without a word). A
  // collection streams as ONE leaf (`FieldDefs = < item ... end>`), so a book
  // that links its ITEM members -- `#link FieldDefs.Items.Name <-
  // FieldDefs.Items.Name` -- named a path no leaf ever has: the links were
  // dead, and an `#ignore FieldDefs` beside them (BDE-to-FireDAC.rules' TTable
  // block has both) dropped the collection with no report line at all.
  //
  // Item links are the more specific rule, so they decide, ahead of #ignore:
  // when every #link under `AFromPath.` is an identity link and the To type
  // has the property with the SAME collection type (resolved through the
  // index), the collection is carried verbatim and said so (Relocated). When
  // they cannot be honoured -- a renaming item link, or another collection
  // type on T -- it is NOT carried: a Mismatched note says why and it is
  // counted as Dropped, #ignore or not. AHandled: the leaf was dealt with.
  procedure CarryCollectionByItemLinks(const ALeaf: TReemitDfmNode; const AFromPath: string; out AHandled: Boolean);
  var
    Q        : TConversionRule;
    Lines    : string;
    Renames  : Boolean;
    SrcType    : string;
    DstType    : string;
  begin
    AHandled:= False;
    Lines  := '';
    Renames:= False;
    if ALeaf.Kind <> dnkCollection then Exit;
    for Q in ARules.Rules do
      if (Q.Kind = rkLink) and Q.FromPath.StartsWith(AFromPath + '.', True) then
      begin
        Lines:= Lines + (if Lines = '' then '' else ', ') + IntToStr(Q.LineNo);
        if not SameText(Q.FromPath, Q.ToPath) then Renames:= True;
      end;
    if Lines = '' then Exit;
    SrcType:= LeafTypeOf(AFrom, AFromPath);
    DstType:= LeafTypeOf(ATo, AFromPath);
    if Renames or (SrcType = '') or not SameText(SrcType, DstType) then
    begin
      Result.Report.Mismatched:= Result.Report.Mismatched +
        [Format('collection %s: #link %s.* at line(s) %s cannot carry it (%s) -- NOT carried, %d item(s)',
          [AFromPath, AFromPath, Lines,
           (if Renames then 'an item link renames a member'
            else Format('F type %s, T type %s', [if SrcType <> '' then SrcType else '?', if DstType <> '' then DstType else 'none'])),
           CountCollectionItems(ALeaf.ValueText)])];
      { and counted as dropped -- the unlinked warning and json unlinked[] --
        even under an #ignore: the item links say the book wanted it kept }
      Dropped := Dropped + [AFromPath];
      AHandled:= True;
      Exit;
    end;
    PlaceAtPath(TRoot, AFromPath, ALeaf.ValueText, dnkCollection, Created);
    Result.Report.Relocated:= Result.Report.Relocated +
      [Format('collection %s carried, items unchanged (#link %s.* at line(s) %s; %d item(s))',
        [AFromPath, AFromPath, Lines, CountCollectionItems(ALeaf.ValueText)])];
    AHandled:= True;
  end;

  // 1.26.1 (F2): True when the TARGET class redeclares the default of an
  // inherited property more derived than the declaration the source's default
  // comes from -- TFDAutoIncField's `property AutoGenerateValue default
  // arAutoInc` over Data.DB.TField's `default arNone`, which TAutoIncField
  // only inherits. The most-derived declaration wins: writing the shared
  // ancestor's value would switch the target's own behaviour off. A default
  // the source class redeclared itself is the source's real value and is
  // written as before (its declaring class is not in the target's chain), as
  // is one both sides share. Top-level identity-named paths only: a dotted
  // path's declaration belongs to a sub-object, not to the target's chain.
  function TargetRedeclaresDefault(const AFromPath, AToPath: string): Boolean;
  var NS, NT: TPropNode;
  begin
    Result:= False;
    if (AToPath.Contains('.')) or not SameText(AFromPath, AToPath) then Exit;
    if not (AFrom.ResolvePath(AFromPath, psDfm, NS) and ATo.ResolvePath(AToPath, psDfm, NT)) then Exit;
    if not NT.HasDefault or (NS.DeclaredIn = '') or SameText(NS.DeclaredIn, NT.DeclaredIn) then Exit;
    Result:= ATo.DescendsFrom(NS.DeclaredIn);
  end;

  // 1.26.1 (F4): `ParamData = < item ... end>` is how TQuery / TStoredProc
  // (and FireDAC's TFDQuery / TFDStoredProc / TFDCommand) stream `Params`:
  // a DefineProperties pseudo-property, never a published one, so no #link
  // can name it and every query lost its parameters. It is carried under the
  // same name, each item member mapped through the block's `#link
  // Params.Items.<X>` (an #ignore of one accepts its drop), else kept when the
  // target's Params item publishes the same member with the same type, else
  // NOT carried and reported item by item. A target with no Params property
  // gets nothing, and the collection counts as dropped.
  procedure CarryParamData(const ALeaf: TReemitDfmNode);
  const
    ITEMS_PFX = 'Params.Items.';
  type
    TItemProp = record
      Name : string;
      Lines: TArray<string>;
    end;
  var
    SrcLines  : TArray<string>;
    Kept      : TStringBuilder;
    Props     : TArray<TItemProp>;
    PropIndent: Integer;
    ItemNo    : Integer;
    Carried   : Integer;
    Dropped1  : Integer;
    LinkLines : string;
    L, T      : string;

    function IndentOf(const S: string): Integer;
    begin
      Result:= 0;
      while (Result < Length(S)) and (S[Result + 1] = ' ') do Inc(Result);
    end;

    function PropNameOf(const S: string): string;
    var
      K : Integer;
      St: string;
    begin
      Result:= '';
      St:= TrimLeft(S);
      K:= 1;
      while (K <= Length(St)) and CharInSet(St[K], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do Inc(K);
      if (K > 1) and (Trim(Copy(St, K, MaxInt)).StartsWith('=')) then Result:= Copy(St, 1, K - 1);
    end;

    procedure FlushItem;
    var
      P       : TItemProp;
      ToName  : string;
      Why     : string;
      ToPath  : string;
      ItemName: string;
      SrcType : string;
      DstType : string;
      First   : string;
    begin
      ItemName:= '';
      for P in Props do
        if SameText(P.Name, 'Name') then ItemName:= Trim(Copy(TrimLeft(P.Lines[0]), Length(P.Name) + 1, MaxInt)).TrimLeft(['=', ' ']).Trim(['''']);
      for P in Props do
      begin
        ToName:= '';
        Why   := '';
        if IsIgnored(ITEMS_PFX + P.Name) then
        begin
          Ignored:= Ignored + ['ParamData.Items.' + P.Name];
          Continue;
        end;
        if FindLinkFor(ITEMS_PFX + P.Name, ToPath) then
        begin
          var LinkLine: Integer;
          if LinkCastFor(ITEMS_PFX + P.Name, LinkLine) <> '' then
            Why:= Format('#link at line %d has a cast, which is not applied inside a collection', [LinkLine])
          else if ToPath.StartsWith(ITEMS_PFX, True) and (Pos('.', Copy(ToPath, Length(ITEMS_PFX) + 1, MaxInt)) = 0) then
          begin
            ToName:= Copy(ToPath, Length(ITEMS_PFX) + 1, MaxInt);
            if not LinkLines.Contains(IntToStr(LinkLine)) then
              LinkLines:= LinkLines + (if LinkLines = '' then '' else ', ') + IntToStr(LinkLine);
          end
          else
            Why:= Format('#link at line %d targets %s, not a Params item member', [LinkLine, ToPath]);
        end
        else
        begin
          SrcType:= LeafTypeOf(AFrom, ITEMS_PFX + P.Name);
          DstType:= LeafTypeOf(ATo, ITEMS_PFX + P.Name);
          if DstType = '' then
            Why:= Format('the %s Params item has no %s', [ATo.RootType, P.Name])
          else if (SrcType = '') or not SameText(BareTypeTail(SrcType), BareTypeTail(DstType)) then
            Why:= Format('F type %s, T type %s', [if SrcType <> '' then SrcType else '?', DstType])
          else
            ToName:= P.Name;
        end;
        if ToName = '' then
        begin
          First:= Trim(P.Lines[0]);
          Result.Report.Mismatched:= Result.Report.Mismatched +
            [Format('ParamData item %d (%s): %s not carried -- %s', [ItemNo, ItemName, First, Why])];
          Inc(Dropped1);
          Continue;
        end;
        { the member's first line, renamed when a #link renames it }
        First:= P.Lines[0];
        Kept.Append(Copy(First, 1, IndentOf(First))).Append(ToName)
            .Append(Copy(TrimLeft(First), Length(P.Name) + 1, MaxInt)).Append(#13#10);
        for var K: Integer:= 1 to High(P.Lines) do Kept.Append(P.Lines[K]).Append(#13#10);
        Inc(Carried);
      end;
      Props:= nil;
    end;

  begin
    if LeafTypeOf(ATo, 'Params') = '' then
    begin
      Result.Report.Mismatched:= Result.Report.Mismatched +
        [Format('collection ParamData: %s has no Params property -- NOT carried, %d item(s)',
          [ATo.RootType, CountCollectionItems(ALeaf.ValueText)])];
      Dropped:= Dropped + ['ParamData'];
      Exit;
    end;
    SrcLines  := ALeaf.ValueText.Replace(#13#10, #10).Split([#10]);
    if Length(SrcLines) < 2 then { `<>`: nothing to map }
    begin
      PlaceAtPath(TRoot, 'ParamData', ALeaf.ValueText, dnkCollection, Created);
      Exit;
    end;
    Props     := nil;
    PropIndent:= -1;
    ItemNo    := 0;
    Carried   := 0;
    Dropped1  := 0;
    LinkLines := '';
    Kept:= TStringBuilder.Create;
    try
      for var I: Integer:= 0 to High(SrcLines) do
      begin
        L:= SrcLines[I];
        T:= Trim(L);
        if I = 0 then
        begin
          Kept.Append(L).Append(#13#10); { '<' -- Delphi writes the items on their own lines }
          Continue;
        end;
        if SameText(T, KW_ITEM) then
        begin
          Inc(ItemNo);
          Kept.Append(L).Append(#13#10);
          Continue;
        end;
        if T.StartsWith('end', True) and ((PropIndent < 0) or (IndentOf(L) < PropIndent)) then
        begin
          FlushItem;
          Kept.Append(L);
          if I < High(SrcLines) then Kept.Append(#13#10);
          Continue;
        end;
        if PropIndent < 0 then PropIndent:= IndentOf(L);
        if (IndentOf(L) = PropIndent) and (PropNameOf(L) <> '') then
        begin
          var NP: TItemProp;
          NP.Name := PropNameOf(L);
          NP.Lines:= [L];
          Props:= Props + [NP];
        end
        else if Length(Props) > 0 then
          Props[High(Props)].Lines:= Props[High(Props)].Lines + [L]
        else
          Kept.Append(L).Append(#13#10);
      end;
      PlaceAtPath(TRoot, 'ParamData', Kept.ToString, dnkCollection, Created);
    finally
      Kept.Free;
    end;
    Result.Report.Relocated:= Result.Report.Relocated +
      [Format('collection ParamData carried (%d item(s), %d member(s) carried, %d not carried%s)',
        [ItemNo, Carried, Dropped1, if LinkLines <> '' then '; #link Params.Items.* at line(s) ' + LinkLines else ''])];
  end;

  procedure RemapLeaf(const ALeaf: TReemitDfmNode; const AFromPath: string);  // dl:ok too-many-exit-points@00d2 -- REVIEWED 2026-11-22 SLZ-S07: too-many-exit-points measured 15 Exit statements (max 5), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
  var
    ToPath : string;
    Carried: Boolean;
  begin
    if IsRemoved(AFromPath) then Exit; // #remove: ensure absent from T
    if IsConsumed(AFromPath) then Exit; // a #mapping already wrote the T side
    if not FindLinkFor(AFromPath, ToPath) then
    begin
      CarryCollectionByItemLinks(ALeaf, AFromPath, Carried);
      if Carried then Exit;
    end;
    if IsIgnored(AFromPath) then
    begin
      Ignored:= Ignored + [AFromPath];
      Exit;
    end;
    if FindLinkFor(AFromPath, ToPath) then
    begin
      if Trim(ToPath) = '???' then
      begin
        Result.Report.Stubs:= Result.Report.Stubs + [Format('unfilled ToPath (???) for %s', [AFromPath])];
        Exit;
      end;
      if ALeaf.Kind = dnkCollection then
      begin
        // Collection relocate-keep-items: move the whole collection verbatim.
        PlaceAtPath(TRoot, ToPath, ALeaf.ValueText, dnkCollection, Created);
        Result.Report.Relocated:= Result.Report.Relocated +
          [Format('collection %s relocated to %s, items unchanged', [AFromPath, ToPath])];
        Exit;
      end;
      if ALeaf.Kind = dnkBinary then
      begin
        // Copy a binary/complex value only when F and T leaf types resolve to the
        // same type; else WARN and do not copy (cross-type conversion is the
        // interpreter stage, deferred past 2a).
        var FType: string; var TType: string;
        FType:= LeafTypeOf(AFrom, AFromPath);
        TType:= LeafTypeOf(ATo, ToPath);
        if (FType <> '') and (TType <> '') and (not SameText(FType, TType)) then
        begin
          Result.Report.Mismatched:= Result.Report.Mismatched +
            [Format('%s: F type %s != T type %s (binary not copied)', [AFromPath, FType, TType])];
          Exit;
        end;
        PlaceAtPath(TRoot, ToPath, ALeaf.ValueText, dnkBinary, Created);
        Exit;
      end;
      { An ENUM cast named by this #link's ': Cast' suffix translates the VALUE.
        Until now the suffix was parsed, validated and then ignored on the DFM
        side, so `#link Mode2 <- Mode : ButtonLayout` copied the source member
        name into a target of a DIFFERENT enum type. }
      var CastWrite: Boolean;
      var CastVal: string;
      CastVal:= ApplyEnumCast(AFromPath, ToPath, ALeaf.ValueText, CastWrite);
      if not CastWrite then Exit; // untranslatable; recorded as remainder
      PlaceAtPath(TRoot, ToPath, CastVal, ALeaf.Kind, Created);
      Exit;
    end;
    { TYPE-IDENTITY CARRY -- see IdentityLinkFor. Sits AFTER the explicit-link
      block above, which is what makes "an explicit leaf link always wins over
      a carried one" true by position rather than by a precedence table: a leaf
      with its own #link, #ignore or #remove has already left this routine.
      Under identity the leaf's own type is the same on both sides, so a binary
      payload (Picture.Data under TPicture <- TPicture) is carried verbatim
      without the keep-bytes format sniff -- same streaming class, same bytes. }
    var CarryTo  : string;
    var CarryRem : string;
    var CarryType: string;
    var CarryLine: Integer;
    if CarryLinkFor(AFromPath, CarryTo, CarryRem, CarryType, CarryLine) then
    begin
      PlaceAtPath(TRoot, CarryTo + '.' + CarryRem, ALeaf.ValueText, ALeaf.Kind, Created);
      var CarriedRec: TReemitCarried;
      CarriedRec.FromPath:= AFromPath;
      CarriedRec.ToPath  := CarryTo + '.' + CarryRem;
      CarriedRec.RuleLine:= CarryLine;
      CarriedRec.TypeName:= CarryType;
      Result.Report.Carried:= Result.Report.Carried + [CarriedRec];
      Exit;
    end;

    (* KEEP-BYTES-IF-COMPATIBLE, before the leaf is given up as dropped.

       A class-valued property streams its payload on a nested leaf that carries
       no rule of its own, so it reaches here even though its PARENT is linked.
       A cast whose dfm verb is keep-bytes-if-compatible says: carry the IMAGE to
       the matching path under the target, provided its format is one the target
       accepts -- re-framed for the target's filer format (TranscodeKeptBytes),
       never pixel-re-encoded.

       THREE OUTCOMES AGAIN, and none of them silent:
         - unwrapped, format in compat, target framing known -> carried.
           PlaceAtPath records it in Created, so it is reported rather than
           merely happening.
         - any of those three not so -> the reason and the cast's own todo, into
           Mismatched (WARN). NOT carried and NOT quietly dropped: a wrong image
           is worse than an absent one the operator was told about.
         - no cast, or a different dfm verb -> falls through to Dropped, exactly
           as before. *)
    if ALeaf.Kind = dnkBinary then
    begin
      var CastDef  : TCastDef;
      var ToPrefix : string;
      var Remainder: string;
      if ClassCastUnderPath(AFromPath, CastDef, ToPrefix, Remainder)
         and SameText(Trim(CastDef.Dfm), 'keep-bytes-if-compatible')
         and (ToPrefix <> '') and (Remainder <> '') then
      begin
        var Carry: string;
        var Why  : string;
        if TranscodeKeptBytes(ALeaf.ValueText, CastDef, Carry, Why) then
        begin
          PlaceAtPath(TRoot, ToPrefix + '.' + Remainder, Carry, dnkBinary, Created);
          Exit;
        end;
        { The cast's own todo is written for the operator, so its placeholders
          are substituted here too. Emitting a raw placeholder would hand the
          reader the template instead of the instruction. }
        var TodoText: string:= StringReplace(CastDef.Todo, '{src}', AFromPath, [rfReplaceAll]);
        TodoText:= StringReplace(TodoText, '{dst}', ToPrefix + '.' + Remainder, [rfReplaceAll]);
        Result.Report.Mismatched:= Result.Report.Mismatched +
          [Format('%s: %s for cast %s -- bytes NOT carried. %s', [AFromPath, Why, CastDef.Name, TodoText])];
        Exit;
      end;
    end;

    { 1.26.1 (F6): designer position. On a non-visual component `Left` / `Top`
      are not published properties but TComponent.DefineProperties' DesignInfo
      pseudo-properties, so no rule can name them; on a control they are
      published under the same names. Only the PSEUDO-property is carried here:
      when the F class publishes Left/Top (a control) they are ordinary
      properties the rules decide, so an unlinked one stays dropped and
      reported. The same name loads on any TComponent target. A rule of this
      block that names them has already left this routine. Gated on
      TreesDescribeThisBlock: in an owned-part pass AFrom is the parent. }
    if (SameText(AFromPath, 'Left') or SameText(AFromPath, 'Top')) and
       not (TreesDescribeThisBlock and (LeafTypeOf(AFrom, AFromPath) <> '')) then
    begin
      PlaceAtPath(TRoot, AFromPath, ALeaf.ValueText, ALeaf.Kind, Created);
      Exit;
    end;
    if SameText(AFromPath, 'ParamData') and (ALeaf.Kind = dnkCollection) then
    begin
      CarryParamData(ALeaf);
      Exit;
    end;

    // UNMAPPED + present in the DFM == non-default -> genuine potential loss.
    Dropped:= Dropped + [AFromPath];
  end;

  // Recurse into a moved-depth F sub-object's children (see HandleNested),
  // remapping each leaf by its dotted 'APrefix.LeafName' rule-lookup path. A
  // further-nested dnkSubObject child recurses again (prefix extended one more
  // level), so multi-level F nesting composes without a depth limit here (the
  // #convert-guarded recursion in HandleNested has its own natural base case).
  procedure RemapUnderPrefix(const ASub: TReemitDfmNode; const APrefix: string);
  var
    Child: TReemitDfmNode;
  begin
    for Child in ASub.Children do
      if Child.Kind = dnkSubObject then
        RemapUnderPrefix(Child, APrefix + '.' + Child.Name)
      else
        RemapLeaf(Child, APrefix + '.' + Child.Name);
  end;

  // 1.26.3: #warn fires when the SOURCE block streams its path (a .dfm streams
  // only non-default values, so present = non-default) and carries nothing;
  // #check-ref reports the value the CONVERTED block holds at its path, for
  // convert-apply to verify against the project index. Runs after the T block
  // is complete, so a #check-ref sees links, #defaults and resolved defaults.
  procedure ReportBookChecks;
  var
    Q    : TConversionRule;
    WVal : string;
    PhVal: string;
    PhNames: TArray<string>;
    PhVals : TArray<string>;
    BW   : TReemitBookWarning;
    RC   : TReemitRefCheck;
    CNode: TReemitDfmNode;
  begin
    for Q in ARules.Rules do
      if Q.Kind = rkWarn then
      begin
        if not FindLeafValue(Q.FromPath, WVal) or (Trim(WVal) = '') then Continue;
        BW.FromPath:= Q.FromPath;
        BW.Value   := DfmValueText(WVal);
        BW.RuleLine:= Q.LineNo;
        PhNames:= WarnPlaceholders(Q.Text);
        SetLength(PhVals, Length(PhNames));
        for var K: Integer:= 0 to High(PhNames) do
          PhVals[K]:= if FindLeafValue(PhNames[K], PhVal) then DfmValueText(PhVal) else '';
        BW.Text:= ExpandWarnText(Q.Text, BW.Value, FRoot.Name, PhNames, PhVals);
        Result.Report.BookWarnings:= Result.Report.BookWarnings + [BW];
      end
      else if Q.Kind = rkCheckRef then
      begin
        CNode:= FindAtPath(TRoot, Q.ToPath);
        if not Assigned(CNode) or (CNode.Kind <> dnkScalar) or (Trim(CNode.ValueText) = '') then Continue;
        RC.ToPath    := Q.ToPath;
        RC.Value     := DfmValueText(CNode.ValueText);
        RC.RefTargets:= Q.RefTargets;
        RC.RuleLine  := Q.LineNo;
        Result.Report.RefChecks:= Result.Report.RefChecks + [RC];
      end;
  end;

  procedure HandleNested(const ASub: TReemitDfmNode);
  var
    PartResult: TReemitResult;
    Clone     : TReemitDfmNode;
    NestTo    : string;  { IdentityLinkFor outputs; only the Boolean is used here }
    NestType  : string;
    NestLine  : Integer;
  begin
    if HasConvertFor(ARules, ASub.ClassName_) then
    begin
      // OWNED part with a rule -> recurse. Re-emit the part block by round-
      // tripping it: emit the sub-object as its own block, re-run ReemitComponent.
      PartResult:= ReemitComponent(EmitBlock(ASub, 0), AAllRules, AFrom, ATo, ACastLib, AUnreachable);
      if PartResult.Ok then
      begin
        // Re-parse the converted part text back into a node and graft it.
        var PartRoot: TReemitDfmNode;
        if ParseDfmBlock(PartResult.DfmText, PartRoot) then
        begin
          TRoot.Children.Add(PartRoot); // TRoot owns it now
          // fold the part's report notes up
          Result.Report.Created := Result.Report.Created + PartResult.Report.Created;
          Result.Report.Dropped := Result.Report.Dropped + PartResult.Report.Dropped;
          Result.Report.Carried := Result.Report.Carried + PartResult.Report.Carried;
          Result.Report.BookWarnings:= Result.Report.BookWarnings + PartResult.Report.BookWarnings;
          Result.Report.RefChecks   := Result.Report.RefChecks + PartResult.Report.RefChecks;
        end;
      end;
    end
    else if HasDeepRuleUnder(ASub.Name) or IdentityLinkFor(ASub.Name, NestTo, NestType, NestLine) then
    begin
      // (or TYPE-IDENTITY CARRY: #link Font <- Font with both sides the same
      // class carries every leaf of this sub-object through RemapLeaf, where an
      // explicit per-leaf rule still wins -- see IdentityLinkFor.)
      // MOVED-DEPTH: this F sub-object has no #convert of its own, but one or
      // more of its children are individually redirected by a dotted #link
      // (e.g. 'Style.Active.Font.Size <- Font.Size'). The sub-object itself is
      // NOT copied -- only its remapped children land in T, at whatever T paths
      // their rules name (PlaceAtPath creates the intermediate T sub-objects).
      RemapUnderPrefix(ASub, ASub.Name);
    end
    else
    begin
      // No #convert and no deep rule for this nested class -> ordinary contained
      // child OR unconverted owned part. 2a-i heuristic: copy verbatim; flag in
      // OwnedParts only when a `#note owned:<Class>` marker explicitly declares
      // it an owned part.
      Clone:= CloneNode(ASub);
      TRoot.Children.Add(Clone);
      if IsOwnedPartByRulesHint(ARules, ASub.ClassName_) then
        Result.Report.OwnedParts:= Result.Report.OwnedParts +
          [Format('%s: %s -- owned part with no #convert rule (left unconverted)', [ASub.Name, ASub.ClassName_])];
    end;
  end;

var
  Leaf: TReemitDfmNode;
  Existing  : TReemitDfmNode;                  { step 5: the node a #default would overwrite }
  Superseded: TReemitDefaultSuperseded;
  ResolvedVal: string;                   { step 4b: F's declared default, resolved }
  Resolved   : TReemitDefaultResolved;
  { step 4b: rule-referenced F paths absent from the block with NO default
    clause -- genuinely unknown, and all step 6 still warns about. }
  Unresolved : TArray<string>;
  { 1.25.2: rule-referenced paths whose resolved default was NOT written --
    a hop is not published, so the .dfm cannot stream it (PublishedChain) }
  Unstreamable: TArray<string>;
  { 1.26.1 (F2): resolved defaults left to the target's own redeclared
    default -- see TargetRedeclaresDefault }
  Redeclared  : TArray<string>;
begin
  Result:= Default(TReemitResult);
  FRoot := nil;
  TRoot:= nil;
  Redeclared  := nil;
  Created     := nil;
  Dropped     := nil;
  Ignored     := nil;
  Unresolved  := nil;
  Unstreamable:= nil;
  EnumUnmapped:= nil;
  ValueCasts  := nil;

  // 1. Parse the F block FIRST (moved ahead of the #convert gate below): the gate
  // needs FRoot.ClassName_ to pick the RIGHT #convert when the rule set holds more
  // than one (an owned-part recursion -- see HandleNested -- passes the FULL
  // parent rule set back into this same function for the part's own block).
  if not ParseDfmBlock(AFromBlock, FRoot) then
  begin
    Result.Ok:= False;
    Result.Error:= 'could not parse the F DFM object block';
    Exit;
  end;

  try
    // 2. Require a #convert header. Prefer the #convert whose FromType matches
    // THIS block's root class (so an owned-part recursion with its own #convert
    // picks its OWN target, not the first/parent one); fall back to the first
    // #convert when none matches by name (single-pair rule sets, unchanged
    // behavior). FRoot is freed by the `finally` below on every exit path from
    // here on, including the no-#convert-after-parse early return.
    // Bug 1: R.FromType may be qualified ('LibA.TSrcBtn') while FRoot.ClassName_
    // (the .dfm's own class token) is always bare -- compare by bare tail (see
    // BareTypeTail) so a qualified #convert header still matches THIS block's
    // root class instead of silently falling through to the "first #convert"
    // fallback below.
    HaveConvert:= False;
    ToType:= '';
    for R in ARules.Rules do
      if (R.Kind = rkConvert) and SameText(BareTypeTail(R.FromType), FRoot.ClassName_) then
      begin
        HaveConvert:= True;
        ToType:= R.ToType;
        Break;
      end;
    if not HaveConvert then
      for R in ARules.Rules do
        if R.Kind = rkConvert then
        begin
          HaveConvert:= True;
          ToType:= R.ToType;
          Break;
        end;
    if not HaveConvert then
    begin
      Result.Ok:= False;
      Result.Error:= 'no #convert F -> T header in the rule set';
      Exit;
    end;

    // 3. Build the T root: same instance Name, swapped class. ToType may be
    // qualified (R.ToType written as 'LibB.TDstBtn') but a .dfm object header
    // is always bare -- BareTypeTail so the emitted 'object Name: Class' line
    // stays well-formed/consistent regardless of the rule header's spelling
    // (Bug 1).
    TRoot:= TReemitDfmNode.Create;
    TRoot.Kind      := dnkSubObject;
    TRoot.Name      := FRoot.Name;
    TRoot.ClassName_:= BareTypeTail(ToType);
    TRoot.Keyword   := FRoot.Keyword;
    TRoot.ChildPos  := FRoot.ChildPos;
    InheritedRoot   := SameText(FRoot.Keyword, KW_INHERITED) or SameText(FRoot.Keyword, KW_INLINE);

    { Do the supplied trees describe THIS block? The caller builds them for the
      top-level instance, and HandleNested then re-enters here for each owned
      part WITHOUT rebuilding them (a pure unit cannot -- it has no store), so
      in that pass they belong to the parent. Compared on the F side against the
      block's own DFM class, which is always bare. An empty RootType means the
      class never resolved, and answering from an empty tree is no better than
      answering from the wrong one. }
    TreesDescribeThisBlock:= (AFrom.RootType <> '') and
      SameText(BareTypeTail(AFrom.RootType), BareTypeTail(FRoot.ClassName_));

    // 3b. Apply #mapping/#apply BEFORE the leaf loop. Order is load-bearing:
    // RemapLeaf below would already have recorded a mapped source leaf as
    // Dropped, and a leaf cannot be un-dropped. Running first also lets
    // RemapLeaf skip whatever a mapping consumed (IsConsumed).
    ApplyMappings;

    // 3c. Image G-links and their G[count] leaves, before the leaf walk so it skips what they consumed.
    RealiseGlyphLinks;

    // 4. Per top-level F leaf, remap. Nested sub-objects are classified as an
    // owned part (recurse via #convert) or a contained child (copied verbatim).
    for var LItem in FRoot.Children do
    begin
      Leaf:= LItem;
      if Leaf.Kind = dnkSubObject then HandleNested(Leaf)
      else RemapLeaf(Leaf, Leaf.Name);
    end;

    // 4b. Carry F properties the block does NOT stream because they sit at
    // their declared default (D4), writing the resolved value EXPLICITLY (D3).
    //
    // Step 4 walks only the leaves that ARE in the block, so an absent-because-
    // default property never reached it and its value was silently dropped. The
    // T side then adopted T's OWN default -- a DIFFERENT value that merely
    // shares a property name. That is exactly what the `defaults-may-diverge`
    // note warned about and could not fix.
    //
    // Scope is RULE-REFERENCED ONLY, and the reason is CONSISTENCY, not diff
    // size: an F property that is PRESENT but named by no rule is already
    // dropped and reported as unmapped -- the rules decide what carries over --
    // so an F property that is ABSENT and named by no rule must behave the
    // same. Emitting unreferenced properties would invent policy the rule book
    // never stated.
    //
    // The value is written even when it MAY equal T's default (D3). Verbosity
    // is safe: Delphi trims a redundant default the next time it saves the
    // form, whereas leaving the property absent silently adopts a value nobody
    // chose.
    //
    // Runs AFTER step 4 so a streamed value always wins, and BEFORE step 5 so
    // #default stays the fallback it claims to be -- a path resolved here is
    // now "carried", which is precisely why D0 had to land first.
    //
    // GATED ON TreesDescribeThisBlock. HandleNested re-enters this function for
    // an owned part with the FULL rule set and the PARENT's trees, and a rule
    // set carries every #convert in the book with no per-rule scoping. Without
    // the gate this loop resolved every #link in the book against whichever
    // tree it was handed, which on a real block produced three distinct wrong
    // emissions at once: the parent's property written INTO the part (a
    // property the part's class does not have -- EReadError on load), and the
    // part's own #link resolved against the PARENT's default, silently
    // carrying the wrong value. Both exit 0.
    //
    // So an owned part simply does not get default-resolution until the caller
    // can supply the part's OWN trees -- which a PURE unit cannot build. Losing
    // the D4 benefit inside owned parts is a great deal better than corrupting
    // them, and step 4 still carries every value the part actually streams.
    //
    // NOT for an inherited block (C8 N2): what it does not stream it inherits.
    if TreesDescribeThisBlock and not InheritedRoot then
    for R in ARules.Rules do
    begin
      if (R.Kind <> rkLink) or (R.FromPath = '') or (R.GlyphExpr <> '') then Continue;
      if Trim(R.ToPath) = '???' then Continue;  // unfilled stub; step 4 reports it
      if IsIgnored(R.FromPath) then Continue;
      { #remove means the property must be ABSENT from T. RemapLeaf checks it
        first of all; without the same check here, a removed property's fate
        depended on whether it happened to sit at its default -- streamed, it
        was removed; absent, it was resurrected. }
      if IsRemoved(R.FromPath) then Continue;
      if IsConsumed(R.FromPath) then Continue;  // a #mapping already spoke for it
      { A class-typed #link (Font <- Font) names a CONTAINER. It is never streamed
        as a leaf, has no default clause, and its sub-leaves were carried (or
        dropped, and said so) in step 4 -- so it is neither resolvable nor
        unknown here, and listing it under 'defaults may diverge' was noise. }
      if LeafIsClassTyped(AFrom, R.FromPath) then Continue;
      if FindLeafValue(R.FromPath, ResolvedVal) then Continue; // present -> step 4 handled it
      { The TARGET must be a real property of T. A rule set carries every
        #convert in the book and #link has no per-rule scoping, so a rule
        belonging to another conversion can name a FromPath this class happens
        to share -- and writing its ToPath here would emit a property T does not
        have, which is an EReadError when the form loads. Step 4 was shielded
        from this by needing the property to be streamed; 4b needs only that it
        be defaulted, so it must check for itself. }
      if LeafTypeOf(ATo, R.ToPath) = '' then Continue;
      { 1.25.2: and a path the .dfm can stream -- see PublishedChain }
      if not PublishedChain(ATo, R.ToPath) then
      begin
        { not silent: reported below when a value would have been written }
        var Listed: Boolean:= False;
        for var U: string in Unstreamable do
          if SameText(U, R.ToPath) then Listed:= True;
        if not Listed and LeafDefaultOf(AFrom, R.FromPath, ResolvedVal) then
          Unstreamable:= Unstreamable + [R.ToPath];
        Continue;
      end;
      if not LeafDefaultOf(AFrom, R.FromPath, ResolvedVal) then
      begin
        // Absent AND no `default` clause: such a property is ALWAYS streamed,
        // so its absence is genuinely unknown. Do NOT invent a value -- record
        // it, and let step 6 name it instead of warning about everything.
        //
        // But ONLY when the property is actually F's. A rule set carries every
        // #convert in the book, and an owned part's rules travel with the
        // parent's (HandleNested passes the FULL set down), so this loop sees
        // #links naming properties of OTHER classes entirely. Those say nothing
        // about this block, and counting them would make the divergence note
        // list a child's every property while converting the parent.
        // LeafTypeOf returns '' only when the path is not on F at all.
        //
        // ONCE per property (1.26.2): several #links -- one per #convert block of
        // a book like BDE-to-FireDAC.rules -- can name the same FromPath, and the
        // note read "Name, Name, ... Name" (MEStats tblMet1).
        //
        // NOT a divergence either (1.26.2), and so not listed: `Name`, the
        // component's identity, which streams in the object HEADER and always
        // reaches T; and an EVENT, whose absence means unassigned -- nil on both
        // sides. An event is recognised by its type's VCL naming convention
        // (TNotifyEvent, TDataSetNotifyEvent, TFilterRecordEvent ...): the index
        // records no procedural-type kind, and this unit is pure.
        if SameText(R.FromPath, 'Name') or LeafTypeOf(AFrom, R.FromPath).EndsWith('Event', True) then
          Continue;
        if LeafTypeOf(AFrom, R.FromPath) <> '' then
        begin
          var Seen: Boolean:= False;
          for var U: string in Unresolved do
            if SameText(U, R.FromPath) then Seen:= True;
          if not Seen then Unresolved:= Unresolved + [R.FromPath];
        end;
        Continue;
      end;
      // Never clobber a value already on the target: two #links can name the
      // same ToPath, and a STREAMED value must outrank a resolved default --
      // the same precedence D0 established for #default.
      if Assigned(FindAtPath(TRoot, R.ToPath)) then Continue;
      if TargetRedeclaresDefault(R.FromPath, R.ToPath) then
      begin
        Redeclared:= Redeclared + [R.ToPath];
        Continue;
      end;
      { A resolved default goes through the same enum cast a streamed value
        would: the value's PROVENANCE does not change what type it must become. }
      var DefWrite: Boolean;
      ResolvedVal:= ApplyEnumCast(R.FromPath, R.ToPath, ResolvedVal, DefWrite);
      if not DefWrite then Continue; // untranslatable; recorded as remainder
      PlaceAtPath(TRoot, R.ToPath, ResolvedVal, dnkScalar, Created);
      Resolved:= Default(TReemitDefaultResolved);
      Resolved.FromPath:= R.FromPath;
      Resolved.ToPath  := R.ToPath;
      Resolved.Value   := ResolvedVal;
      Resolved.RuleLine:= R.LineNo;
      Result.Report.DefaultsResolved:= Result.Report.DefaultsResolved + [Resolved];
    end;

    // 5. Apply #default -- a FALLBACK, so it fires only where nothing else has
    // already put a value.
    //
    // This used to call PlaceAtPath unconditionally, and it runs AFTER the
    // step-4 leaf loop and after ApplyMappings, so last-writer-wins made
    // #default beat every #link and #mapping. A rule book stating both
    // `#link X <- X` and `#default X = ...` -- the natural way to write "use
    // the source value, or this if there isn't one" -- silently discarded the
    // form's real value, exit 0 and no warning. Both doc claims already said
    // otherwise (rkDefault: "when no source maps"; this step: "T-only props"),
    // so the code was brought to the docs rather than the reverse.
    //
    // A superseded #default is REPORTED, not dropped in silence: the operator
    // wrote a rule that did nothing, and only they can say which of the two
    // they meant. Same reasoning as TReemitNotApplied.
    //
    // NOT for an inherited block (C8 N2): the ancestor's own conversion wrote
    // the #default (or a carried value that superseded it), and the block
    // inherits that; writing it here would override the ancestor's value.
    if not InheritedRoot then
    for R in ARules.Rules do
      if R.Kind = rkDefault then
      begin
        if Trim(R.ToPath) = '???' then Continue;
        Existing:= FindAtPath(TRoot, R.ToPath);
        if Assigned(Existing) then
        begin
          Superseded:= Default(TReemitDefaultSuperseded);
          Superseded.Path    := R.ToPath;
          Superseded.Value   := R.Value;
          Superseded.Existing:= Existing.ValueText;
          Superseded.RuleLine:= R.LineNo;
          Result.Report.DefaultsSuperseded:= Result.Report.DefaultsSuperseded + [Superseded];
          Continue;
        end;
        PlaceAtPath(TRoot, R.ToPath, R.Value, dnkScalar, Created);
      end;

    // 6. Divergence-risk Note. This used to fire on EVERY F<>T conversion, on
    // the stated grounds that the indexer had no default values, so an absent
    // property "may" adopt a different T default and the user should verify.
    //
    // D1/D4 removed the premise: the defaults ARE resolvable now, and step 4b
    // carries every rule-referenced one across explicitly. A blanket warning
    // that fires when nothing is wrong is the shape this repo has repeatedly
    // paid for -- it teaches the reader to skim.
    //
    // So it now fires only for the case that genuinely remains: a rule-
    // referenced F property that is absent from the block AND whose declaration
    // has no `default` clause to resolve it to. Those are always streamed, so
    // their absence is unexplained, and the note NAMES them instead of gesturing
    // at the whole class pair.
    if Length(Unstreamable) > 0 then
      Result.Report.Notes:= Result.Report.Notes +
        [Format('%d resolved default(s) not written -- %s: the path runs through a non-published member, which a .dfm cannot stream, so the T default applies (verify)',
          [Length(Unstreamable), string.Join(', ', Unstreamable)])];
    if Length(Redeclared) > 0 then
      Result.Report.Notes:= Result.Report.Notes +
        [Format('%d resolved default(s) not written -- %s: %s redeclares the default, and the most-derived declaration wins, so the T default applies',
          [Length(Redeclared), string.Join(', ', Redeclared), ATo.RootType])];
    if Length(Unresolved) > 0 then
      Result.Report.Notes:= Result.Report.Notes +
        [Format('property defaults may diverge between %s and %s -- %s absent from the F DFM with no default clause to resolve, so the T default applies (verify)',
          [AFrom.RootType, ATo.RootType, string.Join(', ', Unresolved)])];

    // 7. 1.26.3: #warn / #check-ref -- see ReportBookChecks.
    ReportBookChecks;

    // Fold the local accumulators into the report (do NOT clobber Task-6 appends).
    Result.Report.Created:= Result.Report.Created + Created;
    Result.Report.Dropped:= Result.Report.Dropped + Dropped;
    Result.Report.Ignored:= Result.Report.Ignored + Ignored;
    Result.Report.EnumUnmapped:= Result.Report.EnumUnmapped + EnumUnmapped;
  Result.Report.ValueCasts  := Result.Report.ValueCasts + ValueCasts;
    Result.DfmText:= EmitBlock(TRoot, 0);
    Result.Ok:= True;
  finally
    FRoot.Free;
    TRoot.Free;
  end;
end;

function ReemitComponent(const AFromBlock: string; const ARules: TConversionRuleSet;
  const AFrom, ATo: TClassRef;
  const ACastLib: TCastLib; const AUnreachable: TArray<TUnreachablePath>): TReemitResult;
var
  Root : TReemitDfmNode;
  Block: Integer;
begin
  Block:= 0;
  Root := nil;
  try
    if ParseDfmBlock(AFromBlock, Root) then
      Block:= ConvertBlockFor(ARules, Root.ClassName_);
  finally
    Root.Free;
  end;
  Result:= ReemitBlock(AFromBlock, RulesOfBlock(WithoutUnreachableRules(ARules, AUnreachable, Block), Block),
    AFrom, ATo, ACastLib, ARules, AUnreachable);
end;
end.
