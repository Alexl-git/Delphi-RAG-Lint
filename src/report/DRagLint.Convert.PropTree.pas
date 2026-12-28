unit DRagLint.Convert.PropTree;  // dl:ok unit-too-large@0ee3 -- REVIEWED 2026-11-22 SLZ-S07: unit-too-large measured 2738 lines (limit 2000), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)

{
  Track 3 (component conversion), Batch 1, Task 1 -- the index-driven RECURSIVE
  deep-property enumerator that backs the CLI `proptree` verb and, later, the
  convert-scaffold generator.

  It walks a class's kind='property' child symbols, parses the property type from
  each symbol's Signature, and RECURSES into class-typed property types (depth-
  capped + a visited-TYPE-name set as the cycle guard), producing flattened
  dotted paths like 'Font.Color' or 'Inner.Shade'. Inherited properties are
  included by walking the resolved ancestor closure (GetTransitiveAncestors).

  R4 (Task 4): ALSO walks each class's own kind='field' AND kind='const'
  (class-scoped `const X: T = v;`) child symbols, emitted as FLAT leaves
  (member_kind='field', no recursion into class-typed fields -- out of
  scope). This is what lets a PAS-surface conversion target a public field,
  not just a published property. See TPropNode.MemberKind/IsWritable and
  Walk's field loop for the writability + effective-visibility rules.

  Mostly READ-ONLY. The one exception is a LAZY, best-effort write-back: when a
  bare-redeclared property's type can only be recovered by bridging an unresolved
  (type-alias) ancestor edge, the recovered type is memoized onto that property's
  signature via ISymbolStore.MemoizePropertyType so the next query is a plain hit.
  That write is a NO-OP on a read-only (query_only) store, so every read verb that
  passes a read-only store still never mutates the index. All lookups are through
  ISymbolStore.

  Engine 1.20.6 (T2c): BuildPropTree itself moved to DRagLint.Convert.PropCache,
  where it expands the tree through the per-class member cache (each class
  resolved once, breadth-first, then emitted depth-first). This unit keeps the
  node/tree records and TPropMemberResolver, the one-class resolution that the
  cache and the tree share.
}

interface

uses
  System.SysUtils, System.Generics.Collections,
  DRagLint.Core.Model, DRagLint.Core.Interfaces,
  DRagLint.Core.DeclText; { TDeclTextReader -- the shared declaring-line reader }

type
  /// <summary>One flattened property of the enumerated tree.</summary>
  /// <remarks>
  /// Path is the dotted route from the root class down to this leaf
  /// (e.g. 'Font.Color'); a top-level property is just its own name. TypeName is
  /// the bare declared type ('TColor', 'Integer'), or 'unknown' when it could not
  /// be parsed/resolved. DeclaredIn is the qualified name of the class in which
  /// this property is FIRST declared (a redeclaration in a more-derived class
  /// shadows the ancestor's -- the most-derived declaration wins). IsClassTyped
  /// is True only when TypeName resolved to a class-kind symbol that the walker
  /// recursed INTO. Kind is one of 'scalar' | 'class' | 'enum' | 'set' |
  /// 'unknown'.
  /// Visibility (proptree/2) is the EFFECTIVE, most-derived member visibility,
  /// normalized to the 5-value domain 'published' | 'public' | 'protected' |
  /// 'private' | '' (unresolvable) -- the parser's 'strict private'/'strict
  /// protected' (Delphi's `strict` keyword, unit-scoped access) are collapsed
  /// to 'private'/'protected' respectively, since the strict/non-strict
  /// distinction is same-unit-only and irrelevant to the cross-unit
  /// assignability question proptree exists to answer. A published bare
  /// redeclaration of a protected/public ancestor property RAISES the
  /// effective visibility to published -- the ancestor's (lower) visibility is
  /// never used when the most-derived declaration's own modifiers are known.
  /// When the most-derived declaration's own modifiers are empty (a defensive
  /// case; the current parser always stamps a non-empty value), the same
  /// ancestor walk used for TypeName resolves the nearest ancestor's
  /// visibility instead of leaving it blank.
  /// IsWritable (proptree/2) is REAL property writability (R1, Task 6): the
  /// most-derived declaration's resolved prop_access accessor shape -- 'ro' ->
  /// False, 'rw'/'wo' -> True (write-only is a valid assignment TARGET). A bare
  /// redeclaration inherits the nearest CLASS ancestor's accessor clause (same
  /// resolution as TypeName, interface-filtered); an empty/NULL prop_access (no
  /// clause up-tree, or a pre-v17 / un-re-indexed DB) defaults True -- today's
  /// back-compat behaviour. This is independent of, and does not touch, the
  /// FIELD writability below (Task 4).
  /// MemberKind (proptree/2) is 'property' for property leaves.
  /// R4 (Task 4) adds FIELD leaves: MemberKind='field' for both a plain class
  /// field (`public FThing: Integer;`) and a class-scoped constant
  /// (`const KMax: Integer = v;` inside a class -- the index stores it as a
  /// DIFFERENT SymbolKind, skConstDecl, distinguishable from skField by kind
  /// alone). IsWritable for a field leaf is field-scoped and real (not
  /// staged): True for a plain field, False for a class constant (Object
  /// Pascal constants -- typed or not -- are never assignable). A class
  /// constant's declared visibility is NOT captured by the current indexer
  /// (verified empirically: its Modifiers column is always '', unlike
  /// skField/skProperty which the parser DOES stamp with the enclosing
  /// section's visibility) -- see Walk's field loop and
  /// ResolveConstVisibilityByProximity for how the effective visibility is
  /// recovered from the nearest visibility-bearing sibling instead of being
  /// fabricated.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.Convert.pas) ?, DRagLint.CLI.Convert.DoPropTree (DRagLint.CLI.Convert.pas) ?, DRagLint.CLI.Convert.DoPropTree.PassesMinVisibility (DRagLint.CLI.Convert.pas) ?, DRagLint.Convert.PropCache.TClassRef.ResolvePath (DRagLint.Convert.PropCache.pas), DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas) (+24 more)</para>
  /// <para>Used in units: DRagLint.CLI.Convert, DRagLint.Convert.Apply, DRagLint.Convert.DfmReemit, DRagLint.Convert.GlyphVacuum, DRagLint.Convert.PropCache, DRagLint.Convert.PropTree, DRagLint.Report.ScaffoldUsed</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPropNode = record
    Path        : string;   // dotted, e.g. 'Font.Color'
    TypeName    : string;   // 'TColor'; 'unknown' if unresolvable
    DeclaredIn  : string;   // class qname where this property is first declared
    IsClassTyped: Boolean;  // True if TypeName resolved to a class we recursed into
    Kind        : string;   // 'scalar' | 'class' | 'enum' | 'set' | 'unknown'
    Visibility  : string;   // proptree/2: effective (most-derived) visibility; '' if unresolvable
    IsWritable  : Boolean;  // proptree/2: REAL writability -- property leaves from resolved prop_access (R1/Task 6: ro=>false, rw/wo=>true, ''/NULL=>true back-compat); field leaves from R4 (false only for a class const)
    MemberKind  : string;   // proptree/2: 'property' or 'field' (R4: field/const leaves)
    /// <summary>The value of the property's `default` clause, and whether it
    /// has one at all.</summary>
    /// <remarks>
    /// WHY THIS EXISTS. A `.dfm` is SPARSE: Delphi streams a published property
    /// only when its value DIFFERS from the `default` declared on it. So a
    /// property missing from a `.dfm` block is not missing information -- it is
    /// an UNREAD value, and this is where the reader gets it
    /// (DRagLint.Convert.DfmReemit, which is pure and cannot look it up itself).
    ///
    /// HasDefault is False for `nodefault`, for a bare `default;` (that is the
    /// DEFAULT ARRAY PROPERTY directive, which carries no value), and for a
    /// declaration with no clause at all. In every one of those cases the
    /// property is always streamed, so its absence from a `.dfm` is genuinely
    /// unknown rather than "at its default" -- do NOT invent a value.
    ///
    /// Resolved at QUERY time by reading the declaring source line via the
    /// symbol's file id + StartLine..EndLine, the same way GetClassSurface
    /// does. It is deliberately NOT indexed: storing it would change extraction
    /// and cost a DRAGLINT_EXTRACTOR_VERSION bump, which re-parses every
    /// database. DefaultValue is the raw token text, verbatim and untranslated
    /// ('True', 'bsSingle', '-1').
    /// </remarks>
    HasDefault  : Boolean;
    DefaultValue: string;
  end;

  /// <summary>One progress snapshot of a tree build (engine 1.20.6, T2e):
  /// what TPropTreeOptions.OnProgress receives.</summary>
  /// <remarks>
  /// RootQName is the class the tree is being built for (the qualified name as
  /// the caller passed it). Level is the BFS level being expanded (0 = the
  /// root's own members); once expansion is over and the nodes are being
  /// emitted it is MaxDepth. ClassesDone is how many classes the member cache
  /// has resolved (cumulative over the cache's life, so non-decreasing across
  /// two trees built from one cache). ClassesQueued is how many classes wait to
  /// be resolved at this or a deeper level (0 while emitting). Nodes is how many
  /// nodes have been emitted so far (0 while expanding).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.PropCache.pas), declaration (DRagLint.Convert.PropTree.pas), DRagLint.CLI.Convert.MakeProgressWriter (DRagLint.CLI.Convert.pas), DRagLint.Convert.PropCache.TPropMemberCache.BuildTree.Tick (DRagLint.Convert.PropCache.pas)</para>
  /// <para>Used in units: DRagLint.CLI.Convert, DRagLint.Convert.PropCache, DRagLint.Convert.PropTree</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPropTreeProgress = record
    RootQName    : string;
    Level        : Integer;
    MaxDepth     : Integer;
    ClassesDone  : Integer;
    ClassesQueued: Integer;
    Nodes        : Integer;
  end;

  /// <summary>Tuning knobs for BuildPropTree.</summary>
  /// <remarks>
  /// Depth caps recursion into class-typed properties (the caller applies
  /// its own default -- typically 6 -- before calling; a Depth &lt;= 0 yields only
  /// the root class's own + inherited properties, no recursion). ToPersistent,
  /// when True (the CLI default), stops the ancestor climb at a class named
  /// 'TPersistent' or 'TObject' so the enumerator does not surface TObject's
  /// non-published noise -- pragmatic, name-based, no RTTI.
  /// Only OnProgress is a managed type, so every other field of a local
  /// variable of this record is raw, UNINITIALISED stack memory in Delphi --
  /// nothing zeroes it. Every caller
  /// MUST start with `Opts:= Default(TPropTreeOptions);` before assigning any
  /// field, so a field the caller does not explicitly set (today or after a
  /// future field is added) is deterministically False/0/'' rather than
  /// whatever garbage happened to be on the stack.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.Convert.DoConvertReemit (DRagLint.CLI.Convert.pas), DRagLint.CLI.Convert.DoConvertScaffold (DRagLint.CLI.Convert.pas), DRagLint.CLI.Convert.DoConvertValidate (DRagLint.CLI.Convert.pas), DRagLint.CLI.Convert.DoPropTree (DRagLint.CLI.Convert.pas), DRagLint.Convert.Apply.TConvertTreeCache.Create (DRagLint.Convert.Apply.pas) (+12 more)</para>
  /// <para>Used in units: DRagLint.CLI.Convert, DRagLint.Convert.Apply, DRagLint.Convert.GlyphVacuum, DRagLint.Convert.PropCache, DRagLint.Convert.PropTree, DRagLint.Report.ComponentFit, DRagLint.Report.ScaffoldUsed</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPropTreeOptions = record
    Depth       : Integer;
    ToPersistent: Boolean;
    /// <summary>When True, a property whose type is a TComponent descendant is a
    /// REFERENCE leaf (emitted, NOT recursed into) -- a referenced component is not
    /// an owned sub-object. Owned TPersistent sub-objects (TFont, TStrings, ...)
    /// still expand. Default False (unchanged legacy behavior); the proptree verb
    /// sets it from --refs-as-leaves.</summary>
    TreatRefsAsLeaves: Boolean;
    /// <summary>When True, only what a form file can set is walked into. A property that refers to another component
    /// (PopupMenu, Action, Images) is a REFERENCE leaf as with TreatRefsAsLeaves; a component that is a part of its owner,
    /// as TLabeledEdit.EditLabel, is walked into: it is published and has no write accessor, and a form file holds it
    /// inline. A property that is not published (Parent, Canvas, Controller) is listed and not walked into. Default False;
    /// convert-scaffold sets it for form files unless --all-paths is given.</summary>
    /// <remarks>A published component property that can be written and still owns its component is a leaf too;
    /// convert-scaffold names every leaf in a note. A property whose visibility is not known is walked into.</remarks>
    FormPathsOnly: Boolean;
    /// <summary>Called with a progress snapshot while a tree is built (engine
    /// 1.20.6, T2e); nil (the default) = no progress. proptree and
    /// convert-scaffold set it from --progress-interval.</summary>
    /// <remarks>Called on the walker's own thread (no timer thread), at most
    /// once per ProgressIntervalMs, never before the first interval has
    /// elapsed. Only TPropMemberCache.BuildTree calls it; lazy path
    /// resolution (convert-apply / convert-validate) never does.</remarks>
    OnProgress: TProc<TPropTreeProgress>;
    /// <summary>The minimum gap between two OnProgress calls, in
    /// milliseconds; &lt;= 0 = no progress even when OnProgress is set.</summary>
    ProgressIntervalMs: Integer;
  end;

  /// <summary>The flattened deep-property tree of a class.</summary>
  /// <remarks>
  /// RootType is the bare class name ('TOuter'), or '' when the class
  /// qname did not resolve (in which case Nodes is empty). Nodes are in
  /// enumeration order (own properties before recursed children). Truncated is
  /// True when the Depth cap stopped a class-typed expansion that would otherwise
  /// have recursed further.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.Convert.pas) ?, [drag-lint]declaration (DRagLint.Convert.DfmReemit.pas), [drag-lint]declaration (DRagLint.Convert.GlyphVacuum.pas), [drag-lint]declaration (DRagLint.Convert.PropCache.pas), [drag-lint]DRagLint.CLI.Convert.AddRules (DRagLint.CLI.Convert.pas) ?, [drag-lint]DRagLint.CLI.Convert.DoConvertScaffold (DRagLint.CLI.Convert.pas), [drag-lint]DRagLint.CLI.Convert.DoPropTree (DRagLint.CLI.Convert.pas), [drag-lint]DRagLint.CLI.Convert.LowerDepthToFit (DRagLint.CLI.Convert.pas) ?, [drag-lint]DRagLint.CLI.Convert.MissingClassText (DRagLint.CLI.Convert.pas) ?, [drag-lint]DRagLint.CLI.Convert.NotListedNotes (DRagLint.CLI.Convert.pas) ?, [drag-lint]DRagLint.CLI.Convert.SortedPaths (DRagLint.CLI.Convert.pas) ?, [drag-lint]DRagLint.CLI.Convert.TTreeLookup.Create (DRagLint.CLI.Convert.pas) ?, [drag-lint]DRagLint.Convert.DfmReemit.LeafDefaultOf/3 (DRagLint.Convert.DfmReemit.pas) ?,
  /// [drag-lint]DRagLint.Convert.GlyphVacuum.CountRuntimeRefs (DRagLint.Convert.GlyphVacuum.pas), [drag-lint]DRagLint.Convert.PropCache.BuildPropTree (DRagLint.Convert.PropCache.pas) ?, [drag-lint]DRagLint.Convert.PropCache.TPropMemberCache.BuildTree (DRagLint.Convert.PropCache.pas)</para>
  /// <para>Used in units: ConvRules.Engine, ConvRules.MainForm, ConvRules.MappingForm, ConvRules.Mappings, ConvRulesModelTests, [drag-lint]DRagLint.CLI.Convert, [drag-lint]DRagLint.Convert.DfmReemit, [drag-lint]DRagLint.Convert.GlyphVacuum, [drag-lint]DRagLint.Convert.PropCache</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPropTree = record
    RootType : string;
    Nodes    : TArray<TPropNode>;
    Truncated: Boolean;
  end;

  /// <summary>A private or strict private member of a class: it EXISTS, but is
  /// never cached, expanded or emitted.</summary>
  /// <remarks>
  /// Recorded only so a rule path naming it can be told apart from a path
  /// naming nothing at all (owner ruling 2026-09-30, R12: UNREACHABLE is a
  /// warning, NOT FOUND an error). Its type is never resolved, so a path
  /// through it stops there. When a class redeclares an ancestor's member in a
  /// private section (ruling R11) the record names the REDECLARATION -- the
  /// descendant and its private visibility -- not the ancestor's member.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.PropCache.pas), declaration (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.HiddenOf (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.CollectFields (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.CollectMembers (DRagLint.Convert.PropTree.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.Convert.PropCache, DRagLint.Convert.PropTree</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPropHiddenMember = record
    /// <summary>The member's bare name, as declared.</summary>
    Name      : string;
    /// <summary>'private' or 'strict private', lowercased as declared.</summary>
    Visibility: string;
    /// <summary>The qualified name of the class that declares it.</summary>
    DeclaredIn: string;
  end;

  /// <summary>Resolves the members of ONE class -- own + inherited properties,
  /// then own + inherited fields and class constants -- exactly as one level of
  /// BuildPropTree's walk emits them, without recursing.</summary>
  /// <remarks>
  /// This is BuildPropTree's per-member resolution (type, default, accessor,
  /// visibility, component-ness, the lazy ancestry bridge and its memoized
  /// write-back), lifted out of the walk so that TPropMemberCache
  /// (DRagLint.Convert.PropCache) can resolve a class once and descend a rule
  /// path one segment at a time. BuildPropTree uses it too, so there is one
  /// definition of what a member is. See BuildPropTree's remarks for every
  /// resolution rule; they are unchanged.
  /// PRIVATE and STRICT PRIVATE members are never returned (owner ruling
  /// 2026-09-30): they are invisible outside their unit, so no rule and no .dfm
  /// can name them, and pruning them also prunes their subtrees.
  /// A private REDECLARATION SHADOWS (ruling R11, 2026-09-30): when a class
  /// redeclares an ancestor's member in a private section, neither the
  /// redeclaration nor the ancestor's member is returned -- the most-derived
  /// declaration wins first, exactly as for every other member, and is then
  /// pruned. This keeps the node set equal to the pre-1.20.6 walk's minus
  /// private (in that walk the private redeclaration won and was emitted).
  /// Holds two per-object memo tables -- the resolved ancestor chain per class
  /// id, and the scope-aware name -&gt; class lookup per (name, scope file) --
  /// plus a declaring-line reader that caches each source file once. All three
  /// are pure derivations of the index and live as long as the object.
  /// Borrows the store (not owned). Not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.PropCache.pas) ?, DRagLint.Convert.PropCache.TPropMemberCache.Create (DRagLint.Convert.PropCache.pas), DRagLint.Convert.PropTree.FillBarePropertyTypes (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.ResolvePropertyDeclaredType (DRagLint.Convert.PropTree.pas)</para>
  /// <para>Used in units: DRagLint.Convert.PropCache, DRagLint.Convert.PropTree</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPropMemberResolver = class
  private
    FStore     : ISymbolStore;
    FOpts      : TPropTreeOptions;
    FChainCache: TDictionary<Int64 , TArray<TSymbol>>; // class id -> its resolved chain
    FTypeCache : TDictionary<string, TSymbol        >; // 'lowername|scopefileid' -> resolved class
    // Reads a declaring source line, caching each file once. The `default`
    // clause is not indexed (storing it would change extraction and cost an
    // extractor-version bump, which re-parses every database), so it is read
    // from the declaring source line -- the same trick GetClassSurface uses.
    FDeclText  : TDeclTextReader;
    /// <param name="ASym"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: FDeclText.TextOf(ASym).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto -->The declaring source text of ASym, StartLine..EndLine joined with a
    /// space. Empty when the file is unreadable or the range is nonsense -- an empty result means
    /// "unknown", never "no default".
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.ResolveDefaultFor (DRagLint.Convert.PropTree.pas)</para>
    /// <para>Calls: DRagLint.Core.DeclText.TDeclTextReader.TextOf</para>
    /// <para>Reads: FDeclText</para>
    /// <seealso cref="DRagLint.Core.DeclText.TDeclTextReader.TextOf"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClosureClassIds"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.CollectFields"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DeclTextOf(const ASym: TSymbol): string;
    /// <summary><!-- drag-lint:auto sum -->If ASym is a forward-declaration stub,
    /// re-resolve to the defining body by qname (the body carries the property children);
    /// otherwise return ASym as-is. type_ancestors / GetSymbolById can hand back the stub
    /// for a forward-declared ancestor, so every place that reads an ancestor's children
    /// must go via this.</summary>
    /// <param name="ASym"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <returns><!-- drag-lint:auto -->TSymbol -- Observed: ASym; Body.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain.ClimbFrom (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.ClosureClassIds (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.ResolveDefaultFor (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.ResolveInheritedPropAccess (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.ResolveInheritedType (DRagLint.Convert.PropTree.pas) (+3 more)</para>
    /// <para>Calls: DRagLint.Convert.PropTree.IsForwardDeclClass, DRagLint.Convert.PropTree.TPropMemberResolver.ResolveClassByQName</para>
    /// <seealso cref="DRagLint.Convert.PropTree.IsForwardDeclClass"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ResolveClassByQName"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClosureClassIds"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.CollectFields"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BodyOf(const ASym: TSymbol): TSymbol;
    /// <summary><!-- drag-lint:auto sum -->The default that actually governs streaming
    /// for APropName on AClass.</summary>
    /// <param name="AClass"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <param name="AProp"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <param name="APropName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AValue"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto -->Starts at the most-derived declaration and walks the ancestor chain
    /// while each declaration is a bare redeclaration -- MIRRORS ResolveInheritedType /
    /// ResolveInheritedVisibility / the prop_access resolution, which resolve the same way for the
    /// same reason. `nodefault` anywhere on the way down stops the walk with "no default", because
    /// that is exactly what it means.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas)</para>
    /// <para>Calls: DRagLint.Convert.PropTree.ClassifyDefaultClause, DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf, DRagLint.Convert.PropTree.TPropMemberResolver.DeclTextOf, DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 29 lines (full implementation)</para>
    /// <para>Reads: FStore</para>
    /// <para>Mutates: AValue (out)</para>
    /// <seealso cref="DRagLint.Convert.PropTree.ClassifyDefaultClause"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.DeclTextOf"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveDefaultFor(const AClass, AProp: TSymbol; const APropName: string;
      out AValue: string): Boolean;
    /// <summary><!-- drag-lint:auto sum -->THE scope-aware name -&gt; class step. One
    /// definition, three callers: the ancestor climb bridging an unresolved heritage
    /// entry (ClassChain), the bare-property-type bridge (ResolveViaBridgedAncestry), and
    /// Walk's property-type classification.</summary>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AScopeFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->TSymbol -- Observed:
    /// BodyOf(FStore.ResolveTypeNameToClass(AName, AScopeFileId)).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto -->Delegates to ISymbolStore.ResolveTypeNameToClass, which applies the
    /// SHARED scope rule (PickAncestorCandidateByScope: same unit -&gt; unique uses hit -&gt;
    /// unique leading dotted-namespace segment -&gt; decline) and chases type ALIASES; the result
    /// is then reduced to the defining body via BodyOf, so a forward-declaration stub never reaches
    /// a caller (a stub has no property children -- the DevExpress forward-decl case).
    ///
    /// AScopeFileId must be the FileId of the class doing the referencing AT THIS HOP -- the class
    /// that inherits the name, or the class that DECLARES the property whose type this is -- never
    /// the FileId of the class the query was rooted at (design criterion 7).
    ///
    /// Memoized per (name, scope) for the lifetime of ONE query. The cache is a pure derivation of
    /// the index and performs no writes, so a --no-write-back (read-only) store is unaffected.
    ///
    /// Id = 0 means the scope rule DECLINED, which is a correct outcome and never a reason to retry
    /// the name with a scope-unaware lookup.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain.ClimbFrom (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.ResolveViaBridgedAncestry.Climb (DRagLint.Convert.PropTree.pas)</para>
    /// <para>Calls: DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf, DRagLint.Core.Interfaces.ISymbolStore.ResolveTypeNameToClass, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.IntToStr/1, System.SysUtils.LowerCase/1</para>
    /// <para>Reads: FTypeCache, FStore</para>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.ResolveTypeNameToClass"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.IntToStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveTypeInScope(const AName: string; AScopeFileId: Int64): TSymbol;
    /// <summary><!-- drag-lint:auto sum -->Resolve an empty-signature (redeclared)
    /// property's type by finding the same-named property that DOES carry a signature in
    /// an ancestor class. CLASS-ONLY (R3, Task 3): the ancestor closure returned by
    /// GetTransitiveAncestors is unfiltered -- it also contains any INTERFACE ancestors a
    /// class implements, in BFS (nearest-first) order alongside the real class ancestors.
    /// An implemented interface can independently declare a same-named property (Delphi
    /// interfaces support `property X: T read GetX;`) with a COMPLETELY UNRELATED type.
    /// Without the (A.Kind = 'class') guard, such an interface property can be found and
    /// returned BEFORE the walk reaches the queried class's real base -- a wrong-CLASS
    /// type leaking in from outside the class hierarchy entirely (worse than the
    /// covariance "collapse to base" case: this is collapse to an unrelated type).
    /// Mirrors ClassChain's own (A.Kind = 'class') filter, which is why CollectMembers'
    /// shadowing/DeclaredIn never suffers this -- only this ancestor-only-typed fallback
    /// walk did.</summary>
    /// <param name="AClass"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <param name="APropName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ADecl"><!-- drag-lint:auto type -->out TSymbol</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''; Tok.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.ResolveDeclaredPropertyType.Step (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas)</para>
    /// <para>Calls: Default, DRagLint.Convert.PropTree.ParseTypeToken, DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf, DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors</para>
    /// <para>Reads: FStore</para>
    /// <para>Mutates: ADecl (out)</para>
    /// <seealso cref="DRagLint.Convert.PropTree.ParseTypeToken"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveInheritedType(const AClass: TSymbol; const APropName: string;
      out ADecl: TSymbol): string;
    /// <summary><!-- drag-lint:auto sum -->Resolve an empty-modifiers property's
    /// EFFECTIVE visibility by finding the same-named property that DOES carry a
    /// non-empty Modifiers in an ancestor class. Mirrors ResolveInheritedType exactly,
    /// but over Modifiers instead of Signature. Defensive: the current parser always
    /// stamps a non-empty Modifiers (VisibilityOfSection defaults to 'public'), so this
    /// path is not reachable via today's indexer output -- kept so a future/foreign
    /// producer of blank Modifiers rows still resolves a visibility instead of the row
    /// being dropped from a --min-visibility filter.</summary>
    /// <param name="AClass"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <param name="APropName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas)</para>
    /// <para>Calls: DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf, DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors, System.SysUtils.Trim</para>
    /// <para>Reads: FStore</para>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveInheritedVisibility(const AClass: TSymbol; const APropName: string): string;
    /// <summary><!-- drag-lint:auto sum -->R1 (Task 6): resolve a property's EFFECTIVE
    /// read/write accessor shape (prop_access) for the case where its OWN declaration
    /// carries NO accessor clause -- a bare 'property Color;' redeclaration whose stored
    /// prop_access is '' (NULL). Finds the same-named property that DOES carry a
    /// non-empty prop_access in the nearest ancestor. Mirrors ResolveInheritedType
    /// EXACTLY (same class-only ancestor walk, nearest-first) but over PropAccess instead
    /// of Signature -- so a bare redeclaration inherits the ancestor's ro/rw/wo.
    /// CLASS-ONLY (R3, Task 3): the (A.Kind = 'class') guard excludes any implemented
    /// INTERFACE that independently redeclares a same-named property (Delphi interfaces
    /// support `property X: T read GetX;`) with an UNRELATED accessor shape from
    /// interposing before the real class base -- identical to the interface-filter
    /// rationale documented on ResolveInheritedType. Returns '' when nothing up-tree
    /// carries an accessor clause either (the caller then treats '' as writable -- the
    /// back-compat default).</summary>
    /// <param name="AClass"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <param name="APropName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas)</para>
    /// <para>Calls: DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf, DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors, System.SysUtils.Trim</para>
    /// <para>Reads: FStore</para>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveInheritedPropAccess(const AClass: TSymbol; const APropName: string): string;
    /// <param name="AClass"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <param name="AConst"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: Trim(Best.Modifiers);
    /// 'public'.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto -->R4 (Task 4): a class CONST's (skConstDecl) effective visibility, for
    /// the (common) case where its OWN Modifiers is blank. INVESTIGATED empirically (indexed a
    /// throwaway fixture, inspected the `symbols` rows directly): the parser's 'declConst' branch
    /// (DRagLint.Parser.Delphi13.pas, inside the recursive Walk dispatcher, ~line 1238) calls Emit
    /// WITHOUT the ASignature/AModifiers arguments at all -- unlike the 'declField'/ 'declProp'
    /// branches, which both pass AState.CurrentVisibility -- so a class const's Modifiers column is
    /// '' UNCONDITIONALLY, regardless of which visibility section it was actually declared under.
    /// Fixing the parser is out of scope here (Task 4 is PropTree.pas-only, no re-index), so the
    /// effective visibility is instead recovered from data already IN the index: Delphi visibility
    /// sections are purely textual/linear -- every member between one visibility keyword and the
    /// next shares that keyword's Modifiers -- so the nearest PRECEDING sibling (by StartLine,
    /// among ALL child kinds; fields/properties/methods all DO carry accurate Modifiers) shares the
    /// const's real section. Falls back to 'public' -- Delphi's own default for an
    /// unspecified/first class section -- only when no earlier sibling carries any visibility info
    /// at all (the const is the class's very first member). This is a best-effort reconstruction
    /// from real sibling data, not a blind guess; it is NOT expected to be 100% correct on every
    /// real corpus (e.g. a const that is the sole member of its own section, preceded only by an
    /// EARLIER section's members, could inherit the wrong section) -- documented as a known
    /// limitation.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindAllChildSymbols, DRagLint.Core.Model.VisibilityOfModifiers</para>
    /// <para>Reads: FStore</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindAllChildSymbols"/>
    /// <seealso cref="DRagLint.Core.Model.VisibilityOfModifiers"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClosureClassIds"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveConstVisibilityByProximity(const AClass: TSymbol; const AConst: TSymbol): string;
    /// <summary><!-- drag-lint:auto sum -->RESIDUAL resolver -- the lazy ancestry BRIDGE.
    /// Runs only when ParseTypeToken AND ResolveInheritedType both failed, i.e. proptree
    /// is about to emit 'unknown' for a bare-redeclared (empty-signature) property whose
    /// ancestry is broken by an UNRESOLVED edge. The classic case: a TYPE-ALIAS ancestor
    /// ('cxButtons.TcxBaseButton = Vcl.StdCtrls.TCustomButton') -- ResolveAncestry's
    /// candidate set is class/interface only, so it never links an alias ancestor and the
    /// whole VCL-inherited property surface (Align, Caption, Anchors, ...) loses its
    /// type. This walks UP the chain BRIDGING each unresolved ancestor NAME to its
    /// defining class via the scope-aware, alias-following FStore.ResolveTypeNameToClass
    /// (scope = the unit of the class that actually INHERITS that name at that hop, whose
    /// uses-clause / namespace prefix disambiguates e.g. Vcl from FMX -- see Climb's rule
    /// below), and returns the first KNOWN type declared for APropName above the break.
    /// '' when the walk still finds nothing (never fabricates a type).</summary>
    /// <param name="AClass"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <param name="APropName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ADecl"><!-- drag-lint:auto type -->out TSymbol</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: Climb(AClass, 0).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.ResolveDeclaredPropertyType.Step (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas)</para>
    /// <para>Calls: BodyOf, CrossesGuiFramework, Default, DRagLint.Convert.PropTree.TPropMemberResolver.ResolveViaBridgedAncestry.Climb, ParseTypeToken, PropTypeOn, ResolveTypeInScope, ScopeSymbolFor, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Create/0, System.SysUtils.LowerCase/1</para>
    /// <para>Mutates: ADecl (out)</para>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ResolveViaBridgedAncestry.Climb"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveViaBridgedAncestry(const AClass: TSymbol; const APropName: string;
      out ADecl: TSymbol): string;
    /// <param name="AClass"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;Int64&gt; -- Observed: Ids.ToArray.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto -->Known limitation: descendants are enumerated by NAME
    /// (FindDescendantNames -&gt; FindSymbolByExactNameAnywhere returns one homonym) and the
    /// recovered type is derived from the querying class's file scope. A shared bare property
    /// reachable from two differently-scoped subtrees (e.g. VCL TAlign vs FMX TAlignLayout) can
    /// receive a scope-ambiguous type, last-writer-wins. Bounded by the bare-only safety rule: the
    /// worst case is unknown -&gt; maybe-wrong, NEVER correct -&gt; wrong. Follow-up: scope-aware
    /// descendant resolution.
    ///
    /// Class ids of AClass + its transitive (resolved) ancestors + transitive descendants -- the
    /// connected tree reachable via RESOLVED edges. Used to propagate a recovered property type
    /// onto every bare same-named occurrence. Computed once per walked class (cached by the
    /// caller).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas)</para>
    /// <para>Calls: DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf, DRagLint.Convert.PropTree.TPropMemberResolver.ClosureClassIds.AddId, DRagLint.Core.Interfaces.ISymbolStore.FindDescendantNames, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolByExactNameAnywhere, DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
    /// <para>Reads: FStore</para>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClosureClassIds.AddId"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindDescendantNames"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolByExactNameAnywhere"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ClosureClassIds(const AClass: TSymbol): TArray<Int64>;
    /// <summary><!-- drag-lint:auto sum -->Stamp ATypeTok onto every class in AClassIds
    /// whose child property APropName exists AND is bare (empty signature). Best-effort;
    /// never overwrites an explicit type (the safety rule). Returns the number of rows
    /// updated.</summary>
    /// <param name="AClassIds"><!-- drag-lint:auto type -->const TArray&lt;Int64&gt;</param>
    /// <param name="APropName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ATypeTok"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->Integer</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas)</para>
    /// <para>Calls: DRagLint.Convert.PropTree.ParseTypeToken, DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName, DRagLint.Core.Interfaces.ISymbolStore.MemoizePropertyType</para>
    /// <para>Reads: FStore</para>
    /// <seealso cref="DRagLint.Convert.PropTree.ParseTypeToken"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.MemoizePropertyType"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function PropagateBareType(const AClassIds: TArray<Int64>;
      const APropName, ATypeTok: string): Integer;
    /// <summary><!-- drag-lint:auto sum -->The distinct property leaves (AFields False)
    /// or field / class-const leaves (AFields True, R4 -- see CollectFields) visible on
    /// AClass (own + inherited), each paired with the most-derived class that declares
    /// it. Dedupe by leaf name, one Seen set per call, so the two kinds never shadow each
    /// other.</summary>
    /// <param name="AClass"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <param name="AFields"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="AHidden"><!-- drag-lint:auto type -->TList&lt;TPropHiddenMember&gt;</param>
    /// <param name="AOrder"><!-- drag-lint:auto type -->out TArray&lt;TSymbol&gt;</param>
    /// <param name="ADeclaredBy"><!-- drag-lint:auto type -->out TArray&lt;TSymbol&gt;</param>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto -->ADeclaredBy hands back that class as a SYMBOL, not merely its
    /// qualified name: the caller needs its FileId to resolve the property's TYPE in the right unit
    /// scope (criterion 7, one layer below the ancestor climb -- a property inherited from
    /// Vcl.Controls.TControl must have its type resolved in Vcl.Controls, not in whatever unit the
    /// queried root happens to live in), and its QualifiedName for the cross-namespace refusal.
    /// Both come from the one symbol, so the two can never disagree about which class is meant.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.CollectFields (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas)</para>
    /// <para>Calls: DRagLint.Convert.PropTree.HiddenOf, DRagLint.Convert.PropTree.IsPrivateModifiers, DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain, DRagLint.Core.Interfaces.ISymbolStore.FindAllChildSymbols, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.LowerCase/1</para>
    /// <para>Reads: FStore</para>
    /// <para>Mutates: AOrder (out), ADeclaredBy (out)</para>
    /// <seealso cref="DRagLint.Convert.PropTree.HiddenOf"/>
    /// <seealso cref="DRagLint.Convert.PropTree.IsPrivateModifiers"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindAllChildSymbols"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CollectMembers(const AClass: TSymbol; AFields: Boolean; AHidden: TList<TPropHiddenMember>;
      out AOrder: TArray<TSymbol>; out ADeclaredBy: TArray<TSymbol>);
    /// <summary><!-- drag-lint:auto sum -->R4 (Task 4): the distinct FIELD/CONST leaves
    /// visible on AClass (own + inherited), each paired with the most-derived class that
    /// declares it. Dedupe by leaf name. Mirrors CollectMembers exactly (same ClassChain,
    /// most-derived-first shadowing) but filters skField/skConstDecl instead of
    /// skProperty, and is kept as a SEPARATE walk with its OWN Seen set -- deliberately
    /// NOT folded into the property walk (T2h: the one CollectMembers routine, called
    /// with AFields = True) -- so the property engine's already class-accurate (Task 3)
    /// behavior is never disturbed by this addition. skConstDecl (a class-scoped `const
    /// X: T = v;`) is included alongside skField because a typed class const is a
    /// required PAS-surface leaf too (read-only; see Walk's field loop).</summary>
    /// <param name="AClass"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <param name="AHidden"><!-- drag-lint:auto type -->TList&lt;TPropHiddenMember&gt;</param>
    /// <param name="AOrder"><!-- drag-lint:auto type -->out TArray&lt;TSymbol&gt;</param>
    /// <param name="ADeclaredIn"><!-- drag-lint:auto type -->out TArray&lt;string&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas)</para>
    /// <para>Calls: DRagLint.Convert.PropTree.TPropMemberResolver.CollectMembers</para>
    /// <para>Mutates: ADeclaredIn (out)</para>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.CollectMembers"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClosureClassIds"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CollectFields(const AClass: TSymbol; AHidden: TList<TPropHiddenMember>;
      out AOrder: TArray<TSymbol>; out ADeclaredIn: TArray<string>);
    /// <param name="ASym"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: SameText(ASym.Name,
    /// 'TComponent').</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors, DRagLint.Core.Model.TTypeAncestor.MatchesName, System.SysUtils.SameText/2</para>
    /// <para>Reads: FStore</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors"/>
    /// <seealso cref="DRagLint.Core.Model.TTypeAncestor.MatchesName"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsComponentType(const ASym: TSymbol): Boolean;
    function StaysReference(const pNode: TPropNode): Boolean;
  public
    /// <summary>Creates a resolver over one index.</summary>
    /// <param name="AStore">The open symbol store. Borrowed, not owned; the
    /// only write is the lazy MemoizePropertyType write-back (a no-op on a
    /// read-only store).</param>
    /// <param name="AOpts">ToPersistent (stop the ancestor climb at
    /// TPersistent/TObject) and TreatRefsAsLeaves apply; Depth is ignored --
    /// the resolver never recurses.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropCache.TPropMemberCache.Create (DRagLint.Convert.PropCache.pas), DRagLint.Convert.PropTree.FillBarePropertyTypes (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.ResolvePropertyDeclaredType (DRagLint.Convert.PropTree.pas)</para>
    /// <para>Calls: DRagLint.Core.DeclText.TDeclTextReader.Create, System.Generics.Collections.TDictionary.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FStore, FOpts, FChainCache, FTypeCache, FDeclText</para>
    /// <seealso cref="DRagLint.Core.DeclText.TDeclTextReader.Create"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClosureClassIds"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const AStore: ISymbolStore; const AOpts: TPropTreeOptions);
    /// <summary>Frees the memo tables and the declaring-line reader.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FDeclText, FTypeCache, FChainCache</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClosureClassIds"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.CollectFields"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.CollectMembers"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>The class-kind symbol a qualified class name names.</summary>
    /// <param name="AQName">Fully-qualified class name, e.g. 'Unit.TOuter'.</param>
    /// <returns>The defining body (a forward-declaration stub only when no
    /// body is indexed); Id = 0 when no class of that qualified name
    /// exists.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropCache.TPropMemberCache.DescendsFrom (DRagLint.Convert.PropCache.pas), DRagLint.Convert.PropCache.TPropMemberCache.MembersOf (DRagLint.Convert.PropCache.pas), DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf (DRagLint.Convert.PropTree.pas)</para>
    /// <para>Calls: Default, DRagLint.Convert.PropTree.IsForwardDeclClass, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName</para>
    /// <para>Returns: Default(TSymbol); FirstAny</para>
    /// <para>Reads: FStore</para>
    /// <seealso cref="DRagLint.Convert.PropTree.IsForwardDeclClass"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClosureClassIds"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveClassByQName(const AQName: string): TSymbol;
    /// <summary>A class and its resolved ancestors, most-derived first.</summary>
    /// <param name="ARoot">A class-kind symbol of this resolver's store.</param>
    /// <returns>ARoot, then every ancestor class the index resolves or the
    /// scope rule bridges; memoized per class id.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// Public since 1.26.1 for TPropMemberCache.DescendsFrom.
    /// ToPersistent stops the climb as for a property tree.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropCache.TPropMemberCache.DescendsFrom (DRagLint.Convert.PropCache.pas), DRagLint.Convert.PropTree.TPropMemberResolver.CollectMembers (DRagLint.Convert.PropTree.pas)</para>
    /// <para>Calls: BodyOf, CrossesGuiFramework, DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain.ClimbFrom, IsIndistinguishableFromClassRef, IsStopClass, ResolveTypeInScope, ScopeSymbolFor, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, TryAdd</para>
    /// <para>Returns: List.ToArray</para>
    /// <para>Reads: FChainCache</para>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain.ClimbFrom"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ClassChain(const ARoot: TSymbol): TArray<TSymbol>;
    /// <summary>The members of AClass, one level deep.</summary>
    /// <param name="AClass">A class-kind symbol of this resolver's store.</param>
    /// <param name="AMembers">Receives the property members (most-derived
    /// declaration wins) followed by the field / class-constant members, each
    /// with Path = its BARE name and every other TPropNode field filled as
    /// BuildPropTree fills it. Private members are absent, and a private
    /// redeclaration hides the ancestor's member of that name (ruling
    /// R11).</param>
    /// <param name="ATypes">Index-aligned with AMembers: the class a
    /// property's type resolved to (a reference leaf included); Id = 0 for a
    /// scalar, an unknown type, or a field.</param>
    /// <param name="AIsCompRef">Index-aligned with AMembers: True for a
    /// TComponent-typed property under TreatRefsAsLeaves -- a reference leaf,
    /// Kind='class' with IsClassTyped=False, never descended into.</param>
    /// <param name="AHidden">Receives the private / strict private members
    /// AMembers leaves out, one per name that is not otherwise returned, in
    /// the order met (properties, then fields) -- including a private
    /// redeclaration that hides an ancestor's member (R11). Never expanded;
    /// see TPropHiddenMember.</param>
    /// <remarks>
    /// A member is descended into only when MemberKind='property'
    /// and IsClassTyped is True. May memoize a recovered property type into
    /// the store (see BuildPropTree).
    /// <!-- drag-lint:auto -->One level of what used to be BuildPropTree's recursive Walk: the
    /// members of AClass with their type, default, accessor, visibility and component-ness decided
    /// exactly as the walk decided them, but with Path = the BARE member name and no recursion. The
    /// recursion (and its depth budget, cycle guard and Truncated flag) stays with the caller --
    /// BuildPropTree's Walk, or TPropMemberCache, which descends one path segment at a time.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropCache.TPropMemberCache.MembersOfSym (DRagLint.Convert.PropCache.pas)</para>
    /// <para>Calls: Default, DRagLint.Convert.PropTree.HiddenOf, DRagLint.Convert.PropTree.ParseTypeToken, DRagLint.Convert.PropTree.TPropMemberResolver.ClosureClassIds, DRagLint.Convert.PropTree.TPropMemberResolver.CollectFields, DRagLint.Convert.PropTree.TPropMemberResolver.CollectMembers, DRagLint.Convert.PropTree.TPropMemberResolver.IsComponentType, DRagLint.Convert.PropTree.TPropMemberResolver.PropagateBareType, DRagLint.Convert.PropTree.TPropMemberResolver.ResolveConstVisibilityByProximity, DRagLint.Convert.PropTree.TPropMemberResolver.ResolveDefaultFor (+15 more)</para>
    /// <para>Complexity: 31 (cyclomatic, outer body), 281 lines (full implementation)</para>
    /// <para>Reads: FStore</para>
    /// <para>Mutates: AMembers (out), ATypes (out), AIsCompRef (out), AHidden (out)</para>
    /// <seealso cref="DRagLint.Convert.PropTree.HiddenOf"/>
    /// <seealso cref="DRagLint.Convert.PropTree.ParseTypeToken"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClosureClassIds"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.CollectFields"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.CollectMembers"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ResolveMembers(const AClass: TSymbol; out AMembers: TArray<TPropNode>;
      out ATypes: TArray<TSymbol>; out AIsCompRef: TArray<Boolean>;
      out AHidden: TArray<TPropHiddenMember>);
    /// <summary>The type an ANCESTOR declares for a property of AClass, and
    /// that ancestor -- the same two-step climb ResolveMembers runs for a bare
    /// re-publication ('property Text;').</summary>
    /// <param name="AClass">The class that owns the property row. A class-kind
    /// symbol of this resolver's store.</param>
    /// <param name="APropName">The property's bare name.</param>
    /// <param name="ADeclaringClass">Receives the ancestor class whose
    /// same-named property carries the type; Id = 0 when none was found.</param>
    /// <returns>The type token (e.g. 'string'), or '' when no ancestor declares
    /// one.</returns>
    /// <remarks>
    /// Resolved ancestors first (GetTransitiveAncestors), then the
    /// scope-aware bridge across an unresolved ancestor edge (bounded by a
    /// visited set and MAX_BRIDGE_DEPTH). Performs NO writes.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.FillBarePropertyTypes (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.ResolvePropertyDeclaredType (DRagLint.Convert.PropTree.pas)</para>
    /// <para>Calls: DRagLint.Convert.PropTree.TPropMemberResolver.ResolveDeclaredPropertyType.IsRepublication, DRagLint.Convert.PropTree.TPropMemberResolver.ResolveDeclaredPropertyType.Step, ResolveInheritedType, ResolveViaBridgedAncestry, Trim</para>
    /// <para>Returns: Step(AClass, ADeclaringClass)</para>
    /// <para>Mutates: ADeclaringClass (out)</para>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ResolveDeclaredPropertyType.IsRepublication"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ResolveDeclaredPropertyType.Step"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain"/>
    /// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ClosureClassIds"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveDeclaredPropertyType(const AClass: TSymbol; const APropName: string;
      out ADeclaringClass: TSymbol): string;
  end;

  /// <summary>What hover needs to say about a property's type.</summary>
  /// <remarks>
  /// Produced by ResolvePropertyDeclaredType.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.PropTree.pas) ?, DRagLint.Convert.PropTree.initialization (DRagLint.Convert.PropTree.pas) ?, DRagLint.Convert.PropTree.ResolvePropertyDeclaredType (DRagLint.Convert.PropTree.pas), DRagLint.Symbol.Describe.DescribeDeclaredType (DRagLint.Symbol.Describe.pas) ?</para>
  /// <para>Used in units: DRagLint.Convert.PropTree, DRagLint.Symbol.Describe</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDeclaredPropType = record
    /// <summary>The declared type token, e.g. 'string'; '' when unresolved.</summary>
    TypeName  : string ;
    /// <summary>Qualified name of the ANCESTOR class whose declaration carries
    /// the type; '' when the property declares its own type, or none was
    /// found.</summary>
    DeclaredIn: string ;
    /// <summary>True when this call stamped the recovered type into the
    /// store (writable stores only).</summary>
    Memoized  : Boolean;
  end;

/// <summary>Resolves the declared type of a property row, climbing to the
/// ancestor that declares it when the row is a bare re-publication
/// ('property Text;'), and memoizes a recovered type.</summary>
/// <param name="AStore">The store that owns AProp. May be read-only.</param>
/// <param name="AProp">A property-kind symbol of AStore. Any other kind, or
/// Id &lt;= 0, yields an empty result.</param>
/// <returns>TypeName + DeclaredIn; both '' when nothing is known. A row with
/// its own type and accessors returns that type with DeclaredIn=''.</returns>
/// <remarks>
/// A row is a re-publication when it carries no accessor (prop_access empty).
/// Its type comes from its own Signature when one was memoized earlier, else
/// from TPropMemberResolver.ResolveDeclaredPropertyType -- the converter's
/// climb, not a copy of it. A recovered type is written back with
/// ISymbolStore.MemoizePropertyType onto the row AND onto every bare
/// same-named row of the resolved ancestors between it and the declaring
/// class -- a no-op on a read-only store, never an error. Every RESOLVED
/// answer is also kept in a process-wide session cache keyed by store
/// instance + row id + qualified name + line, so a read-only library index
/// pays the climb once per session; a miss is never cached (its ancestor may
/// be indexed later), and ClearPropertyDeclaredTypeCache drops the cache when
/// a store is reopened. The type is parsed whole: generic arguments and an
/// index parameter list ('[I: Integer]: TFoo' gives 'TFoo') never truncate it.
/// Thread-safe (the cache is locked); the store itself must not be mutated
/// concurrently.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Symbol.Describe.DescribeDeclaredType (DRagLint.Symbol.Describe.pas)</para>
/// <para>Calls: Default, DRagLint.Convert.PropTree.DeclTypeCacheKey, DRagLint.Convert.PropTree.MemoizeChainBetween, DRagLint.Convert.PropTree.ParseTypeToken, DRagLint.Convert.PropTree.TPropMemberResolver.Create, DRagLint.Convert.PropTree.TPropMemberResolver.ResolveDeclaredPropertyType, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Core.Interfaces.ISymbolStore.MemoizePropertyType, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Clear, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.Trim</para>
/// <para>Returns: Default(TDeclaredPropType)</para>
/// <para>Complexity: 17 (cyclomatic, outer body), 61 lines (full implementation)</para>
/// <seealso cref="DRagLint.Convert.PropTree.DeclTypeCacheKey"/>
/// <seealso cref="DRagLint.Convert.PropTree.MemoizeChainBetween"/>
/// <seealso cref="DRagLint.Convert.PropTree.ParseTypeToken"/>
/// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.Create"/>
/// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.ResolveDeclaredPropertyType"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolvePropertyDeclaredType(const AStore: ISymbolStore;
  const AProp: TSymbol): TDeclaredPropType;

/// <summary>Drops every answer held in the session cache of
/// ResolvePropertyDeclaredType.</summary>
/// <remarks>
/// Call when a store is reopened or an index run over it completed
/// (the LSP does so in ReindexFinished): the cache key carries the store
/// INSTANCE, and a reopened store can reuse a freed instance's address over
/// changed rows. Thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.LSP.Server.TLSPServer.IndexStateFor (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ReopenDb (DRagLint.LSP.Server.pas)</para>
/// <para>Calls: System.Generics.Collections.TDictionary.Clear</para>
/// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ClearPropertyDeclaredTypeCache;

type
  /// <summary>What one FillBarePropertyTypes pass did.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.PropTree.pas) ?, DRagLint.CLI.IndexRun.RunLinkStages (DRagLint.CLI.IndexRun.pas) ?, DRagLint.Convert.PropTree.FillBarePropertyTypes (DRagLint.Convert.PropTree.pas)</para>
  /// <para>Used in units: DRagLint.CLI.IndexRun, DRagLint.Convert.PropTree</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPropTypeFillStats = record
    /// <summary>Bare re-publication rows the pass examined.</summary>
    Candidates: Integer;
    /// <summary>Rows whose stored type was written (new or changed).</summary>
    Filled    : Integer;
    /// <summary>Candidates no ancestor in the store declares a type for.</summary>
    Unresolved: Integer;
    /// <summary>Candidates that needed the bridged climb (an unresolved
    /// ancestor edge on the way).</summary>
    Bridged   : Integer;
  end;

/// <summary>The index-time post-pass: stores the declared type of every bare
/// re-published property ('published property Text;') on its own row, so no
/// reader (hover, the read-only LSP, a library DB) has to climb at run time.</summary>
/// <param name="AStore">A WRITABLE store whose ancestry is already resolved
/// (run after the ancestry link stage). A read-only store fills nothing.</param>
/// <param name="ASinceUnix">0 = re-check every bare row (first fill, format
/// bump). Otherwise only the rows ISymbolStore.FindPropertyFillCandidates scopes
/// to files parsed at or after this time (and same-named rows of the
/// properties those files declare) -- the incremental cost.</param>
/// <returns>Candidates examined, rows written, rows left unresolved.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// A row is bare when it has no accessor (prop_access empty) and its signature
/// is empty or a memo (': T', the one format MemoizePropertyType writes; the
/// extractor never emits a leading colon). Accessor-less rows WITH an
/// extracted type (dispinterface properties) declare their type and are left
/// alone. The declaring class is the nearest RESOLVED ancestor whose same-named
/// row declares a type (a walk of GetTransitiveAncestors); only when
/// an unresolved ancestor edge breaks the chain does the pass fall back to
/// TPropMemberResolver.ResolveDeclaredPropertyType (the converter's bridged
/// climb, not a copy). The FULL type ('TDictionary&lt;string, Integer&gt;'
/// intact) is read from the declaring row, so a stale memo on an intermediate re-publication can
/// never be copied down. Writes go through ISymbolStore.MemoizePropertyType
/// and only when the stored type differs. Not an extraction change: no
/// DRAGLINT_EXTRACTOR_VERSION bump. Not thread-safe; call from the indexing
/// thread.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.RunLinkStages (DRagLint.CLI.IndexRun.pas)</para>
/// <para>Calls: Copy, Default, DRagLint.Convert.PropTree.FillBarePropertyTypes.CanBridge, DRagLint.Convert.PropTree.FillBarePropertyTypes.RowOn, DRagLint.Convert.PropTree.FullPropTypeOf, DRagLint.Convert.PropTree.SignatureDeclaresType, DRagLint.Convert.PropTree.TPropMemberResolver.Create, DRagLint.Convert.PropTree.TPropMemberResolver.ResolveDeclaredPropertyType, DRagLint.Core.Interfaces.ISymbolStore.FindPropertyFillCandidates, DRagLint.Core.Interfaces.ISymbolStore.ForgetPropertyType (+11 more)</para>
/// <para>Returns: Default(TPropTypeFillStats)</para>
/// <para>Complexity: 21 (cyclomatic, outer body), 133 lines (full implementation)</para>
/// <seealso cref="DRagLint.Convert.PropTree.FillBarePropertyTypes.CanBridge"/>
/// <seealso cref="DRagLint.Convert.PropTree.FillBarePropertyTypes.RowOn"/>
/// <seealso cref="DRagLint.Convert.PropTree.FullPropTypeOf"/>
/// <seealso cref="DRagLint.Convert.PropTree.SignatureDeclaresType"/>
/// <seealso cref="DRagLint.Convert.PropTree.TPropMemberResolver.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FillBarePropertyTypes(const AStore: ISymbolStore;
  ASinceUnix: Int64): TPropTypeFillStats;

const
  /// <summary>schema_meta key the indexer stamps after a FillBarePropertyTypes
  /// run; a run that parsed nothing skips the pass while it reads
  /// PROP_TYPES_FORMAT.</summary>
  PROP_TYPES_META_KEY = 'prop_types_filled';
  /// <summary>Version of the stored fill, the prefix of the marker value
  /// '&lt;format&gt;;&lt;unix start of the last pass&gt;'. Bump when the stored form or the resolution
  /// changes, so every index is re-filled (and fully re-bridged) on its next run.</summary>
  PROP_TYPES_FORMAT   = '1';

implementation

uses
  System.IOUtils,  { TFile -- still used elsewhere in this unit }
  System.StrUtils; { PosEx, MatchStr }

type
  /// <summary>What a property declaration says about its `default`.</summary>
  /// <remarks>Three outcomes, deliberately: collapsing dcAbsent into
  /// dcNoDefault is what made a BARE REDECLARATION ('property AutoSize;',
  /// which keeps the ancestor's default) report as having none.</remarks>
  TDefaultClause = (dcAbsent, dcNoDefault, dcValue);

const
  // Hop cap for the bridged ancestor climb, beside its visited-name set. A real
  // VCL / DevExpress chain is ~10-15 classes deep; this only stops a cycle the
  // name set cannot see (two spellings of one class).
  MAX_BRIDGE_DEPTH = 32;
  // The session cache of ResolvePropertyDeclaredType is dropped wholesale at
  // this size: a hover session touches a few hundred properties, never this many.
  MAX_DECL_TYPE_CACHE = 20000;

// Parse the declared type out of a property Signature. Skips a leading index
// parameter list ('[I: Integer]: TFoo'), handles a leading ': ' (some rows
// carry it, some do not), keeps generic arguments whole
// ('TDictionary<string, Integer>': whitespace inside balanced <> [] () is part
// of the type), and stops at depth 0 on whitespace or ';' -- i.e. before
// read / write / index / default / stored. Returns '' when nothing parseable
// remains (an empty / accessor-only signature).
function ParseTypeToken(const ASignature: string): string;
var
  S    : string;
  P    : Integer;
  Depth: Integer;
  Tok  : string;
  Low  : string;
begin
  Result:= '';
  S:= Trim(ASignature);
  if S = '' then Exit;
  // An indexed property: skip the balanced '[...]' parameter list.
  if S[1] = '[' then
  begin
    Depth:= 0;
    for P:= 1 to Length(S) do
    begin
      if S[P] = '[' then Inc(Depth)
      else if S[P] = ']' then
      begin
        Dec(Depth);
        if Depth = 0 then
        begin
          S:= Trim(Copy(S, P + 1, MaxInt));
          Break;
        end;
      end;
    end;
    if Depth <> 0 then Exit; // unbalanced: nothing trustworthy
  end;
  // Trim a single leading ':' then re-trim whitespace.
  if (S <> '') and (S[1] = ':') then S:= Trim(Copy(S, 2, MaxInt));
  if S = '' then Exit;
  // Take the type up to depth-0 whitespace / ';'.
  Tok  := '';
  Depth:= 0;
  for P:= 1 to Length(S) do
  begin
    if CharInSet(S[P], ['<', '[', '(']) then Inc(Depth)
    else if CharInSet(S[P], ['>', ']', ')']) and (Depth > 0) then Dec(Depth)
    else if (Depth = 0) and CharInSet(S[P], [' ', #9, #13, #10, ';']) then Break;
    Tok:= Tok + S[P];
  end;
  Low:= LowerCase(Tok);
  if (Low = 'read') or (Low = 'write') then Exit; // accessor-only; no type
  Result:= Tok;
end;

// True when the type name is one we should stop the ancestor climb at (root of
// the published-property surface) when ToPersistent is on.
function IsStopClass(const AName: string): Boolean;
var
  Low: string;
begin
  Low:= LowerCase(Trim(AName));
  Result:= (Low = 'tpersistent') or (Low = 'tobject');
end;

// True when a class symbol's declaration is INDISTINGUISHABLE, in the index as
// it exists on disk, from a class-REFERENCE declaration
// ('TWinControlClass = class of TWinControl;'). The parser emits such a
// declaration as kind='class' with heritage='TWinControl' spanning a single
// line -- byte-for-byte the same shape it emits for a genuine one-line subclass
// ('EFIBInterBaseError = class(EFIBError) end;'): same kind, empty signature,
// empty modifiers, single line, non-empty heritage. VERIFIED against
// library-Win64.sqlite: all five TWinControlClass rows and the fib/FIBDataSet
// one-line subclasses are identical on every stored column.
//
// This matters because a class REFERENCE does not inherit an instance property
// surface -- `class of TWinControl` has no Align, no Font, no Left. Bridging
// such an edge would hand the conversion editor thousands of leaves that cannot
// be assigned (measured: Vcl.Controls.TControl's FloatingDockSiteClass alone
// expanded from 1 leaf to 2957). Telling the two constructs apart needs a
// parser/schema change and therefore a RE-INDEX, which the query-time fallback
// exists precisely to avoid, so the fallback applies the same policy as the
// rest of this engine: when unsure, don't claim -- it declines to bridge from
// one, leaving those chains exactly where they stop today.
//
// Only the query-time FALLBACK consults this. Edges the indexer already
// resolved keep their current behaviour untouched (this changes nothing about
// them), and the bare-property-type walk (ResolveViaBridgedAncestry) never
// needs it: a class reference declares no properties, so that walk cannot
// reach one as a property-declaring class.
function IsIndistinguishableFromClassRef(const ASym: TSymbol): Boolean;
begin
  Result:= (ASym.Kind = skClass) and (ASym.Heritage.Trim <> '') and
           (ASym.EndLine <= ASym.StartLine);
end;

// Normalize ONE raw heritage token to the form stored in
// type_ancestors.ancestor_name: trim, drop a generic argument list
// (TList<TFoo> -> TList), then take the dotted tail
// (System.Classes.TComponent -> TComponent). Deliberately mirrors
// DRagLint.Storage.SQLite's NormalizeAncestorName (kept local -- that one is
// unit-private) so a heritage token and the ancestor_name row the indexer
// derived FROM it compare equal by construction.
function NormalizeHeritageToken(const ARaw: string): string;
var
  S: string ;
  P: Integer;
begin
  S:= Trim(ARaw);
  P:= Pos('<', S);
  if P > 0 then S:= Trim(Copy(S, 1, P - 1));
  P:= LastDelimiter('.', S);
  if P > 0 then S:= Copy(S, P + 1, MaxInt);
  Result:= Trim(S);
end;

// True when AName is one of AHeritage's OWN entries -- i.e. the class carrying
// AHeritage is the one that DIRECTLY inherits/implements AName. Splits on
// TOP-LEVEL commas only (mirrors DRagLint.Storage.SQLite's SplitHeritageList,
// so a generic ancestor's own comma -- TDictionary<string, Integer> -- does not
// split the list) and compares each token through NormalizeHeritageToken.
// Used by the query-time ancestor fallback to find WHICH class in a transitive
// closure actually declares an unresolved ancestor name, so that name is
// resolved in THAT class's unit scope (design criterion 7) rather than in the
// scope of whatever class the walk happened to start from.
function HeritageDeclares(const AHeritage, AName: string): Boolean;
var
  Depth: Integer;
  Start: Integer;
  i    : Integer;
  Ch   : Char   ;
begin
  Result:= False;
  if (Trim(AHeritage) = '') or (Trim(AName) = '') then Exit;
  Depth:= 0;
  Start:= 1;
  for i:= 1 to Length(AHeritage) do
  begin
    Ch:= AHeritage[i];
    if Ch = '<' then Inc(Depth)
    else if Ch = '>' then Dec(Depth)
    else if (Ch = ',') and (Depth <= 0) then
    begin
      if SameText(NormalizeHeritageToken(Copy(AHeritage, Start, i - Start)), AName) then Exit(True);
      Start:= i + 1;
    end;
  end;
  if Start <= Length(AHeritage) then
    Result:= SameText(NormalizeHeritageToken(Copy(AHeritage, Start, MaxInt)), AName);
end;

// The class whose OWN heritage lists AName -- i.e. the class actually doing the
// inheriting at this hop, which is the scope an unresolved ancestor name must be
// resolved in (design criterion 7). AKnown is the current hop's class followed
// by the resolved classes of its ancestor closure, most-derived first, so the
// first match is the nearest declarer.
//
// LAST RESORT, stated plainly: when NO class in AKnown declares AName -- e.g.
// the declaring class is an INTERFACE, which never enters AKnown -- this returns
// AFallback, the class the current hop is climbing FROM. At the outermost call
// that IS the queried root, so in exactly that residual case the name is
// resolved in the root's unit. That is the criterion-7 defect at reduced radius,
// not its absence: it is confined to closures whose declarer is not a class, and
// it is one reason the caller ALSO applies CrossesGuiFramework below rather than
// trusting the derived scope on its own.
function ScopeSymbolFor(const AKnown: TList<TSymbol>; const AFallback: TSymbol;
  const AName: string): TSymbol;
var
  K: TSymbol;
begin
  Result:= AFallback;
  if not Assigned(AKnown) then Exit;
  for K in AKnown do
    if HeritageDeclares(K.Heritage, AName) then Exit(K);
end;

// The "which two namespaces are mutually exclusive" question -- {Vcl, FMX} --
// is answered ONCE, by DRagLint.Core.Model.IsGuiFrameworkPrefix, which this
// unit's CrossesGuiFramework (the REFUSE side) and DRagLint.Storage.SQLite's
// ancestry-derived framework anchor (the SELECT side) both call. It used to be
// defined here; it moved to the shared base unit when the select side needed it
// too, so the pair is never spelled out twice. Semantics unchanged.

// True when binding AInheritor to ACandidate would cross between the two
// CONFLICTING GUI FRAMEWORKS -- the guard behind design criterion 5, "SHALL
// NEVER select an FMX.* ancestor for a Vcl.* class, nor the reverse".
//
// WHY THIS IS NEEDED ON TOP OF THE SHARED SCOPE RULE. ResolveTypeNameToClass ->
// PickCandidate short-circuits on a SINGLE candidate (DRagLint.Storage.SQLite:
// 'if Length(Types) = 1 then Exit(Types[0])'), so PickAncestorCandidateByScope
// -- and with it rule 3's namespace check -- is consulted ONLY when two or more
// same-named candidates exist. A Vcl-scoped class whose ancestor name or
// property type resolves to the ONE class of that name, living in an FMX unit,
// would otherwise be accepted with no scope check at all.
//
// SCOPE OF THE REFUSAL -- read this before widening it. It refuses ONLY
// Vcl-vs-FMX. It is NOT a general "different namespace" veto, and an earlier
// revision of this function that WAS one had to be narrowed: refusing on any
// differing prefix vetoed the whole RTL surface referenced from VCL. Measured on
// library-Win64.sqlite, that silently degraded correct, unambiguous resolutions
// to 'scalar' -- 'Vcl.Controls.TControl.Action: TBasicAction' (declared in
// System.Classes, 137 descendants, on 5 of the 6 baseline qnames),
// 'TWinControl.AlignControlList: TList', 'Vcl.Menus.*.PopupComponent:
// TComponent', and every 'PResource'-typed property. Those are not ambiguous and
// not cross-framework; they are ordinary VCL-uses-RTL references.
//
// Criterion 5 says "never select an FMX.* ancestor for a Vcl.* class, nor the
// reverse". It does not say "never cross a namespace". Selecting BY namespace
// affinity is a sound heuristic and the select side (PickAncestorCandidateByScope
// rule 3) stays generic for exactly that reason; refusing BY namespace difference
// is not sound, because most namespace differences are legitimate.
//
// Both segments come from DRagLint.Core.Model.UnitFrameworkPrefix -- the same
// leading-dotted-segment notion the select-side rule uses, one definition. An
// UNDOTTED unit yields '', which is not a GUI framework prefix, so it is never
// refused: that is what keeps the real third-party roots working
// ('cxButtons.TcxCustomButton' -> 'Vcl.StdCtrls.TCustomButton', 'Abcbtn.*' ->
// 'Vcl.Controls.*'). The Vcl/FMX pair itself is named explicitly rather than
// derived -- see DRagLint.Core.Model.IsGuiFrameworkPrefix for why, and for the
// one place it is written down.
{ CrossesGuiFramework MOVED to DRagLint.Core.Model (v: merge main ->
  autodoc-phase3). It was local here; the storage layer's late-ancestor
  resolution needs the SAME refusal, and this unit cannot be a dependency of
  that one. Two copies of a criterion-5 predicate is how criterion 5 ends up
  enforced on one path and not the other -- which is exactly what happened, and
  what run_proptree_ancestor_climb / run_proptree_prop_type_scope caught. The
  call sites below are unchanged; the declaration now lives beside
  UnitFrameworkPrefix and IsGuiFrameworkPrefix, which it is built from. }

const
  // Hard cap on how many BRIDGED hops ClassChain's query-time fallback may
  // take from one starting class. Belt-and-braces next to the visited-class-id
  // set (which alone already terminates the climb, since every recursion must
  // first add a class id never seen on this chain): a malformed or
  // self-referential index must not be able to spin, and no real Object Pascal
  // hierarchy is anywhere near this deep. Matches GetTransitiveAncestors' own
  // 64-hop BFS bound (DRagLint.Storage.SQLite.pas).
  CMaxBridgedChainDepth = 64;

// True for a member whose own declared section is private or strict private.
// Owner ruling 2026-09-30: such a member is NEVER resolved, cached or expanded,
// on any surface -- it is invisible outside its unit, so no conversion rule and
// no .dfm can name it. Applied where CollectMembers / CollectFields admit a member,
// and again (ResolveMembers) after a blank Modifiers was recovered.
function IsPrivateModifiers(const AModifiers: string): Boolean;
var
  Vis: string;
begin
  Vis   := LowerCase(Trim(AModifiers));
  Result:= (Vis = 'private') or (Vis = 'strict private');
end;

// A TPropHiddenMember for a member left out as private (owner ruling R12).
function HiddenOf(const AName, AModifiers, ADeclaredIn: string): TPropHiddenMember;
begin
  Result.Name      := AName;
  Result.Visibility:= LowerCase(Trim(AModifiers));
  Result.DeclaredIn:= ADeclaredIn;
end;

{ TPropMemberResolver }

constructor TPropMemberResolver.Create(const AStore: ISymbolStore; const AOpts: TPropTreeOptions);
begin
  inherited Create;
  FStore     := AStore;
  FOpts      := AOpts;
  FChainCache:= TDictionary<Int64 , TArray<TSymbol>>.Create;
  FTypeCache := TDictionary<string, TSymbol        >.Create;
  FDeclText  := TDeclTextReader.Create(AStore);
end;

destructor TPropMemberResolver.Destroy;
begin
  FDeclText  .Free;
  FTypeCache .Free;
  FChainCache.Free;
  inherited Destroy;
end;

// The declaring source text of ASym, StartLine..EndLine joined with a space.
// Empty when the file is unreadable or the range is nonsense -- an empty
// result means "unknown", never "no default".
function TPropMemberResolver.DeclTextOf(const ASym: TSymbol): string;
begin
  Result:= FDeclText.TextOf(ASym);
end;

// True when ALow_ has AWord as a whole word starting at APos (so 'default'
// inside 'nodefault' or 'DefaultDrawing' does not match).
function IsWholeWordAt(const ALow: string; APos, ALen: Integer): Boolean;
begin
  Result:= ((APos = 1) or (not CharInSet(ALow[APos - 1], ['a'..'z', '0'..'9', '_']))) and
           ((APos + ALen > Length(ALow)) or
            (not CharInSet(ALow[APos + ALen], ['a'..'z', '0'..'9', '_'])));
end;

function HasWholeWord(const ALow, AWord: string): Boolean;
var P: Integer;
begin
  Result:= False;
  P:= 1;
  repeat
    P:= PosEx(AWord, ALow, P);
    if P = 0 then Exit(False);
    if IsWholeWordAt(ALow, P, Length(AWord)) then Exit(True);
    Inc(P, Length(AWord));
  until False;
end;

// Classifies a property declaration's `default` clause. THREE outcomes, not
// two -- collapsing them is what made bare redeclarations report no default:
//
//   dcValue    -- `default <X>`; AValue is the raw token, verbatim.
//   dcNoDefault-- `nodefault`. An EXPLICIT cancellation of an inherited
//                 default (real and common: `property Color nodefault;`).
//                 It must STOP the ancestor walk, not continue it.
//   dcAbsent   -- no clause at all. For a BARE REDECLARATION
//                 (`property AutoSize;`, used to raise visibility) Delphi
//                 keeps the ancestor's default, so the caller walks UP.
//                 A bare `default;` lands here too: that is the default-ARRAY-
//                 PROPERTY directive and carries no value; array properties
//                 are not DFM-streamed, so walking up is harmless.
function ClassifyDefaultClause(const ADeclText: string; out AValue: string): TDefaultClause;  // dl:ok cyclomatic-complexity@e102, too-many-exit-points@70a2 -- REVIEWED 2026-11-22 SLZ-S07: cyclomatic-complexity measured cyclomatic complexity 31 (max 30), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a); too-many-exit-points measured 8 Exit statements (max 5), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
const
  KW_PROPERTY = 'property';
var
  LowText: string ;
  P, i, j: Integer;
  Depth  : Integer; { bracket nesting while capturing a SET default }
  Tok    : string ;
begin
  AValue := '';
  LowText:= LowerCase(ADeclText);
  if ADeclText = '' then Exit(dcAbsent);
  { 1.25.2: a property's indexed span starts at its ATTRIBUTES. Bde.DBTables
    declares `[Default(False)]` on the line above `property CachedUpdates:
    Boolean ... default False;`, and the search below took the attribute's
    `Default(` for the directive -- 'CachedUpdates = (False)]' went into the
    .dfm and Delphi's reader refused it. Clauses are read from the `property`
    keyword on; an attribute is never a clause. }
  P:= 1;
  repeat
    P:= PosEx(KW_PROPERTY, LowText, P);
    if (P = 0) or IsWholeWordAt(LowText, P, Length(KW_PROPERTY)) then Break;
    Inc(P, Length(KW_PROPERTY));
  until False;
  if P > 1 then Exit(ClassifyDefaultClause(Copy(ADeclText, P, MaxInt), AValue));
  if HasWholeWord(LowText, 'nodefault') then Exit(dcNoDefault);

  { A `stored` clause other than `stored True` DESTROYS the sparse-DFM premise,
    so there is no usable default here even when a `default` clause is present.

    "absent ==> the value equals the declared default" holds only for a
    property that is streamed unconditionally. The VCL's own Color is the
    case that matters -- Vcl.Controls.pas:1996 declares it

      property Color: TColor read FColor write SetColor
        stored IsColorStored default clWindow;

    With ParentColor=True, IsColorStored is False and Color is omitted
    REGARDLESS of its value. Reading that absence as clWindow and then writing
    it across is doubly wrong: the value may be different, and TControl.SetColor
    clears FParentColor, so the converted control silently stops inheriting its
    parent's colour. DevExpress carries many `stored IsXStored` pairs too.

    dcAbsent is the honest answer -- "cannot tell" -- and the caller already
    treats that as unknown and reports it rather than inventing a value.
    `stored True` is the explicit form of the default and stays usable. }
  P:= 1;
  repeat
    P:= PosEx('stored', LowText, P);
    if P = 0 then Break;
    if IsWholeWordAt(LowText, P, 6) then  // dl:ok magic-literal@95a4 -- REVIEWED 2026-11-22 SLZ-S07: magic-literal 6 is a length/offset/limit tied to the literal, format or loop on this line; kept inline under the SLZ batch default (Q10 a); where it repeats in the unit a shared named constant is a follow-up
    begin
      i:= P + 6;  // dl:ok magic-literal@37d0 -- REVIEWED 2026-11-22 SLZ-S07: magic-literal 6 is a length/offset/limit tied to the literal, format or loop on this line; kept inline under the SLZ batch default (Q10 a); where it repeats in the unit a shared named constant is a follow-up
      while (i <= Length(LowText)) and CharInSet(LowText[i], [' ', #9]) do Inc(i);
      j:= i;
      while (j <= Length(LowText)) and (not CharInSet(LowText[j], [' ', #9, ';'])) do Inc(j);
      if not SameText(Copy(ADeclText, i, j - i), 'True') then Exit(dcAbsent);
      Break;
    end;
    Inc(P, 6);  // dl:ok magic-literal@e97f -- REVIEWED 2026-11-22 SLZ-S07: magic-literal 6 is a length/offset/limit tied to the literal, format or loop on this line; kept inline under the SLZ batch default (Q10 a); where it repeats in the unit a shared named constant is a follow-up
  until False;

  P:= 1;
  repeat
    P:= PosEx('default', LowText, P);
    if P = 0 then Exit(dcAbsent);
    if IsWholeWordAt(LowText, P, 7) then Break;  // dl:ok magic-literal@1d4b -- REVIEWED 2026-11-22 SLZ-S07: magic-literal 7 is a length/offset/limit tied to the literal, format or loop on this line; kept inline under the SLZ batch default (Q10 a); where it repeats in the unit a shared named constant is a follow-up
    Inc(P, 7);  // dl:ok magic-literal@0279 -- REVIEWED 2026-11-22 SLZ-S07: magic-literal 7 is a length/offset/limit tied to the literal, format or loop on this line; kept inline under the SLZ batch default (Q10 a); where it repeats in the unit a shared named constant is a follow-up
  until False;

  i:= P + 7;  // dl:ok magic-literal@ef2b -- REVIEWED 2026-11-22 SLZ-S07: magic-literal 7 is a length/offset/limit tied to the literal, format or loop on this line; kept inline under the SLZ batch default (Q10 a); where it repeats in the unit a shared named constant is a follow-up
  while (i <= Length(ADeclText)) and CharInSet(ADeclText[i], [' ', #9]) do Inc(i);

  { A SET default is a bracketed list and contains spaces:
    `property Anchors: TAnchors ... default [akLeft, akTop];`. Stopping at the
    first space truncated it to `[akLeft,` -- harmless while nothing emitted
    the value, and a MALFORMED .dfm once D3 started writing it out. Set
    defaults are pervasive in the VCL (Anchors, BorderIcons, Options...), so
    this is the common case, not an exotic one.

    An UNBALANCED bracket yields dcAbsent rather than a partial token: an
    unreadable declaration is unknown, and inventing half a value is the one
    outcome worse than admitting we cannot tell. }
  if (i <= Length(ADeclText)) and (ADeclText[i] = '[') then
  begin
    Depth:= 0;
    j:= i;
    while j <= Length(ADeclText) do
    begin
      if ADeclText[j] = '[' then Inc(Depth)
      else if ADeclText[j] = ']' then
      begin
        Dec(Depth);
        if Depth = 0 then Break;
      end;
      Inc(j);
    end;
    if (Depth <> 0) or (j > Length(ADeclText)) then Exit(dcAbsent);
    AValue:= Trim(Copy(ADeclText, i, j - i + 1));
    Exit(dcValue);
  end;

  j:= i;
  while (j <= Length(ADeclText)) and (not CharInSet(ADeclText[j], [' ', #9, ';'])) do Inc(j);
  Tok:= Trim(Copy(ADeclText, i, j - i));
  if Tok = '' then Exit(dcAbsent); { bare `default;` -- array-property directive }
  AValue:= Tok;
  Result:= dcValue;
end;

// True when a class symbol is a mere forward declaration ('TFoo = class;')
// rather than the real body. A forward decl spans a single line and carries no
// heritage; the parser emits it as a separate skClass symbol with no property
// children. DevExpress forward-declares nearly every class, so resolving a
// qname to the stub yields 0 properties -- ResolveClassByQName must skip it.
function IsForwardDeclClass(const S: TSymbol): Boolean;
begin
  Result:= (S.Heritage.Trim = '') and (S.EndLine <= S.StartLine);
end;

// Resolve a class qname/name to its class-kind defining symbol; Id=0 if none.
// Prefers the real body over a forward-declaration stub (both are indexed as
// separate skClass symbols for a forward-declared class); falls back to the
// first skClass if only stubs exist.
function TPropMemberResolver.ResolveClassByQName(const AQName: string): TSymbol;
var
  Cands   : TArray<TSymbol>;
  S       : TSymbol         ;
  FirstAny: TSymbol         ;
  HaveAny : Boolean         ;
begin
  Result  := Default(TSymbol);
  FirstAny:= Default(TSymbol);
  HaveAny := False;
  Cands   := FStore.FindSymbolsByQualifiedName(AQName);
  for S in Cands do
    if S.Kind = skClass then
    begin
      if not HaveAny then
      begin
        FirstAny:= S;
        HaveAny:= True;
      end;
      if not IsForwardDeclClass(S) then Exit(S); // the real body -- prefer it
    end;
  if HaveAny then Result:= FirstAny; // only forward stubs found -- best effort
end;

// If ASym is a forward-declaration stub, re-resolve to the defining body by
// qname (the body carries the property children); otherwise return ASym as-is.
// type_ancestors / GetSymbolById can hand back the stub for a forward-declared
// ancestor, so every place that reads an ancestor's children must go via this.
function TPropMemberResolver.BodyOf(const ASym: TSymbol): TSymbol;
var
  Body: TSymbol;
begin
  Result:= ASym;
  if (ASym.Id > 0) and (ASym.Kind = skClass) and IsForwardDeclClass(ASym) then
  begin
    Body:= ResolveClassByQName(ASym.QualifiedName);
    if (Body.Id > 0) and not IsForwardDeclClass(Body) then Result:= Body;
  end;
end;

// The default that actually governs streaming for APropName on AClass.
//
// Starts at the most-derived declaration and walks the ancestor chain while
// each declaration is a bare redeclaration -- MIRRORS ResolveInheritedType /
// ResolveInheritedVisibility / the prop_access resolution, which resolve the
// same way for the same reason. `nodefault` anywhere on the way down stops the
// walk with "no default", because that is exactly what it means.
function TPropMemberResolver.ResolveDefaultFor(const AClass, AProp: TSymbol; const APropName: string;
  out AValue: string): Boolean;
var
  Anc   : TArray<TTypeAncestor>;
  A     : TTypeAncestor        ;
  AncSym: TSymbol              ;
  Child : TSymbol              ;
  Cls   : TDefaultClause       ;
begin
  AValue:= '';
  Cls:= ClassifyDefaultClause(DeclTextOf(AProp), AValue);
  if Cls = dcValue     then Exit(True);
  if Cls = dcNoDefault then Exit(False);

  Anc:= FStore.GetTransitiveAncestors(AClass.Id);
  for A in Anc do
  begin
    if not (A.Resolved and (A.SymbolId > 0)) then Continue;
    AncSym:= BodyOf(FStore.GetSymbolById(A.SymbolId));
    if AncSym.Id <= 0 then Continue;
    Child:= FStore.FindChildSymbolByName(AncSym.Id, APropName);
    if (Child.Id <= 0) or (Child.Kind <> skProperty) then Continue;
    Cls:= ClassifyDefaultClause(DeclTextOf(Child), AValue);
    if Cls = dcValue     then Exit(True);
    if Cls = dcNoDefault then Exit(False);
    { dcAbsent: another bare redeclaration -- keep climbing. }
  end;
  AValue:= '';
  Result:= False;
end;

// THE scope-aware name -> class step. One definition, three callers: the
// ancestor climb bridging an unresolved heritage entry (ClassChain), the
// bare-property-type bridge (ResolveViaBridgedAncestry), and Walk's
// property-type classification.
//
// Delegates to ISymbolStore.ResolveTypeNameToClass, which applies the SHARED
// scope rule (PickAncestorCandidateByScope: same unit -> unique uses hit ->
// unique leading dotted-namespace segment -> decline) and chases type
// ALIASES; the result is then reduced to the defining body via BodyOf, so a
// forward-declaration stub never reaches a caller (a stub has no property
// children -- the DevExpress forward-decl case).
//
// AScopeFileId must be the FileId of the class doing the referencing AT THIS
// HOP -- the class that inherits the name, or the class that DECLARES the
// property whose type this is -- never the FileId of the class the query was
// rooted at (design criterion 7).
//
// Memoized per (name, scope) for the lifetime of ONE query. The cache is a
// pure derivation of the index and performs no writes, so a --no-write-back
// (read-only) store is unaffected.
//
// Id = 0 means the scope rule DECLINED, which is a correct outcome and never
// a reason to retry the name with a scope-unaware lookup.
function TPropMemberResolver.ResolveTypeInScope(const AName: string; AScopeFileId: Int64): TSymbol;
var
  Key: string;
begin
  Key:= LowerCase(AName) + '|' + IntToStr(AScopeFileId);
  if FTypeCache.TryGetValue(Key, Result) then Exit;
  Result:= BodyOf(FStore.ResolveTypeNameToClass(AName, AScopeFileId));
  FTypeCache.AddOrSetValue(Key, Result);
end;

// Ordered list of the class + its ancestor classes (most-derived first).
// Stops climbing at TPersistent/TObject when FOpts.ToPersistent.
//
// TWO sources feed the chain:
//  (a) the ancestor edges the INDEXER already resolved -- read in one shot
//      via GetTransitiveAncestors, exactly as before this change;
//  (b) QUERY-TIME FALLBACK (design 2026-07-29-proptree-ancestor-scope,
//      section 3.1, criteria 6-7). ResolveAncestry writes an UNRESOLVED row
//      (ancestor_kind='?', ancestor_symbol_id=NULL) whenever it cannot
//      disambiguate a same-named ancestor -- "when unsure, don't claim". This
//      function used to SKIP those rows, so the climb stopped dead at the
//      first one and EVERY inherited property above it vanished (the measured
//      symptom: Vcl.StdCtrls.TEdit and cxButtons.TcxButton expose no Name /
//      Tag / Left / Top). Each such row is now BRIDGED to its defining class
//      by FStore.ResolveTypeNameToClass, which applies the SAME shared scope
//      rule (PickAncestorCandidateByScope: same unit -> unique uses hit ->
//      unique first-dotted-namespace-segment -> decline) but matches unit
//      names TEXTUALLY, so -- unlike the index-time resolver -- it does NOT
//      need unit_uses.target_file_id and therefore repairs indexes that are
//      ALREADY ON DISK, with no re-index. A decline (Id=0) stays a decline:
//      the chain simply stops there, exactly as it does today. Nothing here
//      writes, so a --no-write-back (read-only) store is unaffected.
//
// SCOPE, per criterion 7: an unresolved row surfaced by
// GetTransitiveAncestors' BFS may have been declared by ANY class in the
// closure, not by the class the walk started from. The name is therefore
// resolved in the unit of the class whose OWN heritage actually lists it --
// ScopeSymbolFor over the most-derived-first Known list, which also documents
// precisely what its last resort falls back to.
//
// GUARDS, in the order they apply to an unresolved row:
//  * IsIndistinguishableFromClassRef -- refuse to bridge FROM a declaration
//    the index cannot tell apart from a 'class of X' class reference;
//  * Kind = skClass -- an ancestor that resolves to an INTERFACE symbol is
//    never placed in the class chain. (This rejects interface SYMBOLS; it
//    does not detect a same-named CLASS standing in for what was written as
//    an interface heritage entry.)
//  * CrossesGuiFramework -- criterion 5, enforced here rather than delegated,
//    because the shared scope rule is skipped entirely for a single-candidate
//    name (Vcl-vs-FMX only: a Vcl.* class reaching a System.* ancestor is
//    legitimate and still bridges);
//  * a visited-class-id set (each class is placed, and climbed FROM, at most
//    once, so a self-referential or cyclic index terminates instead of
//    spinning) plus a CMaxBridgedChainDepth cap on bridged recursion.
function TPropMemberResolver.ClassChain(const ARoot: TSymbol): TArray<TSymbol>;
var
  List   : TList<TSymbol>             ;
  SeenIds: TDictionary<Int64, Boolean>;

  // Place ASym in the chain unless it is not a class or is already there.
  // Doubles as the cycle guard: False also means "do not climb from it".
  function TryAdd(const ASym: TSymbol): Boolean;
  begin
    Result:= (ASym.Id > 0) and (ASym.Kind = skClass) and not SeenIds.ContainsKey(ASym.Id);
    if not Result then Exit;
    SeenIds.Add(ASym.Id, True);
    List.Add(ASym);
  end;

  procedure ClimbFrom(const AFrom: TSymbol; ADepthLeft: Integer);
  var
    Anc  : TArray<TTypeAncestor>;
    A    : TTypeAncestor        ;
    Known: TList<TSymbol>       ; // AFrom + the resolved classes of its closure
    Sym  : TSymbol              ;
    Brid : TSymbol              ;
    Decl : TSymbol              ; // the class whose OWN heritage lists A.Name
  begin
    if (AFrom.Id <= 0) or (ADepthLeft <= 0) then Exit;
    Known:= TList<TSymbol>.Create;
    try
      Known.Add(AFrom);
      Anc:= FStore.GetTransitiveAncestors(AFrom.Id);
      for A in Anc do
      begin
        // When ToPersistent is on, do not enumerate the props of TPersistent /
        // TObject themselves (and everything above is unreachable anyway).
        { Both names -- an ALIAS of TPersistent must stop a --to-persistent
          climb exactly as the written name does (A.ResolvedName carries the
          class a late-resolved type alias landed on). }
        if FOpts.ToPersistent and
           (IsStopClass(A.Name) or ((A.ResolvedName <> '') and IsStopClass(A.ResolvedName))) then Break;
        if A.Resolved and (A.SymbolId > 0) and (A.Kind = 'class') then
        begin
          Sym:= BodyOf(FStore.GetSymbolById(A.SymbolId));
          if (Sym.Id > 0) and (Sym.Kind = skClass) then
          begin
            Known.Add(Sym); // a later unresolved row may be ITS heritage entry
            TryAdd(Sym);
          end;
        end
        else if not A.Resolved then
        begin
          // Resolve in the scope of the class that actually inherits this
          // name (criterion 7); AFrom itself only as a last resort -- see
          // ScopeSymbolFor for exactly what that last resort does.
          Decl:= ScopeSymbolFor(Known, AFrom, A.Name);
          // Never bridge FROM something the index cannot tell apart from a
          // 'class of X' class reference -- it has no instance surface to
          // inherit. See IsIndistinguishableFromClassRef.
          if IsIndistinguishableFromClassRef(Decl) then Continue;
          // Bridge the unresolved ancestor NAME to its defining class in that
          // class's unit scope (memoized -- the same broken edge is re-visited
          // by every descendant walked in one query).
          Brid:= ResolveTypeInScope(A.Name, Decl.FileId);
          if (Brid.Id <= 0) or (Brid.Kind <> skClass) then Continue;
          // Criterion 5, enforced HERE and not left to the scope rule: that
          // rule is skipped entirely when the name has a single candidate.
          // Vcl-vs-FMX ONLY -- a Vcl.* class reaching a System.* ancestor
          // through an alias is legitimate and must still bridge. See
          // CrossesGuiFramework.
          if CrossesGuiFramework(Decl, Brid) then Continue;
          if not (FOpts.ToPersistent and IsStopClass(Brid.Name)) and TryAdd(Brid) then
            ClimbFrom(Brid, ADepthLeft - 1); // the bridged class's own chain
        end;
      end;
    finally
      Known.Free;
    end;
  end;

begin
  if (ARoot.Id > 0) and FChainCache.TryGetValue(ARoot.Id, Result) then Exit;
  List   := TList<TSymbol>.Create;
  SeenIds:= TDictionary<Int64, Boolean>.Create;
  try
    List.Add(ARoot);
    if ARoot.Id > 0 then SeenIds.Add(ARoot.Id, True);
    ClimbFrom(ARoot, CMaxBridgedChainDepth);
    Result:= List.ToArray;
    if ARoot.Id > 0 then FChainCache.AddOrSetValue(ARoot.Id, Result);
  finally
    SeenIds.Free;
    List.Free;
  end;
end;

// Resolve an empty-signature (redeclared) property's type by finding the
// same-named property that DOES carry a signature in an ancestor class.
// CLASS-ONLY (R3, Task 3): the ancestor closure returned by
// GetTransitiveAncestors is unfiltered -- it also contains any INTERFACE
// ancestors a class implements, in BFS (nearest-first) order alongside the
// real class ancestors. An implemented interface can independently declare
// a same-named property (Delphi interfaces support `property X: T read
// GetX;`) with a COMPLETELY UNRELATED type. Without the (A.Kind = 'class')
// guard, such an interface property can be found and returned BEFORE the
// walk reaches the queried class's real base -- a wrong-CLASS type leaking
// in from outside the class hierarchy entirely (worse than the covariance
// "collapse to base" case: this is collapse to an unrelated type). Mirrors
// ClassChain's own (A.Kind = 'class') filter, which is why CollectMembers'
// shadowing/DeclaredIn never suffers this -- only this ancestor-only-typed
// fallback walk did.
function TPropMemberResolver.ResolveInheritedType(const AClass: TSymbol; const APropName: string;
  out ADecl: TSymbol): string;
var
  Anc   : TArray<TTypeAncestor>;
  A     : TTypeAncestor        ;
  AncSym: TSymbol              ;
  Child : TSymbol              ;
  Tok   : string               ;
begin
  Result:= '';
  ADecl := Default(TSymbol);
  Anc:= FStore.GetTransitiveAncestors(AClass.Id);
  for A in Anc do
  begin
    if not (A.Resolved and (A.SymbolId > 0) and (A.Kind = 'class')) then Continue;
    // Re-resolve a forward-decl stub to its body before reading children.
    AncSym:= BodyOf(FStore.GetSymbolById(A.SymbolId));
    if AncSym.Id <= 0 then Continue;
    Child:= FStore.FindChildSymbolByName(AncSym.Id, APropName);
    if (Child.Id > 0) and (Child.Kind = skProperty) then
    begin
      Tok:= ParseTypeToken(Child.Signature);
      if Tok <> '' then
      begin
        ADecl:= AncSym;
        Exit(Tok);
      end;
    end;
  end;
end;

// Resolve an empty-modifiers property's EFFECTIVE visibility by finding the
// same-named property that DOES carry a non-empty Modifiers in an ancestor
// class. Mirrors ResolveInheritedType exactly, but over Modifiers instead of
// Signature. Defensive: the current parser always stamps a non-empty
// Modifiers (VisibilityOfSection defaults to 'public'), so this path is not
// reachable via today's indexer output -- kept so a future/foreign producer
// of blank Modifiers rows still resolves a visibility instead of the row
// being dropped from a --min-visibility filter.
function TPropMemberResolver.ResolveInheritedVisibility(const AClass: TSymbol; const APropName: string): string;
var
  Anc   : TArray<TTypeAncestor>;
  A     : TTypeAncestor        ;
  AncSym: TSymbol              ;
  Child : TSymbol              ;
  Vis   : string               ;
begin
  Result:= '';
  Anc:= FStore.GetTransitiveAncestors(AClass.Id);
  for A in Anc do
  begin
    if not (A.Resolved and (A.SymbolId > 0)) then Continue;
    AncSym:= BodyOf(FStore.GetSymbolById(A.SymbolId));
    if AncSym.Id <= 0 then Continue;
    Child:= FStore.FindChildSymbolByName(AncSym.Id, APropName);
    if (Child.Id > 0) and (Child.Kind = skProperty) then
    begin
      Vis:= Trim(Child.Modifiers);
      if Vis <> '' then Exit(Vis);
    end;
  end;
end;

// R1 (Task 6): resolve a property's EFFECTIVE read/write accessor shape
// (prop_access) for the case where its OWN declaration carries NO accessor
// clause -- a bare 'property Color;' redeclaration whose stored prop_access is
// '' (NULL). Finds the same-named property that DOES carry a non-empty
// prop_access in the nearest ancestor. Mirrors ResolveInheritedType EXACTLY
// (same class-only ancestor walk, nearest-first) but over PropAccess instead
// of Signature -- so a bare redeclaration inherits the ancestor's ro/rw/wo.
// CLASS-ONLY (R3, Task 3): the (A.Kind = 'class') guard excludes any
// implemented INTERFACE that independently redeclares a same-named property
// (Delphi interfaces support `property X: T read GetX;`) with an UNRELATED
// accessor shape from interposing before the real class base -- identical to
// the interface-filter rationale documented on ResolveInheritedType. Returns
// '' when nothing up-tree carries an accessor clause either (the caller then
// treats '' as writable -- the back-compat default).
function TPropMemberResolver.ResolveInheritedPropAccess(const AClass: TSymbol; const APropName: string): string;
var
  Anc   : TArray<TTypeAncestor>;
  A     : TTypeAncestor        ;
  AncSym: TSymbol              ;
  Child : TSymbol              ;
  PA    : string               ;
begin
  Result:= '';
  Anc:= FStore.GetTransitiveAncestors(AClass.Id);
  for A in Anc do
  begin
    if not (A.Resolved and (A.SymbolId > 0) and (A.Kind = 'class')) then Continue;
    AncSym:= BodyOf(FStore.GetSymbolById(A.SymbolId));
    if AncSym.Id <= 0 then Continue;
    Child:= FStore.FindChildSymbolByName(AncSym.Id, APropName);
    if (Child.Id > 0) and (Child.Kind = skProperty) then
    begin
      PA:= Trim(Child.PropAccess);
      if PA <> '' then Exit(PA);
    end;
  end;
end;

// R4 (Task 4): a class CONST's (skConstDecl) effective visibility, for the
// (common) case where its OWN Modifiers is blank. INVESTIGATED empirically
// (indexed a throwaway fixture, inspected the `symbols` rows directly): the
// parser's 'declConst' branch (DRagLint.Parser.Delphi13.pas, inside the
// recursive Walk dispatcher, ~line 1238) calls Emit WITHOUT the
// ASignature/AModifiers arguments at all -- unlike the 'declField'/
// 'declProp' branches, which both pass AState.CurrentVisibility -- so a
// class const's Modifiers column is '' UNCONDITIONALLY, regardless
// of which visibility section it was actually declared under. Fixing the
// parser is out of scope here (Task 4 is PropTree.pas-only, no re-index),
// so the effective visibility is instead recovered from data already IN the
// index: Delphi visibility sections are purely textual/linear -- every
// member between one visibility keyword and the next shares that keyword's
// Modifiers -- so the nearest PRECEDING sibling (by StartLine, among ALL
// child kinds; fields/properties/methods all DO carry accurate Modifiers)
// shares the const's real section. Falls back to 'public' -- Delphi's own
// default for an unspecified/first class section -- only when no earlier
// sibling carries any visibility info at all (the const is the class's
// very first member). This is a best-effort reconstruction from real
// sibling data, not a blind guess; it is NOT expected to be 100% correct on
// every real corpus (e.g. a const that is the sole member of its own
// section, preceded only by an EARLIER section's members, could inherit
// the wrong section) -- documented as a known limitation.
function TPropMemberResolver.ResolveConstVisibilityByProximity(const AClass: TSymbol; const AConst: TSymbol): string;
var
  Kids     : TArray<TSymbol>;
  Kid      : TSymbol        ;
  Best     : TSymbol        ;
  HaveBest : Boolean        ;
begin
  HaveBest:= False;
  Best    := Default(TSymbol);
  Kids    := FStore.FindAllChildSymbols(AClass.Id);
  for Kid in Kids do
  begin
    if Kid.Id = AConst.Id then Continue;
    if VisibilityOfModifiers(Kid.Modifiers) = '' then Continue; // no visibility signal on this sibling ('typed' is none)
    if Kid.StartLine > AConst.StartLine then Continue; // must precede the const textually
    if (not HaveBest) or (Kid.StartLine > Best.StartLine) or
       ((Kid.StartLine = Best.StartLine) and (Kid.StartCol > Best.StartCol)) then
    begin
      Best    := Kid;
      HaveBest:= True;
    end;
  end;
  Result:= if HaveBest then VisibilityOfModifiers(Best.Modifiers) else 'public'; // no earlier sibling: Delphi's implicit-section default
end;

// RESIDUAL resolver -- the lazy ancestry BRIDGE. Runs only when ParseTypeToken
// AND ResolveInheritedType both failed, i.e. proptree is about to emit 'unknown'
// for a bare-redeclared (empty-signature) property whose ancestry is broken by
// an UNRESOLVED edge. The classic case: a TYPE-ALIAS ancestor
// ('cxButtons.TcxBaseButton = Vcl.StdCtrls.TCustomButton') -- ResolveAncestry's
// candidate set is class/interface only, so it never links an alias ancestor and
// the whole VCL-inherited property surface (Align, Caption, Anchors, ...) loses
// its type. This walks UP the chain BRIDGING each unresolved ancestor NAME to its
// defining class via the scope-aware, alias-following FStore.ResolveTypeNameToClass
// (scope = the unit of the class that actually INHERITS that name at that hop,
// whose uses-clause / namespace prefix disambiguates e.g. Vcl from FMX -- see
// Climb's rule below), and returns the first KNOWN type declared for APropName
// above the break. '' when the walk still finds nothing (never fabricates a type).
function TPropMemberResolver.ResolveViaBridgedAncestry(const AClass: TSymbol; const APropName: string;
  out ADecl: TSymbol): string;
var
  Visited: TDictionary<string, Boolean>;
  Found  : TSymbol;

  // Declared type of APropName directly on ASym (parseable signature), or ''.
  function PropTypeOn(const ASym: TSymbol): string;
  var Child: TSymbol;
  begin
    Result:= '';
    if ASym.Id <= 0 then Exit;
    Child:= FStore.FindChildSymbolByName(ASym.Id, APropName);
    if (Child.Id > 0) and (Child.Kind = skProperty) then
      Result:= ParseTypeToken(Child.Signature);
    if Result <> '' then Found:= ASym;
  end;

  // ADepth bounds the recursion beside the Visited name set (hover calls this
  // per request and must stay cheap on a pathological chain).
  function Climb(const ASym: TSymbol; ADepth: Integer): string;
  var
    Anc  : TArray<TTypeAncestor>;
    A    : TTypeAncestor        ;
    Nxt  : TSymbol              ;
    Tok  : string               ;
    Key  : string               ;
    Known: TList<TSymbol>       ; // ASym + the resolved classes of its closure
    Sym  : TSymbol              ;
    Decl : TSymbol              ; // the class whose OWN heritage lists A.Name
  begin
    Result:= '';
    if ADepth > MAX_BRIDGE_DEPTH then Exit;
    Anc:= FStore.GetTransitiveAncestors(ASym.Id);
    Known:= TList<TSymbol>.Create;
    try
      Known.Add(ASym);
      // (a) any already-RESOLVED CLASS ancestor that declares the property with
      // a type. CLASS-ONLY (R3, Task 3, mirrors ResolveInheritedType's guard
      // above): an implemented interface can appear in this same closure and
      // independently redeclare a same-named property with an unrelated type --
      // excluded so the bridge never resolves to a wrong-class type either.
      for A in Anc do
        if A.Resolved and (A.SymbolId > 0) and (A.Kind = 'class') then
        begin
          Sym:= BodyOf(FStore.GetSymbolById(A.SymbolId));
          // Same admission test ClimbFrom applies, so both Known lists hold
          // real classes only and a zero-Id BodyOf result can never become a
          // scope candidate.
          if (Sym.Id > 0) and (Sym.Kind = skClass) then
            Known.Add(Sym); // a later unresolved row may be ITS heritage entry
          Tok:= PropTypeOn(Sym);
          if Tok <> '' then Exit(Tok);
        end;
      // (b) bridge each UNRESOLVED ancestor name, then keep climbing from it.
      // SCOPE (design criterion 7): resolve the name in the unit of the class
      // that actually INHERITS it -- found by matching the name against each
      // known class's own heritage, most-derived first -- falling back to the
      // class this hop is climbing FROM. It used to pass AClass.FileId, the
      // file of the ROOT class the whole query started from, at every hop;
      // that contradicts ResolveTypeNameToClass's AScopeFileId contract and
      // silently mis-scopes any break that occurs above a unit boundary.
      for A in Anc do
      begin
        if A.Resolved then Continue;
        Key:= LowerCase(A.Name);
        if (Key = '') or Visited.ContainsKey(Key) then Continue;
        Visited.Add(Key, True);
        Decl:= ScopeSymbolFor(Known, ASym, A.Name);
        Nxt := ResolveTypeInScope(A.Name, Decl.FileId);
        if Nxt.Id <= 0 then Continue;
        // Criterion 5, enforced HERE as well as in ClassChain.ClimbFrom: this
        // walk reaches the very same single-candidate PickCandidate
        // short-circuit, so without the guard a bare-redeclared property on a
        // Vcl.* class could take its TYPE from a lone FMX-declared homonym
        // with no scope check having run at all. Vcl-vs-FMX ONLY; see
        // CrossesGuiFramework.
        if CrossesGuiFramework(Decl, Nxt) then Continue;
        Tok:= PropTypeOn(Nxt);   // declared directly on the bridged class?
        if Tok <> '' then Exit(Tok);
        Tok:= Climb(Nxt, ADepth + 1); // else climb the bridged class's own chain
        if Tok <> '' then Exit(Tok);
      end;
    finally
      Known.Free;
    end;
  end;

begin
  Found  := Default(TSymbol);
  Visited:= TDictionary<string, Boolean>.Create;
  try
    Visited.Add(LowerCase(AClass.Name), True);
    Result:= Climb(AClass, 0);
  finally
    Visited.Free;
  end;
  ADecl:= Found;
end;

// Known limitation: descendants are enumerated by NAME (FindDescendantNames ->
// FindSymbolByExactNameAnywhere returns one homonym) and the recovered type is
// derived from the querying class's file scope. A shared bare property reachable
// from two differently-scoped subtrees (e.g. VCL TAlign vs FMX TAlignLayout) can
// receive a scope-ambiguous type, last-writer-wins. Bounded by the bare-only
// safety rule: the worst case is unknown -> maybe-wrong, NEVER correct -> wrong.
// Follow-up: scope-aware descendant resolution.
//
// Class ids of AClass + its transitive (resolved) ancestors + transitive
// descendants -- the connected tree reachable via RESOLVED edges. Used to
// propagate a recovered property type onto every bare same-named occurrence.
// Computed once per walked class (cached by the caller).
function TPropMemberResolver.ClosureClassIds(const AClass: TSymbol): TArray<Int64>;
var
  Ids : TList<Int64>;
  Seen: TDictionary<Int64, Boolean>;
  A   : TTypeAncestor;
  Nm  : string;
  Sym : TSymbol;
  procedure AddId(AId: Int64);
  begin
    if (AId > 0) and not Seen.ContainsKey(AId) then
    begin
      Seen.Add(AId, True);
      Ids.Add(AId);
    end;
  end;
begin
  Ids  := TList<Int64>.Create;
  Seen := TDictionary<Int64, Boolean>.Create;
  try
    AddId(AClass.Id);
    for A in FStore.GetTransitiveAncestors(AClass.Id) do
      if A.Resolved and (A.SymbolId > 0) then AddId(A.SymbolId);
    for Nm in FStore.FindDescendantNames(AClass.Name) do
    begin
      Sym := BodyOf(FStore.FindSymbolByExactNameAnywhere(Nm));
      if (Sym.Id > 0) and (Sym.Kind = skClass) then AddId(Sym.Id);
    end;
    Result := Ids.ToArray;
  finally
    Ids.Free;
    Seen.Free;
  end;
end;

// Stamp ATypeTok onto every class in AClassIds whose child property APropName
// exists AND is bare (empty signature). Best-effort; never overwrites an
// explicit type (the safety rule). Returns the number of rows updated.
function TPropMemberResolver.PropagateBareType(const AClassIds: TArray<Int64>;
  const APropName, ATypeTok: string): Integer;
var
  Cid  : Int64;
  Child: TSymbol;
begin
  Result := 0;
  for Cid in AClassIds do
  begin
    Child := FStore.FindChildSymbolByName(Cid, APropName);
    if ((Child.Id > 0) and (Child.Kind = skProperty) and (ParseTypeToken(Child.Signature) = '')) and (FStore.MemoizePropertyType(Child.Id, ATypeTok)) then Inc(Result);
  end;
end;

// The distinct property leaves (AFields False) or field / class-const leaves
// (AFields True, R4 -- see CollectFields) visible on AClass (own + inherited),
// each paired with the most-derived class that declares it. Dedupe by leaf
// name, one Seen set per call, so the two kinds never shadow each other.
//
// ADeclaredBy hands back that class as a SYMBOL, not merely its qualified
// name: the caller needs its FileId to resolve the property's TYPE in the
// right unit scope (criterion 7, one layer below the ancestor climb -- a
// property inherited from Vcl.Controls.TControl must have its type resolved
// in Vcl.Controls, not in whatever unit the queried root happens to live in),
// and its QualifiedName for the cross-namespace refusal. Both come from the
// one symbol, so the two can never disagree about which class is meant.
procedure TPropMemberResolver.CollectMembers(const AClass: TSymbol; AFields: Boolean;
  AHidden: TList<TPropHiddenMember>; out AOrder: TArray<TSymbol>; out ADeclaredBy: TArray<TSymbol>);
var
  Chain: TArray<TSymbol> ;
  Cls  : TSymbol         ;
  Kids : TArray<TSymbol> ;
  Kid  : TSymbol         ;
  Seen : TDictionary<string, Boolean>;
  OL   : TList<TSymbol>  ;
  DL   : TList<TSymbol>  ;
  Key  : string          ;
begin
  Seen:= TDictionary<string, Boolean>.Create;
  OL  := TList<TSymbol>.Create;
  DL  := TList<TSymbol>.Create;
  try
    Chain:= ClassChain(AClass); // most-derived first -> shadowing is automatic
    for Cls in Chain do
    begin
      Kids:= FStore.FindAllChildSymbols(Cls.Id);
      for Kid in Kids do
      begin
        if (AFields and (Kid.Kind not in [skField, skConstDecl])) or ((not AFields) and (Kid.Kind <> skProperty)) then Continue;
        Key:= LowerCase(Kid.Name);
        if Seen.ContainsKey(Key) then Continue; // shadowed by a more-derived decl
        Seen.Add(Key, True);
        // Ruling R11: AFTER Seen.Add, so a private redeclaration still shadows
        // the ancestor's member -- and is itself never emitted, only recorded
        // as existing (R12).
        if IsPrivateModifiers(Kid.Modifiers) then
        begin
          AHidden.Add(HiddenOf(Kid.Name, Kid.Modifiers, Cls.QualifiedName));
          Continue;
        end;
        OL.Add(Kid);
        DL.Add(Cls);
      end;
    end;
    AOrder     := OL.ToArray;
    ADeclaredBy:= DL.ToArray;
  finally
    Seen.Free;
    OL.Free;
    DL.Free;
  end;
end;

// R4 (Task 4): the distinct FIELD/CONST leaves visible on AClass (own +
// inherited), each paired with the most-derived class that declares it.
// Dedupe by leaf name. Mirrors CollectMembers exactly (same ClassChain,
// most-derived-first shadowing) but filters skField/skConstDecl instead of
// skProperty, and is kept as a SEPARATE walk with its OWN Seen set --
// deliberately NOT folded into the property walk (T2h: the one CollectMembers
// routine, called with AFields = True) -- so the property engine's
// already class-accurate (Task 3) behavior is never disturbed by this
// addition. skConstDecl (a class-scoped `const X: T = v;`) is included
// alongside skField because a typed class const is a required PAS-surface
// leaf too (read-only; see Walk's field loop).
procedure TPropMemberResolver.CollectFields(const AClass: TSymbol; AHidden: TList<TPropHiddenMember>;
  out AOrder: TArray<TSymbol>; out ADeclaredIn: TArray<string>);
var
  DeclBy: TArray<TSymbol>;
  I     : Integer;
begin
  CollectMembers(AClass, True, AHidden, AOrder, DeclBy);
  SetLength(ADeclaredIn, Length(DeclBy));
  for I:= 0 to High(DeclBy) do ADeclaredIn[I]:= DeclBy[I].QualifiedName;
end;

// True when ASym is (or descends from) TComponent -- a REFERENCE type, not an
// owned sub-object. Name-based over the ancestor closure (no RTTI), same
// pragmatic style as IsStopClass. Used to leave referenced components unexpanded.
function TPropMemberResolver.IsComponentType(const ASym: TSymbol): Boolean;
var A: TTypeAncestor;
begin
  Result := SameText(ASym.Name, 'TComponent');
  if Result then Exit;
  for A in FStore.GetTransitiveAncestors(ASym.Id) do
    if A.MatchesName('TComponent') then Exit(True); { alias AND its target }
end;

// By the options a component behind this property is a reference, not a part of its owner.
function TPropMemberResolver.StaysReference(const pNode: TPropNode): Boolean;
begin
  Result:= FOpts.TreatRefsAsLeaves or (FOpts.FormPathsOnly and (pNode.IsWritable or not SameText(pNode.Visibility, 'published')));
end;

// One level of what used to be BuildPropTree's recursive Walk: the members of
// AClass with their type, default, accessor, visibility and component-ness
// decided exactly as the walk decided them, but with Path = the BARE member
// name and no recursion. The recursion (and its depth budget, cycle guard and
// Truncated flag) stays with the caller -- BuildPropTree's Walk, or
// TPropMemberCache, which descends one path segment at a time.
procedure TPropMemberResolver.ResolveMembers(const AClass: TSymbol; out AMembers: TArray<TPropNode>;
  out ATypes: TArray<TSymbol>; out AIsCompRef: TArray<Boolean>;
  out AHidden: TArray<TPropHiddenMember>);
var
  Nodes      : TList<TPropNode>;
  Types      : TList<TSymbol>  ; // index-aligned with Nodes: the member's resolved class
  CompRefs   : TList<Boolean>  ; // index-aligned with Nodes: a TreatRefsAsLeaves reference leaf
  Hidden     : TList<TPropHiddenMember>; // private members left out (R12)
  Order      : TArray<TSymbol>;
  DeclaredBy : TArray<TSymbol>; // the class declaring Order[i] -- its scope
  Idx        : Integer        ;
  Prop       : TSymbol        ;
  Node       : TPropNode      ;
  Tok        : string         ;
  OwnTok     : string         ;
  TypeSym    : TSymbol        ;
  ClosureIds : TArray<Int64>  ;
  ClosureDone: Boolean        ;
  TypeDecl   : TSymbol        ; // the ancestor a recovered type came from (unused here)
  // R4 (Task 4): field/const leaves -- separate variable set, mirrors the
  // property loop's shape but is a flat (non-recursive) emission.
  FieldOrder     : TArray<TSymbol>;
  FieldDeclaredIn: TArray<string> ;
  FIdx           : Integer        ;
  Fld            : TSymbol        ;
  FNode          : TPropNode      ;
  FVis           : string         ;
  FTok           : string         ;
  FTypeSym       : TSymbol        ;

  procedure Add(const ANode: TPropNode; const AType: TSymbol; AIsRef: Boolean);
  begin
    Nodes   .Add(ANode );
    Types   .Add(AType );
    CompRefs.Add(AIsRef);
  end;

begin
  Nodes   := TList<TPropNode>.Create;
  Types   := TList<TSymbol  >.Create;
  CompRefs:= TList<Boolean  >.Create;
  Hidden  := TList<TPropHiddenMember>.Create;
  try
  ClosureDone:= False;
  CollectMembers(AClass, False, Hidden, Order, DeclaredBy);
  for Idx:= 0 to High(Order) do
  begin
    Prop:= Order[Idx];
    Node:= Default(TPropNode);
    Node.Path      := Prop.Name;
    Node.DeclaredIn:= DeclaredBy[Idx].QualifiedName;

    // proptree/2 (Task 2, R2): EFFECTIVE visibility -- the most-derived
    // declaration's own Modifiers (Prop is already the most-derived symbol
    // per CollectMembers' shadowing), so a published redeclaration of a
    // protected/public ancestor property RAISES the effective visibility to
    // published without any extra logic. Only when the own Modifiers is
    // empty (defensive; not reachable via the current parser) do we fall
    // back to the ancestor walk instead of leaving it blank.
    Node.Visibility:= Trim(Prop.Modifiers);
    if Node.Visibility = '' then
      Node.Visibility:= ResolveInheritedVisibility(AClass, Prop.Name);

    { The `default` clause, read from the declaring line. Prop is already the
      most-derived declaration (CollectMembers shadowing), so this is the default
      that actually governs streaming for this class. A redeclaration without a
      clause deliberately yields HasDefault=False rather than inheriting the
      ancestor's: Delphi treats a bare redeclaration as reasserting the
      ancestor's default, but proving that needs an ancestor walk this pass does
      not do, and inventing a value is the one thing worse than reporting none. }
    Node.HasDefault:= ResolveDefaultFor(AClass, Prop, Prop.Name, Node.DefaultValue);

    // Normalize at the single point where the effective value is finalized
    // (covers BOTH the own-declaration and the ancestor-walk paths above):
    // the parser's Modifiers carries a 'strict ' prefix for 'strict private'/
    // 'strict protected' sections (unit-scoped access, Delphi's `strict`
    // keyword), but the documented proptree/2 consumer contract is the
    // 5-value domain 'published'|'public'|'protected'|'private'|''. The
    // strict/non-strict distinction is same-unit-only and irrelevant to
    // cross-unit assignability (what proptree exists to answer), so
    // collapsing it is semantically lossless.
    if Node.Visibility = 'strict private'   then Node.Visibility:= 'private'
    else if Node.Visibility = 'strict protected' then Node.Visibility:= 'protected';
    // Owner ruling 2026-09-30: a private member never resolves (see
    // IsPrivateModifiers). CollectMembers already refuses a stamped one; this
    // catches the defensive blank-Modifiers case recovered up-tree.
    if Node.Visibility = 'private' then
    begin
      Hidden.Add(HiddenOf(Prop.Name, Node.Visibility, Node.DeclaredIn));
      Continue;
    end;

    // R1 (Task 6): REAL property writability from the resolved read/write
    // accessor shape (prop_access). Prop is already the most-derived
    // declaration (CollectMembers shadowing), so Prop.PropAccess is its OWN
    // accessor clause; when empty (a bare 'property Color;' redeclaration)
    // resolve it up-tree from the nearest CLASS ancestor with a non-empty
    // clause -- MIRRORS the Signature/type resolution above (own decl else
    // nearest class ancestor, interface-filtered). is_writable is then
    // (resolved <> 'ro'): 'rw'/'wo' -> writable, 'ro' -> not. An empty
    // resolved value (no accessor clause anywhere up-tree, or a pre-v17 /
    // un-re-indexed DB whose prop_access is NULL) defaults TRUE -- today's
    // back-compat behaviour. 'wo' (write-only) is writable: a valid assignment
    // TARGET (the editor handles source-vs-target direction separately).
    var PropAcc: string:= Trim(Prop.PropAccess);
    if PropAcc = '' then PropAcc:= ResolveInheritedPropAccess(AClass, Prop.Name);
    Node.IsWritable:= (PropAcc = '') or (PropAcc <> 'ro');
    Node.MemberKind:= 'property';

    // Parse the type from this property's own signature; if empty (a bare
    // redeclaration) resolve it from an ancestor that carries a signature, and
    // -- as a last resort before 'unknown' -- BRIDGE across an unresolved
    // (typically type-alias) ancestor edge to the class that really declares it.
    OwnTok   := ParseTypeToken(Prop.Signature);
    Tok      := OwnTok;
    if Tok = '' then Tok:= ResolveInheritedType(AClass, Prop.Name, TypeDecl);
    if Tok = '' then
      Tok:= ResolveViaBridgedAncestry(AClass, Prop.Name, TypeDecl);

    if Tok = '' then
    begin
      Node.TypeName    := 'unknown';
      Node.Kind        := 'unknown';
      Node.IsClassTyped:= False;
      Add(Node, Default(TSymbol), False);
      Continue; // no type -> no recursion
    end;

    // Persist a RECOVERED type (own signature was empty, resolved up-tree) for
    // BOTH recovery paths -- not just the bridge -- then propagate it DOWN/UP
    // across the queried class's connected tree onto every bare occurrence.
    if (OwnTok = '') and (Tok <> '') then
    begin
      if not ClosureDone then
      begin
        ClosureIds:= ClosureClassIds(AClass);
        ClosureDone:= True;
      end;
      PropagateBareType(ClosureIds, Prop.Name, Tok);
      // Ensure the queried row itself is stamped even if the closure walk
      // somehow missed it (e.g. name-lookup ambiguity): direct memoize.
      if Prop.Id > 0 then FStore.MemoizePropertyType(Prop.Id, Tok);
    end;

    Node.TypeName:= Tok;

    // Classify: resolve the type name IN THE UNIT SCOPE OF THE CLASS THAT
    // DECLARES THIS PROPERTY -- criterion 7 one layer below the ancestor
    // climb. This used to be FStore.FindSymbolByExactNameAnywhere(Tok), which
    // takes whichever same-named symbol the index yields first and so gave
    // Vcl.Controls.TControl.Parent (declared ': TWinControl') the type
    // FMX.Controls.Win.TWinControl, then recursed into it -- a Vcl class
    // reporting an FMX property surface. ResolveTypeInScope applies the shared
    // scope rule against the DECLARING class's unit and reduces a forward-decl
    // stub to its body, so a nested class still never enumerates 0 properties
    // (the DevExpress forward-decl case the old stub re-resolution existed for).
    TypeSym:= ResolveTypeInScope(Tok, DeclaredBy[Idx].FileId);
    // Criterion 5, enforced HERE for the same reason the ancestor climb
    // enforces it rather than delegating: PickCandidate short-circuits on a
    // lone candidate, so the scope rule never runs for a type name with
    // exactly one -- possibly wrong-framework -- definition. Vcl-vs-FMX ONLY:
    // a VCL class's 'System.*'-typed property (TBasicAction, TList,
    // TComponent, ...) is an ordinary RTL reference and must still expand.
    // See CrossesGuiFramework (and note its guarantee is PER HOP: an undotted
    // declaring unit is not a GUI framework and is never refused).
    if (TypeSym.Id > 0) and CrossesGuiFramework(DeclaredBy[Idx], TypeSym) then
      TypeSym:= Default(TSymbol);
    // A DECLINE (Id = 0) leaves the leaf exactly where an unresolvable type
    // leaves it today -- Kind='scalar', not recursed into, TypeName still the
    // token as written. It is never retried with a scope-unaware lookup: a
    // fuller tree bought by a wrong type is a defect, not a feature.
    if (TypeSym.Id > 0) and (TypeSym.Kind = skClass) then
    begin
      // A referenced TComponent (PopupMenu, Action, a nested control) is NOT an
      // owned sub-object. With TreatRefsAsLeaves it is a REFERENCE LEAF -- emitted
      // but not recursed into -- so the tree is not flooded by TComponent's whole
      // surface (.Components/.Owner/.Observers/...). Owned TPersistent sub-objects
      // (TFont, ...) are unaffected and still expand.
      if StaysReference(Node) and IsComponentType(TypeSym) then
      begin
        Node.Kind        := 'class';
        Node.IsClassTyped:= False;   // a reference; not recursed into
        Add(Node, TypeSym, True);
        Continue;
      end;

      Node.Kind        := 'class';
      Node.IsClassTyped:= True;
      Add(Node, TypeSym, False); // the caller decides whether to descend
    end
    else
    begin
      Node.Kind        := 'scalar';
      Node.IsClassTyped:= False;
      Add(Node, Default(TSymbol), False);
    end;
  end;

  // R4 (Task 4): own field/const leaves for THIS class, at the SAME prefix
  // depth. Flat leaves only -- unlike class-typed PROPERTIES, a class-typed
  // FIELD is never recursed into (out of scope for this task; the field
  // itself is the assignment target).
  CollectFields(AClass, Hidden, FieldOrder, FieldDeclaredIn);
  for FIdx:= 0 to High(FieldOrder) do
  begin
    Fld  := FieldOrder[FIdx];
    FNode:= Default(TPropNode);
    FNode.Path      := Fld.Name;
    FNode.DeclaredIn:= FieldDeclaredIn[FIdx];
    FNode.MemberKind:= 'field';

    // Effective visibility. A plain field's Modifiers is always populated
    // by the parser (declField stamps AState.CurrentVisibility, same as
    // declProp) -- read directly. A class CONST's Modifiers is NEVER
    // populated with a visibility (verified empirically -- see
    // ResolveConstVisibilityByProximity's comment) -- recovered from the nearest
    // visibility-bearing sibling. Since EXT-E4 (1ca04f79) a TYPED const's
    // Modifiers is 'typed', which is not a visibility either, so a const is
    // recovered. 2.5 CLASSCONSTVIS25: the parser now stamps a class const's section visibility ('private' /
    // 'strict private typed'), so it is read from the const itself; the proximity guess is kept for a DB indexed
    // before that.
    FVis:= if Fld.Kind <> skConstDecl then Trim(Fld.Modifiers) else VisibilityOfModifiers(Fld.Modifiers);
    if (Fld.Kind = skConstDecl) and (FVis = '') then FVis:= ResolveConstVisibilityByProximity(AClass, Fld);
    if FVis = 'strict private'        then FVis:= 'private'
    else if FVis = 'strict protected' then FVis:= 'protected';
    if FVis = 'private' then // e.g. a const whose recovered section is private
    begin
      Hidden.Add(HiddenOf(Fld.Name, FVis, FNode.DeclaredIn));
      Continue;
    end;
    FNode.Visibility:= FVis;

    // Field-scoped writability (Task 4) -- independent of, and does not
    // touch, the staged property IsWritable path above. A plain field is
    // writable; a class CONST is a compile-time constant (typed or not) --
    // never assignable.
    FNode.IsWritable:= Fld.Kind <> skConstDecl;

    FTok:= ParseTypeToken(Fld.Signature);
    if FTok = '' then
    begin
      FNode.TypeName    := 'unknown';
      FNode.Kind        := 'unknown';
      FNode.IsClassTyped:= False;
    end
    else
    begin
      FNode.TypeName:= FTok;
      // DELIBERATELY still the scope-unaware lookup, unlike the property loop
      // above. A field leaf is FLAT -- never recursed into -- so the resolved
      // symbol is not stored, not climbed, and cannot splice another
      // framework's surface into the tree; its only observable effect is the
      // 'class' vs 'scalar' label, and "is there a class of this name" is a
      // question no scope changes the answer to in practice. Routing it
      // through the scope rule would only let a DECLINE downgrade a genuinely
      // class-typed field to 'scalar' -- losing information to buy no
      // correctness. Revisit if/when field leaves ever recurse.
      FTypeSym:= FStore.FindSymbolByExactNameAnywhere(FTok);
      if (FTypeSym.Id > 0) and (FTypeSym.Kind = skClass) then
      begin
        FNode.Kind        := 'class';
        FNode.IsClassTyped:= True; // NOT recursed into -- flat leaf (R4 scope)
      end
      else
      begin
        FNode.Kind        := 'scalar';
        FNode.IsClassTyped:= False;
      end;
    end;
    Add(FNode, Default(TSymbol), False);
  end;
  AMembers  := Nodes.ToArray;
  ATypes    := Types.ToArray;
  AIsCompRef:= CompRefs.ToArray;
  AHidden   := Hidden.ToArray;
  finally
    Hidden  .Free;
    CompRefs.Free;
    Types   .Free;
    Nodes   .Free;
  end;
end;

function TPropMemberResolver.ResolveDeclaredPropertyType(const AClass: TSymbol; const APropName: string;
  out ADeclaringClass: TSymbol): string;

  // True when AOwner's own APropName row is a bare re-publication (no
  // accessor): it may carry a MEMOIZED type, but it did not declare one.
  function IsRepublication(const AOwner: TSymbol): Boolean;
  var
    Child: TSymbol;
  begin
    Child := FStore.FindChildSymbolByName(AOwner.Id, APropName);
    Result:= (Child.Id > 0) and (Child.Kind = skProperty) and (Trim(Child.PropAccess) = '');
  end;

  // One climb from AFrom: resolved ancestors first, then the bridge.
  function Step(const AFrom: TSymbol; out ADecl: TSymbol): string;
  begin
    Result:= ResolveInheritedType(AFrom, APropName, ADecl);
    if Result = '' then Result:= ResolveViaBridgedAncestry(AFrom, APropName, ADecl);
  end;

var
  Hops: Integer;
  Next: TSymbol;
begin
  Result:= Step(AClass, ADeclaringClass);
  { A memoized re-publication on the way up carries the type but did not
    declare it: keep climbing from it to the class that did. The type is
    already known; only the declaring class moves. }
  Hops:= 0;
  while (ADeclaringClass.Id > 0) and (Hops < MAX_BRIDGE_DEPTH) and IsRepublication(ADeclaringClass) do
  begin
    if Step(ADeclaringClass, Next) = '' then Break;
    if Next.Id = ADeclaringClass.Id then Break;
    ADeclaringClass:= Next;
    Inc(Hops);
  end;
end;

var
  GDeclTypeLock : TObject;
  GDeclTypeCache: TDictionary<string, TDeclaredPropType>;

// Store INSTANCE + row id + line + qname: a store reopened at the same address
// over a different index cannot alias a cached row unless all four agree.
function DeclTypeCacheKey(const AStore: ISymbolStore; const AProp: TSymbol): string;
begin
  Result:= Format('%p|%d|%d|%s', [Pointer(AStore), AProp.Id, AProp.StartLine, LowerCase(AProp.QualifiedName)]);
end;

// Stamp ATypeName onto the bare same-named rows of the resolved ancestors
// between AClass and ADecl (exclusive), so they are ready too. Writable stores
// only -- the caller checks.
procedure MemoizeChainBetween(const AStore: ISymbolStore; const AClass, ADecl: TSymbol;
  const APropName, ATypeName: string);
var
  Anc  : TTypeAncestor;
  Child: TSymbol      ;
begin
  for Anc in AStore.GetTransitiveAncestors(AClass.Id) do
  begin
    if not (Anc.Resolved and (Anc.SymbolId > 0)) then Continue;
    if Anc.SymbolId = ADecl.Id then Break;
    Child:= AStore.FindChildSymbolByName(Anc.SymbolId, APropName);
    if (Child.Id > 0) and (Child.Kind = skProperty) and (ParseTypeToken(Child.Signature) = '') then
      AStore.MemoizePropertyType(Child.Id, ATypeName);
  end;
end;

function ResolvePropertyDeclaredType(const AStore: ISymbolStore;
  const AProp: TSymbol): TDeclaredPropType;
var
  Own     : string             ;
  Key     : string             ;
  Cls     : TSymbol            ;
  Decl    : TSymbol            ;
  Resolver: TPropMemberResolver;
  Cached  : TDeclaredPropType  ;
begin
  Result:= Default(TDeclaredPropType);
  if (AStore = nil) or (AProp.Id <= 0) or (AProp.Kind <> skProperty) then Exit;
  Own:= ParseTypeToken(AProp.Signature);
  { Own accessors = its own declaration: nothing to climb for. }
  if (Own <> '') and (Trim(AProp.PropAccess) <> '') then
  begin
    Result.TypeName:= Own;
    Exit;
  end;

  Key:= DeclTypeCacheKey(AStore, AProp);
  TMonitor.Enter(GDeclTypeLock);
  try
    if GDeclTypeCache.TryGetValue(Key, Cached) then Exit(Cached);
  finally
    TMonitor.Exit(GDeclTypeLock);
  end;

  Decl:= Default(TSymbol);
  Cls := AStore.GetSymbolById(AProp.ParentId);
  if (Cls.Id > 0) and (Cls.Kind = skClass) then
  begin
    Resolver:= TPropMemberResolver.Create(AStore, Default(TPropTreeOptions));
    try
      Result.TypeName:= Resolver.ResolveDeclaredPropertyType(Cls, AProp.Name, Decl);
    finally
      Resolver.Free;
    end;
    if Decl.Id > 0 then Result.DeclaredIn:= Decl.QualifiedName;
  end;
  { A memoized row whose declarer is out of reach still knows its type. }
  if Result.TypeName = '' then Result.TypeName:= Own;

  if (Own = '') and (Result.TypeName <> '') then
  begin
    Result.Memoized:= AStore.MemoizePropertyType(AProp.Id, Result.TypeName);
    if Result.Memoized and (Decl.Id > 0) then
      MemoizeChainBetween(AStore, Cls, Decl, AProp.Name, Result.TypeName);
  end;

  { A miss is NOT cached: the ancestor may be indexed later in this session. }
  if Result.TypeName = '' then Exit;
  Cached         := Result;
  Cached.Memoized:= False; { a cache hit wrote nothing }
  TMonitor.Enter(GDeclTypeLock);
  try
    if GDeclTypeCache.Count >= MAX_DECL_TYPE_CACHE then GDeclTypeCache.Clear;
    GDeclTypeCache.AddOrSetValue(Key, Cached);
  finally
    TMonitor.Exit(GDeclTypeLock);
  end;
end;

procedure ClearPropertyDeclaredTypeCache;
begin
  TMonitor.Enter(GDeclTypeLock);
  try
    GDeclTypeCache.Clear;
  finally
    TMonitor.Exit(GDeclTypeLock);
  end;
end;

// True when a property row's signature is a DECLARED type (extracted), not
// empty and not a ': T' memo.
function SignatureDeclaresType(const ASignature: string): Boolean;
var
  S: string;
begin
  S     := Trim(ASignature);
  Result:= (S <> '') and not S.StartsWith(':');
end;

// The WHOLE type a property signature names -- 'TDictionary<string, Integer>'
// intact, unlike ParseTypeToken (which stops at the first blank). Accepts the
// extracted form ('T'), the memo form (': T') and a full declaration tail
// ('[I: Integer]: T read F; default'): skips a leading index-parameter list,
// then reads to the first ';' or accessor/storage keyword at bracket depth 0.
// '' when nothing is left.
function FullPropTypeOf(const ASignature: string): string;
const
  STOP_WORDS: array[0..9] of string = ('read', 'write', 'index', 'default', 'stored',
    'nodefault', 'implements', 'readonly', 'writeonly', 'dispid');
var
  S    : string ;
  I    : Integer;
  Depth: Integer;
  Word : string ;
  J    : Integer;
begin
  S:= Trim(ASignature);
  if S.StartsWith('[') then
  begin
    Depth:= 0;
    for I:= 1 to Length(S) do
    begin
      if S[I] = '[' then Inc(Depth)
      else if S[I] = ']' then
      begin
        Dec(Depth);
        if Depth = 0 then
        begin
          S:= Trim(Copy(S, I + 1, MaxInt));
          Break;
        end;
      end;
    end;
  end;
  if S.StartsWith(':') then S:= Trim(Copy(S, 2, MaxInt));
  Depth:= 0;
  for I:= 1 to Length(S) do
  begin
    case S[I] of
      '<', '[', '(': Inc(Depth);
      '>', ']', ')': Dec(Depth);
      ';': if Depth <= 0 then Exit(Trim(Copy(S, 1, I - 1)));
      ' ', #9:
        if Depth <= 0 then
        begin
          J:= I + 1;
          while (J <= Length(S)) and CharInSet(S[J], ['A'..'Z', 'a'..'z']) do Inc(J);
          Word:= LowerCase(Copy(S, I + 1, J - I - 1));
          if MatchStr(Word, STOP_WORDS) then Exit(Trim(Copy(S, 1, I - 1)));
        end;
    end;
  end;
  Result:= Trim(S);
end;

function FillBarePropertyTypes(const AStore: ISymbolStore;
  ASinceUnix: Int64): TPropTypeFillStats;
var
  Props   : TArray<TSymbol>                           ;
  Rows    : TDictionary<string, TSymbol>              ; // 'ownerId|lowername' -> that owner's row (Id 0 = none)
  AncCache: TDictionary<Int64, TArray<TTypeAncestor>> ;
  Classes : TDictionary<Int64, TSymbol>               ;
  Known   : TDictionary<string, Boolean>              ; // ancestor name -> any symbol of that name exists
  Resolver: TPropMemberResolver                       ;
  P       : TSymbol                                   ;
  Cls     : TSymbol                                   ;
  Decl    : TSymbol                                   ;
  Row     : TSymbol                                   ;
  Anc     : TArray<TTypeAncestor>                     ;
  A       : TTypeAncestor                             ;
  Own     : string                                    ;
  Tok     : string                                    ;

  // AOwner's own row named AName (cached; Id 0 when it has none).
  function RowOn(AOwnerId: Int64; const AName: string): TSymbol;
  var
    Key: string;
  begin
    Key:= IntToStr(AOwnerId) + '|' + LowerCase(AName);
    if not Rows.TryGetValue(Key, Result) then
    begin
      Result:= AStore.FindChildSymbolByName(AOwnerId, AName);
      Rows.Add(Key, Result);
    end;
  end;

  { Necessary condition for the bridge to add anything: one of the UNRESOLVED
    ancestor names names SOME symbol of this store (the bridge resolves the
    name, alias-chasing, to a class). Without it the bridged climb is skipped:
    it could only decline. }
  function CanBridge(const AAnc: TArray<TTypeAncestor>): Boolean;
  var
    X   : TTypeAncestor;
    Bare: string       ;
    Hit : Boolean      ;
  begin
    for X in AAnc do
    begin
      if X.Resolved and (X.SymbolId > 0) then Continue;
      Bare:= X.Name;
      if Bare.Contains('<') then Bare:= Copy(Bare, 1, Pos('<', Bare) - 1);
      if LastDelimiter('.', Bare) > 0 then Bare:= Copy(Bare, LastDelimiter('.', Bare) + 1, MaxInt);
      Bare:= Trim(Bare);
      if Bare = '' then Continue;
      if not Known.TryGetValue(LowerCase(Bare), Hit) then
      begin
        Hit:= Length(AStore.FindSymbolsByExactName(Bare)) > 0;
        Known.Add(LowerCase(Bare), Hit);
      end;
      if Hit then Exit(True);
    end;
    Result:= False;
  end;

begin
  Result:= Default(TPropTypeFillStats);
  if AStore = nil then Exit;
  Props   := AStore.FindPropertyFillCandidates(ASinceUnix);
  Rows    := TDictionary<string, TSymbol>.Create;
  AncCache:= TDictionary<Int64, TArray<TTypeAncestor>>.Create;
  Classes := TDictionary<Int64, TSymbol>.Create;
  Known   := TDictionary<string, Boolean>.Create;
  Resolver:= TPropMemberResolver.Create(AStore, Default(TPropTreeOptions));
  try
    for P in Props do
    begin
      Own:= FullPropTypeOf(P.Signature);
      Inc(Result.Candidates);
      Tok:= '';
      { Fast path: the nearest RESOLVED ancestor whose same-named row DECLARES
        a type (memos and re-publications on the way are stepped over, so a
        stale memo is never copied down). }
      if not AncCache.TryGetValue(P.ParentId, Anc) then
      begin
        Anc:= AStore.GetTransitiveAncestors(P.ParentId);
        AncCache.Add(P.ParentId, Anc);
      end;
      { CLASS ancestors only, as ClassChain / ResolveInheritedType: an interface
        in the heritage list may declare a same-named property of an unrelated
        type (run_proptree_polymorphic.ps1, TInterfaceDerived). }
      for A in Anc do
        if A.Resolved and (A.SymbolId > 0) and (A.Kind = 'class') then
        begin
          Row:= RowOn(A.SymbolId, P.Name);
          if (Row.Id > 0) and (Row.Kind = skProperty) and SignatureDeclaresType(Row.Signature) then
          begin
            Tok:= FullPropTypeOf(Row.Signature);
            Break;
          end;
        end;
      { Slow path, only across an UNRESOLVED ancestor edge: the converter's
        climb (bridge included). Its token is cut at a blank, so only the
        class it ends on is used and the FULL type is read from that row. }
      if Tok = '' then
      begin
        if not Classes.TryGetValue(P.ParentId, Cls) then
        begin
          Cls:= AStore.GetSymbolById(P.ParentId);
          Classes.Add(P.ParentId, Cls);
        end;
        if (Cls.Id > 0) and (Cls.Kind = skClass) and CanBridge(Anc) then
        begin
          Inc(Result.Bridged);
          Resolver.ResolveDeclaredPropertyType(Cls, P.Name, Decl);
          if Decl.Id > 0 then
          begin
            Row:= RowOn(Decl.Id, P.Name);
            if (Row.Id > 0) and (Row.Kind = skProperty) then Tok:= FullPropTypeOf(Row.Signature);
          end;
        end;
      end;
      { A miss stores nothing: no empty or guessed type is ever persisted. 2.10 R1: a type an earlier run stored goes,
        for the ancestor that declared it is gone. }
      if Tok = '' then
      begin
        Inc(Result.Unresolved);
        if Own <> '' then AStore.ForgetPropertyType(P.Id);
      end
      else if (Tok <> Own) and AStore.MemoizePropertyType(P.Id, Tok) then
        Inc(Result.Filled);
    end;
  finally
    Resolver.Free;
    Known.Free;
    Classes.Free;
    AncCache.Free;
    Rows.Free;
  end;
end;

initialization
  GDeclTypeLock := TObject.Create;
  GDeclTypeCache:= TDictionary<string, TDeclaredPropType>.Create;

finalization
  GDeclTypeCache.Free;
  GDeclTypeLock .Free;

end.
