unit DRagLint.Index.CallResolver;

// v14 (D5): the receiver-typing engine. Given one call-site reference (X.M),
// type the receiver X to a concrete class/interface/record symbol, look M up on
// that type's own methods + its type_ancestors chain, and return a TCallEdge
// carrying the resolved target + a confidence ('certain' | 'ambiguous'), or
// TargetSymbolId=0 when the receiver / method cannot be resolved (the '?' /
// no-edge bucket). FP policy: when unsure, return 0 -- a wrong 'certain' is
// worse than no edge.
//
// PREPARE-ONCE DESIGN: Task 6 runs ResolveOne over EVERY call ref in the DB, so
// the two name/scope maps that drive type-name resolution (mirroring the store's
// ResolveAncestry NameToCands + FileScope) are built ONCE in the constructor and
// reused. Create the resolver once, then call ResolveOne in a loop.

interface

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Hash,      { THashSHA2 -- the staleness probe in LinesOf }
  System.DateUtils, { DateTimeToUnix -- same }
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Index.LibraryOracle;

type
  /// <summary>151 PF: the sections DRAGLINT_PROFILE_CALLS times inside the calls stage -- each
  /// binding stream of TSQLiteSymbolStore.ResolveCallTargets (cpsStream*) and the resolver
  /// routines those streams spend their time in.</summary>
  /// <remarks>
  /// Times are inclusive and taken at a slot's outermost entry only, so a routine slot
  /// nests inside a stream slot and inside other routine slots: never sum them.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.ProfBegin (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.ProfEnd (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.ProfileLines (DRagLint.Index.CallResolver.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCallProfSlot = (cpsStreamMain, cpsStreamEnum, cpsStreamParenless, cpsStreamMemberRead,
    cpsStreamValueRead, cpsStreamTypeUse, cpsStreamException, cpsStreamEnumCast, cpsStreamTypeRead,
    cpsStreamWrite, cpsStreamArgUses, cpsStreamRefTypes, cpsStreamRefReceivers,
    cpsTypeReceiverCore, cpsTypeOfSelectorChain, cpsBindExternally, cpsDeclUses,
    cpsResolveTypeNameToSymbol, cpsLookupTypeName, cpsLocalInScopeAt, cpsLinesOf, cpsFileUsesUnits,
    cpsDecideInlineInitType, cpsInlineInitMemberType);

  /// <summary>v14 (D5): a set of symbol kinds -- lets the resolver's child scans
  /// filter by "any method-shaped kind" / "any type-defining kind" in one test.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LexicalParenlessLookup (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LexicalScopeDeclaresValue (DRagLint.Index.CallResolver.pas) (+12 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSymbolKindSet = set of TSymbolKind;

  /// <summary>2026-09-23 (parenless-call binding, resolver 1.7.0-alpha): per-run
  /// counters of the parenless-call pass, printed on the calls stage's
  /// `parenless:` ResolveLog line.</summary>
  /// <remarks>
  /// Every DECLINE is counted by reason. A declined ref writes nothing, so
  /// these counters are the only trace of what the pass refused, and the only
  /// way to tell an over-strict rule from a corpus that has nothing to bind.
  /// Bound + the seven declines = the refs the pass was asked about.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas)</para>
  /// <para>Used in units: DRagLint.Index.CallResolver</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TParenlessResolveStats = record
    /// <summary>Refs that earned a call edge.</summary>
    Bound      : Int64;
    /// <summary>Declined: no routine of the name is visible from the ref.</summary>
    NotFound   : Int64;
    /// <summary>Declined: a nearer or same-scope VALUE of the name (local,
    /// parameter, field, property, const, var, type, enum value) wins.</summary>
    Shadowed   : Int64;
    /// <summary>Declined: the routine the name reaches is a procedure, needs an
    /// argument, or shares its name with an overload that does.</summary>
    NotCallable: Int64;
    /// <summary>Declined: the site takes the routine as a VALUE -- `@F`, or the
    /// whole right side of an assignment / a whole argument whose declared type
    /// is procedural. 1.68 (GH24ADDR): a CERTAIN one is not declined any more -- it earns a
    /// call_edges row of kind 'address' -- and is still counted here.</summary>
    ProcValue  : Int64;
    /// <summary>Declined: the enclosing routine contains a `with`, whose
    /// subject may supply the name.</summary>
    WithScope  : Int64;
    /// <summary>Declined: a receiver other than Self qualifies the name.</summary>
    Qualified  : Int64;
    /// <summary>Declined: the ref's source line could not be read, or the file
    /// no longer matches the index.</summary>
    Unreadable : Int64;
  end;

  /// <summary>2026-09-23 (with scope, resolver 1.8.0-alpha): how a `with`
  /// entity expression names its target, as far as the resolver types it.</summary>
  /// <remarks>
  /// whName is a bare identifier followed by zero or more member
  /// steps (`A`, `A.B.C`); whSelf is `Self`; whTypeCast is `X as T` or `T(X)`;
  /// whCreate is `T.Create(...)`; whUnknown is anything else, and a whUnknown
  /// target can never be typed, so every bare name under it is undecided.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TWithHeadKind = (whUnknown, whName, whSelf, whTypeCast, whCreate);

  /// <summary>One entity of a `with` statement: its source span and the parsed
  /// shape its type is derived from, plus the lazily computed type.</summary>
  /// <remarks>
  /// Positions are 1-based line/column in the same coordinates the
  /// index stores refs in (UTF-8 bytes, lone CR normalised). State is 0 while
  /// untyped, 1 while being typed (a cycle guard) and 2 once TypeId is final;
  /// TypeId 0 means the target could not be typed.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.CollectWithStatements (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.ReadWithEntity (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.WithEntityType (DRagLint.Index.CallResolver.pas) ?</para>
  /// <para>Used in units: DRagLint.Index.CallResolver</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TWithEntity = record
    /// <summary>First line of the entity expression.</summary>
    Line    : Integer;
    /// <summary>First column of the entity expression.</summary>
    Col     : Integer;
    /// <summary>Line just past the entity expression's end.</summary>
    EndLine : Integer;
    /// <summary>Column just past the entity expression's end (exclusive).</summary>
    EndCol  : Integer;
    /// <summary>The shape of the expression.</summary>
    HeadKind: TWithHeadKind;
    /// <summary>The head identifier, or the type name of a cast / Create.</summary>
    Head    : string;
    /// <summary>Member names applied after the head, in source order.</summary>
    Steps   : TArray<string>;
    /// <summary>0 untyped, 1 typing in progress, 2 typed.</summary>
    State   : Integer;
    /// <summary>The target's class/record/interface symbol id, 0 when unknown.</summary>
    TypeId  : Int64;
  end;

  /// <summary>One `with` statement of a source file: the span its body covers
  /// and its entities in source order (`with A, B do` is A then B).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.CollectWithStatements (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.WithEntityType (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.WithStatementsOf (DRagLint.Index.CallResolver.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.Index.CallResolver</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TWithStatement = record
    /// <summary>First line of the body statement.</summary>
    BodyLine   : Integer;
    /// <summary>First column of the body statement.</summary>
    BodyCol    : Integer;
    /// <summary>Line just past the body's end.</summary>
    BodyEndLine: Integer;
    /// <summary>Column just past the body's end (exclusive).</summary>
    BodyEndCol : Integer;
    /// <summary>The entities, in source order.</summary>
    Entities   : TArray<TWithEntity>;
  end;

  /// <summary>What the `with` scope says about a bare name at one position.</summary>
  /// <remarks>
  /// wvNone: no enclosing with target can supply the name -- ordinary
  /// scoping applies. wvMember: the innermost target that declares it is known.
  /// wvUndecided: a target at or inside the winning one could not be typed, or
  /// its surface is incomplete, so the name may be its member; bind nothing.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LayerVerdict (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveEnumValueRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeReceiverThroughWith (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.WithScopeAt (DRagLint.Index.CallResolver.pas) (+1 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TWithVerdict = (wvNone, wvMember, wvUndecided);

  /// <summary>What a with target's type declares under one name.</summary>
  /// <remarks>
  /// wmValue: a property or field. wmRoutine: a method (own, inherited
  /// or from a helper). wmOther: a class const/var or nested type -- a value no
  /// stream binds. wmUnknown: the answer is not knowable (a TObject/IInterface
  /// member the index does not hold, a member invisible from the ref's unit, or
  /// a value and a routine on one level).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LevelMemberKind (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveEnumValueRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfBareName (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.WithMemberKind (DRagLint.Index.CallResolver.pas) (+12 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TWithMemberKind = (wmNone, wmValue, wmRoutine, wmOther, wmUnknown);

  /// <summary>2026-09-23 (resolver 1.8.0-alpha): per-run counters of the
  /// with scope, printed on the calls stage's `with-scope:` ResolveLog line.</summary>
  /// <remarks>
  /// The scope only ever REMOVES or RETARGETS a binding the ordinary
  /// rungs would have made, so its declines are as important to see as its
  /// bindings. Files counts the sources parsed for their with statements.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InlineInitCallType (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.InlineInitHeadIsValue (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.VariableArgShape (DRagLint.Index.CallResolver.pas) ? (+6 more)</para>
  /// <para>Used in units: DRagLint.Index.CallResolver</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TWithScopeStats = record
    /// <summary>Bare call refs bound to a with target's method.</summary>
    CallBound       : Int64;
    /// <summary>Bare call refs left unbound because the with scope was undecided
    /// or named a non-routine / ambiguous member.</summary>
    CallDeclined    : Int64;
    /// <summary>Receivers typed through a with target's member.</summary>
    ReceiverTyped   : Int64;
    /// <summary>Receivers left untyped because the with scope was undecided.</summary>
    ReceiverDeclined: Int64;
    /// <summary>Source files parsed for their with statements.</summary>
    Files           : Int64;
    /// <summary>With statements found in them.</summary>
    Statements      : Int64;
  end;

  /// <summary>2026-09-23 (resolver 1.8.0-alpha, D14 + D16a): per-run counters of
  /// the bare member-read pass, printed on the `member-reads:` ResolveLog line.</summary>
  /// <remarks>
  /// Bound + every decline = the refs the pass was asked about.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas)</para>
  /// <para>Used in units: DRagLint.Index.CallResolver</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TMemberReadStats = record
    /// <summary>Bound to a with target's property or field.</summary>
    BoundWith : Int64;
    /// <summary>Bound to a member of the enclosing class or an ancestor: a
    /// property (D16a) or field (DEC-19, resolver 1.12.0-alpha) read bare, or
    /// either read as `Self.X`.</summary>
    BoundOwn  : Int64;
    /// <summary>Declined: the with scope was undecided.</summary>
    WithScope : Int64;
    /// <summary>Declined: the with member is a routine or a const, not a property/field.</summary>
    NotMember : Int64;
    /// <summary>Declined: a local, parameter or nested routine shadows the name.</summary>
    Shadowed  : Int64;
    /// <summary>Declined: no property or field of the name on the class chain.</summary>
    NotFound  : Int64;
    /// <summary>Declined: the NEAREST member of the name on the class chain is
    /// a method, class const/var or nested type, which hides any farther field
    /// (E5 review, resolver 1.12.0-alpha).</summary>
    Hidden    : Int64;
    /// <summary>Declined: a receiver other than Self qualifies the name.</summary>
    Qualified : Int64;
    /// <summary>Declined: the source line could not be read, or the file is stale.</summary>
    Unreadable: Int64;
  end;

  /// <summary>2026-09-23 (resolver 1.8.0-alpha): the with scope's state for one
  /// resolver run, grouped so the resolver's own field list stays readable.</summary>
  /// <remarks>
  /// Owned by TCallResolver: created in its constructor, freed in its
  /// destructor. Not thread-safe, like the resolver.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas)</para>
  /// <para>Used in units: DRagLint.Index.CallResolver</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TWithScopeState = record
    /// <summary>Source file id -> its `with` statements, parsed once per file
    /// per run. A file whose text holds no `with` keyword maps to an empty
    /// array and is never parsed. The arrays are shared references, so an
    /// entity's lazily computed type is cached in place.</summary>
    Statements     : TDictionary<Int64, TArray<TWithStatement>>;
    /// <summary>Type symbol id -> True when every ancestor of it is in this
    /// index (or is TObject / IInterface), so a name missing from its surface
    /// is really missing. The same target is asked about many names.</summary>
    SurfaceComplete: TDictionary<Int64, Boolean>;
    /// <summary>The run's counters.</summary>
    Stats          : TWithScopeStats;
  end;

  /// <summary>2026-09-23 (resolver 1.8.0-alpha): symbol rows and transitive
  /// ancestor lists, read from the store once per run.</summary>
  /// <remarks>
  /// Sound because the calls stage writes call_edges, refs.symbol_id
  /// and member_accesses and never a symbol or an ancestry row, so neither can
  /// change under the pass. The with scope and the member-read stream consult
  /// both per ref; uncached, they took the stage on ORM3 CLIENT from 276 s to
  /// 474 s -- cached, it runs in 69 s. Owned by TCallResolver.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas)</para>
  /// <para>Used in units: DRagLint.Index.CallResolver</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TResolverRowCache = record
    /// <summary>Symbol id -> its row (Default(TSymbol) when absent).</summary>
    Symbols  : TDictionary<Int64, TSymbol>;
    /// <summary>Type symbol id -> GetTransitiveAncestors' answer.</summary>
    Ancestors: TDictionary<Int64, TArray<TTypeAncestor>>;
  end;

  /// <summary>D13 (resolver 1.8.0-alpha): per-run counters of the write-ref
  /// pass, printed on the calls stage's `writes:` ResolveLog line.</summary>
  /// <remarks>
  /// Every DECLINE is counted by reason, for the reason the parenless counters
  /// give: a declined write stores nothing, so these numbers are its only
  /// trace. Bound + the seven declines = the write refs the pass was asked about.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas)</para>
  /// <para>Used in units: DRagLint.Index.CallResolver</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TWriteResolveStats = record
    /// <summary>Writes whose refs.symbol_id was set.</summary>
    Bound     : Int64;
    /// <summary>Declined: `Result:=` -- an implicit variable with no symbol row.</summary>
    ResultVar : Int64;
    /// <summary>Declined: the name of the enclosing function, or of a function
    /// around it -- a result assignment, which has no symbol row either.</summary>
    OwnName   : Int64;
    /// <summary>Declined: an enclosing `with` target may supply the name -- it
    /// cannot be typed, its surface leaves the index, or its member of the name
    /// is a class const/var or nested type.</summary>
    WithScope : Int64;
    /// <summary>Declined: two or more declarations are equally near (two used
    /// units, or a value and a routine/type of one name in one scope).</summary>
    Ambiguous : Int64;
    /// <summary>Declined: nothing of the name is visible in this index -- an
    /// RTL/VCL global, or a unit the project index does not hold.</summary>
    NotFound  : Int64;
    /// <summary>Declined: the nearest declaration is a routine, type or enum
    /// value, never a variable.</summary>
    Routine   : Int64;
    /// <summary>Declined: the source line could not be read, or the file no
    /// longer matches the index.</summary>
    Unreadable: Int64;
  end;

  /// <summary>B-28: per-run counters of the bare value-read pass, printed on the
  /// calls stage's `value-reads:` ResolveLog line.</summary>
  /// <remarks>
  /// Every DECLINE is counted by reason: a declined read stores nothing, so
  /// these numbers are its only trace. Bound + the nine declines = the read
  /// refs the pass was asked about.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas)</para>
  /// <para>Used in units: DRagLint.Index.CallResolver</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TValueReadStats = record
    /// <summary>Reads whose refs.symbol_id was set to a local, param, const or var.</summary>
    Bound     : Int64;
    /// <summary>Declined: `Result` -- an implicit variable with no symbol row.</summary>
    ResultVar : Int64;
    /// <summary>Declined: the name of an enclosing function (its result).</summary>
    OwnName   : Int64;
    /// <summary>Declined: an enclosing `with` target may supply the name.</summary>
    WithScope : Int64;
    /// <summary>Declined: the name is a property or field -- the member-read
    /// stream's binding, which also writes the member_accesses row.</summary>
    Member    : Int64;
    /// <summary>Declined: two or more declarations are equally near.</summary>
    Ambiguous : Int64;
    /// <summary>Declined: nothing of the name is visible in this index.</summary>
    NotFound  : Int64;
    /// <summary>Declined: the nearest declaration is a routine, type or enum value.</summary>
    Routine   : Int64;
    /// <summary>Declined: a receiver qualifies the read (`A.X`, `Self.X`).</summary>
    Qualified : Int64;
    /// <summary>Declined: the scope walk answered from the class or unit, but an
    /// enclosing routine's text declares the name in a way the index does not
    /// list (a local or inline const, an inline var).</summary>
    Unlisted  : Int64;
    /// <summary>Declined: the source line could not be read, or the file no
    /// longer matches the index.</summary>
    Unreadable: Int64;
  end;

  /// <summary>1.51.1 B02 / B04: counters of the library-read pass
  /// (TCallResolver.ResolveLibraryRead), in refs.</summary>
  /// <remarks>
  /// Values + Calls + ProcValues = the reads bound; Declined is every other read the
  /// pass was asked about (a declined read stores nothing).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas)</para>
  /// <para>Used in units: DRagLint.Index.CallResolver</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLibReadStats = record
    /// <summary>Bound to a library var, const, field or property (external_kind 'value').</summary>
    Values    : Int64;
    /// <summary>Bound to a library function as a paren-less CALL ('parenless-call').</summary>
    Calls     : Int64;
    /// <summary>Bound to a library routine named as a value ('proc-value').</summary>
    ProcValues: Int64;
    /// <summary>Left unbound: qualified, under a with, declared by the project, not visible in
    /// exactly one used library unit, or not decidable as a call.</summary>
    Declined  : Int64;
  end;
  /// <summary>B-31: per-run counters of the type_use pass, printed on the calls
  /// stage's `type-uses:` ResolveLog line.</summary>
  /// <remarks>
  /// Bound + the six declines = the type_use refs the pass was asked about.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas)</para>
  /// <para>Used in units: DRagLint.Index.CallResolver</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTypeUseStats = record
    /// <summary>type_use refs whose refs.symbol_id was set.</summary>
    Bound     : Int64;
    /// <summary>Declined: a generic parameter of an enclosing type or routine.</summary>
    Generic   : Int64;
    /// <summary>Declined: the name is qualified (`Unit.TType`, `TOuter.TInner`).</summary>
    Qualified : Int64;
    /// <summary>Declined: an enclosing routine's text declares the name as a
    /// local type, which the index does not list.</summary>
    Unlisted  : Int64;
    /// <summary>Declined: two or more used units declare the name.</summary>
    Ambiguous : Int64;
    /// <summary>Declined: no visible type of the name is in this index (an RTL
    /// type, or a unit the index does not hold).</summary>
    NotFound  : Int64;
    /// <summary>Declined: the source line could not be read, or the file no
    /// longer matches the index.</summary>
    Unreadable: Int64;
  end;

  /// <summary>Lane rb5-ovl: what an argument at a call site IS, as far as the
  /// overload narrowing can tell without a type checker -- a literal or
  /// constructor of a fixed kind, or a plain identifier whose declared type is
  /// a built-in scalar or string type.</summary>
  /// <remarks>
  /// asUnknown is every other expression (a call, an operator, a cast,
  /// an identifier of a type the narrowing does not classify); it never rules a
  /// candidate out. The *Var shapes are identifiers typed through
  /// TypeReceiver.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.ArgFitsParam (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.ArgShapeOfText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.SiteArgShapes (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.VariableArgShape (DRagLint.Index.CallResolver.pas) (+1 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TArgShape = (asUnknown, asIntLit, asFloatLit, asStrLit, asCharLit, asBoolLit,
    asNilLit, asSetLit, asIntVar, asFloatVar, asStrVar, asCharVar, asBoolVar);

  /// <summary>2.2 EXPRTYPE: what the expression typer made of one call argument -- not typed, an integer, a
  /// float, a Boolean value (a typed Boolean variable / field / Result; never an expression).</summary>
  TNumArgKind = (nkNone, nkInt, nkFloat, nkBool);

  /// <summary>2.2 EXPRTYPE: the numeric type of one call ARGUMENT expression, as far as the resolver's small
  /// expression typer reads it (TCallResolver.NumArgType) -- what Delphi's overload ranking for ordinal and float
  /// parameters needs.</summary>
  /// <remarks>
  /// Kind nkNone = not typed (any doubt). For nkInt either Lit (an integer literal: LitNeg and LitMag are its
  /// sign and magnitude) or the range Lo..Hi of a built-in integer type (Integer for a sum of Integer-range
  /// operands, Int64 when one is an Int64). For nkFloat, FloatRank is 1 Single, 2 Double, 3 Extended, or 0 for a
  /// float of no known type (a real constant, a `/`, a sum with a float operand). A plain value record.
  /// </remarks>
  TNumArgType = record
    /// <summary>Not typed, integer or float.</summary>
    Kind     : TNumArgKind;
    /// <summary>nkInt: True for an integer literal (LitNeg / LitMag), False for a typed value (Lo / Hi).</summary>
    Lit      : Boolean;
    /// <summary>nkInt literal: a negative value.</summary>
    LitNeg   : Boolean;
    /// <summary>nkInt literal: the magnitude.</summary>
    LitMag   : UInt64;
    /// <summary>nkInt value: the lowest value of its type.</summary>
    Lo       : Int64;
    /// <summary>nkInt value: the highest value of its type.</summary>
    Hi       : UInt64;
    /// <summary>nkFloat: 1 Single, 2 Double, 3 Extended, 0 unknown.</summary>
    FloatRank: Integer;
    /// <summary>nkInt value: the type's entry in the resolver's integer table (Integer for a sum of Integer-range
    /// operands); -1 for a literal or any other argument. A parameter of the same entry is an exact match.</summary>
    Idx      : Integer;
    /// <summary>A VARIABLE (a local, parameter, field, element or Result) -- what a var / out parameter needs.</summary>
    IsVar    : Boolean;
  end;

  /// <summary>Item 4 (resolver 1.16.0-alpha, spec 2026-10-28-untypable-receivers
  /// s.4.1): the receiver's declared type as TEXT, as far as the ladder reached
  /// it -- whether or not that type has a symbol in this index.</summary>
  /// <remarks>
  /// Text is leaf-normalised (NormalizeTypeLeaf). Pending holds the
  /// chain segments after Text the ladder could not step. Head is set instead
  /// when no project rung could type the receiver's HEAD identifier and the
  /// receiver is a plain identifier chain: the chain itself, for the library
  /// oracle to read as a type, a global or a unit-qualified type.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Index.CallResolver.TCallResolver.ResolveDeclaredMember (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfCallChain (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfInheritedReceiver (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore (DRagLint.Index.CallResolver.pas) (+15 more)</para>
  /// <para>Used in units: DRagLint.Index.CallResolver</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcvTypeText = record
    /// <summary>The declared type the ladder reached, leaf-normalised; '' none.</summary>
    Text   : string;
    /// <summary>Dot-joined segments after Text that could not be stepped; ''.</summary>
    Pending: string;
    /// <summary>An identifier-chain receiver whose head no project rung typed; ''.</summary>
    Head   : string;
    /// <summary>150-RS1 (2): the generic argument group of the declared type Text came from
    /// (`&lt;TBinder&gt;` of `TList&lt;TBinder&gt;`), set only when the project could not type it;
    /// handed to the library oracle with Text, never written to refs.receiver_type_text.</summary>
    Args   : string;
    /// <summary>150-RS1 (5): the file and line of the field / local whose declared type Text is
    /// (0 = unknown): a library type name is looked up in the uses visible there.</summary>
    DeclFile: Int64;
    /// <summary>See DeclFile.</summary>
    DeclLine: Integer;
    /// <summary>1.70 EXT170-B: the whole declared type text a SELECTOR chain ended on (`TArray&lt;TFoo&gt;`), not
    /// cut to its leaf; '' from every other rung.</summary>
    RawText: string;
    /// <summary>The file RawText is written in.</summary>
    RawFile: Int64;
    /// <summary>The scope RawText is written at.</summary>
    RawScope: Int64;
  end;

  /// <summary>B9 F1 (resolver 1.20.0-alpha): the static type of one reference, one
  /// ref_types row.</summary>
  /// <remarks>
  /// TypeSymbolId is 0 when the type is not in this index (a library type):
  /// TypeQName then holds its leaf-normalised text, otherwise the symbol's
  /// qualified name. Via names where the type came from: decl, result, member,
  /// cast, ctor, inline; literal is reserved (no rung types a literal yet).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.RefElementType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.RefStaticType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.RefSubscriptType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TargetStaticType (DRagLint.Index.CallResolver.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.Index.CallResolver, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRefStaticType = record
    /// <summary>The type's symbol in this index; 0 for a library type.</summary>
    TypeSymbolId: Int64;
    /// <summary>The symbol's qualified name, or the type text when it has none.</summary>
    TypeQName   : string;
    /// <summary>Where the type came from; '' when the target has no type.</summary>
    Via         : string;
  end;

  /// <summary>v1511 INC2 (B10, owner ruling OQ18): the binding of ONE ref for ONE host of the
  /// code include it is written in -- a row of ref_host_bindings.</summary>
  /// <remarks>
  /// Produced only for a ref inside an include that several units include as code.
  /// SymbolId = 0: that host gave no certain answer (stored as NULL). Stored only while
  /// refs.symbol_id is NULL: where the hosts agree the ref itself carries the binding.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas), declaration (DRagLint.Storage.SQLite.pas), DRagLint.Index.CallResolver.TCallResolver.HostBindings (DRagLint.Index.CallResolver.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.WriteRefHostBindings (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.Index.CallResolver, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRefHostBinding = record
    /// <summary>refs.id of the ref inside the include.</summary>
    RefId     : Int64;
    /// <summary>files.id of the host unit the binding holds for.</summary>
    HostFileId: Int64;
    /// <summary>symbols.id the ref names when compiled into that host; 0 = unbound there.</summary>
    SymbolId  : Int64;
  end;

  /// <summary>Item 4: per-run receiver counters, printed on the calls stage's
  /// `receivers:` ResolveLog line.</summary>
  /// <remarks>
  /// Only qualified sites (a receiver other than '' / Self) count.
  /// TypedLocal + TypedByNameOnly + Untyped = the qualified sites resolved.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas)</para>
  /// <para>Used in units: DRagLint.Index.CallResolver</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReceiverStats = record
    /// <summary>The receiver typed to a symbol of THIS index.</summary>
    TypedLocal     : Int64;
    /// <summary>The receiver's type is known by NAME only (no symbol here).</summary>
    TypedByNameOnly: Int64;
    /// <summary>Neither: '' was recorded.</summary>
    Untyped        : Int64;
  end;

  /// <summary>v14 (D5): receiver-typing + method-chain call resolver. Prepare  /// once (Create builds the name-candidate + file-scope maps from the whole DB),
  /// then call ResolveOne per call-site ref.</summary>
  /// <remarks>
  /// Not thread-safe; single owning thread only. Holds the ISymbolStore
  /// for the resolver's lifetime -- the store must outlive the resolver.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Storage.SQLite.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveCallTargets (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveEnumValueRefs (DRagLint.Storage.SQLite.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveMemberReadRefs (DRagLint.Storage.SQLite.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveParenlessCallRefs (DRagLint.Storage.SQLite.pas) ? (+10 more)</para>
  /// <para>Used in units: DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCallResolver = class
  strict private type
    /// <summary>1.71 USESSUFFIX: one uses entry of a unit, see UsesSlotsOf.</summary>
    TUsesSlot = record
      Target: Int64  ; { files.id the entry is resolved to; 0 = unresolved }
      Name  : string ; { the unit name as written, lower-cased }
      Line  : Integer;
      Col   : Integer;
    end;
    /// <summary>v151 INC (OQ18): a ref binder AcrossHosts runs once per host.</summary>
    /// <param name="ARef"><!-- drag-lint:auto type -->const TReference</param>
    /// <param name="AReason"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto type -->Int64 of object</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.AcrossHosts (DRagLint.Index.CallResolver.pas)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    TRefIdFn   = function(const ARef: TReference; out AReason: string): Int64 of object;
    /// <summary>v151 INC (OQ18): an edge binder AcrossHostsEdge runs once per host.</summary>
    /// <param name="ARef"><!-- drag-lint:auto type -->const TReference</param>
    /// <param name="AReason"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto type -->TCallEdge of object</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge (DRagLint.Index.CallResolver.pas)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    TRefEdgeFn = function(const ARef: TReference; out AReason: string): TCallEdge of object;
    /// <summary>v1511 INC2: the key of FHostBindings -- one ref under one host.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.HostBindings (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.NoteHostBinding (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Used in units: DRagLint.Index.CallResolver</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    TRefHostKey = record
      RefId     : Int64;
      HostFileId: Int64;
    end;
    /// <summary>D13: the scope facts of ONE enclosing routine that the write
    /// pass consults for every write inside it, computed once per pass.</summary>
    /// <remarks>
    /// Chain is the routine and the routines around it, innermost
    /// first; FnNames the lowercased names of the functions/methods on it as
    /// '|a|b|'; ClassChain the owning type then its resolved ancestors, nearest
    /// first. Cached because building it costs a store round-trip per lexical
    /// level and a type_ancestors walk, and a routine holds many writes. (The
    /// routine's first line, which the pre-merge "any `with` above" scan read,
    /// went with that scan: the with scope is WithScopeAt's, per position.)
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.ScopeWriteTarget/6 (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.ScopeWriteTarget/7 (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.WriteScopeOf (DRagLint.Index.CallResolver.pas) (+2 more)</para>
    /// <para>Used in units: DRagLint.Index.CallResolver</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    TWriteScope = record
      Chain     : TArray<Int64>;
      FnNames   : string;
      ClassChain: TArray<Int64>;
    end;
  strict private
    FStore      : ISymbolStore;
    { v21: consulted ONLY on primary-store miss; see the constructor's param doc. }
    FExtraStores: TArray<ISymbolStore>;
    // Lowercased simple type name -> candidate class/interface/record symbols.
    FNameToCands: TObjectDictionary<string, TList<TSymbol>>;
    // Option 4: lowercased routine name -> candidate UNIT-LEVEL routines (free
    // procedures/functions). Deliberately separate from FNameToCands: that map
    // holds TYPES for receiver typing, and a bare call resolves against
    // routines, so merging them would make every lookup filter by kind.
    FNameToRoutines: TObjectDictionary<string, TList<TSymbol>>;
    // 2026-09-23 (enum-value-ref-binding): lowercased enum-value name -> every
    // enum_value declaration of that name in the index. The CANDIDATE set of the
    // enum-value pass; R1/R2/R3 narrow it per ref. A third map rather than a
    // wider FNameToCands for the reason that map's own comment gives: this one
    // holds VALUES, FNameToCands holds TYPES for receiver typing, and merging
    // them would make every receiver lookup filter by kind.
    FNameToEnumValues: TObjectDictionary<string, TList<TEnumValueDecl>>;
    // 2026-09-23: lowercased name -> unit-level const/var declarations. The
    // SHADOW set of the enum-value pass's rule R3(c) -- a hit there makes that
    // pass DECLINE -- and the CANDIDATE set of the bare write pass's unit rungs
    // (D13, UnitScopeWriteTarget) and of rung 3d (D22, LookupUnitQualifiedValue).
    FNameToUnitValues: TObjectDictionary<string, TList<TSymbol>>;
    // 2026-09-23: per-run counters of the enum-value pass. Every decline is
    // counted by reason, because a pass that answers `certain` or nothing leaves
    // no other trace of what it refused.
    FEnumStats       : TEnumResolveStats;
    // 2026-09-24 (D22, ruling R13): rung 3d bindings, counted APART from
    // FEnumStats.Bound because a unit var/const is not an enum value -- the
    // calls stage reconciles each against what it wrote.
    FUnitValueBound  : Int64;
    // 1.68 EXT168-GH24ADDR: edges this resolver returned with EdgeKind 'address' (see AddressEdges).
    FAddressEdges    : Int64;
    // E-RENAME-RESIDUE (1.52): the default property TypeOfSelectorChain's LAST '[' selector took, and
    // the type it was looked up on; 0 when that selector was not a default-property step. Read by
    // ResolveIndexAccess right after the call, reset per selector.
    FIndexDefaultProp : Int64;
    FIndexDefaultOwner: Int64;
    // 151 PF: DRAGLINT_PROFILE_CALLS, read once in Create. Ticks count the outermost
    // entry of a slot only (recursion is not double-counted); hits count every entry.
    FProfileOn   : Boolean;
    { 1.61 EXT item 11: DRAGLINT_FORIN_INTRINSIC_OFF=1, read once in Create -- the positive-control
      seam of DLTester DLT.CR.ForinEnumeratorRefs: the for-in members of an array / string / set stay unbound. }
    FForInIntrinsicOff: Boolean;
    FProfTicks: array[TCallProfSlot] of Int64;
    FProfHits : array[TCallProfSlot] of Int64;
    FProfDepth: array[TCallProfSlot] of Integer;
    // 2026-09-24 (D22, R14 review): rung 3c `Unit.enumValue` refs the
    // UnshadowedUnitFile gate declined although the receiver names one unit.
    FEnumUnitGateDeclined: Int64;
    // 2026-09-23: per-run counters of the parenless-call pass, same reason.
    FParenlessStats  : TParenlessResolveStats;
    // 2026-09-23 (D13): per-run counters of the write-ref pass, same reason.
    FWriteStats      : TWriteResolveStats;
    // 2026-11-07 (E-USE-EDGES-PHASE2): the type the LAST ResolveWriteRef found
    // its member on (`with` target, or the class for `Self.X`); 0 when the
    // scope walk answered. Read only by ResolveWriteEdge, right after the call.
    FWriteReceiver   : Int64;
    // Declaring file id -> the resolved target file ids it can see (uses graph).
    FFileScope  : TObjectDictionary<Int64, TList<Int64>>;
    // 152c RINC: code-include file id -> the host it belongs to (an interface site wins).
    FIncHost    : TDictionary<Int64, TIncludeHostRow>;
    // v151 INC (OQ18): code-include file id -> EVERY host that includes it as code.
    FIncHosts   : TObjectDictionary<Int64, TList<TIncludeHostRow>>;
    // v151 INC (OQ18): the host a multi-host include ref is being resolved for (IncFileId = 0: none).
    FCurHost    : TIncludeHostRow;
    // v1511 INC2 (B10): (ref, host) -> the symbol that host binds (0 = it declined), collected by
    // the per-host passes of every stream; the store persists it as ref_host_bindings.
    FHostBindings: TDictionary<TRefHostKey, Int64>;
    // 1.52 EXTINC (B9i): a variant-tagged include ref -> the hosts of its define context only; a ref
    // absent here resolves under every host of its include (FIncHosts).
    FRefHosts   : TObjectDictionary<Int64, TList<TIncludeHostRow>>;
    // 1.52 EXTINC: a variant-tagged include symbol -> the first host of its define context.
    FSymHost    : TDictionary<Int64, Int64>;
    // Cache of a routine/type symbol's direct children, keyed by symbol id, so a
    // per-ref field/method scan does not re-hit the DB for the same enclosing
    // symbol repeatedly across a whole-DB pass.
    FChildCache : TObjectDictionary<Int64, TList<TSymbol>>;
    // Cache: source file id -> its lines (0-based array). A single whole-DB pass
    // touches many refs in the same file; read each file at most once.
    FLineCache  : TObjectDictionary<Int64, TStringList>;
    // File ids whose ON-DISK content no longer matches what the index recorded
    // (or which could not be read at all). Populated by LinesOf, one probe per
    // file per run. See LinesOf for why this exists.
    FStaleFiles : TDictionary<Int64, Boolean>;
    // 2026-09-23 (resolver 1.8.0-alpha): the with scope's per-run state -- see
    // TWithScopeState.
    FWith           : TWithScopeState;
    // rb5-ovl: the call site ResolveOne is resolving, so PickFromMatches can read
    // its argument SHAPES lazily -- only when arity leaves a tie. FSiteLines is
    // nil outside ResolveOne's site (and FSiteArgCount -1 when arity is
    // unknown); FSiteShapesState is 0 = not read yet, 1 = read, 2 = unreadable.
    FSiteRef        : TReference;
    FSiteLines      : TStringList;
    FSiteArgCount   : Integer;
    FSiteShapes     : TArray<TArgShape>;
    // 151 RB-B: per argument of the same site, the declared type key (lower
    // case, no blanks) of a plain identifier whose type is known -- since G79
    // (1.61) a built-in family type too; '' for any other argument. Filled
    // with FSiteShapes, valid while FSiteShapesState = 1.
    FSiteArgTypes   : TArray<string>;
    // X9 (1.63): per argument, the type SYMBOL id TypeReceiverCore gave it (0 =
    // no symbol in this index); filled with FSiteArgTypes.
    FSiteArgTypeIds : TArray<Int64>;
    // 2.2 EXPRTYPE: per argument of the same site, its source text (LexCallArguments); filled with FSiteShapes.
    FSiteArgTexts   : TArray<string>;
    FSiteShapesState: Integer;
    // Per-run counters of the bare member-read pass.
    FMemberReadStats: TMemberReadStats;
    // 1.8.0: symbol rows and ancestor lists, read once per run -- see
    // TResolverRowCache.
    FRows           : TResolverRowCache;
    // ENG-16: lowercased receiver text -> UnitNameToFileId's answer, so rung 4b
    // asks the store once per distinct receiver rather than once per call site.
    FUnitFileOf : TDictionary<string, Int64>;
    // D13: enclosing routine id -> its TWriteScope, built on first use.
    FWriteScopes: TDictionary<Int64, TWriteScope>;
    // B-28: counters of the bare value-read pass.
    FValueReadStats: TValueReadStats;
    // 1.51.1 B02 / B04: counters of the library-read pass.
    FLibReadStats: TLibReadStats;    // B-28: routine id -> '|name|...|' its text declares as a const or an
    // inline const/var, lowercased; built on first use (LocalDeclNamesOf).
    FLocalDecls: TDictionary<Int64, string>;
    /// <summary>1.43: per untyped inline var, by symbol id, the type its initializer decided; '' declined.</summary>
    FInlineInitTypes: TDictionary<Int64, string>;
    { B9 F1: the static type by target symbol, negatives too: one per symbol, read per ref. }
    FTargetStaticTypes: TDictionary<Int64, TRefStaticType>;
    // B-31: counters of the type_use pass.
    FTypeUseStats: TTypeUseStats;
    // B-31: file id -> its type symbols and its root (unit/program) symbol.
    FFileTypes: TDictionary<Int64, TArray<TSymbol>>;
    { Item 4: the library oracle over FExtraStores (no stores -> every Bind is no-store), the
      receiver counters, and the lower-cased uses list per file (+ the .dpr's, loaded once). }
    FOracle   : TLibraryOracle;
    FReceiverStats : TReceiverStats;
    FFileUses : TDictionary<Int64, TArray<string>>;
    { 151 PF: GetUnitUsesForFile per DECLARING file, read once per pass -- BindExternally's
      DeclUses read it per library-typed receiver (21015 reads, 11.4 s of a CLIENT resolve). }
    FDeclFileUses: TDictionary<Int64, TArray<TUnitUse>>;
    { 1.69 PERF-INDEX3: SiteUsesInOrder's one-file cache (241k calls on DL, refs arrive file by file) --
      the head (System, SysInit, interface uses), the implementation uses with their start lines, whether
      those lines ascend (then the visible set is a prefix), and the last answer with its prefix length. }
    FSiteUsesFile : Int64;
    FSiteUsesHead : TArray<string>;
    FSiteUsesImpl : TArray<string>;
    FSiteUsesLines: TArray<Integer>;
    FSiteUsesAsc  : Boolean;
    FSiteUsesK    : Integer;
    FSiteUsesLast : TArray<string>;
    FUnitFiles    : TObjectDictionary<string, TList<Int64>>; { 1.71 USESSUFFIX: last part of a unit name -> its .pas files; nil until asked }
    FSlotsFile    : Int64;             { 1.71 USESSUFFIX: UsesSlotsOf's one-file cache }
    FSlots        : TArray<TUsesSlot>;
    FDprUses  : TArray<string>;
    FDprLoaded: Boolean;
    { D01: the project's helper rows per lower-cased library type name (type_helpers by name). }
    FLibTypeHelpers: TDictionary<string, TArray<THelperEdge>>;
    { 1.52 EXTR (RES found): with NO library store, the stored library binding of the refs of ONE
      file (ref id -> stored row), loaded on that file's first rung-5 miss; FKeptFileId names it. }
    FKeptRefs  : TDictionary<Int64, TReference>;
    FKeptFileId: Int64;
    { 1.67 COPYBIND-167: files.id of every COND-SEL project copy (project_copies). A copy of a library
      unit is the LIBRARY's declaration: its types never count as the project's own (ProjectDeclaresTypeName;
      1.67 TYU1B: ProjectDeclaresTypeAtSite for the library type-use stream). Read once at construction. }
    FCopyFiles: TDictionary<Int64, Boolean>;

    /// <summary>1.52 EXTR: a call ref no store can bind this run keeps the library binding an earlier
    /// run wrote (refs.external_target / external_kind, and receiver_type_text when the stored row
    /// carries it), instead of losing it, when this pass has NO library store.</summary>
    /// <param name="ACallRef">The ref being resolved; Id and FileId are consulted.</param>
    /// <param name="AEdge">The edge ResolveOne built; its external fields are filled when a stored
    /// binding exists, untouched otherwise.</param>
    /// <remarks>
    /// Only reached at rung 5 with TargetSymbolId = 0, so a local answer still wins and a
    /// name the project now declares is never answered from the old library binding.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetReferencesFromFile, DRagLint.Index.CallResolver.TCallResolver.HasLibraryStore, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Clear, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Reads: FKeptFileId, FKeptRefs, FStore   Writes: FKeptFileId</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetReferencesFromFile"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.HasLibraryStore"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure KeepStoredExternal(const ACallRef: TReference; var AEdge: TCallEdge);
    /// <summary>1.67 COND-ORACLE (SPEC-COND-INDEX section 3): when the library oracle's last answer
    /// came from a PROJECT COPY of a library unit (TLibraryOracle.LastLocalId), binds the edge to
    /// this index's symbol the way rungs 3 / 3b bind a member of a project type, instead of
    /// writing the library name onto refs.external_target.</summary>
    /// <param name="ARef">The site; its Kind and NameText pick the rung.</param>
    /// <param name="AArgCount">The site's argument count (ResolveOne); -1 where none is counted.</param>
    /// <param name="AArgsKnown">False where the arguments were not counted.</param>
    /// <param name="AEdge">The edge whose ExternalTarget the oracle just filled; replaced by a
    /// project binding, or left as it is.</param>
    /// <remarks>
    /// Only a plain answer (LastKind '') whose symbol is a member of a project class / record /
    /// interface is taken: the member is looked up again on that owner (LookupMethodOnType /
    /// LookupMemberOnType), so overloads, confidence, an address-taken procedure and a
    /// property's accessor come out exactly as for a receiver typed in the project. Anything
    /// else keeps the name. A no-op when the project has no project_copies row.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.TCallResolver.IsAddressTakenProcedure, DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType, DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType, DRagLint.Index.CallResolver.TCallResolver.MemberAccessMode, DRagLint.Index.CallResolver.TCallResolver.ResolveAccessor, DRagLint.Index.CallResolver.TCallResolver.SymbolById, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 19 (cyclomatic, outer body), 48 lines (full implementation)</para>
    /// <para>Reads: FOracle   Writes: FAddressEdges</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.IsAddressTakenProcedure"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.MemberAccessMode"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveAccessor"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AdoptCopyAnswer(const ARef: TReference; AArgCount: Integer; AArgsKnown: Boolean; var AEdge: TCallEdge);

    /// <summary>The type a bare type name at ARef names, by Delphi's scope order;
    /// the shared lookup behind ResolveTypeUse and ResolveEnumCast.</summary>
    /// <param name="ARef">The ref naming the type; FileId, NameText, StartLine, StartCol and
    /// EnclosingSymbolId are consulted.</param>
    /// <param name="AReason">OUT: '' when found; otherwise 'unreadable' | 'qualified' |
    /// 'generic' | 'unlisted' | 'ambiguous' | 'not-found'.</param>
    /// <returns>The class / interface / record / type / enum id, or 0.</returns>
    /// <remarks>
    /// Counts nothing: each public caller keeps its own counters.
    /// 149 RB2 item 5: two or more used-unit types of the name are decided by Delphi's uses
    /// order (UsesOrderPick) at the ref's line, else 'ambiguous'.
    /// 1.67 PTR167: at a bare site (no `&lt;` after the name) of a System built-in name (`P: Pointer`)
    /// a GENERIC type of that name (Spring4D's `Pointer&lt;T&gt;`) is no candidate at any step; with
    /// nothing else the use answers 0 / 'not-found', like the built-in.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LookupTypeName (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveAttribute (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveEnumCast (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveExceptionType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveTypeRead (DRagLint.Index.CallResolver.pas) (+1 more)</para>
    /// <para>Calls: ChildrenOf, Copy, Default, DRagLint.Index.CallResolver.IsSystemBuiltinTypeName, DRagLint.Index.CallResolver.NamesGenericParam, DRagLint.Index.CallResolver.TCallResolver.AcrossHosts, DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.CallResolver.TCallResolver.BareReadSite, DRagLint.Index.CallResolver.TCallResolver.CandInScope, DRagLint.Index.CallResolver.TCallResolver.CopyArityMismatch (+25 more)</para>
    /// <para>Returns: 0; UnitQualifiedType(Rcv); FindChildOfKind(Cur.Id, ARef.NameText, TYPE_LIKE, False).Id; FindChildOfKind(Anc.SymbolId, ARef.NameText, TYPE_LIKE, False).Id; S.Id; UsesOrderPick(Ids, ARef.FileId, ARef.StartLine)</para>
    /// <para>Complexity: 53 (cyclomatic, outer body), 198 lines (full implementation)</para>
    /// <para>Reads: FNameToCands, FIncHost, FCopyFiles</para>
    /// <para>Mutates: AReason (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.IsSystemBuiltinTypeName"/>
    /// <seealso cref="DRagLint.Index.CallResolver.NamesGenericParam"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.BareReadSite"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LookupTypeName(const ARef: TReference; out AReason: string): Int64;
    { 149 RB2 item 5 (147 B4 residue / B5's tie-break across sections): of ACandIds, top-level
      types of OTHER units, the one Delphi's uses order picks for a mention at ALine of AFile --
      the unit listed LAST wins, the implementation uses coming after the interface uses; a
      unit of the implementation uses clause is not visible above that clause (an interface
      mention). 0 when a candidate's unit is not in AFile's uses exactly once, when two
      candidates share a unit, or when none is visible at ALine. }
    /// <summary><!-- drag-lint:auto sum -->149 RB2 item 5 (147 B4 residue / B5's
    /// tie-break across sections): of ACandIds, top-level types of OTHER units, the one
    /// Delphi's uses order picks for a mention at ALine of AFile -- the unit listed LAST
    /// wins, the implementation uses coming after the interface uses; a unit of the
    /// implementation uses clause is not visible above that clause (an interface
    /// mention). 0 when a candidate's unit is not in AFile's uses exactly once, when two
    /// candidates share a unit, or when none is visible at ALine.</summary>
    /// <param name="ACandIds"><!-- drag-lint:auto type -->const TArray&lt;Int64&gt;</param>
    /// <param name="AFile"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="ALine"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: 0; Id.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LookupTypeName (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile, DRagLint.Index.CallResolver.TCallResolver.SymbolById, DRagLint.Index.CallResolver.TCallResolver.UnitFileOfDecl, System.StrUtils.EndsText, System.SysUtils.ChangeFileExt, System.SysUtils.ExtractFileName, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 30 lines (full implementation)</para>
    /// <para>Reads: FStore</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.UnitFileOfDecl"/>
    /// <seealso cref="System.StrUtils.EndsText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UsesOrderPick(const ACandIds: TArray<Int64>; AFile: Int64; ALine: Integer): Int64;

    /// <summary>The names ARoutineId's implementation text declares in a const
    /// or type section, or as an inline const / var -- declarations the extractor
    /// does not emit as symbols -- as '|name|...|', lowercased and cached.</summary>
    /// <param name="ARoutineId">A routine symbol; its ImplStartLine..ImplEndLine
    /// is scanned, nested routines included (a wider set only declines more).</param>
    /// <param name="AFileId">The file holding that implementation.</param>
    /// <returns>'|' when nothing is declared or the text cannot be read.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LookupTypeName (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveBareValueRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryTypeUse.DeclaredInScope (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.RoutineDeclaresName (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ValueDeclaredText (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.CodeTokens, DRagLint.Index.CallResolver.TCallResolver.LinesOf, DRagLint.Index.CallResolver.TCallResolver.LocalDeclNamesOf.IsDeclMark, DRagLint.Index.CallResolver.TCallResolver.LocalDeclNamesOf.IsName, DRagLint.Index.CallResolver.TCallResolver.SymbolById, IsIdentStart, Pos, System.Classes.TStrings.GetCount, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.Math.Min/2</para>
    /// <para>Complexity: 23 (cyclomatic, outer body), 71 lines (full implementation)</para>
    /// <para>Reads: FLocalDecls</para>
    /// <seealso cref="DRagLint.Index.CallResolver.CodeTokens"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LinesOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LocalDeclNamesOf.IsDeclMark"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LocalDeclNamesOf.IsName"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LocalDeclNamesOf(ARoutineId, AFileId: Int64): string;
    /// <summary>Review 2026-10-23: whether the scope of ADecl, a local
    /// variable or parameter, covers position (ALine, ACol).</summary>
    /// <param name="ADecl">A local_var or param symbol of the routine at the site.</param>
    /// <param name="AFileId">The file holding the site and the declaration.</param>
    /// <param name="ALine">The site's line.</param>
    /// <param name="ACol">The site's column.</param>
    /// <returns>True for a parameter; for a var-section variable declared at or
    /// before the site (an anonymous method's var section can follow it). For an INLINE `var` it is True only when the declaration lies
    /// at or before the site and the block it sits in -- a `for var` loop's body,
    /// else the enclosing begin/try/case/repeat block -- has not closed before
    /// the site, and (1.67 EXT-CATCH UBA-1) the site is not inside the declaration itself
    /// (its initializer up to the `;`, a `for var` header up to the `do`). False when the
    /// text cannot be read.</returns>
    /// <remarks>
    /// Text-based, conservative: a block shape it does not model reads
    /// as closed, which only declines.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LocalInScopeAt (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.OuterLocalInScopeAt (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.LocalScopeCovers/5</para>
    /// <para>Returns: LocalScopeCovers(ADecl, AFileId, ALine, ACol, Pending)</para>
    /// <para>Overload 1 of 2</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LocalScopeCovers"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LocalScopeCovers(const ADecl: TSymbol; AFileId: Int64; ALine, ACol: Integer): Boolean; overload;
    /// <summary>1.67 EXT-CATCH UBA-1: LocalScopeCovers, also telling WHY an inline `var` does not
    /// cover the site.</summary>
    /// <param name="ADecl">As for the other overload.</param>
    /// <param name="AFileId">As for the other overload.</param>
    /// <param name="ALine">As for the other overload.</param>
    /// <param name="ACol">As for the other overload.</param>
    /// <param name="APending">OUT: True when ADecl is an inline `var` and the site lies inside
    /// its own declaration -- after its name, before the `;` that ends `var X := expr` or the `do`
    /// of a `for var` header. dcc reads a name there in the scope outside the new local
    /// (`var Syn:= Lines(SYN)` reads the constant SYN), so the caller looks further out.</param>
    /// <returns>As for the other overload; always False when APending is True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LocalScopeCovers/4 (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ScopeWriteTarget/7 (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.CallResolver.CodeTokens, DRagLint.Index.CallResolver.InlineDeclOpen, DRagLint.Index.CallResolver.InlineScopeOpen, DRagLint.Index.CallResolver.InlineVarAt, DRagLint.Index.CallResolver.PosAtOrBefore, DRagLint.Index.CallResolver.TCallResolver.LinesOf, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.SysUtils.CharInSet/2, System.SysUtils.SameText/2</para>
    /// <para>Returns: (ADecl.StartLine &lt; ALine) or ((ADecl.StartLine = ALine) and (ADecl.StartCol &lt;= ACol)); not APending and InlineScopeOpen(Toks, IsFor); PosAtOrBefore(ALine, ACol, ADecl.EndLine, ADecl.EndCol)</para>
    /// <para>Overload 2 of 2</para>
    /// <para>Complexity: 15 (cyclomatic, outer body), 28 lines (full implementation)</para>
    /// <para>Mutates: APending (out)</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Index.CallResolver.CodeTokens"/>
    /// <seealso cref="DRagLint.Index.CallResolver.InlineDeclOpen"/>
    /// <seealso cref="DRagLint.Index.CallResolver.InlineScopeOpen"/>
    /// <seealso cref="DRagLint.Index.CallResolver.InlineVarAt"/>
    /// <seealso cref="DRagLint.Index.CallResolver.PosAtOrBefore"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LocalScopeCovers(const ADecl: TSymbol; AFileId: Int64; ALine, ACol: Integer;
      out APending: Boolean): Boolean; overload;
    /// <summary>Review 2026-10-23 (W5-res2): the local or parameter named AName
    /// of ARef's enclosing routine that ARef's site sees -- the nearest
    /// declaration at or before the site whose block covers it, the rule
    /// ScopeWriteTarget applies to value reads and writes. Used to type a
    /// receiver, so two same-name inline vars never type it from the first.</summary>
    /// <param name="ARef">EnclosingSymbolId, FileId, StartLine and StartCol are
    /// consulted.</param>
    /// <param name="AName">The identifier, matched case-insensitively.</param>
    /// <param name="ADeclared">True when the routine declares a local or
    /// parameter of that name at all, whether or not it covers the site.</param>
    /// <returns>The declaration in scope at the site, an outer routine's included (1.43); a
    /// zero-Id symbol when none is declared or none covers the site.</returns>
    /// <remarks>
    /// ADeclared with a zero-Id result is 'ambiguous': the caller
    /// declines, and the name still shadows fields, unit values and types.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.BindProceduralSlot (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ForInIntrinsicTarget (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InlineInitCallType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InlineInitHeadIsValue (DRagLint.Index.CallResolver.pas) (+5 more)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.InsertNearestFirst, DRagLint.Index.CallResolver.TCallResolver.ChildrenOf, DRagLint.Index.CallResolver.TCallResolver.LocalScopeCovers/4, DRagLint.Index.CallResolver.TCallResolver.OuterLocalInScopeAt, DRagLint.Index.CallResolver.TCallResolver.ProfBegin, DRagLint.Index.CallResolver.TCallResolver.ProfEnd, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.SameText/2</para>
    /// <para>Returns: Default(TSymbol); OuterLocalInScopeAt(ARef, AName)</para>
    /// <para>Mutates: ADeclared (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.InsertNearestFirst"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ChildrenOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LocalScopeCovers"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.OuterLocalInScopeAt"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ProfBegin"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LocalInScopeAt(const ARef: TReference; const AName: string; out ADeclared: Boolean): TSymbol;
    /// <summary>1.43 (RECV-UNDECIDABLE slice): for a site in a nested routine, the parameter or
    /// local named AName of the nearest outer routine that declares it before the site.</summary>
    /// <param name="ARef">EnclosingSymbolId, FileId, StartLine and StartCol are consulted.</param>
    /// <param name="AName">The identifier, matched case-insensitively.</param>
    /// <returns>The declaration; a zero-Id symbol when none is visible.</returns>
    /// <remarks>
    /// An outer declaration after the site -- a var section following the nested
    /// routine, an inline var in the outer body -- is out of scope and shadows nothing, so the
    /// walk goes on. Stops at the first symbol that is not a routine. Pinned by
    /// tests\callresolve\run_nested_outer_local_bind.ps1.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LocalInScopeAt (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.InsertNearestFirst, DRagLint.Index.CallResolver.TCallResolver.ChildrenOf, DRagLint.Index.CallResolver.TCallResolver.LocalScopeCovers/4, DRagLint.Index.CallResolver.TCallResolver.SymbolById, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.SameText/2</para>
    /// <para>Returns: Default(TSymbol)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.InsertNearestFirst"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ChildrenOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LocalScopeCovers"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function OuterLocalInScopeAt(const ARef: TReference; const AName: string): TSymbol;
    /// <summary>1.43 (INLINE-VAR-CTOR-UNTYPED): the type text of a value declaration:
    /// its written type, or, for an inline var with none, the type its initializer
    /// decides, exactly as if `var X: TFoo` had been written.</summary>
    /// <param name="ADecl">A local_var, param, field or property; a zero-Id symbol answers ''.</param>
    /// <returns>The type text in source spelling; '' when none is written and none is decided.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.SetItem</exception>
    /// <remarks>
    /// Decided shapes: `X := [Unit.]TType[&lt;args&gt;].Member[(args)]` whose head names no
    /// value in scope, and an initializer ending in a call whose result the ladder types to a type
    /// of this index. `X := Y as TType` takes the cast's type (ParseAsInit). `for var X in Ident do`
    /// and `X := Ident[i]` take the element type of a collection Ident (ValueElementTypeText);
    /// `X := F(x)`, `X := A.B(x)` and `X := A.Field` take a collection result as written, and
    /// `for var X in` the same three take its element (InitResultText). An operator after the
    /// chain and any other for-var answer ''. An unresolved receiver is better than a wrong one. Pinned by
    /// tests\callresolve\run_inline_var_ctor_bind.ps1 and run_forin_element_bind.ps1. Memoised per
    /// declaration.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BindProceduralSlot (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TargetStaticType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfOrdinaryName/3 (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.TypeHead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore (DRagLint.Index.CallResolver.pas) (+1 more)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.SetItem, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Returns: ADecl.Signature; DecideInlineInitType(ADecl)</para>
    /// <para>Reads: FInlineInitTypes   Writes: FInlineInitTypes</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.SetItem"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LocalTypeText(const ADecl: TSymbol): string;
    /// <summary>1.43: decides the type of the untyped inline var ADecl from its initializer. 1.69 EXT169-RES-A: a
    /// lone value initializer (`var R := AObj;` -- parameter, local, field, unit var in scope) gives that value's
    /// declared type when the text names the same type at the inline var.</summary>
    /// <param name="ADecl">A local_var with an empty signature.</param>
    /// <returns>The type text; '' on every decline, including a stale or unreadable file.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LocalTypeText (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, Default, DRagLint.Index.CallResolver.InlineVarAt, DRagLint.Index.CallResolver.IsIdentChain, DRagLint.Index.CallResolver.ParseAsInit, DRagLint.Index.CallResolver.ParseForInIdent, DRagLint.Index.CallResolver.ParseIndexInit, DRagLint.Index.CallResolver.ParseInlineInit, DRagLint.Index.CallResolver.TCallResolver.CollectionElementOfText, DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType.ParenlessElementText (+28 more)</para>
    /// <para>Returns: ''; ValueElementTypeText(Site, Collection, True); ParenlessElementText(Site, Collection); CollectionElementOfText(Text, FromFile, FromScope, ADecl.FileId, ADecl.ParentId); DefType; if TypeTextSameAt(CastType, ADecl.FileId, ADecl.ParentId, ADecl.FileId, ADecl.ParentId) then CastType else ''; ValueElementTypeText(Site, Subscripted, False); ValText; LibraryFunctionResultText(Site, Lone); InlineInitMemberType(TypeId, Init.TypeText, Init.Member, ADecl.FileId); Init.TypeText; InlineInitCallType(Site, Init.Head, Init.Call); Text; LibraryFunctionResultText(Site, Init.Head)</para>
    /// <para>Complexity: 46 (cyclomatic, outer body), 134 lines (full implementation)</para>
    /// <para>Reads: FNameToRoutines</para>
    /// <seealso cref="DRagLint.Index.CallResolver.InlineVarAt"/>
    /// <seealso cref="DRagLint.Index.CallResolver.IsIdentChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.ParseAsInit"/>
    /// <seealso cref="DRagLint.Index.CallResolver.ParseForInIdent"/>
    /// <seealso cref="DRagLint.Index.CallResolver.ParseIndexInit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DecideInlineInitType(const ADecl: TSymbol): string;
    /// <summary>1.70 EXT170-B: the type id of the value AExpr, a selector chain, at ASite.</summary>
    /// <param name="ASite">FileId, EnclosingSymbolId, StartLine and StartCol are consulted.</param>
    /// <param name="AExpr">A chain ParseChainInit accepted, or a prefix of one.</param>
    /// <param name="AText">Receives the ladder's text; RawText only for a dotted chain without a call.</param>
    /// <returns>The id, or 0. A dotted chain without a call goes through TypeOfSelectorChain, because the ladder
    /// falls back to reading the LAST segment as a type name.</returns>
    function ChainValueType(const ASite: TReference; const AExpr: string; out AText: TRcvTypeText): Int64;
    /// <summary>1.70 EXT170-B: the declared type of member AName of a type of this index, for a chain step.</summary>
    /// <param name="AOwnerId">The type's symbol id.</param>
    /// <param name="AName">The member's name.</param>
    /// <param name="AIsCall">The step has an argument list: a field or property then holds a procedural value
    /// and declines.</param>
    /// <param name="AFile">Receives the file the text is written in.</param>
    /// <param name="AScope">Receives the level the text is written at.</param>
    /// <returns>MemberResultText, and also the result of an overload set of one class whose members all write
    /// the same type; '' otherwise.</returns>
    function ChainMemberText(AOwnerId: Int64; const AName: string; AIsCall: Boolean; out AFile, AScope: Int64): string;
    /// <summary>1.70 EXT170-B: the declared type text of the selector chain AExpr at ASite.</summary>
    /// <param name="ASite">FileId, EnclosingSymbolId, StartLine and StartCol are consulted.</param>
    /// <param name="AExpr">The chain: `A.B.C`, `A.F(x).G`, `A.B[i]`.</param>
    /// <param name="AFile">Receives the file the text is written in.</param>
    /// <param name="AScope">Receives the level the text is written at.</param>
    /// <returns>The text as written there; '' when any step is not proved.</returns>
    function ChainDeclaredText(const ASite: TReference; const AExpr: string; out AFile, AScope: Int64): string;
    /// <summary>1.70 EXT170-B: the type `for var X in AExpr` gives X when AExpr is a class, record or interface of
    /// this index: the Current of its own GetEnumerator, else the element of the library list it derives from.</summary>
    /// <param name="ASite">FileId, EnclosingSymbolId, StartLine and StartCol are consulted.</param>
    /// <param name="AExpr">The iterated chain.</param>
    /// <param name="AFile">Receives the file the text is written in.</param>
    /// <param name="AScope">Receives the level the text is written at.</param>
    /// <returns>The text; '' when the type enumerates nothing this index can prove.</returns>
    function ChainEnumeratedText(const ASite: TReference; const AExpr: string; out AFile, AScope: Int64): string;
    /// <summary>1.70 EXT170-B: the result of a member of the LIBRARY value or type a chain's prefix names:
    /// `TRegEx.Match(S, P)`, `A.Lines.Text`.</summary>
    /// <param name="ASite">FileId, EnclosingSymbolId, StartLine and StartCol are consulted.</param>
    /// <param name="AHead">The chain's first identifier.</param>
    /// <param name="AExpr">The chain.</param>
    /// <param name="AElement">True: the element type of the result (a for-in).</param>
    /// <returns>The text, which names the same library type at ASite; '' otherwise.</returns>
    function ChainLibraryText(const ASite: TReference; const AHead, AExpr: string; AElement: Boolean): string;
    /// <summary>2.2 X5: the result of a chain of helper members on a value whose declared type is no project type:
    /// `S.Trim.ToUpper`, `S.Substring(1).Trim`, `pCommand.Trim` -- each step through the project helper of the type
    /// when one is active at ASite (the RTL listed in the project), else through the library oracle.</summary>
    /// <param name="ASite">FileId, EnclosingSymbolId, StartLine and StartCol are consulted.</param>
    /// <param name="AHead">The chain's first identifier: a value in scope (parameter, local, inline var, field).</param>
    /// <param name="AExpr">The chain; every segment after the head is a member name with at most one argument list.</param>
    /// <param name="AElement">True: the element type of the last result (a for-in).</param>
    /// <returns>The last step's type text; '' when the head is no value, a step meets a project type (that is
    /// ChainDeclaredText's), a step names no member, or a step before the last is generic.</returns>
    function HelperChainText(const ASite: TReference; const AHead, AExpr: string; AElement: Boolean): string;
    /// <summary>1.43: whether AHead, the first identifier of an initializer at ASite, could be a
    /// value or a routine rather than a type or unit qualifier.</summary>
    /// <param name="ASite">FileId, EnclosingSymbolId, StartLine and StartCol are consulted.</param>
    /// <param name="AHead">The identifier.</param>
    /// <returns>True when any local, parameter, class-chain member, project routine, project
    /// unit-level value or with member of the name exists, visible here or not.</returns>
    /// <remarks>
    /// Over-answers on purpose: True only declines the inference.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.LocalInScopeAt, DRagLint.Index.CallResolver.TCallResolver.TypeReceiverThroughWith, System.Generics.Collections.TDictionary.ContainsKey, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Returns: Handled</para>
    /// <para>Reads: FNameToRoutines, FNameToUnitValues, FWith</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LocalInScopeAt"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeReceiverThroughWith"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function InlineInitHeadIsValue(const ASite: TReference; const AHead: string): Boolean;
    /// <summary>1.43: the type `TType.Member` yields, for a TType of this index.</summary>
    /// <param name="ATypeId">The type's symbol id.</param>
    /// <param name="ATypeText">TType as written, returned for a constructor.</param>
    /// <param name="AMember">The member's name.</param>
    /// <param name="AFileId">The file of the initializer.</param>
    /// <returns>ATypeText for constructors only, and for a `Create` the chain does not declare
    /// (TObject's or a library ancestor's); the declared return type of the one non-generic
    /// function of the name, when it names the same type from both files; else ''.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.SignatureReturnType, DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain, DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType, DRagLint.Index.CallResolver.TCallResolver.ProfBegin, DRagLint.Index.CallResolver.TCallResolver.ProfEnd, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.CallResolver.TCallResolver.SymbolById, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.GetItem, System.SysUtils.SameText/2</para>
    /// <para>Returns: ''; ATypeText; Ret</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 36 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.SignatureReturnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ProfBegin"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ProfEnd"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function InlineInitMemberType(ATypeId: Int64; const ATypeText, AMember: string; AFileId: Int64): string;
    /// <summary>1.43 (RECV-UNDECIDABLE slice): the type of an initializer that ends in a call --
    /// `F(x)`, `A.B(x)`, a cast -- as the receiver ladder reads it at the declaration.</summary>
    /// <param name="ASite">FileId, EnclosingSymbolId, StartLine and StartCol are consulted.</param>
    /// <param name="AHead">The expression's first identifier.</param>
    /// <param name="ACall">The whole expression.</param>
    /// <returns>The type text, only when it names a type of this index that the local's file
    /// resolves to the same symbol; else ''. So a library return type declines, and so does
    /// the T of a generic method.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.DerefPointerAlias, DRagLint.Index.CallResolver.TCallResolver.LocalInScopeAt, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.CallResolver.TCallResolver.TypeReceiver/3, DRagLint.Index.CallResolver.TCallResolver.TypeReceiverThroughWith, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.TStringHelper.Substring/1, System.SysUtils.TStringHelper.TrimLeft/0</para>
    /// <para>Returns: ''; Txt.Text</para>
    /// <para>Reads: FWith</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DerefPointerAlias"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LocalInScopeAt"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeReceiver"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeReceiverThroughWith"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function InlineInitCallType(const ASite: TReference; const AHead, ACall: string): string;
    /// <summary>1.43 (recv2): whether any enclosing level from AScopeId outwards lists ALc as a
    /// generic parameter.</summary>
    /// <param name="AScopeId">The nearest level; 0 answers False.</param>
    /// <param name="ALc">The name, lowercase.</param>
    /// <returns>True when a routine or type on the way out declares it.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.CollectionElementOfText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.OwnIndexedElementText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.NamesGenericHere (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeTextSameAt (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.NamesGenericParam, DRagLint.Index.CallResolver.TCallResolver.SymbolById</para>
    /// <para>Returns: False</para>
    /// <seealso cref="DRagLint.Index.CallResolver.NamesGenericParam"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ScopeNamesGeneric(AScopeId: Int64; const ALc: string): Boolean;
    /// <summary>1.43 (recv2): whether AText, read from the declaration side, is a type reference
    /// that may stand as a local's type at the site side.</summary>
    /// <param name="AText">The type text.</param>
    /// <param name="ADeclFile">The file AText is written in.</param>
    /// <param name="ADeclScope">The level AText is written at.</param>
    /// <param name="ASiteFile">The local's file.</param>
    /// <param name="ASiteScope">The local's routine.</param>
    /// <returns>True when AText is [Unit.]Name[&lt;args&gt;] and every name in it is no generic
    /// parameter on either side, resolves to the same symbol from both files, and is not
    /// ambiguous. A name outside this index passes on its text alone.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.CollectionElementOfText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType.ProjectResultTypes (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InitMemberResultText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ValueElementTypeText (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.IsPlainTypeRef, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.CallResolver.TCallResolver.ScopeNamesGeneric, System.Generics.Collections.TDictionary.ContainsKey, System.SysUtils.LowerCase/1, System.SysUtils.TStringHelper.LastDelimiter/1, System.SysUtils.TStringHelper.Split/2, System.SysUtils.TStringHelper.Substring/1</para>
    /// <para>Returns: IsPlainTypeRef(AText)</para>
    /// <para>Reads: FNameToCands</para>
    /// <seealso cref="DRagLint.Index.CallResolver.IsPlainTypeRef"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ScopeNamesGeneric"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TypeTextSameAt(const AText: string; ADeclFile, ADeclScope, ASiteFile, ASiteScope: Int64): Boolean;
    /// <summary>1.43 (recv2): the declared type text of the identifier AName as a value at ASite.</summary>
    /// <param name="ASite">FileId, EnclosingSymbolId, StartLine and StartCol are consulted.</param>
    /// <param name="AName">A bare identifier.</param>
    /// <param name="AIterating">True for a for-in collection: a property of the class is taken.
    /// False for a subscript, where an indexed property's type is not the array's.</param>
    /// <param name="ADecl">Receives the declaration when the text is not ''.</param>
    /// <returns>The text; '' when the name is a with member, a local that does not cover the site,
    /// a local const, a member that is no value, or a unit var the scope does not prove: a
    /// routine or type of the name anywhere, more than one visible value of the name, a library
    /// ancestor on the enclosing class that could declare it, or an enclosing outer class.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType.ParenlessElementText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InitMemberResultText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.TypeHead (DRagLint.Index.CallResolver.pas) (+1 more)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.CallResolver.TCallResolver.CandInScope, DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit, DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.LocalDeclNamesOf, DRagLint.Index.CallResolver.TCallResolver.LocalInScopeAt, DRagLint.Index.CallResolver.TCallResolver.LocalTypeText, DRagLint.Index.CallResolver.TCallResolver.NearestClassMember, DRagLint.Index.CallResolver.TCallResolver.SymbolById (+10 more)</para>
    /// <para>Returns: ''; if (ADecl.Kind = skField) or (AIterating and (ADecl.Kind = skProperty)) then Trim(ADecl.Signature) else ''; Trim(ADecl.Signature)</para>
    /// <para>Complexity: 23 (cyclomatic, outer body), 46 lines (full implementation)</para>
    /// <para>Reads: FWith, FNameToRoutines, FNameToCands, FNameToUnitValues</para>
    /// <para>Mutates: ADecl (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.CandInScope"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LocalDeclNamesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ValueDeclaredText(const ASite: TReference; const AName: string; AIterating: Boolean; out ADecl: TSymbol): string;
    /// <summary>1.43 (recv2): the element type of the array value AName at ASite.</summary>
    /// <param name="ASite">FileId, EnclosingSymbolId, StartLine and StartCol are consulted.</param>
    /// <param name="AName">A bare identifier.</param>
    /// <param name="AIterating">See ValueDeclaredText.</param>
    /// <returns>See CollectionElementOfText; '' when AName is not such a value. For a subscript (not
    /// AIterating) of a library TDictionary / TObjectDictionary / IDictionary, the VALUE type
    /// (LibraryIndexedElementText; 1.52 BK-TAILS-ENG); of a project type that declares a default indexed
    /// property, that property's type with generic arguments put in (OwnIndexedElementText; 1.52 TAILS-ENG2).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.CollectionElementOfText, DRagLint.Index.CallResolver.TCallResolver.LibraryIndexedElementText, DRagLint.Index.CallResolver.TCallResolver.OwnIndexedElementText, DRagLint.Index.CallResolver.TCallResolver.TypeTextSameAt, DRagLint.Index.CallResolver.TCallResolver.ValueDeclaredText</para>
    /// <para>Returns: ValueDeclaredText(ASite, AName, AIterating, Decl); CollectionElementOfText(Declared, Decl.FileId, Decl.ParentId, ASite.FileId, ASite.EnclosingSymbolId); Element</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 24 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.CollectionElementOfText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LibraryIndexedElementText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.OwnIndexedElementText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeTextSameAt"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ValueDeclaredText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ValueElementTypeText(const ASite: TReference; const AName: string; AIterating: Boolean): string;
    /// <summary>1.67 COPYBIND-167: True when the project declares a type named ALc ITSELF -- a type
    /// candidate (FNameToCands) in a file that is not a COND-SEL project copy.</summary>
    /// <param name="ALc">The lower-cased simple type name.</param>
    /// <returns>False when no candidate carries the name, or when every one lives in a project copy.</returns>
    /// <remarks>
    /// The library collection recognizers (LibraryListElementText, LibraryIndexedElementText)
    /// decline a name the project declares, so a project's own TList is never read as the library's.
    /// A project copy of the library unit (System.Generics.Collections, Spring.Collections, or
    /// System.Classes with its non-generic TList) IS the library's declaration: before this, a copy made
    /// every `List[i].Member` through TList / TDictionary decline (YADF: 241 refs bound -> unbound).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.CollectionElementOfText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LibraryIndexedElementText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LibraryIndexedElementText.DictionaryValue (DRagLint.Index.CallResolver.pas) (+2 more)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator</para>
    /// <para>Returns: False</para>
    /// <para>Reads: FNameToCands, FCopyFiles</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ProjectDeclaresTypeName(const ALc: string): Boolean;
    /// <summary>1.67 COPYBIND-167: drops from AMatches[AFrom..] every routine declared in a COND-SEL
    /// project copy, when at least one candidate there is declared OUTSIDE the copies.</summary>
    /// <param name="AMatches">The routine candidates of one bare name; edited in place.</param>
    /// <param name="AFrom">The first entry the calling rung added; earlier entries are left alone.</param>
    /// <remarks>
    /// Before 1.67 a library routine was never a candidate (the library answers only through
    /// the oracle), so a project routine named like an RTL one (BASICSF.BoolToStr beside
    /// System.SysUtils.BoolToStr) was the one answer; a copy keeps that answer instead of making the
    /// call ambiguous (M2022: 14 refs bound -> unbound). A routine only a copy declares stays: that is
    /// the binding the copy adds. A no-op without project copies.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LookupUnitLevelRoutine (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TList.Delete, System.Generics.Collections.TList.GetItem</para>
    /// <para>Reads: FCopyFiles</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TList.Delete"/>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure DropCopiesBesideOwn(AMatches: TList<TSymbol>; AFrom: Integer);
    /// <summary>1.67 COPYBIND-167: True when ACand is declared in a COND-SEL project copy and its
    /// genericity contradicts the site's -- a generic text (`TArray&lt;X&gt;`) never names a non-generic
    /// type, a bare one never a generic type.</summary>
    /// <param name="ACand">A type candidate of the site's name (FNameToCands).</param>
    /// <param name="ASiteGeneric">1 the site's text is generic, 0 bare, -1 unknown (never a mismatch).</param>
    /// <returns>True for a copy candidate the site cannot name.</returns>
    /// <remarks>
    /// Before 1.67 a library type was never a candidate, so such a text stayed typed by text
    /// only. A copy of System.Generics.Collections adds its static class TArray, a copy of System.Classes
    /// the non-generic TList: without this every `TArray&lt;X&gt;` bound to the static class (YADF: 1,186
    /// ref types) and `TList&lt;X&gt;.Create` to System.Classes.TList. Non-copy candidates keep the
    /// existing rules.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LookupTypeName (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.SymbolById, System.Generics.Collections.TDictionary.ContainsKey, System.SysUtils.Trim</para>
    /// <para>Returns: (Trim(SymbolById(ACand.Id).GenericParams) &lt;&gt; '') &lt;&gt; (ASiteGeneric = 1)</para>
    /// <para>Reads: FCopyFiles</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CopyArityMismatch(const ACand: TSymbol; ASiteGeneric: Integer): Boolean;
    /// <summary>1.67 COPYBIND-167: the first method named AName on ATypeId's chain when EVERY such method
    /// declares one and the same return type, else 0.</summary>
    /// <param name="ATypeId">The owner type (a COND-SEL copy type at the one caller).</param>
    /// <param name="AName">The method name.</param>
    /// <returns>A method id whose return type stands for the whole overload set, or 0.</returns>
    /// <remarks>
    /// TypeOfCallChain asks it only for a copy type: before 1.67 the library oracle stepped such
    /// a chain by name, whatever overload was meant (TStringBuilder.Append(..).Append).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.TypeOfCallChain.ChainStep (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.SignatureReturnType, DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain, DRagLint.Index.LibraryOracle.NormalizeTypeLeaf, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.GetItem, System.SysUtils.LowerCase/1</para>
    /// <para>Returns: 0; Matches[0].Id</para>
    /// <seealso cref="DRagLint.Index.CallResolver.SignatureReturnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.NormalizeTypeLeaf"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SharedResultOverload(ATypeId: Int64; const AName: string): Int64;
    /// <summary>1.67 COPYBIND-167: the `indexed default` property on ATypeId's chain (the type, then its
    /// resolved ancestors, nearest first), or 0.</summary>
    /// <param name="ATypeId">A class / record / interface id.</param>
    /// <returns>The property id, or 0.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveIndexAccess (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: ChildrenOf, DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.CallResolver.TCallResolver.DefaultIndexedProperty.OwnDefault, SameText</para>
    /// <para>Returns: OwnDefault(ATypeId); OwnDefault(A.SymbolId)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DefaultIndexedProperty.OwnDefault"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DefaultIndexedProperty(ATypeId: Int64): Int64;
    /// <summary>1.43 (recv2): T of a library list written `TList&lt;T&gt;`, read by its name.</summary>
    /// <param name="AText">The type text, generic arguments included.</param>
    /// <param name="AFileId">The file AText is written in.</param>
    /// <returns>The one type argument of TList or TObjectList in a unit using
    /// System.Generics.Collections, or of IList or IReadOnlyList in a unit using Spring.Collections,
    /// when the project declares no type of the name itself (ProjectDeclaresTypeName: a COND-SEL
    /// project copy does not count); else ''. These four enumerate and subscript to T.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.CollectionElementOfText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LibraryIndexedElementText (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits, DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresTypeName, System.SysUtils.LowerCase/1, System.SysUtils.Trim, System.SysUtils.TStringHelper.EndsWith/1, System.SysUtils.TStringHelper.IndexOf/1, System.SysUtils.TStringHelper.Substring/2</para>
    /// <para>Returns: ''; Trim(Arg)</para>
    /// <para>Complexity: 16 (cyclomatic, outer body), 21 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresTypeName"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="System.SysUtils.TStringHelper.EndsWith"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LibraryListElementText(const AText: string; AFileId: Int64): string;
    /// <summary>E-RENAME-ELEMENT-TYPE: the type text a subscript on a library collection yields: the
    /// element of a list (LibraryListElementText), the value of TDictionary, TObjectDictionary or
    /// Spring's IDictionary, all of which have a default indexed property; 1.69 E-RENAME-RESIDUE: else any
    /// other library generic whose default indexed property (its own or a library ancestor's) is typed by
    /// one of its generic parameters -- the matching argument (TLibraryOracle.GenericMemberText).</summary>
    /// <param name="AText">The collection's type text, as declared.</param>
    /// <param name="AFileId">The unit that wrote AText: its uses clause must name the collection's unit.</param>
    /// <returns>The element text as written, or '' when AText is no such collection or the project
    /// declares a type of that name itself (ProjectDeclaresTypeName: a project copy does not count).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.OwnTypeIndexedElement (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.ApplySelector (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.DefaultElement (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ValueElementTypeText (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits, DRagLint.Index.CallResolver.TCallResolver.LibraryIndexedElementText.DictionaryValue, DRagLint.Index.CallResolver.TCallResolver.LibraryListElementText, DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresTypeName, DRagLint.Index.LibraryOracle.TLibraryOracle.GenericMemberText, System.SysUtils.LowerCase/1, System.SysUtils.Trim, System.SysUtils.TStringHelper.IndexOf/1, System.SysUtils.TStringHelper.Substring/2</para>
    /// <para>Returns: LibraryListElementText(AText, AFileId); DictionaryValue; FOracle.GenericMemberText(AText, '', FileUsesUnits(AFileId), False, nil, nil, Indexed)</para>
    /// <para>Reads: FExtraStores, FOracle</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LibraryIndexedElementText.DictionaryValue"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LibraryListElementText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresTypeName"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.GenericMemberText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LibraryIndexedElementText(const AText: string; AFileId: Int64): string;
    /// <summary>1.52 TAILS-ENG2: the type `X[K]` yields when X's type AText is a project class / record /
    /// interface that itself declares an `indexed default` property.</summary>
    /// <param name="AText">The declared type text: `TName` or `TName&lt;Arg, ...&gt;`.</param>
    /// <param name="ADeclFile">The file AText is written in (its names resolve there).</param>
    /// <param name="ADeclScope">The scope AText is written in.</param>
    /// <param name="AFile">Out: the file the returned text is written in.</param>
    /// <param name="AScope">Out: the scope the returned text is written in.</param>
    /// <returns>The property's type text; for a generic class whose property type is exactly one of its type
    /// parameters, the matching type ARGUMENT of AText (then AFile / AScope are ADeclFile / ADeclScope).
    /// '' when the type does not resolve to one project type, the generic arity differs, the property type
    /// names a type parameter in any other shape (`TList&lt;V&gt;`), or neither the type nor its class
    /// ancestors declare a default indexed property (1.52.3 EXT-RES-TAILS: OwnTypeIndexedElement walks
    /// the ancestors).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.ApplySelector (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ValueElementTypeText (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.IsPlainTypeRef, DRagLint.Index.CallResolver.SplitTypeArgList, DRagLint.Index.CallResolver.TCallResolver.OwnTypeIndexedElement, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.CallResolver.TCallResolver.ScopeNamesGeneric, DRagLint.Index.CallResolver.TCallResolver.SymbolById, System.SysUtils.LowerCase/1, System.SysUtils.Trim, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.EndsWith/1, System.SysUtils.TStringHelper.IndexOf/1, System.SysUtils.TStringHelper.Substring/2</para>
    /// <para>Returns: ''; OwnTypeIndexedElement(SymbolById(ResolveTypeNameToSymbol(Head, ADeclFile, Open &gt; 0)), Args, ADeclFile, ADeclScope, AFile, AScope)</para>
    /// <para>Mutates: AFile (out), AScope (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.IsPlainTypeRef"/>
    /// <seealso cref="DRagLint.Index.CallResolver.SplitTypeArgList"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.OwnTypeIndexedElement"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ScopeNamesGeneric"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function OwnIndexedElementText(const AText: string; ADeclFile, ADeclScope: Int64; out AFile, AScope: Int64): string;
    /// <summary>1.52.3 EXT-RES-TAILS: the type `X[K]` yields for X of the project type AOwner instantiated
    /// with AArgs -- from AOwner's own `indexed default` property or, when it declares none, from the
    /// first one up its class-parent chain (a project base, generic or not, or a library TList /
    /// TObjectList / TDictionary / Spring list or dictionary ancestor), the arguments carried up each
    /// heritage edge.</summary>
    /// <param name="AOwner">The project type X is declared as.</param>
    /// <param name="AArgs">AOwner's type arguments as written at the declaration of X (nil when not generic).</param>
    /// <param name="AArgFile">The file AArgs are written in.</param>
    /// <param name="AArgScope">The scope AArgs are written in.</param>
    /// <param name="AFile">Out: the file the returned text is written in.</param>
    /// <param name="AScope">Out: the scope the returned text is written in.</param>
    /// <returns>The element type text; '' when no type on the chain declares a default indexed property,
    /// an arity differs, a heritage edge mixes passed-through parameters with written types
    /// (`class(TBase&lt;T, TFoo&gt;)`), an edge argument wraps a parameter (`TList&lt;T&gt;`), or the chain is longer
    /// than MAX_ANCESTOR_HOPS.</returns>
    /// <remarks>
    /// Only the FIRST heritage entry (the class parent) is climbed; interfaces are not searched
    /// for a default property.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.OwnIndexedElementText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.DefaultElement (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, Default, DRagLint.Index.CallResolver.HeritageArgsUp, DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.CallResolver.TCallResolver.ChildrenOf, DRagLint.Index.CallResolver.TCallResolver.LibraryIndexedElementText, DRagLint.Index.CallResolver.TCallResolver.SymbolById, DRagLint.Index.CallResolver.TypeTextNamesParam, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext (+9 more)</para>
    /// <para>Returns: ''; Args[I]; PropType; Element</para>
    /// <para>Complexity: 22 (cyclomatic, outer body), 80 lines (full implementation)</para>
    /// <para>Mutates: AFile (out), AScope (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.HeritageArgsUp"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ChildrenOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LibraryIndexedElementText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function OwnTypeIndexedElement(const AOwner: TSymbol; const AArgs: TArray<string>; AArgFile, AArgScope: Int64;
      out AFile, AScope: Int64): string;
    /// <summary>1.69 E-RENAME-RESIDUE round 2: the LIBRARY generic instance a project type derives from
    /// (`TFooList = class(TList&lt;TItem&gt;)` -> `TList&lt;TItem&gt;`), climbing project parents (first heritage
    /// entry) and passing their arguments up as OwnTypeIndexedElement does.</summary>
    /// <param name="AOwner">A project type id; a generic one (its own parameters unknown here) declines.</param>
    /// <param name="AFile">The unit that wrote the instance's arguments.</param>
    /// <param name="AScope">The scope that wrote them.</param>
    /// <returns>`Name&lt;Args&gt;`, or '' when the first library parent takes no arguments, is unit-qualified,
    /// an edge mixes passed and written arguments, or the chain is longer than 8 hops.</returns>
    function LibraryAncestorInstance(AOwner: Int64; out AFile, AScope: Int64): string;
    /// <summary>1.69 E-RENAME-RESIDUE round 2: the type a call / generic-method segment yields after a typed
    /// owner -- `Peek(1)`, `Get`, `Find&lt;TItem&gt;`, `Make(It)` -- through SelectGenericResult: the owner's
    /// own generic arguments, explicit or inferred method arguments, overloads picked by arity and argument
    /// kind.</summary>
    /// <param name="ACallRef">The site (argument types are read there).</param>
    /// <param name="AOwnerType">The owner's project type id, or 0.</param>
    /// <param name="AOwnerText">The owner's text when it is a library type (`TLibBox` + Args `&lt;TItem&gt;`).</param>
    /// <param name="ASeg">The segment: Name, optional `&lt;..&gt;`, optional ONE `(..)` group.</param>
    /// <param name="AText">The substituted result text.</param>
    /// <returns>The result's project type id; 0 when it is not a project type or the step declines (a project
    /// method whose result is not a bare method parameter, the text means another type at the site than where
    /// its arguments were written, any SelectGenericResult decline).</returns>
    function GenericCallStep(const ACallRef: TReference; AOwnerType: Int64; const AOwnerText: TRcvTypeText;
      const ASeg: string; out AText: string): Int64;
    /// <summary>1.43 (recv2): the element type of a collection type written AText.</summary>
    /// <param name="AText">The type text.</param>
    /// <param name="ADeclFile">The file AText is written in.</param>
    /// <param name="ADeclScope">The level AText is written at.</param>
    /// <param name="ASiteFile">The file of the local that takes the element type.</param>
    /// <param name="ASiteScope">That local's routine.</param>
    /// <returns>T for `array of T`, `array[..] of T`, `TArray&lt;T&gt;`, a library list
    /// (LibraryListElementText) and a non-generic alias of those, when TypeTextSameAt proves T;
    /// else ''. Any other generic class declines: nothing here substitutes its parameter.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType.ParenlessElementText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType.ProjectResultTypes (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ValueElementTypeText (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.CallResolver.ArrayElementTypeText, DRagLint.Index.CallResolver.IsPlainTypeRef, DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits, DRagLint.Index.CallResolver.TCallResolver.LibraryListElementText, DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresTypeName, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.CallResolver.TCallResolver.ScopeNamesGeneric, DRagLint.Index.CallResolver.TCallResolver.SymbolById, DRagLint.Index.CallResolver.TCallResolver.TypeTextSameAt, DRagLint.Index.LibraryOracle.TLibraryOracle.GenericMemberText, Pos, System.SysUtils.LowerCase/1, System.SysUtils.Trim, System.SysUtils.TStringHelper.Contains/1</para>
    /// <para>Returns: ''; Element</para>
    /// <para>Complexity: 16 (cyclomatic, outer body), 35 lines (full implementation)</para>
    /// <para>Reads: FExtraStores, FOracle</para>
    /// <seealso cref="DRagLint.Index.CallResolver.ArrayElementTypeText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.IsPlainTypeRef"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LibraryListElementText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresTypeName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CollectionElementOfText(const AText: string; ADeclFile, ADeclScope, ASiteFile, ASiteScope: Int64): string;
    /// <summary>1.43 (recv2): the declared type of member AName of a type of this index.</summary>
    /// <param name="AOwnerId">The type's symbol id.</param>
    /// <param name="AName">The member's name.</param>
    /// <param name="AFile">Receives the file the text is written in.</param>
    /// <param name="AScope">Receives the level the text is written at.</param>
    /// <returns>The return type of the ONE method of the name on the chain, or the type of a field
    /// or property; '' for an overload set, an override pair or anything else.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.InitBareResultText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InitMemberResultText (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.SignatureReturnType, DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain, DRagLint.Index.CallResolver.TCallResolver.NearestClassMember, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetItem, System.SysUtils.Trim</para>
    /// <para>Returns: ''; SignatureReturnType(Matches[0].Signature); Trim(Member.Signature)</para>
    /// <para>Mutates: AFile (out), AScope (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.SignatureReturnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.NearestClassMember"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MemberResultText(AOwnerId: Int64; const AName: string; out AFile, AScope: Int64): string;
    /// <summary>1.43 (recv2): the declared type of a parsed `F(x)`, `A.B(x)` or `A.Field`.</summary>
    /// <param name="ASite">FileId, EnclosingSymbolId, StartLine and StartCol are consulted.</param>
    /// <param name="AHead">The expression's first identifier.</param>
    /// <param name="AChain">Everything before the member, as written; '' for a bare F(x).</param>
    /// <param name="AMember">The last identifier; '' for a bare F(x).</param>
    /// <param name="AFile">Receives the file the text is written in.</param>
    /// <param name="AScope">Receives the level the text is written at.</param>
    /// <returns>The text; '' for a with member, a head that is a value called, a chain of more than
    /// one receiver, a receiver of a generic type, a bare name a library ancestor could declare, or
    /// a bare name more than one visible routine or any type or unit value carries.</returns>
    /// <remarks>
    /// Reads the declaration directly, not through the receiver ladder: the ladder cuts a
    /// result type at `&lt;`, and it falls back to a chain's last segment as a type name.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.InitBareResultText, DRagLint.Index.CallResolver.TCallResolver.InitMemberResultText, DRagLint.Index.CallResolver.TCallResolver.TypeReceiverThroughWith, System.SysUtils.SameText/2</para>
    /// <para>Returns: ''; InitBareResultText(ASite, AHead, AFile, AScope); InitMemberResultText(ASite, AHead, AMember, AFile, AScope)</para>
    /// <para>Reads: FWith</para>
    /// <para>Mutates: AFile (out), AScope (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.InitBareResultText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.InitMemberResultText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeReceiverThroughWith"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function InitResultText(const ASite: TReference; const AHead, AChain, AMember: string; out AFile, AScope: Int64): string;
    /// <summary>1.43 (recv2): InitResultText for `A.B`, one receiver of a declared non-generic type.</summary>
    /// <param name="ASite">FileId, EnclosingSymbolId, StartLine and StartCol are consulted.</param>
    /// <param name="AHead">The receiver.</param>
    /// <param name="AMember">The member.</param>
    /// <param name="AFile">Receives the file the text is written in.</param>
    /// <param name="AScope">Receives the level the text is written at.</param>
    /// <returns>The text; '' when the receiver's type is not proved at ASite.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.InitResultText (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.DerefPointerAlias, DRagLint.Index.CallResolver.TCallResolver.MemberResultText, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.CallResolver.TCallResolver.SymbolById, DRagLint.Index.CallResolver.TCallResolver.TypeTextSameAt, DRagLint.Index.CallResolver.TCallResolver.ValueDeclaredText, System.SysUtils.TStringHelper.Contains/1</para>
    /// <para>Returns: ''; MemberResultText(OwnerId, AMember, AFile, AScope)</para>
    /// <para>Mutates: AFile (out), AScope (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DerefPointerAlias"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.MemberResultText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeTextSameAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function InitMemberResultText(const ASite: TReference; const AHead, AMember: string; out AFile, AScope: Int64): string;
    /// <summary>1.43 (recv2): InitResultText for a bare `F(x)`.</summary>
    /// <param name="ASite">FileId, EnclosingSymbolId, StartLine and StartCol are consulted.</param>
    /// <param name="AHead">The routine's name.</param>
    /// <param name="AFile">Receives the file the text is written in.</param>
    /// <param name="AScope">Receives the level the text is written at.</param>
    /// <returns>The text; '' unless the enclosing class chain or exactly one visible unit routine
    /// answers, and nothing nearer or of another kind carries the name.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType.ParenlessElementText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InitResultText (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.SignatureReturnType, DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.CallResolver.TCallResolver.CandInScope, DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit, DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.MemberResultText, DRagLint.Index.CallResolver.TCallResolver.NearestClassMember, DRagLint.Index.CallResolver.TCallResolver.RoutineDeclaresName, DRagLint.Index.CallResolver.TCallResolver.SymbolById (+7 more)</para>
    /// <para>Returns: ''; SignatureReturnType(Hit.Signature)</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 36 lines (full implementation)</para>
    /// <para>Reads: FNameToCands, FNameToUnitValues, FNameToRoutines</para>
    /// <para>Mutates: AFile (out), AScope (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.SignatureReturnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.CandInScope"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function InitBareResultText(const ASite: TReference; const AHead: string; out AFile, AScope: Int64): string;
    /// <summary>1.51.1 (B02 / B04 / B06): the first library ancestor name of the class enclosing
    /// AEnclosingSymbolId (TObject for a complete class chain); '' outside a class. The scope
    /// type the library oracle is asked with, as BindExternally computes it.</summary>
    /// <param name="AEnclosingSymbolId">Symbol id of the routine or member the reference sits in.</param>
    /// <returns>The library ancestor name, or '' when the site is not inside a class.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LibraryFunctionResultText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryRead (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.FirstUnresolvedAncestorName, DRagLint.Index.CallResolver.TCallResolver.SymbolById</para>
    /// <para>Returns: ''; FirstUnresolvedAncestorName(ClassId); IMPLICIT_ROOT_CLASS</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FirstUnresolvedAncestorName"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LibraryScopeType(AEnclosingSymbolId: Int64): string;
    /// <summary>1.51.1 (B02 / B04 / B06): True when THIS index declares the bare name AName where
    /// ASite can see it by name -- a type, an enum value, a unit-level value or routine anywhere in the index, a
    /// local / nested routine of an enclosing routine, or a member on the enclosing class chain.
    /// Such a name is the project's and is never answered from a library.</summary>
    /// <param name="ASite">The reference whose scope decides visibility.</param>
    /// <param name="AName">The bare identifier as written at the site.</param>
    /// <returns>True when the project declares AName visibly from ASite.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LibraryFunctionResultText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.RefStaticType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryRead (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.RoutineDeclaresName, System.Generics.Collections.TDictionary.ContainsKey, System.SysUtils.LowerCase/1</para>
    /// <para>Returns: FNameToCands.ContainsKey(Lc) or FNameToUnitValues.ContainsKey(Lc) or FNameToRoutines.ContainsKey(Lc); RoutineDeclaresName(ASite, AName)</para>
    /// <para>Reads: FNameToCands, FNameToUnitValues, FNameToRoutines, FNameToEnumValues</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.RoutineDeclaresName"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ProjectDeclaresBare(const ASite: TReference; const AName: string): Boolean;
    /// <summary>1.67 TYU1B: ProjectDeclaresBare for the library TYPE-use stream: True when a
    /// declaration of this index keeps ASite's type name from a library target.</summary>
    /// <param name="ASite">A `type_use` ref; NameText, FileId and EnclosingSymbolId set.</param>
    /// <returns>True when a type, an UNSCOPED enum value, a unit-level value or routine of the
    /// project spells the name, or the enclosing routine / class chain declares it.</returns>
    /// <remarks>
    /// Two kinds of declaration do not count, unlike ProjectDeclaresBare: a value of a
    /// SCOPEDENUMS enum (reachable only as Enum.Value, UnitScopeWriteTarget's E14 rule), and a
    /// declaration in a project COPY of a library unit (FCopyFiles) unless the site is in that
    /// unit -- a copy is library code, which TLibraryOracle.BindTypeName judges by visibility
    /// through the copy overlay. Storage's LIBTYPE universe leaves out the same two kinds.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryTypeUse (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DeclInRefUnit, DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresTypeAtSite.AnyCounts, DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresTypeAtSite.Counts, DRagLint.Index.CallResolver.TCallResolver.RoutineDeclaresName, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.LowerCase/1</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 28 lines (full implementation)</para>
    /// <para>Reads: FNameToCands, FNameToUnitValues, FNameToRoutines, FNameToEnumValues</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresTypeAtSite.AnyCounts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresTypeAtSite.Counts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.RoutineDeclaresName"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ProjectDeclaresTypeAtSite(const ASite: TReference): Boolean;
    /// <summary>1.51.1 B06: the result type name of the LIBRARY unit-level function the bare name
    /// AName stands for at ASite (`HiLibReg` in `HiLibReg.OpenKey`, `HiLibReg().OpenKey`,
    /// `var R := HiLibReg`).</summary>
    /// <param name="ASite">The reading site: file, enclosing symbol, line and column.</param>
    /// <param name="AName">One identifier, as written.</param>
    /// <returns>The leaf type name; '' with no library store, when the project declares the name
    /// (ProjectDeclaresBare), a `with` target may supply it, the library does not answer with
    /// exactly one function (TLibraryOracle.RoutineResultText), or the result type is generic.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.TypeCallHead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.FileOwnUses, DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits, DRagLint.Index.CallResolver.TCallResolver.LibraryScopeType, DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresBare, DRagLint.Index.CallResolver.TCallResolver.TypeReceiverThroughWith, DRagLint.Index.LibraryOracle.NormalizeTypeLeaf, DRagLint.Index.LibraryOracle.TLibraryOracle.RoutineResultText, System.SysUtils.IsValidIdent, System.SysUtils.TStringHelper.Contains/1</para>
    /// <para>Returns: ''; NormalizeTypeLeaf(Text)</para>
    /// <para>Reads: FExtraStores, FWith, FOracle</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileOwnUses"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LibraryScopeType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresBare"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeReceiverThroughWith"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LibraryFunctionResultText(const ASite: TReference; const AName: string): string;
    /// <summary>1.70 L-OPAQUE-a2: the type text of `AHead.AMember` / `AHead.AMember(..)` where AHead is a value
    /// declared with a LIBRARY or built-in type (`pText.Trim`, `pMaker.Build`).</summary>
    /// <param name="ASite">FileId, EnclosingSymbolId, StartLine and StartCol are consulted.</param>
    /// <param name="AHead">The value's bare name.</param>
    /// <param name="AChain">Everything before the member, as written: only a one-name chain (AHead) is read.</param>
    /// <param name="AMember">The member read or called; empty answers empty.</param>
    /// <param name="AElement">True for the element a for-in over the result yields.</param>
    /// <returns>TLibraryOracle.MemberResultText's answer; empty when AHead is a with member or no such value, its
    /// type is generic, a project type or not the same type at the site, or a project helper in scope declares
    /// AMember.</returns>
    function LibraryMemberResultText(const ASite: TReference; const AHead, AChain, AMember: string; AElement: Boolean): string;
    /// <summary>1.43 (recv2): whether a routine enclosing ASite declares AName itself.</summary>
    /// <param name="ASite">FileId, EnclosingSymbolId, StartLine and StartCol are consulted.</param>
    /// <param name="AName">The identifier.</param>
    /// <returns>True for a local, parameter, local const or type, or nested routine of the name.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.InitBareResultText (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind, DRagLint.Index.CallResolver.TCallResolver.LocalDeclNamesOf, DRagLint.Index.CallResolver.TCallResolver.LocalInScopeAt, DRagLint.Index.CallResolver.TCallResolver.SymbolById, LowerCase</para>
    /// <para>Returns: LocalDeclNamesOf(Scope.Id, ASite.FileId).Contains('|' + LowerCase(AName) + '|')</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LocalDeclNamesOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LocalInScopeAt"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RoutineDeclaresName(const ASite: TReference; const AName: string): Boolean;
    /// <summary>Review 2026-10-23 (N-07, W5-res2): whether ARef sits inside an
    /// anonymous method's body within its enclosing routine, and the declared
    /// return type of the innermost one.</summary>
    /// <param name="ARef">FileId, StartLine, StartCol and EnclosingSymbolId are
    /// consulted.</param>
    /// <param name="AReturnType">The innermost open anonymous method's return
    /// type text, lowercased with blanks removed (`tlist<tjob>`); '' for an
    /// anonymous procedure, outside one, or when it cannot be read.</param>
    /// <returns>True inside an anonymous `function` / `procedure` body (or its
    /// header), and when the routine's text cannot be read; False otherwise.</returns>
    /// <remarks>
    /// An anonymous method is a `function` / `procedure` keyword right
    /// after `:=`, `(`, `,` or `[`; its body runs from its `begin` to the
    /// matching `end`.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResultTypeAt (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.AnonReturnType, DRagLint.Index.CallResolver.BlockDelta, DRagLint.Index.CallResolver.CodeTokens, DRagLint.Index.CallResolver.TCallResolver.LinesOf, DRagLint.Index.CallResolver.TCallResolver.SymbolById, Pos</para>
    /// <para>Returns: (Length(Opened) &gt; 0) or (Length(Headers) &gt; 0)</para>
    /// <para>Complexity: 15 (cyclomatic, outer body), 48 lines (full implementation)</para>
    /// <para>Mutates: AReturnType (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.AnonReturnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.BlockDelta"/>
    /// <seealso cref="DRagLint.Index.CallResolver.CodeTokens"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LinesOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function InsideAnonymousMethod(const ARef: TReference; out AReturnType: string): Boolean;
    /// <summary>Review 2026-10-23 (W5-res2): the type of the implicit `Result`
    /// at ARef -- the enclosing routine's declared return type, unless ARef sits
    /// in an anonymous method whose own return type is not textually the same
    /// (then that `Result` is the anonymous method's, of another type).</summary>
    /// <param name="ARef">FileId, StartLine, StartCol and EnclosingSymbolId are
    /// consulted.</param>
    /// <param name="ADeclined">True when ARef is inside an anonymous method
    /// whose return type cannot be shown equal to the routine's.</param>
    /// <returns>The return type text; '' when declined, for a procedure, or
    /// for a signature shape SignatureReturnType does not read.</returns>
    /// <remarks>
    /// Equality is on text after StripUnitQualifiers (case, blanks and
    /// unit qualification ignored): `uX.TFoo` equals `TFoo` and
    /// `System.Integer` equals `Integer`; a qualified OTHER type still
    /// declines.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AssignedTypeText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.TypeHead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.SignatureReturnType, DRagLint.Index.CallResolver.TCallResolver.InsideAnonymousMethod, DRagLint.Index.CallResolver.TCallResolver.StripUnitQualifiers, DRagLint.Index.CallResolver.TCallResolver.SymbolById</para>
    /// <para>Returns: SignatureReturnType(SymbolById(ARef.EnclosingSymbolId).Signature); ''</para>
    /// <para>Mutates: ADeclined (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.SignatureReturnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.InsideAnonymousMethod"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.StripUnitQualifiers"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResultTypeAt(const ARef: TReference; out ADeclined: Boolean): string;
    /// <summary>B-35 lane R (W5-res2 residue): ATypeText lowercased, blanks
    /// removed, and every dotted identifier chain stripped of its longest
    /// leading run of segments that names a unit.</summary>
    /// <param name="ATypeText">A type spelling, e.g. `uX.TList<System.Integer>`.</param>
    /// <returns>The normalised text, e.g. `tlist<integer>`.</returns>
    /// <remarks>
    /// A prefix is a unit when UnitNameToFileId finds exactly one unit
    /// of that name, or it is `System` (always in scope). A nested-type prefix
    /// (`TOuter.TInner`) names no unit and is kept, so two different nested
    /// types never compare equal.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResultTypeAt (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.CallResolver.TCallResolver.UnitNameToFileId, System.SysUtils.CharInSet/2, System.SysUtils.LowerCase/1, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0, System.SysUtils.TStringHelper.Split/1</para>
    /// <para>Returns: Out.ToString</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.UnitNameToFileId"/>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function StripUnitQualifiers(const ATypeText: string): string;

    /// <summary>The type symbols of AFileId and its root symbol (the one with no
    /// parent), read once per file and cached.</summary>
    /// <param name="AFileId">An indexed file.</param>
    /// <returns>An empty array when the file has no symbols.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveDeclaredMember (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ScopeSymbolAt (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Reads: FFileTypes, FStore</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FileTypesOf(AFileId: Int64): TArray<TSymbol>;
    /// <summary>The scope a ref sits in: its enclosing symbol, else the
    /// innermost type of its file whose lines span it, else the file's root.</summary>
    /// <param name="ARef">FileId, StartLine and EnclosingSymbolId are consulted.</param>
    /// <returns>Default(TSymbol) when the file has no symbols.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LookupTypeName (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryTypeUse.DeclaredInScope (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.TCallResolver.FileTypesOf, DRagLint.Index.CallResolver.TCallResolver.SymbolById</para>
    /// <para>Returns: Default(TSymbol); S; Root</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileTypesOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ScopeSymbolAt(const ARef: TReference): TSymbol;

    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.GetItem</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetEnumValueSymbols, DRagLint.Core.Interfaces.ISymbolStore.GetTypeCandidates, DRagLint.Core.Interfaces.ISymbolStore.GetUnitLevelRoutines, DRagLint.Core.Interfaces.ISymbolStore.GetUnitLevelValueDecls, DRagLint.Core.Interfaces.ISymbolStore.GetUnitScopeEdges, DRagLint.Index.CallResolver.TCallResolver.BuildIncludeScope, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.SysUtils.LowerCase/1</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 53 lines (full implementation)</para>
    /// <para>Reads: FStore, FNameToCands, FNameToRoutines, FNameToEnumValues, FNameToUnitValues, FFileScope</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetEnumValueSymbols"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetTypeCandidates"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetUnitLevelRoutines"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetUnitLevelValueDecls"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetUnitScopeEdges"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BuildMaps;
    /// <summary>152c RINC: makes the declarations of an include file members of its host
    /// unit's scope -- the host and every unit that uses it see an include the host brings
    /// into its interface (only the host sees an implementation one), and the include's
    /// routines / const / var join the unit-level candidate maps with the host's section.</summary>
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.GetItem</exception>
    /// <remarks>
    /// Called once, at the end of BuildMaps (the uses-scope edges must be loaded).
    /// Fills FIncHost; adds FFileScope edges host -> include and user-of-host -> include.
    /// No effect on an index without file_includes rows.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BuildMaps (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetIncludeHosts, DRagLint.Core.Interfaces.ISymbolStore.GetIncludeTopLevelSymbols, DRagLint.Index.CallResolver.TCallResolver.BuildIncludeScope.AddCand, DRagLint.Index.CallResolver.TCallResolver.BuildIncludeScope.AddEdge, DRagLint.Index.CallResolver.TCallResolver.BuildIncludeScope.HasHost, DRagLint.Index.CallResolver.TCallResolver.LoadIncVariantHosts, LowerCase, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.ContainsKey (+13 more)</para>
    /// <para>Complexity: 17 (cyclomatic, outer body), 76 lines (full implementation)</para>
    /// <para>Reads: FStore, FIncHost, FIncHosts, FFileScope, FSymHost, FRows, FNameToRoutines, FNameToUnitValues</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetIncludeHosts"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetIncludeTopLevelSymbols"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.BuildIncludeScope.AddCand"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.BuildIncludeScope.AddEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.BuildIncludeScope.HasHost"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BuildIncludeScope;
    procedure OrderCandidates;
    /// <summary>152c RINC: the unit file a declaration of AFileId belongs to -- the host of a
    /// code include, else AFileId itself.</summary>
    /// <param name="AFileId">files.id of the declaration.</param>
    /// <returns>The host's files.id for an include file, AFileId otherwise.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LookupUnitQualifiedRoutine (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LookupUnitQualifiedValue (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.UsesOrderPick (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Returns: AFileId; H.HostFileId</para>
    /// <para>Reads: FIncHost</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnitFileOfDecl(AFileId: Int64): Int64;
    /// <summary>152c RINC2: True when a declaration of ADeclFileId belongs to the unit of
    /// ARefFileId -- the same file, or a code include (either section) of that unit.</summary>
    /// <param name="ADeclFileId">files.id of the declaration.</param>
    /// <param name="ARefFileId">files.id of the referencing file.</param>
    /// <returns>True on the ref's own-unit rung (both sections visible).</returns>
    /// <remarks>
    /// A ref INSIDE an include sees the include's own declarations (same file) and,
    /// v151 INC (OQ18), its host unit's (RefUnitFile maps the ref side) -- for a multi-host
    /// include only during the per-host pass (FCurHost).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.AssignedTypeText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.BindProceduralSlot (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.CollapseIdenticalEnumCopies.Rank (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InitBareResultText (DRagLint.Index.CallResolver.pas) (+10 more)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.RefUnitFile, DRagLint.Index.CallResolver.TCallResolver.UnitFileOfDecl</para>
    /// <para>Returns: (ADeclFileId = ARefFileId) or (UnitFileOfDecl(ADeclFileId) = RefUnitFile(ARefFileId))</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.RefUnitFile"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.UnitFileOfDecl"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DeclInRefUnit(ADeclFileId, ARefFileId: Int64): Boolean;
    /// <summary>v151 INC (OQ18): the unit file whose scope a ref in ARefFileId resolves in --
    /// the host of a code include, else ARefFileId itself.</summary>
    /// <param name="ARefFileId">files.id of the referencing file.</param>
    /// <returns>The single host of an include; for an include with several hosts, the host of
    /// the current per-host pass (FCurHost) and outside one ARefFileId (no scope: unbound, as
    /// before); ARefFileId for every other file.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.CandInScope (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.GetItem</para>
    /// <para>Returns: ARefFileId; FCurHost.HostFileId; L[0].HostFileId</para>
    /// <para>Reads: FIncHosts, FCurHost</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RefUnitFile(ARefFileId: Int64): Int64;
    /// <summary>v151 INC: the type a method body written in an include belongs to -- the
    /// dotted qualifier of AQualifiedName (`THost` / `TOuter.TInner`) looked up from the host unit.</summary>
    /// <param name="AHostUnitId">symbols.id of the host unit.</param>
    /// <param name="AQualifiedName">The header name of the body, e.g. `THost.Run`.</param>
    /// <returns>The class / record symbol id; 0 when a segment is not a type of the host.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.SymbolById (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind, System.SysUtils.TStringHelper.Split/1</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Split"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IncludeMethodOwner(AHostUnitId: Int64; const AQualifiedName: string): Int64;
    /// <summary>v151 INC (OQ18): True when ARef sits in a code include that SEVERAL units include
    /// and no per-host pass is running -- the ref must be resolved once per host.</summary>
    /// <param name="ARef">FileId is consulted.</param>
    /// <returns>True outside a per-host pass for an include with two or more hosts, or for a ref
    /// of one define context of its include (1.52 EXTINC: resolved under that context's hosts only).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LookupTypeName (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveBareMemberRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveBareValueRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveEnumValueRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryRead (DRagLint.Index.CallResolver.pas) (+5 more)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Returns: (FCurHost.IncFileId = 0) and (FIncHosts.Count &gt; 0) and FIncHosts.TryGetValue(ARef.FileId, L)</para>
    /// <para>Reads: FCurHost, FIncHosts, FRefHosts</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MultiHostRef(const ARef: TReference): Boolean;
    /// <summary>1.52 EXTINC (B9i): the hosts ARef is resolved under -- those of its define context
    /// for a variant-tagged include ref, else every host of its include.</summary>
    /// <param name="ARef">An include ref (Id and FileId are consulted).</param>
    /// <returns>The host rows; owned by the resolver.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.GetItem</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AcrossHosts (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Returns: FIncHosts[ARef.FileId]</para>
    /// <para>Reads: FRefHosts, FIncHosts</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.GetItem"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HostsOfRef(const ARef: TReference): TList<TIncludeHostRow>;
    /// <summary>1.52 EXTINC: fills FRefHosts / FSymHost from the store's variant-tagged include rows.</summary>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.GetItem</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BuildIncludeScope (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetIncVariantRefHosts, DRagLint.Core.Interfaces.ISymbolStore.GetIncVariantSymbolHosts, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Clear, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator</para>
    /// <para>Reads: FRefHosts, FSymHost, FStore, FIncHosts</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetIncVariantRefHosts"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetIncVariantSymbolHosts"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure LoadIncVariantHosts;
    /// <summary>v151 INC (OQ18): resolves ARef once per host of its include and keeps the
    /// answer only when EVERY host gives the same one.</summary>
    /// <param name="ARef">A ref inside a multi-host code include.</param>
    /// <param name="AFn">The binder (re-entered with FCurHost set).</param>
    /// <param name="AReason">The common decline reason, or 'include-hosts-disagree'.</param>
    /// <returns>The symbol every host binds; 0 when one host declines or two hosts differ.</returns>
    /// <remarks>
    /// The refs table holds ONE target per ref (call_edges.ref_id is its key): a ref
    /// whose hosts disagree keeps refs.symbol_id unbound -- short, never wrong -- and, v1511 INC2
    /// (B10), EVERY host's own answer is noted (NoteHostBinding) for ref_host_bindings (the
    /// store keeps the rows of a ref that ends the pass unbound). Every host is asked; the
    /// counters of the binder count the ref once per host.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LookupTypeName (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveBareValueRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveEnumValueRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveWriteRef (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: AFn, Default, DRagLint.Index.CallResolver.TCallResolver.HostsOfRef, DRagLint.Index.CallResolver.TCallResolver.NoteHostBinding, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator</para>
    /// <para>Returns: 0; Id</para>
    /// <para>Writes: FCurHost</para>
    /// <para>Mutates: AReason (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.HostsOfRef"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.NoteHostBinding"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AcrossHosts(const ARef: TReference; AFn: TRefIdFn; out AReason: string): Int64;
    /// <summary>v1511 INC2 (B10): records what one host binds a multi-host include ref to.</summary>
    /// <param name="ARefId">refs.id; a ref without an id (0) is not recorded.</param>
    /// <param name="AHostFileId">files.id of the host of the current per-host pass.</param>
    /// <param name="ASymbolId">The symbol that host binds, 0 when it declined.</param>
    /// <remarks>
    /// Several streams may offer the same unbound ref: per (ref, host) the FIRST
    /// non-zero answer is kept, the order a single-host ref is bound in.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AcrossHosts (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Reads: FHostBindings</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure NoteHostBinding(ARefId, AHostFileId, ASymbolId: Int64);
    /// <summary>v151 INC (OQ18): AcrossHosts for an edge binder; hosts agree when the target and
    /// the receiver type are the same.</summary>
    /// <param name="ARef">A ref inside a multi-host code include.</param>
    /// <param name="AFn">The binder (re-entered with FCurHost set).</param>
    /// <param name="AReason">The common decline reason, or 'include-hosts-disagree'.</param>
    /// <returns>The common edge; on disagreement the edge of the first host with TargetSymbolId 0.</returns>
    /// <remarks>
    /// v1511 INC2 (B10): each host's target is noted for ref_host_bindings when its
    /// edge is certain (an ambiguous edge is no binding).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveBareMemberRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveParenlessRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveWriteEdge (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: AFn, Default, DRagLint.Index.CallResolver.TCallResolver.HostsOfRef, DRagLint.Index.CallResolver.TCallResolver.NoteHostBinding, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.SameText/2</para>
    /// <para>Returns: Default(TCallEdge); E</para>
    /// <para>Writes: FCurHost</para>
    /// <para>Mutates: AReason (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.HostsOfRef"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.NoteHostBinding"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AcrossHostsEdge(const ARef: TReference; AFn: TRefEdgeFn; out AReason: string): TCallEdge;
    /// <summary>v151 INC (OQ18): AcrossHostsEdge for ResolveOne (no reason out).</summary>
    /// <param name="ACallRef">A call ref inside a multi-host code include.</param>
    /// <returns>The common edge; on disagreement the edge of the first host with TargetSymbolId 0.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge</para>
    /// <para>Returns: AcrossHostsEdge(ACallRef, ResolveOneWithReason, Why)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AdoptCopyAnswer"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AcrossHostsCall(const ACallRef: TReference): TCallEdge;
    /// <summary>v151 INC (OQ18): ResolveOne in the shape of TRefEdgeFn (AReason is always empty).</summary>
    /// <param name="ARef">The call ref.</param>
    /// <param name="AReason">Always empty.</param>
    /// <returns>ResolveOne(ARef).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.ResolveOne</para>
    /// <para>Returns: ResolveOne(ARef)</para>
    /// <para>Mutates: AReason (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveOne"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveOneWithReason(const ARef: TReference; out AReason: string): TCallEdge;
    /// <summary>152c RINC: True when ASym is declared at the top level of a unit -- its parent
    /// is the unit symbol, or it is a parentless declaration of a code include (the host's).</summary>
    /// <param name="ASym">A full symbol row (SymbolById).</param>
    /// <returns>True for a unit-level declaration.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LookupTypeName (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.SymbolById, System.Generics.Collections.TDictionary.ContainsKey</para>
    /// <para>Returns: if ASym.ParentId &gt; 0 then SymbolById(ASym.ParentId).ParentId &lt;= 0</para>
    /// <para>Reads: FIncHost</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsUnitLevelDecl(const ASym: TSymbol): Boolean;
    /// <summary>True when a candidate declared in ACandFile is visible from
    /// ADeclFile (same file, or in ADeclFile's resolved uses scope).</summary>
    /// <param name="ADeclFile"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="ACandFile"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (ADeclFile = ACandFile);
    /// L.IndexOf(ACandFile) &gt;= 0.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.AssignedTypeText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.CollapseIdenticalEnumCopies.Rank (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InitBareResultText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LookupLibraryTypeHelper (DRagLint.Index.CallResolver.pas) (+12 more)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.RefUnitFile, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.IndexOf</para>
    /// <para>Reads: FFileScope</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.RefUnitFile"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.IndexOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CandInScope(ADeclFile, ACandFile: Int64): Boolean;
    /// <summary>Resolve a raw type text (a param/field/local Signature) to a
    /// defining class/interface/record symbol id, in scope of ADeclFileId. 0 when
    /// unresolvable OR ambiguous (FP-conservative, mirrors ResolveAncestry).
    /// E-RENAME-RESIDUE (1.47): two or more in scope are not ambiguous when Delphi's own
    /// rule decides -- the unit qualifier as written (`ResA.TPair`), else the unit's own
    /// interface-section top-level type, else the unit listed LAST in the uses clause, when
    /// every candidate is a top-level type of a distinct unit of ONE uses section (the
    /// section of the type text is not known, so a split across sections still answers 0).</summary>
    /// <param name="ATypeText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ADeclFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AGenericHead">True when the caller stripped the type arguments of a generic text
    /// (`TList&lt;X&gt;` passed as `TList`): the bare text then names the generic, and the 1.67 PTR167
    /// built-in rule below does not apply. Default False: ATypeText is the text as written.</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: 0; Cands[InScopeIdx].Id;
    /// Cands[0].Id; FullDeclOverForward(Cands, ADeclFileId, False, LtPos &gt; 0);
    /// FullDeclOverForward(Cands, ADeclFileId, True, LtPos &gt; 0);
    /// PickShadowingType(Cands, ADeclFileId, Qual).</returns>
    /// <remarks>
    /// 149-RB1: a forward declaration (`TH = class;`: no heritage, no members, a
    /// later same-kind candidate in the same file) is not a second candidate --
    /// FullDeclOverForward answers the full declaration before the shadowing tie-break.
    /// 1.67 PTR167: a bare text (no `&lt;`, AGenericHead False) that names a System built-in type
    /// (IsSystemBuiltinTypeName: Pointer, Integer, Cardinal, ...) never answers a GENERIC type of that
    /// name -- Spring4D's `Pointer&lt;T&gt;` is not the built-in Pointer; Delphi tells them apart by arity.
    /// With no non-generic candidate left the text answers 0, like any built-in.
    /// 1.70 K2: a built-in no visible unit redeclares answers System's own declaration or 0, never the one type
    /// of that name in a unit ADeclFileId does not use.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.CollectionElementOfText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType.ProjectResultTypes (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DeclaredTypeId (DRagLint.Index.CallResolver.pas) (+25 more)</para>
    /// <para>Calls: ChangeFileExt, ChildrenOf, Copy, Default, DRagLint.Index.CallResolver.IsSystemBuiltinTypeName, DRagLint.Index.CallResolver.TCallResolver.CandInScope, DRagLint.Index.CallResolver.TCallResolver.CopyArityMismatch, DRagLint.Index.CallResolver.TCallResolver.ProfBegin, DRagLint.Index.CallResolver.TCallResolver.ProfEnd, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol.FullDeclOverForward (+16 more)</para>
    /// <para>Complexity: 24 (cyclomatic, outer body), 188 lines (full implementation)</para>
    /// <para>Reads: FNameToCands</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Index.CallResolver.IsSystemBuiltinTypeName"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.CandInScope"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.CopyArityMismatch"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ProfBegin"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ProfEnd"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveTypeNameToSymbol(const ATypeText: string; ADeclFileId: Int64; AGenericHead: Boolean = False): Int64;
    /// <summary>1.70 K2: True when the symbol is a top-level declaration of the unit System, which every unit uses
    /// without naming it.</summary>
    /// <param name="AId">A symbol id of this index.</param>
    /// <returns>False for a nested declaration and for any other unit.</returns>
    function InSystemUnit(AId: Int64): Boolean;
    /// <summary>1.70 K2: the one candidate the unit System declares.</summary>
    /// <param name="ACands">The type candidates of one name; must not be nil.</param>
    /// <returns>Its symbol id; 0 when System declares none of them or more than one TYPE. 1.70 R1: a forward
    /// declaration (`TObject = class;`) and the full declaration it announces are one type -- the full declaration
    /// answers.</returns>
    function SystemDeclOf(ACands: TList<TSymbol>): Int64;
    /// <summary>1.70 K3: the type a hard cast PInt64(X) names, when the calling unit can see it.</summary>
    /// <param name="ACallRef">The bare call ref; FileId and NameText are consulted.</param>
    /// <returns>ResolveTypeNameToSymbol's answer when that type is declared in the calling unit, in a unit it
    /// uses, in a unit an UNRESOLVED uses entry names (1.70 R1) or in System; 0 otherwise.</returns>
    /// <remarks>A cast writes the type's name at the site, so the one global match ResolveTypeNameToSymbol falls
    /// back to is always wrong here: PInt64(X) in System.Variants bound Spring.PInt64 and wrote a false
    /// init_deps row. 1.70 R1: a uses entry the index left without a target (`Classes` where several `*.Classes`
    /// units are indexed) still names its unit: the entry's name equals the declaring unit's name or is its last
    /// dotted part (UsesNamesUnit), so TComponent(X) under `uses Classes` binds System.Classes.TComponent.</remarks>
    function VisibleCastType(const ACallRef: TReference): Int64;
    /// <summary>1.71 USESSUFFIX: the type a name at one site means, by LookupTypeName (own unit first, then the
    /// unit listed last at that line), for the names ResolveTypeNameToSymbol declines because it does not know
    /// the line.</summary>
    /// <param name="ASite">The call; its line and column place the name.</param>
    /// <param name="AReceiver">The simple receiver identifier left of the call, or '' for the called name itself.</param>
    /// <returns>The type id; 0 when a routine, const or var also has the name, when an unresolved unit is listed
    /// after the winner, or when LookupTypeName declines.</returns>
    function SiteTypeByUses(const ASite: TReference; const AReceiver: string): Int64;
    /// <summary>1.71 USESSUFFIX: the type an alias re-exports under its own name (System.Classes: `EListError =
    /// System.SysUtils.EListError`): the members live there.</summary>
    /// <param name="ATypeId">A type id.</param>
    /// <returns>The named type id, or 0 when ATypeId is no such alias or the index does not hold the type.</returns>
    function ReExportedType(ATypeId: Int64): Int64;
    /// <summary>1.71 USESSUFFIX: the own unit's IMPLEMENTATION type of a name, declared above a line -- nearer than
    /// any used unit's type of that name. ResolveTypeNameToSymbol declines such a pair, it does not know the line.</summary>
    /// <param name="AName">The type text; only a plain identifier is answered.</param>
    /// <param name="AFile">The unit the text stands in.</param>
    /// <param name="ALine">Line of the text, or of the scope that declares it.</param>
    /// <returns>The type id (the full declaration of a forward one), or 0.</returns>
    function OwnImplTypeAt(const AName: string; AFile: Int64; ALine: Integer): Int64;
    /// <summary>1.70 R1: True when a uses entry of the unit holding AFileId names the unit that declares ADeclFile,
    /// by its full name or by its last dotted part (the unit-scope form `Classes` of `System.Classes`).</summary>
    /// <param name="AFileId">The file of the site; an include answers for its host unit.</param>
    /// <param name="ADeclFile">The file of the declaration; an include answers for its host unit.</param>
    /// <returns>False when no entry matches.</returns>
    function UsesNamesUnit(AFileId, ADeclFile: Int64): Boolean;
    /// <summary>B9 F1: the static type a reference to ATarget has. Memoised on the
    /// target. Via = '' when it has none (a procedure, a type name).</summary>
    /// <param name="ATarget">The symbol the reference is bound to.</param>
    /// <returns>Its type; a Default record when it has none.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.RefStaticType (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.SignatureReturnType, DRagLint.Index.CallResolver.TCallResolver.LocalTypeText, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.CallResolver.TCallResolver.SymbolById, DRagLint.Index.LibraryOracle.NormalizeTypeLeaf, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Returns: Default(TRefStaticType)</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 44 lines (full implementation)</para>
    /// <para>Reads: FTargetStaticTypes</para>
    /// <seealso cref="DRagLint.Index.CallResolver.SignatureReturnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LocalTypeText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.NormalizeTypeLeaf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TargetStaticType(const ATarget: TSymbol): TRefStaticType;
    /// <summary>Item 4 (replaces v21's ResolveExternally): offers a site the
    /// primary index could not bind to the library oracle, and answers with a
    /// QUALIFIED NAME or ''. The type text the oracle gets: the receiver's
    /// type text; for a PROJECT type, its first library ancestor's name (only
    /// when the project chain declares no member of the name); for an untyped
    /// identifier-chain head, the chain (BindHead); for a bare call, the
    /// enclosing class's library ancestor, then a library routine.</summary>
    /// <param name="ACallRef">The site.</param>
    /// <param name="AReceiver">Its receiver text ('' bare).</param>
    /// <param name="ATypeId">The receiver's type id in this index, 0 when untyped.</param>
    /// <param name="AText">The receiver's type text; BindHead may fill Text.</param>
    /// <returns>The qualified name of the library member, or ''.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveDeclaredMember (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveIndexAccess (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile, DRagLint.Index.CallResolver.TCallResolver.BindExternally.ScopeType, DRagLint.Index.CallResolver.TCallResolver.ChainDeclaresName, DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.FileOwnUses, DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits, DRagLint.Index.CallResolver.TCallResolver.FirstUnresolvedAncestorName, DRagLint.Index.CallResolver.TCallResolver.LocalInScopeAt, DRagLint.Index.CallResolver.TCallResolver.ProfBegin (+18 more)</para>
    /// <para>Returns: ''; FOracle.BindBare(ACallRef.NameText, FileUsesUnits(ACallRef.FileId), ScopeType, Reason, FileOwnUses(ACallRef.FileId)); FOracle.Bind(Anc, AText.Pending, ACallRef.NameText, Kind, FileUsesUnits(ACallRef.FileId), Reason); FOracle.Bind(AText.Text + AText.Args, AText.Pending, ACallRef.NameText, Kind, FileUsesUnits(ACallRef.FileId), Reason); FOracle.BindIntrinsic(AReceiver, ACallRef.NameText, FileUsesUnits(ACallRef.FileId))</para>
    /// <para>Complexity: 41 (cyclomatic, outer body), 124 lines (full implementation)</para>
    /// <para>Reads: FNameToRoutines, FOracle, FCopyFiles, FDeclFileUses, FStore, FNameToUnitValues</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.BindExternally.ScopeType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ChainDeclaresName"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileOwnUses"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BindExternally(const ACallRef: TReference; const AReceiver: string; ATypeId: Int64;
      var AText: TRcvTypeText): string;
    /// <summary>E-RECV-UNDECIDABLE D01: the method ACallRef names on the one PROJECT helper
    /// written for a type this index does not hold (`TMemIniFileHelper = class helper for
    /// TMemIniFile` makes `LIni.ReadBoolean` the helper's method).</summary>
    /// <param name="ACallRef">The dotted call or member access; its file decides helper scope.</param>
    /// <param name="ATypeText">The receiver's declared type text, a plain name (no unit
    /// qualifier, no generic arguments, no pending segments); anything else answers 0.</param>
    /// <param name="AArgCount">Arguments at the site, as for LookupMethodOnType.</param>
    /// <param name="AArgsKnown">Whether AArgCount was counted.</param>
    /// <param name="AConfidence">LookupMethodOnType's confidence when a method is found.</param>
    /// <returns>The helper method's symbol id, or 0.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// Delphi's rules: a helper is in scope in its own file, or where its unit is used
    /// and it is declared in the interface section; only ONE helper per type is active, so two
    /// in scope decline (the choice would rest on uses order). Rows whose target this index
    /// resolved (type_helpers.target_symbol_id set) are LookupMethodOnType's own business and
    /// are skipped. Target names compare case-insensitively. A member the helper lacks is
    /// left to the library (0 here): a class helper hides only what it declares.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindHelpersOfType, DRagLint.Index.CallResolver.TCallResolver.CandInScope, DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType, DRagLint.Index.CallResolver.TCallResolver.SymbolById, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.IsValidIdent, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Returns: 0; LookupMethodOnType(Active, ACallRef.NameText, AArgCount, AArgsKnown, AConfidence)</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 27 lines (full implementation)</para>
    /// <para>Reads: FLibTypeHelpers, FStore</para>
    /// <para>Mutates: AConfidence (out)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindHelpersOfType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.CandInScope"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LookupLibraryTypeHelper(const ACallRef: TReference; const ATypeText: string;
      AArgCount: Integer; AArgsKnown: Boolean; out AConfidence: string): Int64;
    /// <summary>2.2 X5: the PROJECT helper of the type ATypeText active at ACallRef (LookupLibraryTypeHelper's
    /// pick, before the member lookup).</summary>
    /// <param name="ACallRef">Only FileId is consulted.</param>
    /// <param name="ATypeText">The helped type as written (`string`, `TStrings`).</param>
    /// <returns>The helper's symbol id; 0 for none in scope, and for two (which one is active rests on uses order).</returns>
    function ActiveTypeHelper(const ACallRef: TReference; const ATypeText: string): Int64;
    /// <summary>1.61 EXT item 11: the synthetic built-in target of one implied for-in member
    /// (GetEnumerator / MoveNext / Current, IsForInImplicitSite) whose iterable is an array, a
    /// string or a set -- the compiler enumerates those itself.</summary>
    /// <param name="ARef">The ref; only an implicit for-in site answers.</param>
    /// <param name="ARcv">Its receiver: the iterable, or the iterable + FORIN_ENUMERATOR_SUFFIX.</param>
    /// <param name="ARcvType">What TypeReceiver reached for ARcv (its Text is the iterable's type).</param>
    /// <returns>INTRINSIC_FORIN_GET_ENUMERATOR / _MOVE_NEXT / _CURRENT, or '' -- a class, record or
    /// interface iterable, an untyped one, REF_RECEIVER_TOO_LONG, or DRAGLINT_FORIN_INTRINSIC_OFF=1.</returns>
    /// <remarks>
    /// Called only after every project rung declined, so a project GetEnumerator (a record
    /// helper for string, say) still wins. The declared type comes from the local / parameter the
    /// iterable names, else from ARcvType.Text, else (G79, 1.61) from the signature of a field of
    /// the enclosing class chain -- the only place an anonymous `array of X` type is written down;
    /// a project type alias is followed (ForInIntrinsicText),
    /// a library one is asked of the oracle (IsForInIntrinsicType).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, Default, DRagLint.Core.Model.IsForInImplicitSite/4, DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.ForInIntrinsicText, DRagLint.Index.CallResolver.TCallResolver.LinesOf, DRagLint.Index.CallResolver.TCallResolver.LocalInScopeAt, DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.SysUtils.IsValidIdent, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.EndsWith/1</para>
    /// <para>Returns: ''; INTRINSIC_FORIN_GET_ENUMERATOR; INTRINSIC_FORIN_MOVE_NEXT; INTRINSIC_FORIN_CURRENT</para>
    /// <para>Complexity: 20 (cyclomatic, outer body), 34 lines (full implementation)</para>
    /// <para>Reads: FForInIntrinsicOff</para>
    /// <seealso cref="DRagLint.Core.Model.IsForInImplicitSite"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ForInIntrinsicText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LinesOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LocalInScopeAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ForInIntrinsicTarget(const ARef: TReference; const ARcv: string; const ARcvType: TRcvTypeText): string;
    /// <summary>2.2 X3 / X4: binds a call or member-access that names no routine, field or type, but a
    /// compiler name: a NAMESPACE SEGMENT of a dotted unit name (member-access `Lib` on receiver `X2` in
    /// `X2.Lib.Strs.F`) or a compiler INTRINSIC under the `System.` qualifier (`System.Length`).</summary>
    /// <param name="ACallRef">The call / member-access ref; nothing else is bound.</param>
    /// <param name="ARcv">Its receiver text (refs.receiver_text).</param>
    /// <param name="AEdge">Out-side of ResolveOne: ExternalTarget / ExternalKind are set when True.</param>
    /// <returns>True when bound: EXTERNAL_KIND_NAMESPACE with the dotted name as target, or
    /// EXTERNAL_KIND_INTRINSIC with INTRINSIC_SYSTEM_PREFIX + the intrinsic's name.</returns>
    /// <remarks>Called only after every project rung and the library declined, so a declaration of the name
    /// always wins. A namespace segment needs the dotted name to be, or to prefix, a unit the file's own uses
    /// clause (or the file itself) names -- the compiler's rule for a unit-qualified identifier. The
    /// intrinsic catalogue holds only routines System.pas declares nowhere (no `Move`).</remarks>
    function BindCompilerName(const ACallRef: TReference; const ARcv: string; var AEdge: TCallEdge): Boolean;
    /// <summary>2.2 X6 (c): binds a BARE call (`Length(S)`, `Exit`) of a compiler intrinsic of the
    /// SYSTEM_INTRINSICS catalogue that nothing in scope declares.</summary>
    /// <param name="ACallRef">A bare 'call' ref every project rung and the library declined.</param>
    /// <param name="ATypeId">The enclosing class ResolveOne typed for the bare call (0, or a unit / program).</param>
    /// <param name="AEdge">ExternalTarget / ExternalKind are set when True.</param>
    /// <returns>True when bound: EXTERNAL_KIND_INTRINSIC, INTRINSIC_SYSTEM_PREFIX + the catalogue spelling.</returns>
    /// <remarks>Declines when the enclosing class has an ancestor the index does not hold or its chain declares
    /// the name, when the own unit or a resolved used unit declares the name as anything, and when an unresolved
    /// used unit outside the Embarcadero namespaces may declare it (UnresolvedMayDeclare).</remarks>
    function BindBareIntrinsic(const ACallRef: TReference; ATypeId: Int64; var AEdge: TCallEdge): Boolean;
    /// <summary>2.2 X6 (b): the procedural VARIABLE a bare call names when the LAST unit in uses order that
    /// declares the name (Delphi: the later unit wins) declares it as a unit-level variable -- EurekaLog's
    /// ELowLevel.FreeAndNil after System.SysUtils.</summary>
    /// <param name="ACallRef">A bare 'call' ref no nearer scope (with, lexical, class, own unit value) answered.</param>
    /// <returns>The variable's symbol id, or 0: the own unit declares a routine of the name, the latest declaring
    /// unit declares a routine or type, or an unresolved used unit after it may declare the name.</returns>
    function UsedUnitValueWinner(const ACallRef: TReference): Int64;
    /// <summary>1.61 EXT item 11: is ATypeText (a declared type as written) one the compiler
    /// enumerates itself -- `array ...`, `set of ...`, `TArray&lt;T&gt;`, a string type -- following
    /// project type aliases up to four hops, then library ones through the oracle?</summary>
    /// <param name="ATypeText">The declared type text.</param>
    /// <param name="AFileId">The file whose scope names the type.</param>
    /// <param name="ADepth">Alias hops so far; callers pass 0.</param>
    /// <returns>True for an intrinsic iterable; False for a class / record / interface or unknown.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ForInIntrinsicTarget (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ForInIntrinsicText (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits, DRagLint.Index.CallResolver.TCallResolver.ForInIntrinsicText, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.CallResolver.TCallResolver.SymbolById, DRagLint.Index.LibraryOracle.TLibraryOracle.IsForInIntrinsicType, System.SysUtils.LowerCase/1, System.SysUtils.Trim, System.SysUtils.TStringHelper.StartsWith/1</para>
    /// <para>Returns: (Sym.Kind = skTypeAlias) and ForInIntrinsicText(Sym.Signature, Sym.FileId, ADepth + 1); FOracle.IsForInIntrinsicType(Trim(ATypeText), FileUsesUnits(AFileId))</para>
    /// <para>Reads: FOracle</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.IsForInIntrinsicType"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ForInIntrinsicText(const ATypeText: string; AFileId: Int64; ADepth: Integer): Boolean;
    /// <summary>Item 4: the name of the FIRST ancestor of ATypeId (transitive,
    /// breadth-first) this index could not resolve -- a class-position (ordinal
    /// 0) edge before any other.</summary>
    /// <param name="ATypeId">A project type id.</param>
    /// <returns>The ancestor name as written, or '' when every ancestor resolved.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.BindExternally.ScopeType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.CopyInheritedMember (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LibraryScopeType (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.AncestorsOf</para>
    /// <para>Returns: ''</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FirstUnresolvedAncestorName(ATypeId: Int64): string;
    /// <summary>Item 4: True when ATypeId or a resolved ancestor declares a
    /// member spelled AName -- the project's own answer, which an external
    /// name must never override.</summary>
    /// <param name="ATypeId">A project type id.</param>
    /// <param name="AName">The member name.</param>
    /// <returns>True when some type on the project chain declares it.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind</para>
    /// <para>Returns: FindChildOfKind(ATypeId, AName, AnyMember).Id &gt; 0</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ChainDeclaresName(ATypeId: Int64; const AName: string): Boolean;
    /// <summary>150 INT: the unit scope names (DCC_Namespace) of one project file -- the stored
    /// project_settings fact, or the .dproj text when the index has no such rows.</summary>
    /// <param name="AProjectFileId">files.id of the .dpr / .dpk.</param>
    /// <returns>Lower-cased names, first occurrence kept, `$(..)` dropped; empty when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetProjectSettings, DRagLint.Index.CallResolver.DprojNamespaces, System.StrUtils.IndexStr, System.SysUtils.ChangeFileExt, System.SysUtils.LowerCase/1, System.SysUtils.Trim, System.SysUtils.TStringHelper.StartsWith/1</para>
    /// <para>Reads: FStore</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetProjectSettings"/>
    /// <seealso cref="DRagLint.Index.CallResolver.DprojNamespaces"/>
    /// <seealso cref="System.StrUtils.IndexStr"/>
    /// <seealso cref="System.SysUtils.ChangeFileExt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ProjectNamespaces(AProjectFileId: Int64): TArray<string>;
    /// <summary>149 RB2 item 3: AFileId's OWN uses (both sections, lower-cased, source order) --
    /// FileUsesUnits without the .dpr part.</summary>
    /// <param name="AFileId">The referencing file.</param>
    /// <returns>The names; empty when the file uses nothing.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.CopyInheritedMember (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LibraryFunctionResultText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveDeclaredMember (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveIndexAccess (DRagLint.Index.CallResolver.pas) (+3 more)</para>
    /// <para>Calls: Copy, DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits</para>
    /// <para>Returns: Copy(AllUses, Length(FDprUses), MaxInt)</para>
    /// <para>Reads: FDprUses</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FileOwnUses(AFileId: Int64): TArray<string>;
    /// <summary>Item 4: lower-cased unit names AFileId uses (both sections)
    /// plus the uses of every .dpr in the index; cached per file. FP170: for a conditional library
    /// copy, its own unit name in place of the .dpr uses -- a library unit sees only its own uses
    /// clause and itself, whatever the program lists.</summary>
    /// <param name="AFileId">The referencing file.</param>
    /// <returns>The names, lower-cased.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.CollectionElementOfText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.CopyInheritedMember (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.FileOwnUses (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ForInIntrinsicText (DRagLint.Index.CallResolver.pas) (+8 more)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile, DRagLint.Index.CallResolver.TCallResolver.ProfBegin, DRagLint.Index.CallResolver.TCallResolver.ProfEnd, DRagLint.Index.CallResolver.TCallResolver.ProjectNamespaces, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.ExtractFileExt, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Reads: FFileUses, FDprLoaded, FStore, FDprUses, FOracle   Writes: FDprLoaded, FDprUses</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ProfBegin"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ProfEnd"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FileUsesUnits(AFileId: Int64): TArray<string>;
    /// <summary>Direct children of AParentId (cached). Empty when none / 0.</summary>
    /// <param name="AParentId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->TList&lt;TSymbol&gt; -- Observed:
    /// TList&lt;TSymbol&gt;.Create.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain.AddFrom (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DeclaredTypeId (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DefaultIndexedProperty.OwnDefault (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.IsOneLineForward (DRagLint.Index.CallResolver.pas) (+16 more)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindAllChildSymbols, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0</para>
    /// <para>Reads: FChildCache, FStore</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindAllChildSymbols"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ChildrenOf(AParentId: Int64): TList<TSymbol>;
    /// <summary>The source lines of the file AFileId (cached, ANSI). Nil-safe.</summary>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->TStringList -- Observed: TStringList.Create.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BareReadSite (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.FileIsStaleProbe (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ForInIntrinsicTarget (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InsideAnonymousMethod (DRagLint.Index.CallResolver.pas) (+10 more)</para>
    /// <para>Calls: DRagLint.Core.FileTime.FileMTimeUnix, DRagLint.Core.Interfaces.ISymbolStore.FileIsUpToDate, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Index.CallResolver.TCallResolver.ProfBegin, DRagLint.Index.CallResolver.TCallResolver.ProfEnd, System.Classes.TStringList.Clear, System.Classes.TStringList.Create/0, System.Classes.TStrings.SetTextStr, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.TEncoding.GetANSI, System.SysUtils.TEncoding.GetString/1</para>
    /// <para>Reads: FLineCache, FStore, FStaleFiles</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.FileTime.FileMTimeUnix"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FileIsUpToDate"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ProfBegin"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ProfEnd"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LinesOf(AFileId: Int64): TStringList;
    { True when AFileId's on-disk content no longer matches what the index
      recorded, or it could not be read. Only meaningful AFTER LinesOf has been
      called for that file -- the probe happens there, once per file per run. }
    /// <summary><!-- drag-lint:auto sum -->True when AFileId's on-disk content no longer
    /// matches what the index recorded, or it could not be read. Only meaningful AFTER
    /// LinesOf has been called for that file -- the probe happens there, once per file
    /// per run.</summary>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed:
    /// FStaleFiles.ContainsKey(AFileId).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BareReadSite (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.FileIsStaleProbe (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.RefSubscriptType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveAccessor (DRagLint.Index.CallResolver.pas) (+3 more)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.ContainsKey</para>
    /// <para>Reads: FStaleFiles</para>
    /// <para>Pure</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FileIsStale(AFileId: Int64): Boolean;
    /// <summary>Find a direct child of AParentId whose Name matches AName (case-
    /// insensitively) and whose Kind is in AKinds. Default(TSymbol) (Id=0) when
    /// none. With ADeclineOnConflict, two or more matching children whose
    /// Signatures DIFFER also yield Default(TSymbol): two sibling
    /// 'for var Item in A' / 'for var Item in B' loops share one qualified
    /// name, and typing the receiver from whichever row came first would be a
    /// guess. Same-signature duplicates still match (they type the same).
    /// v151 INC: a one-line forward (`TFoo = class;` / `IFoo = interface;`: class or
    /// interface kind, no heritage, start line = end line, no members) that a LATER
    /// same-kind sibling of the same name completes answers that later declaration --
    /// the forward and the full declaration are one type, and only the full row carries
    /// its modifiers (`sealed`), heritage and members.</summary>
    /// <param name="AParentId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AKinds"><!-- drag-lint:auto type -->const TSymbolKindSet</param>
    /// <param name="ADeclineOnConflict">True: decline on same-named children
    /// of differing Signature instead of returning the first (v23 local/param
    /// receiver typing). False (default): first match, the pre-v23 contract.</param>
    /// <returns><!-- drag-lint:auto -->TSymbol -- Observed: Default(TSymbol); S.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ChainDeclaresName (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ClassChainParenlessLookup (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DeclaredTypeId (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.IncludeMethodOwner (DRagLint.Index.CallResolver.pas) (+11 more)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.TCallResolver.ChildrenOf, DRagLint.Index.CallResolver.TCallResolver.IsOneLineForward, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.SameText/2</para>
    /// <para>Pure</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 21 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ChildrenOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.IsOneLineForward"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindChildOfKind(AParentId: Int64; const AName: string; const AKinds: TSymbolKindSet;
      ADeclineOnConflict: Boolean = False): TSymbol;
    /// <summary>v151 INC: True when ASym has the shape of a forward type declaration --
    /// class or interface kind, no heritage, start line = end line, no members.</summary>
    /// <param name="ASym">A symbol row (a child of a unit or type).</param>
    /// <returns>True for `TFoo = class;` / `IFoo = interface;`.</returns>
    /// <remarks>
    /// Shape only: a one-line `TFoo = class end;` also answers True; callers use it
    /// only together with a LATER same-name sibling, which only a forward can have.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LookupTypeName.UnitQualifiedType (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.ChildrenOf, System.SysUtils.Trim</para>
    /// <para>Returns: (Kids = nil) or (Kids.Count = 0)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ChildrenOf"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsOneLineForward(const ASym: TSymbol): Boolean;
    /// <summary>E-BIND-NEAREST-WINS: removes from an inheritance-chain candidate
    /// list what the compiler's own lookup could not reach, so the nearest
    /// override binds 'certain' instead of 'ambiguous'.</summary>
    /// <param name="AMatches">Candidates in chain order: own type first, then the
    /// ancestors nearest first. Only the part from AFrom on is considered.</param>
    /// <param name="AFrom">First entry that belongs to this chain.</param>
    /// <param name="AArgCount">Arguments at the site. Ignored unless AArgsKnown.</param>
    /// <param name="AArgsKnown">False when the site's arguments are not known; the
    /// arity check below is then skipped.</param>
    /// <returns>True when a candidate was removed.</returns>
    /// <remarks>
    /// A level with neither `overload` nor `override` hides every deeper level (dcc: an
    /// override without `overload` leaves the sibling overloads reachable; proved by
    /// tests\callresolve\run_bind_nearest_dcc.ps1, which asks the compiler). A deeper
    /// candidate with the parameter list of a nearer one is its overridden twin
    /// and goes too (compared as text, or by parameter modifier + type and the
    /// result text, so an override that renames a parameter is still the twin --
    /// 146 b4). Candidates of ONE level are never chosen between: an
    /// overload tie or an IFDEF twin stays ambiguous. When every survivor refuses
    /// the site's arity the list stands untouched: a narrowing may improve an
    /// answer, never remove one. Sibling interfaces are not a chain, so the
    /// callers run this BEFORE the implemented-interface fallback. Pinned by
    /// tests\callresolve\DLTester DLT.CR.BindNearestWins.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.NarrowToNearest.FitsSite, DRagLint.Index.CallResolver.TCallResolver.NarrowToNearest.Shadowed, InRange, ParamListKey, ParamShapeKey, SameText, SignatureArityRange, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.AddRange/1, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.DeleteRange, System.Generics.Collections.TList.GetItem, System.StrUtils.ContainsText</para>
    /// <para>Returns: False; True</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 68 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.NarrowToNearest.FitsSite"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.NarrowToNearest.Shadowed"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.AddRange"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function NarrowToNearest(AMatches: TList<TSymbol>; AFrom, AArgCount: Integer;
      AArgsKnown: Boolean): Boolean; static;
    /// <summary>Choose one target from a set of same-named candidates, narrowing
    /// by argument count when the set is an overload set. Sets AConfidence
    /// ('certain' | 'ambiguous') and returns the chosen symbol id, or 0 when
    /// AMatches is empty.</summary>
    /// <param name="AMatches">Candidates already filtered by name and scope.
    /// Not modified. Nil is treated as empty.</param>
    /// <param name="AArgCount"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AArgsKnown">False when the call site could not be read, in
    /// which case arity is not consulted and the first candidate answers.</param>
    /// <param name="AConfidence"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: 0; AMatches[0].Id; Fit[0].Id;
    /// if Fit.Count &gt; 1 then Fit[0].Id.</returns>
    /// <remarks>
    /// Arity NARROWS an existing name match and never widens one: when
    /// it cannot decide -- several candidates of one arity, or none that fits --
    /// the answer is the pre-arity one, still marked uncertain. Shared by the
    /// method-chain and unit-level rungs so the two cannot drift apart on how a
    /// tie is broken.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LookupUnitLevelRoutine (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LookupUnitQualifiedRoutine (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveParenlessRead (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.SignatureArityRange, DRagLint.Index.CallResolver.TCallResolver.NarrowByArgShapes, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.GetItem</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 56 lines (full implementation)</para>
    /// <para>Mutates: AConfidence (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.SignatureArityRange"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.NarrowByArgShapes"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function PickFromMatches(AMatches: TList<TSymbol>; AArgCount: Integer;
      AArgsKnown: Boolean; out AConfidence: string): Int64;
    /// <summary>rb5-ovl: drops from AFit every candidate that some argument at
    /// the current call site cannot be passed to (ArgFitsParam answers no).</summary>
    /// <param name="AFit">Candidates that already fit by arity; narrowed in place.</param>
    /// <param name="AArgCount">The site's argument count; the site's own lexed
    /// list must agree with it or nothing is narrowed.</param>
    /// <remarks>
    /// NARROWING ONLY: AFit changes only when at least one candidate
    /// survives and at least one is dropped. A candidate whose parameter groups
    /// do not agree with its arity range is never dropped.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.PickFromMatches (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.ArgFitsParam, DRagLint.Index.CallResolver.ParamTypeKey, DRagLint.Index.CallResolver.SignatureArityRange, DRagLint.Index.CallResolver.TCallResolver.NarrowByExactArgTypes, DRagLint.Index.CallResolver.TCallResolver.SiteArgShapes, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.AddRange/1, System.Generics.Collections.TList.Clear, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.TStringHelper.Split/2</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 41 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.ArgFitsParam"/>
    /// <seealso cref="DRagLint.Index.CallResolver.ParamTypeKey"/>
    /// <seealso cref="DRagLint.Index.CallResolver.SignatureArityRange"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.NarrowByExactArgTypes"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SiteArgShapes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure NarrowByArgShapes(AFit: TList<TSymbol>; AArgCount: Integer);
    /// <summary>151 RB-B: narrows a same-arity tie by the EXACT declared type of
    /// plain-identifier arguments whose type is not a built-in family -- the
    /// System.TypInfo FindPropInfo shape, `(AClass: TClass; ..)` vs
    /// `(Instance: TObject; ..)` called with a TClass or a TObject parameter.</summary>
    /// <param name="AFit">The candidates left after arity and shape narrowing;
    /// replaced by the one survivor when exactly one candidate matches.</param>
    /// <param name="AArgCount">The count arity was decided on.</param>
    /// <remarks>
    /// Only the positions where the candidates' parameter TYPES differ
    /// are compared; at each of them the argument's declared type must be known
    /// (FSiteArgTypes) or nothing is decided. A candidate survives when its
    /// parameter type equals the argument's type at every such position -- an
    /// exact match is what the compiler picks over a conversion. X9 (1.63): a
    /// type is compared by SYMBOL id (the parameter's text resolved in the
    /// candidate's own file) when both sides have one, so two units' `TFoo`
    /// never match each other; textually when neither has one; when only one
    /// side has an id and the leaf names agree, nothing is decided (doubt).
    /// Two candidates differ at a position when their type texts or ids differ. Narrowing only:
    /// zero or several survivors leave AFit unchanged, so the site stays
    /// 'ambiguous'. A signature whose parameter groups do not align with its
    /// arity decides nothing. Call after SiteArgShapes has read the site.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.NarrowByArgShapes (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.ParamTypeKey, DRagLint.Index.CallResolver.ParamTypeOfKey, DRagLint.Index.CallResolver.SignatureArityRange, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.CallResolver.TypeKeyLeaf, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Clear, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetItem, System.SysUtils.TStringHelper.Split/2</para>
    /// <para>Complexity: 27 (cyclomatic, outer body), 67 lines (full implementation)</para>
    /// <para>Reads: FSiteShapesState, FSiteArgTypes, FSiteArgTypeIds</para>
    /// <seealso cref="DRagLint.Index.CallResolver.ParamTypeKey"/>
    /// <seealso cref="DRagLint.Index.CallResolver.ParamTypeOfKey"/>
    /// <seealso cref="DRagLint.Index.CallResolver.SignatureArityRange"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TypeKeyLeaf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure NarrowByExactArgTypes(AFit: TList<TSymbol>; AArgCount: Integer);
    /// <summary>2.2 EXPRTYPE: the numeric type of one argument expression -- an integer literal (decimal, or hex up
    /// to High(Integer)), a real constant, a typed local / parameter / field / function result (VariableArgShape),
    /// a cast to a built-in integer or float type, Length / SizeOf (Integer) and Round / Trunc (Int64), brackets,
    /// unary + / -, and + - * div mod / over such operands; the enclosing function's Result. A variable of the plain
    /// Boolean type is nkBool (its exact overload beats a Variant; nothing numeric takes it).</summary>
    /// <param name="AArg">The argument text as LexCallArguments returns it.</param>
    /// <param name="ADepth">Recursion depth; 0 at the top.</param>
    /// <returns>The type; Kind nkNone for anything else (shl / shr / and / or / xor / not, comparisons, a
    /// string, a pointer, a named type, NativeInt, Currency, Real, a Cardinal / UInt64 operand of an
    /// operator, an all-literal operator expression).</returns>
    /// <remarks>Delphi's rules as modelled: an operator over operands whose types all fit Integer yields
    /// Integer; with an Int64 operand (or a literal past Integer) Int64; `/` and any float operand a float of
    /// no known type. Doubt is nkNone, never a guess.</remarks>
    function NumArgType(const AArg: string; ADepth: Integer): TNumArgType;
    /// <summary>2.2 EXPRTYPE: the type of ONE operand of NumArgType (no top-level operator): a signed operand, a
    /// bracketed expression, an integer / hex / real literal, Result, a typed designator, a cast or a fixed-type
    /// intrinsic.</summary>
    /// <param name="S">The trimmed operand text.</param>
    /// <param name="ADepth">Recursion depth, passed on to NumArgType.</param>
    /// <returns>The type; Kind nkNone for anything else.</returns>
    function NumOperandType(const S: string; ADepth: Integer): TNumArgType;
    /// <summary>2.2 EXPRTYPE: Delphi's overload ranking for ORDINAL and FLOAT parameters -- among same-arity
    /// candidates that differ only where every argument is typed (NumArgType), keeps the one whose parameter
    /// type is the argument's own type, or else has the smallest range that holds the argument, at every such
    /// position. An untyped var / out parameter takes any typed variable; a typed one only its own type.</summary>
    /// <param name="AFit">Candidates left by the shape and exact-type narrowing; narrowed to one or left
    /// unchanged.</param>
    /// <param name="AArgCount">The arity the site was decided on.</param>
    /// <remarks>
    /// A candidate whose parameter is a string, char, Boolean or open array (or an integer for a float
    /// argument) cannot take the argument and is dropped; one whose integer range does not hold it ranks below
    /// any that does; a float parameter ranks above every integer one and a Variant above all. The winner must
    /// be at least as good as every other holding candidate at EVERY differing position. Declines (AFit
    /// unchanged) on an untyped argument, a var / out, named, pointer, untyped or NativeInt parameter, two
    /// integer ranges neither of which holds the other (Integer vs Cardinal for a Byte), different float types
    /// for a float of unknown type, or an integer argument with only float candidates. Call after
    /// SiteArgShapes has read the site.
    /// </remarks>
    procedure NarrowByNumericRanking(AFit: TList<TSymbol>; AArgCount: Integer);
    /// <summary>rb5-ovl: the argument shapes of the site ResolveOne is on, read
    /// once per site with LexCallArguments.</summary>
    /// <param name="AArgCount">The count arity was decided on.</param>
    /// <param name="AShapes">Out: one shape per argument.</param>
    /// <returns>False outside ResolveOne, for a site that does not lex, or when
    /// the lexed count differs from AArgCount.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.NarrowByArgShapes (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, DRagLint.Analysis.Purity.LexCallArguments, DRagLint.Index.CallResolver.ArgShapeOfText, DRagLint.Index.CallResolver.IsDesignatorArg, DRagLint.Index.CallResolver.TCallResolver.VariableArgShape, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.Math.Min/2, System.SysUtils.SameText/2</para>
    /// <para>Returns: (FSiteShapesState = 1) and (Length(FSiteShapes) = AArgCount)</para>
    /// <para>Complexity: 18 (cyclomatic, outer body), 37 lines (full implementation)</para>
    /// <para>Reads: FSiteLines, FSiteArgCount, FSiteShapesState, FSiteRef, FSiteShapes, FSiteArgTypes, FSiteArgTypeIds   Writes: FSiteShapesState, FSiteShapes, FSiteArgTypes, FSiteArgTypeIds</para>
    /// <para>Mutates: AShapes (out)</para>
    /// <seealso cref="DRagLint.Analysis.Purity.LexCallArguments"/>
    /// <seealso cref="DRagLint.Index.CallResolver.ArgShapeOfText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.IsDesignatorArg"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.VariableArgShape"/>
    /// <seealso cref="System.Classes.TStrings.Get"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SiteArgShapes(AArgCount: Integer; out AShapes: TArray<TArgShape>): Boolean;
    /// <summary>rb5-ovl: the shape of a bare-identifier argument, from its
    /// declared type as TypeReceiver reads it at the current site. X3 (1.63):
    /// also a designator argument (`fX.ToByte`, `S.Trim`, `TBar(P)`, `L[i]`),
    /// typed the way a receiver of that text is typed.</summary>
    /// <param name="AName">The identifier or designator text (IsDesignatorArg).</param>
    /// <param name="ATypeKey">Out (151 RB-B, G79 1.61): the declared type text,
    /// lower case without blanks, whenever it is known -- a built-in family
    /// type (string, Integer, Int64, ...) included; '' otherwise.</param>
    /// <param name="ATypeId">Out (X9, 1.63): the type symbol id the text
    /// resolved to, without the implicit pointer dereference; 0 when the type
    /// has no symbol in this index or is unknown.</param>
    /// <returns>An *Var shape for a built-in scalar or string type; asUnknown
    /// otherwise.</returns>
    /// <remarks>
    /// Restores the with-scope counters TypeReceiver bumps, so the
    /// run's statistics are not inflated by these probes.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.SiteArgShapes (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.ParamFamily, DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2, System.SysUtils.StringReplace</para>
    /// <para>Returns: asUnknown; asIntVar; asFloatVar; asStrVar; asCharVar; asBoolVar</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 31 lines (full implementation)</para>
    /// <para>Reads: FWith, FSiteRef</para>
    /// <para>Mutates: ATypeKey (out), ATypeId (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.ParamFamily"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="System.SysUtils.StringReplace"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function VariableArgShape(const AName: string; out ATypeKey: string; out ATypeId: Int64): TArgShape;
    /// <summary>Given a resolved receiver TYPE symbol id, look up a method named
    /// AMethodName on the type's own children + its transitive ancestors. Sets
    /// AConfidence ('certain' one surviving candidate | 'ambiguous' >1) and
    /// returns the target method id, or 0 (method not found on the chain).</summary>
    /// <param name="ATypeSymbolId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AMethodName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AArgCount">Number of arguments at the call site, used to
    /// separate OVERLOADS when the name alone matches several (B1). Ignored
    /// unless AArgsKnown.</param>
    /// <param name="AArgsKnown">False when the call site could not be read (an
    /// unreadable source file), in which case arity is not consulted at all and
    /// the pre-B1 name-only behaviour stands.</param>
    /// <param name="AConfidence"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: 0; PickFromMatches(Matches,
    /// AArgCount, AArgsKnown, AConfidence).</returns>
    /// <remarks>
    /// Arity NARROWS an existing name match; it never widens one. When
    /// it cannot decide -- several candidates of the same arity, or none that
    /// fits -- the result is exactly what it was before B1, so a call that used
    /// to resolve still resolves.
    /// <para>X2 (resolver 1.14.0-alpha, owner ruling 2026-09-16): on a CLASS or
    /// RECORD, the interfaces its heritage names are NOT searched while the
    /// type's own chain declares the method -- an implemented interface's method
    /// is not a member of the class, so `C.M` with `C: TImpl` binds TImpl.M
    /// 'certain' instead of 'ambiguous' against IFoo.M. Only when the class chain
    /// declares nothing (the implementation lives in an unindexed ancestor) do
    /// those interfaces answer, as before. An INTERFACE receiver searches its
    /// interface ancestors as always, so an interface-dispatched call binds the
    /// interface method and never an implementor. Pinned by
    /// tests\callresolve\DLTester DLT.CR.InterfaceDispatchBind.</para>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AdoptCopyAnswer (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.BareCallInNearScopes (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ChainSegmentValue (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LookupLibraryTypeHelper (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas) (+5 more)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.CallResolver.TCallResolver.ChildrenOf, DRagLint.Index.CallResolver.TCallResolver.IsImplementedInterface, DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType.AddHelperMethods, DRagLint.Index.CallResolver.TCallResolver.NarrowToNearest, DRagLint.Index.CallResolver.TCallResolver.PickFromMatches, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 22 (cyclomatic, outer body), 114 lines (full implementation)</para>
    /// <para>Mutates: AConfidence (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ChildrenOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.IsImplementedInterface"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType.AddHelperMethods"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.NarrowToNearest"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LookupMethodOnType(ATypeSymbolId: Int64; const AMethodName: string;
      AArgCount: Integer; AArgsKnown: Boolean; out AConfidence: string): Int64;
    /// <summary>2026-09-16 (property-refs-resolve): the PROPERTY or FIELD named
    /// AMemberName on ATypeSymbolId or the nearest ancestor declaring it.
    /// Default(TSymbol) (Id = 0) when none.</summary>
    /// <param name="ATypeSymbolId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AMemberName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TSymbol -- Observed: Default(TSymbol);
    /// FindChildOfKind(ATypeSymbolId, AMemberName, MEMBER_KINDS);
    /// FindChildOfKind(A.SymbolId, AMemberName, MEMBER_KINDS).</returns>
    /// <remarks>
    /// Own members first, then the transitive ancestor chain in order,
    /// so a re-published `property X;` on a descendant wins over the ancestor's
    /// declaration -- the nearest declaration is the one the source names. No
    /// arity to pick by, so no ambiguity: the first hit is the answer.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AdoptCopyAnswer (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.AssignedTypeText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.BindProceduralSlot (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ChainSegmentValue (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ClassChainParenlessLookup (DRagLint.Index.CallResolver.pas) (+9 more)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LookupMemberOnType(ATypeSymbolId: Int64; const AMemberName: string): TSymbol;
    /// <summary>146 b8: what one segment of a plain dotted receiver names on ATypeId: the
    /// field or property, else the single certain method callable with no arguments, so
    /// `H.Get.Next` walks as `H.Get().Next`. A procedure, a required argument or an override
    /// pair answers Id = 0. Pinned by DLTester DLT.T4cs4.ParenlessChainBind.</summary>
    /// <param name="ATypeId">The type the segment is read on.</param>
    /// <param name="AName">The segment's name.</param>
    /// <param name="AResolveFile">Left alone for a field or property; for a method, its
    /// declaring file, the scope its return type is written in.</param>
    /// <returns>The member; for a method, its symbol with Signature = the return type.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.TypeMember (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.IsParenlessCallable, DRagLint.Index.CallResolver.SignatureReturnType, DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType, DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType, DRagLint.Index.CallResolver.TCallResolver.SymbolById</para>
    /// <para>Returns: LookupMemberOnType(ATypeId, AName); Fn</para>
    /// <para>Mutates: AResolveFile (var)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.IsParenlessCallable"/>
    /// <seealso cref="DRagLint.Index.CallResolver.SignatureReturnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ChainSegmentValue(ATypeId: Int64; const AName: string; var AResolveFile: Int64): TSymbol;
    /// <summary>E5 review (resolver 1.12.0-alpha): the declaration a bare name
    /// inside AClassId's methods meets FIRST on the class chain -- the type
    /// itself, then its CLASS parent (the ordinal-0 heritage edge), then that
    /// one's, nearest first -- of ANY member kind: field, property, method,
    /// class const / var, nested type.</summary>
    /// <param name="AClassId">The enclosing class, record or helper.</param>
    /// <param name="AName">The bare name, compared case-insensitively.</param>
    /// <returns>The nearest declaration, or an empty TSymbol (Id = 0) when the
    /// chain declares no member of the name, or when the walk reaches an
    /// ancestor it cannot resolve before finding one.</returns>
    /// <remarks>
    /// Delphi's nearest member HIDES every farther one whatever their
    /// kinds, so a caller binds only when the returned member is itself a value
    /// it can bind -- a method or const of the name in TMid hides a field in
    /// TBase. An unresolved (or ambiguous) parent ENDS the walk: it may declare
    /// the name itself, so nothing beyond it is offered. Interfaces in the
    /// heritage list are never walked -- their members are not in the class's
    /// scope. Pure over the resolver's cached rows.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.InitBareResultText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.MemberResultText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveBareMemberRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveDeclaredMember (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfRecordFieldPath (DRagLint.Index.CallResolver.pas) (+1 more)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind, DRagLint.Index.CallResolver.TCallResolver.SymbolById</para>
    /// <para>Returns: Default(TSymbol); FindChildOfKind(Cur, AName, AnyMember)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function NearestClassMember(AClassId: Int64; const AName: string): TSymbol;
    /// <summary>E3: 'write' when the source after the member name (past any
    /// `[...]` indexer) is `:=`, else 'read'. '' when the line is unavailable.
    /// An Inc / Dec first argument and a var / out argument stay 'read' (1.63 INT.4, reverting X7-1):
    /// their write is carried by refs.access_mode and by member_accesses.accessor_kind (PersistArgUses,
    /// spec 2026-11-09 persist-arg-mode option B); 'write' here means an assignment target to every
    /// reader of member_accesses.mode.</summary>
    /// <param name="ARef"><!-- drag-lint:auto type -->const TReference</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''; 'read'; 'write'.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AdoptCopyAnswer (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.IsIdentPart, DRagLint.Index.CallResolver.TCallResolver.LinesOf, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.Math.Max/2</para>
    /// <para>Complexity: 18 (cyclomatic, outer body), 41 lines (full implementation)</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Index.CallResolver.IsIdentPart"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LinesOf"/>
    /// <seealso cref="System.Classes.TStrings.Get"/>
    /// <seealso cref="System.Classes.TStrings.GetCount"/>
    /// <seealso cref="System.Math.Max"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MemberAccessMode(const ARef: TReference): string;
    /// <summary>1.52 EXTGAPS: is ARef (a member-access naming routine ATargetId) the WHOLE
    /// right-hand side of an assignment -- `X := Recv.Name;` with no argument list -- and
    /// ATargetId a procedure (no result)? Then the site takes the routine's address (an event /
    /// method-pointer binding), it does not call it.</summary>
    /// <param name="ARef">The member-access ref (receiver_text set by the parser).</param>
    /// <param name="ATargetId">The routine rung 3 bound it to.</param>
    /// <returns>False when the source line is unavailable, the ref spans lines, the target is a
    /// function / constructor / destructor, or the text around the ref is anything else.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AdoptCopyAnswer (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.CallResolver.TCallResolver.LinesOf, DRagLint.Index.CallResolver.TCallResolver.SymbolById, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.StrUtils.EndsText, System.StrUtils.StartsText, System.SysUtils.TrimLeft, System.SysUtils.TrimRight, System.SysUtils.TStringHelper.EndsWith/1, System.SysUtils.TStringHelper.StartsWith/1</para>
    /// <para>Returns: False; (After = '') or After.StartsWith(';') or StartsText('end', After) or StartsText('else', After)</para>
    /// <para>Complexity: 20 (cyclomatic, outer body), 36 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LinesOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="System.Classes.TStrings.Get"/>
    /// <seealso cref="System.Classes.TStrings.GetCount"/>
    /// <seealso cref="System.StrUtils.EndsText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsAddressTakenProcedure(const ARef: TReference; ATargetId: Int64): Boolean;
    /// <summary>1.68 EXT168-PROCVAR: binds a `call` ref to the SLOT it calls through -- a local, parameter,
    /// field, property or own-unit var / typed const whose declared type is procedural
    /// (`vF(1)`, `pF(2)`, `FOnPing(Self)`, `pT[0].GetVal(1)`).</summary>
    /// <param name="ACallRef">A ref of kind 'call' that no routine rung bound.</param>
    /// <param name="AReceiver">The receiver text ('' for a bare call, 'Self', or a value chain).</param>
    /// <param name="ATypeId">The type the receiver typed to (0 when unknown); read only when
    /// AReceiver is not ''.</param>
    /// <param name="AEdge">The edge being built; on True its TargetSymbolId is the slot,
    /// Confidence 'certain', ValueOnly True, and ReceiverTypeSymbolId 0 for a bare call (the
    /// implicit Self is not a receiver the source wrote). Untouched on False.</param>
    /// <returns>True when the slot was found and AEdge bound; False for not a call ref, no slot of
    /// the name in the nearest scope, a slot whose type is not procedural (or cannot be resolved
    /// in this index), a local declared but not covering the site, or two own-unit values of the
    /// name.</returns>
    /// <remarks>
    /// Scope order is the compiler's for a bare name -- a covering local / parameter,
    /// then a field / property of the enclosing class chain, then a var / typed const of the own
    /// unit. A used unit's interface var is NOT taken: it competes with every routine of the name
    /// the other used units (the library) export, by uses-clause order, which is not modelled; the
    /// indirect-call pass keeps its own by-name match for it. The identity only (ValueOnly): a
    /// call_edges row targets a routine, never a variable.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit, DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.IsProceduralTypeText, DRagLint.Index.CallResolver.TCallResolver.LocalInScopeAt, DRagLint.Index.CallResolver.TCallResolver.LocalTypeText, DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Returns: False; True</para>
    /// <para>Complexity: 16 (cyclomatic, outer body), 42 lines (full implementation)</para>
    /// <para>Reads: FNameToUnitValues</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.IsProceduralTypeText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LocalInScopeAt"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LocalTypeText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BindProceduralSlot(const ACallRef: TReference; const AReceiver: string; ATypeId: Int64;
      var AEdge: TCallEdge): Boolean;
    /// <summary>1.68: the type symbol a DECLARATION's type text names, read with the declaration
    /// in hand -- ResolveTypeNameToSymbol plus two answers a name lookup cannot give.
    /// EXT168-ANONREC: an inline `record ... end` (also packed / bitpacked) on a var, field or
    /// local has no type symbol; its fields hang under the declaration itself, so the declaration
    /// IS the type (`GVar.GI`, `Holder.FData.DA`). EXT168-OVLOCAL: a type declared in the routine
    /// that declares ADecl (or a routine it is nested in) is the nearest scope -- two overloads'
    /// local types share one qualified name, so a lookup by name alone sees two and declines.</summary>
    /// <param name="ATypeText">The declared type text of ADecl (its signature / LocalTypeText).</param>
    /// <param name="ADecl">The local / parameter / field / property / var symbol the text belongs to.</param>
    /// <param name="AFileId">The file the text is read in (ResolveTypeNameToSymbol's scope).</param>
    /// <returns>ADecl.Id for an inline record text whose fields the index hangs under ADecl; the
    /// routine-local type's id when the text is one plain identifier a routine on ADecl's chain
    /// declares; otherwise ResolveTypeNameToSymbol(ATypeText, AFileId), unchanged.</returns>
    /// <remarks>
    /// An inline record whose fields are NOT under ADecl (an index parsed before 1.68)
    /// falls through unchanged (0). A parameter's type is read at the routine HEADER, before the
    /// routine's own type section, so for a parameter the walk starts at the routine's parent;
    /// the walk never starts for a class / record member or a unit-level value (their parent is
    /// not a routine).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.TypeOfCallChain.ChainStep (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfMember (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfOrdinaryName/3 (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.CallResolver.IsIdentPart, DRagLint.Index.CallResolver.IsIdentStart, DRagLint.Index.CallResolver.TCallResolver.ChildrenOf, DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.CallResolver.TCallResolver.SymbolById, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.StrUtils.StartsStr, System.SysUtils.LowerCase/1, System.SysUtils.Trim, System.SysUtils.TrimLeft</para>
    /// <para>Returns: ResolveTypeNameToSymbol(ATypeText, AFileId)</para>
    /// <para>Complexity: 19 (cyclomatic, outer body), 39 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.IsIdentPart"/>
    /// <seealso cref="DRagLint.Index.CallResolver.IsIdentStart"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ChildrenOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DeclaredTypeId(const ATypeText: string; const ADecl: TSymbol; AFileId: Int64): Int64;
    /// <summary>The one child of AParentId named AName (of a kind in AKinds)
    /// that a property accessor clause can mean. One candidate, or several
    /// with one signature, is that candidate (first-match, as before). An
    /// OVERLOAD SET -- several with different signatures -- is narrowed to
    /// the candidates whose arity range contains AArity; a unique survivor is
    /// the answer, anything else DECLINES (Id = 0) rather than guess.</summary>
    /// <param name="AParentId">The class whose direct children are searched.</param>
    /// <param name="AName">The accessor identifier after `read` / `write`.</param>
    /// <param name="AArity">The argument count the accessor must accept: the
    /// property's index-parameter count, plus one for a setter. Negative when
    /// the property's declaration could not be read, in which case an overload
    /// set always declines.</param>
    /// <param name="AKinds">Kinds admitted as an accessor (methods, fields).</param>
    /// <param name="AFound">True when at least one child carried the name --
    /// even if the answer declined -- so a caller stops at this class instead
    /// of walking to an ancestor that the same-named members shadow.</param>
    /// <returns>The chosen accessor, or Default(TSymbol) when none or declined.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveAccessor (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.SignatureArityRange, DRagLint.Index.CallResolver.TCallResolver.ChildrenOf, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.SameText/2</para>
    /// <para>Returns: Default(TSymbol); S</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 46 lines (full implementation)</para>
    /// <para>Mutates: AFound (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.SignatureArityRange"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ChildrenOf"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function PickAccessor(AParentId: Int64; const AName: string; AArity: Integer;
      const AKinds: TSymbolKindSet; out AFound: Boolean): TSymbol;
    /// <summary>The accessor a property's AMode resolves to: the identifier
    /// after `read` / `write` on the declaring lines, looked up as a METHOD or
    /// FIELD on the declaring class or its ancestors; a path (`FRec.X`) answers
    /// its leftmost field. Id = 0 when the clause is absent, resolves to nothing, or names an
    /// OVERLOAD SET that the property's own arity cannot narrow to one
    /// (see PickAccessor) -- no edge over a wrong one.</summary>
    /// <param name="AProp"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <param name="AMode"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ADepth"><!-- drag-lint:auto type -->Integer = 0</param>
    /// <returns><!-- drag-lint:auto -->TSymbol -- Observed: Default(TSymbol);
    /// FindChildOfKind(A.SymbolId, AProp.Name, [skProperty]);
    /// PickAccessor(AProp.ParentId, Ident, WantArity, ACCESSOR_KINDS, Found);
    /// PickAccessor(A.SymbolId, Ident, WantArity, ACCESSOR_KINDS, Found).</returns>
    /// <para>A REDECLARATION with no clause for AMode (`property Val;`,
    /// `property Part write SetIt;` read) inherits it: the nearest ancestor
    /// declaring the property answers. Pinned by
    /// tests\callresolve\run_property_redeclare_accessor.ps1. ADepth bounds that
    /// climb against a corrupt heritage cycle; callers leave it 0.</para>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AdoptCopyAnswer (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveAccessor (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveBareMemberRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveIndexAccess (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas) (+1 more)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.AccessorIdentAfter, DRagLint.Index.CallResolver.PropertyHasOwnType, DRagLint.Index.CallResolver.PropertyIndexArity, DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.CallResolver.TCallResolver.FileIsStale, DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind, DRagLint.Index.CallResolver.TCallResolver.LinesOf, DRagLint.Index.CallResolver.TCallResolver.PickAccessor, DRagLint.Index.CallResolver.TCallResolver.ResolveAccessor, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.Math.Min/2</para>
    /// <para>Complexity: 23 (cyclomatic, outer body), 52 lines (full implementation)</para>
    /// <para>Pure</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.Index.CallResolver.AccessorIdentAfter"/>
    /// <seealso cref="DRagLint.Index.CallResolver.PropertyHasOwnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.PropertyIndexArity"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileIsStale"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveAccessor(const AProp: TSymbol; const AMode: string; ADepth: Integer = 0): TSymbol;
    /// <summary>Delphi's INNERMOST-FIRST lexical scope walk for a BARE call.
    /// Starts at the call site's own enclosing routine, looks for a nested
    /// routine named AName among its direct children, and climbs one lexical
    /// level at a time while the enclosing scope is itself a routine. Returns
    /// the target symbol id, or 0 when no scope on the chain declares the
    /// name.</summary>
    /// <param name="AEnclosingSymbolId">refs.enclosing_symbol_id of the call
    /// site. Since nested routines became symbols this is the NESTED routine
    /// for a call written inside one, which is what makes the walk possible.</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AConfidence"><!-- drag-lint:auto type -->out string</param>
    /// <returns>0 when the name is not declared anywhere on the lexical chain --
    /// the caller then falls through to receiver typing exactly as before.</returns>
    /// <remarks>
    /// The walk STOPS at the first level that declares the name, which
    /// is the whole semantics: a nested routine SHADOWS a same-named method of
    /// the enclosing class, and two routines each nesting their own `Twin` are
    /// two distinct targets that only the call site's position can separate.
    /// It also stops climbing at a class / record / unit parent -- those scopes
    /// belong to the receiver-typed and unit-level lookups, which this must
    /// neither duplicate nor pre-empt.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BareCallInNearScopes (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.ChildrenOf, DRagLint.Index.CallResolver.TCallResolver.SymbolById, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Clear, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.GetItem, System.SysUtils.SameText/2</para>
    /// <para>Returns: 0; Matches[0].Id</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 55 lines (full implementation)</para>
    /// <para>Mutates: AConfidence (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ChildrenOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LookupInLexicalScopes(AEnclosingSymbolId: Int64; const AName: string;
      out AConfidence: string): Int64;
    /// <summary>Option 4: the UNIT-LEVEL rung of Delphi's bare-call chain. Looks
    /// for a free routine named AName, first in the call site's OWN unit (either
    /// section), then in the units it USES (interface section only). Returns the
    /// target symbol id, or 0 when no unit in scope declares the name.</summary>
    /// <param name="ACallFileId">refs.file_id of the call site -- the file whose
    /// uses clause defines what is visible.</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AArgCount">Argument count at the call site, used only to
    /// narrow an overload set, exactly as LookupMethodOnType does.</param>
    /// <param name="AArgsKnown">False when the call site could not be read; arity
    /// is then not consulted at all.</param>
    /// <param name="AConfidence"><!-- drag-lint:auto type -->out string</param>
    /// <returns>0 when the name is declared by no unit in scope -- the caller
    /// leaves the ref unresolved, which is the right answer for an intrinsic or
    /// an RTL routine living in the separate library index.</returns>
    /// <remarks>
    /// Runs AFTER the lexical walk and after the enclosing class's own
    /// methods, because that is the order the compiler binds in: a nested
    /// routine shadows a method, and a method shadows a free routine of the same
    /// name. Running it earlier would silently retarget correct edges.
    /// OWN UNIT WINS OUTRIGHT over any used unit, and the search stops at the
    /// first rung that matches -- a used unit is never consulted for a name the
    /// call's own unit declares. The implementation-section filter on the second
    /// rung is the visibility check that keeps this honest: without it a bare
    /// call binds to routines it could not actually see, which measured as 41
    /// WRONG edges when the yield was first estimated without one.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.CandInScope, DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit, DRagLint.Index.CallResolver.TCallResolver.DropCopiesBesideOwn, DRagLint.Index.CallResolver.TCallResolver.PickFromMatches, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Returns: 0; PickFromMatches(Matches, AArgCount, AArgsKnown, AConfidence)</para>
    /// <para>Reads: FNameToRoutines</para>
    /// <para>Mutates: AConfidence (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.CandInScope"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DropCopiesBesideOwn"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.PickFromMatches"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    /// <param name="ACallLine">Start line of the call: an implementation-uses unit is visible below its clause.</param>
    function LookupUnitLevelRoutine(ACallFileId: Int64; const AName: string; ACallLine: Integer;
      AArgCount: Integer; AArgsKnown: Boolean; out AConfidence: string): Int64;
    /// <summary>1.71 USESSUFFIX: of same-named routines of two or more USED units, keeps the ones the compiler
    /// sees: those of the unit listed last at ALine (the implementation uses after the interface uses), plus the
    /// next earlier unit's while both sides carry `overload`.</summary>
    /// <param name="AMatches">Interface routines of units AFile uses; reduced in place only when the answer is True.</param>
    /// <param name="AFile">The unit that holds the site.</param>
    /// <param name="ALine">Line of the site.</param>
    /// <returns>False, AMatches untouched, when the order does not decide: one unit only, a unit listed twice or
    /// from an include, an unresolved (UnresolvedMayDeclare) or name-declaring (type, const, var, enum value) unit listed after a kept
    /// one, or a site inside an include of several hosts.</returns>
    /// <remarks>Rules proved with dcc64 37.0; tests: DLT.V171usessuffix.UsesOrder.</remarks>
    function NarrowByUsesOrder(AMatches: TList<TSymbol>; AFile: Int64; ALine: Integer): Boolean;
    /// <summary>1.71 USESSUFFIX: the uses entries of AFile in source order, each with the file it is resolved to
    /// (0 = unresolved). nil when an entry comes from an include or a unit is listed twice.</summary>
    /// <param name="AFile">The using unit.</param>
    /// <returns>The entries; cached for the last file asked, refs arrive file by file.</returns>
    function UsesSlotsOf(AFile: Int64): TArray<TUsesSlot>;
    /// <summary>1.71 USESSUFFIX: whether the interface of a unit declares a name.</summary>
    /// <param name="AUnit">files.id of the unit.</param>
    /// <param name="ALc">The name, lower-cased.</param>
    /// <param name="ARoutines">Whether a routine of the name counts; a type, const, var or enum value always does.</param>
    /// <returns>True when it does; a declaration in a code include counts for each of its hosts.</returns>
    function UnitDeclares(AUnit: Int64; const ALc: string; ARoutines: Boolean): Boolean;
    /// <summary>1.71 USESSUFFIX: whether an UNRESOLVED uses entry could declare a name. `Forms` may stand for Vcl.Forms
    /// or FMX.Forms: when none of the indexed units it may stand for declares the name, it hides nothing.</summary>
    /// <param name="AUnitName">The entry as written, lower-cased (TUsesSlot.Name).</param>
    /// <param name="ALc">The name, lower-cased.</param>
    /// <returns>False only when at least one such unit is indexed and none of them declares the name.</returns>
    function UnresolvedMayDeclare(const AUnitName, ALc: string): Boolean;
    /// <summary>Type the receiver expression left of the call. Returns the
    /// receiver TYPE symbol id (0 when the receiver kind is unhandled or its type
    /// is unresolvable). AReceiverExpr is '' for a bare / Self call, in which case
    /// the enclosing routine's owning class is used.</summary>
    /// <param name="ACallRef"><!-- drag-lint:auto type -->const TReference</param>
    /// <param name="AReceiverExpr"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed:
    /// DerefPointerAlias(TypeReceiverCore(ACallRef, AReceiverExpr, Ignored)).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AssignedTypeText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.CalleeTakesProcedural (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.DerefPointerAlias, DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore</para>
    /// <para>Pure</para>
    /// <para>Overload 1 of 2</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DerefPointerAlias"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TypeReceiver(const ACallRef: TReference; const AReceiverExpr: string): Int64; overload;
    /// <summary>Item 4: TypeReceiver that also hands back the receiver's
    /// declared type TEXT, which survives when the type has no symbol here.</summary>
    /// <param name="ACallRef">The ref whose receiver is typed.</param>
    /// <param name="AReceiverExpr">The receiver text.</param>
    /// <param name="AText">The type text (spec s.4.1); empty fields when untyped.</param>
    /// <returns>The receiver type id, or 0.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.GenericCallStep.ArgTypeText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InlineInitCallType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.RefElementType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.RefSubscriptType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveIndexAccess (DRagLint.Index.CallResolver.pas) (+3 more)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.DerefPointerAlias, DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore</para>
    /// <para>Returns: DerefPointerAlias(TypeReceiverCore(ACallRef, AReceiverExpr, AText))</para>
    /// <para>Overload 2 of 2</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DerefPointerAlias"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TypeReceiver(const ACallRef: TReference; const AReceiverExpr: string;
      out AText: TRcvTypeText): Int64; overload;
    /// <summary>X1: the rungs of TypeReceiver, before the implicit pointer
    /// dereference TypeReceiver applies to their answer.</summary>
    /// <param name="ACallRef">The ref whose receiver is typed; supplies the file and enclosing routine.</param>
    /// <param name="AReceiverExpr">The receiver text, as ExtractReceiverExpr returns it.</param>
    /// <param name="AText">Item 4: the declared type text each rung reads before it
    /// resolves the name; it survives when the id is 0.</param>
    /// <returns>The receiver type id, or 0 when no rung can type it.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.RefStaticType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeReceiver/2 (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeReceiver/3 (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.VariableArgShape (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, Default, DRagLint.Index.CallResolver.CastHeadReadsAsType, DRagLint.Index.CallResolver.ConstTypeText, DRagLint.Index.CallResolver.IsIdentChain, DRagLint.Index.CallResolver.IsIdentPart, DRagLint.Index.CallResolver.IsIdentStart, DRagLint.Index.CallResolver.SignatureArityRange, DRagLint.Index.CallResolver.SplitGenericTypeReceiver, DRagLint.Index.CallResolver.TCallResolver.ChainSegmentValue (+31 more)</para>
    /// <para>Returns: 0; TypeOfOrdinaryName(ACallRef, AReceiverExpr, MainText); TypeOfInheritedReceiver(ACallRef, AReceiverExpr, AText); TypeReceiverThroughWith(ACallRef, AReceiverExpr, WithHandled); Encl.ParentId; ClassId; ResolveTypeNameToSymbol(CastType, ACallRef.FileId); TypeOfFunctionResult(ACallRef, CastType, AText.Text); TypeOfCallChain(ACallRef, AReceiverExpr, ChainHandled, AText); TypeOfSelectorChain(ACallRef, AReceiverExpr, AText); StepType; ResolveTypeNameToSymbol(GenBase + GenArgs, ACallRef.FileId); GenType; ChainType; if StopIx &gt; 1 then 0; KeepArgs(DeclaredTypeId(LocalType, Member, ACallRef.FileId), LocalType, Member); KeepArgs(ResolveTypeNameToSymbol(ConstType, ACallRef.FileId), ConstType, Member); KeepArgs(DeclaredTypeId(Member.Signature, Member, ACallRef.FileId), Member.Signature, Member); KeepArgs(TypeOfOrdinaryName(ACallRef, AReceiverExpr, OrdText), OrdText, Default(TSymbol)); TypeOfFunctionResult(ACallRef, AReceiverExpr, FnText)</para>
    /// <para>Complexity: 92 (cyclomatic, outer body), 434 lines (full implementation)</para>
    /// <para>Reads: FExtraStores</para>
    /// <para>Mutates: AText (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.CastHeadReadsAsType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.ConstTypeText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.IsIdentChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.IsIdentPart"/>
    /// <seealso cref="DRagLint.Index.CallResolver.IsIdentStart"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TypeReceiverCore(const ACallRef: TReference; const AReceiverExpr: string;
      out AText: TRcvTypeText): Int64;
    /// <summary>X1: Delphi's implicit dereference -- `p.K` with p: PRec = ^TRec
    /// reaches TRec.K. Answers the pointee type when ATypeId is a type alias
    /// spelled `^T` and T resolves; otherwise ATypeId unchanged (a pointer type
    /// has no members, so nothing that bound before can change).</summary>
    /// <param name="ATypeId">A type symbol id; 0 or less is returned unchanged.</param>
    /// <returns>The pointee type id, or ATypeId when it is not a resolvable `^T` alias.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.GenericCallStep (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InitMemberResultText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InlineInitCallType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfCallChain.ChainStep (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.CurrentTypeId (DRagLint.Index.CallResolver.pas) (+3 more)</para>
    /// <para>Calls: Copy, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.CallResolver.TCallResolver.SymbolById, System.SysUtils.Trim, System.SysUtils.TStringHelper.StartsWith/1</para>
    /// <para>Returns: ATypeId; Pointee</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DerefPointerAlias(ATypeId: Int64): Int64;
    /// <summary>X1: type a receiver with SELECTORS -- an array element or a
    /// pointer dereference: `A[0]`, `R.Arr[1]`, `pM[X]`, `P^`, `A[0].Inner`.
    /// The head identifier is typed as a value (local / param / Result / own
    /// field or property / the ordinary-name walk), then each `[..]` takes the
    /// element type of an `array [..] of T`, `array of T` or `TArray&lt;T&gt;`
    /// (through type aliases), each `^` the pointee of `^T`, and each `.M` the
    /// declared type of member M.</summary>
    /// <param name="ACallRef">The ref whose receiver is typed; supplies the file and enclosing routine.</param>
    /// <param name="AReceiverExpr">The receiver text holding at least one '[' or '^'.</param>
    /// <param name="AText"><!-- drag-lint:auto type -->out TRcvTypeText</param>
    /// <param name="AOwnerType">When above 0, the first segment is a MEMBER of this type (the
    /// `.Arr[0]` after a call or a cast) instead of a name in scope.</param>
    /// <returns>The receiver type id, or 0 when any step cannot be read (a
    /// call inside the chain, a subscript on a type with no known default
    /// property or on a string, an untypable head). `A[i, j]` takes one array
    /// dimension per index and answers 0 when the array has fewer. A subscript on an array or on a library collection
    /// (LibraryIndexedElementText) answers its element; a generic parameter of the
    /// declaring or the calling scope answers 0.</returns>
    /// <remarks>
    /// A type text is resolved in the unit that wrote it, so an alias's
    /// element is the type that alias means even where the site sees another of
    /// that name.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveIndexAccess (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: AncestorsOf, ArrayElementTypeText, CastHeadReadsAsType, ChainSegmentValue, ChildrenOf, Copy, Default, DefaultElement, DerefPointerAlias, DRagLint.Index.CallResolver.SplitSelectorSegment (+39 more)</para>
    /// <para>Returns: if Ok then CurrentTypeId</para>
    /// <para>Complexity: 23 (cyclomatic, outer body), 372 lines (full implementation)</para>
    /// <para>Writes: FIndexDefaultProp</para>
    /// <para>Mutates: AText (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.SplitSelectorSegment"/>
    /// <seealso cref="DRagLint.Index.CallResolver.SplitTopLevelDots"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ProfBegin"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ProfEnd"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TypeOfSelectorChain(const ACallRef: TReference; const AReceiverExpr: string;
      out AText: TRcvTypeText; AOwnerType: Int64 = 0): Int64;
    /// <summary>T-11 kind 12: types a receiver whose chain holds a CALL or a
    /// parenthesised segment -- `O.Mk('a').Leaf`, `(O as TInner).Leaf`,
    /// `SB.Append(x)` -- by typing everything left of the LAST top-level dot
    /// through the full ladder (TypeReceiver, so the head may be any receiver
    /// the ladder reads) and then stepping the last segment as a member of
    /// that type: a field / property to its declared type, a method (with or
    /// without an argument list) to its declared return type.</summary>
    /// <param name="ACallRef">The ref whose receiver is typed (scope, file).</param>
    /// <param name="AReceiverExpr">The receiver text.</param>
    /// <param name="AHandled">True when the receiver has that shape -- the
    /// answer is then final, 0 included; False leaves it to the other rungs.</param>
    /// <param name="AText"><!-- drag-lint:auto type -->out TRcvTypeText</param>
    /// <returns>The receiver type id, or 0 when any step cannot be typed: an
    /// untyped prefix, an empty segment (a line-scan fragment such as
    /// `.Mk(1).L`), a method that is overloaded or missing, a procedure, a
    /// subscript segment. Never a guess.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, DeclaredTypeId, Default, DerefPointerAlias, DRagLint.Index.CallResolver.SplitChainSegments, DRagLint.Index.CallResolver.TCallResolver.GenericCallStep, DRagLint.Index.CallResolver.TCallResolver.SymbolById, DRagLint.Index.CallResolver.TCallResolver.TypeOfCallChain.ChainStep, DRagLint.Index.CallResolver.TCallResolver.TypeOfCallChain.Join, DRagLint.Index.CallResolver.TCallResolver.TypeOfCallChain.PendName (+14 more)</para>
    /// <para>Returns: 0; ChainStep(OwnerType, Segs[High(Segs)], AText.Text); GenType</para>
    /// <para>Complexity: 16 (cyclomatic, outer body), 138 lines (full implementation)</para>
    /// <para>Mutates: AText (out), AHandled (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.SplitChainSegments"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.GenericCallStep"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeOfCallChain.ChainStep"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeOfCallChain.Join"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TypeOfCallChain(const ACallRef: TReference; const AReceiverExpr: string; out AHandled: Boolean;
      out AText: TRcvTypeText): Int64;
    /// <summary>R3(a): True when the enclosing routine, or any routine on its
    /// lexical chain, declares a local, parameter, const, var or nested routine
    /// spelled AName -- i.e. something NEARER than the enum's unit scope.</summary>
    /// <param name="AEnclosingSymbolId">The ref's enclosing routine; 0 makes the
    /// rule vacuous (R4) and answers False.</param>
    /// <param name="AName">The bare identifier, matched case-insensitively.</param>
    /// <returns>True on the first hit; the climb stops at the first non-routine
    /// parent, exactly as LookupInLexicalScopes does.</returns>
    /// <remarks>
    /// Unlike LookupInLexicalScopes this does not care WHICH symbol won
    /// or whether the scope is unambiguous: any same-named declaration on the
    /// chain is a reason to decline, so the first hit ends the walk.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveEnumValueRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.UnshadowedUnitFile (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.ChildrenOf, DRagLint.Index.CallResolver.TCallResolver.SymbolById, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.SameText/2</para>
    /// <para>Returns: False</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 42 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ChildrenOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LexicalScopeDeclaresValue(AEnclosingSymbolId: Int64; const AName: string): Boolean;
    /// <summary>R3(b): True when the enclosing routine's owning class/record/
    /// interface -- or any resolved transitive ancestor of it -- declares a
    /// member spelled AName.</summary>
    /// <param name="AEnclosingSymbolId">The ref's enclosing routine; 0 makes the
    /// rule vacuous (R4).</param>
    /// <param name="AName">The bare identifier, matched case-insensitively.</param>
    /// <param name="AClassId">OUT: the OUTERMOST enclosing routine's owning type,
    /// or 0 when the ref is not inside a method. Set whatever the result, because
    /// the nested-enum visibility test needs it even when nothing is shadowed.</param>
    /// <returns>True on the first hit; False when AClassId is 0.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AssignedTypeText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.BindExternally.ScopeType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.BindProceduralSlot (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.CalleeTakesProcedural (DRagLint.Index.CallResolver.pas) (+18 more)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind, DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType, DRagLint.Index.CallResolver.TCallResolver.SymbolById</para>
    /// <para>Returns: False</para>
    /// <para>Complexity: 15 (cyclomatic, outer body), 46 lines (full implementation)</para>
    /// <para>Mutates: AClassId (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function EnclosingClassChainDeclares(AEnclosingSymbolId: Int64; const AName: string;
      out AClassId: Int64): Boolean;
    /// <summary>Shape B: the files.id of the unit AReceiver names, or 0.</summary>
    /// <param name="AReceiver">The receiver text verbatim, dotted unit names
    /// included ('DRagLint.Doc.Document').</param>
    /// <returns>The file id when EXACTLY ONE unit symbol carries that name; 0
    /// otherwise. Two units of one name is a decline, not a pick.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.QualifiedValueTarget (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.StripUnitQualifiers (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.UnshadowedUnitFile (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByNameAnyCase</para>
    /// <para>Returns: 0; Found</para>
    /// <para>Reads: FStore</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByNameAnyCase"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnitNameToFileId(const AReceiver: string): Int64;
    /// <summary>Rule 0 (owner ruling 4, 2026-09-23): fold groups of
    /// content-identical duplicate declarations down to one representative, so
    /// one declaration the index holds twice does not read as an R2 ambiguity.</summary>
    /// <param name="AVisible">The R1-visible candidates, in reader order.</param>
    /// <param name="ARefFileId">The referencing file, for the representative
    /// choice.</param>
    /// <returns>AVisible with each collapsible group reduced to one member, in
    /// the input's original order. A group whose members genuinely DIFFER is
    /// returned intact, so a real ambiguity still declines.</returns>
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// The representative is chosen SCOPE-AWARE -- own-file copy, then a
    /// copy this file can see, then the lowest id -- and that ordering differs
    /// deliberately from CollapseIdenticalCopies' own-file-then-lowest-id.
    /// This rule feeds a visibility test built on FILE-ID uses edges rather than
    /// textual uses names, so a lowest-id twin that is not the uses target would
    /// be carried forward and then wrongly declined.
    /// Increments FEnumStats.DupGroupsCollapsed once per collapsed group, and
    /// FEnumStats.CollapseDecisive once per CALL in which the fold turned more
    /// than one candidate into exactly one. Decisive is counted here rather than
    /// at a call site so that every caller -- the bare-read path and rung 3c's
    /// `Unit.value` path alike -- contributes to it; see the body.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.QualifiedValueTarget (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveEnumValueRead (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: CandInScope, DeclInRefUnit, DRagLint.Index.CallResolver.TCallResolver.CollapseIdenticalEnumCopies.Rank, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.GetValues, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetItem, System.Generics.Collections.TList.Sort/0, System.Generics.Collections.TObjectDictionary.Create/2, System.SysUtils.LowerCase/1</para>
    /// <para>Complexity: 17 (cyclomatic, outer body), 107 lines (full implementation)</para>
    /// <para>Reads: FEnumStats</para>
    /// <para>Owns returned: borrowed</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.CollapseIdenticalEnumCopies.Rank"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.GetValues"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CollapseIdenticalEnumCopies(const AVisible: TArray<TEnumValueDecl>;
      ARefFileId: Int64): TArray<TEnumValueDecl>;

    { ---- 2026-09-23: the parenless-call pass (resolver 1.7.0-alpha). ---- }

    /// <summary>Walks the lexical scopes of AEnclosingSymbolId outward and stops
    /// at the FIRST level that declares AName: its routines go into AMatches;
    /// a local, parameter, const or var of the name answers True instead.</summary>
    /// <param name="AEnclosingSymbolId">The ref's enclosing routine; 0 is vacuous.</param>
    /// <param name="AName">The identifier as written.</param>
    /// <param name="AMatches">Receives the routines of the nearest declaring
    /// level; left untouched when the walk finds a value or nothing.</param>
    /// <param name="AValue">Out: the shadowing value symbol, Default when none.</param>
    /// <returns>True when a VALUE of the name is the nearest declaration.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AssignedTypeText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.CalleeTakesProcedural (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.FindParenlessCandidates (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveBareMemberRead (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.TCallResolver.ChildrenOf, DRagLint.Index.CallResolver.TCallResolver.SymbolById, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.AddRange/1, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.SameText/2</para>
    /// <para>Returns: AValue.Id &gt; 0</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 40 lines (full implementation)</para>
    /// <para>Mutates: AValue (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ChildrenOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LexicalParenlessLookup(AEnclosingSymbolId: Int64; const AName: string;
      AMatches: TList<TSymbol>; out AValue: TSymbol): Boolean;
    /// <summary>Adds every routine named AName that ATypeId or one of its resolved
    /// ancestors declares to AMatches. No-op for ATypeId &lt;= 0.</summary>
    /// <param name="ATypeId">A class/record/interface symbol id.</param>
    /// <param name="AName">The member name.</param>
    /// <param name="AMatches">Appended to; never cleared.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.CalleeTakesProcedural (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ClassChainParenlessLookup (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.GenericCallStep (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InlineInitMemberType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.MemberResultText (DRagLint.Index.CallResolver.pas) (+2 more)</para>
    /// <para>Calls: ChildrenOf, DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain.AddFrom, DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.CallResolver.TCallResolver.IsImplementedInterface, DRagLint.Index.CallResolver.TCallResolver.NarrowToNearest, SameText</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain.AddFrom"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.IsImplementedInterface"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.NarrowToNearest"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddMethodsOnTypeChain(ATypeId: Int64; const AName: string; AMatches: TList<TSymbol>);
    /// <summary>The class-scope rung: True when AClassId or an ancestor declares
    /// a property, field, const or var named AName (a shadow); otherwise its
    /// methods of that name are added to AMatches.</summary>
    /// <param name="AClassId">The ref's enclosing class.</param>
    /// <param name="AName">The identifier as written.</param>
    /// <param name="AMatches">Appended to when nothing shadows.</param>
    /// <returns>True when a value member shadows the name.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.FindParenlessCandidates (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain, DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind, DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType</para>
    /// <para>Returns: (LookupMemberOnType(AClassId, AName).Id &gt; 0); True</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ClassChainParenlessLookup(AClassId: Int64; const AName: string;
      AMatches: TList<TSymbol>): Boolean;
    /// <summary>True when a unit-level const/var, a type, or an enum value named
    /// ALc is visible from ARefFileId (own unit, or the interface of a used unit).</summary>
    /// <param name="ARefFileId">The referencing file.</param>
    /// <param name="ALc">The lowercased identifier.</param>
    /// <returns>True when such a declaration is visible.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.FindParenlessCandidates (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: CandInScope, DeclInRefUnit, DRagLint.Index.CallResolver.TCallResolver.UnitScopeDeclaresValue.Visible, SameText, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 23 lines (full implementation)</para>
    /// <para>Reads: FNameToUnitValues, FNameToCands, FNameToEnumValues</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.UnitScopeDeclaresValue.Visible"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnitScopeDeclaresValue(ARefFileId: Int64; const ALc: string): Boolean;
    /// <summary>True when a unit-level const/var named ALc -- a VALUE, not a
    /// type or enum value -- is visible from ARefFileId: the own unit (either
    /// section), or the interface of a unit it uses.</summary>
    /// <param name="ARefFileId">The referencing file.</param>
    /// <param name="ALc">The lowercased identifier.</param>
    /// <returns>True when such a value is visible.</returns>
    /// <remarks>
    /// RB-4's gate in UnshadowedUnitFile: a value spelled like a unit
    /// is what the compiler reads for `Name.X`, ahead of the unit.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.UnshadowedUnitFile (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.CandInScope, DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.SameText/2</para>
    /// <para>Returns: False</para>
    /// <para>Reads: FNameToUnitValues</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.CandInScope"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnitLevelValueVisible(ARefFileId: Int64; const ALc: string): Boolean;
    /// <summary>The unit rung of a bare name: the routines named ALc declared in
    /// ARefFileId itself or, when it has none, in the interface of a unit it
    /// uses. Same two rungs as LookupUnitLevelRoutine.</summary>
    /// <param name="ARefFileId">The referencing file.</param>
    /// <param name="ALc">The lowercased identifier.</param>
    /// <param name="AMatches">Appended to; never cleared.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.CalleeTakesProcedural (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.FindParenlessCandidates (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.CandInScope, DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit, DRagLint.Index.CallResolver.TCallResolver.DropCopiesBesideOwn, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.SameText/2</para>
    /// <para>Reads: FNameToRoutines</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.CandInScope"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DropCopiesBesideOwn"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddVisibleUnitRoutines(ARefFileId: Int64; const ALc: string; AMatches: TList<TSymbol>);
    /// <summary>Collects the routines a parenless `read` of ARef.NameText can
    /// reach, nearest scope first: lexical, then the enclosing class chain, then
    /// the unit and the units it uses.</summary>
    /// <param name="ARef">The candidate read ref.</param>
    /// <param name="AReceiver">'' for a bare name, 'Self' for `Self.Name`.</param>
    /// <param name="AMatches">Receives the routines of the answering scope.</param>
    /// <returns>'' when AMatches holds the answer; otherwise the decline reason,
    /// 'shadowed' or 'not-found'.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveParenlessRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfFunctionResult/3 (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines, DRagLint.Index.CallResolver.TCallResolver.ClassChainParenlessLookup, DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.LexicalParenlessLookup, DRagLint.Index.CallResolver.TCallResolver.UnitScopeDeclaresValue, System.SysUtils.LowerCase/1</para>
    /// <para>Returns: ''; 'shadowed'; 'not-found'</para>
    /// <para>Complexity: 13 (cyclomatic, outer body), 30 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ClassChainParenlessLookup"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LexicalParenlessLookup"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.UnitScopeDeclaresValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindParenlessCandidates(const ARef: TReference; const AReceiver: string;
      AMatches: TList<TSymbol>): string;
    /// <summary>The symbol row AId, read from the store once per run.</summary>
    /// <param name="AId">A symbols.id of the primary store.</param>
    /// <returns>The row; Default(TSymbol) when there is none.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AdoptCopyAnswer (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.AssignedTypeText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.BindExternally.ScopeType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ChainSegmentValue (DRagLint.Index.CallResolver.pas) (+71 more)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Index.CallResolver.TCallResolver.IncludeMethodOwner, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.GetItem, System.SysUtils.TStringHelper.Contains/1</para>
    /// <para>Returns: FStore.GetSymbolById(AId)</para>
    /// <para>Complexity: 15 (cyclomatic, outer body), 22 lines (full implementation)</para>
    /// <para>Reads: FRows, FStore, FIncHost, FIncHosts, FCurHost</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.IncludeMethodOwner"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SymbolById(AId: Int64): TSymbol;
    /// <summary>The transitive ancestors of ATypeId, read from the store once per run.</summary>
    /// <param name="ATypeId">A type symbol id of the primary store.</param>
    /// <returns>The store's GetTransitiveAncestors answer, unchanged.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ChainDeclaresName (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ClassChainParenlessLookup (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DefaultIndexedProperty (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares (DRagLint.Index.CallResolver.pas) (+17 more)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Returns: FStore.GetTransitiveAncestors(ATypeId)</para>
    /// <para>Reads: FRows, FStore</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AncestorsOf(ATypeId: Int64): TArray<TTypeAncestor>;

    { ---- 2026-09-23: the `with` scope (resolver 1.8.0-alpha, D14). ---- }

    /// <summary>The `with` statements of AFileId, parsed once and cached.</summary>
    /// <param name="AFileId">A files.id of the primary store.</param>
    /// <returns>The statements in pre-order (an outer with before the withs
    /// nested in it); empty when the file's text holds no `with` keyword.</returns>
    /// <exception cref="EInOutError"><!-- drag-lint:auto exc -->with scope: the parse produced no tree</exception>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// A file that names `with` but cannot be read or parsed yields one
    /// statement spanning the whole file with an untypable entity, so every
    /// bare name in it is UNDECIDED -- a missing with table must never read as
    /// "no with here", which would bind names a target may own.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.WithScopeAt (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Index.CallResolver.CollectWithStatements, DRagLint.Index.CallResolver.LineHasWithKeyword, DRagLint.Index.CallResolver.TCallResolver.LinesOf, DRagLint.Index.CallResolver.TreeSitterDelphi13, DRagLint.Preprocess.Types.NormalizeLoneCR, Integer, Move (+13 more)</para>
    /// <para>Reads: FWith, FStore</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Index.CallResolver.CollectWithStatements"/>
    /// <seealso cref="DRagLint.Index.CallResolver.LineHasWithKeyword"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function WithStatementsOf(AFileId: Int64): TArray<TWithStatement>;
    /// <summary>The target type of entity AEnt of statement AStmt, typed on
    /// first use and cached in the shared array.</summary>
    /// <param name="ARef">Supplies the file and the enclosing routine the
    /// entity expression is typed in.</param>
    /// <param name="AStmts">The file's statements, from WithStatementsOf.</param>
    /// <param name="AStmt">Index of the statement.</param>
    /// <param name="AEnt">Index of the entity.</param>
    /// <returns>A class/record/interface symbol id, or 0 when untypable.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LayerVerdict (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.CallResolver.TCallResolver.SymbolById, DRagLint.Index.CallResolver.TCallResolver.TypeOfBareName, DRagLint.Index.CallResolver.TCallResolver.TypeOfMember</para>
    /// <para>Returns: T</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 23 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeOfBareName"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeOfMember"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function WithEntityType(const ARef: TReference; const AStmts: TArray<TWithStatement>;
      AStmt, AEnt: Integer): Int64;
    /// <summary>The type of the member AName of ATypeId: a property's or field's
    /// declared type, or a certain zero-argument function's return type.</summary>
    /// <param name="ATypeId">The owning type.</param>
    /// <param name="AName">The member name.</param>
    /// <returns>The member's type symbol id, or 0.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.TypeOfBareName (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfInheritedReceiver (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeReceiverThroughWith (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.WithEntityType (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.IsParenlessCallable, DRagLint.Index.CallResolver.SignatureReturnType, DRagLint.Index.CallResolver.TCallResolver.DeclaredTypeId, DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType, DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.CallResolver.TCallResolver.SymbolById</para>
    /// <para>Returns: 0; ResolveTypeNameToSymbol(SignatureReturnType(R.Signature), R.FileId)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.IsParenlessCallable"/>
    /// <seealso cref="DRagLint.Index.CallResolver.SignatureReturnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DeclaredTypeId"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TypeOfMember(ATypeId: Int64; const AName: string): Int64;
    /// <summary>The type of a bare identifier written at ALine/ACol inside
    /// ARef's enclosing routine: a with member, a local or parameter, a member of
    /// the enclosing class, a visible unit-level var, or a type name.</summary>
    /// <param name="ARef">Supplies the file and the enclosing routine.</param>
    /// <param name="ALine">The identifier's line.</param>
    /// <param name="ACol">The identifier's column.</param>
    /// <param name="AName">The identifier.</param>
    /// <returns>A type symbol id, or 0 when unknown or undecided.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.WithEntityType (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.TypeOfMember, DRagLint.Index.CallResolver.TCallResolver.TypeOfOrdinaryName/2, DRagLint.Index.CallResolver.TCallResolver.WithScopeAt, System.SysUtils.SameText/2</para>
    /// <para>Returns: 0; TypeOfMember(LT, AName); ClassId; TypeOfOrdinaryName(ARef, AName)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeOfMember"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeOfOrdinaryName"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.WithScopeAt"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TypeOfBareName(const ARef: TReference; ALine, ACol: Integer; const AName: string): Int64;
    /// <summary>TypeOfBareName's ordinary rungs, once no with target claims the
    /// name: a local or parameter, a member of the enclosing class, a visible
    /// unit-level var, then the name as a type.</summary>
    /// <param name="ARef">Supplies the file and the enclosing routine.</param>
    /// <param name="AName">The identifier.</param>
    /// <returns>A type symbol id, or 0.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.TypeOfBareName (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.TypeOfOrdinaryName/3</para>
    /// <para>Returns: TypeOfOrdinaryName(ARef, AName, Ignored)</para>
    /// <para>Overload 1 of 2</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeOfOrdinaryName"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TypeOfOrdinaryName(const ARef: TReference; const AName: string): Int64; overload;
    /// <summary>Item 4: TypeOfOrdinaryName that also hands back the RAW declared
    /// type text of the value it found (a local's, a member's, the one unit-level
    /// var's), or the name itself when it resolved as a type.</summary>
    /// <param name="ARef">Supplies the file and the enclosing routine.</param>
    /// <param name="AName">The identifier.</param>
    /// <param name="ATypeText">The raw declaration text, '' when nothing was found.</param>
    /// <returns>A type symbol id, or 0.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.TypeOfOrdinaryName/2 (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.TypeHead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.ConstTypeText, DRagLint.Index.CallResolver.TCallResolver.CandInScope, DRagLint.Index.CallResolver.TCallResolver.DeclaredTypeId, DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit, DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.LocalInScopeAt, DRagLint.Index.CallResolver.TCallResolver.LocalTypeText, DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.CallResolver.TypedUnitValue (+7 more)</para>
    /// <para>Returns: ResolveTypeNameToSymbol(AName, ARef.FileId); DeclaredTypeId(ATypeText, M, M.FileId); 0</para>
    /// <para>Overload 2 of 2</para>
    /// <para>Complexity: 13 (cyclomatic, outer body), 44 lines (full implementation)</para>
    /// <para>Reads: FNameToUnitValues</para>
    /// <para>Mutates: ATypeText (out)</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Index.CallResolver.ConstTypeText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.CandInScope"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DeclaredTypeId"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TypeOfOrdinaryName(const ARef: TReference; const AName: string; out ATypeText: string): Int64; overload;
    /// <summary>X2 (resolver 1.14.0-alpha): the declared RETURN type of the
    /// function a receiver names -- `GetCopy.M`, `MakeCopy.M`,
    /// `MakeCopy().M`.</summary>
    /// <param name="ARef">The call or member ref; supplies the file and the
    /// enclosing routine.</param>
    /// <param name="AName">The function name as written, without its argument
    /// list.</param>
    /// <returns>A type symbol id, or 0 when no routine of the name is visible, a
    /// value of the name shadows it, or the visible candidates lack or disagree
    /// on a return type.</returns>
    /// <remarks>
    /// Candidates come from FindParenlessCandidates -- lexical scopes,
    /// the enclosing class chain, then the unit and the interfaces of used units
    /// -- so the shadowing rules are the parenless-call pass's. EVERY candidate
    /// must declare the same return type text, so an overload set types only
    /// when the choice cannot matter. Pinned by
    /// tests\callresolve\DLTester DLT.CR.InterfaceDispatchBind (IF6-IF8,
    /// CLS3-CLS4).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.TypeOfFunctionResult/3</para>
    /// <para>Returns: TypeOfFunctionResult(ARef, AName, Ignored)</para>
    /// <para>Overload 1 of 2</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeOfFunctionResult"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TypeOfFunctionResult(const ARef: TReference; const AName: string): Int64; overload;
    /// <summary>Item 4: TypeOfFunctionResult that also hands back the return
    /// type TEXT every candidate agrees on, even when it resolves to nothing here.</summary>
    /// <param name="ARef">As for the overload without ARetText.</param>
    /// <param name="AName">As for the overload without ARetText.</param>
    /// <param name="ARetText">The agreed return type text, leaf-normalised; ''.</param>
    /// <param name="AParenless">True when AName is used WITHOUT an argument list (a bare receiver `F.M`): the
    /// candidates a parenless read cannot call -- procedures and functions that need an argument -- are dropped first,
    /// so an overload set of one zero-argument function beside procedures types from that function (2.2 X1,
    /// EurekaLog `ELog.Category(..)`). When none is callable every candidate is kept: inside function F a bare `F.X`
    /// names F's Result, typed by F's return type as before. False keeps every candidate (`F(x).M`: the arguments
    /// decide).</param>
    /// <returns>As for the overload without ARetText.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.TypeOfFunctionResult/2 (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.TypeCallHead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.SignatureReturnType, DRagLint.Index.CallResolver.TCallResolver.FindParenlessCandidates, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.LibraryOracle.NormalizeTypeLeaf, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.SameText/2</para>
    /// <para>Returns: 0; TypeId</para>
    /// <para>Overload 2 of 2</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 41 lines (full implementation)</para>
    /// <para>Mutates: ARetText (out)</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Index.CallResolver.SignatureReturnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FindParenlessCandidates"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.NormalizeTypeLeaf"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TypeOfFunctionResult(const ARef: TReference; const AName: string; out ARetText: string;
      AParenless: Boolean = False): Int64; overload;
    /// <summary>2.2 X6 (d): when every candidate in AMatches is an own-unit `overload` routine that a parenless
    /// read cannot call, replaces them with the used units' interface `overload` routines of the name that can
    /// (a zero-argument function); otherwise leaves AMatches untouched.</summary>
    /// <param name="ARef">The parenless receiver ref (its file decides own unit and uses scope).</param>
    /// <param name="AMatches">The candidate set FindParenlessCandidates returned; not empty.</param>
    procedure AddCrossUnitParenlessOverloads(const ARef: TReference; AMatches: TList<TSymbol>);
    /// <summary>X2: True when ancestor AAncestor is an INTERFACE named in the
    /// heritage of AOwnerId and AOwnerId is not itself an interface.</summary>
    /// <param name="AOwnerId">The type whose ancestors are walked.</param>
    /// <param name="AAncestor">A resolved ancestor row of AOwnerId.</param>
    /// <returns>True for an implemented interface of a class or record.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.SymbolById</para>
    /// <para>Returns: (AAncestor.SymbolId &gt; 0) and (SymbolById(AAncestor.SymbolId).Kind = skInterface)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsImplementedInterface(AOwnerId: Int64; const AAncestor: TTypeAncestor): Boolean;
    /// <summary>What ATypeId declares under AName, nearest declaring level first.</summary>
    /// <param name="ATypeId">A with target's type.</param>
    /// <param name="AName">The bare name.</param>
    /// <param name="ARefFileId">The referencing file, for member visibility.</param>
    /// <returns>See TWithMemberKind.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LayerVerdict (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.IsFloorMember, DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.CallResolver.TCallResolver.LevelMemberKind, DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType, DRagLint.Index.CallResolver.TCallResolver.SymbolById</para>
    /// <para>Returns: LevelMemberKind(ATypeId, AName, ARefFileId); LevelMemberKind(A.SymbolId, AName, ARefFileId); wmRoutine; wmUnknown</para>
    /// <seealso cref="DRagLint.Index.CallResolver.IsFloorMember"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LevelMemberKind"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function WithMemberKind(ATypeId: Int64; const AName: string; ARefFileId: Int64): TWithMemberKind;
    /// <summary>What ONE declaring level -- a type or one of its ancestors --
    /// declares under AName, visibility from ARefFileId included.</summary>
    /// <param name="ALevelId">The type symbol whose direct children are read.</param>
    /// <param name="AName">The bare name.</param>
    /// <param name="ARefFileId">The referencing file.</param>
    /// <returns>wmNone when the level does not declare the name.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.WithMemberKind (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.ChildrenOf, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.StrUtils.ContainsText, System.SysUtils.SameText/2</para>
    /// <para>Returns: wmUnknown; wmValue; wmRoutine; wmOther; wmNone</para>
    /// <para>Complexity: 15 (cyclomatic, outer body), 34 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ChildrenOf"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.StrUtils.ContainsText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LevelMemberKind(ALevelId: Int64; const AName: string; ARefFileId: Int64): TWithMemberKind;
    /// <summary>True when every ancestor of ATypeId is resolved in this index,
    /// TObject / IInterface excepted, so a name missing from it is missing.</summary>
    /// <param name="ATypeId">A with target's type.</param>
    /// <returns>True for a complete surface.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LayerVerdict (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.LibraryOracle.IsRootAncestorName, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Returns: True; False</para>
    /// <para>Reads: FWith</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.IsRootAncestorName"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SurfaceComplete(ATypeId: Int64): Boolean;
    /// <summary>WITH-SELF-PROP: the library's word on a name the indexed surface of
    /// ATypeId lacks, when that surface leaves this index.</summary>
    /// <param name="ATypeId">A with target's type, its surface incomplete here.</param>
    /// <param name="AName">The bare name.</param>
    /// <returns>True when TLibraryOracle.MemberProvablyAbsent holds for EVERY ancestor this
    /// index did not resolve (TObject / IInterface excepted); then the target cannot supply
    /// the name, and it falls through to Self and the outer scopes.</returns>
    /// <remarks>
    /// False with no library store: an ancestor outside every index may declare
    /// anything, and a wrong fall-through is the `with` hiding bug itself. Pinned by
    /// DLTester DLT.T3s11.WithSelfProp.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LayerVerdict (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.LibraryOracle.IsRootAncestorName, DRagLint.Index.LibraryOracle.TLibraryOracle.MemberProvablyAbsent</para>
    /// <para>Returns: True; FOracle.MemberProvablyAbsent(A.Name, AName, FStore)</para>
    /// <para>Reads: FStore, FOracle</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.IsRootAncestorName"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.MemberProvablyAbsent"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LibraryProvesAbsent(ATypeId: Int64; const AName: string): Boolean;
    /// <summary>The with scope's verdict on the bare name AName written at
    /// ALine/ACol of ARef's file: targets innermost first, and within one
    /// statement the LAST-listed entity first, exactly as Delphi binds.</summary>
    /// <param name="ARef">Supplies the file and the enclosing routine.</param>
    /// <param name="ALine">The name's line.</param>
    /// <param name="ACol">The name's column.</param>
    /// <param name="AName">The bare name.</param>
    /// <param name="ALayerType">Out: the winning target's type for wvMember.</param>
    /// <param name="AKind">Out: what that target declares under AName.</param>
    /// <returns>See TWithVerdict.</returns>
    /// <exception cref="EInOutError"><!-- drag-lint:auto exc -->via DRagLint.Index.CallResolver.TCallResolver.WithStatementsOf: with scope: the parse produced no tree</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BareCallInNearScopes (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.RefStaticType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveBareMemberRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveBareValueRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveEnumValueRead (DRagLint.Index.CallResolver.pas) (+7 more)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.PosAtOrBefore, DRagLint.Index.CallResolver.TCallResolver.FileIsStale, DRagLint.Index.CallResolver.TCallResolver.LayerVerdict, DRagLint.Index.CallResolver.TCallResolver.WithStatementsOf</para>
    /// <para>Returns: wvNone; LayerVerdict(ARef, Stmts, I, J, AName, ALayerType, AKind)</para>
    /// <para>Complexity: 16 (cyclomatic, outer body), 38 lines (full implementation)</para>
    /// <para>Mutates: ALayerType (out), AKind (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.PosAtOrBefore"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileIsStale"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LayerVerdict"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.WithStatementsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function WithScopeAt(const ARef: TReference; ALine, ACol: Integer; const AName: string;
      out ALayerType: Int64; out AKind: TWithMemberKind): TWithVerdict;
    /// <summary>One with layer's verdict on AName: its target untypable or the
    /// answer unknowable (undecided), the name its member (member), or absent
    /// from a COMPLETE surface (none -- the next layer out is asked).</summary>
    /// <param name="ARef">Supplies the file and the enclosing routine.</param>
    /// <param name="AStmts">The file's statements.</param>
    /// <param name="AStmt">The statement.</param>
    /// <param name="AEnt">The entity -- the layer.</param>
    /// <param name="AName">The bare name.</param>
    /// <param name="ALayerType">Out: the layer's type for wvMember, else 0.</param>
    /// <param name="AKind">Out: what the layer declares under AName.</param>
    /// <returns>See TWithVerdict.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.WithScopeAt (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.LibraryProvesAbsent, DRagLint.Index.CallResolver.TCallResolver.SurfaceComplete, DRagLint.Index.CallResolver.TCallResolver.WithEntityType, DRagLint.Index.CallResolver.TCallResolver.WithMemberKind</para>
    /// <para>Returns: wvUndecided; wvMember; if SurfaceComplete(LT) or LibraryProvesAbsent(LT, AName) then wvNone</para>
    /// <para>Mutates: ALayerType (out), AKind (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LibraryProvesAbsent"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SurfaceComplete"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.WithEntityType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.WithMemberKind"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LayerVerdict(const ARef: TReference; const AStmts: TArray<TWithStatement>;
      AStmt, AEnt: Integer; const AName: string; out ALayerType: Int64;
      out AKind: TWithMemberKind): TWithVerdict;
    /// <summary>TypeReceiver's with rung: a receiver whose LEADING identifier a
    /// with target supplies is typed through that target's members.</summary>
    /// <param name="ACallRef">The call or member-access ref.</param>
    /// <param name="AReceiverExpr">The receiver text, e.g. 'Inner' or 'A.B'.</param>
    /// <param name="AHandled">Out: True when the with scope decided the
    /// receiver (typed or undecided) and the ordinary rungs must not run.</param>
    /// <returns>The receiver type, or 0.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.InitResultText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InlineInitCallType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InlineInitHeadIsValue (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LibraryFunctionResultText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore (DRagLint.Index.CallResolver.pas) (+1 more)</para>
    /// <para>Calls: Copy, DRagLint.Index.CallResolver.IsIdentChain, DRagLint.Index.CallResolver.IsOneParenGroup, DRagLint.Index.CallResolver.TCallResolver.TypeOfMember, DRagLint.Index.CallResolver.TCallResolver.WithScopeAt, Pos, System.SysUtils.SameText/2, System.SysUtils.Trim, System.SysUtils.TStringHelper.LastIndexOf/1, System.SysUtils.TStringHelper.Split/1, System.SysUtils.TStringHelper.StartsWith/1</para>
    /// <para>Complexity: 17 (cyclomatic, outer body), 44 lines (full implementation)</para>
    /// <para>Reads: FWith</para>
    /// <para>Mutates: AHandled (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.IsIdentChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.IsOneParenGroup"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeOfMember"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.WithScopeAt"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TypeReceiverThroughWith(const ACallRef: TReference; const AReceiverExpr: string;
      out AHandled: Boolean): Int64;
    /// <summary>ResolveOne's two NEAREST rungs for a BARE call: the with scope
    /// (a routine member of the innermost target that declares the name,
    /// certain only), then the lexical chain of nested routines.</summary>
    /// <param name="ACallRef">The bare call ref.</param>
    /// <param name="AArgCount">The call site's argument count.</param>
    /// <param name="AArgsKnown">False when the site could not be read.</param>
    /// <param name="AEdge">Receives target, confidence and receiver type on a
    /// binding; untouched otherwise.</param>
    /// <returns>True when either rung DECIDED the call -- bound, or (the with
    /// scope only) declined for an undecided target, a non-routine member or
    /// an overload tie -- so no farther rung may run for it; False when neither
    /// claims the name.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.LookupInLexicalScopes, DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType, DRagLint.Index.CallResolver.TCallResolver.WithScopeAt</para>
    /// <para>Returns: True; False; Target &gt; 0</para>
    /// <para>Reads: FWith</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupInLexicalScopes"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.WithScopeAt"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BareCallInNearScopes(const ACallRef: TReference; AArgCount: Integer;
      AArgsKnown: Boolean; var AEdge: TCallEdge): Boolean;
    /// <summary>1.68 EXT168-PARSE2 (P2-2): the ROUTINE-LOCAL type a bare one-argument call
    /// `PLocBytes(@X)` names -- a hard cast to a type the enclosing routine (or a routine it is
    /// nested in) declares, the MStreams.pas `PDoubleBytes(AMemory).B[8]` shape.</summary>
    /// <param name="ACallRef">The bare call ref; EnclosingSymbolId and NameText are consulted.</param>
    /// <returns>The local type's symbol id; 0 when no routine on the lexical chain declares the
    /// name as a type.</returns>
    /// <remarks>
    /// The NEAREST routine level that declares the name decides, as the compiler's scoping does:
    /// a type there (record, type alias / pointer / array, interface, class -- RefStaticType's cast kinds)
    /// answers it; any other declaration of the name there (a local, a parameter, a const, a
    /// nested routine, an enum, a class reference) answers 0, and so do two type declarations of the name in one
    /// routine (conditional twins: absence beats a guess). The walk climbs only while the parent
    /// is itself a routine -- a class, record or unit ends it (unit-level types are not this
    /// rung's). Enums are left to the enum-cast stream, which clears and rebinds every call ref
    /// bound to an enum. ResolveOne runs this after BareCallInNearScopes, so a with member or a
    /// nested routine of the name has already won.
    /// Not thread-safe: the pass's one resolver, one thread.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.ChildrenOf, DRagLint.Index.CallResolver.TCallResolver.SymbolById, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.SameText/2</para>
    /// <para>Returns: 0</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 30 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ChildrenOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LocalCastTypeAt(const ACallRef: TReference): Int64;
    /// <summary>1.69 EXT169-RES-A (HARDCAST-TYPE): the UNIT-LEVEL or imported project type a bare
    /// one-argument call `TShape(pObj)` names -- the hard cast LocalCastTypeAt leaves to the unit.</summary>
    /// <param name="ACallRef">The bare call ref; FileId, EnclosingSymbolId and NameText are consulted.</param>
    /// <returns>The type's symbol id (record, alias / pointer / array, interface, class); 0 when a routine on
    /// the lexical chain, the enclosing class chain, a project routine of the name or a with scope could own
    /// the name, or the name resolves to no such type (enums stay the enum-cast stream's).</returns>
    /// <remarks>Run by ResolveOne after LocalCastTypeAt, same rung. Not thread-safe: the pass's one resolver.</remarks>
    function UnitCastTypeAt(const ACallRef: TReference): Int64;
    /// <summary>True when ATypeText names a PROCEDURAL type: written inline
    /// (`function: Integer`, `reference to ...`, `TFunc&lt;...&gt;`), or a type
    /// alias in this index whose declaration is one.</summary>
    /// <param name="ATypeText">A stored declaration's type text.</param>
    /// <param name="AFileId">The file whose scope the type name is resolved in.</param>
    /// <returns>True for a procedural type; False for any other or unknown type.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BindProceduralSlot (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.CalleeTakesProcedural (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ParenlessIsProcValue (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.IsProceduralText, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.CallResolver.TCallResolver.SymbolById, System.SysUtils.Trim</para>
    /// <para>Returns: IsProceduralText(ATypeText); (S.Kind = skTypeAlias) and IsProceduralText(S.Signature)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.IsProceduralText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsProceduralTypeText(const ATypeText: string; AFileId: Int64): Boolean;
    /// <summary>The declared type text of the target of `ALhs :=` on ALine: a
    /// local, parameter, `Result`, class member, unit-level var, or a member of a
    /// typed receiver. '' when it cannot be typed.</summary>
    /// <param name="ARef">The read ref on the assignment's right side.</param>
    /// <param name="ALine">The site's text up to the ref -- since 1.8.0 possibly several
    /// source lines joined (D16c); ALhs is a prefix of it.</param>
    /// <param name="ALhs">ALine up to (not including) the `:=`.</param>
    /// <returns>The type text, or ''.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.GetItem</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ParenlessIsProcValue (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.CallResolver.ExtractReceiverExpr, DRagLint.Index.CallResolver.IsIdentPart, DRagLint.Index.CallResolver.IsIdentStart, DRagLint.Index.CallResolver.TCallResolver.CandInScope, DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit, DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.LexicalParenlessLookup, DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType, DRagLint.Index.CallResolver.TCallResolver.LookupUnitQualifiedValue (+12 more)</para>
    /// <para>Returns: ''; LookupMemberOnType(ClassId, Leaf).Signature; SymbolById(VarId).Signature; ResultTypeAt(ARef, AnonDeclined); S.Signature</para>
    /// <para>Complexity: 19 (cyclomatic, outer body), 62 lines (full implementation)</para>
    /// <para>Reads: FNameToUnitValues</para>
    /// <seealso cref="DRagLint.Index.CallResolver.ExtractReceiverExpr"/>
    /// <seealso cref="DRagLint.Index.CallResolver.IsIdentPart"/>
    /// <seealso cref="DRagLint.Index.CallResolver.IsIdentStart"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.CandInScope"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DeclInRefUnit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AssignedTypeText(const ARef: TReference; const ALine, ALhs: string): string;
    /// <summary>True when the routine called at AOpenCol's `(` declares a
    /// procedural parameter at AArgIndex, in ANY of its visible candidates.</summary>
    /// <param name="ARef">The read ref standing as that whole argument.</param>
    /// <param name="ALine">The site's text up to the ref (several lines joined since
    /// 1.8.0, D16c); AOpenCol is a column in it.</param>
    /// <param name="AOpenCol">1-based column of the argument list's `(`.</param>
    /// <param name="AArgIndex">0-based argument position of the ref.</param>
    /// <param name="AResultType">The parenless target's return type; a
    /// parameter of exactly that type takes the CALL's result.</param>
    /// <returns>True when the argument may be a procedure value.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ParenlessIsProcValue (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.CallResolver.ExtractReceiverExpr, DRagLint.Index.CallResolver.IsIdentPart, DRagLint.Index.CallResolver.IsIdentStart, DRagLint.Index.CallResolver.ParamTypeAt, DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain, DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines, DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.IsProceduralTypeText, DRagLint.Index.CallResolver.TCallResolver.LexicalParenlessLookup (+8 more)</para>
    /// <para>Returns: False; True</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 46 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.ExtractReceiverExpr"/>
    /// <seealso cref="DRagLint.Index.CallResolver.IsIdentPart"/>
    /// <seealso cref="DRagLint.Index.CallResolver.IsIdentStart"/>
    /// <seealso cref="DRagLint.Index.CallResolver.ParamTypeAt"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CalleeTakesProcedural(const ARef: TReference; const ALine: string;
      AOpenCol, AArgIndex: Integer; const AResultType: string): Boolean;
    /// <summary>True when the site hands the routine over as a VALUE rather than
    /// calling it: `@Name`, or Name as the whole right side of an assignment /
    /// a whole argument whose declared type is procedural.</summary>
    /// <param name="ARef">The candidate read ref.</param>
    /// <param name="ALines">Its source file. The text before and after the name
    /// is read ACROSS lines (D16c): an argument list or an assignment split over
    /// several lines is one site, and reading only the ref's own line made
    /// `RegisterGen(` + newline + `NextId)` look like no argument at all.</param>
    /// <param name="AReceiver">'' or 'Self'.</param>
    /// <param name="AResultType">The target's return type text.</param>
    /// <returns>True when the read is (or may be) a procedure value.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveParenlessRead (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.CallResolver.EndsStatement, DRagLint.Index.CallResolver.FindArgumentListOpen, DRagLint.Index.CallResolver.StripLineComment, DRagLint.Index.CallResolver.TCallResolver.AssignedTypeText, DRagLint.Index.CallResolver.TCallResolver.CalleeTakesProcedural, DRagLint.Index.CallResolver.TCallResolver.IsProceduralTypeText, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.StrUtils.EndsStr (+6 more)</para>
    /// <para>Returns: True; (LhsType &lt;&gt; '') and not SameText(LhsType, AResultType); WholeArg and FindArgumentListOpen(Before, OpenCol, ArgIndex)</para>
    /// <para>Complexity: 20 (cyclomatic, outer body), 65 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.EndsStatement"/>
    /// <seealso cref="DRagLint.Index.CallResolver.FindArgumentListOpen"/>
    /// <seealso cref="DRagLint.Index.CallResolver.StripLineComment"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AssignedTypeText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.CalleeTakesProcedural"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ParenlessIsProcValue(const ARef: TReference; ALines: TStringList; const AReceiver,
      AResultType: string): Boolean;
    /// <summary>The shared first step of the two `read` passes that read the
    /// site's text: the ref's source lines and the receiver written before it.</summary>
    /// <param name="ARef">The candidate read ref.</param>
    /// <param name="ALines">Out: the ref's file lines (nil when unreadable).</param>
    /// <param name="AReceiver">Out: the receiver text, '' for a bare name.</param>
    /// <returns>'' when the site can be judged; 'unreadable' for a missing or
    /// STALE line (a guess, not a fact); 'qualified' for a receiver other
    /// than Self (a member-access the main stream owns).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LookupTypeName (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveBareMemberRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveBareValueRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryTypeUse (DRagLint.Index.CallResolver.pas) (+1 more)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.ExtractReceiverExpr, DRagLint.Index.CallResolver.TCallResolver.FileIsStale, DRagLint.Index.CallResolver.TCallResolver.LinesOf, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.SysUtils.SameText/2</para>
    /// <para>Returns: ''; 'unreadable'; 'qualified'</para>
    /// <para>Mutates: AReceiver (out), ALines (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.ExtractReceiverExpr"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileIsStale"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LinesOf"/>
    /// <seealso cref="System.Classes.TStrings.Get"/>
    /// <seealso cref="System.Classes.TStrings.GetCount"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BareReadSite(const ARef: TReference; out ALines: TStringList;
      out AReceiver: string): string;
    /// <summary>Counts one outcome of ResolveParenlessRead into FParenlessStats.</summary>
    /// <param name="AReason">'' for a binding, else the decline reason.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveParenlessRead (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Reads: FParenlessStats</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure TallyParenless(const AReason: string);

    { ---- 2026-09-23: ENG-16 and D13 (resolver 1.8.0-alpha). ---- }

    /// <summary>Rung 4b (ENG-16): the routine a UNIT-QUALIFIED call names --
    /// `Pipes.Commands.DispatchCommand(...)`, `uHelp.DoIt`.</summary>
    /// <param name="ACallRef">The call or member-access ref; FileId, NameText
    /// and EnclosingSymbolId are consulted.</param>
    /// <param name="AReceiver">The receiver text verbatim, dotted unit names
    /// included; '' answers 0.</param>
    /// <param name="AReceiverTypeId">What receiver typing answered for it; any
    /// value but 0 answers 0 -- a receiver that typed is a value, not a unit.</param>
    /// <param name="AArgCount">Arguments counted at the site.</param>
    /// <param name="AArgsKnown">False when the count could not be taken.</param>
    /// <param name="AConfidence">OUT: 'certain' or 'ambiguous', as PickFromMatches.</param>
    /// <returns>The routine id, or 0 when the receiver's first segment names a
    /// nearer value (a local, parameter or class member spelled like the unit),
    /// an enclosing `with` target owns or may own that segment (WithScopeAt
    /// answers anything but wvNone), the receiver names no unit or two, or that
    /// unit declares no visible routine of the name.</returns>
    /// <remarks>
    /// Visible means the unit's INTERFACE, or either section when the
    /// unit is the calling file itself -- the rule rung 3c applies to `Unit.value`.
    /// An overload set is narrowed by arity exactly as the bare-call rung does.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.PickFromMatches, DRagLint.Index.CallResolver.TCallResolver.UnitFileOfDecl, DRagLint.Index.CallResolver.TCallResolver.UnshadowedUnitFile, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Returns: 0; PickFromMatches(Matches, AArgCount, AArgsKnown, AConfidence)</para>
    /// <para>Reads: FNameToRoutines</para>
    /// <para>Mutates: AConfidence (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.PickFromMatches"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.UnitFileOfDecl"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.UnshadowedUnitFile"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LookupUnitQualifiedRoutine(const ACallRef: TReference; const AReceiver: string;
      AReceiverTypeId: Int64; AArgCount: Integer; AArgsKnown: Boolean; out AConfidence: string): Int64;

    { ---- 2026-09-24: D22 (resolver 1.9.0-alpha). ---- }

    /// <summary>The file of the unit a qualified receiver names, provided
    /// nothing nearer than that unit claims the receiver's first segment -- the
    /// shared gate of rung 3c's unit branch, rung 3d and rung 4b.</summary>
    /// <param name="ARef">The ref; FileId, StartLine, StartCol and
    /// EnclosingSymbolId are consulted.</param>
    /// <param name="AReceiver">The receiver text verbatim, dotted unit names
    /// included.</param>
    /// <returns>The unit's file id, or 0 when the first segment names a nearer
    /// value (a local, parameter or class member spelled like the unit), an
    /// enclosing `with` target owns or may own it, or the receiver names no unit
    /// or two.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// Does NOT test receiver typing: the callers do, first, because a
    /// receiver that typed is a value and never reaches a unit rung. Unit
    /// lookups are cached in FUnitFileOf for the pass.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LookupUnitQualifiedRoutine (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LookupUnitQualifiedValue (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.QualifiedValueTarget (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.LexicalScopeDeclaresValue, DRagLint.Index.CallResolver.TCallResolver.UnitLevelValueVisible, DRagLint.Index.CallResolver.TCallResolver.UnitNameToFileId, DRagLint.Index.CallResolver.TCallResolver.WithScopeAt, Pos, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1, System.SysUtils.TStringHelper.Contains/1</para>
    /// <para>Returns: 0; UnitNameToFileId(AReceiver)</para>
    /// <para>Reads: FUnitFileOf</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LexicalScopeDeclaresValue"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.UnitLevelValueVisible"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.UnitNameToFileId"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.WithScopeAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnshadowedUnitFile(const ARef: TReference; const AReceiver: string): Int64;
    /// <summary>Rung 3d (D22): the unit-level var or const a UNIT-QUALIFIED
    /// member-access names -- `uStyles.SkipRefresh`, read or written.</summary>
    /// <param name="ARef">The member-access ref.</param>
    /// <param name="AReceiver">The receiver text verbatim; '' answers 0.</param>
    /// <param name="AReceiverTypeId">What receiver typing answered; any value
    /// but 0 answers 0 -- a receiver that typed is a value, not a unit.</param>
    /// <returns>The declaration's symbol id, or 0 when UnshadowedUnitFile
    /// declines or when not exactly ONE unit-level var/const of the name is
    /// visible in that unit.</returns>
    /// <remarks>
    /// Visible means the unit's INTERFACE, or either section when the
    /// unit is the referencing file itself -- the rule of rungs 3c and 4b. The
    /// candidates are FNameToUnitValues (GetUnitLevelValueDecls): consts and
    /// vars parented directly by a unit, so class constants and record fields
    /// are never candidates.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AssignedTypeText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.QualifiedValueTarget (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.UnitFileOfDecl, DRagLint.Index.CallResolver.TCallResolver.UnshadowedUnitFile, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Returns: 0; Found</para>
    /// <para>Reads: FNameToUnitValues</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.UnitFileOfDecl"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.UnshadowedUnitFile"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LookupUnitQualifiedValue(const ARef: TReference; const AReceiver: string;
      AReceiverTypeId: Int64): Int64;
    /// <summary>Rungs 3c and 3d of ResolveOne: the VALUE a qualified
    /// member-access names -- an enum value through its enum type or unit
    /// (3c), else a unit-level var/const through its unit (3d).</summary>
    /// <param name="ACallRef">The member-access ref.</param>
    /// <param name="AReceiver">The receiver text verbatim; the caller has
    /// already refused ''.</param>
    /// <param name="AReceiverTypeId">What receiver typing answered: an enum
    /// type for `TEnum.value`, 0 for a unit receiver.</param>
    /// <returns>The enum_value, var or const symbol id, or 0 when neither
    /// rung binds -- including when a nearer value (a local spelled like the
    /// unit, a `with` target) claims a unit receiver, for BOTH rungs.</returns>
    /// <remarks>
    /// Counts a 3c binding into FEnumStats.Bound and a 3d binding into
    /// FUnitValueBound -- never both, because a unit var is not an enum value.
    /// A third counter, FEnumUnitGateDeclined, is moved by rung 3c alone: the
    /// name is a known enum value, the receiver names one unit, and
    /// UnshadowedUnitFile still declined it (a nearer value or a `with` target
    /// claims the receiver) -- the only trace such a decline leaves. Rung 3d's
    /// own gate declines are not counted.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.CollapseIdenticalEnumCopies, DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind, DRagLint.Index.CallResolver.TCallResolver.LookupUnitQualifiedValue, DRagLint.Index.CallResolver.TCallResolver.SymbolById, DRagLint.Index.CallResolver.TCallResolver.UnitNameToFileId, DRagLint.Index.CallResolver.TCallResolver.UnshadowedUnitFile, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Returns: 0; FindChildOfKind(AReceiverTypeId, ACallRef.NameText, [skEnumValue], False).Id; InUnit[0].Id; FindChildOfKind(AReceiverTypeId, ACallRef.NameText, [skConstDecl], True).Id; LookupUnitQualifiedValue(ACallRef, AReceiver, AReceiverTypeId)</para>
    /// <para>Complexity: 18 (cyclomatic, outer body), 55 lines (full implementation)</para>
    /// <para>Reads: FNameToEnumValues, FEnumStats   Writes: FEnumUnitGateDeclined, FUnitValueBound</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.CollapseIdenticalEnumCopies"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupUnitQualifiedValue"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.UnitNameToFileId"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function QualifiedValueTarget(const ACallRef: TReference; const AReceiver: string;
      AReceiverTypeId: Int64): Int64;
    /// <summary>The TWriteScope of AEnclosingSymbolId, built on first use and
    /// cached for the rest of the pass.</summary>
    /// <param name="AEnclosingSymbolId">A ref's enclosing symbol; 0 gives an
    /// empty scope.</param>
    /// <returns>The routine chain, the enclosing functions' names, the class
    /// chain and the routine's first line.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveBareValueRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveWriteRef (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors, DRagLint.Index.CallResolver.TCallResolver.SymbolById, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1</para>
    /// <para>Returns: Default(TWriteScope)</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 34 lines (full implementation)</para>
    /// <para>Reads: FCurHost, FWriteScopes, FStore</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function WriteScopeOf(AEnclosingSymbolId: Int64): TWriteScope;
    /// <summary>The routine and class rungs of a bare write: the nearest
    /// lexical level, then the enclosing function names, then the class chain
    /// nearest first.</summary>
    /// <param name="AScope">The write's enclosing scope.</param>
    /// <param name="AName">The identifier as written.</param>
    /// <param name="AFileId">The file of the site.</param>
    /// <param name="ALine">The site's line.</param>
    /// <param name="ACol">The site's column.</param>
    /// <param name="AReason">OUT: '' when bound or when nothing here declares
    /// the name (the unit rung decides then); 'routine', 'own-name' or
    /// 'ambiguous' for a decline.</param>
    /// <returns>The local / parameter / const / var / field / property id, or 0.</returns>
    /// <remarks>
    /// Review 2026-10-23: a level may hold several value declarations
    /// of the name (`for var i` twice). The NEAREST one at or before the site
    /// whose scope covers it answers (LocalScopeCovers); when none covers it
    /// the level declines 'ambiguous' rather than fall back to the first.
    /// 1.67 EXT-CATCH UBA-1: unless the site lies inside the declaration of every one of them
    /// (inline `var X := ...X...`, a `for var` header): the level is looked past.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveWriteRef (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.ScopeWriteTarget/7</para>
    /// <para>Returns: ScopeWriteTarget(AScope, AName, AFileId, ALine, ACol, AReason, Pending)</para>
    /// <para>Overload 1 of 2</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ScopeWriteTarget"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ScopeWriteTarget(const AScope: TWriteScope; const AName: string;
      AFileId: Int64; ALine, ACol: Integer; out AReason: string): Int64; overload;
    /// <summary>1.67 EXT-CATCH UBA-1: ScopeWriteTarget, also naming the levels it looked past.</summary>
    /// <param name="AScope">As for the other overload.</param>
    /// <param name="AName">As for the other overload.</param>
    /// <param name="AFileId">As for the other overload.</param>
    /// <param name="ALine">As for the other overload.</param>
    /// <param name="ACol">As for the other overload.</param>
    /// <param name="AReason">As for the other overload.</param>
    /// <param name="APendingLevels">OUT: the lexical levels whose only value declarations of the
    /// name are inline `var`s the site lies inside of (LocalScopeCovers' APending): such a level
    /// does not declare the name at the site, so the walk goes on outwards.</param>
    /// <returns>As for the other overload.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveBareValueRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ScopeWriteTarget/6 (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.InsertNearestFirst, DRagLint.Index.CallResolver.TCallResolver.ChildrenOf, DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind, DRagLint.Index.CallResolver.TCallResolver.LocalScopeCovers/5, Pos, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Returns: 0</para>
    /// <para>Overload 2 of 2</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 72 lines (full implementation)</para>
    /// <para>Mutates: AReason (out), APendingLevels (out)</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Index.CallResolver.InsertNearestFirst"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ChildrenOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LocalScopeCovers"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ScopeWriteTarget(const AScope: TWriteScope; const AName: string;
      AFileId: Int64; ALine, ACol: Integer; out AReason: string; out APendingLevels: TArray<Int64>): Int64; overload;
    /// <summary>The unit rung of a bare write: the unit-level var/const named
    /// ALc declared in ARefFileId itself or, when it declares nothing of that
    /// name, in the interface of a unit it uses.</summary>
    /// <param name="ARefFileId">The writing file.</param>
    /// <param name="ALc">The lowercased identifier.</param>
    /// <param name="AReason">OUT: '' on a binding, else 'ambiguous' |
    /// 'routine' | 'not-found'.</param>
    /// <returns>The declaration's id, or 0.</returns>
    /// <remarks>
    /// A rung ANSWERS when anything of the name lives there: exactly one
    /// value and nothing else binds; two values, or a value beside a routine /
    /// type / enum value, is 'ambiguous'; only non-values is 'routine'.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveBareValueRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveWriteRef (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: CandInScope, DeclInRefUnit, DRagLint.Index.CallResolver.TCallResolver.UnitScopeWriteTarget.OnRung, DRagLint.Index.CallResolver.TCallResolver.UnitScopeWriteTarget.OthersOnRung, SameText, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator</para>
    /// <para>Returns: 0; Found</para>
    /// <para>Reads: FNameToUnitValues</para>
    /// <para>Mutates: AReason (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.UnitScopeWriteTarget.OnRung"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.UnitScopeWriteTarget.OthersOnRung"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnitScopeWriteTarget(ARefFileId: Int64; const ALc: string; out AReason: string): Int64;
    /// <summary>Counts one outcome of ResolveWriteRef into FWriteStats.</summary>
    /// <param name="AReason">'' for a binding, else the decline reason.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveWriteRef (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Reads: FWriteStats</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure TallyWrite(const AReason: string);
  public
    { Probes AFileId (reading + caching it if not already read) and reports
      whether its on-disk content still matches what the index recorded. Called
      by ResolveCallTargets BEFORE it deletes anything, so a stale file's
      existing call edges and receivers can be excluded from both the delete and
      the resolve stream rather than rebuilt from source that no longer lines up.
      See LinesOf and INBOX-whole-db-resolve-degrades-a-stale-index. }
    /// <summary><!-- drag-lint:auto sum -->Probes AFileId (reading + caching it if not
    /// already read) and reports whether its on-disk content still matches what the index
    /// recorded. Called by ResolveCallTargets BEFORE it deletes anything, so a stale
    /// file's existing call edges and receivers can be excluded from both the delete and
    /// the resolve stream rather than rebuilt from source that no longer lines up. See
    /// LinesOf and INBOX-whole-db-resolve-degrades-a-stale-index.</summary>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: FileIsStale(AFileId).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveCallTargets (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.FileIsStale, DRagLint.Index.CallResolver.TCallResolver.LinesOf</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileIsStale"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LinesOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FileIsStaleProbe(AFileId: Int64): Boolean;

    /// <summary>Builds the whole-DB name/scope maps from AStore. Call once.</summary>
    /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
    /// <param name="AExtraStores">v21: other open indexes -- in practice the
    /// platform LIBRARY db -- consulted ONLY when the primary store cannot
    /// resolve a type. Their symbol ids are meaningless here (ids are per-DB),
    /// so a hit is recorded as a qualified NAME on the ref
    /// (refs.external_target), never as a call_edges row.</param>
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveCallTargets (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.GetProjectCopies, DRagLint.Core.Interfaces.ISymbolStore.HasProjectCopies, DRagLint.Index.CallResolver.TCallResolver.BuildMaps, DRagLint.Index.LibraryOracle.TLibraryOracle.Create, DRagLint.Index.LibraryOracle.TLibraryOracle.SetShadow, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TObjectDictionary.Create/2, System.SysUtils.GetEnvironmentVariable</para>
    /// <para>constructor</para>
    /// <para>Reads: FWith, FRows, FOracle, FCopyFiles   Writes: FProfileOn, FForInIntrinsicOff, FStore, FExtraStores, FNameToCands, FNameToRoutines, FNameToEnumValues, FNameToUnitValues (+29 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetProjectCopies"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.HasProjectCopies"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.BuildMaps"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.Create"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.SetShadow"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const AStore: ISymbolStore;
      const AExtraStores: TArray<ISymbolStore> = nil);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FKeptRefs, FLibTypeHelpers, FFileUses, FDeclFileUses, FOracle, FRows, FWith, FLineCache (+19 more)   Writes: FStore</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;

    /// <summary>Resolve one call-site ref to a call edge. RefId is copied from
    /// ACallRef; TargetSymbolId=0 means NO edge (unresolved / unhandled shape).
    /// ReceiverTypeSymbolId is set whenever the receiver type resolved (even if
    /// the method was not found on it); Confidence is 'certain' | 'ambiguous'
    /// (only meaningful when TargetSymbolId>0).</summary>
    /// <param name="ACallRef"><!-- drag-lint:auto type -->const TReference</param>
    /// <returns><!-- drag-lint:auto -->TCallEdge -- Observed: Default(TCallEdge);
    /// ResolveOne(AsCall).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveOneWithReason (DRagLint.Index.CallResolver.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveCallTargets (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Model.IsForInImplicitSite/4, DRagLint.Index.CallResolver.CountCallArgs, DRagLint.Index.CallResolver.DotQualifiedName, DRagLint.Index.CallResolver.ExtractReceiverExpr, DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall, DRagLint.Index.CallResolver.TCallResolver.AdoptCopyAnswer, DRagLint.Index.CallResolver.TCallResolver.BareCallInNearScopes, DRagLint.Index.CallResolver.TCallResolver.BindExternally, DRagLint.Index.CallResolver.TCallResolver.BindProceduralSlot (+27 more)</para>
    /// <para>Complexity: 74 (cyclomatic, outer body), 381 lines (full implementation)</para>
    /// <para>Reads: FReceiverStats, FUnitValueBound, FOracle   Writes: FSiteLines, FSiteShapesState, FSiteRef, FSiteArgCount, FAddressEdges</para>
    /// <para>Pure</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.Core.Model.IsForInImplicitSite"/>
    /// <seealso cref="DRagLint.Index.CallResolver.CountCallArgs"/>
    /// <seealso cref="DRagLint.Index.CallResolver.DotQualifiedName"/>
    /// <seealso cref="DRagLint.Index.CallResolver.ExtractReceiverExpr"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveOne(const ACallRef: TReference): TCallEdge;

    /// <summary>1.52 EXTR: True when this pass consults at least one library (extra) store.</summary>
    /// <returns>False for a pass without --library-db / libraryResolve: ResolveOne then keeps the
    /// stored library binding of a call ref instead of clearing it, and the read-ref stream
    /// (TSQLiteSymbolStore.ResolveLibraryReadRefs) is expected to leave its stored rows alone.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.KeepStoredExternal (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.RefStaticType (DRagLint.Index.CallResolver.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveLibraryReadRefs (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveLibraryTypeUseRefs (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Returns: Length(FExtraStores) &gt; 0</para>
    /// <para>Reads: FExtraStores</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasLibraryStore: Boolean;

    /// <summary>E-PARSER-NOREFS: the type an `inherited` receiver starts at: the parent of the
    /// class around the enclosing routine, never that class, whatever a nearer scope declares.
    /// `inherited X` / `inherited X(..)` type as X on that parent.</summary>
    /// <param name="ACallRef">The ref; EnclosingSymbolId is the routine it sits in.</param>
    /// <param name="AReceiverExpr">The receiver text, `inherited` first.</param>
    /// <param name="AText">Out: the parent's name when the index does not hold it, for the library
    /// oracle: an unresolved heritage name, or TObject for a class with no class parent.</param>
    /// <returns>The type's symbol id; 0 when it is not in this index or nothing types it.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, Default, DRagLint.Index.CallResolver.IsIdentChain, DRagLint.Index.CallResolver.SignatureReturnType, DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.CallResolver.TCallResolver.SymbolById, DRagLint.Index.CallResolver.TCallResolver.TypeOfMember, DRagLint.Index.LibraryOracle.NormalizeTypeLeaf, System.SysUtils.Trim</para>
    /// <para>Returns: 0; Anc[0].SymbolId; TypeOfMember(Parent, Rest); ResolveTypeNameToSymbol(SignatureReturnType(SymbolById(Target).Signature), SymbolById(Target).FileId)</para>
    /// <para>Complexity: 21 (cyclomatic, outer body), 38 lines (full implementation)</para>
    /// <para>Mutates: AText (var)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.IsIdentChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.SignatureReturnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TypeOfInheritedReceiver(const ACallRef: TReference; const AReceiverExpr: string;
      var AText: TRcvTypeText): Int64;

    /// <summary>E-PARSER-NOREFS: walks a record constant's field path, as RecordFieldReceiver wrote
    /// it (`TBox.Pts[]`), to the record the field belongs to. An array level is taken off an inline
    /// `array[..] of T` or a named array type's text.</summary>
    /// <param name="ARef">The record-field ref; ReceiverText holds the path.</param>
    /// <param name="AText">Out: when the walk leaves this index, the leaf type and any segments left,
    /// for the library oracle.</param>
    /// <returns>The record's symbol id; 0 when it is not in this index.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveDeclaredMember (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.CallResolver.TCallResolver.NearestClassMember, DRagLint.Index.CallResolver.TCallResolver.TypeOfRecordFieldPath.Marks, DRagLint.Index.CallResolver.TCallResolver.TypeOfRecordFieldPath.Step, ResolveTypeNameToSymbol, SymbolById, System.SysUtils.TStringHelper.Split/1, TakeInlineArray, Trim</para>
    /// <para>Returns: 0; Step(Name, Mk, Leaf); Step(M.Signature, Mk, Leaf)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.NearestClassMember"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeOfRecordFieldPath.Marks"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeOfRecordFieldPath.Step"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Split"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TypeOfRecordFieldPath(const ARef: TReference; var AText: TRcvTypeText): Int64;

    /// <summary>E-PARSER-NOREFS: binds a name a declaration gives (REF_KIND_PROP_SPEC,
    /// REF_KIND_REC_FIELD) to the member of its owner, nearest declarer first.</summary>
    /// <param name="ARef">The ref.</param>
    /// <param name="AEdge">Receives ValueOnly + the target, or the external target. ValueOnly because a
    /// declaration calls nothing and reads nothing: refs.symbol_id only.</param>
    /// <remarks>
    /// Neither kind has an enclosing routine, so neither can take the ladder in ResolveOne.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.TCallResolver.BindExternally, DRagLint.Index.CallResolver.TCallResolver.FileOwnUses, DRagLint.Index.CallResolver.TCallResolver.FileTypesOf, DRagLint.Index.CallResolver.TCallResolver.NearestClassMember, DRagLint.Index.CallResolver.TCallResolver.TypeOfRecordFieldPath, System.SysUtils.SameText/2</para>
    /// <para>Reads: FOracle</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.BindExternally"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileOwnUses"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileTypesOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.NearestClassMember"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeOfRecordFieldPath"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ResolveDeclaredMember(const ARef: TReference; var AEdge: TCallEdge);
    /// <summary>E-RENAME-RESIDUE (1.52, lane RENFACT): binds one REF_KIND_INDEX_ACCESS ref (`Bag[0]`) to the
    /// DEFAULT array property its subscript reaches -- own, inherited or an interface's -- typing
    /// `receiver[0]` through TypeOfSelectorChain, whose DefaultElement records the property it took.</summary>
    /// <param name="ARef">The index-access ref; ReceiverText is the subscripted expression.</param>
    /// <param name="AEdge">Filled with the property (certain), the read / write mode (write when `:=`
    /// follows the bracket group), the accessor and the receiver's static type; left unbound for an
    /// array, a string, a library type and an indexed property's own index.</param>
    /// <remarks>
    /// The store writes refs.symbol_id plus a member_accesses row, and a call edge when the
    /// accessor is a method -- exactly what a named `Bag.Items[0]` earns.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.CallResolver.TCallResolver.BindExternally, DRagLint.Index.CallResolver.TCallResolver.ChildrenOf, DRagLint.Index.CallResolver.TCallResolver.CopyDefaultProperty, DRagLint.Index.CallResolver.TCallResolver.DefaultIndexedProperty, DRagLint.Index.CallResolver.TCallResolver.FileOwnUses, DRagLint.Index.CallResolver.TCallResolver.LinesOf, DRagLint.Index.CallResolver.TCallResolver.ResolveAccessor, DRagLint.Index.CallResolver.TCallResolver.SymbolById, DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain (+10 more)</para>
    /// <para>Complexity: 29 (cyclomatic, outer body), 93 lines (full implementation)</para>
    /// <para>Reads: FIndexDefaultProp, FWith, FCopyFiles, FOracle, FIndexDefaultOwner   Writes: FIndexDefaultProp, FIndexDefaultOwner</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.BindExternally"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ChildrenOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.CopyDefaultProperty"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.DefaultIndexedProperty"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ResolveIndexAccess(const ARef: TReference; var AEdge: TCallEdge);

    /// <summary>Shape A (2026-09-23, enum-value-ref-binding): resolve a bare
    /// `read` ref that names an enum value, by NAME and SCOPE only -- rules
    /// R1-R4 of the spec. Answers `certain` or nothing; there is no ambiguous
    /// value binding.</summary>
    /// <param name="ARef">The candidate read ref. FileId, NameText, StartLine,
    /// StartCol and EnclosingSymbolId are consulted.</param>
    /// <param name="AReason">OUT: '' when the ref bound OR when its name is not
    /// an enum-value name at all; otherwise the decline reason --
    /// 'with-member' | 'scoped' | 'not-visible' | 'ambiguous' | 'shadowed'.</param>
    /// <returns>The enum_value symbol id, or 0 for every decline.</returns>
    /// <remarks>
    /// READS NO SOURCE LINE for the value rules themselves: R1-R4 are a pure
    /// function of the symbol table. Since 1.8.0 the `with` scope is consulted
    /// FIRST (R7): when an enclosing with target declares the name, the read
    /// names that member and this pass declines ('with-member', counted in
    /// EnumStats.WithMember) -- the member-read pass binds it instead. When a
    /// target cannot be typed the pass keeps its pre-1.8 answer and counts it
    /// in EnumStats.WithUndecided: an enum value almost never collides with a
    /// library object's member, and enum-read-inside-with -- which reads the
    /// library index too -- reports the collisions that do exist.
    ///
    /// E14: a value of an enum declared under SCOPEDENUMS ON (the X4 fact,
    /// TEnumValueDecl.Scoped) is never a candidate for the bare form. When the
    /// only R1-visible candidates are such values the pass declines 'scoped'
    /// (EnumStats.Scoped), so a same-named const or var can bind instead.
    ///
    /// Not counted as a decline when the name matches no enum value: the store's
    /// candidate SQL already filtered the stream to enum-value names, so such a
    /// call is the caller asking about a ref that was never a candidate.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveEnumValueRead (DRagLint.Index.CallResolver.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveEnumValueRefs (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: CandInScope, DeclInRefUnit, DRagLint.Index.CallResolver.TCallResolver.AcrossHosts, DRagLint.Index.CallResolver.TCallResolver.AncestorsOf, DRagLint.Index.CallResolver.TCallResolver.CollapseIdenticalEnumCopies, DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.LexicalScopeDeclaresValue, DRagLint.Index.CallResolver.TCallResolver.MultiHostRef, DRagLint.Index.CallResolver.TCallResolver.ResolveEnumValueRead.AnyVisibleIn, DRagLint.Index.CallResolver.TCallResolver.ResolveEnumValueRead.RoutineOnChain (+9 more)</para>
    /// <para>Returns: 0; E.Id</para>
    /// <para>Complexity: 28 (cyclomatic, outer body), 188 lines (full implementation)</para>
    /// <para>Reads: FNameToEnumValues, FEnumStats, FNameToUnitValues, FNameToRoutines, FNameToCands</para>
    /// <para>Mutates: AReason (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AncestorsOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.CollapseIdenticalEnumCopies"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LexicalScopeDeclaresValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveEnumValueRead(const ARef: TReference; out AReason: string): Int64;

    /// <summary>Per-run counters of the enum-value pass -- bindings, and every
    /// decline by reason. Read by the calls stage for its ResolveLog line.</summary>
    /// <remarks>Cumulative over the resolver's lifetime; one resolver serves one
    /// pass, so these are that pass's totals.</remarks>
    property EnumStats: TEnumResolveStats read FEnumStats;

    /// <summary>Rung 3d bindings so far: unit-qualified var/const member-access
    /// refs ResolveOne bound, each with a MemberMode (D22, rulings R13/R15).</summary>
    /// <remarks>Cumulative over the resolver's lifetime; one resolver serves one
    /// pass. NOT part of EnumStats.Bound. A member-access edge is a unit value
    /// exactly when this counter moved during its ResolveOne call, which is how
    /// the calls stage counts it apart from property/field accesses.</remarks>
    property UnitValueBound: Int64 read FUnitValueBound;

    /// <summary>1.68 EXT168-GH24ADDR (GitHub #24): edges returned with EdgeKind =
    /// CALL_EDGE_KIND_ADDRESS so far -- the member-access address sites of ResolveOne (rung 3) plus
    /// the certain procedure values of ResolveParenlessRead.</summary>
    /// <remarks>Cumulative over the resolver's lifetime; one resolver serves one pass. An edge
    /// returned is not yet an edge WRITTEN: the calls stage still applies its routine and
    /// call-twin checks to a member-access edge. Read the counter before and after one call to
    /// tell an address edge from a call edge, the way UnitValueBound is read. A ref of a code
    /// include with several hosts is asked once per host, and counted each time.</remarks>
    property AddressEdges: Int64 read FAddressEdges;

    /// <summary>Rung 3c declines of a `Unit.enumValue` whose receiver names
    /// exactly one unit but is claimed by something nearer -- a local, parameter
    /// or class member spelled like the unit, or a `with` target that owns or
    /// may own that name (ruling R14).</summary>
    /// <remarks>Cumulative over the resolver's lifetime. Printed on the calls
    /// stage's enum-values line; a decline writes nothing, so this is its only
    /// trace.</remarks>
    property EnumUnitGateDeclined: Int64 read FEnumUnitGateDeclined;

    /// <summary>D1 (2026-09-23, resolver 1.7.0-alpha): decide whether a `read`
    /// ref is a PARENLESS CALL -- a routine with no required parameters named
    /// without parentheses in an expression (`Assert(NextId &gt; 0)`,
    /// `N := NextId`, a bare `Tick` inside its class) -- and if so, to what.</summary>
    /// <param name="ARef">The candidate read ref. FileId, NameText, StartLine,
    /// StartCol and EnclosingSymbolId are consulted.</param>
    /// <param name="AReason">OUT: '' when the ref bound; otherwise the decline
    /// reason -- 'unreadable' | 'qualified' | 'with-scope' | 'shadowed' |
    /// 'not-found' | 'not-callable' | 'proc-value'. Since 1.68 (GH24ADDR) a CERTAIN proc-value is returned as ''
    /// with EdgeKind = CALL_EDGE_KIND_ADDRESS (still tallied as ProcValue).</param>
    /// <returns>An edge whose TargetSymbolId is the called routine and whose
    /// Confidence is 'certain' or 'ambiguous' (a duplicate set, the
    /// same policy as a `call` ref), or TargetSymbolId = 0 for every decline --
    /// EXCEPT 'proc-value' (1.42): when the name is a procedure VALUE and the
    /// nearest scope answers with one routine (certain), TargetSymbolId names it
    /// so the caller can bind the read's identity; it is NOT a call and the
    /// caller must not write a call edge for it. 1.68 (GH24ADDR): only an UNCERTAIN
    /// proc-value still comes back as 'proc-value' (TargetSymbolId 0); a certain one
    /// is AReason '' plus EdgeKind 'address' -- the caller writes it as an address edge.</returns>
    /// <remarks>
    /// The NEAREST declaration of the name decides, exactly as the compiler's
    /// scoping does: lexical scopes, then the enclosing class and its ancestors,
    /// then the own unit, then the interfaces of the units it uses. When that
    /// declaration is a VALUE (local, parameter, field, property, const, var,
    /// type, enum value) the read is not a call -- 'shadowed'. When it is a
    /// routine set, every member must return a value and accept zero arguments,
    /// or the read may be a procedure VALUE -- 'not-callable'.
    ///
    /// A procedure value is also refused by SITE: `@Name`, or Name as the whole
    /// right side of an assignment or a whole argument whose declared type is
    /// procedural. A target type the index cannot see (an RTL `TFunc&lt;T&gt;`
    /// named through an alias it does not hold, a property of a class outside the
    /// index) is not detected, and the read binds -- recorded as the pass's known
    /// blind spot.
    ///
    /// Since 1.8.0 the `with` scope decides a bare name first: a with target's
    /// ROUTINE member is the candidate set (and binds with the target as the
    /// receiver type, certain only); a property/field member is a value and
    /// declines ('shadowed'); a target that cannot be typed, or whose surface
    /// leaves the index, declines ('with-scope'). A receiver other than Self
    /// declines ('qualified' -- a qualified parenless call is a `member-access`
    /// ref and the main stream owns it).
    /// Counted into ParenlessStats, one outcome per call.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveParenlessRead (DRagLint.Index.CallResolver.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveParenlessCallRefs (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.IsParenlessCallable, DRagLint.Index.CallResolver.SignatureReturnType, DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge, DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain, DRagLint.Index.CallResolver.TCallResolver.BareReadSite, DRagLint.Index.CallResolver.TCallResolver.FindParenlessCandidates, DRagLint.Index.CallResolver.TCallResolver.MultiHostRef, DRagLint.Index.CallResolver.TCallResolver.ParenlessIsProcValue, DRagLint.Index.CallResolver.TCallResolver.PickFromMatches (+8 more)</para>
    /// <para>Returns: Default(TCallEdge)</para>
    /// <para>Complexity: 28 (cyclomatic, outer body), 107 lines (full implementation)</para>
    /// <para>Writes: FAddressEdges</para>
    /// <para>Mutates: AReason (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.IsParenlessCallable"/>
    /// <seealso cref="DRagLint.Index.CallResolver.SignatureReturnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.BareReadSite"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveParenlessRead(const ARef: TReference; out AReason: string): TCallEdge;

    /// <summary>Per-run counters of the parenless-call pass. Read by the calls
    /// stage for its ResolveLog line.</summary>
    /// <remarks>Cumulative over the resolver's lifetime; one resolver serves one
    /// pass.</remarks>
    property ParenlessStats: TParenlessResolveStats read FParenlessStats;

    /// <summary>D14 + D16a (2026-09-23, resolver 1.8.0-alpha) + DEC-19 (resolver
    /// 1.12.0-alpha): decide whether a bare `read` ref names a PROPERTY or FIELD,
    /// and if so which -- a member of an enclosing `with` target, or a member of
    /// the enclosing class or one of its resolved ancestors.</summary>
    /// <param name="ARef">The candidate read ref. FileId, NameText, StartLine,
    /// StartCol and EnclosingSymbolId are consulted.</param>
    /// <param name="AReason">OUT: '' when the ref bound; otherwise the decline
    /// reason -- 'unreadable' | 'qualified' | 'with-scope' | 'not-member' |
    /// 'shadowed' | 'not-found' | 'hidden'.</param>
    /// <returns>An edge whose TargetSymbolId is the property/field, MemberMode
    /// 'read', the accessor when the property names one, and
    /// ReceiverTypeSymbolId the with target's (or the class's) type; or
    /// TargetSymbolId = 0 for every decline.</returns>
    /// <remarks>
    /// Order is Delphi's: the with scope first (a member it names wins over
    /// every local), then a local/parameter/nested routine of the name (a
    /// shadow), then the enclosing class and its ancestors. A with target that
    /// cannot be typed, or whose surface is incomplete, declines.
    ///
    /// A FIELD of the enclosing class or of an ancestor read BARE binds, exactly
    /// as a property does but with no accessor (DEC-19, owner ruling
    /// 2026-10-05; until 1.12.0 it declined 'field' by design): `if FConnected`,
    /// `with tblFtrs do` and the receiver `tblFtrs` of `tblFtrs.Post` -- its own
    /// `read` ref -- where a grand-ancestor declares tblFtrs. A field of a WITH
    /// target is bound too.
    ///
    /// The class chain is walked NEAREST first (NearestClassMember): the first
    /// class declaring ANY member of the name answers, and only a property or
    /// field binds -- a nearer method, class const/var or nested type hides a
    /// farther field ('hidden'). An unresolved parent ends the walk, and an
    /// implemented interface's members are not in scope.
    ///
    /// An explicit `Self.X` (a `read` ref whose receiver is Self -- the
    /// extractor's shape for it) binds a property OR a field exactly as `Obj.X`
    /// does, and is never declined for a same-named local: the local cannot be
    /// what `Self.X` names.
    /// Counted into MemberReadStats, one outcome per call.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveBareMemberRead (DRagLint.Index.CallResolver.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveMemberReadRefs (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge, DRagLint.Index.CallResolver.TCallResolver.BareReadSite, DRagLint.Index.CallResolver.TCallResolver.CopyInheritedMember, DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.LexicalParenlessLookup, DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType, DRagLint.Index.CallResolver.TCallResolver.MultiHostRef, DRagLint.Index.CallResolver.TCallResolver.NearestClassMember, DRagLint.Index.CallResolver.TCallResolver.ResolveAccessor, DRagLint.Index.CallResolver.TCallResolver.WithScopeAt, System.Generics.Collections.TList.Create/0</para>
    /// <para>Returns: Default(TCallEdge)</para>
    /// <para>Complexity: 30 (cyclomatic, outer body), 86 lines (full implementation)</para>
    /// <para>Reads: FMemberReadStats</para>
    /// <para>Mutates: AReason (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.BareReadSite"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.CopyInheritedMember"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LexicalParenlessLookup"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveBareMemberRead(const ARef: TReference; out AReason: string): TCallEdge;

    /// <summary>Per-run counters of the bare member-read pass.</summary>
    /// <remarks>Cumulative over the resolver's lifetime.</remarks>
    property MemberReadStats: TMemberReadStats read FMemberReadStats;

    /// <summary>Per-run counters of the `with` scope, across every stream.</summary>
    /// <remarks>Cumulative over the resolver's lifetime.</remarks>
    /// <summary>v1511 INC2 (B10, owner ruling OQ18): the per-host bindings this run collected
    /// for refs inside code includes that several units include.</summary>
    /// <returns>One element per (ref, host) of every ref at least one host bound; a host that
    /// declined has SymbolId 0. Empty when no multi-host include ref was resolved.</returns>
    /// <remarks>
    /// Read by the calls pass after its last stream, in the same transaction that
    /// wrote refs.symbol_id. Order is not defined.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveCallTargets (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetEnumerator</para>
    /// <para>Reads: FHostBindings</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.GetEnumerator"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HostBindings: TArray<TRefHostBinding>;
    property WithStats: TWithScopeStats read FWith.Stats;

    /// <summary>D13 (2026-09-23, resolver 1.8.0-alpha): the declaration a bare
    /// `write` ref (`X:= ...`) assigns, by name and scope -- certain or nothing.</summary>
    /// <param name="ARef">The write ref. FileId, NameText, StartLine, StartCol
    /// and EnclosingSymbolId are consulted.</param>
    /// <param name="AReason">OUT: '' when the ref bound; otherwise 'unreadable' |
    /// 'result' | 'with-scope' | 'own-name' | 'routine' | 'ambiguous' |
    /// 'not-found'.</param>
    /// <returns>The local / parameter / field / property / class var / unit-level
    /// var or const id, or 0 for every decline.</returns>
    /// <remarks>
    /// Delphi's own lookup order, nearest first: the enclosing `with` targets at
    /// the site (innermost first; a property/field of one binds), the lexical scopes (locals,
    /// parameters, consts and vars of the routine and of the routines around
    /// it), then the enclosing class and its resolved ancestors (fields,
    /// properties, class vars), then the own unit (both sections), then the
    /// interfaces of the units it uses. The first scope that declares the name
    /// ANSWERS -- a nearer declaration always shadows a farther one -- and it
    /// must answer with exactly one variable-like declaration.
    ///
    /// A `with` target that cannot be typed, or whose surface leaves the index,
    /// declines ('with-scope'): it may supply the name ahead of every scope
    /// above. A write outside every with body is untouched by the with scope.
    /// (Before the merge with D14 any `with` earlier in the routine declined.)
    /// `Result` and the
    /// name of an enclosing function are result assignments with no symbol row
    /// to bind. Delphi settles a clash between two used units by uses-clause
    /// ORDER, which this engine does not model, so that is 'ambiguous'.
    /// An explicit `Self.X := v` (resolver 1.10.0-alpha) skips the with scope and
    /// the lexical scopes: it binds X on the enclosing class chain or declines
    /// 'not-found', exactly as ResolveBareMemberRead treats a `Self.X` read.
    /// Counted into WriteStats, one outcome per call.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveWriteEdge (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveWriteRef (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.ExtractReceiverExpr, DRagLint.Index.CallResolver.TCallResolver.AcrossHosts, DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.FileIsStale, DRagLint.Index.CallResolver.TCallResolver.LinesOf, DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType, DRagLint.Index.CallResolver.TCallResolver.MultiHostRef, DRagLint.Index.CallResolver.TCallResolver.ScopeWriteTarget/6, DRagLint.Index.CallResolver.TCallResolver.TallyWrite, DRagLint.Index.CallResolver.TCallResolver.UnitScopeWriteTarget (+6 more)</para>
    /// <para>Returns: 0; LookupMemberOnType(ClassId, ARef.NameText).Id; LookupMemberOnType(WType, ARef.NameText).Id; ScopeWriteTarget(Scope, ARef.NameText, ARef.FileId, ARef.StartLine, ARef.StartCol, AReason); UnitScopeWriteTarget(ARef.FileId, LowerCase(ARef.NameText), AReason)</para>
    /// <para>Complexity: 20 (cyclomatic, outer body), 70 lines (full implementation)</para>
    /// <para>Writes: FWriteReceiver</para>
    /// <para>Mutates: AReason (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.ExtractReceiverExpr"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileIsStale"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveWriteRef(const ARef: TReference; out AReason: string): Int64;

    /// <summary>E-USE-EDGES-PHASE2 (2026-11-07): ResolveWriteRef plus the use
    /// edge of the write -- the bare / `Self.` / `with` counterpart of the
    /// member_accesses row a dotted write and a bare read already own.</summary>
    /// <param name="ARef">The write ref, as for ResolveWriteRef.</param>
    /// <param name="AReason">OUT: ResolveWriteRef's reason, '' when bound.</param>
    /// <returns>TargetSymbolId = the bound declaration (0 on a decline). For a
    /// PROPERTY or FIELD target also MemberMode 'write', Confidence 'certain',
    /// the write accessor of a property (AccessorSymbolId / AccessorKind
    /// 'method' or 'field'; none for a field or a property without a write
    /// clause the resolver can find) and ReceiverTypeSymbolId (the `with`
    /// target's type, else the enclosing class). A unit-level or class-level
    /// var / typed const target (149 RB2 item 4) gets ValueUseEdge's 'write'.
    /// Any other target (local, parameter, routine-local const) leaves MemberMode
    /// '' -- identity only, exactly as before.</returns>
    /// <remarks>
    /// The caller writes a member_accesses row (and the call edge
    /// of a method setter) when MemberMode is set, else refs.symbol_id only.
    /// Counted into WriteStats once, by ResolveWriteRef.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveWriteEdge (DRagLint.Index.CallResolver.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveWriteRefs (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge, DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares, DRagLint.Index.CallResolver.TCallResolver.MultiHostRef, DRagLint.Index.CallResolver.TCallResolver.ResolveAccessor, DRagLint.Index.CallResolver.TCallResolver.ResolveWriteRef, DRagLint.Index.CallResolver.TCallResolver.SymbolById, DRagLint.Index.CallResolver.TCallResolver.ValueUseEdge</para>
    /// <para>Returns: Default(TCallEdge)</para>
    /// <para>Reads: FWriteReceiver</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.MultiHostRef"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveAccessor"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveWriteRef"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveWriteEdge(const ARef: TReference; out AReason: string): TCallEdge;
    /// <summary>149 RB2 item 4 (147 B1 leftover): the use edge of a bound VALUE -- a unit-level
    /// or class-level var, a const, or an enum value -- as a member_accesses row, the row a
    /// property or field use already gets.</summary>
    /// <param name="ARef">The read or write ref; only its Id is used.</param>
    /// <param name="ATargetId">The declaration the ref is bound to (refs.symbol_id).</param>
    /// <param name="AMode">'read' or 'write'.</param>
    /// <returns>TargetSymbolId = ATargetId always. MemberMode = AMode, Confidence 'certain' and
    /// ReceiverTypeSymbolId = the declaring class / record / enum (0 for a unit-level value)
    /// when the target is a skVarDecl / skConstDecl / skEnumValue whose parent is a unit or a
    /// type; MemberMode '' (identity only) for anything else -- a routine-local const, a local,
    /// a parameter, a routine.</returns>
    /// <remarks>
    /// No accessor: a value has none. The caller (Storage ResolveValueReadRefs,
    /// ResolveEnumReadRefs, ResolveWriteRefs) writes the member_accesses row when MemberMode is
    /// set, else refs.symbol_id only. A var / out argument stays 'read' here: its write half
    /// is classified at read time by usages --rw (Query.Callers TMemberUserRow.Arg).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveWriteEdge (DRagLint.Index.CallResolver.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveEnumValueRefs (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveValueReadRefs (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.TCallResolver.SymbolById</para>
    /// <para>Returns: Default(TCallEdge)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ValueUseEdge(const ARef: TReference; ATargetId: Int64; const AMode: string): TCallEdge;

    /// <summary>Per-run counters of the write-ref pass. Read by the calls stage
    /// for its ResolveLog line.</summary>
    /// <remarks>Cumulative over the resolver's lifetime; one resolver serves one
    /// pass.</remarks>
    property WriteStats: TWriteResolveStats read FWriteStats;

    /// <summary>B-28 (2026-10-23): the local / parameter / const / var a bare
    /// `read` ref names, by the scope walk of a bare write -- certain or nothing.</summary>
    /// <param name="ARef">The read ref. FileId, NameText, StartLine, StartCol and
    /// EnclosingSymbolId are consulted.</param>
    /// <param name="AReason">OUT: '' when the ref bound; otherwise 'unreadable' |
    /// 'qualified' | 'result' | 'with-scope' | 'member' | 'own-name' | 'routine'
    /// | 'ambiguous' | 'not-found' | 'unlisted'.</param>
    /// <returns>The local_var / param / const / var id, or 0 for every decline.</returns>
    /// <remarks>
    /// The lookup order is ResolveWriteRef's: the `with` scope at the site (a
    /// member of a typed target is the member-read stream's, 'member'; an
    /// undecidable target declines 'with-scope'), the lexical levels of the
    /// routine and the routines around it, the enclosing class chain, the own
    /// unit, the interfaces of the used units. The first scope that declares the
    /// name answers. Only a value kind binds: a property or field is declined
    /// 'member' (ResolveBareMemberRead binds it and writes its member_accesses
    /// row), a routine / type / enum value 'routine'. A receiver-qualified read,
    /// `Self.X` included, is 'qualified'. The extractor emits no symbol for a
    /// routine's local const or an inline const, so a binding is declined
    /// 'unlisted' when a routine NEARER than the answering scope -- every
    /// enclosing routine when the class or unit answered, the inner levels when
    /// an outer routine did -- declares the name that way in its text
    /// (LocalDeclNamesOf). Identity only -- the caller writes
    /// refs.symbol_id and nothing else. Counted into ValueReadStats.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveBareValueRead (DRagLint.Index.CallResolver.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveValueReadRefs (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.AcrossHosts, DRagLint.Index.CallResolver.TCallResolver.BareReadSite, DRagLint.Index.CallResolver.TCallResolver.LocalDeclNamesOf, DRagLint.Index.CallResolver.TCallResolver.MultiHostRef, DRagLint.Index.CallResolver.TCallResolver.ScopeWriteTarget/7, DRagLint.Index.CallResolver.TCallResolver.SymbolById, DRagLint.Index.CallResolver.TCallResolver.UnitScopeWriteTarget, DRagLint.Index.CallResolver.TCallResolver.WithScopeAt, DRagLint.Index.CallResolver.TCallResolver.WriteScopeOf, System.Generics.Collections.TArray.Contains/2, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.Contains/1</para>
    /// <para>Returns: 0; ScopeWriteTarget(Scope, ARef.NameText, ARef.FileId, ARef.StartLine, ARef.StartCol, AReason, Pending); UnitScopeWriteTarget(ARef.FileId, Lc, AReason)</para>
    /// <para>Complexity: 28 (cyclomatic, outer body), 70 lines (full implementation)</para>
    /// <para>Reads: FValueReadStats</para>
    /// <para>Mutates: AReason (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.BareReadSite"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LocalDeclNamesOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.MultiHostRef"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ScopeWriteTarget"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveBareValueRead(const ARef: TReference; out AReason: string): Int64;
    /// <summary>1.67 EXT-CATCH TYU-1: binds a `type_use` ref no project stream bound to the
    /// LIBRARY class, interface or record its name stands for at the site.</summary>
    /// <param name="ARef">A `type_use` ref; Id, FileId, NameText, EnclosingSymbolId, StartLine
    /// and StartCol set.</param>
    /// <param name="AExternalKind">OUT: EXTERNAL_KIND_TYPE for a bound ref, '' otherwise.</param>
    /// <returns>The library qualified name for refs.external_target; '' when declined: no
    /// library store, a ref inside an include with several hosts, a stale or unreadable site, a
    /// qualified name (`Unit.TType`, `TOuter.TInner`), a project declaration of the name
    /// (ProjectDeclaresTypeName -- 1.67 TYU1B: neither a scoped enum value nor a project copy's
    /// declaration outside the site's unit counts), a generic parameter or a type an enclosing
    /// routine or type declares itself, or no single visible library type
    /// (TLibraryOracle.BindTypeName).</returns>
    /// <remarks>
    /// A tie is decided on the uses visible at the site -- System, SysInit, the interface
    /// uses, then the implementation uses written above it -- the unit used last winning. A
    /// library target has no call_edges row: the name on the ref is the target. Reads the
    /// site's source line.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.RefStaticType (DRagLint.Index.CallResolver.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveLibraryTypeUseRefs (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: Copy, Default, DRagLint.Index.CallResolver.IsIdentChain, DRagLint.Index.CallResolver.TCallResolver.BareReadSite, DRagLint.Index.CallResolver.TCallResolver.FileOwnUses, DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits, DRagLint.Index.CallResolver.TCallResolver.MultiHostRef, DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresTypeAtSite, DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryTypeUse.DeclaredInScope, DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryTypeUse.SiteGeneric (+10 more)</para>
    /// <para>Returns: ''; FOracle.BindTypeName(ARef.NameText, SiteGeneric, FileUsesUnits(ARef.FileId), SiteUsesInOrder(ARef), Rcv)</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 57 lines (full implementation)</para>
    /// <para>Reads: FExtraStores, FOracle</para>
    /// <para>Mutates: AExternalKind (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.IsIdentChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.BareReadSite"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileOwnUses"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.MultiHostRef"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveLibraryTypeUse(const ARef: TReference; out AExternalKind: string): string;
    /// <summary>1.69 150-RB2-c: the units visible at a ref's site in source order -- System, SysInit,
    /// the interface uses, then the implementation uses written above the site (lower-cased).</summary>
    /// <param name="ARef">The site; FileId and StartLine read.</param>
    /// <returns>The list TLibraryOracle.SiteUses / BindTypeName's ADeclUses expect.</returns>
    /// <remarks>Caches the file's unit_uses rows in FDeclFileUses, and (1.69 PERF-INDEX3) the last file's split
    /// lists and last answer in FSiteUses*; the answer for a site equals the uncached one, list order included.
    /// The returned array may be shared with the cache: callers must not write its elements.</remarks>
    function SiteUsesInOrder(const ARef: TReference): TArray<string>;
    /// <summary>1.69 COND-ORACLE-REST: the field or property a bare read inherits through the LIBRARY
    /// ancestor of AClassId when the oracle finds it in a COND-SEL project copy.</summary>
    /// <param name="ARef">The bare `read` ref (FileId, NameText).</param>
    /// <param name="AClassId">The enclosing project class whose own chain declares no member of the name.</param>
    /// <returns>The copy's symbol; Default when there is no library ancestor, the oracle answers from the
    /// library itself, or the answer is not a field or property.</returns>
    function CopyInheritedMember(const ARef: TReference; AClassId: Int64): TSymbol;
    /// <summary>1.69 COND-ORACLE-REST: `D[0]`, D of a LIBRARY descendant of a COND-SEL copied class -- when the
    /// oracle's answer just written into AEdge came from the copy (LastLocalId, a property), that property is
    /// this index's symbol: clears AEdge's library name and sets FIndexDefaultOwner.</summary>
    /// <param name="AEdge">The index-access edge right after BindExternally answered it.</param>
    /// <returns>The copy's default property id; 0 (AEdge untouched) otherwise.</returns>
    function CopyDefaultProperty(var AEdge: TCallEdge): Int64;
    /// <summary>1.51.1 B02 / B04: binds a bare `read` ref no project stream bound to the LIBRARY
    /// declaration its name stands for.</summary>
    /// <param name="ARef">A `read` (1.69 E4W: or `write`) ref with no receiver or `Self.`; Id, FileId, NameText, EnclosingSymbolId,
    /// StartLine and StartCol set.</param>
    /// <param name="AExternalKind">refs.external_kind for a bound read: EXTERNAL_KIND_VALUE (a var,
    /// const, inherited field or property -- `Application`), EXTERNAL_KIND_PARENLESS_CALL (a
    /// function callable without arguments, read where its RESULT is used: a call), or
    /// EXTERNAL_KIND_PROC_VALUE (a routine named as a value: `@F`, a procedural target).</param>
    /// <returns>The library qualified name for refs.external_target; '' when declined: no library
    /// store, a ref inside an include with several hosts, the name `Self` itself, a receiver other than
    /// `Self.` (1.69 E4W X3: `Self.Name` binds a member of the enclosing class's library ancestor only,
    /// never a unit-level name), an enclosing
    /// `with` target that may supply the name, a project declaration of the name
    /// (ProjectDeclaresBare), no single visible library declaration
    /// (TLibraryOracle.BindBareRead), or a routine that is neither callable bare nor provably
    /// named as a value.</returns>
    /// <remarks>
    /// A library target has no call_edges row (the FK is into this DB): the name on the
    /// ref IS the edge. Counted into LibReadStats. Reads the site's source line; a stale file
    /// declines.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveLibraryReadRefs (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.IsParenlessCallable, DRagLint.Index.CallResolver.SignatureReturnType, DRagLint.Index.CallResolver.TCallResolver.BareReadSite, DRagLint.Index.CallResolver.TCallResolver.FileOwnUses, DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits, DRagLint.Index.CallResolver.TCallResolver.LibraryScopeType, DRagLint.Index.CallResolver.TCallResolver.MultiHostRef, DRagLint.Index.CallResolver.TCallResolver.ParenlessIsProcValue, DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresBare, DRagLint.Index.CallResolver.TCallResolver.SiteUsesInOrder, DRagLint.Index.CallResolver.TCallResolver.WithScopeAt, DRagLint.Index.LibraryOracle.TLibraryOracle.BindBareRead, System.SysUtils.IsValidIdent, System.SysUtils.SameText/2</para>
    /// <para>Returns: ''</para>
    /// <para>Complexity: 25 (cyclomatic, outer body), 85 lines (full implementation)</para>
    /// <para>Reads: FExtraStores, FOracle, FLibReadStats</para>
    /// <para>Mutates: AExternalKind (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.IsParenlessCallable"/>
    /// <seealso cref="DRagLint.Index.CallResolver.SignatureReturnType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.BareReadSite"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileOwnUses"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveLibraryRead(const ARef: TReference; out AExternalKind: string): string;    /// <summary>B9 F1 (resolver 1.20.0-alpha): the static type of a reference,
    /// from what this pass already knows about it. No new inference.</summary>
    /// <param name="ARef">The ref after the call streams: SymbolId is its certain
    /// binding, ReceiverText its receiver.</param>
    /// <param name="AReceiverTypeId">call_edges.receiver_type_symbol_id; 0 none.</param>
    /// <param name="AReceiverTypeText">refs.receiver_type_text; '' none.</param>
    /// <param name="AType">Out: the type, meaningful when the result is True.</param>
    /// <returns>True when the reference has a type this pass can state.</returns>
    /// <remarks>
    /// A constructor reference is typed by its RECEIVER, because `TThing.Create`
    /// bound to an inherited TBase.Create makes a TThing. An unbound `Create` on a
    /// typed receiver is a constructor of a library class, by name only. An
    /// unbound bare call that names exactly one type is a cast -- outside a with
    /// scope, or where every with layer proves it declares no such member
    /// (wvNone; 149-RB1): inside `with U do TBox(1)` the name may be U's member.
    /// Refs bound to a routine with no return type, or to a type name, have no
    /// static type.
    /// Not thread-safe: the pass's one resolver, one thread.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveRefTypes (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol, DRagLint.Index.CallResolver.TCallResolver.SymbolById, DRagLint.Index.CallResolver.TCallResolver.TargetStaticType, DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore, DRagLint.Index.CallResolver.TCallResolver.WithScopeAt, LowerCase, SameText</para>
    /// <para>Returns: AType.TypeQName &lt;&gt; ''</para>
    /// <para>Complexity: 16 (cyclomatic, outer body), 60 lines (full implementation)</para>
    /// <para>Reads: FNameToCands</para>
    /// <para>Mutates: AType (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TargetStaticType"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.WithScopeAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RefStaticType(const ARef: TReference; AReceiverTypeId: Int64;
      const AReceiverTypeText: string; out AType: TRefStaticType): Boolean;
    /// <summary>E-RENAME-ELEMENT-TYPE: the static type of a subscripted receiver, `A[i]` in `A[i].X`.
    /// `A[i]` has no ref of its own, so neither ref_types nor ref_receivers can state it.</summary>
    /// <param name="ARef">The member reference; its ReceiverText must end in `]`.</param>
    /// <param name="AType">Out: TypeSymbolId of a project type, TypeQName always, Via = 'element'.</param>
    /// <returns>True when the receiver ends in a subscript and the selector chain typed it. A type the
    /// project does not declare has only its text.</returns>
    /// <remarks>
    /// Not thread-safe: the pass's one resolver, one thread. Leaves the with-scope counters alone.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveRefTypes (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.CallResolver.TCallResolver.SymbolById, DRagLint.Index.CallResolver.TCallResolver.TypeReceiver/3, System.SysUtils.TStringHelper.EndsWith/1</para>
    /// <para>Returns: ARef.ReceiverText.EndsWith(']'); AType.TypeQName &lt;&gt; ''</para>
    /// <para>Reads: FWith</para>
    /// <para>Mutates: AType (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeReceiver"/>
    /// <seealso cref="System.SysUtils.TStringHelper.EndsWith"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RefElementType(const ARef: TReference; out AType: TRefStaticType): Boolean;
    /// <summary>1.63 FOLD-RES F6: the static type of the subscripted designator a reference HEADS,
    /// `A[i]` on the ref `A` (`TFoo(A[i])`, `Box[i]` through a default property, `M[i][j]`).
    /// The ref's own row in ref_types types `A`, never the element.</summary>
    /// <param name="ARef">Any reference of the ref-types universe; its own name must be followed,
    /// on its line, by one or more subscript groups.</param>
    /// <param name="AType">Out: TypeSymbolId of a project type, TypeQName always, Via = 'subscript'.</param>
    /// <returns>True when a subscript follows the name and the selector chain typed the whole
    /// designator. A type the project does not declare has only its text.</returns>
    /// <remarks>
    /// Declines (False): an unreadable or stale line, a name the line does not hold at the ref's
    /// column, no `[` after the name, a group that does not close on the line or holds a string
    /// literal or comment, an `inherited` receiver, a chain the resolver cannot type.
    /// Not thread-safe: the pass's one resolver, one thread. Leaves the with-scope counters alone.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveRefTypes (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: Copy, Default, DRagLint.Index.CallResolver.SubscriptGroupsText, DRagLint.Index.CallResolver.TCallResolver.FileIsStale, DRagLint.Index.CallResolver.TCallResolver.LinesOf, DRagLint.Index.CallResolver.TCallResolver.SymbolById, DRagLint.Index.CallResolver.TCallResolver.TypeReceiver/3, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.StartsWith/2</para>
    /// <para>Returns: False; AType.TypeQName &lt;&gt; ''</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 24 lines (full implementation)</para>
    /// <para>Reads: FWith</para>
    /// <para>Mutates: AType (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.SubscriptGroupsText"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.FileIsStale"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LinesOf"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.TypeReceiver"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RefSubscriptType(const ARef: TReference; out AType: TRefStaticType): Boolean;

    /// <summary>Per-run counters of the value-read pass.</summary>
    /// <remarks>Cumulative over the resolver's lifetime.</remarks>
    property ValueReadStats: TValueReadStats read FValueReadStats;

    /// <summary>1.51.1 B02 / B04: per-run counters of the library-read pass.</summary>
    /// <remarks>Cumulative over the resolver's lifetime.</remarks>
    property LibReadStats: TLibReadStats read FLibReadStats;
    /// <summary>B-31 (2026-10-23): the type a `type_use` ref names -- certain or
    /// nothing.</summary>
    /// <param name="ARef">The type_use ref. FileId, NameText, StartLine, StartCol
    /// and EnclosingSymbolId are consulted.</param>
    /// <param name="AReason">OUT: '' when the ref bound; otherwise 'unreadable' |
    /// 'qualified' | 'generic' | 'unlisted' | 'ambiguous' | 'not-found'.</param>
    /// <returns>The class / interface / record / type / enum id, or 0.</returns>
    /// <remarks>
    /// Delphi's order. From the ref's scope (ScopeSymbolAt) outwards: a generic
    /// parameter of the level declines, a routine whose text declares the name
    /// as a local type declines ('unlisted' -- the index lists no local types),
    /// a type child of the level binds (a nested type -- of the level's
    /// resolved ancestors too, nearest first -- then the own unit's types). Then the used units: exactly one TOP-LEVEL INTERFACE type of a
    /// unit in scope binds; two are 'ambiguous' (uses-clause order is not
    /// modelled). A UNIT-qualified name (`uTypes.TRunner`, 150 T3) binds the one
    /// top-level type of that name in that unit (in scope; interface section
    /// unless it is the own unit); any other qualified name is declined
    /// ('qualified') rather than guessed. Identity only. Counted into TypeUseStats.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveTypeUseRefs (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.LookupTypeName</para>
    /// <para>Returns: LookupTypeName(ARef, AReason)</para>
    /// <para>Reads: FTypeUseStats</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupTypeName"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveTypeUse(const ARef: TReference; out AReason: string): Int64;

    /// <summary>The exception type a `raise T.Create` or `on E: T do` row names: the
    /// lookup ResolveTypeUse makes, certain or nothing.</summary>
    /// <param name="ARef">The raise / handle ref; the fields ResolveTypeUse consults.</param>
    /// <param name="AReason">OUT: '' when bound, else the reason ResolveTypeUse gives.</param>
    /// <returns>The type's id, or 0.</returns>
    /// <remarks>
    /// Spec 2026-11-06-raise-handle-type-facts, 3.2. Not counted into
    /// TypeUseStats, which reports on `type_use` refs only. Identity only.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveExceptionTypeRefs (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.LookupTypeName</para>
    /// <para>Returns: LookupTypeName(ARef, AReason)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupTypeName"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveExceptionType(const ARef: TReference; out AReason: string): Int64;

    /// <summary>1.56 EXT-ATTR: the attribute class an `attribute` row names -- `[Inject]`,
    /// `[Unit.Scope.Inject]`, `[InjectAttribute]` all name InjectAttribute.</summary>
    /// <param name="ARef">The attribute ref; name_text is the attribute's own name (no unit
    /// qualifier), the span is that name.</param>
    /// <param name="AReason">OUT: '' when bound; 'ambiguous' when the name as written and the
    /// name + 'Attribute' are two different classes; else the reason the lookup of the name
    /// as written gives, or 'not-class' when only a non-class type of the name is in scope.</param>
    /// <returns>The class's id, or 0.</returns>
    /// <remarks>
    /// Two lookups through LookupTypeName (same scope order, a unit qualifier left of the
    /// span honoured): the name as written and the name + 'Attribute'. Only a class binds.
    /// Certain or nothing: one answer, or both lookups agreeing. Identity only, not counted
    /// into TypeUseStats.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveAttributeRefs (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.LookupTypeName, DRagLint.Index.CallResolver.TCallResolver.SymbolById</para>
    /// <para>Returns: 0; if Suffixed &gt; 0 then Suffixed</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 27 lines (full implementation)</para>
    /// <para>Mutates: AReason (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupTypeName"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveAttribute(const ARef: TReference; out AReason: string): Int64;

    /// <summary>X6 / gap G1 (2026-10-25): the ENUM type a hard cast `TEnum(x)`
    /// names -- certain or nothing.</summary>
    /// <param name="ARef">The `call` ref the cast was extracted as (name_text =
    /// the type name). FileId, NameText, StartLine, StartCol and
    /// EnclosingSymbolId are consulted.</param>
    /// <param name="AReason">OUT: '' when the ref bound; 'not-enum' when the name
    /// resolves to a type that is not an enum; otherwise ResolveTypeUse's decline
    /// reasons ('qualified', 'ambiguous', 'not-found', ...).</param>
    /// <returns>The enum type's symbol id, or 0.</returns>
    /// <remarks>
    /// Same scope order as ResolveTypeUse (it shares the lookup) but does NOT
    /// count into TypeUseStats. Only an enum binds: a class / record cast stays
    /// unbound, so find-callers and the call graph never see a type as a callee.
    /// Identity only -- the caller writes refs.symbol_id and no call_edges row.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveEnumCastRefs (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.LookupTypeName, DRagLint.Index.CallResolver.TCallResolver.SymbolById</para>
    /// <para>Returns: LookupTypeName(ARef, AReason); 0</para>
    /// <para>Mutates: AReason (out)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupTypeName"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.SymbolById"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveEnumCast(const ARef: TReference; out AReason: string): Int64;

    /// <summary>GAP-CALLERS (1.40): the TYPE a bare `read` of a type name
    /// names -- the class in `TStore.Create(..)` / `TStore.ClassName`, or a
    /// class-reference value `C:= TStore;` -- certain or nothing.</summary>
    /// <param name="ARef">A `read` ref the value / member streams left unbound.
    /// FileId, NameText, StartLine, StartCol and EnclosingSymbolId are consulted.</param>
    /// <param name="AReason">OUT: '' when the ref bound; otherwise ResolveTypeUse's
    /// decline reasons ('qualified', 'ambiguous', 'not-found', 'generic', ...).</param>
    /// <returns>The type's symbol id, or 0.</returns>
    /// <remarks>
    /// Same lookup and scope order as ResolveTypeUse; not counted into
    /// TypeUseStats. A unit-qualified `U.TStore` is declined, not guessed.
    /// Identity only -- the caller writes refs.symbol_id and no call_edges row,
    /// so the constructor call itself stays the callee of the `call` ref and
    /// `usages` of the class counts these sites as reads.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveTypeReadRefs (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.TCallResolver.LookupTypeName</para>
    /// <para>Returns: LookupTypeName(ARef, AReason)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.LookupTypeName"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveTypeRead(const ARef: TReference; out AReason: string): Int64;

    /// <summary>Per-run counters of the type_use pass.</summary>
    /// <remarks>Cumulative over the resolver's lifetime.</remarks>
    property TypeUseStats: TTypeUseStats read FTypeUseStats;

    /// <summary>Item 4: per-run receiver counters (qualified sites only).</summary>
    /// <remarks>Cumulative over the resolver's lifetime.</remarks>
    property ReceiverStats: TReceiverStats read FReceiverStats;
    /// <summary>Item 4: the library oracle's outcome counters; no-store counts
    /// every site that would have been offered to a library had one been open.</summary>
    /// <returns>A copy of TLibraryOracle.Stats.</returns>
    /// <remarks>
    /// Cumulative over the resolver's lifetime.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveCallTargets (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Returns: FOracle.Stats</para>
    /// <para>Reads: FOracle</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function OracleStats: TOracleStats;

    /// <summary>151 PF: opens a timed section of the calls-stage profile.</summary>
    /// <param name="ASlot">The section being entered.</param>
    /// <returns>The start stamp to hand to ProfEnd; 0 when DRAGLINT_PROFILE_CALLS is unset or
    /// the slot is already open further up the stack (a recursive entry is not timed twice).</returns>
    /// <remarks>
    /// Off: one Boolean test, no clock read, no counter write. Every ProfBegin is
    /// paired with exactly one ProfEnd of the same slot, normally in a finally.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InlineInitMemberType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LinesOf (DRagLint.Index.CallResolver.pas) (+6 more)</para>
    /// <para>Returns: 0; TStopwatch.GetTimeStamp</para>
    /// <para>Reads: FProfileOn, FProfHits, FProfDepth</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ProfBegin(ASlot: TCallProfSlot): Int64;

    /// <summary>151 PF: closes a section ProfBegin opened.</summary>
    /// <param name="ASlot">The section being left; the same slot ProfBegin was given.</param>
    /// <param name="AMark">ProfBegin's result; 0 adds no time (profile off, or a nested entry).</param>
    /// <remarks>
    /// Off: one Boolean test.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.InlineInitMemberType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LinesOf (DRagLint.Index.CallResolver.pas) (+6 more)</para>
    /// <para>Reads: FProfileOn, FProfDepth, FProfTicks</para>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ProfEnd(ASlot: TCallProfSlot; AMark: Int64);

    /// <summary>151 PF: the profile as one line per slot that was entered, in slot order:
    /// name, inclusive seconds, entries.</summary>
    /// <returns>Empty when DRAGLINT_PROFILE_CALLS is unset.</returns>
    /// <remarks>
    /// Routine slots nest inside stream slots; do not sum the two kinds.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveCallTargets (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: System.SysUtils.Format/2</para>
    /// <para>Returns: []</para>
    /// <para>Reads: FProfHits, FProfTicks</para>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHosts"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge"/>
    /// <seealso cref="DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ProfileLines: TArray<string>;

    /// <summary>151 PF: True when DRAGLINT_PROFILE_CALLS was set when this resolver was created.</summary>
    property ProfileOn: Boolean read FProfileOn;
  end;

  /// <summary>Extract the receiver expression immediately left of a dotted call.
  /// ARefCol is the 1-based column of the called method name's first char (the
  /// ref position the parser stores for X.M -> col of M). Returns the receiver
  /// text ('FBar', 'Self', 'A.B', '(X as TBar)', 'GetFoo') or '' for a bare /
  /// non-dotted call. Pure over ASourceLine; unit-tested via
  /// TCallResolver's own trace.</summary>
  /// <param name="ASourceLine"><!-- drag-lint:auto type -->const string</param>
  /// <param name="ARefCol"><!-- drag-lint:auto type -->Integer</param>
  /// <returns><!-- drag-lint:auto -->string -- Observed: ''; Trim(Copy(Line, StopL,
  /// ARefCol - 1 - StopL)).</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.AssignedTypeText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.BareReadSite (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.CalleeTakesProcedural (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveWriteRef (DRagLint.Index.CallResolver.pas)</para>
  /// <para>Calls: Copy, DRagLint.Index.CallResolver.IsIdentPart, System.SysUtils.Trim</para>
  /// <para>Complexity: 42 (cyclomatic, outer body), 114 lines (full implementation)</para>
  /// <para>Pure</para>
  /// <seealso cref="DRagLint.Index.CallResolver.IsIdentPart"/>
  /// <seealso cref="System.SysUtils.Trim"/>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  function ExtractReceiverExpr(const ASourceLine: string; ARefCol: Integer): string;

  /// <summary>True when ATypeText, normalized, is a hard cast prefix shape
  /// '(EXPR as TName)' or 'TName(EXPR)'; if so ATypeName receives the target
  /// type name TName. Used by receiver kind 6 (cast). False otherwise.</summary>
  /// <param name="AReceiverExpr"><!-- drag-lint:auto type -->const string</param>
  /// <param name="ATypeName"><!-- drag-lint:auto type -->out string</param>
  /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore (DRagLint.Index.CallResolver.pas)</para>
  /// <para>Calls: Copy, DRagLint.Index.CallResolver.IsIdentPart, DRagLint.Index.CallResolver.IsIdentStart, System.SysUtils.SameText/2, System.SysUtils.Trim</para>
  /// <para>Complexity: 32 (cyclomatic, outer body), 69 lines (full implementation)</para>
  /// <para>Mutates: ATypeName (out)</para>
  /// <seealso cref="DRagLint.Index.CallResolver.IsIdentPart"/>
  /// <seealso cref="DRagLint.Index.CallResolver.IsIdentStart"/>
  /// <seealso cref="System.SysUtils.SameText"/>
  /// <seealso cref="System.SysUtils.Trim"/>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  function TryParseCastTarget(const AReceiverExpr: string; out ATypeName: string): Boolean;

  /// <summary>B1: counts the arguments passed at a call site. ALine/ACol are
  /// 1-based and ACol is the column of the CALLEE NAME's first character --
  /// exactly what refs.start_col stores, for both `M(...)` and `Obj.M(...)`.</summary>
  /// <param name="ALines">The callee's source file. Nil / out-of-range yields
  /// AKnown=False.</param>
  /// <param name="ALine"><!-- drag-lint:auto type -->Integer</param>
  /// <param name="ACol"><!-- drag-lint:auto type -->Integer</param>
  /// <param name="AKnown">False when the site could not be read, or when its
  /// argument list never closes within the scan budget. Callers must not
  /// consult the count in that case.</param>
  /// <returns>Top-level argument count; 0 for `M` and for `M()`.</returns>
  /// <remarks>
  /// Scans forward across LINES -- a call whose arguments are spread
  /// over several lines is one call. Nested (), [] and string literals do not
  /// contribute separators. Pure over ALines.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas)</para>
  /// <para>Calls: DRagLint.Index.CallResolver.CountCallArgs.Next, DRagLint.Index.CallResolver.IsIdentPart, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount</para>
  /// <para>Returns: 0; if SawArg then Commas + 1</para>
  /// <para>Complexity: 57 (cyclomatic, outer body), 152 lines (full implementation)</para>
  /// <para>Mutates: AKnown (out)</para>
  /// <seealso cref="DRagLint.Index.CallResolver.CountCallArgs.Next"/>
  /// <seealso cref="DRagLint.Index.CallResolver.IsIdentPart"/>
  /// <seealso cref="System.Classes.TStrings.Get"/>
  /// <seealso cref="System.Classes.TStrings.GetCount"/>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  function CountCallArgs(ALines: TStrings; ALine, ACol: Integer; out AKnown: Boolean): Integer;

  /// <summary>B1: the range of argument counts a signature accepts. A parameter
  /// with a DEFAULT is optional, so the range is [required..declared] and a
  /// signature is not a single number.</summary>
  /// <param name="ASignature">A stored symbol Signature, e.g.
  /// '(const A: string; const B: Integer = 0): string'.</param>
  /// <param name="AMin"><!-- drag-lint:auto type -->out Integer</param>
  /// <param name="AMax"><!-- drag-lint:auto type -->out Integer</param>
  /// <returns>False when ASignature is not shaped like a parameter list, in
  /// which case the caller must not filter on it.</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Called from: DRagLint.Doc.Facts.OverloadArityTag (DRagLint.Doc.Facts.pas), DRagLint.Index.CallResolver.IsParenlessCallable (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.PropertyIndexArity (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.NarrowByArgShapes (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.NarrowByExactArgTypes (DRagLint.Index.CallResolver.pas) (+5 more)</para>
  /// <para>Calls: Copy, Pos, System.Classes.TStringList.Add, System.Classes.TStringList.Create/0, System.Classes.TStrings.GetEnumerator, System.Classes.TStringsEnumerator.GetCurrent, System.Classes.TStringsEnumerator.MoveNext, System.StrUtils.SplitString, System.StrUtils.StartsText, System.SysUtils.Trim, System.SysUtils.TStringHelper.Contains/1</para>
  /// <para>Returns: False; True</para>
  /// <para>Complexity: 25 (cyclomatic, outer body), 103 lines (full implementation)</para>
  /// <para>Mutates: AMin (out), AMax (out)</para>
  /// <seealso cref="System.Classes.TStringList.Add"/>
  /// <seealso cref="System.Classes.TStringList.Create"/>
  /// <seealso cref="System.Classes.TStrings.GetEnumerator"/>
  /// <seealso cref="System.Classes.TStringsEnumerator.GetCurrent"/>
  /// <seealso cref="System.Classes.TStringsEnumerator.MoveNext"/>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  function SignatureArityRange(const ASignature: string; out AMin, AMax: Integer): Boolean;

  /// <summary>The parameter part of a routine signature as a comparable key:
  /// per parameter, its modifier and declared type, lower-case, without names,
  /// default values or whitespace. `(var A: Integer; const B, C: string = 'x')`
  /// gives `var:integer;const:string;const:string;`.</summary>
  /// <param name="ASignature">A stored symbol Signature.</param>
  /// <returns>One `modifier:type;` group per declared parameter; '' when the
  /// signature has no parameter list.</returns>
  /// <remarks>
  /// Only the text inside the first top-level parentheses counts, so the
  /// return type never takes part (Delphi overloads cannot differ by it). An
  /// untyped parameter (`var ABuffer`) has an empty type. Parentheses, brackets
  /// and angle brackets nest, so a `;` inside them never splits a group; a `;`
  /// inside a quoted default value DOES split one, so a caller that maps groups
  /// to argument positions must check the group count against
  /// SignatureArityRange. Shared by DispatchResolver (implements ties, rb5-gen)
  /// and the call-side overload narrowing (rb5-ovl).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Called from: DRagLint.Index.CallResolver.ParamShapeKey (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.NarrowByArgShapes (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.NarrowByExactArgTypes (DRagLint.Index.CallResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.NarrowByParamTypes (DRagLint.Index.DispatchResolver.pas)</para>
  /// <para>Calls: Copy, Pos, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.StrUtils.MatchStr, System.SysUtils.CharInSet/2, System.SysUtils.LowerCase/1, System.SysUtils.StringReplace, System.SysUtils.Trim, System.SysUtils.TStringHelper.Split/1</para>
  /// <para>Complexity: 20 (cyclomatic, outer body), 64 lines (full implementation)</para>
  /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
  /// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
  /// <seealso cref="System.Generics.Collections.TList.Add"/>
  /// <seealso cref="System.Generics.Collections.TList.Create"/>
  /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  function ParamTypeKey(const ASignature: string): string;

implementation

uses
  DRagLint.Core.FileTime,
  System.Diagnostics, // TStopwatch -- the 151 PF calls-stage profile
  System.Generics.Defaults, // IComparer -- OrderCandidates
  System.Math,     // Min -- ResolveAccessor's declaring-line range
  System.StrUtils, // B1: StartsText / SplitString, used by SignatureArityRange
  System.RegularExpressions, // rb5-ovl: ArgShapeOfText's number literals
  TreeSitter,      // 1.8.0: the with scope parses a file's `with` statements
  TreeSitterLib,
  DRagLint.Core.Encoding,    // EnsureUtf8Bytes -- the indexer's own transcoding
  DRagLint.Analysis.Purity,  // LexCallArguments -- the shared argument lexer (rb5-ovl)
  DRagLint.Preprocess.Types; // NormalizeLoneCR -- the indexer's own row counting

{ Declared HERE, in the implementation, for the reason DRagLint.Diagnostics.
  ParseCache gives: DRagLint.Parser.Delphi13 exports the same import from its
  interface, and a second interface export would make any unit using both pick
  whichever came last in its uses clause. }
function TreeSitterDelphi13: PTSLanguage; cdecl; external 'tree-sitter-delphi13' name 'tree_sitter_delphi13';

const
  // The set of type-defining kinds a receiver can be typed to.
  TYPE_KINDS: TSymbolKindSet = [skClass, skInterface, skRecord];
  // Method-shaped children we accept as a call target on a resolved type.
  METHOD_KINDS: TSymbolKindSet = [skMethod, skProcedure, skFunction, skConstructor, skDestructor];
  // The `overload` token inside a space-padded symbols.directives value.
  DIRECTIVE_OVERLOAD_TOKEN = ' overload ';
  // The `override` token: an override hides nothing but its overridden twin.
  DIRECTIVE_OVERRIDE_TOKEN = ' override ';

// True when C can start / continue a Pascal identifier.
function IsIdentStart(C: Char): Boolean; inline;
begin
  Result:= (C = '_') or ((C >= 'A') and (C <= 'Z')) or ((C >= 'a') and (C <= 'z'));
end;

function IsIdentPart(C: Char): Boolean; inline;
begin
  Result:= IsIdentStart(C) or ((C >= '0') and (C <= '9'));
end;

// v14 (D5): walk left from the dot preceding a call to capture the receiver.
// Handles: dotted identifier chains (A.B.C), a bracket-balanced trailing group
// ((expr) / [idx]) for cast / index / function-return receivers. Stops at the
// first boundary that cannot be part of a primary expression.
function ExtractReceiverExpr(const ASourceLine: string; ARefCol: Integer): string;
var
  Line : string ;
  I    : Integer;
  StopL: Integer; // leftmost captured index (inclusive)
  Depth: Integer;
  Ch   : Char   ;
begin
  Result:= '';
  Line  := ASourceLine;
  // ARefCol is 1-based at the method name; the char just before it must be '.'
  // for this to be a dotted call. Guard the bounds first.
  if (ARefCol <= 1) or (ARefCol > Length(Line) + 1) then Exit;
  I:= ARefCol - 1; // index of the char immediately before the method name
  if (I < 1) or (I > Length(Line)) or (Line[I] <> '.') then Exit; // bare / non-dotted
  // Now capture the primary expression ending at I-1 (just left of the dot),
  // skipping whitespace between the receiver and the dot.
  I:= I - 1;
  while (I >= 1) and (Line[I] = ' ') do Dec(I);
  if I < 1 then Exit;
  StopL:= I + 1; // will be overwritten as we consume tokens
  // Loop: consume a selector segment (identifier or bracket group), then if the
  // next char left is a '.', consume the dot and keep going (dotted chain).
  while I >= 1 do
  begin
    Ch:= Line[I];
    if Ch = '>' then
    begin
      // GENERIC ARGUMENT LIST: 'TArray<string>.Create', 'TPair<string,
      // Integer>.Create'. Without this the scan breaks on '>' and returns '',
      // which is the SAME value a bare call yields -- so every generic
      // construction looked unqualified and was offered as a caller of every
      // symbol sharing its leaf name. Measured on this repo: the three residual
      // false callers left on TQueryRule.Create after the v20 receiver filter
      // were all TArray<>/TPair<> constructions.
      //
      // Safe against '>' the COMPARISON operator, because this scan only ever
      // looks at the character immediately left of the receiver's dot: in
      // 'X > Y.Foo' that character is 'Y', and in '(A > B).Foo' it is ')'. A '>'
      // can land here only as the close of a generic argument list.
      Depth:= 0;
      while I >= 1 do
      begin
        if Line[I] = '>' then Inc(Depth)
        else if Line[I] = '<' then
        begin
          Dec(Depth);
          if Depth = 0 then Break;
        end;
        Dec(I);
      end;
      if Depth <> 0 then Exit; // unbalanced -> give up (return '')
      StopL:= I;
      // The '<' group is preceded by the generic type's own name: TArray<...>.
      Dec(I);
      while (I >= 1) and IsIdentPart(Line[I]) do begin StopL:= I; Dec(I); end;
    end
    else if (Ch = ')') or (Ch = ']') then
    begin
      // Balanced bracket group: walk left to its matching opener.
      Depth:= 0;
      while I >= 1 do
      begin
        if (Line[I] = ')') or (Line[I] = ']') then Inc(Depth)
        else if (Line[I] = '(') or (Line[I] = '[') then
        begin
          Dec(Depth);
          if Depth = 0 then Break;
        end;
        Dec(I);
      end;
      if Depth <> 0 then Exit; // unbalanced -> give up (return '')
      StopL:= I;
      // A '(' or '[' group may be preceded by an identifier: TName(expr) or Arr[i].
      Dec(I);
      // X1: `LCaps [LRole].Style` -- Delphi allows blanks before a subscript.
      // Only for '[': a blank before '(' may separate a keyword from a group.
      if (I >= 1) and (Line[I] = ' ') and (Line[StopL] = '[') then
      begin
        var J: Integer:= I;
        while (J >= 1) and (Line[J] = ' ') do Dec(J);
        if (J >= 1) and IsIdentPart(Line[J]) then I:= J;
      end;
      while (I >= 1) and IsIdentPart(Line[I]) do begin StopL:= I; Dec(I); end;
    end
    else if IsIdentPart(Ch) then
    begin
      while (I >= 1) and IsIdentPart(Line[I]) do begin StopL:= I; Dec(I); end;
    end
    else if Ch = '^' then
    begin
      // X1: a POSTFIX DEREFERENCE -- `P^.K`, `A[i]^.K`. Keep the '^' and consume
      // the operand to its left as the same selector segment. Before this the
      // scan broke here and returned '' -- the value a BARE call yields -- so
      // `P^.Ping;` resolved as a bare call on the enclosing class.
      StopL:= I;
      Dec(I);
      Continue;
    end
    else
      Break; // not part of a primary expression
    // Continue a dotted chain only when a '.' immediately precedes (allowing no
    // spaces -- dotted member access is written tight in practice).
    if (I >= 1) and (Line[I] = '.') then
    begin
      StopL:= I;
      Dec(I);
    end
    else
      Break;
  end;
  Result:= Trim(Copy(Line, StopL, ARefCol - 1 - StopL));
  // Copy above spans [StopL .. (ARefCol-2)] i.e. everything up to but excluding
  // the '.' before the method name. Length = (ARefCol-1) - StopL.
end;

// v159 RESOLVE: the code part of a PREVIOUS source line -- the text left of a
// `//` that neither a string literal nor a `{ }` / `(* *)` comment holds. Only
// a line comment can end a line on a '.', so only it needs cutting; `{ }` /
// `(* *)` end on '}' / ')'. A quote inside a brace comment (`{ don't }`) is no
// string start (REV-159 N1: it kept the `//` text and declined the next bare
// call). Pinned by DLTester DLT.CR.ChainContinuedBind PC2 + PC5.
function CodeOfLine(const ALine: string): string;
var
  I      : Integer;
  InStr  : Boolean;
  Closer : string;
begin
  InStr:= False;
  Closer:= '';
  I:= 1;
  while I < Length(ALine) do
  begin
    if Closer <> '' then
    begin
      if Copy(ALine, I, Length(Closer)) = Closer then
      begin
        Inc(I, Length(Closer) - 1);
        Closer:= '';
      end;
    end
    else if ALine[I] = '''' then InStr:= not InStr
    else if not InStr then
    begin
      if (ALine[I] = '/') and (ALine[I + 1] = '/') then Exit(Copy(ALine, 1, I - 1));
      if ALine[I] = '{' then Closer:= '}'
      else if (ALine[I] = '(') and (ALine[I + 1] = '*') then
      begin
        Closer:= '*)';
        Inc(I);
      end;
    end;
    Inc(I);
  end;
  Result:= ALine;
end;

// v159 RESOLVE: True when the first non-blank character left of the name at
// (ALine, ACol) -- reading back across line breaks, past one '&' escape -- is a
// single '.', so the name is a MEMBER of a receiver ExtractReceiverExpr cannot
// read: a chain continued from an earlier line (`S` / `.Replace(..)` / `.M`)
// whose text also passed the parser's receiver_text cap (T-11), or a receiver
// the one-line scan stops at. '..' (a range bound) is not a member dot.
// Before this such a call read as BARE and bound to an unrelated unit routine
// of the same name. Pinned by tests\callresolve\DLTester DLT.CR.ChainContinuedBind.
function DotQualifiedName(ALines: TStringList; ALine, ACol: Integer): Boolean;
var
  L, I: Integer;
  S   : string;
begin
  Result:= False;
  if (ALines = nil) or (ALine < 1) or (ALine > ALines.Count) then Exit;
  L:= ALine;
  S:= ALines[L - 1];
  I:= ACol - 1;
  if I > Length(S) then I:= Length(S);
  if (I >= 1) and (S[I] = '&') then Dec(I);
  while L >= 1 do
  begin
    while (I >= 1) and CharInSet(S[I], [' ', #9]) do Dec(I);
    if I >= 1 then Exit((S[I] = '.') and ((I = 1) or (S[I - 1] <> '.')));
    Dec(L);
    if L < 1 then Break;
    S:= CodeOfLine(ALines[L - 1]);
    I:= Length(S);
  end;
end;
// v14 (D5): recognize the two hard-cast receiver shapes so kind 6 can take the
// cast TARGET type directly. '(EXPR as TName)' -> TName; 'TName(EXPR)' -> TName.
// Only fires on an outermost single cast; nested / chained shapes return False.
function TryParseCastTarget(const AReceiverExpr: string; out ATypeName: string): Boolean;
var
  S      : string ;
  P, Q   : Integer;
  AsPos  : Integer;
  Inner  : string ;
  TypeTok: string ;
  I      : Integer;
begin
  Result  := False;
  ATypeName:= '';
  S:= Trim(AReceiverExpr);
  if S = '' then Exit;
  // Shape A: '(EXPR as TName)' -- outermost parens, a top-level ' as ' inside.
  if (S[1] = '(') and (S[Length(S)] = ')') then
  begin
    Inner:= Copy(S, 2, Length(S) - 2);
    // Find a top-level ' as ' (depth 0) in Inner.
    var Depth: Integer:= 0;
    AsPos:= 0;
    I:= 1;
    while I <= Length(Inner) - 3 do
    begin
      case Inner[I] of
        '(', '[': Inc(Depth);
        ')', ']': Dec(Depth);
      end;
      if (Depth = 0) and (I > 1) and (Inner[I] = ' ') and
         SameText(Copy(Inner, I + 1, 2), 'as') and (I + 3 <= Length(Inner)) and
         (Inner[I + 3] = ' ') then
      begin
        AsPos:= I;
        Break;
      end;
      Inc(I);
    end;
    if AsPos > 0 then
    begin
      TypeTok:= Trim(Copy(Inner, AsPos + 4, MaxInt));
      // TypeTok should be a (possibly dotted) type name -- take its leading token.
      P:= 1;
      while (P <= Length(TypeTok)) and (IsIdentPart(TypeTok[P]) or (TypeTok[P] = '.')) do Inc(P);
      TypeTok:= Copy(TypeTok, 1, P - 1);
      if TypeTok <> '' then begin ATypeName:= TypeTok; Exit(True); end;
    end;
  end;
  // Shape B: 'TName(EXPR)' -- leading identifier then a balanced paren to the end.
  if (Length(S) >= 3) and IsIdentStart(S[1]) then
  begin
    P:= 1;
    while (P <= Length(S)) and (IsIdentPart(S[P]) or (S[P] = '.')) do Inc(P);
    if (P <= Length(S)) and (S[P] = '(') and (S[Length(S)] = ')') then
    begin
      TypeTok:= Copy(S, 1, P - 1);
      // Ensure the paren that opens at P matches the final ')' (single outer cast).
      var Depth2: Integer:= 0;
      Q:= 0;
      for I:= P to Length(S) do
      begin
        if S[I] = '(' then Inc(Depth2)
        else if S[I] = ')' then
        begin
          Dec(Depth2);
          if Depth2 = 0 then begin Q:= I; Break; end;
        end;
      end;
      if (Q = Length(S)) and (TypeTok <> '') then begin ATypeName:= TypeTok; Exit(True); end;
    end;
  end;
end;

// B1 -------------------------------------------------------------------------
// Overload separation by argument count. Both helpers are PURE (no store, no
// cache) so they can be reasoned about on their own; the policy that uses them
// lives in LookupMethodOnType, which states when they are allowed to decide.

const
  // A single call's argument list may span lines, but not arbitrarily many. The
  // budget bounds the damage when a source file is mis-lexed (an unterminated
  // string, a preprocessor construct we do not model): rather than walking to
  // EOF for every unbalanced site in a large corpus, give up and report the
  // count as unknown, which falls back to pre-B1 behaviour.
  ARGSCAN_MAX_LINES = 60;

function CountCallArgs(ALines: TStrings; ALine, ACol: Integer; out AKnown: Boolean): Integer;
var
  Li, Ci  : Integer;
  Depth   : Integer;
  Commas  : Integer;
  Scanned : Integer;
  InStr   : Boolean;
  InBrace : Boolean; // { ... }
  InParStar: Boolean; // (* ... *)
  Cur     : string ;
  C       : Char   ;
  SawArg  : Boolean;

  { Advance one character, crossing to the next line when the current one runs
    out. False when the budget is spent or the file ends. }
  function Next: Boolean;
  begin
    Inc(Ci);
    while Ci > Length(Cur) do
    begin
      Inc(Li);
      Inc(Scanned);
      if (Li >= ALines.Count) or (Scanned > ARGSCAN_MAX_LINES) then Exit(False);
      Cur:= ALines[Li];
      Ci := 1;
      { A line comment ends AT the newline, so crossing a line clears it. }
      if Ci <= Length(Cur) then Break;
    end;
    Result:= True;
  end;

begin
  AKnown := False;
  Result := 0;
  if (ALines = nil) or (ALine < 1) or (ALine > ALines.Count) or (ACol < 1) then Exit;

  Li := ALine - 1;
  Cur:= ALines[Li];
  Ci := ACol;
  if Ci > Length(Cur) then Exit;
  Scanned:= 0;

  { 1. step over the callee identifier itself. }
  while (Ci <= Length(Cur)) and IsIdentPart(Cur[Ci]) do Inc(Ci);

  { 2. skip whitespace and comments to the first significant character -- a call
       may legally carry a brace comment between the name and its arguments. }
  InBrace  := False;
  InParStar:= False;
  while True do
  begin
    if Ci > Length(Cur) then
    begin
      if not Next then Exit; { ran out before finding anything significant }
      Continue;
    end;
    C:= Cur[Ci];
    if InBrace then
    begin
      if C = '}' then InBrace:= False;
      Inc(Ci);
      Continue;
    end;
    if InParStar then
    begin
      if (C = '*') and (Ci < Length(Cur)) and (Cur[Ci + 1] = ')') then begin InParStar:= False; Inc(Ci); end;
      Inc(Ci);
      Continue;
    end;
    if C = '{' then begin InBrace:= True; Inc(Ci); Continue; end;
    if (C = '(') and (Ci < Length(Cur)) and (Cur[Ci + 1] = '*') then
    begin InParStar:= True; Inc(Ci, 2); Continue; end;
    if (C = '/') and (Ci < Length(Cur)) and (Cur[Ci + 1] = '/') then
    begin { line comment: jump to the next line } Ci:= Length(Cur) + 1; Continue; end;
    if (C = ' ') or (C = #9) then begin Inc(Ci); Continue; end;
    Break;
  end;

  { 3. No '(' means a PAREN-LESS call -- legal in Pascal, and it passes nothing. }
  if Cur[Ci] <> '(' then
  begin
    AKnown:= True;
    Exit(0);
  end;

  { 4. Walk the argument list, counting separators at depth 1 only. '[' shares
       the depth counter because a comma inside an index expression is not an
       argument separator either. }
  Depth := 0;
  Commas:= 0;
  InStr := False;
  SawArg:= False;
  while True do
  begin
    if Ci > Length(Cur) then
    begin
      if not Next then Exit; { never closed -> AKnown stays False }
      { a line comment and a string literal both end at the newline }
      InStr:= False;
      Continue;
    end;
    C:= Cur[Ci];

    if InStr then
    begin
      { '' inside a literal is an escaped quote; toggling twice handles it. }
      if C = '''' then InStr:= False;
      Inc(Ci);
      Continue;
    end;
    if InBrace then
    begin
      if C = '}' then InBrace:= False;
      Inc(Ci);
      Continue;
    end;
    if InParStar then
    begin
      if (C = '*') and (Ci < Length(Cur)) and (Cur[Ci + 1] = ')') then begin InParStar:= False; Inc(Ci); end;
      Inc(Ci);
      Continue;
    end;

    case C of
      '''': InStr:= True;
      '{' : InBrace:= True;
      '(' :
        if (Ci < Length(Cur)) and (Cur[Ci + 1] = '*') then begin InParStar:= True; Inc(Ci); end
        else Inc(Depth);
      '[' : Inc(Depth);
      ']' : Dec(Depth);
      ')' :
        begin
          Dec(Depth);
          if Depth = 0 then
          begin
            AKnown:= True;
            Result:= if SawArg then Commas + 1 else 0;
            Exit;
          end;
        end;
      ',' : if Depth = 1 then Inc(Commas);
      '/' : if (Ci < Length(Cur)) and (Cur[Ci + 1] = '/') then
            begin Ci:= Length(Cur); { skip to EOL; the += 1 below lands past it } end;
    end;

    { Anything that is not whitespace, and not the opening paren itself, proves
      the list is non-empty -- so `M()` counts 0 while `M( X )` counts 1. }
    if (Depth >= 1) and (C <> '(') and (C <> ' ') and (C <> #9) then SawArg:= True;

    Inc(Ci);
  end;
end;

function SignatureArityRange(const ASignature: string; out AMin, AMax: Integer): Boolean;
var
  I, Depth, Start: Integer;
  Inner : string ;
  Groups: TStringList;
  G, Names: string;
  InStr : Boolean;
  HasDefault: Boolean;
  N, K  : Integer;
  Part  : string ;
begin
  AMin  := 0;
  AMax  := 0;
  Result:= False;

  { A routine with NO parameter list has no parens at all ('': Integer' or ''),
    and accepts exactly zero arguments -- a real answer, not a parse failure. }
  I:= Pos('(', ASignature);
  if I = 0 then Exit(True);

  { Balanced extract of the parameter list. A default value can itself contain
    parens ('= TFoo.Create'), so counting is the only safe way to find the end. }
  Depth := 0;
  InStr := False;
  Start := I + 1;
  Inner := '';
  for K:= I to Length(ASignature) do
  begin
    if InStr then
    begin
      if ASignature[K] = '''' then InStr:= False;
      Continue;
    end;
    case ASignature[K] of
      '''': InStr:= True;
      '(' : Inc(Depth);
      ')' :
        begin
          Dec(Depth);
          if Depth = 0 then
          begin
            Inner:= Copy(ASignature, Start, K - Start);
            Break;
          end;
        end;
    end;
  end;
  if Depth <> 0 then Exit; { unbalanced -> refuse to answer }
  if Trim(Inner) = '' then Exit(True); { '()' -> zero parameters }

  { Split at TOP-LEVEL ';' -- one group per declared parameter clause. }
  Groups:= TStringList.Create;
  try
    Depth := 0;
    InStr := False;
    Start := 1;
    for K:= 1 to Length(Inner) do
    begin
      if InStr then
      begin
        if Inner[K] = '''' then InStr:= False;
        Continue;
      end;
      case Inner[K] of
        '''': InStr:= True;
        '(', '[': Inc(Depth);
        ')', ']': Dec(Depth);
        ';': if Depth = 0 then
             begin
               Groups.Add(Copy(Inner, Start, K - Start));
               Start:= K + 1;
             end;
      end;
    end;
    Groups.Add(Copy(Inner, Start, Length(Inner) - Start + 1));

    for G in Groups do
    begin
      if Trim(G) = '' then Continue;
      HasDefault:= G.Contains('=');
      { Names are everything left of the first ':'. An untyped 'var X' group has
        no colon at all, in which case the whole group is names. }
      K:= Pos(':', G);
      Names:= if K > 0 then Copy(G, 1, K - 1) else G;
      Names:= Trim(Names);
      { Drop one leading parameter modifier. }
      for Part in TArray<string>.Create('const ', 'var ', 'out ') do
        if StartsText(Part, Names) then
        begin
          Names:= Trim(Copy(Names, Length(Part) + 1, MaxInt));
          Break;
        end;
      N:= 0;
      for Part in SplitString(Names, ',') do
        if Trim(Part) <> '' then Inc(N);
      if N = 0 then Continue;
      Inc(AMax, N);
      if not HasDefault then Inc(AMin, N);
    end;
  finally
    Groups.Free;
  end;
  Result:= True;
end;

{ TCallResolver }

constructor TCallResolver.Create(const AStore: ISymbolStore;
  const AExtraStores: TArray<ISymbolStore>);
begin
  inherited Create;
  FProfileOn:= GetEnvironmentVariable('DRAGLINT_PROFILE_CALLS') <> ''; { 151 PF }
  FForInIntrinsicOff:= GetEnvironmentVariable('DRAGLINT_FORIN_INTRINSIC_OFF') = '1'; { 1.61 EXT item 11 }
  FStore      := AStore;
  FExtraStores:= AExtraStores;
  FNameToCands:= TObjectDictionary<string, TList<TSymbol>>.Create([doOwnsValues]);
  FNameToRoutines:= TObjectDictionary<string, TList<TSymbol>>.Create([doOwnsValues]);
  FNameToEnumValues:= TObjectDictionary<string, TList<TEnumValueDecl>>.Create([doOwnsValues]);
  FNameToUnitValues:= TObjectDictionary<string, TList<TSymbol>>.Create([doOwnsValues]);
  FEnumStats  := Default(TEnumResolveStats);
  FParenlessStats:= Default(TParenlessResolveStats);
  FFileScope  := TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  FIncHost    := TDictionary<Int64, TIncludeHostRow>.Create;
  FIncHosts   := TObjectDictionary<Int64, TList<TIncludeHostRow>>.Create([doOwnsValues]);
  FSlotsFile  := -1;
  FHostBindings:= TDictionary<TRefHostKey, Int64>.Create;
  FRefHosts   := TObjectDictionary<Int64, TList<TIncludeHostRow>>.Create([doOwnsValues]);
  FSymHost    := TDictionary<Int64, Int64>.Create;
  FChildCache := TObjectDictionary<Int64, TList<TSymbol>>.Create([doOwnsValues]);
  FLineCache  := TObjectDictionary<Int64, TStringList>.Create([doOwnsValues]);
  FStaleFiles := TDictionary<Int64, Boolean>.Create;
  FWith.Statements     := TDictionary<Int64, TArray<TWithStatement>>.Create;
  FWith.SurfaceComplete:= TDictionary<Int64, Boolean>.Create;
  FRows.Symbols        := TDictionary<Int64, TSymbol>.Create;
  FRows.Ancestors      := TDictionary<Int64, TArray<TTypeAncestor>>.Create;
  FWith.Stats          := Default(TWithScopeStats);
  FMemberReadStats:= Default(TMemberReadStats);
  FUnitFileOf := TDictionary<string, Int64>.Create;
  FWriteScopes:= TDictionary<Int64, TWriteScope>.Create;
  FLocalDecls := TDictionary<Int64, string>.Create;
  FInlineInitTypes:= TDictionary<Int64, string>.Create;
  FTargetStaticTypes:= TDictionary<Int64, TRefStaticType>.Create;
  FFileTypes  := TDictionary<Int64, TArray<TSymbol>>.Create;
  FWriteStats := Default(TWriteResolveStats);
  FOracle    := TLibraryOracle.Create(AExtraStores);
  FOracle.SetShadow(AStore); { 1.67 COND-ORACLE: this index's project copies shadow the library's files }
  FReceiverStats  := Default(TReceiverStats);
  FFileUses  := TDictionary<Int64, TArray<string>>.Create;
  FDeclFileUses:= TDictionary<Int64, TArray<TUnitUse>>.Create;
  FSiteUsesFile:= -1; { 1.69 PERF-INDEX3: no file cached yet }
  FDprUses   := [];
  FDprLoaded := False;
  FLibTypeHelpers:= TDictionary<string, TArray<THelperEdge>>.Create;
  FKeptRefs  := TDictionary<Int64, TReference>.Create;
  FKeptFileId:= 0;
  FCopyFiles := TDictionary<Int64, Boolean>.Create;
  if (AStore <> nil) and AStore.HasProjectCopies then
    for var Copied: TProjectCopyRow in AStore.GetProjectCopies do
      if Copied.FileId > 0 then FCopyFiles.AddOrSetValue(Copied.FileId, True);
  BuildMaps;
end;

function TCallResolver.HasLibraryStore: Boolean;
begin
  Result:= Length(FExtraStores) > 0;
end;

procedure TCallResolver.KeepStoredExternal(const ACallRef: TReference; var AEdge: TCallEdge);
var
  Stored: TReference;
begin
  if HasLibraryStore or (ACallRef.Id <= 0) then Exit;
  if FKeptFileId <> ACallRef.FileId then
  begin
    FKeptRefs.Clear;
    FKeptFileId:= ACallRef.FileId;
    for var R: TReference in FStore.GetReferencesFromFile(ACallRef.FileId) do
      if R.ExternalTarget <> '' then FKeptRefs.AddOrSetValue(R.Id, R);
  end;
  if not FKeptRefs.TryGetValue(ACallRef.Id, Stored) then Exit;
  AEdge.ExternalTarget:= Stored.ExternalTarget;
  AEdge.ExternalKind  := Stored.ExternalKind;
  if (AEdge.ReceiverTypeText = '') and (Stored.ReceiverTypeText <> '') then
    AEdge.ReceiverTypeText:= Stored.ReceiverTypeText;
end;

procedure TCallResolver.AdoptCopyAnswer(const ARef: TReference; AArgCount: Integer; AArgsKnown: Boolean;
  var AEdge: TCallEdge);
var
  Conf: string;
begin
  if (AEdge.ExternalTarget = '') or (FOracle.LastLocalId <= 0) or (FOracle.LastKind <> '') then Exit;
  var Hit: TSymbol:= SymbolById(FOracle.LastLocalId);
  if (Hit.Id <= 0) or (Hit.ParentId <= 0) or (SymbolById(Hit.ParentId).Kind not in [skClass, skRecord, skInterface]) then
    Exit;
  var Owner : Int64  := Hit.ParentId;
  var Target: Int64  := 0;
  var Member: TSymbol:= Default(TSymbol);
  if Hit.Kind in [skProperty, skField] then
  begin
    if SameText(ARef.Kind, 'member-access') then Member:= LookupMemberOnType(Owner, ARef.NameText);
  end
  else Target:= LookupMethodOnType(Owner, ARef.NameText, AArgCount, AArgsKnown, Conf);
  if (Target <= 0) and (Member.Id <= 0) then Exit; { the project's own lookup declines: keep the copy's name }
  AEdge.ExternalTarget:= '';
  AEdge.ExternalKind  := '';
  if Target > 0 then
  begin
    { rung 3, on the copy's declaring type }
    AEdge.TargetSymbolId:= Target;
    AEdge.Confidence    := Conf;
    if SameText(ARef.Kind, 'member-access') and IsAddressTakenProcedure(ARef, Target) then
      if SameText(Conf, 'certain') then
      begin
        AEdge.EdgeKind:= CALL_EDGE_KIND_ADDRESS;
        Inc(FAddressEdges);
      end
      else AEdge.ValueOnly:= True;
    Exit;
  end;
  { rung 3b: a property or field, its mode and accessor }
  AEdge.TargetSymbolId:= Member.Id;
  AEdge.Confidence    := 'certain';
  AEdge.MemberMode    := MemberAccessMode(ARef);
  if AEdge.MemberMode = '' then AEdge.MemberMode:= 'read';
  if Member.Kind = skProperty then
  begin
    var Acc: TSymbol:= ResolveAccessor(Member, AEdge.MemberMode);
    if Acc.Id > 0 then
    begin
      AEdge.AccessorSymbolId:= Acc.Id;
      AEdge.AccessorKind    := (if Acc.Kind = skField then 'field' else 'method');
    end;
  end;
end;

const
  { 151 PF: ProfileLines' names, one per TCallProfSlot, in declaration order. }
  CALL_PROF_NAMES: array[TCallProfSlot] of string = ('stream main', 'stream enum-values',
    'stream parenless', 'stream member-reads', 'stream value-reads', 'stream type-uses',
    'stream exception-types', 'stream enum-casts', 'stream type-reads', 'stream writes',
    'stream arg-uses', 'stream ref-types', 'stream ref-receivers', 'TypeReceiverCore',
    'TypeOfSelectorChain', 'BindExternally', 'BindExternally.DeclUses', 'ResolveTypeNameToSymbol',
    'LookupTypeName', 'LocalInScopeAt', 'LinesOf', 'FileUsesUnits', 'DecideInlineInitType',
    'InlineInitMemberType');

function TCallResolver.ProfBegin(ASlot: TCallProfSlot): Int64;
begin
  Result:= 0;
  if not FProfileOn then Exit;
  Inc(FProfHits[ASlot]);
  Inc(FProfDepth[ASlot]);
  if FProfDepth[ASlot] = 1 then Result:= TStopwatch.GetTimeStamp;
end;

procedure TCallResolver.ProfEnd(ASlot: TCallProfSlot; AMark: Int64);
begin
  if not FProfileOn then Exit;
  Dec(FProfDepth[ASlot]);
  if AMark <> 0 then Inc(FProfTicks[ASlot], TStopwatch.GetTimeStamp - AMark);
end;

function TCallResolver.ProfileLines: TArray<string>;
begin
  Result:= [];
  for var S: TCallProfSlot:= Low(TCallProfSlot) to High(TCallProfSlot) do
    if FProfHits[S] > 0 then
      Result:= Result + [Format('%-26s %8.2f s %10d entries',
        [CALL_PROF_NAMES[S], FProfTicks[S] / TStopwatch.Frequency, FProfHits[S]])];
end;

destructor TCallResolver.Destroy;
begin
  FKeptRefs.Free;
  FLibTypeHelpers.Free;
  FFileUses.Free;
  FDeclFileUses.Free;
  FOracle.Free;
  FRows.Ancestors     .Free;
  FRows.Symbols       .Free;
  FWith.SurfaceComplete.Free;
  FWith.Statements    .Free;
  FLineCache .Free;
  FUnitFileOf.Free;
  FFileTypes.Free;
  FLocalDecls.Free;
  FInlineInitTypes.Free;
  FTargetStaticTypes.Free;
  FWriteScopes.Free;
  FStaleFiles.Free;
  FChildCache.Free;
  FFileScope .Free;
  FIncHost.Free;
  FUnitFiles.Free;
  FIncHosts.Free;
  FHostBindings.Free;
  FRefHosts.Free;
  FSymHost.Free;
  FNameToUnitValues.Free;
  FNameToEnumValues.Free;
  FNameToRoutines.Free;
  FNameToCands.Free;
  FCopyFiles.Free;
  FStore:= nil;
  inherited;
end;

procedure TCallResolver.BuildMaps;
var
  Cands: TArray<TSymbol>;
  Edges: TArray<TFileScopeEdge>;
  S    : TSymbol   ;
  Lc   : string    ;
  E    : TFileScopeEdge;
begin
  // 1. candidate type symbols by lowercased simple name.
  Cands:= FStore.GetTypeCandidates;
  for S in Cands do
  begin
    Lc:= LowerCase(S.Name);
    if Lc = '' then Continue;
    if not FNameToCands.ContainsKey(Lc) then FNameToCands.Add(Lc, TList<TSymbol>.Create);
    FNameToCands[Lc].Add(S);
  end;
  // 1b. Option 4: candidate UNIT-LEVEL routines by lowercased name. Same shape
  // as the type map above, and built in the same single pass over the DB so the
  // resolver still costs two bulk reads rather than a query per call site.
  for S in FStore.GetUnitLevelRoutines do
  begin
    Lc:= LowerCase(S.Name);
    if Lc = '' then Continue;
    if not FNameToRoutines.ContainsKey(Lc) then FNameToRoutines.Add(Lc, TList<TSymbol>.Create);
    FNameToRoutines[Lc].Add(S);
  end;
  // 1c. 2026-09-23 (enum-value-ref-binding): the enum-value CANDIDATE map and
  // the unit-level const/var SHADOW map, built in the same single pass for the
  // same reason -- the enum-value rules are consulted per candidate ref over a
  // whole-DB stream, so both sets are bulk-read once here or paid for per ref.
  for var EV: TEnumValueDecl in FStore.GetEnumValueSymbols do
  begin
    Lc:= LowerCase(EV.Name);
    if Lc = '' then Continue;
    if not FNameToEnumValues.ContainsKey(Lc) then FNameToEnumValues.Add(Lc, TList<TEnumValueDecl>.Create);
    FNameToEnumValues[Lc].Add(EV);
  end;
  for S in FStore.GetUnitLevelValueDecls do
  begin
    Lc:= LowerCase(S.Name);
    if Lc = '' then Continue;
    if not FNameToUnitValues.ContainsKey(Lc) then FNameToUnitValues.Add(Lc, TList<TSymbol>.Create);
    FNameToUnitValues[Lc].Add(S);
  end;
  // 2. per-file in-scope target file ids from the uses graph.
  Edges:= FStore.GetUnitScopeEdges;
  for E in Edges do
  begin
    if not FFileScope.ContainsKey(E.FileId) then FFileScope.Add(E.FileId, TList<Int64>.Create);
    FFileScope[E.FileId].Add(E.TargetFileId);
  end;
  BuildIncludeScope;  { 152c RINC }
  OrderCandidates;
end;

{ 1.71 IDORDER: an ambiguous name binds to the FIRST candidate of its list (PickFromMatches), and the bulk reads answer
  in row-id order, the order the files were stored in. The lists are put in file-path order, so one source gives one
  answer. Sorted here by an integer rank and not in the SQL: only a name with several candidates pays. }
procedure TCallResolver.OrderCandidates;
begin
  var Rank: TDictionary<Int64, Integer>:= TDictionary<Int64, Integer>.Create;
  try
    var RankOf: TFunc<Int64, Integer>:= function(AFileId: Int64): Integer
      begin
        if not Rank.TryGetValue(AFileId, Result) then Result:= MaxInt;
      end;
    for var FileId: Int64 in FStore.GetAllFileIds do Rank.Add(FileId, Rank.Count); { by path }
    var BySymbol: IComparer<TSymbol>:= TComparer<TSymbol>.Construct(
      function(const L, R: TSymbol): Integer
      begin
        Result:= CompareValue(RankOf(L.FileId), RankOf(R.FileId));
        if Result = 0 then Result:= CompareValue(L.StartLine, R.StartLine);
        if Result = 0 then Result:= CompareValue(L.Id, R.Id);
      end);
    for var Map: TObjectDictionary<string, TList<TSymbol>> in [FNameToCands, FNameToRoutines, FNameToUnitValues] do
      for var List: TList<TSymbol> in Map.Values do
        if List.Count > 1 then List.Sort(BySymbol);
    var ByEnumValue: IComparer<TEnumValueDecl>:= TComparer<TEnumValueDecl>.Construct(
      function(const L, R: TEnumValueDecl): Integer
      begin
        Result:= CompareValue(RankOf(L.FileId), RankOf(R.FileId));
        if Result = 0 then Result:= CompareValue(L.Id, R.Id);
      end);
    for var Values: TList<TEnumValueDecl> in FNameToEnumValues.Values do
      if Values.Count > 1 then Values.Sort(ByEnumValue);
  finally
    Rank.Free;
  end;
end;

procedure TCallResolver.BuildIncludeScope;

  procedure AddEdge(AFrom, ATo: Int64);
  begin
    if not FFileScope.ContainsKey(AFrom) then FFileScope.Add(AFrom, TList<Int64>.Create);
    if FFileScope[AFrom].IndexOf(ATo) < 0 then FFileScope[AFrom].Add(ATo);
  end;

  procedure AddCand(AMap: TObjectDictionary<string, TList<TSymbol>>; const ASym: TSymbol);
  var
    Lc: string;
  begin
    Lc:= LowerCase(ASym.Name);
    if Lc = '' then Exit;
    if not AMap.ContainsKey(Lc) then AMap.Add(Lc, TList<TSymbol>.Create);
    AMap[Lc].Add(ASym);
  end;

  function HasHost(AList: TList<TIncludeHostRow>; AHostFileId: Int64): Boolean;
  begin
    Result:= False;
    for var R: TIncludeHostRow in AList do
      if R.HostFileId = AHostFileId then Exit(True);
  end;

var
  H, Prev: TIncludeHostRow;
  IntfInc: TObjectDictionary<Int64, TList<Int64>>;
  Incs   : TList<Int64>;
  L      : TList<Int64>;
  S      : TSymbol;
  N, I   : Integer;
begin
  IntfInc:= TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  try
    for H in FStore.GetIncludeHosts do
    begin
      if not FIncHost.TryGetValue(H.IncFileId, Prev)
         or (SameText(H.Section, 'interface') and not SameText(Prev.Section, 'interface')) then
        FIncHost.AddOrSetValue(H.IncFileId, H);
      if not FIncHosts.ContainsKey(H.IncFileId) then FIncHosts.Add(H.IncFileId, TList<TIncludeHostRow>.Create);
      if not HasHost(FIncHosts[H.IncFileId], H.HostFileId) then FIncHosts[H.IncFileId].Add(H);
      AddEdge(H.HostFileId, H.IncFileId);
      if not SameText(H.Section, 'interface') then Continue;
      if not IntfInc.ContainsKey(H.HostFileId) then IntfInc.Add(H.HostFileId, TList<Int64>.Create);
      IntfInc[H.HostFileId].Add(H.IncFileId);
    end;
    if FIncHost.Count = 0 then Exit;
    { A unit that uses a host sees the host's interface includes (no key is added here). }
    for L in FFileScope.Values do
    begin
      N:= L.Count;
      for I:= 0 to N - 1 do
        if IntfInc.TryGetValue(L[I], Incs) then
          for var IncId: Int64 in Incs do
            if L.IndexOf(IncId) < 0 then L.Add(IncId);
    end;
  finally
    IntfInc.Free;
  end;
  LoadIncVariantHosts;
  for S in FStore.GetIncludeTopLevelSymbols do
  begin
    if not FIncHost.TryGetValue(S.FileId, H) then Continue;
    var VarHost: Int64;
    { 1.52 EXTINC: a declaration of one define context belongs to a host of that context. }
    if FSymHost.TryGetValue(S.Id, VarHost) then
      for var HR: TIncludeHostRow in FIncHosts[S.FileId] do
        if HR.HostFileId = VarHost then H:= HR;
    var C: TSymbol:= S;
    C.ParentId:= H.HostUnitId;
    C.Section := H.Section;
    FRows.Symbols.Remove(S.Id); { v151 INC: re-read through SymbolById with the include hosts known }
    if C.Kind in [skProcedure, skFunction] then AddCand(FNameToRoutines, C)
    else if C.Kind in [skConstDecl, skVarDecl] then AddCand(FNameToUnitValues, C);
  end;
end;

function TCallResolver.UnitFileOfDecl(AFileId: Int64): Int64;
var
  H: TIncludeHostRow;
begin
  Result:= AFileId;
  if FIncHost.TryGetValue(AFileId, H) then Result:= H.HostFileId;
end;

function TCallResolver.IncludeMethodOwner(AHostUnitId: Int64; const AQualifiedName: string): Int64;
begin
  Result:= AHostUnitId;
  var Segs: TArray<string>:= AQualifiedName.Split(['.']);
  for var I: Integer:= 0 to High(Segs) - 1 do
  begin
    if Result <= 0 then Exit(0);
    Result:= FindChildOfKind(Result, Segs[I], [skClass, skRecord]).Id;
  end;
  if Result = AHostUnitId then Result:= 0;
end;

function TCallResolver.MultiHostRef(const ARef: TReference): Boolean;
var
  L: TList<TIncludeHostRow>;
begin
  Result:= (FCurHost.IncFileId = 0) and (FIncHosts.Count > 0) and FIncHosts.TryGetValue(ARef.FileId, L)
    and ((L.Count > 1) or FRefHosts.ContainsKey(ARef.Id));
end;

function TCallResolver.HostsOfRef(const ARef: TReference): TList<TIncludeHostRow>;
begin
  if not FRefHosts.TryGetValue(ARef.Id, Result) then Result:= FIncHosts[ARef.FileId];  // dl:ok dictionary-get-without-check@bc87 -- v167 LOOPZERO-DL: HostsOfRef is reached only through the AcrossHosts* entries, each gated by MultiHostRef, whose TryGetValue on FIncHosts proved the key
end;

procedure TCallResolver.LoadIncVariantHosts;
var
  L: TList<TIncludeHostRow>;
begin
  FRefHosts.Clear;
  FSymHost.Clear;
  for var V: TIncVariantHost in FStore.GetIncVariantRefHosts do
  begin
    if not FIncHosts.TryGetValue(V.IncFileId, L) then Continue;
    for var H: TIncludeHostRow in L do
      if H.HostFileId = V.HostFileId then
      begin
        if not FRefHosts.ContainsKey(V.RowId) then FRefHosts.Add(V.RowId, TList<TIncludeHostRow>.Create);
        FRefHosts[V.RowId].Add(H);
      end;
  end;
  for var V: TIncVariantHost in FStore.GetIncVariantSymbolHosts do
    if not FSymHost.ContainsKey(V.RowId) then FSymHost.Add(V.RowId, V.HostFileId);
end;

function TCallResolver.AcrossHosts(const ARef: TReference; AFn: TRefIdFn; out AReason: string): Int64;
var
  Id : Int64 ;
  Why: string;
begin
  Result := 0;
  AReason:= '';
  var First: Boolean:= True;
  var Agree: Boolean:= True;
  try
    for var H: TIncludeHostRow in HostsOfRef(ARef) do
    begin
      FCurHost:= H;
      Id:= AFn(ARef, Why);
      NoteHostBinding(ARef.Id, H.HostFileId, Id);
      if First then
      begin
        Result := Id;
        AReason:= Why;
        First  := False;
      end
      else if Agree and (Id <> Result) then
      begin
        { v1511 INC2: no Exit -- every host is still asked, its own answer goes to the side table. }
        Agree  := False;
        Result := 0;
        AReason:= 'include-hosts-disagree';
      end;
    end;
  finally
    FCurHost:= Default(TIncludeHostRow);
  end;
end;

procedure TCallResolver.NoteHostBinding(ARefId, AHostFileId, ASymbolId: Int64);
var
  Key: TRefHostKey;
  Old: Int64      ;
begin
  if ARefId <= 0 then Exit;
  Key.RefId     := ARefId;
  Key.HostFileId:= AHostFileId;
  { The first stream that binds the ref for this host wins, as it does for a single-host ref. }
  if FHostBindings.TryGetValue(Key, Old) and ((Old > 0) or (ASymbolId <= 0)) then Exit;
  FHostBindings.AddOrSetValue(Key, ASymbolId);
end;

function TCallResolver.HostBindings: TArray<TRefHostBinding>;
var
  ByRef: TDictionary<Int64, Boolean>;
  B    : TRefHostBinding;
  N    : Integer;
begin
  ByRef:= TDictionary<Int64, Boolean>.Create;
  try
    for var P: TPair<TRefHostKey, Int64> in FHostBindings do
      if P.Value > 0 then ByRef.AddOrSetValue(P.Key.RefId, True);
    SetLength(Result, FHostBindings.Count);
    N:= 0;
    for var P: TPair<TRefHostKey, Int64> in FHostBindings do
    begin
      if not ByRef.ContainsKey(P.Key.RefId) then Continue;
      B.RefId     := P.Key.RefId;
      B.HostFileId:= P.Key.HostFileId;
      B.SymbolId  := P.Value;
      Result[N]:= B;
      Inc(N);
    end;
    SetLength(Result, N);
  finally
    ByRef.Free;
  end;
end;

function TCallResolver.AcrossHostsEdge(const ARef: TReference; AFn: TRefEdgeFn; out AReason: string): TCallEdge;
var
  E  : TCallEdge;
  Why: string   ;
begin
  Result := Default(TCallEdge);
  AReason:= '';
  var First: Boolean:= True;
  var Agree: Boolean:= True;
  try
    for var H: TIncludeHostRow in HostsOfRef(ARef) do
    begin
      FCurHost:= H;
      E:= AFn(ARef, Why);
      { v1511 INC2: only an answer that would earn refs.symbol_id is a per-host binding. }
      NoteHostBinding(ARef.Id, H.HostFileId,
        if (E.Confidence = '') or SameText(E.Confidence, 'certain') then E.TargetSymbolId else 0);
      if First then
      begin
        Result := E;
        AReason:= Why;
        First  := False;
      end
      else if Agree and ((E.TargetSymbolId <> Result.TargetSymbolId) or (E.ReceiverTypeSymbolId <> Result.ReceiverTypeSymbolId)
              or not SameText(E.ExternalTarget, Result.ExternalTarget)) then
      begin
        { v1511 INC2: no Exit -- every host is still asked, its own answer goes to the side table. }
        Agree:= False;
        Result.TargetSymbolId      := 0;
        Result.ReceiverTypeSymbolId:= 0;
        Result.ExternalTarget      := '';
        Result.ExternalKind        := '';
        { A member edge without a target must not reach WriteMemberAccess (symbol id 0 breaks its foreign key). }
        Result.MemberMode          := '';
        Result.AccessorSymbolId    := 0;
        Result.AccessorKind        := '';
        Result.ValueOnly           := False;
        Result.EdgeKind            := ''; { 1.68 GH24ADDR: no target, no kind }
        AReason:= 'include-hosts-disagree';
      end;
    end;
  finally
    FCurHost:= Default(TIncludeHostRow);
  end;
end;

function TCallResolver.ResolveOneWithReason(const ARef: TReference; out AReason: string): TCallEdge;
begin
  AReason:= '';
  Result := ResolveOne(ARef);
end;

function TCallResolver.AcrossHostsCall(const ACallRef: TReference): TCallEdge;
var
  Why: string;
begin
  Result:= AcrossHostsEdge(ACallRef, ResolveOneWithReason, Why);
end;

function TCallResolver.RefUnitFile(ARefFileId: Int64): Int64;
var
  L: TList<TIncludeHostRow>;
begin
  Result:= ARefFileId;
  if (FIncHosts.Count = 0) or not FIncHosts.TryGetValue(ARefFileId, L) then Exit;
  if FCurHost.IncFileId = ARefFileId then Result:= FCurHost.HostFileId
  else if L.Count = 1 then Result:= L[0].HostFileId;
end;

function TCallResolver.DeclInRefUnit(ADeclFileId, ARefFileId: Int64): Boolean;
begin
  Result:= (ADeclFileId = ARefFileId) or (UnitFileOfDecl(ADeclFileId) = RefUnitFile(ARefFileId));
end;

function TCallResolver.IsUnitLevelDecl(const ASym: TSymbol): Boolean;
begin
  Result:= if ASym.ParentId > 0 then SymbolById(ASym.ParentId).ParentId <= 0
           else (ASym.Kind not in [skUnit, skProgram, skPackage]) and FIncHost.ContainsKey(ASym.FileId);
end;

function TCallResolver.CandInScope(ADeclFile, ACandFile: Int64): Boolean;
var
  L: TList<Int64>;
begin
  Result:= (ADeclFile = ACandFile);
  if Result then Exit;
  { v151 INC (OQ18): text inside a code include sees what its host sees. }
  var Host: Int64:= RefUnitFile(ADeclFile);
  if Host <> ADeclFile then
  begin
    if Host = ACandFile then Exit(True);
    ADeclFile:= Host;
  end;
  if FFileScope.TryGetValue(ADeclFile, L) then Result:= L.IndexOf(ACandFile) >= 0;
end;

{ 1.67 PTR167: True when ALowerName (lower case) is a type identifier System declares -- the built-in a bare text
  names even where a project declares a GENERIC type of the same name (Spring4D's `Pointer<T>`). Not TArray: that
  one IS a System generic. }
function IsSystemBuiltinTypeName(const ALowerName: string): Boolean;
const
  SYSTEM_TYPES: array[0..104] of string = ('pointer', 'integer', 'cardinal', 'shortint', 'smallint', 'longint',
    'int64', 'uint64', 'byte', 'word', 'longword', 'fixedint', 'fixeduint', 'nativeint', 'nativeuint', 'int8',
    'int16', 'int32', 'uint8', 'uint16', 'uint32', 'intptr', 'uintptr', 'boolean', 'bytebool', 'wordbool',
    'longbool', 'char', 'ansichar', 'widechar', 'ucs2char', 'ucs4char', 'string', 'ansistring', 'widestring',
    'unicodestring', 'shortstring', 'rawbytestring', 'utf8string', 'real', 'real48', 'single', 'double',
    'extended', 'currency', 'comp', 'variant', 'olevariant', 'pchar', 'pansichar', 'pwidechar', 'tobject',
    'tclass', 'iinterface', 'iunknown', 'idispatch', 'tguid', 'tdatetime', 'hresult', 'text',
    { 1.70 K2 / K3: the pointer types System declares }
    'pansistring', 'pboolean', 'pbyte', 'pcardinal', 'pcurrency', 'pdate', 'pdatetime', 'pdouble', 'pextended',
    'pfixedint', 'pfixeduint', 'pguid', 'pint16', 'pint32', 'pint64', 'pinteger', 'pinterface', 'pintptr',
    'plongbool', 'plongint', 'plongword', 'pnativeint', 'pnativeuint', 'polevariant', 'ppansichar', 'ppchar',
    'ppointer', 'ppwidechar', 'prawbytestring', 'pshortint', 'pshortstring', 'psingle', 'psmallint', 'pstring',
    'puint16', 'puint32', 'puint64', 'puintptr', 'punicodestring', 'punknown', 'putf8string', 'pvariant',
    'pwidestring', 'pword', 'pwordbool');
begin
  Result:= IndexStr(ALowerName, SYSTEM_TYPES) >= 0;
end;

const
  SYSTEM_UNIT = 'System'; { used implicitly by every unit, so never in a uses clause }

function TCallResolver.InSystemUnit(AId: Int64): Boolean;
begin
  var S: TSymbol:= SymbolById(AId);
  Result:= SameText(S.QualifiedName, SYSTEM_UNIT + '.' + S.Name);
end;

function TCallResolver.SystemDeclOf(ACands: TList<TSymbol>): Int64;
begin
  Result:= 0;
  var Hits: Integer:= 0;
  for var C: TSymbol in ACands do
    if InSystemUnit(C.Id) then
    begin
      { 1.70 R1: a forward `TObject = class;` (no heritage, no members) that a LATER declaration of the same
        qualified name and kind in the same file completes is not a second type. }
      var S: TSymbol:= SymbolById(C.Id);
      var IsForward: Boolean:= False;
      if (Trim(S.Heritage) = '') and (ChildrenOf(S.Id).Count = 0) then
        for var C2: TSymbol in ACands do
        begin
          var D: TSymbol:= SymbolById(C2.Id);
          if (D.Id <> S.Id) and (D.FileId = S.FileId) and (D.Kind = S.Kind) and (D.StartLine > S.StartLine)
             and SameText(D.QualifiedName, S.QualifiedName) then
            IsForward:= True;
        end;
      if IsForward then Continue;
      Inc(Hits);
      Result:= C.Id;
    end;
  if Hits <> 1 then Result:= 0;
end;

function TCallResolver.UsesNamesUnit(AFileId, ADeclFile: Int64): Boolean;
begin
  Result:= False;
  var DeclUnit: string:= ChangeFileExt(ExtractFileName(FStore.GetFilePath(UnitFileOfDecl(ADeclFile))), '');
  if DeclUnit = '' then Exit;
  for var U: TUnitUse in FStore.GetUnitUsesForFile(RefUnitFile(AFileId)) do
    if SameText(U.UnitName, DeclUnit) or EndsText('.' + U.UnitName, DeclUnit) then Exit(True);
end;

function TCallResolver.SiteTypeByUses(const ASite: TReference; const AReceiver: string): Int64;
var
  Probe: TReference;
  Why  : string    ;
begin
  Result:= 0;
  Probe := ASite;
  if AReceiver <> '' then
  begin
    { the receiver must stand right before the dot of the called name }
    var Lines: TStringList:= LinesOf(ASite.FileId);
    Probe.NameText    := AReceiver;
    Probe.ReceiverText:= '';
    Probe.StartCol    := ASite.StartCol - Length(AReceiver) - 1;
    if (Lines = nil) or (Probe.StartCol < 1) or (ASite.StartLine < 1) or (ASite.StartLine > Lines.Count)
       or not SameText(Copy(Lines[ASite.StartLine - 1], Probe.StartCol, Length(AReceiver) + 1), AReceiver + '.') then Exit;
  end;
  var Lc: string:= LowerCase(Probe.NameText);
  if (not FNameToCands.ContainsKey(Lc)) or FNameToRoutines.ContainsKey(Lc) or FNameToUnitValues.ContainsKey(Lc)
     or (RefUnitFile(ASite.FileId) <> ASite.FileId) then Exit;
  Result:= LookupTypeName(Probe, Why);
  if (Result <= 0) or DeclInRefUnit(SymbolById(Result).FileId, ASite.FileId) then Exit;
  var Winner: Int64:= UnitFileOfDecl(SymbolById(Result).FileId);
  var Slots : TArray<TUsesSlot>:= UsesSlotsOf(ASite.FileId);
  for var I: Integer:= High(Slots) downto 0 do
    if Slots[I].Line <= ASite.StartLine then
    begin
      if Slots[I].Target = Winner then Exit;
      if (Slots[I].Target = 0) and UnresolvedMayDeclare(Slots[I].Name, Lc) then Break;
    end;
  Result:= 0;
end;

function TCallResolver.OwnImplTypeAt(const AName: string; AFile: Int64; ALine: Integer): Int64;
var
  Cands: TList<TSymbol>;
begin
  Result:= 0;
  if (ALine <= 0) or not FNameToCands.TryGetValue(LowerCase(Trim(AName)), Cands) then Exit;
  var Seen: Boolean:= False;
  for var C: TSymbol in Cands do
    if C.FileId = AFile then
    begin
      var S: TSymbol:= SymbolById(C.Id);
      if not IsUnitLevelDecl(S) then Continue;
      if not SameText(S.Section, 'implementation') or (Trim(S.GenericParams) <> '') then Exit(0);
      Seen:= Seen or (S.StartLine <= ALine);
      { a forward `TFoo = class;` has neither heritage nor members: its later full declaration is the type }
      if (Result = 0) or (Trim(S.Heritage) <> '') or (ChildrenOf(S.Id).Count > 0) then Result:= S.Id;
    end;
  if not Seen then Result:= 0;
end;

function TCallResolver.ReExportedType(ATypeId: Int64): Int64;
var
  Cands: TList<TSymbol>;
begin
  Result:= 0;
  if ATypeId <= 0 then Exit;
  var Alias: TSymbol:= SymbolById(ATypeId);
  if (Alias.Kind <> skTypeAlias) or not EndsText('.' + Alias.Name, Trim(Alias.Signature))
     or not FNameToCands.TryGetValue(LowerCase(Alias.Name), Cands) then Exit;
  for var C: TSymbol in Cands do
    if (C.Id <> ATypeId) and SameText(SymbolById(C.Id).QualifiedName, Trim(Alias.Signature)) then Result:= C.Id;
end;

function TCallResolver.VisibleCastType(const ACallRef: TReference): Int64;
begin
  Result:= ResolveTypeNameToSymbol(ACallRef.NameText, ACallRef.FileId);
  if Result <= 0 then Exit(SiteTypeByUses(ACallRef, ''));
  var DeclFile: Int64:= SymbolById(Result).FileId;
  if not (DeclInRefUnit(DeclFile, ACallRef.FileId) or CandInScope(ACallRef.FileId, DeclFile) or InSystemUnit(Result)
          or UsesNamesUnit(ACallRef.FileId, DeclFile)) then
    Result:= 0;
end;

function TCallResolver.ResolveTypeNameToSymbol(const ATypeText: string; ADeclFileId: Int64; AGenericHead: Boolean): Int64;  // dl:ok boolean-flag-parameter@eedf, cyclomatic-complexity@00ea -- REVIEWED 2026-12-06 PTR167: AGenericHead tells a head the caller stripped from a generic text (OwnIndexedElementText, the generic-alias head in BindExternally) from a text as written -- the same site-genericity fact FullDeclOverForward / CopyArityMismatch take; a split would copy the 170-line resolution body or need the same flag inside; REVIEWED 2026-12-20 v200 SELFLINT: cyclomatic-complexity (36): 1.71 added the unit-scope and last-used-unit steps of the uses order to the one resolution ladder; a split would pass the candidate list and scope state between halves
var
  N    : string        ;
  Cands: TList<TSymbol>;
  InScopeIdx, InScopeCount: Integer;
  ci   : Integer       ;

  { E-RENAME-RESIDUE: Delphi's own tie-break among two or more in-scope types of a name, or 0. A candidate counts
    only as a TOP-LEVEL type (its qualified name is its unit's name, a dot, its name): a nested one is visible by
    its bare name only inside its class, and where the text sits is not known here. }
  function PickShadowingType(ACands: TList<TSymbol>; AFile: Int64; const AQual: string): Int64; // dl:ok too-many-exit-points@0600, cyclomatic-complexity@9ab2 -- REVIEWED 2026-11-07 (lane 147-B5): each Exit is one of the three Delphi tie-break rules deciding, or one of its declines (nested candidate, duplicate qualifier match, implementation-section own type, unit missing from or split across the uses sections); a flag-and-fall-through rewrite would hide which rule answered.; REVIEWED 2026-12-20 v200 SELFLINT: cyclomatic-complexity (31): one branch per Delphi tie-break rule and decline, as the exit review says
  var
    Picked  : TList<TSymbol>;
    BestLine, BestCol: Integer;
    BestSec : TUnitUseSection;
  begin
    Result:= 0;
    Picked:= TList<TSymbol>.Create;
    try
      for var C: TSymbol in ACands do
        if CandInScope(AFile, C.FileId) then Picked.Add(SymbolById(C.Id));
      { 1.71 USESSUFFIX: a forward `TStream = class;` is not a second type of its unit (as FullDeclOverForward reads it) }
      for var I: Integer:= Picked.Count - 1 downto 0 do
        if (Trim(Picked[I].Heritage) = '') and (ChildrenOf(Picked[I].Id).Count = 0) then
          for var D: TSymbol in Picked do
            if (D.FileId = Picked[I].FileId) and (D.Kind = Picked[I].Kind) and (D.StartLine > Picked[I].StartLine)
               and (Trim(D.GenericParams) = Trim(Picked[I].GenericParams)) then
            begin
              Picked.Delete(I);
              Break;
            end;
      var Units: TArray<string>:= [];
      for var S: TSymbol in Picked do
      begin
        var UnitName: string:= ChangeFileExt(ExtractFileName(FStore.GetFilePath(S.FileId)), '');
        if not SameText(S.QualifiedName, UnitName + '.' + S.Name) then Exit; // nested, or a unit spelled otherwise
        Units:= Units + [UnitName];
      end;
      { 1. The qualifier as written: `ResA.TPair`. A qualifier no candidate matches declines. }
      if AQual <> '' then
      begin
        for var I: Integer:= 0 to Picked.Count - 1 do
          if SameText(Units[I], AQual) or EndsText('.' + AQual, Units[I]) then { `Classes.TStream`: System.Classes }
          begin
            if Result <> 0 then Exit(0);
            Result:= Picked[I].Id;
          end;
        Exit;
      end;
      { 2. The unit's own interface-section type shadows every used one. }
      for var I: Integer:= 0 to Picked.Count - 1 do
        if Picked[I].FileId = AFile then
        begin
          if (Result <> 0) or not SameText(Picked[I].Section, 'interface') then Exit(0);
          Result:= Picked[I].Id;
        end;
      if Result <> 0 then Exit;
      { 3. The unit listed last wins, when every candidate's unit is in ONE uses section, each once. }
      BestLine:= -1;
      BestCol := -1;
      BestSec := Low(TUnitUseSection);
      var UsesList: TArray<TUnitUse>:= FStore.GetUnitUsesForFile(AFile);
      for var I: Integer:= 0 to Picked.Count - 1 do
      begin
        var Hits: Integer:= 0;
        var Hit : TUnitUse:= Default(TUnitUse);
        for var U: TUnitUse in UsesList do
          if SameText(U.UnitName, Units[I]) or EndsText('.' + U.UnitName, Units[I]) then
          begin
            Inc(Hits);
            Hit:= U;
          end;
        if Hits <> 1 then Exit(0);
        if (I > 0) and (Hit.Section <> BestSec) then Exit(0);
        BestSec:= Hit.Section;
        if (Hit.StartLine > BestLine) or ((Hit.StartLine = BestLine) and (Hit.StartCol > BestCol)) then
        begin
          BestLine:= Hit.StartLine;
          BestCol := Hit.StartCol;
          Result  := Picked[I].Id;
        end
        else if (Hit.StartLine = BestLine) and (Hit.StartCol = BestCol) then Exit(0); // two types of one unit
      end;
    finally
      Picked.Free;
    end;
  end;

  { 149-RB1 (hub-scc P5): Delphi's forward declaration `TH = class;` precedes the full `TH = class ... end;` in
    the same type section, and the index holds BOTH as type symbols -- so every forward-declared name was two
    candidates in one unit and declined (Loader2025: 1826 refs through `frmLoader2019_Main` unbound). A
    candidate is a forward when it has no heritage and no members and a LATER candidate of the same kind in
    the same file completes it. Answers the one candidate left after dropping forwards, or 0 (still ambiguous,
    or nothing was a forward). AInScopeOnly: consider only candidates the declaring file can see. }
  function FullDeclOverForward(ACands: TList<TSymbol>; AFile: Int64; AInScopeOnly, ASiteGeneric: Boolean): Int64;
  var
    Seen: TList<TSymbol>;
    Left: Integer;
  begin
    Result:= 0;
    Left  := 0;
    Seen  := TList<TSymbol>.Create;
    try
      for var C: TSymbol in ACands do
        if ((not AInScopeOnly) or CandInScope(AFile, C.FileId))
           and ((Trim(SymbolById(C.Id).GenericParams) <> '') = ASiteGeneric) then // 150-RS2 (7): not the generic twin
          Seen.Add(SymbolById(C.Id));
      for var C: TSymbol in Seen do
      begin
        var IsForward: Boolean:= False;
        if (Trim(C.Heritage) = '') and (ChildrenOf(C.Id).Count = 0) then
          for var D: TSymbol in Seen do
            if (D.Id <> C.Id) and (D.FileId = C.FileId) and (D.Kind = C.Kind) and (D.StartLine > C.StartLine) then
              IsForward:= True;
        if IsForward then Continue;
        Inc(Left);
        Result:= C.Id;
      end;
      if Left <> 1 then Result:= 0;
    finally
      Seen.Free;
    end;
  end;

  { No candidate is in scope: the one global definition (plus its forward, 149-RB1) is a guess by name. FP170 K4:
    never a type declared in the IMPLEMENTATION section of another unit -- no other unit can see it (ESysInfo's
    private TOSVersionInfoExW) -- and never when a LIBRARY unit this file uses declares the name: that one is
    what the text names (dxCore's TOSVersionInfoExW is Winapi.Windows'), so the site stays unbound here. }
  function GlobalFallback(ACands: TList<TSymbol>; const AQual: string; ASiteGeneric: Boolean): Int64;
  var
    Vis: TList<TSymbol>;
  begin
    Result:= 0;
    Vis   := TList<TSymbol>.Create;
    try
      for var C: TSymbol in ACands do
        if not SameText(SymbolById(C.Id).Section, 'implementation') then Vis.Add(C);
      if Vis.Count = 0 then Exit;
      var SiteGen: Integer:= if ASiteGeneric then 1 else if AGenericHead then -1 else 0;
      if FOracle.BindTypeName(N, SiteGen, FileUsesUnits(ADeclFileId), nil, AQual) <> '' then Exit;
      Result:= if Vis.Count = 1 then Vis[0].Id else FullDeclOverForward(Vis, ADeclFileId, False, ASiteGeneric);
    finally
      Vis.Free;
    end;
  end;

begin
  var PfMark: Int64:= ProfBegin(cpsResolveTypeNameToSymbol); { 151 PF: DRAGLINT_PROFILE_CALLS }
  try
  Result:= 0;
  // Normalize the same way ResolveAncestry does: strip generics + dotted qualifier.
  N:= ATypeText;
  // inline of NormalizeAncestorName (kept local to avoid a storage-unit dep):
  N:= Trim(N);
  var LtPos: Integer:= Pos('<', N);
  if LtPos > 0 then N:= Trim(Copy(N, 1, LtPos - 1));
  // DotPos is 0-based (TStringHelper.LastDelimiter, NOT the 1-based global
  // LastDelimiter that ResolveAncestry uses), hence Copy from DotPos + 2 to land
  // one char PAST the dot. A future "switch to 1-based" edit must also drop the +1.
  var DotPos: Integer:= N.LastDelimiter('.');
  var Qual: string:= if DotPos >= 0 then Trim(Copy(N, 1, DotPos)) else ''; { E-RENAME-RESIDUE: `ResA.TPair` -> 'ResA' }
  if DotPos >= 0 then N:= Trim(Copy(N, DotPos + 2, MaxInt));
  if N = '' then Exit;
  if not FNameToCands.TryGetValue(LowerCase(N), Cands) then Exit;
  { 1.67 COPYBIND-167: a generic text never names a non-generic type of a COND-SEL copy (CopyArityMismatch).
    Only a text WITH its arguments is known to be generic: a bare head (OwnIndexedElementText) is not judged. }
  var Kept: TList<TSymbol>:= nil;
  try
  if LtPos > 0 then
    for var C: TSymbol in Cands do
      if CopyArityMismatch(C, 1) then
      begin
        Kept:= TList<TSymbol>.Create;
        for var K: TSymbol in Cands do
          if not CopyArityMismatch(K, 1) then Kept.Add(K);
        Break;
      end;
  { 1.67 PTR167: a bare text naming a System built-in never names a generic of that name (Spring4D's Pointer<T>);
    with no non-generic candidate left it declines like the built-in it is. }
  if (LtPos = 0) and not AGenericHead and IsSystemBuiltinTypeName(LowerCase(N)) then
    for var C: TSymbol in Cands do
      if Trim(SymbolById(C.Id).GenericParams) <> '' then
      begin
        Kept:= TList<TSymbol>.Create;
        for var K: TSymbol in Cands do
          if Trim(SymbolById(K.Id).GenericParams) = '' then Kept.Add(K);
        Break;
      end;
  if Kept <> nil then
  begin
    if Kept.Count = 0 then Exit;
    Cands:= Kept;
  end;
  InScopeIdx  := -1;
  InScopeCount:= 0;
  for ci:= 0 to Cands.Count - 1 do
    if CandInScope(ADeclFileId, Cands[ci].FileId) then
    begin
      Inc(InScopeCount);
      if InScopeIdx < 0 then InScopeIdx:= ci;
    end;
  { 1.71 USESSUFFIX: a used unit's IMPLEMENTATION type is private to it (System.Classes' own PCurrency): drop it
    and count again. }
  if InScopeCount > 0 then
  begin
    var Visible: TList<TSymbol>:= TList<TSymbol>.Create;
    try
      for var C: TSymbol in Cands do
        if DeclInRefUnit(C.FileId, ADeclFileId) or not CandInScope(ADeclFileId, C.FileId)
           or not SameText(SymbolById(C.Id).Section, 'implementation') then
          Visible.Add(C);
      if Visible.Count < Cands.Count then
      begin
        Kept.Free;
        Kept   := Visible;
        Visible:= nil;
        Cands  := Kept;
        InScopeIdx  := -1;
        InScopeCount:= 0;
        for ci:= 0 to Cands.Count - 1 do
          if CandInScope(ADeclFileId, Cands[ci].FileId) then
          begin
            Inc(InScopeCount);
            if InScopeIdx < 0 then InScopeIdx:= ci;
          end;
      end;
    finally
      Visible.Free;
    end;
  end;
  { 1.70 K2: a System built-in no visible unit redeclares is the built-in -- never the one type of that name in a
    unit this file does not use (AdISapi.LongWord). System is used implicitly, so its own declaration still answers. }
  var SystemQual: Boolean:= (Qual = '') or SameText(Qual, SYSTEM_UNIT);
  if (InScopeCount = 0) and (LtPos = 0) and SystemQual and not AGenericHead and IsSystemBuiltinTypeName(LowerCase(N)) then
    Exit(SystemDeclOf(Cands));
  // Resolve only when unambiguous (mirrors ResolveAncestry's FP policy):
  //   exactly one in-scope candidate, OR (none in scope) a single global def.
  if InScopeCount = 1 then
    Result:= Cands[InScopeIdx].Id
  else if InScopeCount = 0 then
    Result:= GlobalFallback(Cands, Qual, LtPos > 0)
  else
  begin
    Result:= FullDeclOverForward(Cands, ADeclFileId, True, LtPos > 0); // 149-RB1: a forward is not a second type
    if Result = 0 then Result:= PickShadowingType(Cands, ADeclFileId, Qual);
  end;
  finally
    Kept.Free;
  end;
  finally
    ProfEnd(cpsResolveTypeNameToSymbol, PfMark);
  end;
end;

function TCallResolver.ChildrenOf(AParentId: Int64): TList<TSymbol>;
var
  Arr: TArray<TSymbol>;
  S  : TSymbol        ;
begin
  if AParentId <= 0 then Exit(nil);
  if FChildCache.TryGetValue(AParentId, Result) then Exit;
  Result:= TList<TSymbol>.Create;
  Arr   := FStore.FindAllChildSymbols(AParentId);
  for S in Arr do Result.Add(S);
  FChildCache.Add(AParentId, Result);
end;

function TCallResolver.SymbolById(AId: Int64): TSymbol;
begin
  if not FRows.Symbols.TryGetValue(AId, Result) then
  begin
    Result:= FStore.GetSymbolById(AId);
    { 152c RINC: a top-level declaration of a code include carries its host's section. }
    var H: TIncludeHostRow;
    if (Result.ParentId <= 0) and (Result.Section = '') and FIncHost.TryGetValue(Result.FileId, H) then
      Result.Section:= H.Section;
    { v151 INC: a method body written in a single-host include (`procedure THost.Run;`) hangs
      under the class of its host, so its body sees the class members and the host unit. }
    var HL: TList<TIncludeHostRow>;
    if (Result.ParentId <= 0) and (Result.Kind in [skMethod, skConstructor, skDestructor]) and Result.QualifiedName.Contains('.')
       and FIncHosts.TryGetValue(Result.FileId, HL) and (HL.Count = 1) then
      Result.ParentId:= IncludeMethodOwner(HL[0].HostUnitId, Result.QualifiedName);
    FRows.Symbols.Add(AId, Result);
  end;
  { v1511 INC2 (B10): in a multi-host include the same body belongs to the class of the host
    of the current per-host pass. Never cached: the row cache has one entry per symbol. }
  if (FCurHost.IncFileId <> 0) and (Result.FileId = FCurHost.IncFileId) and (Result.ParentId <= 0)
     and (Result.Kind in [skMethod, skConstructor, skDestructor]) and Result.QualifiedName.Contains('.') then
    Result.ParentId:= IncludeMethodOwner(FCurHost.HostUnitId, Result.QualifiedName);
end;

function TCallResolver.AncestorsOf(ATypeId: Int64): TArray<TTypeAncestor>;
begin
  if FRows.Ancestors.TryGetValue(ATypeId, Result) then Exit;
  Result:= FStore.GetTransitiveAncestors(ATypeId);
  FRows.Ancestors.Add(ATypeId, Result);
end;

function TCallResolver.LinesOf(AFileId: Int64): TStringList;
var
  Path : string;
  Bytes: TBytes;
  Txt  : string;
begin
  var PfMark: Int64:= ProfBegin(cpsLinesOf); { 151 PF: DRAGLINT_PROFILE_CALLS }
  try
  if AFileId <= 0 then Exit(nil);
  if FLineCache.TryGetValue(AFileId, Result) then Exit;
  Result:= TStringList.Create;
  Path  := FStore.GetFilePath(AFileId);
  if Path <> '' then
    try
      { STALENESS PROBE (INBOX-whole-db-resolve-degrades-a-stale-index).

        This reads the file as it is on disk NOW, while Ref.StartLine /
        Ref.StartCol are where the ref was when that file was last INDEXED. For
        any file edited since it was indexed the two disagree, so the caller
        reads an unrelated line at an unrelated column and derives a receiver
        from it. The pass then WRITES that over the good stored value -- not a
        failed refresh that leaves the old answer alone, but a successful write
        of a wrong one. Measured: one `index <single file>` run over a stale
        DragLint-Cli destroyed 11,008 receivers and 464 call edges.

        Losing receiver_text silently restores the exact fabrication it was
        added to prevent (a bare `Create` attributed to every constructor in the
        index), and nothing errors -- counts only go down.

        So: probe with the SAME inputs the indexer used to decide a file was up
        to date (raw bytes -> ANSI string -> SHA2, plus the file mtime), and
        record a mismatch. ResolveOne turns that into ReceiverUnknown, and the
        persistence step then LEAVES the stored receiver alone instead of
        overwriting it with a guess.

        Deliberately NOT "skip the file": resolution still runs, because a
        name-based rung can still be right. Only the receiver WRITE is withheld,
        which is the part that destroys information. }
      Bytes:= TFile.ReadAllBytes(Path);
      // ANSI: source files are strict 7-bit ASCII / CP125x, matching Doc.Facts.
      Txt  := TEncoding.ANSI.GetString(Bytes);
      if not FStore.FileIsUpToDate(Path,
               FileMTimeUnix(Path),
               THashSHA2.GetHashString(Txt)) then
        FStaleFiles.AddOrSetValue(AFileId, True);
      Result.Text:= Txt;
    except  // dl:ok try-except-swallowed@576a, bare-except@576a -- REVIEWED 2026-11-19 SLZ-MARK: best-effort probe or file read with a documented fallback; the handler assigns that fallback or exits, so no result is lost silently
      // A missing / locked / unreadable source file is not fatal to the whole-DB
      // pass: leave the line list empty so this ref's receiver stays unresolved
      // (Target=0) rather than aborting resolution for every other ref.
      //
      // It IS however "unknown", not "no receiver" -- an unreadable file must
      // not be allowed to blank every receiver in it, which is the same damage
      // the staleness probe above exists to prevent.
      Result.Clear;
      FStaleFiles.AddOrSetValue(AFileId, True);
    end;
  FLineCache.Add(AFileId, Result);
  finally
    ProfEnd(cpsLinesOf, PfMark);
  end;
end;

function TCallResolver.FileIsStale(AFileId: Int64): Boolean;
begin
  Result:= FStaleFiles.ContainsKey(AFileId);
end;

function TCallResolver.FileIsStaleProbe(AFileId: Int64): Boolean;
begin
  LinesOf(AFileId); { performs the probe once, then caches both lines and verdict }
  Result:= FileIsStale(AFileId);
end;

function TCallResolver.FindChildOfKind(AParentId: Int64; const AName: string; const AKinds: TSymbolKindSet;
  ADeclineOnConflict: Boolean): TSymbol;
var
  Kids: TList<TSymbol>;
  S   : TSymbol       ;
begin
  Result:= Default(TSymbol);
  Kids  := ChildrenOf(AParentId);
  if Kids = nil then Exit;
  { 1.70 LIBSPEED: tested in place -- the enumerator copied every child, strings and all, to compare a name }
  for var I: Integer:= 0 to Kids.Count - 1 do
    if (Kids.List[I].Kind in AKinds) and SameText(Kids.List[I].Name, AName) then
    begin
      S:= Kids.List[I];
      if not ADeclineOnConflict then
      begin
        if Result.Id = 0 then Result:= S
        else if (S.Kind = Result.Kind) and (S.StartLine > Result.StartLine) then Exit(S); { v151 INC: the completing declaration }
        if not IsOneLineForward(Result) then Exit;
      end
      else if Result.Id = 0 then Result:= S
      else if Result.Signature <> S.Signature then Exit(Default(TSymbol));
    end;
end;

function TCallResolver.IsOneLineForward(const ASym: TSymbol): Boolean;
var
  Kids: TList<TSymbol>;
begin
  if (ASym.Kind not in [skClass, skInterface]) or (Trim(ASym.Heritage) <> '') or (ASym.StartLine <> ASym.EndLine) then Exit(False);
  Kids  := ChildrenOf(ASym.Id);
  Result:= (Kids = nil) or (Kids.Count = 0);
end;

{ Declared in the interface (DocInsight there); moved here from DispatchResolver by rb5-ovl. }
function ParamTypeKey(const ASignature: string): string;
var
  Depth, Open, Close, Start: Integer;
  Inner, Names, TypeText, Modifier: string;
  Groups: TList<string>;
begin
  Result:= '';
  Open:= Pos('(', ASignature);
  if Open = 0 then Exit;
  Depth:= 0;
  Close:= 0;
  for var i:= Open to Length(ASignature) do
  begin
    if CharInSet(ASignature[i], ['(', '[', '<']) then Inc(Depth)
    else if CharInSet(ASignature[i], [')', ']', '>']) then Dec(Depth);
    if Depth = 0 then
    begin
      Close:= i;
      Break;
    end;
  end;
  if Close = 0 then Exit;
  Inner:= Copy(ASignature, Open + 1, Close - Open - 1);
  Groups:= TList<string>.Create;
  try
    Depth:= 0;
    Start:= 1;
    for var i:= 1 to Length(Inner) + 1 do
    begin
      if (i > Length(Inner)) or ((Depth = 0) and (Inner[i] = ';')) then
      begin
        Groups.Add(Trim(Copy(Inner, Start, i - Start)));
        Start:= i + 1;
      end
      else if CharInSet(Inner[i], ['(', '[', '<']) then Inc(Depth)
      else if CharInSet(Inner[i], [')', ']', '>']) then Dec(Depth);
    end;
    for var G in Groups do
    begin
      if G = '' then Continue;
      var Decl:= G;
      var Eq:= Pos('=', Decl);
      if Eq > 0 then Decl:= Trim(Copy(Decl, 1, Eq - 1));
      var Colon:= Pos(':', Decl);
      Names   := Trim(if Colon > 0 then Copy(Decl, 1, Colon - 1) else Decl);
      TypeText:= if Colon > 0 then Copy(Decl, Colon + 1, MaxInt) else '';
      Modifier:= '';
      var Sp:= Pos(' ', Names);
      if Sp > 0 then
      begin
        var W:= LowerCase(Copy(Names, 1, Sp - 1));
        if MatchStr(W, ['const', 'var', 'out', 'constref']) then
        begin
          Modifier:= W;
          Names:= Trim(Copy(Names, Sp + 1, MaxInt));
        end;
      end;
      TypeText:= LowerCase(StringReplace(StringReplace(TypeText, ' ', '', [rfReplaceAll]), #9, '', [rfReplaceAll]));
      for var k:= 1 to Length(Names.Split([','])) do
        Result:= Result + Modifier + ':' + TypeText + ';';
    end;
  finally
    Groups.Free;
  end;
end;

type
  { rb5-ovl: the declared-type families the overload narrowing can reason about.
    pfOther is any type it cannot classify (an enum, an alias, a record, a
    class, a procedural type, a generic T) and never rules a candidate out. }
  TParamFamily = (pfOther, pfUntyped, pfInt, pfFloat, pfString, pfChar, pfPChar,
    pfBool, pfVariant, pfOpenArray, pfPointer);
  { yes = the argument can be passed; no = the compiler would reject it;
    maybe = the narrowing cannot tell. Only `no` removes a candidate. }
  TArgFit = (afMaybe, afYes, afNo);

const
  { rb5-ovl: may an argument of this shape be passed to a VALUE / const
    parameter of this family? Every afNo is a compile error in Delphi (an
    integer literal for an open array or a string, `[..]` for an Integer, a
    float for an integer type, a string for a Boolean, ...). Anything the
    narrowing is not sure of is afMaybe -- notably every pfPointer / pfPChar
    pairing but the trivially legal ones, and every string-to-open-array one.
    Columns: Other Untyped Int Float String Char PChar Bool Variant OpenArray Pointer. }
  ARG_FIT: array[TArgShape, TParamFamily] of TArgFit = (
    {asUnknown } (afMaybe, afMaybe, afMaybe, afMaybe, afMaybe, afMaybe, afMaybe, afMaybe, afMaybe, afMaybe, afMaybe),
    {asIntLit  } (afMaybe, afMaybe, afYes,   afYes,   afNo,    afNo,    afMaybe, afNo,    afYes,   afNo,    afMaybe),
    {asFloatLit} (afMaybe, afMaybe, afNo,    afYes,   afNo,    afNo,    afMaybe, afNo,    afYes,   afNo,    afMaybe),
    {asStrLit  } (afMaybe, afMaybe, afNo,    afNo,    afYes,   afNo,    afYes,   afNo,    afYes,   afMaybe, afMaybe),
    {asCharLit } (afMaybe, afMaybe, afNo,    afNo,    afYes,   afYes,   afMaybe, afNo,    afYes,   afMaybe, afMaybe),
    {asBoolLit } (afMaybe, afMaybe, afNo,    afNo,    afNo,    afNo,    afMaybe, afYes,   afYes,   afNo,    afMaybe),
    {asNilLit  } (afMaybe, afMaybe, afNo,    afNo,    afMaybe, afNo,    afYes,   afNo,    afMaybe, afMaybe, afYes),
    {asSetLit  } (afMaybe, afMaybe, afNo,    afNo,    afNo,    afNo,    afMaybe, afNo,    afMaybe, afYes,   afMaybe),
    {asIntVar  } (afMaybe, afMaybe, afYes,   afYes,   afNo,    afNo,    afMaybe, afNo,    afYes,   afNo,    afMaybe),
    {asFloatVar} (afMaybe, afMaybe, afNo,    afYes,   afNo,    afNo,    afMaybe, afNo,    afYes,   afNo,    afMaybe),
    {asStrVar  } (afMaybe, afMaybe, afNo,    afNo,    afYes,   afNo,    afMaybe, afNo,    afYes,   afMaybe, afMaybe),
    {asCharVar } (afMaybe, afMaybe, afNo,    afNo,    afYes,   afYes,   afMaybe, afNo,    afYes,   afMaybe, afMaybe),
    {asBoolVar } (afMaybe, afMaybe, afNo,    afNo,    afNo,    afNo,    afMaybe, afYes,   afYes,   afNo,    afMaybe));

  { ParamTypeKey strips blanks, so `array of X` arrives as `arrayofx`. }
  OPEN_ARRAY_PREFIX = 'arrayof';

  LITERAL_SHAPES = [asIntLit, asFloatLit, asStrLit, asCharLit, asBoolLit, asNilLit, asSetLit];

{ rb5-ovl: the family of one ParamTypeKey type (lower-case, no blanks). A unit
  qualifier (`system.integer`) is dropped; `string[20]` is a short string. }
const
  { rb5-ovl: the built-in type names of each family, comma-delimited. }
  FAMILY_NAMES: array[pfInt..pfPointer] of string = (
    ',integer,cardinal,shortint,smallint,longint,int64,byte,word,longword,uint64,nativeint,nativeuint,' +
      'int8,int16,int32,uint8,uint16,uint32,dword,fixedint,fixeduint,',
    ',single,double,extended,real,real48,currency,comp,',
    ',string,ansistring,widestring,unicodestring,shortstring,rawbytestring,utf8string,',
    ',char,ansichar,widechar,',
    ',pchar,pansichar,pwidechar,',
    ',boolean,bytebool,wordbool,longbool,',
    ',variant,olevariant,',
    '',
    ',pointer,');

function ParamFamily(const ATypeKey: string): TParamFamily;
var
  Leaf: string;
begin
  Result:= pfOther;
  if ATypeKey = '' then Exit(pfUntyped);
  if StartsStr(OPEN_ARRAY_PREFIX, ATypeKey) then Exit(pfOpenArray);
  if StartsStr('string[', ATypeKey) then Exit(pfString);
  Leaf:= ',' + Copy(ATypeKey, LastDelimiter('.', ATypeKey) + 1, MaxInt) + ',';
  for var F:= Low(FAMILY_NAMES) to High(FAMILY_NAMES) do
    if FAMILY_NAMES[F].Contains(Leaf) then Exit(F);
end;

{ rb5-ovl: the number of characters a string-literal expression denotes --
  quoted runs (`''` is one quote) and `#nn` / `#$hh` codes, juxtaposed with no
  operator -- or -1 when AArg is not wholly such a literal. }
function StringLiteralLength(const AArg: string): Integer;
var
  i, Start: Integer;
begin
  Result:= 0;
  i:= 1;
  if AArg = '' then Exit(-1);
  while i <= Length(AArg) do
  begin
    if AArg[i] = '''' then
    begin
      Inc(i);
      while True do
      begin
        if i > Length(AArg) then Exit(-1);
        if AArg[i] = '''' then
        begin
          if (i < Length(AArg)) and (AArg[i + 1] = '''') then
          begin
            Inc(Result);
            Inc(i, 2);
            Continue;
          end;
          Inc(i);
          Break;
        end;
        Inc(Result);
        Inc(i);
      end;
    end
    else if AArg[i] = '#' then
    begin
      Inc(i);
      if (i <= Length(AArg)) and (AArg[i] = '$') then Inc(i);
      Start:= i;
      while (i <= Length(AArg)) and CharInSet(AArg[i], ['0'..'9', 'a'..'f', 'A'..'F']) do Inc(i);
      if i = Start then Exit(-1);
      Inc(Result);
    end
    else Exit(-1);
  end;
end;

{ rb5-ovl: True when AArg is one bracketed constructor `[ ... ]` -- the `]`
  that closes the first `[` is the last character. Quoted text is skipped. }
function IsSetConstructor(const AArg: string): Boolean;
var
  Depth: Integer;
  InStr: Boolean;
begin
  Result:= False;
  if (Length(AArg) < 2) or (AArg[1] <> '[') or (AArg[Length(AArg)] <> ']') then Exit;
  Depth:= 0;
  InStr:= False;
  for var i:= 1 to Length(AArg) do
  begin
    if AArg[i] = '''' then InStr:= not InStr;
    if InStr then Continue;
    if AArg[i] = '[' then Inc(Depth)
    else if AArg[i] = ']' then
    begin
      Dec(Depth);
      if (Depth = 0) and (i < Length(AArg)) then Exit;
    end;
  end;
  Result:= (Depth = 0) and not InStr;
end;

{ rb5-ovl: the shape of one argument's TEXT, as LexCallArguments returns it.
  Literals and constructors only; a bare identifier is asUnknown here and is
  typed by TCallResolver.VariableArgShape. Numbers: [sign] ( $hex | digits
  [. digits] [e [sign] digits] ) -- anything after them makes an expression. }
function ArgShapeOfText(const AArg: string): TArgShape;
var
  Len: Integer;
begin
  Len:= StringLiteralLength(AArg);
  Result:=
    if AArg = '' then asUnknown
    else if SameText(AArg, 'nil') then asNilLit
    else if SameText(AArg, 'True') or SameText(AArg, 'False') then asBoolLit
    else if IsSetConstructor(AArg) then asSetLit
    else if Len = 1 then asCharLit
    else if Len >= 0 then asStrLit
    else if TRegEx.IsMatch(AArg, '^[+-]?(\d+|\$[0-9A-Fa-f]+)$') then asIntLit
    else if TRegEx.IsMatch(AArg, '^[+-]?\d+(\.\d+([eE][+-]?\d+)?|[eE][+-]?\d+)$') then asFloatLit
    else asUnknown;
end;
{ X3 (1.63): True when AArg is a DESIGNATOR -- an identifier followed by any run of `.ident`, `( .. )` and
  `[ .. ]` (balanced, quotes skipped) with nothing else outside the brackets: `fX.ToByte`, `S.Trim`, `TBar(P)`,
  `L[i].Name`. Its type is the type of a receiver of that text. An operator, a blank, `@`, `^` or `<` outside the
  brackets makes an expression, whose type is not a fact (doubt). }
function IsDesignatorArg(const AArg: string): Boolean;
var
  i, Len, Depth: Integer;
  C            : Char;
begin
  Len:= Length(AArg);
  if (Len = 0) or not IsIdentStart(AArg[1]) then Exit(False);
  i:= 2;
  while i <= Len do
  begin
    C:= AArg[i];
    if IsIdentPart(C) then Inc(i)
    else if C = '.' then
    begin
      if (i = Len) or not IsIdentStart(AArg[i + 1]) then Exit(False);
      Inc(i);
    end
    else if (C = '(') or (C = '[') then
    begin
      Depth:= 0;
      while i <= Len do
      begin
        C:= AArg[i];
        if C = '''' then
        begin
          Inc(i);
          while (i <= Len) and (AArg[i] <> '''') do Inc(i);
        end
        else if (C = '(') or (C = '[') then Inc(Depth)
        else if (C = ')') or (C = ']') then
        begin
          Dec(Depth);
          if Depth = 0 then Break;
        end;
        Inc(i);
      end;
      if (i > Len) or (Depth <> 0) then Exit(False);
      Inc(i);
      if (i <= Len) and not CharInSet(AArg[i], ['.', '(', '[']) then Exit(False);
    end
    else Exit(False);
  end;
  Result:= True;
end;

{ 2.2 X2: True when AArg is a string CONCATENATION -- two or more operands joined by a top-level `+`, at least one
  of them a string literal (`'A=' + N + '|'`), every other a designator (IsDesignatorArg). Any other operator,
  a blank-separated keyword (`div`, `and`) or an empty operand outside the brackets makes it some other
  expression (doubt). Its type is a string; a Variant operand would make it a Variant, which is why
  PreferStringOverloads declines wherever a Variant overload is present. }
function IsStringConcatArg(const AArg: string): Boolean;
var
  i, Depth, Start, Operands: Integer;
  HasLiteral              : Boolean;

  function TakeOperand(AEnd: Integer): Boolean;
  begin
    var Op: string:= Trim(Copy(AArg, Start, AEnd - Start));
    Inc(Operands);
    if StringLiteralLength(Op) >= 0 then HasLiteral:= True
    else if not IsDesignatorArg(Op) then Exit(False);
    Result:= True;
  end;

begin
  Depth     := 0;
  Start     := 1;
  Operands  := 0;
  HasLiteral:= False;
  i         := 1;
  while i <= Length(AArg) do
  begin
    case AArg[i] of
      '''': begin
              Inc(i);
              while (i <= Length(AArg)) and (AArg[i] <> '''') do Inc(i);
            end;
      '(', '[': Inc(Depth);
      ')', ']': Dec(Depth);
      '+': if Depth = 0 then
           begin
             if not TakeOperand(i) then Exit(False);
             Start:= i + 1;
           end;
    end;
    Inc(i);
  end;
  Result:= (Depth = 0) and (Operands > 0) and TakeOperand(Length(AArg) + 1) and HasLiteral;
end;

{ rb5-ovl: may an argument of shape AShape be passed to the parameter whose
  ParamTypeKey group is AParamKey (`modifier:type`)? A literal or constructor
  can never be passed to a var / out parameter; a VARIABLE to one needs its
  exact type, which the shape does not carry, so that is afMaybe. }
function ArgFitsParam(AShape: TArgShape; const AParamKey: string): TArgFit;
var
  Colon   : Integer;
  Modifier: string;
  TypeKey : string;
begin
  if AShape = asUnknown then Exit(afMaybe);
  Colon:= Pos(':', AParamKey);
  if Colon = 0 then Exit(afMaybe);
  Modifier:= Copy(AParamKey, 1, Colon - 1);
  if (Modifier = 'var') or (Modifier = 'out') then
    Exit(if AShape in LITERAL_SHAPES then afNo else afMaybe);
  TypeKey:= Copy(AParamKey, Colon + 1, MaxInt);
  Result := ARG_FIT[AShape, ParamFamily(TypeKey)];
  { A string or char for an OPEN ARRAY is afMaybe in the table because of
    `array of Char`; for any other known element type (`array of const`,
    `array of Integer`, `array of string`) it needs a `[..]` constructor. }
  if (Result = afMaybe) and (ParamFamily(TypeKey) = pfOpenArray)
     and (AShape in [asStrLit, asCharLit, asStrVar, asCharVar]) then
  begin
    var Element: string:= Copy(TypeKey, Length(OPEN_ARRAY_PREFIX) + 1, MaxInt);
    if (Element = 'const') or (ParamFamily(Element) in [pfInt, pfFloat, pfString, pfBool, pfVariant, pfPChar, pfPointer]) then
      Result:= afNo;
  end;
end;

function TCallResolver.VariableArgShape(const AName: string; out ATypeKey: string; out ATypeId: Int64): TArgShape;
var
  Txt  : TRcvTypeText;
  Saved: TWithScopeStats;
  Key  : string;
  Id   : Int64;
begin
  Result  := asUnknown;
  ATypeKey:= '';
  ATypeId := 0;
  if (AName = '') or SameText(AName, 'Self') or SameText(AName, 'Result') then Exit;
  Saved:= FWith.Stats;
  { X9: the id WITHOUT TypeReceiver's implicit dereference -- an argument of a pointer type is that pointer
    type, not its pointee, when overloads are told apart. }
  Id:= TypeReceiverCore(FSiteRef, AName, Txt);
  FWith.Stats:= Saved;
  if (Txt.Pending <> '') or (Txt.Text = '') then Exit;
  ATypeId:= Id;
  Key:= LowerCase(StringReplace(Txt.Text, ' ', '', [rfReplaceAll]));
  case ParamFamily(Key) of
    pfInt   : Result:= asIntVar;
    pfFloat : Result:= asFloatVar;
    pfString: Result:= asStrVar;
    pfChar  : Result:= asCharVar;
    pfBool  : Result:= asBoolVar;
  end;
  { G79 (1.61): the key is kept for a built-in family type too. The shape table
    cannot tell Integer from Int64 or string from TStringList (afMaybe), only
    the exact type can -- ORM3's TABZMemoryStream.WriteB / Read sets, ~3.85k
    ambiguous sites per DB. }
  ATypeKey:= Key;
end;

function TCallResolver.SiteArgShapes(AArgCount: Integer; out AShapes: TArray<TArgShape>): Boolean;
var
  Line, Col, N: Integer;
  Name        : string;
  Slice, Args : TArray<string>;
begin
  AShapes:= nil;
  if (FSiteLines = nil) or (AArgCount <= 0) or (AArgCount <> FSiteArgCount) then Exit(False);
  if FSiteShapesState = 0 then
  begin
    FSiteShapesState:= 2;
    Line:= FSiteRef.StartLine;
    Col := FSiteRef.StartCol;
    Name:= FSiteRef.NameText;
    { The ref must point AT its name, or the column after it is not where the
      argument list starts. }
    if (Line < 1) or (Line > FSiteLines.Count) or (Col < 1) or (Name = '')
       or not SameText(Copy(FSiteLines[Line - 1], Col, Length(Name)), Name) then Exit(False);
    N:= Min(FSiteLines.Count - Line + 1, CMaxArgListLines + 1);
    SetLength(Slice, N);
    for var i:= 0 to N - 1 do Slice[i]:= FSiteLines[Line - 1 + i];
    if not LexCallArguments(Slice, 1, Col + Length(Name), Args) or (Length(Args) <> AArgCount) then Exit(False);
    SetLength(FSiteShapes, Length(Args));
    SetLength(FSiteArgTypes, Length(Args));
    SetLength(FSiteArgTypeIds, Length(Args));
    FSiteArgTexts:= Args;
    for var i:= 0 to High(Args) do
    begin
      FSiteShapes[i]    := ArgShapeOfText(Args[i]);
      FSiteArgTypes[i]  := '';
      FSiteArgTypeIds[i]:= 0;
      if (FSiteShapes[i] = asUnknown) and IsDesignatorArg(Args[i]) then
        FSiteShapes[i]:= VariableArgShape(Args[i], FSiteArgTypes[i], FSiteArgTypeIds[i])
      else if (FSiteShapes[i] = asUnknown) and IsStringConcatArg(Args[i]) then
        FSiteShapes[i]:= asStrVar; { 2.2 X2: a string value; its exact type (string / AnsiString) stays unknown }
    end;
    FSiteShapesState:= 1;
  end;
  Result:= (FSiteShapesState = 1) and (Length(FSiteShapes) = AArgCount);
  if Result then AShapes:= FSiteShapes;
end;

{ 2.2 X2: at every argument whose shape is a string (a literal, a string variable, a concatenation), keeps the
  candidates whose parameter there is a STRING-family value / const parameter, when some are and some are not --
  an `array of Char`, a dynamic array, a class, an untyped parameter. Delphi passes a string to a string
  parameter as it is and to none of those (or only by a conversion it ranks lower), so the string overload is
  the one compiled (TEncoding.GetBytes(string) beside (array of Char) / (TCharArray) / (Char)). Declines -- AFit
  unchanged -- when any candidate has a Variant, PChar, Pointer, var / out parameter or a NAMED type other than a
  dynamic array (TBytes, TCharArray, TArray<..>) at such a position -- it may alias string (ovlshape
  DriveNamedStr) -- or a signature misaligned with its arity. Narrowing only. }
type
  { 2.2 X2: what one parameter is to a string argument (StringParamFit). }
  TStringParamFit = (spString, spOther, spDoubt);

{ 2.2 X2: spString for a string-family value / const parameter; spOther for one a string is never passed to as it
  is (an open or dynamic array, Char, a number, Boolean); spDoubt where Delphi's ranking is not modelled -- var /
  out, Variant, PChar, Pointer, a NAMED type that may alias string as far as the text tells (`TMyText = string`;
  only TBytes / TCharArray / TArray<..> are known arrays), a group with no `modifier:type` shape. }
function StringParamFit(const AParamKey: string): TStringParamFit;
begin
  var Colon   : Integer     := Pos(':', AParamKey);
  var Modifier: string      := Copy(AParamKey, 1, Colon - 1);
  var TypeKey : string      := Copy(AParamKey, Colon + 1, MaxInt);
  var Family  : TParamFamily:= ParamFamily(TypeKey);
  var KnownArray: Boolean:= StartsStr('tarray<', TypeKey) or StartsStr('array', TypeKey)
    or MatchStr(Copy(TypeKey, LastDelimiter('.', TypeKey) + 1, MaxInt), ['tbytes', 'tchararray']);
  var ByRef: Boolean:= (Modifier = 'var') or (Modifier = 'out');
  var Unranked: Boolean:= (Family in [pfVariant, pfPChar, pfPointer]) or ((Family = pfOther) and not KnownArray);
  Result:=
    if (Colon = 0) or ByRef or Unranked then spDoubt
    else if Family = pfString then spString
    else spOther;
end;

procedure PreferStringOverloads(AFit: TList<TSymbol>; const AShapes: TArray<TArgShape>; AArgCount: Integer);
var
  Keep     : TList<TSymbol>;
  Params   : TArray<string>;
  Lo, Hi   : Integer;
  AllString: Boolean;
  Doubt    : Boolean;
begin
  if (AFit.Count < 2) or (Length(AShapes) < AArgCount) then Exit;
  Doubt:= False;
  Keep := TList<TSymbol>.Create;
  try
    for var S: TSymbol in AFit do
    begin
      Params   := ParamTypeKey(S.Signature).Split([';'], TStringSplitOptions.ExcludeEmpty);
      Doubt    := not SignatureArityRange(S.Signature, Lo, Hi) or (Length(Params) <> Hi) or (AArgCount > Hi);
      AllString:= True;
      var i: Integer:= 0;
      while not Doubt and (i < AArgCount) and (i < Length(Params)) do
      begin
        if AShapes[i] in [asStrLit, asStrVar] then
        begin
          var Fit: TStringParamFit:= StringParamFit(Params[i]);
          Doubt    := Fit = spDoubt;
          AllString:= AllString and (Fit = spString);
        end;
        Inc(i);
      end;
      if Doubt then Break;
      if AllString then Keep.Add(S);
    end;
    if not Doubt and (Keep.Count > 0) and (Keep.Count < AFit.Count) then
    begin
      AFit.Clear;
      AFit.AddRange(Keep);
    end;
  finally
    Keep.Free;
  end;
end;

procedure TCallResolver.NarrowByArgShapes(AFit: TList<TSymbol>; AArgCount: Integer);
var
  Shapes  : TArray<TArgShape>;
  Keep    : TList<TSymbol>;
  Params  : TArray<string>;
  Lo, Hi  : Integer;
  Rejected: Boolean;
begin
  { Same-arity overloads that differ only by parameter TYPE (ORM3's
    IABZLoggingSys.LogMessage: `array of const` vs `cardinal` in position 3,
    159 ambiguous sites on CLIENT). Delphi's own overload resolution ranks
    conversions; this does not -- it only DROPS a candidate the compiler could
    not have chosen, so an Integer-vs-Double tie on a literal 5 stays a tie. }
  if AFit.Count < 2 then Exit;
  if not SiteArgShapes(AArgCount, Shapes) then Exit;
  Keep:= TList<TSymbol>.Create;
  try
    for var S in AFit do
    begin
      Params  := ParamTypeKey(S.Signature).Split([';'], TStringSplitOptions.ExcludeEmpty);
      Rejected:= False;
      { A group count that disagrees with the arity range (a `;` inside a quoted
        default value) would misalign argument and parameter: keep it. }
      if SignatureArityRange(S.Signature, Lo, Hi) and (Length(Params) = Hi) and (AArgCount <= Hi) then
        for var i:= 0 to AArgCount - 1 do
          if ArgFitsParam(Shapes[i], Params[i]) = afNo then
          begin
            Rejected:= True;
            Break;
          end;
      if not Rejected then Keep.Add(S);
    end;
    if (Keep.Count > 0) and (Keep.Count < AFit.Count) then
    begin
      AFit.Clear;
      AFit.AddRange(Keep);
    end;
  finally
    Keep.Free;
  end;
  PreferStringOverloads(AFit, Shapes, AArgCount); { 2.2 X2 }
  NarrowByExactArgTypes(AFit, AArgCount);
  NarrowByNumericRanking(AFit, AArgCount); { 2.2 EXPRTYPE }
end;

// The type half of one ParamTypeKey group (`modifier:type` -> `type`).
function ParamTypeOfKey(const AParamKey: string): string;
begin
  Result:= Copy(AParamKey, Pos(':', AParamKey) + 1, MaxInt);
end;

// The leaf of a lower-case type key: 'ua9.tfoo' -> 'tfoo'.
function TypeKeyLeaf(const AKey: string): string;
begin
  Result:= Copy(AKey, AKey.LastIndexOf('.') + 2, MaxInt);
end;

procedure TCallResolver.NarrowByExactArgTypes(AFit: TList<TSymbol>; AArgCount: Integer);
var
  Params : TArray<TArray<string>>;
  Ids    : TArray<TArray<Int64>>;
  Keep   : TList<TSymbol>;
  Lo, Hi : Integer;
  Decided: Boolean;
  Exact  : Boolean;
  Differs: Boolean;
  TypeKey: string;
  TypeId : Int64;
  ArgId  : Int64;
begin
  if (AFit.Count < 2) or (FSiteShapesState <> 1) or (Length(FSiteArgTypes) <> AArgCount)
     or (Length(FSiteArgTypeIds) <> AArgCount) then Exit;
  SetLength(Params, AFit.Count);
  SetLength(Ids, AFit.Count);
  for var C:= 0 to AFit.Count - 1 do
  begin
    Params[C]:= ParamTypeKey(AFit[C].Signature).Split([';'], TStringSplitOptions.ExcludeEmpty);
    if not SignatureArityRange(AFit[C].Signature, Lo, Hi) or (Length(Params[C]) <> Hi) or (AArgCount > Hi) then Exit;
    { X9: each parameter type resolved where the candidate is declared -- `TFoo` there may be another unit's TFoo
      than the argument's }
    SetLength(Ids[C], AArgCount);
    for var I:= 0 to AArgCount - 1 do
      Ids[C][I]:= ResolveTypeNameToSymbol(ParamTypeOfKey(Params[C][I]), AFit[C].FileId);
  end;
  Decided:= False;
  Keep   := TList<TSymbol>.Create;
  try
    for var C:= 0 to AFit.Count - 1 do
    begin
      Exact:= True;
      for var I:= 0 to AArgCount - 1 do
      begin
        TypeKey:= ParamTypeOfKey(Params[C][I]);
        TypeId := Ids[C][I];
        Differs:= False;
        for var D:= 0 to AFit.Count - 1 do
          if (ParamTypeOfKey(Params[D][I]) <> TypeKey) or (Ids[D][I] <> TypeId) then Differs:= True;
        if not Differs then Continue;
        if FSiteArgTypes[I] = '' then Exit; { the candidates differ where the argument's type is unknown }
        Decided:= True;
        ArgId  := FSiteArgTypeIds[I];
        if (TypeId > 0) and (ArgId > 0) then
        begin
          { 1.71 USESSUFFIX: Winapi.Windows' `TRect = System.Types.TRect` is the same type as System.Types.TRect }
          if (TypeId <> ArgId) and (ReExportedType(TypeId) <> ArgId) and (ReExportedType(ArgId) <> TypeId) then Exact:= False;
        end
        else if (TypeId > 0) or (ArgId > 0) then
        begin
          { one side has a symbol, the other has none: a different type unless the names agree, and then it is
            not known whether they are one type }
          if TypeKeyLeaf(TypeKey) = TypeKeyLeaf(FSiteArgTypes[I]) then Exit;
          Exact:= False;
        end
        else if TypeKey <> FSiteArgTypes[I] then Exact:= False;
      end;
      if Exact then Keep.Add(AFit[C]);
    end;
    if Decided and (Keep.Count = 1) then
    begin
      AFit.Clear;
      AFit.Add(Keep[0]);
    end;
  finally
    Keep.Free;
  end;
end;

const
  { 2.2 EXPRTYPE: the built-in integer types (Windows), comma-delimited names, with the bounds below. One entry is
    one type: Integer, Longint, Int32 and FixedInt are one type on Windows, Cardinal, LongWord, UInt32, DWORD and
    FixedUInt another. NativeInt / NativeUInt (NUM_NATIVE and up) are the target's width: their bounds are the
    range they have on EVERY target (Integer / Cardinal), and they rank only by exact identity. }
  NUM_INT_NAMES: array[0..9] of string = (
    ',shortint,int8,', ',byte,uint8,', ',smallint,int16,', ',word,uint16,',
    ',integer,longint,int32,fixedint,', ',cardinal,longword,uint32,dword,fixeduint,', ',int64,', ',uint64,',
    ',nativeint,', ',nativeuint,');
  NUM_INT_LO: array[0..9] of Int64 = (Low(ShortInt), 0, Low(SmallInt), 0, Low(Integer), 0, Low(Int64), 0,
    Low(Integer), 0);
  NUM_INT_HI: array[0..9] of UInt64 = (High(ShortInt), High(Byte), High(SmallInt), High(Word), High(Integer),
    High(Cardinal), High(Int64), High(UInt64), High(Integer), High(Cardinal));
  NUM_INTEGER   = 4; { index of Integer in NUM_INT_NAMES }
  NUM_INT64     = 6; { index of Int64 }
  NUM_NATIVE    = 8; { first target-width entry }
  NUM_MAX_DEPTH = 8;
  { 2.2 EXPRTYPE: the type key NarrowByNumericRanking gives a named parameter type no number is ever passed to. }
  NUM_NEVER_KEY = '@never';

{ 2.2 EXPRTYPE: the NUM_INT_NAMES index of a type key ('system.integer' -> 4), -1 for any other type. }
function NumIntIndex(const AKey: string): Integer;
begin
  var Leaf: string:= ',' + TypeKeyLeaf(LowerCase(AKey)) + ',';
  for var i:= Low(NUM_INT_NAMES) to High(NUM_INT_NAMES) do
    if NUM_INT_NAMES[i].Contains(Leaf) then Exit(i);
  Result:= -1;
end;

{ 2.2 EXPRTYPE: 1 Single, 2 Double, 3 Extended, 0 any other type (Real, Currency, Comp, Real48 are not ranked). }
function NumFloatRank(const AKey: string): Integer;
begin
  Result:= IndexStr(TypeKeyLeaf(LowerCase(AKey)), ['single', 'double', 'extended']) + 1;
end;

function NumNone: TNumArgType;
begin
  Result    := Default(TNumArgType);
  Result.Idx:= -1;
end;

function NumOfIntIndex(AIndex: Integer): TNumArgType;
begin
  Result     := NumNone;
  if not InRange(AIndex, Low(NUM_INT_LO), High(NUM_INT_LO)) then Exit;
  Result.Kind:= nkInt;
  Result.Idx := AIndex;
  Result.Lo  := NUM_INT_LO[AIndex];
  Result.Hi  := NUM_INT_HI[AIndex];
end;

function NumFloat(ARank: Integer): TNumArgType;
begin
  Result          := NumNone;
  Result.Kind     := nkFloat;
  Result.FloatRank:= ARank;
end;

function NumLiteral(AMagnitude: UInt64): TNumArgType;
begin
  Result       := NumNone;
  Result.Kind  := nkInt;
  Result.Lit   := True;
  Result.LitMag:= AMagnitude;
end;

{ 2.2 EXPRTYPE: does the integer argument AArg (a literal or a typed value) fit the range ALo..AHi? }
function NumIntFits(const AArg: TNumArgType; ALo: Int64; AHi: UInt64): Boolean;
begin
  if not AArg.Lit then Exit((AArg.Lo >= ALo) and (AArg.Hi <= AHi));
  if not AArg.LitNeg then Exit(AArg.LitMag <= AHi);
  { -LitMag >= ALo  <=>  LitMag - 1 <= -(ALo + 1), computed without overflow }
  Result:= (ALo < 0) and (AArg.LitMag - 1 <= UInt64(-(ALo + 1)));
end;

{ 2.2 EXPRTYPE: the result type of + - * div mod over integer / float operands: Integer when every integer operand
  fits Integer (Byte + Byte is an Integer), Int64 when one is an Int64 or a literal past Integer, a float of no
  known type when one is a float. nkNone when an operand is untyped, a Cardinal / UInt64 / NativeInt value
  (mixed-sign and target-width promotion are not modelled), or every operand is a literal (constant folding is
  not modelled). }
function NumCombine(const AOps: TArray<TNumArgType>): TNumArgType;
var
  AllLit, AnyFloat, AnyBig: Boolean;
begin
  AllLit  := True;
  AnyFloat:= False;
  AnyBig  := False;
  for var Op: TNumArgType in AOps do
  begin
    if (Op.Kind in [nkNone, nkBool]) or (Op.Idx >= NUM_NATIVE) then Exit(NumNone);
    if Op.Kind = nkFloat then AnyFloat:= True
    else if not NumIntFits(Op, Low(Integer), High(Integer)) then
    begin
      if not ((Op.Lit and NumIntFits(Op, Low(Int64), High(Int64))) or (Op.Idx = NUM_INT64)) then Exit(NumNone);
      AnyBig:= True;
    end;
    AllLit:= AllLit and (Op.Kind = nkInt) and Op.Lit;
  end;
  Result:=
    if AllLit then NumNone
    else if AnyFloat then NumFloat(0)
    else if AnyBig then NumOfIntIndex(NUM_INT64)
    else NumOfIntIndex(NUM_INTEGER);
end;

{ 2.2 EXPRTYPE: AText is `Head( ... )` with the bracket opened after Head closing at the last character; AHead is
  the dotted name before it, AInner the text between. }
function SplitCallText(const AText: string; out AHead, AInner: string): Boolean;
var
  Open, Depth: Integer;
begin
  Result:= False;
  AHead := '';
  AInner:= '';
  Open  := Pos('(', AText);
  if (Open < 2) or (AText[Length(AText)] <> ')') then Exit;
  AHead:= Trim(Copy(AText, 1, Open - 1));
  if not TRegEx.IsMatch(AHead, '^[A-Za-z_][A-Za-z0-9_.]*$') then Exit;
  Depth:= 0;
  for var i:= Open to Length(AText) do
  begin
    if AText[i] = '(' then Inc(Depth)
    else if AText[i] = ')' then
    begin
      Dec(Depth);
      if (Depth = 0) and (i < Length(AText)) then Exit;
    end;
  end;
  AInner:= Copy(AText, Open + 1, Length(AText) - Open - 1);
  Result:= Depth = 0;
end;

{ 2.2 EXPRTYPE: the numeric (or plain Boolean) type of a declared type text ('Integer', 'System.Double'); nkNone for
  any other. }
function NumOfTypeKey(const AKey: string): TNumArgType;
begin
  var Idx: Integer:= NumIntIndex(AKey);
  if SameText(TypeKeyLeaf(LowerCase(AKey)), 'boolean') then
  begin
    Result     := NumNone;
    Result.Kind:= nkBool;
    Exit;
  end;
  Result:=
    if Idx >= 0 then NumOfIntIndex(Idx)
    else if NumFloatRank(AKey) > 0 then NumFloat(NumFloatRank(AKey))
    else NumNone;
end;

const
  { 2.2 EXPRTYPE: the words that make an argument expression something the typer does not model. }
  NUM_BAD_WORDS: array[0..8] of string = ('or', 'xor', 'and', 'shl', 'shr', 'not', 'in', 'is', 'as');

{ 2.2 EXPRTYPE: the end of the number literal that starts at AStart (digits, a fraction, an exponent). }
function NumLiteralEnd(const S: string; AStart: Integer): Integer;
begin
  Result:= AStart;
  while (Result <= Length(S)) and CharInSet(S[Result], ['0'..'9', '.']) do Inc(Result);
  if (Result < Length(S)) and CharInSet(S[Result], ['e', 'E']) then
  begin
    Inc(Result);
    if (Result <= Length(S)) and CharInSet(S[Result], ['+', '-']) then Inc(Result);
    while (Result <= Length(S)) and CharInSet(S[Result], ['0'..'9']) do Inc(Result);
  end;
end;

{ 2.2 EXPRTYPE: one character at bracket depth 0 of ScanNumOperators -- a number, a word, an operator or a blank.
  ANext is where the scan goes on; an operator joins ACuts.AddCuts / AddOps (`+` `-`) or MulCuts / MulOps (`*` `/`
  div mod). False for what the typer does not model: a NUM_BAD_WORDS word, `*` / `/` with no operand before it,
  `= < > @ ^ # :` and the rest. }
type
  { 2.2 EXPRTYPE: the operators ScanNumOperators found, per level: positions and spellings. }
  TNumCuts = record
    AddCuts, MulCuts: TArray<Integer>;
    AddOps, MulOps  : TArray<string>;
  end;

function ScanTopLevelChar(const S: string; I: Integer; out ANext: Integer; var APrevOperand: Boolean;
  var ACuts: TNumCuts): Boolean;
begin
  Result:= True;
  ANext := I + 1;
  var C: Char:= S[I];
  if CharInSet(C, ['0'..'9']) and not APrevOperand then
  begin
    ANext       := NumLiteralEnd(S, I);
    APrevOperand:= True;
  end
  else if C = '$' then
  begin
    while (ANext <= Length(S)) and CharInSet(S[ANext], ['0'..'9', 'a'..'f', 'A'..'F']) do Inc(ANext);
    APrevOperand:= True;
  end
  else if IsIdentStart(C) then
  begin
    while (ANext <= Length(S)) and (IsIdentPart(S[ANext]) or (S[ANext] = '.')) do Inc(ANext);
    var W: string:= LowerCase(Copy(S, I, ANext - I));
    var IsOp: Boolean:= APrevOperand and MatchStr(W, ['div', 'mod']);
    Result:= not MatchStr(W, NUM_BAD_WORDS);
    if IsOp then
    begin
      ACuts.MulCuts:= ACuts.MulCuts + [I];
      ACuts.MulOps := ACuts.MulOps + [W];
    end;
    APrevOperand:= not IsOp;
  end
  else if CharInSet(C, ['+', '-']) then
  begin
    if APrevOperand then { else a unary sign }
    begin
      ACuts.AddCuts:= ACuts.AddCuts + [I];
      ACuts.AddOps := ACuts.AddOps + [C];
    end;
    APrevOperand:= False;
  end
  else if CharInSet(C, ['*', '/']) then
  begin
    Result  := APrevOperand;
    ACuts.MulCuts:= ACuts.MulCuts + [I];
    ACuts.MulOps := ACuts.MulOps + [C];
    APrevOperand:= False;
  end
  else Result:= CharInSet(C, [' ', #9, #13, #10]);
end;

{ 2.2 EXPRTYPE: the top-level operators of S (bracket depth 0, quoted text skipped): ACuts / AOps hold the loosest
  level present -- the additive `+` / `-` when there is one, else `*` `/` div mod; both empty for one operand.
  False for anything the typer does not model (ScanTopLevelChar), a string operand at depth 0, unbalanced
  brackets. }
function ScanNumOperators(const S: string; out ACuts: TArray<Integer>; out AOps: TArray<string>): Boolean;
var
  Found         : TNumCuts;
  I, Next, Depth: Integer;
  PrevOperand     : Boolean;
begin
  Result     := True;
  Found      := Default(TNumCuts);
  Depth      := 0;
  PrevOperand:= False;
  I          := 1;
  while Result and (I <= Length(S)) do
  begin
    Next:= I + 1;
    case S[I] of
      '''':      begin
                   Result:= Depth > 0; { a string operand }
                   while (Next <= Length(S)) and (S[Next] <> '''') do Inc(Next);
                   Inc(Next);
                 end;
      '(', '[':  begin
                   Inc(Depth);
                   PrevOperand:= False;
                 end;
      ')', ']':  begin
                   Dec(Depth);
                   PrevOperand:= True;
                 end;
    else
      if Depth = 0 then Result:= ScanTopLevelChar(S, I, Next, PrevOperand, Found);
    end;
    I:= Next;
  end;
  Result:= Result and (Depth = 0);
  ACuts := if Found.AddCuts <> nil then Found.AddCuts else Found.MulCuts;
  AOps  := if Found.AddCuts <> nil then Found.AddOps else Found.MulOps;
end;

{ 2.2 EXPRTYPE: the type of `-X` / `+X`: a literal keeps its value (negated), an integer value promotes like an
  operand of + (-B is an Integer, -J an Int64), a float stays a float of no known type, a Boolean is nothing. }
function NumSigned(const AOperand: TNumArgType; ANegate: Boolean): TNumArgType;
begin
  Result:= AOperand;
  if (AOperand.Kind = nkInt) and AOperand.Lit then
    Result.LitNeg:= if ANegate then (not AOperand.LitNeg) and (AOperand.LitMag > 0) else AOperand.LitNeg
  else if AOperand.Kind = nkInt then Result:= NumCombine([AOperand, NumOfIntIndex(NUM_INTEGER)])
  else if AOperand.Kind = nkFloat then Result:= NumFloat(0)
  else Result:= NumNone;
end;

{ 2.2 EXPRTYPE: `Head(...)` the designator typing did not read -- a cast to a built-in numeric or Boolean type, or
  an intrinsic of a fixed result type (Length / SizeOf Integer, Round / Trunc Int64). }
function NumOfCallHead(const AHead: string): TNumArgType;
begin
  Result:= NumOfTypeKey(AHead);
  if Result.Kind <> nkNone then Exit;
  if MatchText(AHead, ['Length', 'SizeOf']) then Result:= NumOfIntIndex(NUM_INTEGER)
  else if MatchText(AHead, ['Round', 'Trunc']) then Result:= NumOfIntIndex(NUM_INT64);
end;

function TCallResolver.NumOperandType(const S: string; ADepth: Integer): TNumArgType;
var
  Head, Inner, Key: string;
  Mag             : UInt64;
  TypeId          : Int64;
  Declined        : Boolean;
begin
  Result:= NumNone;
  if CharInSet(S[1], ['+', '-']) then Result:= NumSigned(NumArgType(Copy(S, 2, MaxInt), ADepth + 1), S[1] = '-')
  else if (S[1] = '(') and SplitCallText('X' + S, Head, Inner) then Result:= NumArgType(Inner, ADepth + 1)
  else if TRegEx.IsMatch(S, '^\d+$') then
  begin
    if TryStrToUInt64(S, Mag) then Result:= NumLiteral(Mag);
  end
  else if TRegEx.IsMatch(S, '^\$[0-9A-Fa-f]+$') then
  begin
    { a hex constant past High(Integer) is typed by rules this does not model }
    if TryStrToUInt64(S, Mag) and (Mag <= UInt64(High(Integer))) then Result:= NumLiteral(Mag);
  end
  else if ArgShapeOfText(S) = asFloatLit then Result:= NumFloat(0)
  else if SameText(S, 'Result') then
  begin
    { the enclosing function's own result variable }
    Key:= ResultTypeAt(FSiteRef, Declined);
    if not Declined then Result:= NumOfTypeKey(StringReplace(Key, ' ', '', [rfReplaceAll]));
    Result.IsVar:= Result.Kind <> nkNone;
  end
  else
  begin
    Key:= '';
    if IsDesignatorArg(S) then VariableArgShape(S, Key, TypeId);
    if Key <> '' then
    begin
      Result:= NumOfTypeKey(Key);
      { a variable, a field or an element -- `F(X)` is a call or a cast and is never one }
      Result.IsVar:= (Result.Kind <> nkNone) and not S.EndsWith(')');
    end
    else if SplitCallText(S, Head, Inner) and not Head.Contains('.') then Result:= NumOfCallHead(Head);
  end;
end;

function TCallResolver.NumArgType(const AArg: string; ADepth: Integer): TNumArgType;
var
  Cuts    : TArray<Integer>;
  Ops     : TArray<string>;
  Operands: TArray<TNumArgType>;
  P       : Integer;
begin
  Result:= NumNone;
  var S: string:= Trim(AArg);
  if (S = '') or (ADepth > NUM_MAX_DEPTH) or not ScanNumOperators(S, Cuts, Ops) then Exit;
  if Cuts = nil then Exit(NumOperandType(S, ADepth));
  if Length(Ops) <> Length(Cuts) then Exit; { ScanNumOperators adds them in pairs }
  P:= 1;
  for var K:= 0 to High(Cuts) do
  begin
    Operands:= Operands + [NumArgType(Copy(S, P, Cuts[K] - P), ADepth + 1)];
    P       := Cuts[K] + Length(Ops[K]);
  end;
  Operands:= Operands + [NumArgType(Copy(S, P, MaxInt), ADepth + 1)];
  Result:= NumCombine(Operands);
  if (Result.Kind = nkInt) and MatchStr('/', Ops) then Result:= NumFloat(0); { `/` is a real division }
end;

type
  { 2.2 EXPRTYPE: what one parameter is to a numeric argument. npExact is the argument's own type; npUntypedVar an
    untyped var / out parameter taking a variable; npDoubt declines the whole narrowing. }
  TNumParamClass = (npInt, npFloat, npVariant, npExact, npUntypedVar, npNever, npDoubt);

  { 2.2 EXPRTYPE: one candidate's parameter at one differing position. }
  TNumParam = record
    Cls   : TNumParamClass;
    Lo    : Int64;
    Hi    : UInt64;
    Rank  : Integer;
    Native: Boolean; { NativeInt / NativeUInt: its range depends on the target }
    Holds : Boolean; { the parameter's type holds the argument }
  end;

{ 2.2 EXPRTYPE: a dynamic array type key (TBytes, TCharArray, TArray<..>): never a number, never a numeric variable. }
function NumIsKnownArray(const ATypeKey: string): Boolean;
begin
  Result:= StartsStr('tarray<', ATypeKey) or MatchStr(TypeKeyLeaf(ATypeKey), ['tbytes', 'tchararray']);
end;

{ 2.2 EXPRTYPE: is the parameter type ATypeKey (entry AIdx / float rank ARank) the argument's own type? Never for a
  literal; a Boolean argument only for the plain Boolean type. }
function NumIsExact(const AArg: TNumArgType; const ATypeKey: string; AIdx, ARank: Integer): Boolean;
begin
  var IntExact  : Boolean:= (AArg.Kind = nkInt) and (AIdx >= 0) and (AIdx = AArg.Idx);
  var FloatExact: Boolean:= (AArg.Kind = nkFloat) and (ARank > 0) and (ARank = AArg.FloatRank);
  var BoolExact : Boolean:= (AArg.Kind = nkBool) and (TypeKeyLeaf(ATypeKey) = 'boolean');
  Result:= not AArg.Lit and (IntExact or FloatExact or BoolExact);
end;

{ 2.2 EXPRTYPE: a var / out parameter takes a VARIABLE of its exact type; an untyped one any variable. A known
  other type (a built-in number, string, char, Boolean, array, pointer, Variant, a NUM_NEVER_KEY type) never; a
  named type of unknown shape, or an argument that is no variable, is doubt. }
function NumVarParamOf(const ATypeKey: string; const AArg: TNumArgType): TNumParam;
begin
  Result    := Default(TNumParam);
  Result.Cls:= npDoubt;
  if not AArg.IsVar then Exit;
  var Idx : Integer:= NumIntIndex(ATypeKey);
  var Rank: Integer:= NumFloatRank(ATypeKey);
  var Known: Boolean:= (Idx >= 0) or (Rank > 0) or (ATypeKey = NUM_NEVER_KEY) or NumIsKnownArray(ATypeKey)
    or (ParamFamily(ATypeKey) in [pfString, pfChar, pfBool, pfOpenArray, pfPChar, pfPointer, pfVariant]);
  if NumIsExact(AArg, ATypeKey, Idx, Rank) then Result.Cls:= npExact
  else if ATypeKey = '' then Result.Cls:= npUntypedVar
  else if Known then Result.Cls:= npNever;
  Result.Holds:= Result.Cls in [npExact, npUntypedVar];
end;

{ 2.2 EXPRTYPE: classifies one ParamTypeKey group (`modifier:type`, a named type already mapped by
  NarrowByNumericRanking) against a numeric or Boolean argument. }
function NumParamOf(const AParamKey: string; const AArg: TNumArgType): TNumParam;
begin
  Result    := Default(TNumParam);
  Result.Cls:= npDoubt;
  var Colon   : Integer:= Pos(':', AParamKey);
  var Modifier: string := Copy(AParamKey, 1, Colon - 1);
  var TypeKey : string := Copy(AParamKey, Colon + 1, MaxInt);
  if Colon = 0 then Exit;
  if MatchStr(Modifier, ['var', 'out']) then Exit(NumVarParamOf(TypeKey, AArg));
  if (Modifier <> '') and (Modifier <> 'const') then Exit; { constref: not modelled }
  var Idx : Integer:= NumIntIndex(TypeKey);
  var Rank: Integer:= NumFloatRank(TypeKey);
  if NumIsExact(AArg, TypeKey, Idx, Rank) then
  begin
    Result.Cls  := npExact;
    Result.Holds:= True;
  end
  else if (Idx >= 0) and (AArg.Kind = nkInt) then
  begin
    Result.Cls   := npInt;
    Result.Lo    := NUM_INT_LO[Idx];
    Result.Hi    := NUM_INT_HI[Idx];
    Result.Native:= Idx >= NUM_NATIVE;
    Result.Holds := NumIntFits(AArg, Result.Lo, Result.Hi);
  end
  else if (Rank > 0) and (AArg.Kind <> nkBool) then
  begin
    Result.Cls  := npFloat;
    Result.Rank := Rank;
    Result.Holds:= (AArg.Kind = nkInt) or (AArg.FloatRank <= Rank);
  end
  { a float or Boolean for an integer, a Boolean for a float; a class, interface, enum, plain record or array }
  else if (Idx >= 0) or (Rank > 0) or (TypeKey = NUM_NEVER_KEY) or NumIsKnownArray(TypeKey) then Result.Cls:= npNever
  else
    case ParamFamily(TypeKey) of
      pfVariant: begin
                   Result.Cls  := npVariant;
                   Result.Holds:= True;
                 end;
      pfString, pfChar, pfOpenArray, pfPChar, pfPointer: Result.Cls:= npNever;
      pfBool: if AArg.Kind <> nkBool then Result.Cls:= npNever; { ByteBool / WordBool / LongBool for a Boolean: doubt }
    end;
end;

{ 2.2 EXPRTYPE: two integer parameters: W's range inside D's. A NativeInt is at least Integer wide on every target:
  a range strictly inside its guaranteed one is smaller everywhere; an EQUAL one (Longint vs NativeInt on Win32)
  only for a literal, which Delphi types Integer. A NativeInt W is never known to be better. }
function NumIntAtLeastAsGood(const W, D: TNumParam; ALiteral: Boolean): Boolean;
begin
  var Within: Boolean:= (W.Lo >= D.Lo) and (W.Hi <= D.Hi);
  var Strict: Boolean:= (W.Lo > D.Lo) or (W.Hi < D.Hi);
  Result:=
    if W.Native then False
    else if D.Native then Within and (Strict or ALiteral)
    else Within;
end;

{ 2.2 EXPRTYPE: is parameter W at least as good as parameter D for the argument (both hold it)? The argument's own
  type first; a typed var before an untyped one; then integer ranges by containment (NumIntAtLeastAsGood); any
  integer before a float before a Variant for an integer argument; floats by rank for a float of known type -- for
  a float of unknown type, or an integer argument between two floats, only an equal rank. }
function NumAtLeastAsGood(const W, D: TNumParam; const AArg: TNumArgType): Boolean;
begin
  Result:=
    if W.Cls = npExact then True
    else if D.Cls = npExact then False
    else if (W.Cls = npUntypedVar) or (D.Cls = npUntypedVar) then W.Cls = D.Cls
    else if D.Cls = npVariant then True
    else if W.Cls = npVariant then False
    else if (W.Cls = npInt) and (D.Cls = npInt) then NumIntAtLeastAsGood(W, D, AArg.Lit)
    else if W.Cls = npInt then True
    else if D.Cls = npInt then False
    else if (AArg.Kind = nkFloat) and (AArg.FloatRank > 0) then W.Rank <= D.Rank
    else W.Rank = D.Rank;
end;

procedure TCallResolver.NarrowByNumericRanking(AFit: TList<TSymbol>; AArgCount: Integer);
var
  Params: TArray<TArray<string>>;
  Cls   : TArray<TArray<TNumParam>>;
  Args  : TArray<TNumArgType>;
  Diff  : TArray<Boolean>;
  Live  : TArray<Boolean>;

  // A NAMED parameter type as far as the ranking can place it: a class, interface or enum -- or a record that
  // declares no `Implicit` operator -- never takes a number (NUM_NEVER_KEY); TDateTime / TDate / TTime are
  // Doubles; anything else (an alias, a subrange, a record with operators, a type the index does not hold) stays
  // as it is, which NumParamOf reads as doubt.
  function MappedKey(const AParamKey: string; AFile: Int64): string;
  begin
    Result:= AParamKey;
    var Colon  : Integer:= Pos(':', AParamKey);
    var TypeKey: string := Copy(AParamKey, Colon + 1, MaxInt);
    var Prefix : string := Copy(AParamKey, 1, Colon);
    var Leaf   : string := TypeKeyLeaf(TypeKey);
    if (Colon = 0) or (TypeKey = '') or (ParamFamily(TypeKey) <> pfOther) or NumIsKnownArray(TypeKey) then Exit;
    if MatchStr(Leaf, ['tdatetime', 'tdate', 'ttime']) then Exit(Prefix + 'double');
    if Leaf = 'tobject' then Exit(Prefix + NUM_NEVER_KEY); { System.pas is often not indexed }
    var Id: Int64:= ResolveTypeNameToSymbol(TypeKey, AFile);
    if Id <= 0 then Exit;
    var Kind : TSymbolKind:= SymbolById(Id).Kind;
    var Never: Boolean    := Kind in [skClass, skInterface, skEnum, skRecord];
    var Kids : TList<TSymbol>:= if Kind = skRecord then ChildrenOf(Id) else nil;
    if Kids <> nil then
      for var K: TSymbol in Kids do
        if SameText(K.Name, 'Implicit') then Never:= False;
    if Never then Result:= Prefix + NUM_NEVER_KEY;
  end;

  // Params / Diff / Args: the candidates' parameter groups, the positions where they differ, the arguments there
  // typed. False when a signature does not align with its arity, nothing differs, or a differing argument is
  // untyped.
  function ReadSite: Boolean;
  var
    Lo, Hi: Integer;
  begin
    Result:= False;
    SetLength(Params, AFit.Count);
    for var C:= 0 to AFit.Count - 1 do
    begin
      Params[C]:= ParamTypeKey(AFit[C].Signature).Split([';'], TStringSplitOptions.ExcludeEmpty);
      if not SignatureArityRange(AFit[C].Signature, Lo, Hi) or (Length(Params[C]) <> Hi) or (AArgCount > Hi) then Exit;
    end;
    SetLength(Diff, AArgCount);
    SetLength(Args, AArgCount);
    for var I:= 0 to AArgCount - 1 do
    begin
      for var C:= 1 to AFit.Count - 1 do
        Diff[I]:= Diff[I] or (Params[C][I] <> Params[0][I]);
      if Diff[I] then Args[I]:= NumArgType(FSiteArgTexts[I], 0);
      if Diff[I] and (Args[I].Kind = nkNone) then Exit;
      Result:= Result or Diff[I];
    end;
  end;

  // Cls / Live: each candidate's parameter at each differing position; a candidate that cannot take an argument
  // is not live, one whose type does not hold it ranks last. False on doubt.
  function Classify: Boolean;
  begin
    Result:= True;
    SetLength(Cls, Length(Params));
    SetLength(Live, Length(Params));
    for var C:= 0 to High(Params) do
    begin
      SetLength(Cls[C], AArgCount);
      Live[C]:= True;
      for var I:= 0 to AArgCount - 1 do
        if Diff[I] then
        begin
          Cls[C][I]:= NumParamOf(MappedKey(Params[C][I], AFit[C].FileId), Args[I]);
          Result   := Result and (Cls[C][I].Cls <> npDoubt);
          Live[C]  := Live[C] and (Cls[C][I].Cls <> npNever);
        end;
    end;
  end;

  // A live candidate whose type holds the argument at every differing position.
  function Holding(C: Integer): Boolean;
  begin
    Result:= Live[C];
    for var I:= 0 to AArgCount - 1 do
      if Diff[I] then Result:= Result and Cls[C][I].Holds;
  end;

  // An integer argument that only floats hold (the int-to-float pick), or a NativeInt argument no candidate takes
  // as it is (its range is the target's): not modelled.
  function Undecidable: Boolean;
  begin
    Result:= False;
    for var I:= 0 to AArgCount - 1 do
      if Diff[I] and (Args[I].Kind = nkInt) then
      begin
        var AnyInt  : Boolean:= False;
        var AnyExact: Boolean:= False;
        for var C:= 0 to High(Cls) do
          if Holding(C) then
          begin
            AnyInt  := AnyInt or (Cls[C][I].Cls in [npInt, npExact, npUntypedVar]);
            AnyExact:= AnyExact or (Cls[C][I].Cls = npExact);
          end;
        Result:= Result or not AnyInt or ((Args[I].Idx >= NUM_NATIVE) and not AnyExact);
      end;
  end;

  // The one holding candidate at least as good as every other holding one at every differing position; -1 for
  // none or a tie.
  function Winner: Integer;
  begin
    Result:= -1;
    for var W:= 0 to High(Cls) do
    begin
      var Best: Boolean:= Holding(W);
      for var D:= 0 to High(Cls) do
        if Best and (D <> W) and Holding(D) then
          for var I:= 0 to AArgCount - 1 do
            Best:= Best and (not Diff[I] or NumAtLeastAsGood(Cls[W][I], Cls[D][I], Args[I]));
      if Best and (Result >= 0) then Exit(-1); { two candidates equally good: a tie }
      if Best then Result:= W;
    end;
  end;

begin
  if (AFit.Count < 2) or (FSiteShapesState <> 1) or (Length(FSiteArgTexts) <> AArgCount) then Exit;
  if not ReadSite or not Classify or Undecidable then Exit;
  var W: Integer:= Winner;
  if W < 0 then Exit;
  var Keep: TSymbol:= AFit[W];
  AFit.Clear;
  AFit.Add(Keep);
end;

// A signature with its white space removed: what two declarations of one method
// have in common, however they were laid out.
function ParamListKey(const ASignature: string): string;
begin
  Result:= string.Join('', ASignature.Split([' ', #9, #13, #10]));
end;

// 146 b4: a signature by what the compiler matches -- each parameter's modifier
// and type (ParamTypeKey: names and default values dropped) plus the text after
// the parameter list (the result type). '' when there is no readable parameter
// list, so a parameterless or unreadable signature never matches this way.
function ParamShapeKey(const ASignature: string): string;
var
  Types: string;
begin
  Types:= ParamTypeKey(ASignature);
  Result:= if Types = '' then '' else Types + '|' + LowerCase(ParamListKey(Copy(ASignature, LastDelimiter(')', ASignature) + 1, MaxInt)));
end;

class function TCallResolver.NarrowToNearest(AMatches: TList<TSymbol>; AFrom, AArgCount: Integer;
  AArgsKnown: Boolean): Boolean;

  // True when a NEARER declaration in AKept has S's parameter list: S is then
  // the overridden (or hidden) twin, and the nearer one answers every site S could.
  function Shadowed(AKept: TList<TSymbol>; const S: TSymbol): Boolean;
  var
    K    : TSymbol;
    Key  : string ;
    Shape: string ;
  begin
    Result:= False;
    Key   := ParamListKey(S.Signature);
    Shape := ParamShapeKey(S.Signature);
    for K in AKept do
      if (K.ParentId <> S.ParentId) and (SameText(ParamListKey(K.Signature), Key)
         or ((Shape <> '') and (ParamShapeKey(K.Signature) = Shape))) then Exit(True);
  end;

  // False only when every kept candidate provably refuses the site's arity. A
  // signature that cannot be read refuses nothing.
  function FitsSite(AKept: TList<TSymbol>): Boolean;
  var
    K     : TSymbol;
    Lo, Hi: Integer;
  begin
    Result:= not AArgsKnown;
    if not Result then
      for K in AKept do
        if not SignatureArityRange(K.Signature, Lo, Hi) or InRange(AArgCount, Lo, Hi) then Exit(True);
  end;

var
  Kept       : TList<TSymbol>;
  I          : Integer       ;
  Level      : Int64         ;
  LetsThrough: Boolean       ;
begin
  Result:= False;
  Kept:= TList<TSymbol>.Create;
  try
    I:= AFrom;
    while I < AMatches.Count do
    begin
      { One level is the run of candidates declared by one parent: both callers
        add them type by type, own type first, then the ancestors nearest first. }
      Level      := AMatches[I].ParentId;
      LetsThrough:= False;
      while (I < AMatches.Count) and (AMatches[I].ParentId = Level) do
      begin
        if ContainsText(' ' + AMatches[I].Directives + ' ', DIRECTIVE_OVERLOAD_TOKEN)
           or ContainsText(' ' + AMatches[I].Directives + ' ', DIRECTIVE_OVERRIDE_TOKEN) then LetsThrough:= True;
        if not Shadowed(Kept, AMatches[I]) then Kept.Add(AMatches[I]);
        Inc(I);
      end;
      if not LetsThrough then Break; { no `overload`, no `override`: this level hides all that is deeper }
    end;
    { 1.69 COPY-CONF: when only Shadowed() dropped candidates (no level was cut off), each dropped one has
      the parameter list of a kept nearer twin -- it cannot fit the site better, so the kept set stands even
      when it refuses the site's arity (TFeature.Create(AOwner, 1, 2) beside a COND-SEL copy's
      TComponent.Create). A cut-off deeper level may still hold an overload that fits: keep it then. }
    if (Kept.Count = AMatches.Count - AFrom) or ((I < AMatches.Count) and not FitsSite(Kept)) then Exit;
    AMatches.DeleteRange(AFrom, AMatches.Count - AFrom);
    AMatches.AddRange(Kept);
    Result:= True;
  finally
    Kept.Free;
  end;
end;

function TCallResolver.PickFromMatches(AMatches: TList<TSymbol>; AArgCount: Integer;
  AArgsKnown: Boolean; out AConfidence: string): Int64;
var
  Fit   : TList<TSymbol>;
  S     : TSymbol       ;
  Lo, Hi: Integer       ;
begin
  Result     := 0;
  AConfidence:= '';
  if (AMatches = nil) or (AMatches.Count = 0) then Exit; // not found -> 0 / '?'
  if AMatches.Count = 1 then
  begin
    Result     := AMatches[0].Id;
    AConfidence:= 'certain';
    Exit;
  end;

  // B1: several candidates share the name -- an OVERLOAD SET, or a class and an
  // ancestor both declaring the method. Argument count separates the first kind
  // and says nothing about the second, which is exactly the intended reach:
  // before this, `First` won, so for an overload set the first-listed declaration
  // answered every call site. In YADF that made a 2-arg delegator whose body
  // calls the 3-arg implementation resolve to ITSELF, documenting a phantom
  // self-recursion while the real 603-line function recorded no callers at all.
  //
  // A default parameter makes a candidate accept a RANGE, so the test is
  // containment, not equality.
  Fit:= TList<TSymbol>.Create;
  try
    if AArgsKnown then
      for S in AMatches do
        if SignatureArityRange(S.Signature, Lo, Hi) and (AArgCount >= Lo) and (AArgCount <= Hi) then
          Fit.Add(S);

    { rb5-ovl: a same-arity tie is narrowed by the argument SHAPES -- only a
      candidate no argument could be passed to is dropped. }
    if AArgsKnown and (Fit.Count > 1) then NarrowByArgShapes(Fit, AArgCount);

    if Fit.Count = 1 then
    begin
      Result     := Fit[0].Id;
      AConfidence:= 'certain';
      Exit;
    end;

    // Arity did not settle it. NARROWING ONLY: when several candidates fit, the
    // first of THOSE is a better guess than the first overall; when none fits
    // (an unreadable call site, a shape the counter does not model, a signature
    // it declined to parse) fall back to the pre-B1 answer exactly. Either way
    // the site still resolves and is still marked uncertain -- arity may improve
    // an answer, never remove one.
    Result:= if Fit.Count > 1 then Fit[0].Id else AMatches[0].Id;
    AConfidence:= 'ambiguous';
  finally
    Fit.Free;
  end;
end;

function TCallResolver.LookupMethodOnType(ATypeSymbolId: Int64; const AMethodName: string;
  AArgCount: Integer; AArgsKnown: Boolean; out AConfidence: string): Int64;
var
  Matches: TList<TSymbol>;
  Kids   : TList<TSymbol>;
  S      : TSymbol       ;
  A      : TTypeAncestor ;

  { Methods contributed by a record/class HELPER registered for AForTypeId.
    The store already has the edges -- `type_helpers` is populated by the
    resolve pass -- and this resolver simply never asked for them: before this,
    the unit contained no reference to type_helpers at all, so EVERY helper call
    in every index resolved to nothing.

    Measured cost of that, on the live indexes: 1,029 helper-member call refs in
    this repo's own index resolved 0; ORM3 CLIENT 18 of 1,644; SERVER 18 of
    1,745. `ChildByField` alone was 523 refs and 0 edges, which made
    find-callers answer "nothing calls this" for a method used on nearly every
    line of the parser. }
  procedure AddHelperMethods(AForTypeId: Int64);
  var
    HE: THelperEdge     ;
    HK: TList<TSymbol>  ;
    HS: TSymbol         ;
  begin
    if AForTypeId <= 0 then Exit;
    for HE in FStore.FindHelpersOfTypeSymbol(AForTypeId) do
    begin
      if HE.HelperSymbolId <= 0 then Continue;
      HK:= ChildrenOf(HE.HelperSymbolId);
      if HK = nil then Continue;
      for HS in HK do
        if (HS.Kind in METHOD_KINDS) and SameText(HS.Name, AMethodName) then Matches.Add(HS);
    end;
  end;

begin
  Result     := 0;
  AConfidence:= '';
  if ATypeSymbolId <= 0 then Exit;

  Matches:= TList<TSymbol>.Create;
  try
    // 1. the type's own methods.
    Kids:= ChildrenOf(ATypeSymbolId);
    if Kids <> nil then
      for S in Kids do
        if (S.Kind in METHOD_KINDS) and SameText(S.Name, AMethodName) then Matches.Add(S);
    // 2. inherited methods along the transitive ancestor chain. A method defined
    // on an ancestor counts too; overrides on the type itself already counted in
    // step 1; NarrowToNearest below removes what the nearer one shadows.
    // X2: a class's IMPLEMENTED interfaces are not on its member chain; they
    // answer only below, when the chain declared nothing.
    for A in AncestorsOf(ATypeSymbolId) do
    begin
      if not A.Resolved or (A.SymbolId <= 0) or IsImplementedInterface(ATypeSymbolId, A) then Continue;
      Kids:= ChildrenOf(A.SymbolId);
      if Kids = nil then Continue;
      for S in Kids do
        if (S.Kind in METHOD_KINDS) and SameText(S.Name, AMethodName) then Matches.Add(S);
    end;
    NarrowToNearest(Matches, 0, AArgCount, AArgsKnown);
    // 2b. X2: the implemented interfaces, as a fallback only -- the method is
    // then implemented in an ancestor the index does not hold, and the
    // interface method is the nearest declaration it has (the pre-X2 answer).
    if Matches.Count = 0 then
      for A in AncestorsOf(ATypeSymbolId) do
      begin
        if not A.Resolved or (A.SymbolId <= 0) or not IsImplementedInterface(ATypeSymbolId, A) then Continue;
        Kids:= ChildrenOf(A.SymbolId);
        if Kids = nil then Continue;
        for S in Kids do
          if (S.Kind in METHOD_KINDS) and SameText(S.Name, AMethodName) then Matches.Add(S);
      end;

    { 3. HELPER methods -- but ONLY when steps 1 and 2 found nothing.

      Delphi's real rule is that a helper method HIDES a same-named method of
      the type it helps, so a full implementation would give the helper
      PRECEDENCE. This deliberately does not: it consults helpers only as a
      fallback.

      Why the weaker rule is the right v1. Adding helper matches unconditionally
      would put a second candidate alongside an already-resolved one, and
      PickFromMatches reads two candidates as AMBIGUOUS -- so a call that
      resolves today would stop resolving, or drop confidence. That is a
      REMOVED edge, which is the one outcome a resolution change must never
      produce. As a fallback it is additive by construction: every edge that
      existed before still exists, unchanged.

      The measured population needs nothing more -- the helper-backed calls that
      resolve to nothing today (TTSNodeHelper.ChildByField and friends) are
      methods the underlying type does NOT declare, so steps 1 and 2 are empty
      for them anyway. The hiding case is real Delphi but is not what is broken;
      it can be taken separately, with its own fixture, if it ever shows up. }
    if Matches.Count = 0 then
    begin
      AddHelperMethods(ATypeSymbolId);
      { A helper for an ANCESTOR is in scope for a descendant-typed receiver
        too, and this is also the path that makes an ALIAS-typed receiver work:
        member C of the extractor batch gives the alias an ordinal-0 ancestor
        row pointing at the real type, and the helper hangs off that. The two
        fixes are coupled -- member C produced 0 new edges on three corpora
        precisely because the aliases people call methods through are
        helper-backed. }
      if Matches.Count = 0 then
        for A in AncestorsOf(ATypeSymbolId) do
          if A.Resolved and (A.SymbolId > 0) then AddHelperMethods(A.SymbolId);
    end;

    Result:= PickFromMatches(Matches, AArgCount, AArgsKnown, AConfidence);
  finally
    Matches.Free;
  end;
end;

const
  // A lexical nesting chain deeper than this is not real Delphi. The bound is a
  // backstop against a corrupt parent link in the symbol table turning the climb
  // into an infinite loop over a whole-DB pass, not a modelling limit.
  MAX_LEXICAL_DEPTH = 32;

function TCallResolver.LookupInLexicalScopes(AEnclosingSymbolId: Int64;
  const AName: string; out AConfidence: string): Int64;
var
  ScopeId: Int64          ;
  Scope  : TSymbol        ;
  Parent : TSymbol        ;
  Kids   : TList<TSymbol> ;
  S      : TSymbol        ;
  Matches: TList<TSymbol> ;
  Depth  : Integer        ;
begin
  Result     := 0;
  AConfidence:= '';
  if (AEnclosingSymbolId <= 0) or (AName = '') then Exit;

  ScopeId:= AEnclosingSymbolId;
  Depth  := 0;
  Matches:= TList<TSymbol>.Create;
  try
    while (ScopeId > 0) and (Depth < MAX_LEXICAL_DEPTH) do
    begin
      Inc(Depth);
      Matches.Clear;
      Kids:= ChildrenOf(ScopeId);
      if Kids <> nil then
        for S in Kids do
          if (S.Kind in METHOD_KINDS) and SameText(S.Name, AName) then Matches.Add(S);

      if Matches.Count > 0 then
      begin
        // INNERMOST WINS -- and the walk stops here. Climbing past a level that
        // declares the name is exactly what the compiler does not do, and doing
        // it would make the four YADF.Layout StartsWordCI routines
        // indistinguishable again.
        Result:= Matches[0].Id;
        // Two routine children of ONE scope sharing a name needs `overload` on a
        // local routine. Arity is deliberately not consulted to separate them:
        // B1's arity narrowing is the receiver-typed path's policy, earns its
        // keep on class overload sets, and has no measured case here. One edge,
        // marked uncertain, keeps this narrow until such a case turns up.
        AConfidence:= if Matches.Count = 1 then 'certain' else 'ambiguous';
        Exit;
      end;

      // Climb one lexical level, but only while the enclosing scope is itself a
      // ROUTINE. A class / record / unit parent ends the chain.
      Scope:= SymbolById(ScopeId);
      if (Scope.Id <= 0) or (Scope.ParentId <= 0) then Exit;
      Parent:= SymbolById(Scope.ParentId);
      if (Parent.Id <= 0) or (Parent.Kind not in METHOD_KINDS) then Exit;
      ScopeId:= Parent.Id;
    end;
  finally
    Matches.Free;
  end;
end;

function TCallResolver.UsesSlotsOf(AFile: Int64): TArray<TUsesSlot>;
var
  Scope: TList<Int64>;
begin
  if AFile = FSlotsFile then Exit(FSlots);
  FSlotsFile:= AFile;
  FSlots    := nil;
  var Found: TArray<TUsesSlot>:= nil;
  if not FFileScope.TryGetValue(AFile, Scope) then Scope:= nil;
  for var U: TUnitUse in FStore.GetUnitUsesForFile(AFile) do
  begin
    if U.FromInclude then Exit(nil);
    var Slot: TUsesSlot:= Default(TUsesSlot);
    Slot.Name:= LowerCase(U.UnitName);
    Slot.Line:= U.StartLine;
    Slot.Col := U.StartCol;
    { FFileScope holds exactly the resolved targets; a bare name may stand for a dotted unit (ResolveUnitUseTargets B / B2). }
    if Scope <> nil then
      for var Target: Int64 in Scope do
      begin
        var Stem: string:= ChangeFileExt(ExtractFileName(FStore.GetFilePath(Target)), '');
        if SameText(Stem, U.UnitName) or (not U.UnitName.Contains('.') and EndsText('.' + U.UnitName, Stem)) then
          Slot.Target:= Target;
      end;
    for var Other: TUsesSlot in Found do
      if (Slot.Target > 0) and (Other.Target = Slot.Target) then Exit(nil);
    var At: Integer:= Length(Found);
    while (At > 0) and ((Found[At - 1].Line > Slot.Line)
          or ((Found[At - 1].Line = Slot.Line) and (Found[At - 1].Col > Slot.Col))) do Dec(At);
    Insert(Slot, Found, At);
  end;
  FSlots:= Found;
  Result:= Found;
end;

function TCallResolver.UnitDeclares(AUnit: Int64; const ALc: string; ARoutines: Boolean): Boolean;

  function InUnit(ADeclFile: Int64): Boolean;
  var
    Hosts: TList<TIncludeHostRow>;
  begin
    Result:= UnitFileOfDecl(ADeclFile) = AUnit;
    if not Result and FIncHosts.TryGetValue(ADeclFile, Hosts) then
      for var H: TIncludeHostRow in Hosts do
        if H.HostFileId = AUnit then Exit(True);
  end;

var
  Syms  : TList<TSymbol>;
  Values: TList<TEnumValueDecl>;
begin
  Result:= False;
  if FNameToCands.TryGetValue(ALc, Syms) then
    for var S: TSymbol in Syms do
      if InUnit(S.FileId) and not SameText(SymbolById(S.Id).Section, 'implementation') and IsUnitLevelDecl(SymbolById(S.Id)) then
        Exit(True);
  if FNameToUnitValues.TryGetValue(ALc, Syms) then
    for var S: TSymbol in Syms do
      if InUnit(S.FileId) and not SameText(S.Section, 'implementation') then Exit(True);
  if FNameToEnumValues.TryGetValue(ALc, Values) then
    for var E: TEnumValueDecl in Values do
      if InUnit(E.FileId) then Exit(True);
  if ARoutines and FNameToRoutines.TryGetValue(ALc, Syms) then
    for var S: TSymbol in Syms do
      if InUnit(S.FileId) and not SameText(S.Section, 'implementation') then Exit(True);
end;

function TCallResolver.UnresolvedMayDeclare(const AUnitName, ALc: string): Boolean;
var
  Files: TList<Int64>;
begin
  if FUnitFiles = nil then
  begin
    FUnitFiles:= TObjectDictionary<string, TList<Int64>>.Create([doOwnsValues]);
    for var Id: Int64 in FStore.GetAllFileIds do
    begin
      var Path: string:= FStore.GetFilePath(Id);
      if not SameText(ExtractFileExt(Path), '.pas') then Continue;
      var Stem: string:= LowerCase(ChangeFileExt(ExtractFileName(Path), ''));
      var Last: string:= Copy(Stem, Stem.LastIndexOf('.') + 2, MaxInt);
      if not FUnitFiles.TryGetValue(Last, Files) then
      begin
        Files:= TList<Int64>.Create;
        FUnitFiles.Add(Last, Files);
      end;
      Files.Add(Id);
    end;
  end;
  Result:= True;
  if not FUnitFiles.TryGetValue(Copy(AUnitName, AUnitName.LastIndexOf('.') + 2, MaxInt), Files) then Exit;
  var Known: Boolean:= False;
  for var Id: Int64 in Files do
  begin
    { a partly qualified name (`Win.Registry`) stands only for a unit that ends with all of it }
    var Stem: string:= LowerCase(ChangeFileExt(ExtractFileName(FStore.GetFilePath(Id)), ''));
    if (Stem <> AUnitName) and not Stem.EndsWith('.' + AUnitName) then Continue;
    Known:= True;
    if UnitDeclares(Id, ALc, True) then Exit;
  end;
  Result:= not Known;
end;

function TCallResolver.NarrowByUsesOrder(AMatches: TList<TSymbol>; AFile: Int64; ALine: Integer): Boolean;

  { The bulk-read row of a routine carries no directives. }
  function IsOverload(const ASym: TSymbol): Boolean;
  begin
    Result:= ContainsText(' ' + SymbolById(ASym.Id).Directives + ' ', DIRECTIVE_OVERLOAD_TOKEN);
  end;

var
  Kept: TList<TSymbol>;

  function IsKept(AId: Int64): Boolean;
  begin
    Result:= False;
    for var K: TSymbol in Kept do
      if K.Id = AId then Exit(True);
  end;

begin
  Result:= False;
  if AMatches.Count < 2 then Exit;
  { a call written in a code include stands in its host's code, below every uses clause }
  var Host: Int64:= RefUnitFile(AFile);
  if Host <> AFile then ALine:= MaxInt;
  AFile:= Host;
  var Slots: TArray<TUsesSlot>:= UsesSlotsOf(AFile);
  var Lc   : string           := LowerCase(AMatches[0].Name);
  Kept:= TList<TSymbol>.Create;
  try
    for var I: Integer:= High(Slots) downto 0 do
    begin
      if Slots[I].Line > ALine then Continue; { the implementation uses, for a site above them }
      if Slots[I].Target = 0 then
      begin
        if not UnresolvedMayDeclare(Slots[I].Name, Lc) then Continue;
        if Kept.Count = 0 then Exit;
        { Listed BEFORE the kept set it hides nothing of it; only an earlier `overload` set it might cut off is undecided. }
        for var S: TSymbol in AMatches do
          if IsOverload(S) and not IsKept(S.Id) then Exit;
        Break;
      end;
      var HasOverload: Boolean:= False;
      var FirstOfUnit: Integer:= Kept.Count;
      for var S: TSymbol in AMatches do
        if UnitFileOfDecl(S.FileId) = Slots[I].Target then
        begin
          Kept.Add(S);
          HasOverload:= HasOverload or IsOverload(S);
        end;
      if Kept.Count = FirstOfUnit then
      begin
        if not UnitDeclares(Slots[I].Target, Lc, False) then Continue;
        if Kept.Count = 0 then Exit;
        Break; { it hides the earlier units, not the later overload set already kept }
      end;
      if HasOverload then Continue;
      { No `overload`: as the latest unit it hides the earlier ones; behind an overload set it is hidden itself. }
      if FirstOfUnit > 0 then Kept.DeleteRange(FirstOfUnit, Kept.Count - FirstOfUnit);
      Break;
    end;
    if (Kept.Count = 0) or (Kept.Count = AMatches.Count) then Exit;
    AMatches.Clear;
    AMatches.AddRange(Kept);
    Result:= True;
  finally
    Kept.Free;
  end;
end;

function TCallResolver.LookupUnitLevelRoutine(ACallFileId: Int64; const AName: string; ACallLine: Integer;
  AArgCount: Integer; AArgsKnown: Boolean; out AConfidence: string): Int64;
var
  Cands  : TList<TSymbol>;
  Matches: TList<TSymbol>;
  S      : TSymbol       ;
begin
  Result     := 0;
  AConfidence:= '';
  if (ACallFileId <= 0) or (AName = '') then Exit;
  if not FNameToRoutines.TryGetValue(LowerCase(AName), Cands) then Exit;

  Matches:= TList<TSymbol>.Create;
  try
    // RUNG 1 -- the call's OWN unit. Both sections are visible from inside the
    // unit, and a routine declared here shadows any same-named routine a used
    // unit exports, so this rung answers alone whenever it matches at all.
    // 152c RINC2: a code include of this unit (either section) is on this rung.
    for S in Cands do
      if DeclInRefUnit(S.FileId, ACallFileId) then Matches.Add(S);
    if Matches.Count > 0 then
      Exit(PickFromMatches(Matches, AArgCount, AArgsKnown, AConfidence));

    // RUNG 2 -- units this file USES. Only the INTERFACE section is reachable
    // from another unit; an implementation-section routine is private to its own
    // unit no matter what the uses clause says. CandInScope supplies the uses
    // relation itself, from the same resolved edges receiver typing uses, so a
    // unit that is merely present in the index but not used is never consulted.
    for S in Cands do
      if (S.FileId <> ACallFileId) and SameText(S.Section, 'interface')
         and CandInScope(ACallFileId, S.FileId) then Matches.Add(S);
    DropCopiesBesideOwn(Matches, 0); { 1.67 COPYBIND-167: a project copy's routine never outbids the project's own }
    var All: TArray<TSymbol>:= Matches.ToArray;
    if NarrowByUsesOrder(Matches, ACallFileId, ACallLine) and AArgsKnown then
    begin
      { A winner that refuses the argument count cannot be what compiled (an IFDEF the index did not follow): undecided. }
      var Fits: Boolean:= False;
      var Lo, Hi: Integer;
      for S in Matches do
        Fits:= Fits or not SignatureArityRange(S.Signature, Lo, Hi) or InRange(AArgCount, Lo, Hi);
      if not Fits then
      begin
        Matches.Clear;
        Matches.AddRange(All);
      end;
    end;
    Result:= PickFromMatches(Matches, AArgCount, AArgsKnown, AConfidence);
  finally
    Matches.Free;
  end;
end;

{ 2026-09-23 (enum-value-ref-binding) -- the enum-value pass, Shape A.

  Five routines, and they exist because an enum value is the ONE value kind whose
  resolution is purely lexical: a unit scope plus a shadowing rule. That is why a
  targeted pass can be exact where a general `read` resolver -- locals, params,
  fields, globals, `with` scopes, type flow -- could only guess.

  The posture throughout is the resolver's existing one, stated once here rather
  than at every Exit: the answer is `certain` or NOTHING. There is no ambiguous
  value binding, because a wrong refs.symbol_id is exactly the name-match failure
  this binding exists to replace. Losing an edge is the safe direction; every
  decline is counted by reason so that the loss is auditable rather than silent. }

function TCallResolver.LexicalScopeDeclaresValue(AEnclosingSymbolId: Int64;
  const AName: string): Boolean;
var
  Kinds  : TSymbolKindSet;
  ScopeId: Int64         ;
  Scope  : TSymbol       ;
  Parent : TSymbol       ;
  Kids   : TList<TSymbol>;
  S      : TSymbol       ;
  Depth  : Integer       ;
begin
  Result:= False;
  { R4: a ref with no enclosing routine -- unit-level initialisation, a const
    initialiser -- makes this rule vacuous. It is NOT excluded from the pass. }
  if (AEnclosingSymbolId <= 0) or (AName = '') then Exit;
  { METHOD_KINDS is a TYPED constant, so this union cannot itself be a const.
    Computing it once per call keeps METHOD_KINDS the single source of truth
    without paying for the union on every child. }
  Kinds  := METHOD_KINDS + [skLocalVar, skParam, skConstDecl, skVarDecl];
  ScopeId:= AEnclosingSymbolId;
  Depth  := 0;
  while (ScopeId > 0) and (Depth < MAX_LEXICAL_DEPTH) do
  begin
    Inc(Depth);
    Kids:= ChildrenOf(ScopeId);
    if Kids <> nil then
      for S in Kids do
        { Unlike LookupInLexicalScopes this does not care WHICH declaration wins
          or whether the scope is unambiguous -- any same-named one is a reason
          to decline -- so the first hit ends the walk. }
        if (S.Kind in Kinds) and SameText(S.Name, AName) then Exit(True);

    { Climb one lexical level, and only while the enclosing scope is itself a
      ROUTINE. A class / record / unit parent ends the chain -- the same stop
      condition LookupInLexicalScopes uses, and for the same reason: beyond it
      the scope is no longer nearer than the unit. }
    Scope:= SymbolById(ScopeId);
    if (Scope.Id <= 0) or (Scope.ParentId <= 0) then Exit;
    Parent:= SymbolById(Scope.ParentId);
    if (Parent.Id <= 0) or (Parent.Kind not in METHOD_KINDS) then Exit;
    ScopeId:= Parent.Id;
  end;
end;

function TCallResolver.EnclosingClassChainDeclares(AEnclosingSymbolId: Int64;  // dl:ok too-many-exit-points@8c65 -- REVIEWED 2026-09-23: all seven exits ARE the guard clauses the rule's own remedy asks for. Three end the climb (no symbol, no parent, no owning type) and four are independent shadow hits -- member, own const/var/method, ancestor const/var/method. Routing them through one exit needs a result variable plus a found flag, which is precisely what makes a decline path unreadable in a routine whose whole job is to decline.
  const AName: string; out AClassId: Int64): Boolean;
var
  Kinds  : TSymbolKindSet;
  ScopeId: Int64         ;
  Scope  : TSymbol       ;
  Parent : TSymbol       ;
  Depth  : Integer       ;
  A      : TTypeAncestor ;
begin
  Result  := False;
  AClassId:= 0;
  if AEnclosingSymbolId <= 0 then Exit; // R4: vacuous

  { Climb to the OUTERMOST enclosing routine and take ITS owner. TypeReceiver's
    kind-1 logic takes the enclosing symbol's ParentId in one hop, which is right
    for a method but answers a ROUTINE -- not a class -- for any ref inside a
    nested routine, and those refs are in scope of the owning class all the same. }
  ScopeId:= AEnclosingSymbolId;
  Depth  := 0;
  while Depth < MAX_LEXICAL_DEPTH do
  begin
    Inc(Depth);
    Scope:= SymbolById(ScopeId);
    if (Scope.Id <= 0) or (Scope.ParentId <= 0) then Exit;
    Parent:= SymbolById(Scope.ParentId);
    if Parent.Id <= 0 then Exit;
    if (Parent.Kind not in METHOD_KINDS) then
    begin
      if Parent.Kind in TYPE_KINDS then AClassId:= Parent.Id;
      Break;
    end;
    ScopeId:= Parent.Id;
  end;
  { AClassId is set whatever the answer below: the nested-enum visibility test in
    ResolveEnumValueRead needs the class even when nothing is shadowed. }
  if (AClassId <= 0) or (AName = '') then Exit;

  // Properties and fields, own type then resolved ancestors, in one call.
  if LookupMemberOnType(AClassId, AName).Id > 0 then Exit(True);
  // Class constants, class vars and methods, which LookupMemberOnType excludes.
  Kinds:= METHOD_KINDS + [skConstDecl, skVarDecl];
  if FindChildOfKind(AClassId, AName, Kinds, False).Id > 0 then Exit(True);
  for A in AncestorsOf(AClassId) do
    if A.Resolved and (A.SymbolId > 0)
       and (FindChildOfKind(A.SymbolId, AName, Kinds, False).Id > 0) then Exit(True);
end;

function TCallResolver.UnitNameToFileId(const AReceiver: string): Int64;
var
  S    : TSymbol;
  Found: Int64  ;
  Hits : Integer;
begin
  Result:= 0;
  if AReceiver = '' then Exit;
  Found := 0;
  Hits  := 0;
  { FindSymbolsByExactName already handles a DOTTED unit name verbatim -- a
    unit's symbols.name carries its dots -- so 'DRagLint.Doc.Document' matches
    without being split. Two units of one name is a decline, not a pick: the
    whole point of this rung is that the source qualified the value, and a
    receiver that names two units qualifies nothing. }
  for S in FStore.FindSymbolsByNameAnyCase(AReceiver) do { 1.67 STORE-CASE: `sysutils.X` names SysUtils }
    if S.Kind = skUnit then
    begin
      Inc(Hits);
      Found:= S.FileId;
    end;
  if Hits = 1 then Result:= Found;
end;

function TCallResolver.CollapseIdenticalEnumCopies(const AVisible: TArray<TEnumValueDecl>;
  ARefFileId: Int64): TArray<TEnumValueDecl>;

  { 0 = the referencing file's own copy, 1 = a copy that file can see through the
    uses graph, 2 = neither. Lower wins; ties go to the lowest id, so the choice
    is stable across runs rather than dependent on row order.

    This ordering differs DELIBERATELY from CollapseIdenticalCopies' own-file-
    then-lowest-id. That rule feeds candidate scoring over textual uses names;
    this one feeds a visibility test built on FILE-ID uses edges, so a lowest-id
    twin that is not the uses target would be carried forward and then declined
    as not visible -- losing an edge the index plainly holds. }
  function Rank(const AE: TEnumValueDecl): Integer;
  begin
    if ARefFileId <= 0 then Exit(2);
    if DeclInRefUnit(AE.FileId, ARefFileId) then Exit(0);
    if CandInScope(ARefFileId, AE.FileId) then Exit(1);
    Result:= 2;
  end;

var
  Groups : TObjectDictionary<string, TList<Integer>>;
  Keep   : TList<Integer>;
  Grp    : TList<Integer>;
  Key    : string        ;
  I, J   : Integer       ;
  Same   : Boolean       ;
  Rep    : Integer       ;
  RepRank: Integer       ;
  R      : Integer       ;
begin
  Result:= AVisible;
  if Length(AVisible) < 2 then Exit;
  Groups:= TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  Keep  := TList<Integer>.Create;
  try
    for I:= 0 to High(AVisible) do
    begin
      Key:= LowerCase(AVisible[I].QualifiedName);
      if not Groups.TryGetValue(Key, Grp) then
      begin
        Grp:= TList<Integer>.Create;
        Groups.Add(Key, Grp);
      end;
      Grp.Add(I);
    end;
    for Grp in Groups.Values do
    begin
      if Grp.Count = 1 then
      begin
        Keep.Add(Grp[0]);
        Continue;
      end;
      { THE DISCRIMINATOR IS CONTENT, NOT IDENTITY -- the same rule
        CollapseIdenticalCopies applies to types. Identical spans mean one
        declaration the index reached by two paths; anything else is two
        declarations that happen to share a qualified name. }
      Same:= True;
      for J:= 1 to Grp.Count - 1 do
        if (AVisible[Grp[J]].StartLine <> AVisible[Grp[0]].StartLine)
           or (AVisible[Grp[J]].EndLine <> AVisible[Grp[0]].EndLine) then
        begin
          Same:= False;
          Break;
        end;
      if not Same then
      begin
        { Keep every member, so R2 still sees the real ambiguity and declines.
          This is what stops rule 0 degrading into "take the first candidate". }
        for J:= 0 to Grp.Count - 1 do Keep.Add(Grp[J]);
        Continue;
      end;
      Rep    := Grp[0];
      RepRank:= Rank(AVisible[Rep]);
      for J:= 1 to Grp.Count - 1 do
      begin
        R:= Rank(AVisible[Grp[J]]);
        if (R < RepRank) or ((R = RepRank) and (AVisible[Grp[J]].Id < AVisible[Rep].Id)) then
        begin
          Rep    := Grp[J];
          RepRank:= R;
        end;
      end;
      Keep.Add(Rep);
      Inc(FEnumStats.DupGroupsCollapsed);
    end;
    { DECISIVE IS COUNTED HERE, NOT AT A CALL SITE, and that is a fix rather than
      a preference. It was incremented only on the bare-read path while THIS
      routine -- which rung 3c also calls for a `Unit.value` receiver --
      incremented DupGroupsCollapsed for both. A 3c fold that turned two
      identical copies into one and produced a binding therefore counted as
      collapsed but not as decisive, which made TEnumResolveStats' documented
      meaning ("the folds that turned >1 candidate into exactly 1") untrue for
      that path. Owner ruling 4 made these counters the AUDIT of a decision taken
      WITHOUT measuring first, so a counter that is wrong across shapes defeats
      the ruling. One site, every caller, cannot drift apart again. }
    if (Length(AVisible) > 1) and (Keep.Count = 1) then Inc(FEnumStats.CollapseDecisive);
    { Restore the caller's original ordering. Nothing downstream settles a tie by
      order, but a stable output keeps the counters and logs comparable run to
      run. }
    Keep.Sort;
    SetLength(Result, Keep.Count);
    for I:= 0 to Keep.Count - 1 do Result[I]:= AVisible[Keep[I]];
  finally
    Keep.Free;
    Groups.Free;
  end;
end;

function TCallResolver.ResolveEnumValueRead(const ARef: TReference; out AReason: string): Int64;  // dl:ok too-many-exit-points@f25d -- REVIEWED 2026-11-16 (re-stamped after 1.51.1 RES; E14 added the scoped exit; first reviewed 2026-09-23): each exit is a DISTINCT outcome the caller and the counters must tell apart -- not a candidate name, a with member (1.8.0, R7), scoped (E14), not visible, ambiguous, shadowed (a/b), shadowed (c), bound. Every one sets AReason and increments its own counter before leaving; merging them behind a single exit would put six reasons through one assignment and is exactly how a decline becomes unauditable.

  { R1: a value declared in AFileId / ASection is visible from ARef's file when
    it is the SAME file (both sections of one's own unit are in scope), or it is
    an INTERFACE declaration of a unit this file directly uses. An
    implementation-section declaration of another unit is never visible.
    CandInScope supplies the uses relation from the same resolved edges receiver
    typing uses, so a unit merely present in the index is never consulted. }
  function VisibleHere(AFileId: Int64; const ASection: string): Boolean;
  begin
    Result:= DeclInRefUnit(AFileId, ARef.FileId)
             or (SameText(ASection, 'interface') and CandInScope(ARef.FileId, AFileId));
  end;

  { R3(c) over one shadow map: True when ANY same-named symbol in it is visible
    under the same R1 rule. Both shadow arms therefore apply ONE visibility rule
    rather than two that can drift apart. }
  function AnyVisibleIn(AMap: TObjectDictionary<string, TList<TSymbol>>;
    const ALc: string): Boolean;
  var
    L: TList<TSymbol>;
    S: TSymbol       ;
  begin
    Result:= False;
    if not AMap.TryGetValue(ALc, L) then Exit;
    for S in L do
      if VisibleHere(S.FileId, S.Section) then Exit(True);
  end;

  { W5-ext (N-04): True when ARoutineId is the ref's enclosing routine or one it
    is nested in. A routine-local enum's values are in scope only there; the
    climb stops at the first non-routine parent, as LexicalScopeDeclaresValue's. }
  function RoutineOnChain(ARoutineId: Int64): Boolean;
  var
    ScopeId: Int64  ;
    Scope  : TSymbol;
    Depth  : Integer;
  begin
    Result := False;
    ScopeId:= ARef.EnclosingSymbolId;
    Depth  := 0;
    while (ScopeId > 0) and (Depth < MAX_LEXICAL_DEPTH) do
    begin
      if ScopeId = ARoutineId then Exit(True);
      Inc(Depth);
      Scope:= SymbolById(ScopeId);
      if (Scope.Id <= 0) or (Scope.ParentId <= 0) then Exit;
      if (SymbolById(Scope.ParentId).Kind not in METHOD_KINDS) then Exit;
      ScopeId:= Scope.ParentId;
    end;
  end;

var
  Lc          : string                 ;
  Cands       : TList<TEnumValueDecl>  ;
  Visible     : TArray<TEnumValueDecl> ;
  E           : TEnumValueDecl         ;
  A           : TTypeAncestor          ;
  ClassId     : Int64                  ;
  ClassShadows: Boolean                ;
  OwnerOk     : Boolean                ;
begin
  if MultiHostRef(ARef) then Exit(AcrossHosts(ARef, ResolveEnumValueRead, AReason)); { v151 INC (OQ18) }
  Result := 0;
  AReason:= '';
  if ARef.NameText = '' then Exit;
  Lc:= LowerCase(ARef.NameText);
  { Not a candidate name, and NOT counted as a decline: the store's candidate SQL
    already filtered the stream to enum-value names, so reaching here means the
    caller asked about a ref that was never a candidate. }
  if not FNameToEnumValues.TryGetValue(Lc, Cands) then Exit;

  { --- R7 (1.8.0): the `with` scope is nearer than anything below. A target that
    declares the name makes the read a read of THAT member -- decline, and the
    member-read pass binds the member. An untypable target keeps the pre-1.8
    answer (counted, see ResolveEnumValueRead's remarks). }
  var WithType: Int64;
  var WithKind: TWithMemberKind;
  var Verdict : TWithVerdict:= WithScopeAt(ARef, ARef.StartLine, ARef.StartCol,
                                            ARef.NameText, WithType, WithKind);
  if Verdict = wvMember then
  begin
    AReason:= 'with-member';
    Inc(FEnumStats.WithMember);
    Exit;
  end;

  { The enclosing class is needed TWICE -- by the nested-enum visibility test
    below and by R3(b) -- and finding it costs two GetSymbolById per lexical
    level, so it is walked once here and both answers kept. }
  ClassShadows:= EnclosingClassChainDeclares(ARef.EnclosingSymbolId, ARef.NameText, ClassId);

  { --- R1 visibility, plus the nested-enum rule (plan ruling 4). A value whose
    enum is declared INSIDE a type is reachable by its BARE name only from that
    type or a descendant of it; treating such a value as unit-scoped is how a
    bare identifier binds to a declaration the compiler would not have seen. }
  Visible:= nil;
  var ScopedOnly: Boolean:= False;
  for var C: TEnumValueDecl in Cands do
  begin
    if not VisibleHere(C.FileId, C.Section) then Continue;
    if C.OwnerTypeId > 0 then
    begin
      OwnerOk:= (ClassId > 0) and (ClassId = C.OwnerTypeId);
      if not OwnerOk and (ClassId > 0) then
        for A in AncestorsOf(ClassId) do
          if A.Resolved and (A.SymbolId = C.OwnerTypeId) then
          begin
            OwnerOk:= True;
            Break;
          end;
      if not OwnerOk then Continue;
    end;
    if (C.OwnerRoutineId > 0) and not RoutineOnChain(C.OwnerRoutineId) then Continue;
    { E14: a value of a SCOPEDENUMS enum is in scope here but not under its BARE
      name -- only TEnum.Value reaches it -- so it is no candidate at all. }
    if C.Scoped then
    begin
      ScopedOnly:= True;
      Continue;
    end;
    Visible:= Visible + [C];
  end;
  { A routine-local value in scope is NEARER than any unit-level one of the
    same name (the compiler resolves innermost first), so it alone competes. }
  var LocalOnly: TArray<TEnumValueDecl>:= nil;
  for var C: TEnumValueDecl in Visible do
    if C.OwnerRoutineId > 0 then LocalOnly:= LocalOnly + [C];
  if Length(LocalOnly) > 0 then Visible:= LocalOnly;

  { --- rule 0 (owner ruling 4, 2026-09-23). One declaration the index holds
    twice is not an ambiguity, and declining it would lose a real edge for an
    artefact of indexing. Counted rather than silent so the ruling -- taken
    without a prior measurement, by the owner's own note -- stays auditable. }
  Visible:= CollapseIdenticalEnumCopies(Visible, ARef.FileId);

  { --- R2 uniqueness. Zero and many are both declines, counted APART: an
    over-strict visibility rule and a genuine name clash are different defects
    and would otherwise be indistinguishable from the totals. Delphi settles a
    tie between two used units by uses-clause ORDER; this engine does not model
    that order and must not pretend to. }
  if (Length(Visible) = 0) and ScopedOnly then
  begin
    AReason:= 'scoped';
    Inc(FEnumStats.Scoped);
    Exit;
  end;
  if Length(Visible) = 0 then
  begin
    AReason:= 'not-visible';
    Inc(FEnumStats.NotVisible);
    Exit;
  end;
  if Length(Visible) > 1 then
  begin
    AReason:= 'ambiguous';
    Inc(FEnumStats.Ambiguous);
    Exit;
  end;
  E:= Visible[0];

  { --- R3 shadowing. ANY same-named declaration in a nearer or the SAME scope
    ends it: the compiler resolves the identifier to that declaration, not to the
    enum value, so binding here would write a wrong `certain` fact. }
  if LexicalScopeDeclaresValue(ARef.EnclosingSymbolId, ARef.NameText) { (a) }
     or ClassShadows then                                            { (b) }
  begin
    AReason:= 'shadowed';
    Inc(FEnumStats.Shadowed);
    Exit;
  end;
  { (c) unit scope: a unit-level const/var, a free routine, or a TYPE spelled
    like the value. FNameToCands holds class/interface/record/type/enum symbols
    and never enum_value (GetTypeCandidates' own WHERE), so a value can never
    shadow ITSELF here. A type ALIAS spelled like the value does decline, and
    that is intended -- the identifier is genuinely ambiguous to a reader. }
  if AnyVisibleIn(FNameToUnitValues, Lc)
     or AnyVisibleIn(FNameToRoutines, Lc)
     or AnyVisibleIn(FNameToCands   , Lc) then
  begin
    AReason:= 'shadowed';
    Inc(FEnumStats.Shadowed);
    Exit;
  end;

  Result:= E.Id;
  Inc(FEnumStats.Bound);
  if Verdict = wvUndecided then Inc(FEnumStats.WithUndecided);
end;

{ 2026-09-23 (parenless-call binding, resolver 1.7.0-alpha) -- defect D1.

  Delphi lets a routine with no required parameters be called WITHOUT
  parentheses. In statement position (`NextId;`) the parser records a `call` ref
  and the main stream resolves it. In EXPRESSION position -- `Assert(NextId > 0)`,
  `N := NextId`, `Consume(NextId)`, a bare `Tick` inside its own class -- it
  records a `read` ref, and until this pass the calls stage never looked at one.
  So none of those sites owned a call_edges row, and every call-based consumer
  (assert-with-side-effect, the purity callee walk, find-callers --resolved, the
  who-calls charts) missed them. Measured on ORM3 CLIENT at resolver 1.6.0:
  1,715 such unbound reads over 59 routine names.

  The layer is the RESOLVER, not the extractor: the ref already carries its name,
  position and enclosing routine. What was missing is the decision "is this read
  a call?", and these routines make it with the posture the rest of this unit
  takes -- an edge, or NOTHING, with every refusal counted by reason. }

{ The RETURN type text of a stored routine signature: the text after the colon
  that follows the (optional) parameter list. '' for a procedure, a constructor,
  or a shape this does not recognise. }
function SignatureReturnType(const ASignature: string): string;
var
  Rest : string ;
  Depth: Integer;
  K    : Integer;
  InStr: Boolean;
begin
  Result:= '';
  Rest  := TrimLeft(ASignature);
  if (Rest <> '') and (Rest[1] = '(') then
  begin
    Depth:= 0;
    InStr:= False;
    for K:= 1 to Length(Rest) do
    begin
      if InStr then
        InStr:= Rest[K] <> ''''
      else if Rest[K] = '''' then
        InStr:= True
      else if Rest[K] = '(' then
        Inc(Depth)
      else if Rest[K] = ')' then
      begin
        Dec(Depth);
        if Depth = 0 then
        begin
          Rest:= TrimLeft(Copy(Rest, K + 1, MaxInt));
          Break;
        end;
      end;
    end;
    if Depth <> 0 then Exit;
  end;
  if (Rest = '') or (Rest[1] <> ':') then Exit;
  Rest:= Trim(Copy(Rest, 2, MaxInt));
  K   := Pos(';', Rest);
  if K > 0 then Rest:= Trim(Copy(Rest, 1, K - 1));
  Result:= Rest;
end;

{ The declared TYPE text of the AIndex-th (0-based) parameter of a stored
  signature. '' when there is no such parameter, it is untyped, or the
  signature has no parameter list. Groups are split at top-level ';', names at
  ','; the type is the text after the group's ':' up to any default. }
function ParamTypeAt(const ASignature: string; AIndex: Integer): string;
var
  Open  : Integer;
  Depth : Integer;
  K     : Integer;
  Start : Integer;
  InStr : Boolean;
  Group : string ;
  Colon : Integer;
  Count : Integer;
  Remain: Integer;

  { One parameter group: consume its names from Remain; when the wanted index
    falls inside it, answer the group's type. }
  function TakeGroup(const AGroup: string): Boolean;
  var
    TypeText: string ;
    Eq      : Integer;
  begin
    Colon:= Pos(':', AGroup);
    Count:= if Colon > 0 then Length(SplitString(Copy(AGroup, 1, Colon - 1), ',')) else Length(SplitString(AGroup, ','));
    Result:= Remain < Count;
    if not Result then
    begin
      Dec(Remain, Count);
      Exit;
    end;
    if Colon = 0 then Exit;
    TypeText:= Copy(AGroup, Colon + 1, MaxInt);
    Eq      := Pos('=', TypeText);
    if Eq > 0 then TypeText:= Copy(TypeText, 1, Eq - 1);
    ParamTypeAt:= Trim(TypeText);
  end;

begin
  Result:= '';
  Open  := Pos('(', ASignature);
  if (Open = 0) or (AIndex < 0) then Exit;
  Remain:= AIndex;
  Depth := 0;
  InStr := False;
  Start := Open + 1;
  for K:= Open to Length(ASignature) do
  begin
    if InStr then
    begin
      InStr:= ASignature[K] <> '''';
      Continue;
    end;
    case ASignature[K] of
      '''': InStr:= True;
      '(', '[': Inc(Depth);
      ']': Dec(Depth);
      ')', ';':
        begin
          if ASignature[K] = ')' then Dec(Depth);
          if (Depth = 0) or ((Depth = 1) and (ASignature[K] = ';')) then
          begin
            Group:= Copy(ASignature, Start, K - Start);
            Start:= K + 1;
            if (Trim(Group) <> '') and TakeGroup(Group) then Exit;
            if Depth = 0 then Exit;
          end;
        end;
    end;
  end;
end;

{ True for a routine a parenless read may CALL: a function (unit-level or a
  method with a return type) that accepts zero arguments. A procedure named
  bare in an expression cannot be a call, and a routine that needs an argument
  can only be a procedure value there. }
function IsParenlessCallable(const ASym: TSymbol): Boolean;
var
  Lo, Hi: Integer;
begin
  Result:= (ASym.Kind in [skFunction, skMethod])
           and (SignatureReturnType(ASym.Signature) <> '')
           and SignatureArityRange(ASym.Signature, Lo, Hi)
           and (Lo = 0);
end;

{ True when AText begins with the keyword AWord followed by a non-identifier
  character or the end -- so 'function: Integer' matches 'function' and
  'FunctionList' does not. AText must already be lowercased. }
function StartsWithWord(const AText, AWord: string): Boolean;
begin
  Result:= StartsStr(AWord, AText)
           and ((Length(AText) = Length(AWord)) or not IsIdentPart(AText[Length(AWord) + 1]));
end;

{ True when AAfter -- the rest of a line after an identifier -- ends the
  statement there: nothing, `;`, a comment, or a keyword that closes a block. }
function EndsStatement(const AAfter: string): Boolean;
const
  BLOCK_CLOSERS: array[0..4] of string = ('end', 'else', 'until', 'except', 'finally');
var
  L: string;
begin
  L     := LowerCase(AAfter);
  Result:= (L = '') or StartsStr(';', L) or StartsStr('//', L) or StartsStr('{', L) or StartsStr('(*', L);
  { 1.8.0: the text after a name can now come from the NEXT line (D16c), where a
    statement left without its `;` is closed by any block keyword. }
  for var W: string in BLOCK_CLOSERS do
    Result:= Result or StartsWithWord(L, W);
end;

{ ALine without a trailing `//` comment -- one outside a string literal. }
function StripLineComment(const ALine: string): string;
var
  K    : Integer;
  InStr: Boolean;
begin
  Result:= ALine;
  InStr := False;
  for K:= 1 to Length(ALine) - 1 do
    if ALine[K] = '''' then InStr:= not InStr
    else if not InStr and (ALine[K] = '/') and (ALine[K + 1] = '/') then Exit(Copy(ALine, 1, K - 1));
end;

{ True when a declaration's type text is itself a procedural type.

  D16b (1.8.0): the generic zero-argument function types the PROJECT index
  never holds -- System.SysUtils' `TFunc<T>` and Spring4D's `Func<T>` -- are
  recognised by NAME, and a UNIT-QUALIFIED spelling (`System.SysUtils.TFunc<T>`)
  by its last segment. Before, the qualified spelling fell through to
  ResolveTypeNameToSymbol, found nothing, and the parenless read BOUND as a call
  where the source passed the routine as a value. A library ALIAS of such a type
  (`TIntFunc = TFunc<Integer>` declared in a library unit) is still not seen:
  that stays the pass's documented blind spot. }
function IsProceduralText(const AText: string): Boolean;
var
  L   : string ;
  Lt  : Integer;
  Base: string ;
begin
  L:= LowerCase(Trim(AText));
  Result:= StartsWithWord(L, 'procedure') or StartsWithWord(L, 'function')
           or StartsStr('reference to', L);
  if Result then Exit;
  Lt:= Pos('<', L);
  if Lt = 0 then Exit;
  Base:= Trim(Copy(L, 1, Lt - 1));
  if LastDelimiter('.', Base) > 0 then Base:= Copy(Base, LastDelimiter('.', Base) + 1, MaxInt);
  Result:= (Base = 'tfunc') or (Base = 'func');
end;

// One line of a `with` scan. AInBrace / AInStar carry an open brace or
// paren-star comment across lines; a // comment ends the line; string literals
// are skipped. True when the keyword `with` occurs outside all of them.
function LineHasWithKeyword(const ALine: string; var AInBrace, AInStar: Boolean): Boolean;

  { True when ALine[K] opens the two-character token ATwo. }
  function OpensPair(K: Integer; const ATwo: string): Boolean;
  begin
    Result:= (K < Length(ALine)) and (ALine[K] = ATwo[1]) and (ALine[K + 1] = ATwo[2]);
  end;

  { Consumes ALine[K] when it is comment or string text, or opens either,
    advancing K past what it consumed. False leaves K untouched. }
  function SkipNonCode(var K: Integer): Boolean;
  begin
    Result:= True;
    if AInBrace then
      AInBrace:= ALine[K] <> '}'
    else if AInStar then
    begin
      AInStar:= not OpensPair(K, '*)');
      if not AInStar then Inc(K);
    end
    else if ALine[K] = '{' then
      AInBrace:= True
    else if OpensPair(K, '(*') then
    begin
      AInStar:= True;
      Inc(K);
    end
    else if ALine[K] = '''' then
    begin
      Inc(K);
      while (K <= Length(ALine)) and (ALine[K] <> '''') do Inc(K);
    end
    else
      Result:= False;
    if Result then Inc(K);
  end;

var
  K, W: Integer;
begin
  Result:= False;
  K     := 1;
  while (K <= Length(ALine)) and not Result and not OpensPair(K, '//') do
    if not SkipNonCode(K) then
    begin
      W:= K;
      while (K <= Length(ALine)) and IsIdentPart(ALine[K]) do Inc(K);
      if K = W then
        Inc(K) { not an identifier character: step over it }
      else
        Result:= IsIdentStart(ALine[W]) and SameText(Copy(ALine, W, K - W), 'with');
    end;
end;

type
  { One code token of a routine's text: a lowercased identifier, keyword or
    number, `:=`, or one punctuation character. }
  TCodeTok = record
    Text: string ;
    Line: Integer;
    Col : Integer;
  end;

{ Review 2026-10-23: the code tokens of ALines (1-based lines and columns) from
  (AFromLine, AFromCol) up to, not including, (AToLine, AToCol). Comments --
  braces, paren-star, `//` -- and string literals are skipped; the start is
  assumed to lie outside a comment. }
function CodeTokens(ALines: TStringList; AFromLine, AFromCol, AToLine, AToCol: Integer): TArray<TCodeTok>;
var
  Toks   : TList<TCodeTok>;
  S      : string         ;
  K      : Integer        ;
  Ln     : Integer        ;
  InBrace: Boolean        ;
  InStar : Boolean        ;

  { True when S[K] opens the two-character token ATwo. }
  function OpensPair(const ATwo: string): Boolean;
  begin
    Result:= (K < Length(S)) and (S[K] = ATwo[1]) and (S[K + 1] = ATwo[2]);
  end;

  { Consumes S[K] when it is comment, string or blank text, or opens a comment
    or string, advancing K past what it consumed. False leaves K untouched. }
  function SkipNonCode: Boolean;
  begin
    Result:= True;
    if InBrace then
      InBrace:= S[K] <> '}'
    else if InStar then
    begin
      InStar:= not OpensPair('*)');
      if not InStar then Inc(K);
    end
    else if S[K] = '{' then
      InBrace:= True
    else if OpensPair('(*') then
    begin
      InStar:= True;
      Inc(K);
    end
    else if S[K] = '''' then
    begin
      Inc(K);
      while (K <= Length(S)) and (S[K] <> '''') do Inc(K);
    end
    else
      Result:= CharInSet(S[K], [' ', #9]);
    if Result then Inc(K);
  end;

  { Adds the token at S[K] -- an identifier or number, `:=`, or one character. }
  procedure TakeToken;
  var
    Tok: TCodeTok;
    W  : Integer ;
  begin
    W:= K;
    if IsIdentPart(S[K]) then
      while (K <= Length(S)) and IsIdentPart(S[K]) do Inc(K)
    else if OpensPair(':=') then
      Inc(K, 2)
    else
      Inc(K);
    Tok.Text:= LowerCase(Copy(S, W, K - W));
    Tok.Line:= Ln;
    Tok.Col := W;
    Toks.Add(Tok);
  end;

begin
  Toks   := TList<TCodeTok>.Create;
  InBrace:= False;
  InStar := False;
  try
    for Ln:= Max(AFromLine, 1) to Min(AToLine, ALines.Count) do
    begin
      S:= ALines[Ln - 1];
      K:= (if Ln = AFromLine then Max(AFromCol, 1) else 1);
      while (K <= Length(S)) and ((Ln < AToLine) or (K < AToCol)) do
        if SkipNonCode then Continue
        else if OpensPair('//') then Break
        else TakeToken;
    end;
    Result:= Toks.ToArray;
  finally
    Toks.Free;
  end;
end;

{ Review 2026-10-23: the block-depth change a statement-level token makes --
  +1 for a token that opens a block closed by `end` / `until`, -1 for those. }
function BlockDelta(const ATok: string): Integer;
begin
  if Pos('|' + ATok + '|', '|begin|try|case|repeat|asm|record|') > 0 then Result:= 1
  else if Pos('|' + ATok + '|', '|end|until|') > 0 then Result:= -1
  else Result:= 0;
end;

{ Review 2026-10-23: whether the local declared at (ALine, ACol) is an INLINE
  `var` or `const` -- the keyword right before its name, past earlier names of the same list
  (`var A, B: T`). AIsFor: it is a `for var` loop variable. }
function InlineVarAt(ALines: TStringList; ALine, ACol: Integer; out AIsFor: Boolean): Boolean;
var
  Head: TArray<TCodeTok>;
  K   : Integer         ;
begin
  Head:= CodeTokens(ALines, ALine, 1, ALine, ACol);
  K   := High(Head);
  while (K >= 1) and (Head[K].Text = ',') do Dec(K, 2);
  Result:= (K >= 0) and ((Head[K].Text = 'var') or (Head[K].Text = 'const'));
  AIsFor:= Result and (K >= 1) and (Head[K - 1].Text = 'for');
end;

{ Review 2026-10-23: whether the block an inline declaration sits in is still
  open after AToks -- the tokens from the declaration to a site. A `for var`
  loop's scope is its body: the begin..end after `do`, or the one statement up
  to its `;`. Any other inline var lives to the end of its enclosing block. }
function InlineScopeOpen(const AToks: TArray<TCodeTok>; AIsFor: Boolean): Boolean;
var
  K     : Integer;
  T     : string ;
  InBody: Boolean;
  Single: Boolean;
  Depth : Integer;
  Paren : Integer;
begin
  Result:= True;
  InBody:= not AIsFor;
  Single:= False;
  Depth := 0;
  Paren := 0;
  for K:= 0 to High(AToks) do
  begin
    T:= AToks[K].Text;
    if (T = '(') or (T = '[') then Inc(Paren)
    else if (T = ')') or (T = ']') then Dec(Paren);
    if not InBody then
    begin
      { The loop header: the body starts after its `do`. }
      InBody:= (T = 'do') and (Paren = 0);
      Single:= InBody and (K < High(AToks)) and (AToks[K + 1].Text <> 'begin');
      Continue;
    end;
    Inc(Depth, BlockDelta(T));
    if (Depth < 0) or (AIsFor and (Depth = 0) and (if Single then (T = ';') and (Paren = 0) else T = 'end')) then
      Exit(False);
  end;
end;

{ 1.67 EXT-CATCH UBA-1: whether the site AToks end at -- the tokens from an inline declaration's
  name up to a site -- still lies INSIDE that declaration, which AEndTok ends at bracket and block
  depth 0: `;` for `var X := <expr>` (an anonymous method in the initializer keeps its own `;`),
  `do` for a `for var X := A to B do` header. dcc reads a name there in the scope OUTSIDE the new
  local (`var Syn:= Lines(SYN)` reads the constant SYN). No tokens = the name itself: False. }
function InlineDeclOpen(const AToks: TArray<TCodeTok>; const AEndTok: string): Boolean;
var
  T    : string ;
  Depth: Integer;
  Paren: Integer;
begin
  Result:= Length(AToks) > 0;
  Depth := 0;
  Paren := 0;
  for var K: Integer:= 0 to High(AToks) do
  begin
    T:= AToks[K].Text;
    if (T = '(') or (T = '[') then Inc(Paren)
    else if (T = ')') or (T = ']') then Dec(Paren)
    else if Paren = 0 then
    begin
      Inc(Depth, BlockDelta(T));
      if (Depth < 0) or ((Depth = 0) and (T = AEndTok)) then Exit(False);
    end;
  end;
end;

{ Scans ABefore -- a line up to a read ref standing as a whole argument --
  right to left for the bracket that opens its argument list. AOpenCol receives
  that bracket's 1-based column and AArgIndex the ref's 0-based argument
  position. False when no bracket opens on this line, or when it is a `[`: a set
  or open-array constructor takes values, never procedures. }
function FindArgumentListOpen(const ABefore: string; out AOpenCol, AArgIndex: Integer): Boolean;
var
  K, Depth: Integer;
begin
  Result   := False;
  AOpenCol := 0;
  AArgIndex:= 0;
  Depth    := 0;
  K        := Length(ABefore);
  while (K >= 1) and (AOpenCol = 0) do
  begin
    case ABefore[K] of
      '''':
        begin
          Dec(K);
          while (K >= 1) and (ABefore[K] <> '''') do Dec(K);
        end;
      ')', ']': Inc(Depth);
      '(', '[':
        if Depth > 0 then Dec(Depth)
        else
        begin
          AOpenCol:= K;
          Result  := ABefore[K] = '(';
        end;
      ',': if Depth = 0 then Inc(AArgIndex);
    end;
    Dec(K);
  end;
end;

function TCallResolver.LexicalParenlessLookup(AEnclosingSymbolId: Int64;
  const AName: string; AMatches: TList<TSymbol>; out AValue: TSymbol): Boolean;
var
  ValueKinds: TSymbolKindSet;
  Found     : TList<TSymbol>;
  ScopeId   : Int64         ;
  Scope     : TSymbol       ;
  Kids      : TList<TSymbol>;
  S         : TSymbol       ;
  Depth     : Integer       ;
begin
  AValue    := Default(TSymbol);
  ValueKinds:= [skLocalVar, skParam, skConstDecl, skVarDecl];
  ScopeId   := AEnclosingSymbolId;
  Depth     := 0;
  Found     := TList<TSymbol>.Create;
  try
    while (ScopeId > 0) and (Depth < MAX_LEXICAL_DEPTH) and (Found.Count = 0) and (AValue.Id = 0) do
    begin
      Inc(Depth);
      Kids:= ChildrenOf(ScopeId);
      if Kids <> nil then
        for S in Kids do
          if SameText(S.Name, AName) and (S.Kind in ValueKinds) then AValue:= S
          else if SameText(S.Name, AName) and (S.Kind in METHOD_KINDS) then Found.Add(S);
      { Climb only while the enclosing scope is itself a routine -- the stop
        condition LookupInLexicalScopes uses. }
      Scope:= SymbolById(ScopeId);
      ScopeId:= 0;
      if (Scope.Id > 0) and (Scope.ParentId > 0)
         and (SymbolById(Scope.ParentId).Kind in METHOD_KINDS) then ScopeId:= Scope.ParentId;
    end;
    { A level declaring BOTH a value and a routine of one name is not legal
      Delphi; should the index say so anyway, the value wins and nothing is
      offered as a call target. }
    Result:= AValue.Id > 0;
    if not Result then AMatches.AddRange(Found);
  finally
    Found.Free;
  end;
end;

procedure TCallResolver.AddMethodsOnTypeChain(ATypeId: Int64; const AName: string;
  AMatches: TList<TSymbol>);
var
  A: TTypeAncestor;

  procedure AddFrom(AOwnerId: Int64);
  var
    Kids: TList<TSymbol>;
    S   : TSymbol       ;
  begin
    Kids:= ChildrenOf(AOwnerId);
    if Kids <> nil then
      for S in Kids do
        if (S.Kind in METHOD_KINDS) and SameText(S.Name, AName) then AMatches.Add(S);
  end;

begin
  if ATypeId <= 0 then Exit;
  var Before: Integer:= AMatches.Count;
  AddFrom(ATypeId);
  { X2: a class's implemented interfaces answer only when its own chain
    declares nothing -- the LookupMethodOnType rule. }
  for A in AncestorsOf(ATypeId) do
    if A.Resolved and (A.SymbolId > 0) and not IsImplementedInterface(ATypeId, A) then AddFrom(A.SymbolId);
  NarrowToNearest(AMatches, Before, 0, False);
  if AMatches.Count = Before then
    for A in AncestorsOf(ATypeId) do
      if A.Resolved and (A.SymbolId > 0) and IsImplementedInterface(ATypeId, A) then AddFrom(A.SymbolId);
end;

function TCallResolver.IsImplementedInterface(AOwnerId: Int64; const AAncestor: TTypeAncestor): Boolean;
begin
  Result:= (AAncestor.SymbolId > 0) and (SymbolById(AAncestor.SymbolId).Kind = skInterface)
    and (SymbolById(AOwnerId).Kind <> skInterface);
end;

function TCallResolver.ClassChainParenlessLookup(AClassId: Int64; const AName: string;
  AMatches: TList<TSymbol>): Boolean;
var
  Kinds: TSymbolKindSet;
  A    : TTypeAncestor ;
begin
  Kinds := [skConstDecl, skVarDecl];
  { Properties and fields, own type then ancestors, in one call; then class
    constants and class vars, which LookupMemberOnType excludes. }
  Result:= (LookupMemberOnType(AClassId, AName).Id > 0)
           or (FindChildOfKind(AClassId, AName, Kinds, False).Id > 0);
  if not Result then
    for A in AncestorsOf(AClassId) do
      if A.Resolved and (A.SymbolId > 0)
         and (FindChildOfKind(A.SymbolId, AName, Kinds, False).Id > 0) then Result:= True;
  if not Result then AddMethodsOnTypeChain(AClassId, AName, AMatches);
end;

function TCallResolver.UnitScopeDeclaresValue(ARefFileId: Int64; const ALc: string): Boolean;

  { R1 of the enum binding, verbatim: the own unit sees both sections, another
    unit only its interface, and only when this file uses it. }
  function Visible(AFileId: Int64; const ASection: string): Boolean;
  begin
    Result:= DeclInRefUnit(AFileId, ARefFileId)
             or (SameText(ASection, 'interface') and CandInScope(ARefFileId, AFileId));
  end;

var
  L: TList<TSymbol>       ;
  E: TList<TEnumValueDecl>;
  S: TSymbol              ;
  V: TEnumValueDecl       ;
begin
  Result:= False;
  if FNameToUnitValues.TryGetValue(ALc, L) then
    for S in L do Result:= Result or Visible(S.FileId, S.Section);
  if not Result and FNameToCands.TryGetValue(ALc, L) then
    for S in L do Result:= Result or Visible(S.FileId, S.Section);
  if not Result and FNameToEnumValues.TryGetValue(ALc, E) then
    for V in E do Result:= Result or (not V.Scoped and Visible(V.FileId, V.Section));  { E14: a scoped value shadows nothing }
end;

function TCallResolver.UnitLevelValueVisible(ARefFileId: Int64; const ALc: string): Boolean;
var
  L: TList<TSymbol>;
  S: TSymbol       ;
begin
  Result:= False;
  if not FNameToUnitValues.TryGetValue(ALc, L) then Exit;
  for S in L do
    if DeclInRefUnit(S.FileId, ARefFileId)
       or (SameText(S.Section, 'interface') and CandInScope(ARefFileId, S.FileId)) then Exit(True);
end;

procedure TCallResolver.AddVisibleUnitRoutines(ARefFileId: Int64; const ALc: string;
  AMatches: TList<TSymbol>);
var
  Cands : TList<TSymbol>;
  S     : TSymbol       ;
  Before: Integer       ;
begin
  if not FNameToRoutines.TryGetValue(ALc, Cands) then Exit;
  Before:= AMatches.Count;
  { RUNG 1 -- the ref's own unit, which shadows anything a used unit exports. }
  for S in Cands do
    if DeclInRefUnit(S.FileId, ARefFileId) then AMatches.Add(S);
  if AMatches.Count > Before then Exit;
  { RUNG 2 -- the interface of a unit this file uses. }
  for S in Cands do
    if SameText(S.Section, 'interface') and CandInScope(ARefFileId, S.FileId) then AMatches.Add(S);
  DropCopiesBesideOwn(AMatches, Before); { 1.67 COPYBIND-167: as LookupUnitLevelRoutine rung 2 }
end;

function TCallResolver.FindParenlessCandidates(const ARef: TReference; const AReceiver: string;
  AMatches: TList<TSymbol>): string;
var
  ClassId: Int64  ;
  Value  : TSymbol;
  Lc     : string ;
begin
  Result:= '';
  Lc    := LowerCase(ARef.NameText);
  { 1. Lexical scopes -- a bare name only; `Self.Name` names a member. }
  if (AReceiver = '') and LexicalParenlessLookup(ARef.EnclosingSymbolId, ARef.NameText, AMatches, Value) then
    Result:= 'shadowed';
  { 2. The enclosing class and its ancestors (the outermost routine's owner, so
    a nested routine inside a method is in the class's scope too). }
  if (Result = '') and (AMatches.Count = 0) then
  begin
    EnclosingClassChainDeclares(ARef.EnclosingSymbolId, '', ClassId);
    if (ClassId > 0) and ClassChainParenlessLookup(ClassId, ARef.NameText, AMatches) then
      Result:= 'shadowed';
  end;
  { 3. The unit, then the interfaces of the units it uses. A value spelled like
    the routine anywhere visible declines -- Delphi settles such a clash by
    uses-clause ORDER, which this engine does not model. }
  if (Result = '') and (AMatches.Count = 0) then
  begin
    if AReceiver <> '' then Result:= 'not-found'
    else if UnitScopeDeclaresValue(ARef.FileId, Lc) then Result:= 'shadowed'
    else
    begin
      AddVisibleUnitRoutines(ARef.FileId, Lc, AMatches);
      NarrowByUsesOrder(AMatches, ARef.FileId, ARef.StartLine);
    end;
  end;
  if (Result = '') and (AMatches.Count = 0) then Result:= 'not-found';
end;

{ ---- 2026-09-23: the `with` scope (resolver 1.8.0-alpha, defect D14). ----

  Delphi resolves a bare identifier inside `with A, B do S` against the members
  of B's type, then A's, then the targets of every enclosing with (innermost
  first) -- and only THEN against the ordinary scope, locals included. The
  resolver had no with scope, so a bare call in a with body bound to the
  enclosing class's same-named method (the declaration the compiler does not
  pick), a member access whose receiver was a with member never typed (0 of 283
  on ORM3 CLIENT), and a bare read naming a with member bound to an enum value
  of that name (R7).

  THE TABLE COMES FROM THE SOURCE, NOT THE INDEX. The index stores neither with
  spans nor with targets, and storing them would be an EXTRACTOR change -- a
  re-parse of every database. So the file is parsed here, with the grammar and
  the byte transform the indexer itself applies (EnsureUtf8Bytes, then
  NormalizeLoneCR), which puts a with body's line/column in exactly the
  coordinates refs are stored in. The indexer's IFDEF preprocessing blanks
  bytes without moving them, so positions agree; the grammar keeps the FIRST
  branch of an IFDEF on its own, which is the one residual (a with that exists
  only in a taken ELSE branch is not in this table). Only files whose text
  holds the keyword are parsed at all.

  THE POSTURE is the unit's: bind the member the compiler binds, or NOTHING. A
  target whose type cannot be resolved, or whose ancestry leaves the index, may
  declare any name, so every bare name under it is UNDECIDED and binds nothing
  -- the one documented exception being the enum-value pass (see
  ResolveEnumValueRead). }

{ True when line/column (AL1, AC1) is at or before (AL2, AC2). }
function PosAtOrBefore(AL1, AC1, AL2, AC2: Integer): Boolean;
begin
  Result:= (AL1 < AL2) or ((AL1 = AL2) and (AC1 <= AC2));
end;

{ The UTF-8 text of ANode in ASrc; '' for a null or out-of-range node. }
function WithNodeText(const ANode: TTSNode; const ASrc: TBytes): string;
begin
  Result:= '';
  if ANode.IsNull or (ANode.EndByte <= ANode.StartByte)
     or (Integer(ANode.EndByte) > Length(ASrc)) then Exit;
  Result:= Trim(TEncoding.UTF8.GetString(ASrc, Integer(ANode.StartByte),
                                         Integer(ANode.EndByte - ANode.StartByte)));
end;

{ Fills AEnt's shape from one with ENTITY expression. Anything not recognised
  leaves HeadKind = whUnknown, which types to 0 and so makes every bare name
  under the target undecided. Node names are the grammar's own, as
  TAstChecker.CheckWithHiding already reads them. }
procedure ReadWithEntity(const ANode: TTSNode; const ASrc: TBytes; var AEnt: TWithEntity);
var
  N     : TTSNode;
  Callee: TTSNode;
  Args  : TTSNode;
  Rhs   : string ;
begin
  N:= ANode;
  while (not N.IsNull) and (N.NodeType = 'exprParens') and (N.NamedChildCount = 1) do N:= N.NamedChild(0);
  if N.IsNull then Exit;
  if N.NodeType = 'identifier' then
  begin
    AEnt.Head    := WithNodeText(N, ASrc);
    AEnt.HeadKind:= (if SameText(AEnt.Head, 'Self') then whSelf else whName);
  end
  else if N.NodeType = 'exprBinary' then
  begin
    { `X as T` -- the target is T whatever X is. }
    if SameText(WithNodeText(N.ChildByField('operator'), ASrc), 'as') then
    begin
      AEnt.HeadKind:= whTypeCast;
      AEnt.Head    := WithNodeText(N.ChildByField('rhs'), ASrc);
    end;
  end
  else if N.NodeType = 'exprDot' then
  begin
    Rhs:= WithNodeText(N.ChildByField('rhs'), ASrc);
    if (Rhs = '') or (N.ChildByField('rhs').NodeType <> 'identifier') then Exit;
    if SameText(Rhs, 'Create') then
    begin
      AEnt.HeadKind:= whCreate;
      AEnt.Head    := WithNodeText(N.ChildByField('lhs'), ASrc);
      Exit;
    end;
    ReadWithEntity(N.ChildByField('lhs'), ASrc, AEnt);
    if AEnt.HeadKind <> whUnknown then AEnt.Steps:= AEnt.Steps + [Rhs];
  end
  else if N.NodeType = 'exprCall' then
  begin
    Callee:= N.ChildByField('entity');
    Args  := N.ChildByField('args');
    if Callee.IsNull then Exit;
    if (Callee.NodeType = 'exprDot')
       and SameText(WithNodeText(Callee.ChildByField('rhs'), ASrc), 'Create') then
    begin
      AEnt.HeadKind:= whCreate;
      AEnt.Head    := WithNodeText(Callee.ChildByField('lhs'), ASrc);
    end
    else if (Callee.NodeType = 'identifier') and (not Args.IsNull) and (Args.NamedChildCount = 1) then
    begin
      { `T(X)` -- a hard cast when T names a type. Typing decides; a function
        call of the same shape names no type and so types to 0. }
      AEnt.HeadKind:= whTypeCast;
      AEnt.Head    := WithNodeText(Callee, ASrc);
    end;
  end;
end;

{ Appends every `with` statement under ANode to AList, in PRE-ORDER: an outer
  with lands before the withs nested in its body, which is what lets
  WithScopeAt read the array backwards as innermost-first. }
procedure CollectWithStatements(const ANode: TTSNode; const ASrc: TBytes;
  AList: TList<TWithStatement>);
var
  I   : Integer       ;
  C   : TTSNode       ;
  Body: TTSNode       ;
  St  : TWithStatement;
  E   : TWithEntity   ;
  T   : string        ;
begin
  if ANode.IsNull then Exit;
  if ANode.NodeType = 'with' then
  begin
    St  := Default(TWithStatement);
    Body:= ANode.ChildByField('body');
    if not Body.IsNull then
    begin
      St.BodyLine   := Integer(Body.StartPoint.row) + 1;
      St.BodyCol    := Utf8ByteColToCharCol(ASrc, Body.StartByte, Body.StartPoint.column) + 1; { 1.52 EXTGAPS2: refs columns are characters }
      St.BodyEndLine:= Integer(Body.EndPoint.row) + 1;
      St.BodyEndCol := Utf8ByteColToCharCol(ASrc, Body.EndByte, Body.EndPoint.column) + 1;
    end;
    { The entities are the named children that are neither the body nor a
      keyword/comment -- `with A, B do` is ONE node with REPEATED entity
      fields, and kWith / kDo are named children of it. }
    for I:= 0 to ANode.NamedChildCount - 1 do
    begin
      C:= ANode.NamedChild(I);
      if (not Body.IsNull) and (C.StartByte = Body.StartByte) and (C.EndByte = Body.EndByte) then Continue;
      T:= C.NodeType;
      if (T = 'comment') or ((Length(T) > 1) and (T[1] = 'k') and CharInSet(T[2], ['A'..'Z'])) then Continue;
      E        := Default(TWithEntity);
      E.Line   := Integer(C.StartPoint.row) + 1;
      E.Col    := Utf8ByteColToCharCol(ASrc, C.StartByte, C.StartPoint.column) + 1;
      E.EndLine:= Integer(C.EndPoint.row) + 1;
      E.EndCol := Utf8ByteColToCharCol(ASrc, C.EndByte, C.EndPoint.column) + 1;
      ReadWithEntity(C, ASrc, E);
      St.Entities:= St.Entities + [E];
    end;
    AList.Add(St);
  end;
  for I:= 0 to ANode.NamedChildCount - 1 do
    CollectWithStatements(ANode.NamedChild(I), ASrc, AList);
end;

function TCallResolver.WithStatementsOf(AFileId: Int64): TArray<TWithStatement>;
var
  Lines  : TStringList;
  InBrace: Boolean    ;
  InStar : Boolean    ;
  Found  : Boolean    ;
  Src    : TBytes     ;
  Parser : TTSParser  ;
  Tree   : TTSTree    ;
  List   : TList<TWithStatement>;
  Whole  : TWithStatement;
begin
  if FWith.Statements.TryGetValue(AFileId, Result) then Exit;
  Result := nil;
  Lines  := LinesOf(AFileId);
  Found  := False;
  InBrace:= False;
  InStar := False;
  if Lines <> nil then
    for var LItem in Lines do
      if LineHasWithKeyword(LItem, InBrace, InStar) then
      begin
        Found:= True;
        Break;
      end;
  if Found then
  begin
    List:= TList<TWithStatement>.Create;
    try
      try
        Src   := NormalizeLoneCR(EnsureUtf8Bytes(TFile.ReadAllBytes(FStore.GetFilePath(AFileId))));
        Parser:= TTSParser.Create;
        try
          Parser.Language:= TreeSitterDelphi13;
          Tree:= Parser.Parse(
            function (AByteIndex: UInt32; APosition: TTSPoint; var ABytesRead: UInt32): TBytes
            var Remaining: Integer;
            begin
              Remaining:= Max(0, Length(Src) - Integer(AByteIndex));
              SetLength(Result, Remaining);
              if Remaining > 0 then Move(Src[AByteIndex], Result[0], Remaining);
              ABytesRead:= Remaining;
            end, TTSInputEncoding.TSInputEncodingUTF8);
        finally
          Parser.Free;
        end;
        if Tree = nil then raise EInOutError.Create('with scope: the parse produced no tree');
        try
          CollectWithStatements(Tree.RootNode, Src, List);
        finally
          Tree.Free;
        end;
        Result:= List.ToArray;
        Inc(FWith.Stats.Files);
        Inc(FWith.Stats.Statements, List.Count);
      except
        on Exception do
        begin
          { The keyword is there and the statements could not be read: one
            whole-file statement with an untypable target makes every bare name
            in the file UNDECIDED. Never "no with here". }
          Whole            := Default(TWithStatement);
          Whole.BodyLine   := 1;
          Whole.BodyCol    := 1;
          Whole.BodyEndLine:= MaxInt;
          Whole.BodyEndCol := MaxInt;
          SetLength(Whole.Entities, 1);
          Whole.Entities[0].State:= 2;
          Result:= [Whole];
        end;
      end;
    finally
      List.Free;
    end;
  end;
  FWith.Statements.Add(AFileId, Result);
end;

function TCallResolver.TypeOfMember(ATypeId: Int64; const AName: string): Int64;
var
  M     : TSymbol;
  R     : TSymbol;
  Conf  : string ;
  Target: Int64  ;
begin
  Result:= 0;
  if ATypeId <= 0 then Exit;
  M:= LookupMemberOnType(ATypeId, AName);
  if M.Id > 0 then Exit(DeclaredTypeId(M.Signature, M, M.FileId)); { 1.68 ANONREC: an inline record member }
  { A zero-argument function member stands for its result: `with Obj.Current do`. }
  Target:= LookupMethodOnType(ATypeId, AName, 0, True, Conf);
  if (Target <= 0) or (Conf <> 'certain') then Exit;
  R:= SymbolById(Target);
  if IsParenlessCallable(R) then Result:= ResolveTypeNameToSymbol(SignatureReturnType(R.Signature), R.FileId);
end;

function TCallResolver.ChainSegmentValue(ATypeId: Int64; const AName: string; var AResolveFile: Int64): TSymbol;
begin
  Result:= LookupMemberOnType(ATypeId, AName);
  if Result.Id > 0 then Exit;
  var Conf: string;
  var Target: Int64:= LookupMethodOnType(ATypeId, AName, 0, True, Conf);
  if (Target <= 0) or (Conf <> 'certain') then Exit;
  var Fn: TSymbol:= SymbolById(Target);
  if not IsParenlessCallable(Fn) then Exit;
  Result          := Fn;
  Result.Signature:= SignatureReturnType(Fn.Signature);
  AResolveFile    := Fn.FileId;
end;

function TCallResolver.TypeOfBareName(const ARef: TReference; ALine, ACol: Integer;
  const AName: string): Int64;
var
  LT     : Int64          ;
  K      : TWithMemberKind;
  ClassId: Int64          ;
begin
  Result:= 0;
  { An outer with target is nearer than any local -- the name is typed through
    it, or not at all when it is undecided. }
  case WithScopeAt(ARef, ALine, ACol, AName, LT, K) of
    wvMember: if K in [wmValue, wmRoutine] then Result:= TypeOfMember(LT, AName);
    wvNone:
      if SameText(AName, 'Self') then
      begin
        EnclosingClassChainDeclares(ARef.EnclosingSymbolId, '', ClassId);
        Result:= ClassId;
      end
      else
        Result:= TypeOfOrdinaryName(ARef, AName);
  end;
end;

{ The written type in a const's signature, `TPoint2 = (Alpha: 1)`; '' when none leads it (ConstSignatureOf). }
function ConstTypeText(const ASignature: string): string;
const
  CEq = ' = ';
begin
  var P:= Pos(CEq, ASignature);
  Result:= if P > 1 then Trim(Copy(ASignature, 1, P - 1)) else '';
end;

{ A unit-level value a type can be read off: a var, or a const with a written type. }
function TypedUnitValue(const ASym: TSymbol): Boolean;
begin
  Result:= (ASym.Kind = skVarDecl) or ((ASym.Kind = skConstDecl) and (ConstTypeText(ASym.Signature) <> ''));
end;

function TCallResolver.TypeOfOrdinaryName(const ARef: TReference; const AName: string): Int64;
var
  Ignored: string;
begin
  Result:= TypeOfOrdinaryName(ARef, AName, Ignored);
end;

function TCallResolver.TypeOfOrdinaryName(const ARef: TReference; const AName: string; out ATypeText: string): Int64;
var
  M      : TSymbol       ;
  ClassId: Int64         ;
  L      : TList<TSymbol>;
  S      : TSymbol       ;
  Hits   : Integer       ;
  Declared: Boolean      ;
begin
  ATypeText:= '';
  { A local or parameter: the nearest declaration covering the site. One that
    covers nothing here types to nothing, and still shadows everything below. }
  M:= LocalInScopeAt(ARef, AName, Declared);
  ATypeText:= Trim(LocalTypeText(M));
  if M.Id > 0 then Exit(DeclaredTypeId(ATypeText, M, ARef.FileId)); { 1.68 OVLOCAL: a routine-local type first }
  if Declared then Exit(0);
  EnclosingClassChainDeclares(ARef.EnclosingSymbolId, '', ClassId);
  M:= LookupMemberOnType(ClassId, AName);
  ATypeText:= Trim(M.Signature);
  if M.Id > 0 then Exit(DeclaredTypeId(M.Signature, M, M.FileId)); { 1.68 ANONREC: an inline record member }
  { A unit-level var or typed const visible from here: exactly one, or nothing.
    E-PARSER-NOREFS: `COne.Alpha` on `COne: TPoint2 = (Alpha: 1)` had no receiver type, so the rename
    that the field name in the initializer now allows still refused on the read. }
  Hits:= 0;
  if FNameToUnitValues.TryGetValue(LowerCase(AName), L) then
    for S in L do
      if TypedUnitValue(S) and (DeclInRefUnit(S.FileId, ARef.FileId)
         or (SameText(S.Section, 'interface') and CandInScope(ARef.FileId, S.FileId))) then
      begin
        Inc(Hits);
        M:= S;
      end;
  { Last: the name IS a type -- `with TFoo do` reaches its class members. }
  if Hits = 0 then
  begin
    Result:= ResolveTypeNameToSymbol(AName, ARef.FileId);
    if Result > 0 then ATypeText:= AName;
  end
  else if Hits = 1 then
  begin
    ATypeText:= if M.Kind = skConstDecl then ConstTypeText(M.Signature) else Trim(M.Signature);
    Result:= DeclaredTypeId(ATypeText, M, M.FileId); { 1.68 ANONREC: GVar: record ... end }
  end
  else Result:= 0;
end;

function TCallResolver.TypeOfFunctionResult(const ARef: TReference; const AName: string): Int64;
var
  Ignored: string;
begin
  Result:= TypeOfFunctionResult(ARef, AName, Ignored);
end;

procedure TCallResolver.AddCrossUnitParenlessOverloads(const ARef: TReference; AMatches: TList<TSymbol>);
begin
  for var S: TSymbol in AMatches do
    if IsParenlessCallable(S) or not DeclInRefUnit(S.FileId, ARef.FileId)
       or not ContainsText(' ' + SymbolById(S.Id).Directives + ' ', DIRECTIVE_OVERLOAD_TOKEN) then Exit;
  var Cands: TList<TSymbol>;
  if not FNameToRoutines.TryGetValue(LowerCase(AMatches[0].Name), Cands) then Exit;
  var Added: TArray<TSymbol>:= nil;
  for var S: TSymbol in Cands do
    if not DeclInRefUnit(S.FileId, ARef.FileId) and SameText(S.Section, 'interface')
       and CandInScope(ARef.FileId, S.FileId) and IsParenlessCallable(S)
       and ContainsText(' ' + SymbolById(S.Id).Directives + ' ', DIRECTIVE_OVERLOAD_TOKEN) then
      Added:= Added + [S];
  if Added = nil then Exit;
  AMatches.Clear;
  AMatches.AddRange(Added);
end;

function TCallResolver.TypeOfFunctionResult(const ARef: TReference; const AName: string; out ARetText: string;
  AParenless: Boolean): Int64;
var
  Probe  : TReference    ;
  Matches: TList<TSymbol>;
  S      : TSymbol       ;
  RetType: string        ;
  TypeId : Int64         ;
begin
  Result  := 0;
  ARetText:= '';
  if AName = '' then Exit;
  Probe         := ARef;
  Probe.NameText:= AName;
  Matches       := TList<TSymbol>.Create;
  try
    if FindParenlessCandidates(Probe, '', Matches) <> '' then Exit;
    { 2.2 X1: a bare name read as a value calls only an overload that needs no argument; the procedures and the
      functions with a required parameter beside it are not candidates there. }
    { 2.2 X6 (d): the own unit's `overload` procedures do not hide a used unit's `overload` set -- Delphi merges
      overloads across units -- so with no zero-argument candidate here, the used units' join (EBaseClasses.ELog
      beside ELogging.ELog: IEurekaLogger). }
    if AParenless and (Matches.Count > 0) then AddCrossUnitParenlessOverloads(ARef, Matches);
    if AParenless and (Matches.Count > 1) then
    begin
      var Callable: Integer:= 0;
      for S in Matches do
        if IsParenlessCallable(S) then Inc(Callable);
      if Callable > 0 then
        for var I: Integer:= Matches.Count - 1 downto 0 do
          if not IsParenlessCallable(Matches[I]) then Matches.Delete(I);
    end;
    { Item 4: the return type TEXT, when every candidate writes the same leaf
      -- known even when the type is a library one. }
    for S in Matches do
    begin
      RetType:= NormalizeTypeLeaf(SignatureReturnType(S.Signature));
      if (RetType = '') or ((ARetText <> '') and not SameText(RetType, ARetText)) then
      begin
        ARetText:= '';
        Break;
      end;
      ARetText:= RetType;
    end;
    { Every candidate must be a function, and all must name ONE type: the
      return type is resolved in the DECLARING unit's scope, where it is
      written. }
    for S in Matches do
    begin
      RetType:= SignatureReturnType(S.Signature);
      TypeId := if RetType = '' then 0 else ResolveTypeNameToSymbol(RetType, S.FileId);
      if (TypeId = 0) or ((Result > 0) and (TypeId <> Result)) then Exit(0);
      Result:= TypeId;
    end;
  finally
    Matches.Free;
  end;
end;

function TCallResolver.WithEntityType(const ARef: TReference; const AStmts: TArray<TWithStatement>;
  AStmt, AEnt: Integer): Int64;
var
  E: TWithEntity;
  T: Int64      ;
  K: Integer    ;
begin
  E:= AStmts[AStmt].Entities[AEnt];
  if E.State = 2 then Exit(E.TypeId);
  if E.State = 1 then Exit(0); { a cycle -- cannot happen for well-formed nesting }
  AStmts[AStmt].Entities[AEnt].State:= 1;
  T:= 0;
  case E.HeadKind of
    whSelf               : EnclosingClassChainDeclares(ARef.EnclosingSymbolId, '', T);
    whTypeCast, whCreate : T:= ResolveTypeNameToSymbol(E.Head, ARef.FileId);
    whName               : T:= TypeOfBareName(ARef, E.Line, E.Col, E.Head);
  end;
  for K:= 0 to High(E.Steps) do
    if T > 0 then T:= TypeOfMember(T, E.Steps[K]);
  if (T > 0) and (SymbolById(T).Kind not in TYPE_KINDS) then T:= 0;
  AStmts[AStmt].Entities[AEnt].TypeId:= T;
  AStmts[AStmt].Entities[AEnt].State := 2;
  Result:= T;
end;

{ True when AName is a member every class (TObject) or every interface
  (IInterface) has, which the PROJECT index never holds. A with target always
  has them, so a bare `Free` under one names the target's Free -- which cannot
  be bound here, and must not fall through to a same-named routine outside.
  The class list is TAstChecker.CheckWithHiding's floor. }
function IsFloorMember(AOwnerKind: TSymbolKind; const AName: string): Boolean;
const
  OBJECT_FLOOR: array[0..24] of string = (
    'Free', 'Create', 'Destroy', 'ClassName', 'ClassType', 'ClassParent',
    'ClassInfo', 'InstanceSize', 'InheritsFrom', 'ToString', 'Equals',
    'GetHashCode', 'DisposeOf', 'FieldAddress', 'GetInterface',
    'GetInterfaceEntry', 'GetInterfaceTable', 'UnitName', 'QualifiedClassName',
    'SafeCallException', 'AfterConstruction', 'BeforeDestruction', 'Dispatch',
    'DefaultHandler', 'NewInstance');
  INTF_FLOOR: array[0..2] of string = ('QueryInterface', '_AddRef', '_Release');
begin
  Result:= False;
  if AOwnerKind = skClass then
  begin
    for var F: string in OBJECT_FLOOR do
      Result:= Result or SameText(F, AName);
  end
  else if AOwnerKind = skInterface then
    for var F: string in INTF_FLOOR do
      Result:= Result or SameText(F, AName);
end;

function TCallResolver.LevelMemberKind(ALevelId: Int64; const AName: string;
  ARefFileId: Int64): TWithMemberKind;
var
  Kids      : TList<TSymbol>;
  S         : TSymbol       ;
  HasValue  : Boolean       ;
  HasRoutine: Boolean       ;
  HasOther  : Boolean       ;
  Hidden    : Boolean       ;
begin
  HasValue  := False;
  HasRoutine:= False;
  HasOther  := False;
  Hidden    := False;
  Kids      := ChildrenOf(ALevelId);
  if Kids <> nil then
    for S in Kids do
      if SameText(S.Name, AName) and (S.Kind not in [skLocalVar, skParam]) then
      begin
        { A private or protected member of a type declared in ANOTHER unit is
          not in scope from here, so the name would fall through to an outer
          scope -- which this cannot confirm. Undecided, not "absent". }
        if (S.FileId <> ARefFileId)
           and (ContainsText(S.Modifiers, 'private') or ContainsText(S.Modifiers, 'protected')) then
          Hidden:= True
        else if S.Kind in [skProperty, skField] then HasValue:= True
        else if S.Kind in METHOD_KINDS then HasRoutine:= True
        else HasOther:= True;
      end;
  if Hidden or (HasValue and HasRoutine) then Result:= wmUnknown
  else if HasValue then Result:= wmValue
  else if HasRoutine then Result:= wmRoutine
  else if HasOther then Result:= wmOther
  else Result:= wmNone;
end;

function TCallResolver.WithMemberKind(ATypeId: Int64; const AName: string;
  ARefFileId: Int64): TWithMemberKind;
var
  A   : TTypeAncestor;
  Conf: string       ;
begin
  { The NEAREST declaring level decides, as in Delphi's own member lookup: the
    type itself, then each resolved ancestor in order. }
  Result:= LevelMemberKind(ATypeId, AName, ARefFileId);
  if Result = wmNone then
    for A in AncestorsOf(ATypeId) do
      if (Result = wmNone) and A.Resolved and (A.SymbolId > 0) then
        Result:= LevelMemberKind(A.SymbolId, AName, ARefFileId);
  { A class or record HELPER's method is in the with scope too. }
  if (Result = wmNone) and (LookupMethodOnType(ATypeId, AName, 0, False, Conf) > 0) then Result:= wmRoutine;
  if (Result = wmNone) and IsFloorMember(SymbolById(ATypeId).Kind, AName) then Result:= wmUnknown;
end;
function TCallResolver.SurfaceComplete(ATypeId: Int64): Boolean;
var
  A: TTypeAncestor;
begin
  if FWith.SurfaceComplete.TryGetValue(ATypeId, Result) then Exit;
  Result:= True;
  for A in AncestorsOf(ATypeId) do
    { TObject / IInterface are the floor WithMemberKind already answers for;
      any other ancestor outside this index may declare anything. }
    if (not A.Resolved or (A.SymbolId <= 0)) and not IsRootAncestorName(A.Name) then Result:= False;
  FWith.SurfaceComplete.Add(ATypeId, Result);
end;

function TCallResolver.LibraryProvesAbsent(ATypeId: Int64; const AName: string): Boolean;
var
  A: TTypeAncestor;
begin
  Result:= True;
  for A in AncestorsOf(ATypeId) do
    if Result and (not A.Resolved or (A.SymbolId <= 0)) and not IsRootAncestorName(A.Name) then
      Result:= FOracle.MemberProvablyAbsent(A.Name, AName, FStore);
end;

function TCallResolver.LayerVerdict(const ARef: TReference; const AStmts: TArray<TWithStatement>;
  AStmt, AEnt: Integer; const AName: string; out ALayerType: Int64;
  out AKind: TWithMemberKind): TWithVerdict;
var
  LT: Int64;
begin
  ALayerType:= 0;
  AKind     := wmNone;
  LT        := WithEntityType(ARef, AStmts, AStmt, AEnt);
  if LT > 0 then AKind:= WithMemberKind(LT, AName, ARef.FileId);
  if (LT <= 0) or (AKind = wmUnknown) then Result:= wvUndecided
  else if AKind <> wmNone then
  begin
    Result    := wvMember;
    ALayerType:= LT;
  end
  { Absent from a surface that leaves the index is not absent, unless the library
    holds the rest of that surface and it lacks the name too. }
  else Result:= if SurfaceComplete(LT) or LibraryProvesAbsent(LT, AName) then wvNone else wvUndecided;
end;

function TCallResolver.WithScopeAt(const ARef: TReference; ALine, ACol: Integer;
  const AName: string; out ALayerType: Int64; out AKind: TWithMemberKind): TWithVerdict;
var
  Stmts: TArray<TWithStatement>;
  I, J : Integer;
  Hi   : Integer;
begin
  Result    := wvNone;
  ALayerType:= 0;
  AKind     := wmNone;
  Stmts     := nil;
  if (AName <> '') and (ALine >= 1) and (ARef.FileId > 0) then Stmts:= WithStatementsOf(ARef.FileId);
  { A file edited since it was indexed: its with spans no longer line up with
    the stored positions, so nothing here can be decided. }
  if (Length(Stmts) > 0) and FileIsStale(ARef.FileId) then Exit(wvUndecided);
  I:= High(Stmts);
  while (I >= 0) and (Result = wvNone) do
  begin
    { Inside the BODY every entity is a layer. Inside entity J (J >= 1) only
      the entities BEFORE it are: `with A, B do` is `with A do with B do`. }
    Hi:= -1;
    if PosAtOrBefore(Stmts[I].BodyLine, Stmts[I].BodyCol, ALine, ACol)
       and not PosAtOrBefore(Stmts[I].BodyEndLine, Stmts[I].BodyEndCol, ALine, ACol) then
      Hi:= High(Stmts[I].Entities)
    else
      for J:= High(Stmts[I].Entities) downto 1 do
        if (Hi < 0) and PosAtOrBefore(Stmts[I].Entities[J].Line, Stmts[I].Entities[J].Col, ALine, ACol)
           and not PosAtOrBefore(Stmts[I].Entities[J].EndLine, Stmts[I].Entities[J].EndCol, ALine, ACol) then
          Hi:= J - 1;
    { LAST-listed entity first; the first layer with an answer decides. }
    J:= Hi;
    while (J >= 0) and (Result = wvNone) do
    begin
      Result:= LayerVerdict(ARef, Stmts, I, J, AName, ALayerType, AKind);
      Dec(J);
    end;
    Dec(I);
  end;
end;
{ True when ASegs is a non-empty chain of plain identifiers -- `A`, `A.B.C`. }
function IsIdentChain(const ASegs: TArray<string>): Boolean;
var
  Seg: string ;
  J  : Integer;
begin
  Result:= Length(ASegs) > 0;
  for Seg in ASegs do
  begin
    Result:= Result and (Seg <> '') and IsIdentStart(Seg[1]);
    for J:= 2 to Length(Seg) do
      Result:= Result and IsIdentPart(Seg[J]);
  end;
end;

{ 149-RB1: declared here for TypeReceiverThroughWith's call-head shape; defined beside TypeOfCallChain. }
function IsOneParenGroup(const AText: string): Boolean; forward;

function TCallResolver.TypeReceiverThroughWith(const ACallRef: TReference;
  const AReceiverExpr: string; out AHandled: Boolean): Int64;
var
  Segs   : TArray<string> ;
  J      : Integer        ;
  LT     : Int64          ;
  MK     : TWithMemberKind;
  Verdict: TWithVerdict   ;
begin
  Result  := 0;
  AHandled:= False;
  { Only a plain identifier chain has a LEADING identifier the with scope can
    supply; a cast, a call or an indexer is typed by the ordinary rungs, and an
    explicit Self is never a with member. }
  Segs:= AReceiverExpr.Split(['.']);
  { 149-RB1 (145 gaps a, W17): a CALL head -- `with H do Names().FLeaf`, `Names(1).A.B` -- is one identifier,
    ONE paren group, then plain identifiers. The head is typed as the with member ROUTINE's result (a value
    member followed by parens is not read here); every other parenthesised shape stays with the ordinary rungs. }
  var CallHead: Boolean:= False;
  var POpen: Integer:= Pos('(', AReceiverExpr);
  if (POpen > 1) and IsIdentChain([Trim(Copy(AReceiverExpr, 1, POpen - 1))]) then
  begin
    var PClose: Integer:= AReceiverExpr.LastIndexOf(')') + 1;
    var Tail  : string := Copy(AReceiverExpr, PClose + 1, MaxInt);
    var Rest  : TArray<string>:= [];
    if Tail.StartsWith('.') then Rest:= Copy(Tail, 2, MaxInt).Split(['.']);
    if IsOneParenGroup(Copy(AReceiverExpr, POpen, PClose - POpen + 1)) and ((Tail = '') or IsIdentChain(Rest)) then
    begin
      Segs    := [Trim(Copy(AReceiverExpr, 1, POpen - 1))] + Rest;
      CallHead:= True;
    end;
  end;
  if not IsIdentChain(Segs) or SameText(Segs[0], 'Self') then Exit;
  Verdict := WithScopeAt(ACallRef, ACallRef.StartLine, ACallRef.StartCol, Segs[0], LT, MK);
  AHandled:= Verdict <> wvNone;
  if CallHead and (MK <> wmRoutine) then MK:= wmNone;
  if (Verdict = wvMember) and (MK in [wmValue, wmRoutine]) then
  begin
    Result:= TypeOfMember(LT, Segs[0]);
    for J:= 1 to High(Segs) do
      if Result > 0 then Result:= TypeOfMember(Result, Segs[J]);
  end;
  if Result > 0 then Inc(FWith.Stats.ReceiverTyped)
  else if AHandled then Inc(FWith.Stats.ReceiverDeclined);
end;
function TCallResolver.IsProceduralTypeText(const ATypeText: string; AFileId: Int64): Boolean;
var
  Id: Int64;
  S : TSymbol;
begin
  Result:= IsProceduralText(ATypeText);
  if Result or (Trim(ATypeText) = '') then Exit;
  Id:= ResolveTypeNameToSymbol(ATypeText, AFileId);
  if Id <= 0 then Exit;
  S     := SymbolById(Id);
  Result:= (S.Kind = skTypeAlias) and IsProceduralText(S.Signature);
end;

function TCallResolver.AssignedTypeText(const ARef: TReference; const ALine, ALhs: string): string;
var
  Lhs      : string ;
  LeafStart: Integer;
  Leaf     : string ;
  Rcv      : string ;
  ClassId  : Int64  ;
  S        : TSymbol;
  Scratch  : TList<TSymbol>;
begin
  Result   := '';
  Lhs      := TrimRight(ALhs);
  LeafStart:= Length(Lhs);
  while (LeafStart >= 1) and IsIdentPart(Lhs[LeafStart]) do Dec(LeafStart);
  Inc(LeafStart);
  Leaf:= Copy(Lhs, LeafStart, MaxInt);
  if (Leaf = '') or not IsIdentStart(Leaf[1]) then Exit;
  { Lhs is a prefix of ALine, so LeafStart is the leaf's column in ALine too. }
  Rcv:= ExtractReceiverExpr(ALine, LeafStart);
  if Rcv <> '' then
  begin
    ClassId:= TypeReceiver(ARef, Rcv);
    Result := LookupMemberOnType(ClassId, Leaf).Signature;
    { 1.69 STORE-REQ R4: `Unit.Hook:= Handler` -- a receiver that does not type may be a UNIT
      name; the target is then that unit's variable, and its declared type decides as for a bare
      one. Without this a function handler on such a line read as a paren-less call it cannot be
      (it needs arguments) and stayed unbound, so no indirect edge reached it (ORM3
      uPlanEditForms.pas:123 `uPLANLIST.PlanEditFormHook:= ShowPlanEditor`). }
    if (Result = '') and (ClassId = 0) then
    begin
      var LeafRef: TReference:= ARef;
      LeafRef.NameText:= Leaf;
      var VarId: Int64:= LookupUnitQualifiedValue(LeafRef, Rcv, 0);
      if VarId > 0 then Result:= SymbolById(VarId).Signature;
    end;
  end
  else if SameText(Leaf, 'Result') then
  begin
    { Review 2026-10-23 (W5-res2): inside an anonymous method Result is ITS
      result -- '' unless its return type is the routine's. }
    var AnonDeclined: Boolean;
    Result:= ResultTypeAt(ARef, AnonDeclined);
  end
  else
  begin
    Scratch:= TList<TSymbol>.Create;
    try
      if LexicalParenlessLookup(ARef.EnclosingSymbolId, Leaf, Scratch, S) then Result:= S.Signature;
    finally
      Scratch.Free;
    end;
    if Result = '' then
    begin
      EnclosingClassChainDeclares(ARef.EnclosingSymbolId, '', ClassId);
      if ClassId > 0 then Result:= LookupMemberOnType(ClassId, Leaf).Signature;
    end;
    if (Result = '') and FNameToUnitValues.ContainsKey(LowerCase(Leaf)) then
      for S in FNameToUnitValues[LowerCase(Leaf)] do
        if (Result = '') and (DeclInRefUnit(S.FileId, ARef.FileId)
           or (SameText(S.Section, 'interface') and CandInScope(ARef.FileId, S.FileId))) then
          Result:= S.Signature;
  end;
end;

function TCallResolver.CalleeTakesProcedural(const ARef: TReference; const ALine: string;
  AOpenCol, AArgIndex: Integer; const AResultType: string): Boolean;
var
  NameEnd  : Integer;
  NameStart: Integer;
  Callee   : string ;
  Rcv      : string ;
  ClassId  : Int64  ;
  Cands    : TList<TSymbol>;
  Value    : TSymbol;
  C        : TSymbol;
  PType    : string ;
begin
  Result := False;
  NameEnd:= AOpenCol - 1;
  while (NameEnd >= 1) and CharInSet(ALine[NameEnd], [' ', #9]) do Dec(NameEnd);
  NameStart:= NameEnd;
  while (NameStart >= 1) and IsIdentPart(ALine[NameStart]) do Dec(NameStart);
  Inc(NameStart);
  Callee:= Copy(ALine, NameStart, NameEnd - NameStart + 1);
  { A keyword or a bare `(` groups an expression; nothing here is a callee, and
    no routine in the index is named `if`, so the lookup below finds nothing. }
  if (Callee = '') or not IsIdentStart(Callee[1]) then Exit;
  Rcv  := ExtractReceiverExpr(ALine, NameStart);
  Cands:= TList<TSymbol>.Create;
  try
    { EVERY candidate the name could reach, not just the one a call ref would
      pick: one procedural parameter among an overload set is enough doubt. }
    if Rcv = '' then
    begin
      LexicalParenlessLookup(ARef.EnclosingSymbolId, Callee, Cands, Value);
      EnclosingClassChainDeclares(ARef.EnclosingSymbolId, '', ClassId);
      AddMethodsOnTypeChain(ClassId, Callee, Cands);
      AddVisibleUnitRoutines(ARef.FileId, LowerCase(Callee), Cands);
    end
    else
      AddMethodsOnTypeChain(TypeReceiver(ARef, Rcv), Callee, Cands);
    for C in Cands do
    begin
      PType:= ParamTypeAt(C.Signature, AArgIndex);
      if (PType <> '') and not SameText(PType, AResultType)
         and IsProceduralTypeText(PType, C.FileId) then Result:= True;
    end;
  finally
    Cands.Free;
  end;
end;

function TCallResolver.ParenlessIsProcValue(const ARef: TReference; ALines: TStringList; const AReceiver,
  AResultType: string): Boolean;
var
  Line    : string ;
  Prev    : string ;
  Before  : string ;
  After   : string ;
  LhsType : string ;
  OpenCol : Integer;
  ArgIndex: Integer;
  WholeArg: Boolean;
  Ln      : Integer;
begin
  Line  := ALines[ARef.StartLine - 1];
  Before:= TrimRight(Copy(Line, 1, ARef.StartCol - 1));
  if AReceiver <> '' then
  begin
    { `Self.Name`: the expression starts at the receiver. }
    if EndsStr('.', Before) then Before:= TrimRight(Copy(Before, 1, Length(Before) - 1));
    if EndsText(AReceiver, Before) then Before:= TrimRight(Copy(Before, 1, Length(Before) - Length(AReceiver)));
  end;
  { D16c (1.8.0): the site's text is read ACROSS LINES. `RegisterGen(` on one
    line and `NextId);` on the next is one argument, and reading only the ref's
    own line saw no argument list at all, so the read BOUND as a call where the
    source passed the routine as a value. The lines above are prepended until a
    completed statement (`;` at the end) -- an argument list or an assignment
    never spans one -- within the argument scan's own budget. Line comments are
    dropped so a `(` in one cannot pose as the list's opening bracket. }
  Ln:= ARef.StartLine - 1;
  while (Ln >= 1) and (ARef.StartLine - Ln <= ARGSCAN_MAX_LINES) do
  begin
    Prev:= Trim(StripLineComment(ALines[Ln - 1]));
    if EndsStr(';', Prev) then Break;
    Before:= TrimRight(Prev + ' ' + Before);
    Dec(Ln);
  end;
  { ...and the text AFTER the name continues on the next non-empty line. }
  After:= TrimLeft(StripLineComment(Copy(Line, ARef.StartCol + Length(ARef.NameText), MaxInt)));
  Ln   := ARef.StartLine + 1;
  while (After = '') and (Ln <= ALines.Count) and (Ln - ARef.StartLine <= ARGSCAN_MAX_LINES) do
  begin
    After:= TrimLeft(StripLineComment(ALines[Ln - 1]));
    Inc(Ln);
  end;

  if EndsStr('@', Before) then
    Result:= True { the ADDRESS of the routine }
  else if EndsStr(':=', Before) and EndsStatement(After) then
  begin
    { The WHOLE right side of an assignment: a call when the target holds a
      value, the routine's address when the target is procedural. A target of
      exactly the routine's return type takes the result, even when that type
      is itself procedural. }
    LhsType:= AssignedTypeText(ARef, Before, Copy(Before, 1, Length(Before) - 2));
    Result := (LhsType <> '') and not SameText(LhsType, AResultType)
              and IsProceduralTypeText(LhsType, ARef.FileId);
  end
  else
  begin
    { A WHOLE argument: the callee's parameter type decides the same way. }
    WholeArg:= (EndsStr('(', Before) or EndsStr(',', Before))
               and (StartsStr(')', After) or StartsStr(',', After));
    Result  := WholeArg and FindArgumentListOpen(Before, OpenCol, ArgIndex)
               and CalleeTakesProcedural(ARef, Before, OpenCol, ArgIndex, AResultType);
  end;
end;

{ 2.2 X1: True when the bare name at ARef is followed, on its own line, by `.` (not the `..` of a range):
  the name is a member-access receiver. }
function ParenlessIsReceiver(const ARef: TReference; ALines: TStringList): Boolean;
begin
  var After: string:= TrimLeft(StripLineComment(Copy(ALines[ARef.StartLine - 1],
    ARef.StartCol + Length(ARef.NameText), MaxInt)));
  Result:= StartsStr('.', After) and not StartsStr('..', After);
end;

procedure TCallResolver.TallyParenless(const AReason: string);
begin
  if AReason = '' then Inc(FParenlessStats.Bound)
  else if AReason = 'not-found' then Inc(FParenlessStats.NotFound)
  else if AReason = 'shadowed' then Inc(FParenlessStats.Shadowed)
  else if AReason = 'not-callable' then Inc(FParenlessStats.NotCallable)
  else if AReason = 'proc-value' then Inc(FParenlessStats.ProcValue)
  else if AReason = 'with-scope' then Inc(FParenlessStats.WithScope)
  else if AReason = 'qualified' then Inc(FParenlessStats.Qualified)
  else Inc(FParenlessStats.Unreadable);
end;

function TCallResolver.BareReadSite(const ARef: TReference; out ALines: TStringList;
  out AReceiver: string): string;
begin
  Result   := '';
  AReceiver:= '';
  ALines   := LinesOf(ARef.FileId);
  if (ALines = nil) or FileIsStale(ARef.FileId) or (ARef.NameText = '')
     or (ARef.StartLine < 1) or (ARef.StartLine > ALines.Count) then
    Result:= 'unreadable'
  else
  begin
    { T-11: the parse fact first (N-05 `Self`), the line scan only without it. }
    AReceiver:= if ARef.ReceiverText <> '' then ARef.ReceiverText
                else ExtractReceiverExpr(ALines[ARef.StartLine - 1], ARef.StartCol);
    if (AReceiver <> '') and not SameText(AReceiver, 'Self') then Result:= 'qualified';
  end;
end;

function TCallResolver.ResolveParenlessRead(const ARef: TReference; out AReason: string): TCallEdge;
var
  Lines  : TStringList   ;
  Rcv    : string        ;
  Matches: TList<TSymbol>;
  S      : TSymbol       ;
  Conf   : string        ;
  Target : Int64         ;
  RetType: string        ;
  WithType: Int64          ;
  WithKind: TWithMemberKind;
  ByWith  : Boolean        ;
begin
  if MultiHostRef(ARef) then Exit(AcrossHostsEdge(ARef, ResolveParenlessRead, AReason)); { v151 INC (OQ18) }
  Result      := Default(TCallEdge);
  Result.RefId:= ARef.Id;
  { The site's own text decides three of the rules, so a line that does not
    match the index is a decline, not a guess -- the stale-file rule every other
    rung of this unit follows. }
  AReason := BareReadSite(ARef, Lines, Rcv);
  WithType:= 0;
  ByWith  := False;
  Matches := TList<TSymbol>.Create;
  try
    { 1.8.0 (D14): the with scope first, and its answer is final. A target that
      declares a ROUTINE of the name supplies the candidate set; one that
      declares a value shadows; an undecided target declines. This replaced the
      1.7.0 rule "any `with` earlier in the routine declines". }
    if (AReason = '') and (Rcv = '') then
      case WithScopeAt(ARef, ARef.StartLine, ARef.StartCol, ARef.NameText, WithType, WithKind) of
        wvUndecided: AReason:= 'with-scope';
        wvMember:
          begin
            ByWith:= True;
            if WithKind = wmRoutine then AddMethodsOnTypeChain(WithType, ARef.NameText, Matches)
            else AReason:= 'shadowed';
            { a helper-only method is a routine AddMethodsOnTypeChain cannot list }
            if (AReason = '') and (Matches.Count = 0) then AReason:= 'with-scope';
          end;
      end;
    if (AReason = '') and not ByWith then AReason:= FindParenlessCandidates(ARef, Rcv, Matches);
    { 2.2 X6 (d): own-unit `overload` procedures beside a used unit's zero-argument overload (EBaseClasses.ELog). }
    if (AReason = '') and not ByWith and (Matches.Count > 0) and ParenlessIsReceiver(ARef, Lines) then
      AddCrossUnitParenlessOverloads(ARef, Matches);
    { 2.2 X1: a name followed by `.` is a member-access RECEIVER -- a value, never a procedure value -- so only an
      overload a parenless read may call can be meant (`ELog.Category(..)`: 1 function + 23 procedures). }
    if (AReason = '') and (Matches.Count > 1) and ParenlessIsReceiver(ARef, Lines) then
    begin
      var Callable: TList<TSymbol>:= TList<TSymbol>.Create;
      try
        for S in Matches do
          if IsParenlessCallable(S) then Callable.Add(S);
        if Callable.Count > 0 then
        begin
          Matches.Clear;
          Matches.AddRange(Callable);
        end;
      finally
        Callable.Free;
      end;
    end;
    { EVERY member of the answering set must be callable bare. One that needs
      an argument means the name may stand for a procedure value here. }
    if AReason = '' then
      for S in Matches do
        if not IsParenlessCallable(S) then AReason:= 'not-callable';
    { 1.42 GAP-CALLERS: a routine named bare where it CANNOT be a call is a
      procedure VALUE -- `FOnTouch := Touch`. Bound for identity only
      (refs.symbol_id, reported 'proc-value', no call edge) when the nearest
      scope answers with exactly ONE routine and either that routine is a
      PROCEDURE (it has no value to be read, so a bare read can only be its
      address) or the site is a procedure-value site (ParenlessIsProcValue).
      An overload set, or a function needing arguments at a value site, stays
      'not-callable': which routine the source means is not decidable here. }
    if (AReason = 'not-callable') and (Matches.Count = 1) then
    begin
      Target:= PickFromMatches(Matches, 0, True, Conf);
      RetType:= SignatureReturnType(Matches[0].Signature);
      if (Target > 0) and (Conf = 'certain')
         and ((RetType = '') or ParenlessIsProcValue(ARef, Lines, Rcv, RetType)) then
      begin
        AReason              := 'proc-value';
        Result.TargetSymbolId:= Target;
        Result.Confidence    := Conf;
      end;
    end;
    if AReason = '' then
    begin
      Target := PickFromMatches(Matches, 0, True, Conf);
      RetType:= '';
      for S in Matches do
        if S.Id = Target then RetType:= SignatureReturnType(S.Signature);
      if ByWith and (Conf <> 'certain') then AReason:= 'with-scope'
      else if ParenlessIsProcValue(ARef, Lines, Rcv, RetType) then
      begin
        AReason:= 'proc-value';
        if Conf = 'certain' then
        begin
          Result.TargetSymbolId:= Target;
          Result.Confidence    := Conf;
        end;
      end
      else
      begin
        { ReceiverTypeSymbolId stays 0, as on the lexical and unit rungs of
          ResolveOne: a bare call has no receiver the source wrote -- except
          under a with, whose header DID write it. }
        Result.TargetSymbolId      := Target;
        Result.Confidence          := Conf;
        Result.ReceiverTypeSymbolId:= WithType;
      end;
    end;
  finally
    Matches.Free;
  end;
  TallyParenless(AReason);
  { 1.68 EXT168-GH24ADDR (GitHub #24): a CERTAIN procedure value is the routine's ADDRESS taken
    (`R.OnPage := HandlePage`, `R.Attach(HandlePage)`, `@Helper`). It is still tallied as
    'proc-value' above, and now earns a call_edges row of kind 'address': AReason '' is what makes
    the parenless stream write it (UpsertCallEdge, which also writes refs.symbol_id for a certain
    edge -- the identity the 1.42 bind wrote). }
  if (AReason = 'proc-value') and (Result.TargetSymbolId > 0) and SameText(Result.Confidence, 'certain') then
  begin
    AReason        := '';
    Result.EdgeKind:= CALL_EDGE_KIND_ADDRESS;
    Inc(FAddressEdges);
  end;
end;

{ D14 + D16a (2026-09-23, resolver 1.8.0-alpha): the bare member-read pass.
  A `read` ref that names a property or field had no binder at all unless a
  receiver qualified it (the main stream's member-access rung). Two shapes are
  bound here: a member of an enclosing `with` target -- the with body is where
  0 of 283 accesses bound on ORM3 CLIENT, and where R7's enum collision lives --
  and a PROPERTY of the enclosing class (`N := Total`, D16a). The contract is on
  the declaration. }
function TCallResolver.ResolveBareMemberRead(const ARef: TReference; out AReason: string): TCallEdge;
var
  Lines  : TStringList    ;
  Rcv    : string         ;
  WType  : Int64          ;
  WKind  : TWithMemberKind;
  ClassId: Int64          ;
  M      : TSymbol        ;
  V      : TSymbol        ;
  Acc    : TSymbol        ;
  Scratch: TList<TSymbol> ;
  ByWith : Boolean        ;
begin
  if MultiHostRef(ARef) then Exit(AcrossHostsEdge(ARef, ResolveBareMemberRead, AReason)); { v151 INC (OQ18) }
  Result      := Default(TCallEdge);
  Result.RefId:= ARef.Id;
  WType       := 0;
  ByWith      := False;
  M           := Default(TSymbol);
  AReason     := BareReadSite(ARef, Lines, Rcv);
  { 1. The with scope, nearer than every local. }
  if (AReason = '') and (Rcv = '') then
    case WithScopeAt(ARef, ARef.StartLine, ARef.StartCol, ARef.NameText, WType, WKind) of
      wvUndecided: AReason:= 'with-scope';
      wvMember:
        begin
          ByWith:= True;
          if WKind = wmValue then M:= LookupMemberOnType(WType, ARef.NameText)
          else AReason:= 'not-member';
          if (AReason = '') and (M.Id <= 0) then AReason:= 'with-scope';
        end;
    end;
  { 2. A local, parameter, const/var or nested routine of the name is nearer
    than the class. `Self.Name` names the member whatever is local. }
  if (AReason = '') and not ByWith and (Rcv = '') then
  begin
    Scratch:= TList<TSymbol>.Create;
    try
      if LexicalParenlessLookup(ARef.EnclosingSymbolId, ARef.NameText, Scratch, V)
         or (Scratch.Count > 0) then AReason:= 'shadowed';
    finally
      Scratch.Free;
    end;
  end;
  { 3. The enclosing class and its ancestors, NEAREST member first: a PROPERTY
    (D16a) or a FIELD (DEC-19) binds, bare or as `Self.X`; any other member
    of the name -- method, class const/var, nested type -- HIDES every
    farther one, so the read declines 'hidden' rather than binding a farther
    field. Step 2 never ran for `Self.X`: a local of the name cannot be what
    it names. }
  if (AReason = '') and not ByWith then
  begin
    EnclosingClassChainDeclares(ARef.EnclosingSymbolId, '', ClassId);
    M:= NearestClassMember(ClassId, ARef.NameText);
    { 3b. 1.69 COND-ORACLE-REST: the chain leaves the project at a LIBRARY ancestor whose own ancestor is a
      COND-SEL project copy (TMine -> library TODerived -> copied TOThing): the oracle's inherited member,
      when it is the copy's field or property, is this index's symbol. }
    if M.Id <= 0 then M:= CopyInheritedMember(ARef, ClassId);
    if M.Id <= 0 then AReason:= 'not-found'
    else if (M.Kind not in [skProperty, skField]) then AReason:= 'hidden'
    else WType:= ClassId;
  end;
  if AReason = '' then
  begin
    Result.TargetSymbolId      := M.Id;
    Result.Confidence          := 'certain';
    Result.MemberMode          := 'read';
    Result.ReceiverTypeSymbolId:= WType;
    if M.Kind = skProperty then
    begin
      Acc:= ResolveAccessor(M, 'read');
      if Acc.Id > 0 then
      begin
        Result.AccessorSymbolId:= Acc.Id;
        Result.AccessorKind    := (if Acc.Kind = skField then 'field' else 'method');
      end;
    end;
    if ByWith then Inc(FMemberReadStats.BoundWith) else Inc(FMemberReadStats.BoundOwn);
  end
  else if AReason = 'with-scope' then Inc(FMemberReadStats.WithScope)
  else if AReason = 'not-member' then Inc(FMemberReadStats.NotMember)
  else if AReason = 'shadowed' then Inc(FMemberReadStats.Shadowed)
  else if AReason = 'not-found' then Inc(FMemberReadStats.NotFound)
  else if AReason = 'hidden' then Inc(FMemberReadStats.Hidden)
  else if AReason = 'qualified' then Inc(FMemberReadStats.Qualified)
  else Inc(FMemberReadStats.Unreadable);
end;

{ X1: the ELEMENT type text of an array type text, or '' when ATypeText is not
  one this pass reads. `array[0..1] of T` / `packed array of T` / `array of T`
  / `TArray<T>` -> `T`. One subscript of a multi-dimensional `array[a, b] of T`
  leaves `array[b] of T`. `array of const` answers ''. }
function ArrayElementTypeText(const ATypeText: string): string;
const
  TARRAY_OPEN = 'TArray<';
  KW_PACKED   = 'packed ';
  KW_ARRAY    = 'array';
  KW_OF       = 'of ';
var
  T    : string ;
  Rest : string ; // the index types after the first one
  Depth: Integer;
  Comma: Integer;
  i    : Integer;
begin
  Result:= '';
  Rest  := '';
  T:= Trim(ATypeText);
  if T.StartsWith(TARRAY_OPEN, True) and T.EndsWith('>') then
    Exit(Trim(Copy(T, Length(TARRAY_OPEN) + 1, Length(T) - Length(TARRAY_OPEN) - 1)));
  if T.StartsWith(KW_PACKED, True) then T:= Trim(Copy(T, Length(KW_PACKED) + 1, MaxInt));
  if not T.StartsWith(KW_ARRAY, True) then Exit;
  T:= Trim(Copy(T, Length(KW_ARRAY) + 1, MaxInt));
  if T.StartsWith('[') then
  begin
    Depth:= 0;
    Comma:= 0;
    for i:= 1 to Length(T) do
    begin
      if T[i] = '[' then Inc(Depth)
      else if (T[i] = ',') and (Depth = 1) and (Comma = 0) then Comma:= i
      else if T[i] = ']' then
      begin
        Dec(Depth);
        if Depth = 0 then
        begin
          if Comma > 0 then Rest:= Trim(Copy(T, Comma + 1, i - Comma - 1));
          T:= Trim(Copy(T, i + 1, MaxInt));
          Break;
        end;
      end;
    end;
  end;
  if not T.StartsWith(KW_OF, True) then Exit;
  Result:= Trim(Copy(T, Length(KW_OF) + 1, MaxInt));
  if SameText(Result, 'const') then Result:= ''
  else if Rest <> '' then Result:= 'array[' + Rest + '] of ' + Result;
end;

function TCallResolver.DerefPointerAlias(ATypeId: Int64): Int64;
begin
  Result:= ATypeId;
  if ATypeId <= 0 then Exit;
  var S: TSymbol:= SymbolById(ATypeId);
  var Sig: string:= Trim(S.Signature);
  if (S.Kind <> skTypeAlias) or (not Sig.StartsWith('^')) then Exit;
  var Pointee: Int64:= ResolveTypeNameToSymbol(Copy(Sig, 2, MaxInt), S.FileId);
  if Pointee > 0 then Result:= Pointee;
end;

{ X1: split a receiver at its TOP-LEVEL dots only -- `A[I.J].K` is the two
  segments `A[I.J]` and `K`. False when the brackets do not balance. }
function SplitTopLevelDots(const AText: string; out ASegs: TArray<string>): Boolean;
var
  Parts: TList<string>;
  Depth: Integer;
  Start: Integer;
  i    : Integer;
begin
  Parts:= TList<string>.Create;
  try
    Depth:= 0;
    Start:= 1;
    for i:= 1 to Length(AText) do
    begin
      if AText[i] = '[' then Inc(Depth)
      else if AText[i] = ']' then Dec(Depth)
      else if (AText[i] = '.') and (Depth = 0) then
      begin
        Parts.Add(Trim(Copy(AText, Start, i - Start)));
        Start:= i + 1;
      end;
    end;
    Parts.Add(Trim(Copy(AText, Start, MaxInt)));
    ASegs := Parts.ToArray;
    Result:= Depth = 0;
  finally
    Parts.Free;
  end;
end;

{ X1: one receiver segment -> its leading identifier and its SELECTORS, one
  char per selector: '[' for a `[..]` group, '^' for a dereference (blanks
  between them are skipped). `A[0]^` -> 'A', '[^'. False when the segment does
  not start with an identifier or holds anything else -- a call, a cast, an
  operator. }
function SplitSelectorSegment(const ASeg: string; out AName, ASelectors: string): Boolean;
var
  P, Depth: Integer;
  Sels    : TStringBuilder;
begin
  AName     := '';
  ASelectors:= '';
  P:= 1;
  while (P <= Length(ASeg)) and IsIdentPart(ASeg[P]) do Inc(P);
  Result:= (P > 1) and IsIdentStart(ASeg[1]);
  if not Result then Exit;
  AName:= Copy(ASeg, 1, P - 1);
  Sels := TStringBuilder.Create;
  try
    while Result and (P <= Length(ASeg)) do
    begin
      if ASeg[P] = '[' then
      begin
        Sels.Append('[');
        Depth:= 0;
        repeat
          if ASeg[P] = '[' then Inc(Depth)
          else if ASeg[P] = ']' then Dec(Depth);
          Inc(P);
        until (Depth = 0) or (P > Length(ASeg));
      end
      else
      begin
        if ASeg[P] = '^' then Sels.Append('^')
        else Result:= ASeg[P] = ' ';
        Inc(P);
      end;
    end;
    ASelectors:= Sels.ToString;
  finally
    Sels.Free;
  end;
end;

{ 1.52 EXTR (1.51.1 EXT FOUND 5): may the head of a call-form receiver `Name(...)` that this index
  cannot resolve be recorded as a hard-cast TYPE in refs.receiver_type_text? Only when the name reads as
  a type: a built-in type (`Char(X)`, `Integer(P)`) or the T / I / E / P + capital convention
  (`TFDQuery(DS)`, `PByte(P)`). A routine of an unknown unit (`StyleServices(Self)`) or an intrinsic
  (`Copy(S, 1, 2)`) is omitted -- the safe direction: '' is "untyped", the name was a wrong type. }
function CastHeadReadsAsType(const AName: string): Boolean;
var
  Leaf: string;
begin
  Leaf:= Copy(AName, LastDelimiter('.', AName) + 1, MaxInt);
  if Length(Leaf) < 2 then Exit(False);
  if ParamFamily(LowerCase(Leaf)) <> pfOther then Exit(True);
  Result:= CharInSet(Leaf[1], ['T', 'I', 'E', 'P']) and CharInSet(Leaf[2], ['A'..'Z']);
end;

{ 1.65 EXT165-RES X5: SplitSelectorSegment with the ARITY of each subscript group -- one mark per selector:
  `[]` for a one-index group, one more `,` per further index (`Grid[0, 1][2]` -> 'Grid', ['[,]', '[]']), `^` for a
  dereference. Commas inside a nested ( ) / [ ] group or a '...' literal are not index separators. False when the
  segment does not start with an identifier or holds anything else (a call, a cast, an operator). }
function SelectorMarks(const ASeg: string; out AName: string; out AMarks: TArray<string>): Boolean;
var
  P, Depth, Commas: Integer;
  InLit           : Boolean;
begin
  AName := '';
  AMarks:= [];
  P:= 1;
  while (P <= Length(ASeg)) and IsIdentPart(ASeg[P]) do Inc(P);
  Result:= (P > 1) and IsIdentStart(ASeg[1]);
  if not Result then Exit;
  AName:= Copy(ASeg, 1, P - 1);
  while Result and (P <= Length(ASeg)) do
  begin
    if ASeg[P] = '[' then
    begin
      Depth := 0;
      Commas:= 0;
      InLit := False;
      repeat
        if ASeg[P] = '''' then InLit:= not InLit
        else if not InLit then
        begin
          if CharInSet(ASeg[P], ['[', '(']) then Inc(Depth)
          else if CharInSet(ASeg[P], [']', ')']) then Dec(Depth)
          else if (ASeg[P] = ',') and (Depth = 1) then Inc(Commas);
        end;
        Inc(P);
      until (Depth = 0) or (P > Length(ASeg));
      Result:= Depth = 0;
      AMarks:= AMarks + ['[' + StringOfChar(',', Commas) + ']'];
    end
    else
    begin
      if ASeg[P] = '^' then AMarks:= AMarks + ['^']
      else Result:= ASeg[P] = ' ';
      Inc(P);
    end;
  end;
end;

{ 1.65 EXT165-RES X5: a segment as the library oracle steps it -- AName, then the subscript marks of AMarks from
  index AFrom on (TLibraryOracle.StepPending reads the arity of each); '' when a mark from AFrom on is a dereference
  (`^`): the oracle steps subscripts only. }
function OraclePendingSegment(const AName: string; const AMarks: TArray<string>; AFrom: Integer): string;
begin
  Result:= AName;
  for var I: Integer:= AFrom to High(AMarks) do
    if AMarks[I] = '^' then Exit('')
    else Result:= Result + AMarks[I]; // dl:ok concat-in-loop@d313 -- 1.65 X5: one short mark per selector of ONE receiver segment (a handful at most)
end;

{ The parameter names of a generic_params text, in order (constraints after a ':' dropped). }
function GenericParamNames(const AParams: string): TArray<string>;
begin
  Result:= nil;
  var PText: string:= Trim(AParams);
  if PText.StartsWith('<') and PText.EndsWith('>') then PText:= Copy(PText, 2, Length(PText) - 2);
  for var Group: string in PText.Split([';'], TStringSplitOptions.ExcludeEmpty) do
  begin
    var Colon: Integer:= Group.IndexOf(':');
    var Names: string:= if Colon >= 0 then Group.Substring(0, Colon) else Group;
    for var N: string in Names.Split([',', ' '], TStringSplitOptions.ExcludeEmpty) do
      Result:= Result + [N];
  end;
end;

function SplitTypeArgList(const AText: string): TArray<string>; forward;
function IsPlainTypeRef(const AText: string): Boolean; forward;
function IsPostfixChain(const AExpr: string): Boolean; forward;
function TypeTextNamesParam(const AText: string; const AParams: TArray<string>): Boolean; forward;

function TCallResolver.TypeOfSelectorChain(const ACallRef: TReference; const AReceiverExpr: string;
  out AText: TRcvTypeText; AOwnerType: Int64): Int64;
const
  MAX_ALIAS_HOPS = 4; // `TMsgs = TArray<TMsg>` is one; a longer alias chain declines
var
  Segs    : TArray<string>;
  Name    : string ;
  Sels    : string ;
  Ok      : Boolean;
  SegIx   : Integer;
  TypeText: string ; // the current value's declared type TEXT, or '' when TypeId holds it
  TypeId  : Int64  ;
  PrevText: string ; // item 4: the type text before the step that failed
  TextFile : Int64 ; // the unit that wrote TypeText: its names are resolved there
  TextScope: Int64 ; // the scope that wrote it: its generic parameters are not types
  Indexed  : Boolean; // E-RENAME-RESIDUE: the segment named an indexed property, so its first '[' is the property's own
  CurSeg   : string ; // 1.65 X3: the segment Sels was read from (a call head without its paren group)
  ArrayStep: Boolean; // 1.71: the last '[' took a dimension of an array (not a default property)
  HeadTyped: Boolean; // 1.71: TypeText already holds the head's type (`(X as T)[0]`)

  function TypeMember(const AName: string): Boolean; forward;

  { The text names a generic parameter of the scope that wrote it or of the site. }
  function NamesGenericHere(const AText: string): Boolean;
  begin
    Result:= False;
    for var Part: string in AText.Split(['<', '>', ',', ' '], TStringSplitOptions.ExcludeEmpty) do
      Result:= Result or ScopeNamesGeneric(TextScope, LowerCase(Part)) or ScopeNamesGeneric(ACallRef.EnclosingSymbolId, LowerCase(Part));
  end;

  { E-RENAME-RESIDUE: `A[i]` on a class / record / interface. The nearest type of its chain that declares an
    `indexed default` property answers that property's type; one whose heritage is a library list or dictionary
    (`class(TObjectList<TItem>)`) answers its element. The text is read in the unit and scope that wrote it. }
  function DefaultElement(AOwner: Int64): Boolean;
  begin
    Result:= False;
    var Chain: TArray<Int64>:= [AOwner];
    for var A: TTypeAncestor in AncestorsOf(AOwner) do
      if A.Resolved and (A.SymbolId > 0) then Chain:= Chain + [A.SymbolId];
    for var Id: Int64 in Chain do
    begin
      var Kids: TList<TSymbol>:= ChildrenOf(Id);
      if Kids <> nil then
        for var P: TSymbol in Kids do
          if (P.Kind = skProperty) and SameText(P.Directives, PROPERTY_INDEXED_DIRECTIVE + ' ' + PROPERTY_DEFAULT_DIRECTIVE) then
          begin
            FIndexDefaultProp := P.Id;   // 1.52 RENFACT: the property this subscript reaches
            FIndexDefaultOwner:= AOwner;
            TypeText := Trim(P.Signature);
            TextFile := P.FileId;
            TextScope:= P.ParentId;
            if (TypeText <> '') and (Id <> AOwner) and NamesGenericHere(TypeText) then
            begin
              { 1.69 E-RENAME-RESIDUE X3: the property of a GENERIC ancestor (`class(TMyList<TItem>)`), typed by
                its parameter: the argument the descendant's heritage passes, read where it was written }
              var SubFile, SubScope: Int64;
              TypeText:= OwnTypeIndexedElement(SymbolById(AOwner), nil, SymbolById(AOwner).FileId, AOwner, SubFile, SubScope);
              TextFile := SubFile;
              TextScope:= SubScope;
            end;
            Exit((TypeText <> '') and not NamesGenericHere(TypeText));
          end;
      var Owner: TSymbol:= SymbolById(Id);
      var Heritage: string:= Trim(Owner.Heritage);
      var Depth: Integer:= 0;
      for var I: Integer:= 1 to Length(Heritage) do
        if Heritage[I] = '<' then Inc(Depth)
        else if Heritage[I] = '>' then Dec(Depth)
        else if (Heritage[I] = ',') and (Depth = 0) then
        begin
          Heritage:= Trim(Copy(Heritage, 1, I - 1));
          Break;
        end;
      var Element: string:= LibraryIndexedElementText(Heritage, Owner.FileId);
      if Element <> '' then
      begin
        TypeText := Element;
        TextFile := Owner.FileId;
        TextScope:= Owner.Id;
        Exit(not NamesGenericHere(TypeText));
      end;
    end;
  end;

  { Step the current type through one selector: '[' (element) or '^' (pointee).
    A type text this cannot read directly is resolved as a NAMED type and, when
    that is an alias, read again through its signature. }
  function ApplySelector(ASel: Char): Boolean;  // dl:ok too-many-exit-points@a352 -- REVIEWED 2026-12-20 v200 SELFLINT: (6): one Exit per selector kind that answers or declines
  begin
    Result   := False;
    ArrayStep:= False;
    for var Hop:= 0 to MAX_ALIAS_HOPS do
    begin
      if TypeText = '' then
      begin
        if TypeId <= 0 then Exit;
        if SymbolById(TypeId).Kind <> skTypeAlias then
        begin
          if ASel = '[' then
          begin
            Result:= DefaultElement(TypeId); // a class / record: its default property, or a list ancestor
            if Result then TypeId:= 0;
          end;
          Exit;
        end;
        var Alias: TSymbol:= SymbolById(TypeId);
        TypeText := Trim(Alias.Signature);
        TypeId   := 0;
        TextFile := Alias.FileId;
        TextScope:= Alias.Id;
      end;
      if (ASel = '[') and TypeText.StartsWith('^') then
      begin
        { 1.71: `P[i]` on a typed pointer: an element of the pointed-to array (implicit dereference), else the
          pointee itself (pointer math) }
        TypeText:= Trim(Copy(TypeText, 2, MaxInt));
        if NamesGenericHere(TypeText) then Exit;
        var Pointee: TSymbol:= SymbolById(ResolveTypeNameToSymbol(TypeText, TextFile));
        if (Pointee.Kind = skTypeAlias) and (ArrayElementTypeText(Pointee.Signature) <> '') then Continue;
        Exit(True);
      end;
      ArrayStep:= (ASel = '[') and (ArrayElementTypeText(TypeText) <> '');
      var Next: string:= if ASel = '^' then (if TypeText.StartsWith('^') then Trim(Copy(TypeText, 2, MaxInt)) else '')
                         else ArrayElementTypeText(TypeText);
      if (Next = '') and (ASel = '[') then Next:= LibraryIndexedElementText(TypeText, TextFile);
      if (Next = '') and (ASel = '[') and TypeText.Contains('<') then
      begin
        { X5 (1.63): `L[i]` with L: TGList<TFoo>, an OWN generic class whose default property is typed by its
          parameter T -- the argument TFoo, read where the argument was written }
        var ElemFile, ElemScope: Int64;
        Next:= OwnIndexedElementText(TypeText, TextFile, TextScope, ElemFile, ElemScope);
        if Next <> '' then
        begin
          TextFile := ElemFile;
          TextScope:= ElemScope;
        end;
      end;
      if (Next <> '') and (ASel = '[') and NamesGenericHere(Next) then Exit;
      if Next <> '' then
      begin
        TypeText:= Next;
        Exit(True);
      end;
      TypeId  := ResolveTypeNameToSymbol(TypeText, TextFile);
      TypeText:= '';
    end;
  end;

  { The current value's type as a symbol id, implicitly dereferenced. }
  function CurrentTypeId: Int64;
  begin
    Result:= TypeId;
    if TypeText <> '' then
      Result:= if TypeText.StartsWith('^') or (ArrayElementTypeText(TypeText) <> '') then 0 // no members
               else ResolveTypeNameToSymbol(TypeText, TextFile);
    if (Result = 0) and (TypeText <> '') then Result:= OwnImplTypeAt(TypeText, TextFile, SymbolById(TextScope).StartLine);
    Result:= DerefPointerAlias(Result);
  end;

  { 1.71: the declared result type of function AName as the value a subscript reads. A generic or array result
    (`TArray<TRec>`) keeps its written text; any other is TypeOfFunctionResult's. }
  procedure TypeFunctionHead(const AName: string);
  var
    RawFile, RawScope: Int64;
    FnText           : string;
  begin
    var Raw: string:= InitBareResultText(ACallRef, AName, RawFile, RawScope);
    if Raw.Contains('<') or (ArrayElementTypeText(Raw) <> '') then
    begin
      TypeText := Raw;
      TextFile := RawFile;
      TextScope:= RawScope;
      Exit;
    end;
    TypeId:= TypeOfFunctionResult(ACallRef, AName, FnText);
    if TypeId = 0 then TypeText:= FnText;
  end;

  { 1.71: the typed const AName of an enclosing routine, nearest first; Id 0 when none declares it. }
  function LocalConst(const AName: string): TSymbol;
  begin
    Result:= Default(TSymbol);
    var Scope: TSymbol:= SymbolById(ACallRef.EnclosingSymbolId);
    while (Result.Id <= 0) and (Scope.Id > 0) and (Scope.Kind in METHOD_KINDS) do
    begin
      var Kids: TList<TSymbol>:= ChildrenOf(Scope.Id);
      if Kids <> nil then
        for var S: TSymbol in Kids do
          if (S.Kind = skConstDecl) and SameText(S.Name, AName)
             and LocalScopeCovers(S, ACallRef.FileId, ACallRef.StartLine, ACallRef.StartCol) then Result:= S;
      Scope:= SymbolById(Scope.ParentId);
    end;
  end;

  { Type the HEAD identifier as a value, in the order TypeReceiverCore uses. }
  function TypeHead(const AName: string): Boolean;  // dl:ok cyclomatic-complexity@2c84 -- REVIEWED 2026-12-21 v220 X5: (40) + the inherited-library-member fallback for a bare name; REVIEWED 2026-12-20 v200 SELFLINT: (31): one branch per head kind, in the order TypeReceiverCore uses; that order is the contract
  var
    Declared, AnonDeclined: Boolean;
    WithType              : Int64;
    WithKind              : TWithMemberKind;
  begin
    TypeText:= '';
    TypeId  := 0;
    if SameText(AName, 'Self') then
    begin
      EnclosingClassChainDeclares(ACallRef.EnclosingSymbolId, '', TypeId);
      Exit(TypeId > 0);
    end;
    { 1.71: a member a `with` target supplies is nearer than any local. An UNDECIDED with scope keeps the
      ordinary lookup, as before. }
    if (WithScopeAt(ACallRef, ACallRef.StartLine, ACallRef.StartCol, AName, WithType, WithKind) = wvMember)
       and (WithType > 0) and (WithKind in [wmValue, wmRoutine]) then
    begin
      TypeId:= WithType;
      Exit(TypeMember(AName));
    end;
    var Encl: TSymbol:= SymbolById(ACallRef.EnclosingSymbolId);
    var Decl: TSymbol:= LocalInScopeAt(ACallRef, AName, Declared);
    var Fixed: TSymbol:= if Decl.Id <= 0 then LocalConst(AName) else Default(TSymbol);
    if Fixed.Id > 0 then
    begin
      TypeText := ConstTypeText(Fixed.Signature);
      TextFile := Fixed.FileId;
      TextScope:= Fixed.ParentId;
      Exit(TypeText <> '');
    end;
    if (Decl.Id <= 0) and (not Declared) and (Encl.ParentId > 0) and not SameText(AName, 'Result') then
      Decl:= FindChildOfKind(Encl.ParentId, AName, [skField, skProperty, skVarDecl]); // 149-RB1: + class-level var (D12)
    if Decl.Id > 0 then
    begin
      TypeText := Trim(LocalTypeText(Decl));
      TextFile := Decl.FileId;
      TextScope:= Decl.ParentId;
      Indexed  := (Decl.Kind = skProperty) and StartsText(PROPERTY_INDEXED_DIRECTIVE, Decl.Directives);
    end
    else if Declared then
      Exit(False) // a local of that name exists but none covers the site
    else if SameText(AName, 'Result') and (Encl.Kind in [skFunction, skMethod]) then
    begin
      TypeText:= ResultTypeAt(ACallRef, AnonDeclined);
      if AnonDeclined then TypeText:= '';
    end
    else
    begin
      var OrdText: string;
      TypeId:= TypeOfOrdinaryName(ACallRef, AName, OrdText);
      { Item 4 (f): a unit-level (or inherited) value of an ARRAY type answers
        no id -- its text is `array [0 .. 64] of TfrmGageport2` -- so read the
        TEXT and let the selector take the element type. Only when the id path
        had nothing, so no edge that bound before can move. }
      if (TypeId = 0) and (ArrayElementTypeText(OrdText) <> '') then TypeText:= OrdText
      else if (TypeId = 0) and OrdText.Contains('<') then
      begin
        { A unit-level `TList<TTok>`: the element is read in the unit that declared the value. }
        var Value: TSymbol;
        if ValueDeclaredText(ACallRef, AName, True, Value) <> '' then
        begin
          TypeText := OrdText;
          TextFile := Value.FileId;
          TextScope:= Value.ParentId;
        end;
      end
      else if (TypeId = 0) and (OrdText = '') then TypeFunctionHead(AName) // 1.71: `MakeArr[0]`, no parens
      else if OrdText.Contains('<') then
      begin
        { 1.71: a unit-level value of a PROJECT generic keeps its arguments, read in the unit that wrote them }
        var Value: TSymbol;
        var ValueText: string:= ValueDeclaredText(ACallRef, AName, True, Value);
        if (ValueText = '') and (Value.Kind = skConstDecl) then ValueText:= ConstTypeText(Value.Signature);
        if (Value.Id > 0) and (ValueText = OrdText) and (ResolveTypeNameToSymbol(OrdText, Value.FileId) = TypeId) then
        begin
          TypeText := OrdText;
          TypeId   := 0;
          TextFile := Value.FileId;
          TextScope:= Value.ParentId;
        end;
      end;
    end;
    { 2.2 X5: nothing in scope types a bare name inside a method: a member the class inherits from a LIBRARY
      generic ancestor (`Items[I]` in a method of `class(TObjectList<TOrder>)`), as `Self.Items` would read }
    if (TypeText = '') and (TypeId = 0) and (Decl.Id <= 0) and (Length(FExtraStores) > 0) and not SameText(AName, 'Result') then
    begin
      var SelfType: Int64:= 0;
      EnclosingClassChainDeclares(ACallRef.EnclosingSymbolId, '', SelfType);
      if SelfType > 0 then
      begin
        TypeId:= SelfType;
        if not (TypeMember(AName) and (TypeId = 0) and (TypeText <> '')) then
        begin
          TypeId  := 0;
          TypeText:= '';
        end;
      end;
    end;
    Result:= (TypeText <> '') or (TypeId > 0);
  end;

  { 1.71: `Unit.GArr[0]` / `My.Unit.GArr[0]` -- no value is named like the first segment: the shortest prefix that is
    a unit whose next segment is a unit-level value. Moves SegIx onto that segment and sets Name / Sels / CurSeg. }
  function TypeUnitQualifiedHead: Boolean;
  begin
    Result:= False;
    var Prefix: string:= '';
    for var K: Integer:= 0 to High(Segs) - 1 do
    begin
      if not IsIdentChain([Segs[K]]) then Exit;
      Prefix:= if K = 0 then Segs[K] else Prefix + '.' + Segs[K];
      if not SplitSelectorSegment(Segs[K + 1], Name, Sels) then Exit;
      var Probe: TReference:= ACallRef;
      Probe.NameText:= Name;
      var Value: TSymbol:= SymbolById(LookupUnitQualifiedValue(Probe, Prefix, 0));
      if Value.Id <= 0 then Continue;
      TypeText := if Value.Kind = skConstDecl then ConstTypeText(Value.Signature) else Trim(Value.Signature);
      TypeId   := 0;
      TextFile := Value.FileId;
      TextScope:= Value.ParentId;
      SegIx    := K + 1;
      CurSeg   := Segs[SegIx];
      Exit(TypeText <> '');
    end;
  end;

  { 1.71: member text AText of the generic instance AOwnerText (`TGen<TRec>`) whose type AOwner declares the
    member: a text that IS a parameter, or an array of one, with the argument in its place; '' otherwise. }
  function InstanceMemberText(const AOwnerText: string; AOwner: Int64; const AText: string): string;
  begin
    Result:= '';
    var Open: Integer:= Pos('<', AOwnerText);
    if (Open <= 1) or AOwnerText.StartsWith('^') or not AOwnerText.EndsWith('>') then Exit;
    var Params: TArray<string>:= GenericParamNames(SymbolById(AOwner).GenericParams);
    var Args  : TArray<string>:= SplitTypeArgList(Copy(AOwnerText, Open + 1, Length(AOwnerText) - Open - 1));
    if Length(Params) <> Length(Args) then Exit;
    var Element: string:= ArrayElementTypeText(AText);
    for var I: Integer:= 0 to High(Params) do
      if SameText(AText, Params[I]) then Exit(Args[I])
      else if SameText(Element, Params[I]) then Exit('array of ' + Args[I]);
  end;

  { Type member AName of the current type: a field / property, or (149-RB1, 146 b8) a parameterless function
    called without parens, typed by its return type -- the step kind 10 takes (ChainSegmentValue). }
  function TypeMember(const AName: string): Boolean;
  begin
    var Owner: Int64:= CurrentTypeId;
    { 2.2 X5: an alias of a generic instance (`TPlainList = TList<TOrder>`) is read through its signature, so the
      member below is the instance's -- typed by the argument, read where the alias wrote it }
    for var Hop: Integer:= 1 to MAX_ALIAS_HOPS do
    begin
      var Alias: TSymbol:= SymbolById(Owner);
      if (Owner <= 0) or (Alias.Kind <> skTypeAlias) or not Trim(Alias.Signature).Contains('<') then Break;
      TypeText := Trim(Alias.Signature);
      TypeId   := 0;
      TextFile := Alias.FileId;
      TextScope:= Alias.Id;
      Owner    := CurrentTypeId;
    end;
    { 1.69 E-RENAME-RESIDUE X1 / X2 / X6: a member of a LIBRARY generic instance (`L.Items[0]`, `L.First` on
      TList<TItem>) typed by the declaring type's parameter: the site's argument, still read where TypeText was
      written. A concrete member type stays the oracle's (StopAt), as before. }
    if (Owner = 0) and (TypeText <> '') and TypeText.Contains('<') and (Length(FExtraStores) > 0)
       and not ProjectDeclaresTypeName(LowerCase(Trim(Copy(TypeText, 1, Pos('<', TypeText) - 1)))) then
    begin
      var GenIndexed: Boolean;
      var Sub: string:= FOracle.GenericMemberText(TypeText, AName, FileUsesUnits(TextFile), False, nil, nil, GenIndexed);
      if (Sub <> '') and not NamesGenericHere(Sub) then
      begin
        TypeText:= Sub;
        Indexed := GenIndexed;
        Exit(True);
      end;
    end;
    var SegFile: Int64:= 0;
    var Member: TSymbol:= if Owner > 0 then ChainSegmentValue(Owner, AName, SegFile) else Default(TSymbol);
    if (Owner > 0) and (Member.Id <= 0) and (Length(FExtraStores) > 0) then
    begin
      { 1.69 E-RENAME-RESIDUE round 2 (C1-C3): a project class deriving from a LIBRARY generic with concrete
        arguments (`TFooList = class(TList<TItem>)`) -- the member the library ancestor declares, its parameter
        replaced by the argument the heritage wrote (read where it was written) }
      var AncFile, AncScope: Int64;
      var Inst: string:= LibraryAncestorInstance(Owner, AncFile, AncScope);
      var GenIndexed: Boolean;
      var Sub: string:= if Inst = '' then ''
                        else FOracle.GenericMemberText(Inst, AName, FileUsesUnits(AncFile), False, nil, nil, GenIndexed);
      if Sub <> '' then
      begin
        TypeText := Sub;
        TypeId   := 0;
        TextFile := AncFile;
        TextScope:= AncScope;
        Indexed  := GenIndexed;
        Exit(not NamesGenericHere(Sub));
      end;
    end;
    Indexed:= (Member.Kind = skProperty) and StartsText(PROPERTY_INDEXED_DIRECTIVE, Member.Directives);
    { 1.71: `G.Data[0]` on G: TGen<TRec>, Data: TArray<T> -- the argument, read where TypeText was written }
    var Inst: string:= if (Member.Id > 0) and (Member.ParentId = Owner)
                       then InstanceMemberText(TypeText, Owner, Trim(Member.Signature)) else '';
    if Inst <> '' then
    begin
      TypeText:= Inst;
      TypeId  := 0;
      Exit(not NamesGenericHere(Inst));
    end;
    TypeText := Trim(Member.Signature);
    TypeId   := 0;
    TextFile := Member.FileId;
    TextScope:= Member.ParentId;
    Result   := (Member.Id > 0) and (TypeText <> '');
  end;

  { 149-RB1 (146 b3 p3): a CALL head `F()[0]` / `F(A)[0]^` -- one identifier, ONE paren group, then selectors
    only -- typed by F's declared return type (TypeOfFunctionResult, the rung kind 11 uses). Sets Name / Sels. }
  function TypeCallHead(const ASeg: string): Boolean;
  begin
    Result:= False;
    var POpen: Integer:= Pos('(', ASeg);
    if POpen <= 1 then Exit;
    { 1.65 SUBFIX-165: the '(' must open the HEAD's own group, not one inside a subscript (`A[(3 - 1)]`,
      `IDs[High(IDs)]`): read as a head, the X2/X3 cast fallback below typed the array as a type named after it. }
    if Pos('[', Copy(ASeg, 1, POpen - 1)) > 0 then Exit;
    var Depth : Integer:= 0;
    var PClose: Integer:= 0;
    for var I: Integer:= POpen to Length(ASeg) do
    begin
      if ASeg[I] = '(' then Inc(Depth)
      else if ASeg[I] = ')' then Dec(Depth);
      if (Depth = 0) and (PClose = 0) then PClose:= I;
    end;
    var Stripped: string:= Trim(Copy(ASeg, 1, POpen - 1)) + Copy(ASeg, PClose + 1, MaxInt);
    if (PClose = 0) or not SplitSelectorSegment(Stripped, Name, Sels) or ((Sels = '') and (High(Segs) = 0)) then Exit;
    TypeText:= '';
    TypeId  := 0;
    TypeFunctionHead(Name);
    { 150-RS1 (1): no function of the name -> a HARD CAST `PRec(P)^.K`: the value has the named type. }
    if (TypeId = 0) and (TypeText = '') then TypeId:= ResolveTypeNameToSymbol(Name, ACallRef.FileId);
    { 1.65 EXT165-RES X2/X3: nor a project type -- a LIBRARY function's declared result, else the library type the
      cast names (`TRxList(O)[0]`, `PRxRec(P)^`), by name for the oracle, exactly as kind 6 keeps `TFDQuery(DS).Open`;
      the selector after it stops the chain there (StopAtSelector). }
    if (TypeId = 0) and (TypeText = '') then TypeText:= LibraryFunctionResultText(ACallRef, Name);
    if (TypeId = 0) and (TypeText = '') and CastHeadReadsAsType(Name) then TypeText:= Name;
    Result:= (TypeId > 0) or (TypeText <> '');
    if Result then CurSeg:= Stripped;
  end;

  { 1.63 FOLD-RES F5: a segment as the oracle steps it -- the name, then one mark per subscript group (1.65 X5:
    `[]`, `[,]` -- the group's arity, OraclePendingSegment); '' when it is not a name with selectors or has a
    selector the oracle cannot step (`^`). }
  function PendingSegment(const ASeg: string): string;
  var
    SegName : string;
    SegMarks: TArray<string>;
  begin
    Result:= if SelectorMarks(ASeg, SegName, SegMarks) then OraclePendingSegment(SegName, SegMarks, 0) else '';
  end;

  { Item 4: the text a chain stopped at, when every segment from the failing
    member on is a name the oracle can step: `T.Panels` yes; 1.63 F5: `T.Items[0]` too. }
  procedure StopAt(AFailIx: Integer);
  var
    Names: TArray<string>;
  begin
    Names:= [];
    for var K:= AFailIx to High(Segs) do
    begin
      if PendingSegment(Segs[K]) = '' then Exit;
      Names:= Names + [PendingSegment(Segs[K])];
    end;
    AText.Text   := NormalizeTypeLeaf(PrevText);
    AText.Pending:= if AText.Text = '' then '' else string.Join('.', Names);
  end;

  { 1.63 FOLD-RES F5: a `[` that failed on a LIBRARY type text (`AParams[0]`, `DS.Fields[0]`): the chain stops at
    that type; the oracle steps the element (the type's `indexed default` property) and the rest. ASelIx is the
    0-based index of the failed selector in Sels; ATypeText the type the selector was applied to. 1.65 X2: a `^`
    that failed on a library POINTER type name (`PRxRec(P)^`, `P^` with P: PRxRec) stops the same way, the
    dereference itself left to the oracle, which reads a pointer type as its pointee (PickTypeOrHelper). }
  procedure StopAtSelector(const ATypeText: string; ASelIx: Integer; ASel: Char);
  var
    Names   : TArray<string>;
    OwnName : string;
    OwnMarks: TArray<string>;
  begin
    if (ATypeText = '') or (ResolveTypeNameToSymbol(ATypeText, TextFile) > 0) or NamesGenericHere(ATypeText)
       or (ArrayElementTypeText(ATypeText) <> '') or ATypeText.StartsWith('^') then Exit;
    if not SelectorMarks(CurSeg, OwnName, OwnMarks) or (Length(OwnMarks) <> Length(Sels)) then Exit;
    var From: Integer:= if ASel = '^' then ASelIx + 1 else ASelIx;
    var Own : string:= OraclePendingSegment('', OwnMarks, From);
    if (Own = '') and (From <= High(OwnMarks)) then Exit; { a later `^` the oracle cannot step }
    Names:= [];
    if Own <> '' then Names:= [Own];
    for var K:= SegIx + 1 to High(Segs) do
    begin
      if PendingSegment(Segs[K]) = '' then Exit;
      Names:= Names + [PendingSegment(Segs[K])];
    end;
    AText.Text   := NormalizeTypeLeaf(ATypeText);
    AText.Pending:= if AText.Text = '' then '' else string.Join('.', Names);
  end;

  { 1.71: a parenthesised head followed by selectors only. `(X as T)[0]` types the head as T (Segs / TypeText /
    HeadTyped); `(B.Arr)[0]` and `(P^)` answer the chain without the parentheses; '' for anything else. }
  function UnwrapParenHead: string;
  const
    KW_AS      = ' as ';
    HEAD_STUB  = 'Head'; // stands for the typed head: only the selectors after it are read
  begin
    Result:= '';
    var Close: Integer:= 1;
    while (Close <= Length(AReceiverExpr)) and not IsOneParenGroup(Copy(AReceiverExpr, 1, Close)) do Inc(Close);
    var Inner: string:= Trim(Copy(AReceiverExpr, 2, Close - 2));
    var Rest : string:= Copy(AReceiverExpr, Close + 1, MaxInt);
    var Probe: string;
    var Marks: TArray<string>;
    if not SelectorMarks(HEAD_STUB + Rest, Probe, Marks) or (Probe <> HEAD_STUB) then Exit;
    var CastType: string;
    if TryParseCastTarget(Copy(AReceiverExpr, 1, Close), CastType) then
    begin
      CastType:= Trim(Inner.Substring(Inner.ToLower.LastIndexOf(KW_AS) + Length(KW_AS)));
      if not IsPlainTypeRef(CastType) then Exit;
      TypeText := CastType;
      Segs     := [HEAD_STUB + Rest];
      HeadTyped:= True;
      Exit;
    end;
    if IsPostfixChain(Inner) or (IsOneParenGroup(Inner) and (Rest <> '')) then Result:= Inner + Rest;
  end;

  { The first segment: a call or cast head, a name in scope, or (1.71) a unit name before a unit-level value. }
  function TypeFirstSegment: Boolean;
  begin
    Result:= TypeCallHead(Segs[0]);
    if not Result then Result:= SplitSelectorSegment(Segs[0], Name, Sels) and TypeHead(Name);
    if not Result then Result:= TypeUnitQualifiedHead;
  end;

  { 1.71: how many indexes the selector ASelIx of CurSeg holds: 2 for `[i, j]`. }
  function SelectorArity(ASelIx: Integer): Integer;
  begin
    var OwnName : string;
    var OwnMarks: TArray<string>;
    Result:= 1;
    if SelectorMarks(CurSeg, OwnName, OwnMarks) and (Length(OwnMarks) = Length(Sels)) then
      Result:= 1 + OwnMarks[ASelIx].CountChar(',');
  end;

begin
  var PfMark: Int64:= ProfBegin(cpsTypeOfSelectorChain); { 151 PF: DRAGLINT_PROFILE_CALLS }
  try
  AText    := Default(TRcvTypeText);
  TypeText := '';
  TypeId   := AOwnerType;
  TextFile := ACallRef.FileId;
  TextScope:= ACallRef.EnclosingSymbolId;
  ArrayStep:= False;
  HeadTyped:= False;
  Ok       := SplitTopLevelDots(AReceiverExpr, Segs);
  if AReceiverExpr.StartsWith('(') then
  begin
    var Unwrapped: string:= UnwrapParenHead;
    if Unwrapped <> '' then Exit(TypeReceiverCore(ACallRef, Unwrapped, AText));
    Ok:= HeadTyped;
  end;
  SegIx   := 0;
  while Ok and (SegIx <= High(Segs)) do
  begin
    PrevText:= if TypeText <> '' then TypeText else if TypeId > 0 then SymbolById(TypeId).Name else '';
    Indexed := False;
    FIndexDefaultProp:= 0;
    CurSeg  := Segs[SegIx];
    var IsHead: Boolean:= (SegIx = 0) and (AOwnerType <= 0);
    Ok:= if HeadTyped then SplitSelectorSegment(Segs[SegIx], Name, Sels)
         else if IsHead then TypeFirstSegment
         else SplitSelectorSegment(Segs[SegIx], Name, Sels) and TypeMember(Name);
    if (not Ok) and (not IsHead) and (PrevText <> '') then StopAt(SegIx);
    for var SelIx: Integer:= 0 to Length(Sels) - 1 do
    begin
      var Sel: Char:= Sels.Chars[SelIx];
      FIndexDefaultProp:= 0; // 1.52 RENFACT: only the LAST selector's default-property step counts
      if Ok and Indexed and (Sel = '[') then Indexed:= False // the property's own index: its type IS the element
      else if Ok then
      begin
        var Before: string:= TypeText; { 1.63 F5: a library text the selector may fail on }
        Ok:= ApplySelector(Sel);
        if (not Ok) and CharInSet(Sel, ['[', '^']) then StopAtSelector(Before, SelIx, Sel);
        { 1.71: `A[i, j]` is `A[i][j]` on an array: every further index must take an array dimension too }
        if Ok and ArrayStep then
          for var Dim: Integer:= 2 to SelectorArity(SelIx) do
            Ok:= Ok and ApplySelector(Sel) and ArrayStep;
      end;
    end;
    Inc(SegIx);
  end;
  Result:= if Ok then CurrentTypeId else 0;
  if Ok then
  begin
    AText.Text:= if TypeText <> '' then NormalizeTypeLeaf(TypeText)
                 else if TypeId > 0 then SymbolById(TypeId).Name else '';
    AText.RawText := TypeText;
    AText.RawFile := TextFile;
    AText.RawScope:= TextScope;
  end;
  finally
    ProfEnd(cpsTypeOfSelectorChain, PfMark);
  end;
end;

{ T-11: split a receiver at its TOP-LEVEL dots -- outside ( ) and [ ] groups
  and '...' literals, so `O.Mk('a.b').Leaf` is `O`, `Mk('a.b')`, `Leaf`.
  AHasParen: some segment holds a '(' outside any group (a call, a cast, a
  parenthesised head). False when the groups or literals do not balance. }
function SplitChainSegments(const AText: string; out ASegs: TArray<string>; out AHasParen: Boolean): Boolean;
var
  Parts: TList<string>;
  Depth: Integer;
  Start: Integer;
  InLit: Boolean;
  i    : Integer;
begin
  AHasParen:= False;
  Parts:= TList<string>.Create;
  try
    Depth:= 0;
    Start:= 1;
    InLit:= False;
    for i:= 1 to Length(AText) do
    begin
      if AText[i] = '''' then InLit:= not InLit
      else if InLit then Continue
      else if CharInSet(AText[i], ['(', '[']) then
      begin
        if (AText[i] = '(') and (Depth = 0) then AHasParen:= True;
        Inc(Depth);
      end
      else if CharInSet(AText[i], [')', ']']) then Dec(Depth)
      else if (AText[i] = '.') and (Depth = 0) then
      begin
        Parts.Add(Trim(Copy(AText, Start, i - Start)));
        Start:= i + 1;
      end;
    end;
    Parts.Add(Trim(Copy(AText, Start, MaxInt)));
    ASegs := Parts.ToArray;
    Result:= (Depth = 0) and not InLit;
  finally
    Parts.Free;
  end;
end;

{ T-11: True when AText is exactly ONE balanced `( .. )` group (literals
  skipped) -- the argument list of a call segment. }
function IsOneParenGroup(const AText: string): Boolean;
var
  Depth: Integer;
  InLit: Boolean;
  i    : Integer;
begin
  Result:= (AText <> '') and (AText[1] = '(');
  Depth := 0;
  InLit := False;
  i     := 1;
  while Result and (i <= Length(AText)) do
  begin
    if AText[i] = '''' then InLit:= not InLit
    else if not InLit then
    begin
      if AText[i] = '(' then Inc(Depth)
      else if AText[i] = ')' then
      begin
        Dec(Depth);
        if Depth = 0 then Exit(i = Length(AText));
      end;
    end;
    Inc(i);
  end;
  Result:= False;
end;

function TCallResolver.TypeOfCallChain(const ACallRef: TReference; const AReceiverExpr: string;
  out AHandled: Boolean; out AText: TRcvTypeText): Int64;
var
  Segs     : TArray<string>;
  HasParen : Boolean;
  HasEmpty : Boolean;
  OwnerType: Int64  ;
  OwnerText: TRcvTypeText;
  StepName : string ;
  Found    : Boolean;

  { The type the LAST segment ASeg yields as a member of AOwner. Item 4: AStepText
    is the member's declared type text / the method's return type text; AFound
    False when the owner's chain has no such member (an inherited library one). }
  function ChainStep(AOwner: Int64; const ASeg: string; out AStepText: string): Int64;
  var
    P   : Integer;
    Conf: string ;
  begin
    Result   := 0;
    AStepText:= '';
    Found    := False;
    P:= 1;
    while (P <= Length(ASeg)) and IsIdentPart(ASeg[P]) do Inc(P);
    if (P = 1) or not IsIdentStart(ASeg[1]) then Exit;
    var Name: string:= Copy(ASeg, 1, P - 1);
    var Args: string:= Trim(Copy(ASeg, P, MaxInt));
    if Args = '' then
    begin
      var Member: TSymbol:= LookupMemberOnType(AOwner, Name);
      if Member.Id > 0 then
      begin
        Found    := True;
        AStepText:= NormalizeTypeLeaf(Member.Signature);
        Exit(DerefPointerAlias(DeclaredTypeId(Member.Signature, Member, Member.FileId))); { 1.68 ANONREC }
      end;
    end
    else if not IsOneParenGroup(Args) then
    begin
      Found:= True; // `F(x)[1]`: a subscript on a call step is not modelled here
      Exit;
    end;
    { A method -- `Mk('a')`, or the parenless `Leaf` -- types to its declared
      return type. Exactly one candidate on the type's chain ('certain'): an
      overload set or an override pair may disagree on the return type. }
    var Target: Int64:= LookupMethodOnType(AOwner, Name, 0, False, Conf);
    Found:= Target > 0;
    { 1.67 COPYBIND-167: on a COND-SEL copy type (the library's, which the oracle stepped by name before 1.67)
      an overload set whose members all return ONE type still types the step: `Sb.Append(x).Append(y)`. }
    if (Target > 0) and (Conf <> 'certain') and FCopyFiles.ContainsKey(SymbolById(AOwner).FileId) then
    begin
      Target:= SharedResultOverload(AOwner, Name);
      if Target > 0 then Conf:= 'certain';
    end;
    if (Target <= 0) or (Conf <> 'certain') then Exit;
    var Method: TSymbol:= SymbolById(Target);
    var RetType: string:= SignatureReturnType(Method.Signature);
    AStepText:= NormalizeTypeLeaf(RetType);
    if RetType <> '' then
      Result:= DerefPointerAlias(ResolveTypeNameToSymbol(RetType, Method.FileId));
  end;

  { Item 4: the last segment's plain name -- `Mk` of `Mk('a')` -- or '' for a
    subscript / cast segment the oracle cannot step. }
  function SegName(const ASeg: string): string;
  var
    P: Integer;
  begin
    P:= 1;
    while (P <= Length(ASeg)) and IsIdentPart(ASeg[P]) do Inc(P);
    Result:= Copy(ASeg, 1, P - 1);
    if (Result = '') or not IsIdentStart(Result[1]) then Exit('');
    var Args: string:= Trim(Copy(ASeg, P, MaxInt));
    if (Args <> '') and not IsOneParenGroup(Args) then Result:= '';
  end;

  function Join(const A, B: string): string;
  begin
    Result:= if A = '' then B else A + '.' + B;
  end;

  { 1.65 EXT165-RES X3: the last segment as the oracle steps it after a LIBRARY owner -- SegName, or for a
    subscripted member (`TRxSrc(O).Lst[0]`) its name and subscript marks (OraclePendingSegment). }
  function PendName(const ASeg: string): string;
  var
    SubName : string;
    SubMarks: TArray<string>;
  begin
    Result:= SegName(ASeg);
    if (Result = '') and SelectorMarks(ASeg, SubName, SubMarks) then Result:= OraclePendingSegment(SubName, SubMarks, 0);
  end;

begin
  Result  := 0;
  AText   := Default(TRcvTypeText);
  AHandled:= SplitChainSegments(AReceiverExpr, Segs, HasParen) and HasParen and (Length(Segs) >= 2);
  { An empty segment is a line-scan fragment (`.Mk(1).L`): never typed, and
    above all never from the enclosing class, which is what '' would mean. }
  HasEmpty:= False;
  for var Seg: string in Segs do HasEmpty:= HasEmpty or (Seg = '');
  if (not AHandled) or HasEmpty then Exit;
  OwnerType:= TypeReceiver(ACallRef, string.Join('.', Segs, 0, High(Segs)), OwnerText); // shorter text -> the recursion ends
  StepName := SegName(Segs[High(Segs)]);
  var SubName : string;
  var SubMarks: TArray<string>;
  if (OwnerType > 0) and SelectorMarks(Segs[High(Segs)], SubName, SubMarks) and (SubMarks <> nil) then
    Result:= TypeOfSelectorChain(ACallRef, Segs[High(Segs)], AText, OwnerType) // 1.71: `MakeBox().Arr[0]`
  else if OwnerType > 0 then
  begin
    Result:= ChainStep(OwnerType, Segs[High(Segs)], AText.Text);
    { Not on the project chain: the owner's text with this segment pending,
      for the oracle to step through the owner's library ancestors. }
    if (not Found) and (StepName <> '') then
    begin
      AText.Text   := if OwnerText.Text <> '' then OwnerText.Text else SymbolById(OwnerType).Name;
      AText.Pending:= Join(OwnerText.Pending, StepName);
    end;
  end
  else if PendName(Segs[High(Segs)]) <> '' then
  begin
    if OwnerText.Text <> '' then
    begin
      AText.Text   := OwnerText.Text;
      AText.Pending:= Join(OwnerText.Pending, PendName(Segs[High(Segs)]));
    end
    else if (OwnerText.Head <> '') and (StepName <> '') then
      AText.Head:= Join(OwnerText.Head, StepName);
  end;
  if Result <= 0 then
  begin
    { 1.69 E-RENAME-RESIDUE round 2 (O1 / O3, M3 / M4, C3): a call on a typed owner whose result is a generic
      parameter -- the owner's argument, an explicit or inferred method argument, the overload the arguments
      pick. Taken only when it lands on a PROJECT type; otherwise the oracle's pending step stays. }
    var GenText: string;
    var GenType: Int64:= GenericCallStep(ACallRef, OwnerType, OwnerText, Segs[High(Segs)], GenText);
    if GenType > 0 then
    begin
      AText     := Default(TRcvTypeText);
      AText.Text:= NormalizeTypeLeaf(GenText);
      Result    := GenType;
    end;
  end;
end;

function TCallResolver.TypeReceiver(const ACallRef: TReference; const AReceiverExpr: string): Int64;
var
  Ignored: TRcvTypeText;
begin
  Result:= DerefPointerAlias(TypeReceiverCore(ACallRef, AReceiverExpr, Ignored));
end;

function TCallResolver.TypeReceiver(const ACallRef: TReference; const AReceiverExpr: string;
  out AText: TRcvTypeText): Int64;
begin
  Result:= DerefPointerAlias(TypeReceiverCore(ACallRef, AReceiverExpr, AText));
end;

{ 1.71: True when AExpr is one selector chain: an identifier, then only `.Name`, `(..)`, `[..]` and `^` steps. }
function IsPostfixChain(const AExpr: string): Boolean;
var
  Segs : TArray<string>;
  Paren: Boolean;
begin
  Result:= SplitChainSegments(AExpr, Segs, Paren);
  for var Seg: string in Segs do
  begin
    if not Result then Exit;
    var P: Integer:= 1;
    while (P <= Length(Seg)) and IsIdentPart(Seg[P]) do Inc(P);
    Result:= (P > 1) and IsIdentStart(Seg[1]);
    var Depth: Integer:= 0;
    var InLit: Boolean:= False;
    while Result and (P <= Length(Seg)) do
    begin
      if Seg[P] = '''' then
      begin
        InLit := not InLit;
        Result:= Depth > 0;
      end
      else if not InLit then
        if CharInSet(Seg[P], ['(', '[']) then Inc(Depth)
        else if CharInSet(Seg[P], [')', ']']) then Dec(Depth)
        else if Depth = 0 then Result:= Seg[P] = '^';
      Inc(P);
    end;
    Result:= Result and (Depth = 0) and not InLit;
  end;
end;

{ 1.52 EXTR (1512-RECV): True when AExpr is a GENERIC TYPE written as a receiver -- `TObjectList<TItem>`,
  `System.Generics.Collections.TDictionary<string, Integer>` -- with nothing after the closing `>`.
  ABase = the (dotted) name before `<`, AArgs = the whole `<...>` group. The angle brackets must
  balance and the base must be a plain identifier chain, so an expression is never taken for a type. }
function SplitGenericTypeReceiver(const AExpr: string; out ABase, AArgs: string): Boolean;
var
  Lt   : Integer;
  Depth: Integer;
begin
  Result:= False;
  ABase := '';
  AArgs := '';
  Lt:= Pos('<', AExpr);
  if (Lt <= 1) or not AExpr.EndsWith('>') then Exit;
  Depth:= 0;
  for var I:= Lt to Length(AExpr) do
  begin
    if AExpr[I] = '<' then Inc(Depth)
    else if AExpr[I] = '>' then
    begin
      Dec(Depth);
      if (Depth = 0) and (I < Length(AExpr)) then Exit; // `A<B>.C<D>` / `A<B>(x)`: not one type
    end
    else if CharInSet(AExpr[I], ['(', ')', '[', ']', '^', '''']) then Exit;
  end;
  if Depth <> 0 then Exit;
  var Base: string:= Trim(Copy(AExpr, 1, Lt - 1));
  if (Base = '') or not IsIdentChain(Base.Split(['.'])) then Exit;
  ABase := Base;
  AArgs := Copy(AExpr, Lt, MaxInt);
  Result:= True;
end;

// (re-reviewed 2026-11-09 lane 150-RS1: +the KeepArgs nested helper and the kind-10 head-declaration carry,
// bookkeeping only, no new rung; item 4, lane R4R: the out AText adds no rung and changes no answer -- each
// existing rung writes the type text it already read before resolving it, and the added branches are that
// bookkeeping in kinds 6 and 10; the rung order is still the contract. Earlier: 2026-10-26 whole-branch
// review extract-136: T-11 added kind 12, the call-chain rung, two more exits and complexity 32 over the 30
// bound; first reviewed 2026-10-25 at X1/X2): the exits are the receiver-kind LADDER -- each rung (Self,
// cast, selector chain, unit-qualified type, local/field/Result, function result, ordinary name, ...) answers
// and leaves; the body is the old TypeReceiver unchanged, renamed so TypeReceiver can apply the implicit
// dereference once. One exit would thread a found flag through a dozen rungs whose order IS the contract.
function TCallResolver.TypeReceiverCore(const ACallRef: TReference; const AReceiverExpr: string;  // dl:ok too-many-exit-points@8d70, cyclomatic-complexity@4cba, method-too-long@da50, cognitive-complexity@5c3a -- the receiver-kind LADDER: one exit per rung, the rung order IS the contract (review history in the comment above; REVIEWED 2026-11-18 INT13: +1.52 TAILS-ENG2 own-default-indexer rung and GA-1 if-expression counting, still one rung per receiver kind; REVIEWED 2026-12-13 L-OPAQUE-REST: kind 1 climbs a nested routine to the outer method's class, no new rung); REVIEWED 2026-12-15 v169 INT-ROLL5: the receiver-kind LADDER (one exit per rung); STORE-REQ R4 added the unit-qualified hook rung (Unit.Hook:= Handler), still one rung per receiver kind; REVIEWED 2026-12-20 v200 SELFLINT: 1.71 added the parenthesised-receiver rung, the generic-parameter selector step and the nearest-const pick (now 446 lines, 28 exits, CC 105, cognitive 176); still one exit per rung, the rung order is the contract
  out AText: TRcvTypeText): Int64;
var
  Encl    : TSymbol;
  ClassId : Int64  ;
  Member  : TSymbol;
  CastType: string ;
  RetType : string ;

  { 150-RS1 (2): AId when the project typed the declared text ADecl; otherwise 0, and the text's
    generic argument group (`<TBinder>`) rides to the library oracle in AText.Args. (5): the
    declaration ASym that wrote ADecl (a field / local; Id 0 = unknown) is where the library type
    name is looked up -- AText.DeclFile / DeclLine. }
  function KeepArgs(AId: Int64; const ADecl: string; const ASym: TSymbol): Int64;
  begin
    Result:= AId;
    if AId <> 0 then Exit;
    var Lt: Integer:= Pos('<', ADecl);
    var Gt: Integer:= ADecl.LastIndexOf('>') + 1;
    if (Lt > 1) and (Gt > Lt) and not Trim(ADecl).StartsWith('^') then
      AText.Args:= Copy(ADecl, Lt, Gt - Lt + 1);
    if ASym.Id > 0 then
    begin
      AText.DeclFile:= ASym.FileId;
      AText.DeclLine:= ASym.StartLine;
    end;
  end;

begin
  var PfMark: Int64:= ProfBegin(cpsTypeReceiverCore); { 151 PF: DRAGLINT_PROFILE_CALLS }
  try
  Result:= 0;
  AText := Default(TRcvTypeText); { item 4: '' for bare / Self / with-typed / untyped }
  if ACallRef.EnclosingSymbolId <= 0 then
  begin
    { No enclosing routine -> no project rung can type the receiver. A program's main
      block is such a place (`Application.Run` in the .dpr): offer the head to the library
      oracle exactly as the fall-through at the end does. BindExternally still declines a
      head that names a project type or unit-level value, so nothing local is overridden. }
    { 149-RB1 (146 b1 residual): a plain identifier the PROGRAM declares (`COne.Alpha` on a typed const or a
      var of the .dpr, or a project type) is typed through the unit-level rungs of TypeOfOrdinaryName first --
      there is no local or class to search. Anything it cannot type still goes to the oracle as a head. }
    if (AReceiverExpr <> '') and IsIdentChain([AReceiverExpr]) and not SameText(AReceiverExpr, 'inherited') then
    begin
      var MainText: string;
      Result:= TypeOfOrdinaryName(ACallRef, AReceiverExpr, MainText);
      if Result > 0 then
      begin
        AText.Text:= NormalizeTypeLeaf(MainText);
        Exit;
      end;
    end;
    if (AReceiverExpr <> '') and not SameText(AReceiverExpr, 'inherited') then AText.Head:= AReceiverExpr;
    Exit;
  end;
  Encl:= SymbolById(ACallRef.EnclosingSymbolId);

  // --- Kind 13 (E-PARSER-NOREFS): `inherited M`, whose parse fact is the receiver
  //     `inherited`. Ahead of every other rung, and the receiver being non-empty
  //     keeps it out of ResolveOne's lexical walk: a nested routine named M is
  //     nearer than the ancestor's M, and binding to it would be flatly wrong.
  //     Pinned by DLTester DLT.T2g1.NestedCallResolution + run_parser_norefs.ps1.
  if SameText(AReceiverExpr, 'inherited') or AReceiverExpr.StartsWith('inherited ', True) then
    Exit(TypeOfInheritedReceiver(ACallRef, AReceiverExpr, AText));

  // --- Kind 1: bare M / Self.M -> the enclosing routine's owning class.
  //
  // --- Kind 0 (1.8.0, D14): a receiver whose LEADING identifier a `with` target
  //     supplies -- `with AObj do Inner.Ping` -- is typed through that target,
  //     and an undecided with scope leaves it untyped. Ahead of every identifier
  //     rung because a with member is nearer than any local, field or type. It
  //     never handles '' or Self, so kind 1 keeps its answer.
  var WithHandled: Boolean;
  Result:= TypeReceiverThroughWith(ACallRef, AReceiverExpr, WithHandled);
  if WithHandled or (AReceiverExpr = '') or SameText(AReceiverExpr, 'Self') then
  begin
    if not WithHandled then
    begin
      Result:= Encl.ParentId;
      { 1.69 L-OPAQUE-REST (b): in a NESTED routine the parent is the enclosing routine, not a class; bare M and
        Self.M there mean the OUTERMOST method's class (Delphi: Self is the outer method's). A nested routine of a
        plain routine has no class on the chain and keeps the old answer. }
      if (Result > 0) and (SymbolById(Result).Kind in METHOD_KINDS) then
      begin
        EnclosingClassChainDeclares(ACallRef.EnclosingSymbolId, '', ClassId);
        if ClassId > 0 then Result:= ClassId;
      end;
    end;
    Exit;
  end;

  ClassId:= Encl.ParentId; // the enclosing routine's owning class (for kinds 2/3)

  // --- Kind 6: cast '(X as TBar).M' / 'TBar(X).M' -> the cast target type.
  //     Kind 11 (X2, resolver 1.14.0-alpha): 'F(...)' / 'F()' whose F is not a
  //     type is a CALL -- typed from F's declared return type.
  var ChainHandled: Boolean;
  if TryParseCastTarget(AReceiverExpr, CastType) then
  begin
    Result:= ResolveTypeNameToSymbol(CastType, ACallRef.FileId);
    if Result = 0 then Result:= OwnImplTypeAt(CastType, ACallRef.FileId, ACallRef.StartLine);
    AText.Text:= if Result > 0 then NormalizeTypeLeaf(CastType) else '';
    if (Result = 0) and AReceiverExpr.StartsWith(CastType + '(', True) and IsIdentChain([CastType]) then
    begin
      Result:= TypeOfFunctionResult(ACallRef, CastType, AText.Text);
      { 1.51.1 B06: no project function of the name -- a LIBRARY function's declared result
        (`HiLibReg().OpenKey`), by name for the oracle. }
      if (Result = 0) and (AText.Text = '') then AText.Text:= LibraryFunctionResultText(ACallRef, CastType);
    end;
    { T-11: `O.Mk('a')` also reads as a cast to `O.Mk`; when that names no type
      and no function, kind 12 below types it as a call on O. }
    if Result > 0 then Exit;
    var FnText: string:= AText.Text;
    Result:= TypeOfCallChain(ACallRef, AReceiverExpr, ChainHandled, AText);
    { Item 4: a cast to a type this index does not hold (`TFDQuery(DS).Open`,
      `(S as TStringList).Add`) still names that type; a function of the name
      wrote its return type above. }
    { 1.52 EXTR: `Name(...)` naming no type and no function this index or the library knows keeps
      its name only when it reads as a type (CastHeadReadsAsType); `(X as T)` always names T. }
    if not ChainHandled then
      AText.Text:= if FnText <> '' then FnText
        else if not AReceiverExpr.StartsWith(CastType + '(', True) or CastHeadReadsAsType(CastType) then
          NormalizeTypeLeaf(CastType)
        else '';
    Exit;
  end;

  // --- 1.71: a receiver wholly in parentheses, `(MakeA())` / `(B.Pt)` / `((B))`: a cast answered above, so a
  //     plain name / member / call chain inside reads exactly as it does without them. An operator, an
  //     address-of or a literal inside is not such a chain and stays untyped.
  if IsOneParenGroup(AReceiverExpr) then
  begin
    var Inner: string:= Trim(Copy(AReceiverExpr, 2, Length(AReceiverExpr) - 2));
    if IsPostfixChain(Inner) or IsOneParenGroup(Inner) then Result:= TypeReceiverCore(ACallRef, Inner, AText);
    Exit;
  end;

  // --- Kind 12 (T-11, resolver 1.15.0): a chain with a CALL or parenthesised
  //     segment -- `O.Mk('a').Mk('b').Leaf`, `(O as TInner).Leaf`,
  //     `SB.Append(x)`. The receiver text is a parse fact now, so a fluent
  //     chain continued over several lines arrives whole; no rung below typed a
  //     `Name(...)` segment in chain position. The prefix goes through this
  //     ladder again, the last segment is a member / method lookup on its type;
  //     any untyped step answers 0. Pinned by
  //     tests\callresolve\run_receiver_cst_capture.ps1.
  Result:= TypeOfCallChain(ACallRef, AReceiverExpr, ChainHandled, AText);
  if ChainHandled then Exit;

  // --- Kind 11 (X1, 2026-10-25): a receiver with SELECTORS -- an array element
  //     or a pointer dereference: `A[0].K`, `R.Arr[1].K`, `pM[X].Sev`, `P^.K`.
  //     Before this rung any '[' fell through to the "real expression" floor
  //     below and the member stayed unbound, and `P^` never got here at all
  //     (ExtractReceiverExpr stopped at '^'). A chain this cannot read answers
  //     0 -- the same floor as before. Pinned by
  //     tests\callresolve\DLTester DLT.CR.LocalReadChainBind.
  if (AReceiverExpr.Contains('[')) or (AReceiverExpr.Contains('^')) then
    Exit(TypeOfSelectorChain(ACallRef, AReceiverExpr, AText));

  // --- Kind 14 (1.52 EXTR, 1512-RECV): a GENERIC TYPE receiver -- `TObjectList<TItem>.Create(True)`,
  //     `TExtrBag<Integer>.Create`. Before this rung the '<' made the identifier test below give up,
  //     so the site was untyped and a library class constructor read as receiver-untyped. A project
  //     generic types to its symbol; any other name rides to the library oracle by name with its
  //     argument group, exactly as a local declared `L: TObjectList<TItem>` does (KeepArgs).
  //     `TArray<T>` stays out: it has no class symbol, and BindExternally binds its `Create` to the
  //     dynamic-array intrinsic from the untyped receiver. Pinned by run_v152_EXTR_resolve.ps1 g1/g2.
  var GenBase, GenArgs: string;
  if SplitGenericTypeReceiver(AReceiverExpr, GenBase, GenArgs) and GenBase.Contains('.') then
  begin
    { 1.69 E-RENAME-RESIDUE round 2 (M1 / M2): `Owner.Method<TFoo>` -- a generic METHOD with explicit
      arguments, when the prefix types as a value (a project type, or a library generic instance); a unit
      or type qualifier types as neither and falls through to the generic TYPE rung below. }
    var Dot: Integer:= GenBase.LastIndexOf('.');
    var PrefixText: TRcvTypeText;
    var PrefixType: Int64:= TypeReceiver(ACallRef, Copy(GenBase, 1, Dot), PrefixText);
    if (PrefixType > 0) or (PrefixText.Args <> '') then
    begin
      var StepText: string;
      var StepType: Int64:= GenericCallStep(ACallRef, PrefixType, PrefixText, Copy(GenBase, Dot + 2, MaxInt) + GenArgs, StepText);
      if StepType > 0 then
      begin
        AText.Text:= NormalizeTypeLeaf(StepText);
        Exit(StepType);
      end;
    end;
  end;
  if SplitGenericTypeReceiver(AReceiverExpr, GenBase, GenArgs)
     and not SameText(NormalizeTypeLeaf(GenBase), 'TArray') then
  begin
    Result:= ResolveTypeNameToSymbol(GenBase + GenArgs, ACallRef.FileId); { 1.67 COPYBIND-167: with its arguments, so the GENERIC type answers (CopyArityMismatch) }
    AText.Text:= NormalizeTypeLeaf(GenBase);
    if Result = 0 then AText.Args:= GenArgs;
    Exit;
  end;

  // --- Kind 7 (v20b): a UNIT-QUALIFIED TYPE receiver, 'Unit.TType.M' /
  //     'System.JSON.TJSONArray.Create'. Mandatory Delphi whenever two used units
  //     export the same type name -- exactly when a developer reaches for it --
  //     so it is idiomatic, not exotic.
  //
  //     Before this rung the loop below exited on the FIRST '.', so such a site
  //     never reached the type-name rung and formed no edge at all. It surfaced
  //     only through the unresolved-name bucket, i.e. a REAL caller presented as
  //     uncertain (' ?').
  //
  //     Handled by taking the LAST segment as the type name: the leading segments
  //     are a unit qualifier, and ResolveTypeNameToSymbol is already file-scoped
  //     and FP-conservative (one certain candidate or nothing), so a wrong unit
  //     cannot silently bind. Only fires when EVERY segment is a plain
  //     identifier -- a real expression ('Arr[i].Foo', a cast) still falls
  //     through to the guard below, which is where it belongs.
  if (AReceiverExpr.Contains('.')) and IsIdentChain(AReceiverExpr.Split(['.'])) then
  begin
    var Segs: TArray<string>:= AReceiverExpr.Split(['.']);
    // --- Kind 10 (2026-10-23): a CHAINED VALUE receiver, 'R.Inner' in
    //     `R.Inner.K := 1`. The head is typed by the single-identifier rungs
    //     (this function, one segment), then each following segment as a field /
    //     property of the previous segment's type (ancestors included). A segment
    //     that cannot be typed ends the walk with NO answer from this rung, and
    //     the unit-qualified rung below runs exactly as it did before -- so
    //     'Unit.TType' (an untypable head) is unchanged. Pinned by
    //     tests\callresolve\DLTester DLT.CR.ChainedReceiverBind.
    { Item 4: CurText follows the walk -- the head's text, then each stepped
      member's declared type; StopIx is the first segment NOT stepped. }
    var HeadText: TRcvTypeText;
    var ChainType: Int64:= TypeReceiver(ACallRef, Segs[0], HeadText);
    if (ChainType <= 0) and (HeadText.Args <> '') and (Length(FExtraStores) > 0) then
    begin
      { 1.69 E-RENAME-RESIDUE X6: a LIBRARY generic head (`L.First` on L: TList<TItem>) -- the selector walk steps a
        member typed by the generic's parameter to the site's argument (TypeMember); a chain it cannot finish on a
        project type falls through unchanged. }
      var GenText: TRcvTypeText;
      var GenType: Int64:= TypeOfSelectorChain(ACallRef, AReceiverExpr, GenText);
      if GenType > 0 then
      begin
        AText:= GenText;
        Exit(GenType);
      end;
    end;
    var CurText: string:= HeadText.Text;
    var StopIx: Integer:= 1;
    var SegIx: Integer:= 1;
    while (ChainType > 0) and (SegIx <= High(Segs)) do
    begin
      var SegFile: Int64:= ACallRef.FileId;
      var SegMember: TSymbol:= ChainSegmentValue(ChainType, Segs[SegIx], SegFile);
      if CurText = '' then CurText:= SymbolById(ChainType).Name;
      { 149-RB1 (146 b8): `TFoo.Create.Run` -- an argument-less CONSTRUCTOR hop makes an instance of the type
        it is called on (TSub.Create declared on TBase is still a TSub), so the chain type does not change. A
        CLASS whose indexed chain declares no `Create` at all inherits TObject.Create: the same instance. }
      if SegMember.Id <= 0 then
      begin
        var CtorConf: string;
        var CtorId: Int64:= LookupMethodOnType(ChainType, Segs[SegIx], 0, True, CtorConf);
        var CtorLo, CtorHi: Integer;
        if ((CtorId > 0) and (CtorConf = 'certain') and (SymbolById(CtorId).Kind = skConstructor)  // dl:ok boolean-expression-complexity@385a -- one binding gate (149 RB), each conjunct a named precondition of the same rung
            and SignatureArityRange(SymbolById(CtorId).Signature, CtorLo, CtorHi) and (CtorLo = 0))
           or ((CtorId <= 0) and SameText(Segs[SegIx], 'Create') and (SymbolById(ChainType).Kind = skClass)) then
        begin
          StopIx:= SegIx + 1;
          Inc(SegIx);
          Continue;
        end;
        { 1.69 E-RENAME-RESIDUE round 2 (C2 / C3): a member the project chain does not declare -- the selector
          walk steps one a LIBRARY generic ancestor declares, typed by the argument the heritage wrote }
        if Length(FExtraStores) > 0 then
        begin
          var GenText: TRcvTypeText;
          var GenType: Int64:= TypeOfSelectorChain(ACallRef, AReceiverExpr, GenText);
          if GenType > 0 then
          begin
            AText:= GenText;
            Exit(GenType);
          end;
        end;
      end;
      if SegMember.Id > 0 then
      begin
        CurText:= NormalizeTypeLeaf(SegMember.Signature);
        StopIx := SegIx + 1;
        { 1.71: `CG.Val.X` -- the member is typed by a parameter of its generic type: the selector walk carries the
          arguments the value was declared with }
        if TypeTextNamesParam(SegMember.Signature, GenericParamNames(SymbolById(SegMember.ParentId).GenericParams)) then
        begin
          var InstText: TRcvTypeText;
          var InstType: Int64:= TypeOfSelectorChain(ACallRef, AReceiverExpr, InstText);
          if InstType > 0 then
          begin
            AText:= InstText;
            Exit(InstType);
          end;
        end;
      end;
      ChainType:= if SegMember.Id > 0 then DerefPointerAlias(DeclaredTypeId(SegMember.Signature, SegMember, SegFile)) else 0; { 1.68 ANONREC }
      Inc(SegIx);
    end;
    if ChainType > 0 then
    begin
      AText.Text:= if CurText <> '' then CurText else SymbolById(ChainType).Name;
      Exit(ChainType);
    end;
    { 149 RB2 item 1 (146 b8 leftover): once the walk STEPPED a member (StopIx > 1) the chain
      is a value chain -- `FW.Lost.Run`, Lost a function of an unknown type -- and its last
      segment is a member, never a unit-qualified type name; a type named Lost in scope bound
      the site to Lost.Run, certain and wrong. }
    Result:= if StopIx > 1 then 0 else ResolveTypeNameToSymbol(Segs[High(Segs)], ACallRef.FileId);
    if Result > 0 then AText.Text:= NormalizeTypeLeaf(Segs[High(Segs)])
    else if CurText <> '' then
    begin
      AText.Text   := CurText;
      AText.Pending:= if StopIx <= High(Segs) then string.Join('.', Segs, StopIx, Length(Segs) - StopIx) else '';
      if StopIx = 1 then
      begin
        { found-in-150 (RS1 item 5): nothing was stepped, so CurText IS the head's declared text --
          its generic args and declaration ride along (`BBitmap.Canvas.Lock`). }
        AText.Args    := HeadText.Args;
        AText.DeclFile:= HeadText.DeclFile;
        AText.DeclLine:= HeadText.DeclLine;
      end;
    end
    else if HeadText.Head <> '' then
      AText.Head:= AReceiverExpr;
    Exit;
  end;

  // The remaining handled kinds require a simple identifier receiver.
  if not IsIdentStart(AReceiverExpr[1]) then Exit; // dotted / complex -> unhandled
  for var i:= 1 to Length(AReceiverExpr) do
    if not IsIdentPart(AReceiverExpr[i]) then Exit; // e.g. 'A.B' chain -> unhandled

  // --- Kind 4: typed LOCAL var 'L.M' -> local's declared type.
  //     Kind 5: PARAM 'AFoo.M' -> param's declared type.
  // Both are children of the enclosing ROUTINE. Try them first (an inner name
  // shadows a field), then fall back to the class fields/properties.
  // v23: sibling for-var loops can declare the SAME local name twice under one
  // qualified name. Review 2026-10-23 (W5-res2): the receiver is typed from the
  // nearest declaration at or before the site whose block covers it (the value
  // read/write rule), never from the first child of that name; when none covers
  // the site it declines (the honest untyped floor). The local still SHADOWS any
  // same-named field or type, so a declined local ends the search here.
  var Declared: Boolean;
  Member:= LocalInScopeAt(ACallRef, AReceiverExpr, Declared);
  if Member.Id > 0 then
  begin
    var LocalType: string:= LocalTypeText(Member);
    AText.Text:= NormalizeTypeLeaf(LocalType);
    Exit(KeepArgs(DeclaredTypeId(LocalType, Member, ACallRef.FileId), LocalType, Member)); { 1.68 OVLOCAL / ANONREC }
  end;
  if Declared then
    Exit; // a local/param of that name exists but none covers the site -> 0

  // --- Kind 4b (150-T3 G4): a routine-local TYPED CONST 'CLocal.Alpha' -> the
  //     const's written type (`CLocal: TRec = (...)`, the text left of ' = ').
  //     LocalInScopeAt answers locals and params only (a const is skConstDecl);
  //     a routine's const section covers its whole body and every nested
  //     routine, so the enclosing routines are searched nearest first. An
  //     untyped const has no written type and declines, as before.
  var ConstScope: TSymbol:= Encl;
  while (ConstScope.Id > 0) and (ConstScope.Kind in METHOD_KINDS) do
  begin
    { 1.71: the nearest const of the name that covers the site -- two blocks can each declare one. }
    Member:= Default(TSymbol);
    var ScopeKids: TList<TSymbol>:= ChildrenOf(ConstScope.Id);
    if ScopeKids <> nil then
      for var Kid: TSymbol in ScopeKids do
        if (Kid.Kind = skConstDecl) and SameText(Kid.Name, AReceiverExpr)
           and ((Member.Id = 0) or (CompareValue(Kid.StartLine, Member.StartLine) * 2 + CompareValue(Kid.StartCol, Member.StartCol) > 0))
           and LocalScopeCovers(Kid, ACallRef.FileId, ACallRef.StartLine, ACallRef.StartCol) then Member:= Kid;
    if Member.Id > 0 then
    begin
      var ConstType: string:= ConstTypeText(Member.Signature);
      if ConstType = '' then Exit;
      AText.Text:= NormalizeTypeLeaf(ConstType);
      Exit(KeepArgs(DeclaredTypeId(ConstType, Member, ACallRef.FileId), ConstType, Member)); { 1.71: an inline record is its own type }
    end;
    ConstScope:= SymbolById(ConstScope.ParentId);
  end;

  // --- Kind 9 (N-07, 2026-10-23): the implicit `Result` of the enclosing
  //     FUNCTION -- `Result:= TJob.Create; Result.Streaming:= False;`. Typed
  //     from the routine's declared return type. No symbol row exists for
  //     Result, so a local or parameter named Result (only legal outside a
  //     function) was already answered above; a routine with no return type
  //     falls through to the field rung.
  if SameText(AReceiverExpr, 'Result') and (Encl.Kind in [skFunction, skMethod]) then
  begin
    { Review 2026-10-23: inside an anonymous method Result is ITS result --
      typed only when its return type is the routine's (W5-res2). }
    var AnonDeclined: Boolean;
    RetType:= ResultTypeAt(ACallRef, AnonDeclined);
    if AnonDeclined then Exit;
    AText.Text:= NormalizeTypeLeaf(RetType);
    if RetType <> '' then Exit(ResolveTypeNameToSymbol(RetType, ACallRef.FileId));
  end;

  // --- Kind 2: FIELD 'FBar.M' / Kind 3: PROPERTY 'Prop.M' -> member's type.
  //     Members are children of the enclosing class.
  if ClassId > 0 then
  begin
    { skVarDecl: a class-level `var` section is emitted as var with the class as parent. }
    Member:= FindChildOfKind(ClassId, AReceiverExpr, [skField, skProperty, skVarDecl]);
    if Member.Id > 0 then
    begin
      AText.Text:= NormalizeTypeLeaf(Member.Signature);
      Exit(KeepArgs(DeclaredTypeId(Member.Signature, Member, ACallRef.FileId), Member.Signature, Member)); { 1.68 ANONREC }
    end;
  end;

  // --- Kind 7: the receiver IS A TYPE -- 'TFoo.Create(...)', 'TFoo.ClassMethod'.
  //
  // This rung was missing entirely, and it is the shape EVERY Delphi constructor
  // call has. The consequence was not a quiet loss of coverage: because the call
  // did not resolve, the documentation's caller list fell through to its
  // unresolved-NAME bucket, and for a constructor that bucket is keyed on the
  // leaf name `Create` -- shared by 35 symbols in this index alone. So
  // TQueryRule.Create, constructed in exactly ONE place, documented itself with
  // 107 callers, none of them real.
  //
  // Last of the identifier rungs on purpose. A local, parameter, field or
  // property whose name happens to match a type name SHADOWS the type in Delphi,
  // and each of those was already tried above, so this can only fire when the
  // identifier is not a value in scope.
  //
  // ResolveTypeNameToSymbol is the same FP-conservative resolver the cast rung
  // uses: it answers only when exactly one candidate is in scope (or exactly one
  // exists globally), so an ambiguous type name still yields 0 rather than a
  // guess. Class METHODS and constructors are ordinary children of the type
  // symbol, so LookupMethodOnType needs no change to find them.
  //
  // --- Kind 8 (resolver 1.11.0-alpha, RB-1): a VALUE the rungs above do not
  //     see -- a field or property of an ANCESTOR class, or a UNIT-LEVEL var
  //     (the own unit, or a used unit's interface): `GDatasetsDef.GetTable(...)`
  //     on ORM3 SERVER. Those calls were unbound with no edge, and the charts
  //     traced them by name. TypeOfOrdinaryName is the scope walk the `with`
  //     scope already types through, in Delphi's order: the class chain, then
  //     exactly ONE visible unit-level var (two -> nothing, uses-clause order is
  //     not modelled), and only then the name as a TYPE -- so the kind-7 type
  //     rung is still the last word when no value of the name is in scope. Pinned by tests\callresolve\run_unit_var_receiver_bind.ps1.
  var OrdText: string;
  var OrdId: Int64:= TypeOfOrdinaryName(ACallRef, AReceiverExpr, OrdText); { fills OrdText first }
  Result:= KeepArgs(OrdId, OrdText, Default(TSymbol));
  AText.Text:= NormalizeTypeLeaf(OrdText);
  if Result > 0 then Exit;

  // --- Kind 11 (X2, resolver 1.14.0-alpha): a PARENLESS FUNCTION CALL as the
  //     receiver -- `GetCopy.TransferFile(...)`, `MakeCopy.Run`. Last: every
  //     value and type rung above had its say, so a value or type of the name
  //     already answered. Known gap: a unit-level var of the name found by
  //     TypeOfOrdinaryName wins over a nearer class METHOD of the name.
  var FnText: string;
  Result:= TypeOfFunctionResult(ACallRef, AReceiverExpr, FnText, True);
  if (Result > 0) or ((AText.Text = '') and (FnText <> '')) then AText.Text:= FnText;
  if Result > 0 then Exit;

  { 1.71 USESSUFFIX: a type name whose candidates need the site's line -- the own unit's implementation type
    beside a used one, or units of both uses sections. }
  Result:= SiteTypeByUses(ACallRef, AReceiverExpr);
  if Result > 0 then
  begin
    AText.Text:= AReceiverExpr;
    Exit;
  end;

  // Unresolved receiver identifier (unknown local/param/field, and not a type we
  // can name) -> Result stays 0 (leave unresolved). Item 4: when nothing in this
  // index even names its type, the identifier goes to the library oracle as a
  // HEAD -- a library type, global, or inherited member.
  { 1.51.1 B06: a paren-less LIBRARY function as the receiver (`HiLibReg.OpenKey`) is typed by
    its declared result; only a name the library does not answer that way stays a head. }
  if AText.Text = '' then AText.Text:= LibraryFunctionResultText(ACallRef, AReceiverExpr);
  if AText.Text = '' then AText.Head:= AReceiverExpr;
  finally
    ProfEnd(cpsTypeReceiverCore, PfMark);
  end;
end;

function TCallResolver.LookupMemberOnType(ATypeSymbolId: Int64; const AMemberName: string): TSymbol;
const
  { skVarDecl: 1.52 EXTGAPS -- a CLASS VAR (`class var CInstances`) is a var child of its type;
    `TEvgCfg.CInstances` stayed unbound while the bare name inside a method resolved. }
  MEMBER_KINDS: TSymbolKindSet = [skProperty, skField, skVarDecl];
var
  A: TTypeAncestor;
begin
  Result:= Default(TSymbol);
  if ATypeSymbolId <= 0 then Exit;
  Result:= FindChildOfKind(ATypeSymbolId, AMemberName, MEMBER_KINDS);
  if Result.Id > 0 then Exit;
  for A in AncestorsOf(ATypeSymbolId) do
  begin
    if not A.Resolved or (A.SymbolId <= 0) then Continue;
    Result:= FindChildOfKind(A.SymbolId, AMemberName, MEMBER_KINDS);
    if Result.Id > 0 then Exit;
  end;
end;

function TCallResolver.NearestClassMember(AClassId: Int64; const AName: string): TSymbol;
var
  AnyMember: TSymbolKindSet       ;
  Cur      : Int64                ;
  Depth    : Integer              ;
  Anc      : TArray<TTypeAncestor>;
begin
  { Typed constants cannot be combined in a const expression, hence a local. }
  AnyMember:= METHOD_KINDS + TYPE_KINDS + [skProperty, skField, skVarDecl, skConstDecl, skTypeAlias, skEnum];
  Result:= Default(TSymbol);
  Cur   := AClassId;
  Depth := 0;
  while (Cur > 0) and (Depth < MAX_LEXICAL_DEPTH) do
  begin
    Inc(Depth);
    Result:= FindChildOfKind(Cur, AName, AnyMember);
    if Result.Id > 0 then Exit;
    { AncestorsOf is the transitive BFS, so its FIRST row is Cur's own
      ordinal-0 heritage edge -- the class parent, when there is one. }
    Anc:= AncestorsOf(Cur);
    Cur:= 0;
    if (Length(Anc) > 0) and (Anc[0].Ordinal = 0) and Anc[0].Resolved and (Anc[0].SymbolId > 0)
       and (SymbolById(Anc[0].SymbolId).Kind <> skInterface) then Cur:= Anc[0].SymbolId;
  end;
end;

function TCallResolver.IsAddressTakenProcedure(const ARef: TReference; ATargetId: Int64): Boolean;
var
  Lines : TStringList;
  Line  : string;
  Before: string;
  After : string;
  Sym   : TSymbol;
  Sig   : string;
  P     : Integer;
  Depth : Integer;
begin
  Result:= False;
  Sym:= SymbolById(ATargetId);
  if (Sym.Kind not in [skProcedure, skMethod]) then Exit;
  { a function has a result type: ':' after the parameter list (or a bare ': T') }
  Sig:= Sym.Signature;
  Depth:= 0;
  for P:= 1 to Length(Sig) do
    if Sig[P] = '(' then Inc(Depth)
    else if Sig[P] = ')' then Dec(Depth)
    else if (Sig[P] = ':') and (Depth = 0) then Exit;
  if (ARef.StartLine <> ARef.EndLine) or (ARef.StartCol < 1) then Exit;
  Lines:= LinesOf(ARef.FileId);
  if (Lines = nil) or (ARef.StartLine < 1) or (ARef.StartLine > Lines.Count) then Exit;
  Line:= Lines[ARef.StartLine - 1];
  if ARef.StartCol + Length(ARef.NameText) - 1 > Length(Line) then Exit;
  { left: `<target> :=` then the receiver chain `Recv.`, nothing else }
  Before:= TrimRight(Copy(Line, 1, ARef.StartCol - 1));
  if not Before.EndsWith('.') then Exit;
  Before:= TrimRight(Copy(Before, 1, Length(Before) - 1));
  if (ARef.ReceiverText = '') or not EndsText(ARef.ReceiverText, Before) then Exit;
  Before:= TrimRight(Copy(Before, 1, Length(Before) - Length(ARef.ReceiverText)));
  if not Before.EndsWith(':=') then Exit;
  { right: the statement ends -- no argument list, no further member, no operator }
  After:= TrimLeft(Copy(Line, ARef.StartCol + Length(ARef.NameText), MaxInt));
  Result:= (After = '') or After.StartsWith(';') or StartsText('end', After) or StartsText('else', After);
end;

function TCallResolver.BindProceduralSlot(const ACallRef: TReference; const AReceiver: string;
  ATypeId: Int64; var AEdge: TCallEdge): Boolean;
var
  Slot    : TSymbol       ;
  Declared: Boolean       ;
  ClassId : Int64         ;
  Values  : TList<TSymbol>;
  S       : TSymbol       ;
begin
  Result:= False;
  if not SameText(ACallRef.Kind, REF_KIND_CALL) then Exit;
  Slot:= Default(TSymbol);
  if AReceiver = '' then
  begin
    { The nearest declaration of a bare name: a local / parameter covering the site (one declared
      but not covering it still shadows -- decline), the enclosing class chain, the own unit. }
    Slot:= LocalInScopeAt(ACallRef, ACallRef.NameText, Declared);
    if Declared and (Slot.Id = 0) then Exit;
    if Slot.Id = 0 then
    begin
      EnclosingClassChainDeclares(ACallRef.EnclosingSymbolId, '', ClassId);
      if ClassId > 0 then Slot:= LookupMemberOnType(ClassId, ACallRef.NameText);
    end;
    if (Slot.Id = 0) and FNameToUnitValues.TryGetValue(LowerCase(ACallRef.NameText), Values) then
      for S in Values do
        if DeclInRefUnit(S.FileId, ACallRef.FileId) then
        begin
          if Slot.Id > 0 then Exit; { two own-unit values of the name: undecidable here }
          Slot:= S;
        end;
  end
  else if ATypeId > 0 then
    Slot:= LookupMemberOnType(ATypeId, ACallRef.NameText);
  if (Slot.Id > 0) and (Slot.Kind in [skLocalVar, skParam, skVarDecl, skConstDecl, skField, skProperty])
     and IsProceduralTypeText(LocalTypeText(Slot), Slot.FileId) then
  begin
    AEdge.TargetSymbolId:= Slot.Id;
    AEdge.Confidence    := 'certain';
    AEdge.ValueOnly     := True;
    if AReceiver = '' then AEdge.ReceiverTypeSymbolId:= 0;
    Result:= True;
  end;
end;

function TCallResolver.DeclaredTypeId(const ATypeText: string; const ADecl: TSymbol; AFileId: Int64): Int64;
var
  Name : string ;
  Scope: TSymbol;
  T    : TSymbol;
  Depth: Integer;
  Plain: Boolean;
  I    : Integer;
  Kids : TList<TSymbol>;
begin
  Name:= LowerCase(Trim(ATypeText));
  if StartsStr('bitpacked ', Name) then Name:= TrimLeft(Copy(Name, Length('bitpacked ') + 1, MaxInt))
  else if StartsStr('packed ', Name) then Name:= TrimLeft(Copy(Name, Length('packed ') + 1, MaxInt));
  if (ADecl.Id > 0) and StartsStr('record', Name) and ((Length(Name) = Length('record'))
     or not IsIdentPart(Name[Length('record') + 1])) then
  begin
    Kids:= ChildrenOf(ADecl.Id);
    if Kids <> nil then
      for T in Kids do
        if T.Kind = skField then Exit(ADecl.Id); { EXT168-ANONREC: the declaration is the type }
  end;
  Name := Trim(ATypeText);
  Plain:= (ADecl.Id > 0) and (Name <> '') and IsIdentStart(Name[1]);
  for I:= 2 to Length(Name) do
    Plain:= Plain and IsIdentPart(Name[I]);
  if Plain then
  begin
    Scope:= SymbolById(ADecl.ParentId);
    if ADecl.Kind = skParam then Scope:= SymbolById(Scope.ParentId);
    Depth:= 0;
    while (Scope.Id > 0) and (Scope.Kind in METHOD_KINDS) and (Depth < MAX_LEXICAL_DEPTH) do
    begin
      T:= FindChildOfKind(Scope.Id, Name, TYPE_KINDS + [skTypeAlias, skEnum]);
      if T.Id > 0 then Exit(T.Id);
      Scope:= SymbolById(Scope.ParentId);
      Inc(Depth);
    end;
  end;
  Result:= ResolveTypeNameToSymbol(ATypeText, AFileId);
  if (Result = 0) and Plain and (ADecl.FileId = AFileId) then Result:= OwnImplTypeAt(Name, AFileId, ADecl.StartLine);
end;

function TCallResolver.MemberAccessMode(const ARef: TReference): string;
var
  Lines: TStringList;
  Line : string;
  P    : Integer;
  Depth: Integer;
begin
  Result:= '';
  Lines:= LinesOf(ARef.FileId);
  if (Lines = nil) or (ARef.EndLine < 1) or (ARef.EndLine > Lines.Count) then Exit;
  Line:= Lines[ARef.EndLine - 1];
  { Start just past the name. Whether EndCol is inclusive or exclusive in a
    given index, skipping the remaining identifier characters lands on the
    first character AFTER the member, which is the only position that matters. }
  P:= ARef.StartCol + Length(ARef.NameText);
  if (ARef.EndLine <> ARef.StartLine) or (P < 1) then P:= Max(ARef.EndCol, 1);
  while (P <= Length(Line)) and IsIdentPart(Line[P]) do Inc(P);
  Result:= 'read';
  while P <= Length(Line) do
  begin
    case Line[P] of
      ' ', #9: Inc(P);
      '[':
        begin
          { skip one balanced indexer -- `Items[0] := x` writes Items }
          Depth:= 0;
          repeat
            if Line[P] = '[' then Inc(Depth)
            else if Line[P] = ']' then Dec(Depth);
            Inc(P);
          until (Depth = 0) or (P > Length(Line));
        end;
      ':':
        begin
          if (P < Length(Line)) and (Line[P + 1] = '=') then Result:= 'write';
          Exit;
        end;
    else
      Exit;
    end;
  end;
end;

// The position just past the first STANDALONE occurrence of the keyword AKey
// in ADecl, or 0 when absent. Standalone means not part of a longer
// identifier: `read` inside `FReadOnly` is a name, not the keyword. Shared by
// AccessorIdentAfter (`read` / `write`) and PropertyIndexArity (`property`).
function PosAfterKeyword(const ADecl, AKey: string): Integer;
var
  I, J: Integer;
begin
  Result:= 0;
  I:= 1;
  while I <= Length(ADecl) do
  begin
    if not (IsIdentStart(ADecl[I]) and ((I = 1) or not IsIdentPart(ADecl[I - 1]))) then
    begin
      Inc(I);
      Continue;
    end;
    J:= I;
    while (J <= Length(ADecl)) and IsIdentPart(ADecl[J]) do Inc(J);
    if SameText(Copy(ADecl, I, J - I), AKey) then Exit(J);
    I:= J;
  end;
end;

// The identifier after the standalone keyword AKey (`read` / `write`) on a
// property's declaring text, or '' when absent. Of a dotted path (`read FRec.X`)
// the leftmost identifier: the field the property reads or writes through.
function AccessorIdentAfter(const ADecl, AKey: string): string;
var
  I, J: Integer;
begin
  Result:= '';
  J:= PosAfterKeyword(ADecl, AKey);
  if J = 0 then Exit;
  while (J <= Length(ADecl)) and (ADecl[J] = ' ') do Inc(J);
  I:= J;
  while (J <= Length(ADecl)) and IsIdentPart(ADecl[J]) do Inc(J);
  Result:= Copy(ADecl, I, J - I);
end;

// The number of INDEX parameters the property APropName declares on its
// declaring text: `property Items[I, J: Integer; const Key: string]` is 3,
// `property Flag: Boolean` is 0. The index list is not in the symbol row (its
// signature holds only the type), so it is read off ADecl like the accessor
// names are. -1 when the declaration cannot be read (`property` + name not
// found, an unbalanced bracket) -- an unknown, not a zero.
// The position of the first non-blank past the property's name in its declaring
// text, or 0 when the text does not read `property APropName`.
function PosPastPropertyName(const ADecl, APropName: string): Integer;
var
  I, J: Integer;
begin
  Result:= 0;
  J:= PosAfterKeyword(ADecl, 'property');
  if J = 0 then Exit;
  while (J <= Length(ADecl)) and (ADecl[J] = ' ') do Inc(J);
  I:= J;
  while (J <= Length(ADecl)) and IsIdentPart(ADecl[J]) do Inc(J);
  if not SameText(Copy(ADecl, I, J - I), APropName) then Exit;
  while (J <= Length(ADecl)) and (ADecl[J] = ' ') do Inc(J);
  Result:= J;
end;

function PropertyIndexArity(const ADecl, APropName: string): Integer;
var
  I, J, Depth: Integer;
  Lo, Hi     : Integer;
begin
  Result:= -1;
  J:= PosPastPropertyName(ADecl, APropName);
  if J = 0 then Exit;
  if (J > Length(ADecl)) or (ADecl[J] <> '[') then Exit(0);
  { Balanced extract of `[...]`, then count it the way a parameter list is
    counted -- SignatureArityRange already splits groups at top-level ';' and
    names at ','; an index parameter has no default, so Lo = Hi. }
  Depth:= 0;
  I    := J;
  while J <= Length(ADecl) do
  begin
    case ADecl[J] of
      '[': Inc(Depth);
      ']': Dec(Depth);
    end;
    if Depth = 0 then Break;
    Inc(J);
  end;
  if Depth <> 0 then Exit;
  if SignatureArityRange('(' + Copy(ADecl, I + 1, J - I - 1) + ')', Lo, Hi) then Exit(Hi);
end;

function TCallResolver.PickAccessor(AParentId: Int64; const AName: string; AArity: Integer;
  const AKinds: TSymbolKindSet; out AFound: Boolean): TSymbol;
var
  Kids   : TList<TSymbol>;
  S      : TSymbol       ;
  Lo, Hi : Integer       ;
  FitN   : Integer       ;
  Overld : Boolean       ;
begin
  Result:= Default(TSymbol);
  AFound:= False;
  Kids  := ChildrenOf(AParentId);
  if Kids = nil then Exit;
  { Pass 1: the first-match answer, and whether the name is an OVERLOAD SET
    (a second candidate with a DIFFERENT signature -- same-signature twins are
    the first-match case, exactly as FindChildOfKind treats them). }
  Overld:= False;
  for S in Kids do
    if (S.Kind in AKinds) and SameText(S.Name, AName) then
    begin
      if not AFound then
      begin
        Result:= S;
        AFound:= True;
      end
      else if S.Signature <> Result.Signature then Overld:= True;
    end;
  if not Overld then Exit;
  { Pass 2 (batch residue R1): `read GetItem` beside two GetItem declarations
    used to bind the FIRST one -- a coin toss recorded as certain. The
    property's own shape narrows it: a getter takes exactly the index
    parameters and a setter those plus the value, so an overload whose arity
    range does not contain that count cannot be the accessor. A unique
    survivor answers; several (same count, types only) or none DECLINE, on
    the unit's FP policy -- no edge over a wrong one. }
  FitN  := 0;
  Result:= Default(TSymbol);
  if AArity < 0 then Exit;
  for S in Kids do
    if (S.Kind in AKinds) and SameText(S.Name, AName)
       and SignatureArityRange(S.Signature, Lo, Hi) and (AArity >= Lo) and (AArity <= Hi) then
    begin
      Inc(FitN);
      Result:= S;
    end;
  if FitN <> 1 then Result:= Default(TSymbol);
end;

// False when the declaration is a redeclaration: no type, no index list after the
// name (`property Val;`, `property Val default 3;`, `property Val write SetV;`).
// An unreadable declaration answers True, which climbs nothing.
function PropertyHasOwnType(const ADecl, APropName: string): Boolean;
var
  J: Integer;
begin
  J:= PosPastPropertyName(ADecl, APropName);
  Result:= (J = 0) or (J > Length(ADecl)) or (ADecl[J] = ':') or (ADecl[J] = '[');
end;

function TCallResolver.ResolveAccessor(const AProp: TSymbol; const AMode: string; ADepth: Integer): TSymbol;
const
  ACCESSOR_KINDS: TSymbolKindSet = [skMethod, skProcedure, skFunction, skField];
var
  Lines    : TStringList;
  Decl     : string;
  I        : Integer;
  Ident    : string;
  A        : TTypeAncestor;
  WantArity: Integer;
  Found    : Boolean;
begin
  Result:= Default(TSymbol);
  { Guards, consolidated: a member with no parent, an unknown mode, or a stale
    file (S1 -- the accessor names live on the declaring line(s), which the
    index does not store, so they are read from the cached source exactly as
    the receiver text is, and a stale line is a guess, not a fact). }
  if (AProp.Id <= 0) or (AProp.ParentId <= 0) or ((AMode <> 'read') and (AMode <> 'write'))
     or FileIsStale(AProp.FileId) then Exit;
  Lines:= LinesOf(AProp.FileId);
  if (Lines = nil) or (AProp.StartLine < 1) or (AProp.StartLine > Lines.Count) then Exit;
  Decl:= ' ' + Lines[AProp.StartLine - 1];
  for I:= AProp.StartLine + 1 to Min(AProp.EndLine, Lines.Count) do
    Decl:= Decl + ' ' + Lines[I - 1];
  Ident:= AccessorIdentAfter(Decl, AMode);
  if Ident = '' then
  begin
    if (AProp.Kind = skProperty) and (ADepth < MAX_LEXICAL_DEPTH) and not PropertyHasOwnType(Decl, AProp.Name) then
      for A in AncestorsOf(AProp.ParentId) do
        if A.Resolved and (A.SymbolId > 0) then
        begin
          Result:= FindChildOfKind(A.SymbolId, AProp.Name, [skProperty]);
          if Result.Id > 0 then Exit(ResolveAccessor(Result, AMode, ADepth + 1));
        end;
    Exit;
  end;
  { The count an overloaded accessor must accept (PickAccessor): a getter takes
    the index parameters, a setter takes them plus the value. -1 propagates an
    unreadable declaration so an overload set declines instead of guessing. }
  WantArity:= PropertyIndexArity(Decl, AProp.Name);
  if (WantArity >= 0) and (AMode = 'write') then Inc(WantArity);
  { A same-named member on the declaring class SHADOWS every ancestor's, so a
    declined overload set there ends the search -- Found says the name was
    seen even when the answer is 0. }
  Result:= PickAccessor(AProp.ParentId, Ident, WantArity, ACCESSOR_KINDS, Found);
  if not Found then
    for A in AncestorsOf(AProp.ParentId) do
    begin
      if not A.Resolved or (A.SymbolId <= 0) then Continue;
      Result:= PickAccessor(A.SymbolId, Ident, WantArity, ACCESSOR_KINDS, Found);
      if Found then Break;
    end;
end;

function TCallResolver.BareCallInNearScopes(const ACallRef: TReference; AArgCount: Integer;
  AArgsKnown: Boolean; var AEdge: TCallEdge): Boolean;
var
  WType : Int64          ;
  WKind : TWithMemberKind;
  Target: Int64          ;
  Conf  : string         ;
begin
  Result:= True;
  case WithScopeAt(ACallRef, ACallRef.StartLine, ACallRef.StartCol, ACallRef.NameText, WType, WKind) of
    wvNone: Result:= False;
    wvMember:
      begin
        Target:= 0;
        if WKind = wmRoutine then
          Target:= LookupMethodOnType(WType, ACallRef.NameText, AArgCount, AArgsKnown, Conf);
        { Certain only: an overload tie or a non-routine member writes nothing. }
        if (Target > 0) and (Conf = 'certain') then
        begin
          AEdge.TargetSymbolId      := Target;
          AEdge.Confidence          := Conf;
          AEdge.ReceiverTypeSymbolId:= WType; { the target the with header names }
          Inc(FWith.Stats.CallBound);
        end
        else
          Inc(FWith.Stats.CallDeclined);
      end;
  else
    Inc(FWith.Stats.CallDeclined); { undecided: the target may own the name }
  end;
  if Result then Exit;
  { Then Delphi's lexical chain. ReceiverTypeSymbolId stays 0: a lexical hit has
    no receiver TYPE. The field means "the type the receiver was typed to", and
    inventing the enclosing routine's class here would be a false claim about a
    call that has no receiver at all. }
  Target:= LookupInLexicalScopes(ACallRef.EnclosingSymbolId, ACallRef.NameText, Conf);
  Result:= Target > 0;
  if Result then
  begin
    AEdge.TargetSymbolId:= Target;
    AEdge.Confidence    := Conf;
  end;
end;

function TCallResolver.LocalCastTypeAt(const ACallRef: TReference): Int64;
const
  LOCAL_CAST_KINDS: TSymbolKindSet = [skRecord, skTypeAlias, skInterface, skClass]; { RefStaticType's 'cast' kinds, minus skEnum }
begin
  Result:= 0;
  var ScopeId: Int64  := ACallRef.EnclosingSymbolId;
  var Depth  : Integer:= 0;
  while (ScopeId > 0) and (Depth < MAX_LEXICAL_DEPTH) do
  begin
    Inc(Depth);
    var Scope: TSymbol:= SymbolById(ScopeId);
    if (Scope.Id <= 0) or (Scope.Kind not in METHOD_KINDS) then Exit;
    var Hits  : Integer:= 0;
    var Found : Int64  := 0;
    var Others: Boolean:= False;
    var Kids: TList<TSymbol>:= ChildrenOf(ScopeId);
    if Kids <> nil then
      for var S: TSymbol in Kids do
        if SameText(S.Name, ACallRef.NameText) then
          if S.Kind in LOCAL_CAST_KINDS then
          begin
            Inc(Hits);
            Found:= S.Id;
          end
          else Others:= True;
    { The nearest level that declares the name decides; a value, routine or enum there is not this rung's. }
    if Others or (Hits > 1) then Exit;
    if Hits = 1 then Exit(Found);
    ScopeId:= Scope.ParentId;
  end;
end;

function TCallResolver.UnitCastTypeAt(const ACallRef: TReference): Int64;
const
  UNIT_CAST_KINDS: TSymbolKindSet = [skRecord, skTypeAlias, skInterface, skClass]; { LocalCastTypeAt's kinds }
var
  ClassId : Int64           ;
  WithType: Int64           ;
  WithKind: TWithMemberKind ;
begin
  Result:= 0;
  var Lc: string:= LowerCase(ACallRef.NameText);
  if (not FNameToCands.ContainsKey(Lc)) or FNameToRoutines.ContainsKey(Lc) or FNameToUnitValues.ContainsKey(Lc) then Exit;
  if RoutineDeclaresName(ACallRef, ACallRef.NameText) then Exit;
  if EnclosingClassChainDeclares(ACallRef.EnclosingSymbolId, ACallRef.NameText, ClassId) then Exit;
  if WithScopeAt(ACallRef, ACallRef.StartLine, ACallRef.StartCol, ACallRef.NameText, WithType, WithKind) <> wvNone then Exit;
  var TypeId: Int64:= VisibleCastType(ACallRef);
  if TypeId <= 0 then Exit;
  var TypeSym: TSymbol:= SymbolById(TypeId);
  { Another routine's local type is out of scope here (LocalCastTypeAt owns the in-scope ones). }
  if (TypeSym.Kind in UNIT_CAST_KINDS) and (SymbolById(TypeSym.ParentId).Kind not in METHOD_KINDS) then Result:= TypeId;
end;

{ 2026-09-23 (resolver 1.8.0-alpha) -- ENG-16's rung 4b and D13's write pass.

  Both follow the posture of the enum and parenless passes above: an answer the
  compiler would give, or NOTHING, with every refusal counted by reason. }

function TCallResolver.LookupUnitQualifiedRoutine(const ACallRef: TReference;
  const AReceiver: string; AReceiverTypeId: Int64; AArgCount: Integer; AArgsKnown: Boolean;
  out AConfidence: string): Int64;
var
  Cands   : TList<TSymbol>;
  Matches : TList<TSymbol>;
  S       : TSymbol       ;
  UnitFile: Int64         ;
begin
  Result     := 0;
  AConfidence:= '';
  { A receiver that TYPED is a value; cheapest test next: no free routine of
    the name anywhere, no answer. }
  if (AReceiverTypeId <> 0) or (AReceiver = '')
     or not FNameToRoutines.TryGetValue(LowerCase(ACallRef.NameText), Cands) then Exit;
  UnitFile:= UnshadowedUnitFile(ACallRef, AReceiver);
  if UnitFile <= 0 then Exit;
  Matches:= TList<TSymbol>.Create;
  try
    for S in Cands do
      if (UnitFileOfDecl(S.FileId) = UnitFile)
         and (SameText(S.Section, 'interface') or (UnitFile = ACallRef.FileId)) then Matches.Add(S);
    Result:= PickFromMatches(Matches, AArgCount, AArgsKnown, AConfidence);
  finally
    Matches.Free;
  end;
end;

function TCallResolver.UnshadowedUnitFile(const ARef: TReference; const AReceiver: string): Int64;
var
  First   : string         ;
  Key     : string         ;
  ClassId : Int64          ;
  WithType: Int64          ;
  WithKind: TWithMemberKind;
begin
  Result:= 0;
  { A nearer VALUE spelled like the unit's first segment is what the compiler
    reads -- a local of an unindexed type reaches here with TypeId = 0 all the
    same, and binding its member to the unit's declaration would be a wrong fact. }
  First:= AReceiver;
  if First.Contains('.') then First:= Copy(First, 1, Pos('.', First) - 1);
  if LexicalScopeDeclaresValue(ARef.EnclosingSymbolId, First)
     or EnclosingClassChainDeclares(ARef.EnclosingSymbolId, First, ClassId) then Exit;
  { RB-4 (resolver 1.11.0-alpha): a UNIT-LEVEL var/const spelled like the unit
    is nearer than the unit name too -- the own unit's, or one a used unit's
    interface exports. Its type may be one the index cannot see, which answers
    TypeId 0 exactly as a unit receiver does. Values only: a type or enum value
    of the name is not what `uLib.Go` reads. Pinned by N3 in
    tests\callresolve\run_unit_var_receiver_bind.ps1. }
  if UnitLevelValueVisible(ARef.FileId, LowerCase(First)) then Exit;
  { A with target is nearer still (D14). TypeReceiver answers 0 for a receiver
    the with scope left UNDECIDED, which is exactly the TypeId the unit rungs
    take, so without this test an untypable target's member spelled like a unit
    would be bound to that unit's declaration. }
  if WithScopeAt(ARef, ARef.StartLine, ARef.StartCol, First, WithType, WithKind) <> wvNone then Exit;
  Key:= LowerCase(AReceiver);
  if not FUnitFileOf.TryGetValue(Key, Result) then
  begin
    Result:= UnitNameToFileId(AReceiver);
    FUnitFileOf.Add(Key, Result);
  end;
end;

function TCallResolver.LookupUnitQualifiedValue(const ARef: TReference; const AReceiver: string;
  AReceiverTypeId: Int64): Int64;
var
  Cands   : TList<TSymbol>;
  S       : TSymbol       ;
  UnitFile: Int64         ;
  Visible : Integer       ;
  Found   : Int64         ;
begin
  Result:= 0;
  { Same gate order as rung 4b: a receiver that TYPED is a value, then the
    cheapest test -- no unit-level value of the name anywhere, no answer. }
  if (AReceiverTypeId <> 0) or (AReceiver = '')
     or not FNameToUnitValues.TryGetValue(LowerCase(ARef.NameText), Cands) then Exit;
  UnitFile:= UnshadowedUnitFile(ARef, AReceiver);
  if UnitFile <= 0 then Exit;
  Visible:= 0;
  Found  := 0;
  for S in Cands do
    if (UnitFileOfDecl(S.FileId) = UnitFile)
       and (SameText(S.Section, 'interface') or (UnitFile = ARef.FileId)) then
    begin
      Inc(Visible);
      Found:= S.Id;
    end;
  { Two declarations of one name in one unit is conditional compilation the
    index parsed both branches of: absence beats a guess. }
  if Visible = 1 then Result:= Found;
end;

function TCallResolver.QualifiedValueTarget(const ACallRef: TReference; const AReceiver: string;
  AReceiverTypeId: Int64): Int64;
var
  Enums   : TList<TEnumValueDecl>;
  C       : TEnumValueDecl       ;
  InUnit  : TArray<TEnumValueDecl>;
  UnitFile: Int64                ;
begin
  Result:= 0;
  { 3c. Gated on the name map first, so the common case costs one dictionary miss. }
  if FNameToEnumValues.TryGetValue(LowerCase(ACallRef.NameText), Enums) then
  begin
    if (AReceiverTypeId > 0) and (SymbolById(AReceiverTypeId).Kind = skEnum) then
      Result:= FindChildOfKind(AReceiverTypeId, ACallRef.NameText, [skEnumValue], False).Id
    else if AReceiverTypeId = 0 then
    begin
      { A UNIT-name receiver: `Pipes.Protocol.cmdDelta`. Narrow the candidates to
        that unit's file -- its interface section, or either section when the
        unit IS this file -- and bind only when exactly one survives. The
        source qualified the NAME, so R3 does not apply to it -- but the
        RECEIVER can still be shadowed: a local of an unindexed type spelled
        like the unit also answers TypeId = 0, and the compiler reads the local
        (ruling R14, 1.9.0-alpha). Hence rung 3d's gate, not a bare unit lookup. }
      UnitFile:= UnshadowedUnitFile(ACallRef, AReceiver);
      if UnitFile > 0 then
      begin
        InUnit:= nil;
        for C in Enums do
          if (C.FileId = UnitFile) and (C.OwnerRoutineId = 0)   { W5-ext: a routine-local value has no Unit.value form }
             and not C.Scoped                                   { E14: nor has a scoped one -- only Unit.TEnum.Value }
             and (SameText(C.Section, 'interface') or (UnitFile = ACallRef.FileId)) then
            InUnit:= InUnit + [C];
        InUnit:= CollapseIdenticalEnumCopies(InUnit, ACallRef.FileId);
        if Length(InUnit) = 1 then Result:= InUnit[0].Id;
      end
      { The receiver DOES name one unit, so only the gate declined it: count it,
        because a decline writes nothing and this is its only trace. }
      else if UnitNameToFileId(AReceiver) > 0 then Inc(FEnumUnitGateDeclined);
    end;
    if Result > 0 then
    begin
      Inc(FEnumStats.Bound);
      Exit;
    end;
  end;
  { 3c'. 1.69 149-RB2 (a): a class / record CONST read through its type -- `TBox.Limit`, `uVals.TBox.Limit`,
    `TRec.R_MAX`. Identity + use edge, like an enum value (the caller's ValueUseEdge: receiver = the type). }
  if (AReceiverTypeId > 0) and (SymbolById(AReceiverTypeId).Kind in [skClass, skRecord]) then
  begin
    Result:= FindChildOfKind(AReceiverTypeId, ACallRef.NameText, [skConstDecl], True).Id;
    if Result > 0 then Exit;
  end;
  { 3d. Not an enum value of that receiver: a unit-level var or const. }
  Result:= LookupUnitQualifiedValue(ACallRef, AReceiver, AReceiverTypeId);
  if Result > 0 then Inc(FUnitValueBound);
end;

function TCallResolver.WriteScopeOf(AEnclosingSymbolId: Int64): TWriteScope;
var
  S    : TSymbol      ;
  A    : TTypeAncestor;
  Depth: Integer      ;
begin
  { v1511 INC2 (B10): during a per-host pass the owning class depends on the host, so the
    per-routine cache is neither read nor filled. }
  if (FCurHost.IncFileId = 0) and FWriteScopes.TryGetValue(AEnclosingSymbolId, Result) then Exit;
  Result:= Default(TWriteScope);
  if AEnclosingSymbolId > 0 then
  begin
    S:= SymbolById(AEnclosingSymbolId);
    { The routine and the routines around it -- the levels LexicalParenlessLookup
      climbs, and the function names whose RESULT a write may assign. The walk ends at
      the first non-routine parent, which is the owning type when there is one
      (EnclosingClassChainDeclares' outermost-routine rule). }
    Depth:= 0;
    while (S.Id > 0) and (S.Kind in METHOD_KINDS) and (Depth < MAX_LEXICAL_DEPTH) do
    begin
      Inc(Depth);
      Result.Chain:= Result.Chain + [S.Id];
      if S.Kind in [skFunction, skMethod] then Result.FnNames:= Result.FnNames + '|' + LowerCase(S.Name);
      S:= if S.ParentId <= 0 then Default(TSymbol) else SymbolById(S.ParentId);
    end;
    Result.FnNames:= Result.FnNames + '|';
    if (S.Id > 0) and (S.Kind in TYPE_KINDS) then
    begin
      Result.ClassChain:= [S.Id];
      for A in FStore.GetTransitiveAncestors(S.Id) do
        if A.Resolved and (A.SymbolId > 0) then Result.ClassChain:= Result.ClassChain + [A.SymbolId];
    end;
  end;
  if FCurHost.IncFileId = 0 then FWriteScopes.Add(AEnclosingSymbolId, Result);
end;

{ Inserts AValue into AValues kept NEAREST-LAST-DECLARED first: before the first
  declaration that starts earlier. }
procedure InsertNearestFirst(var AValues: TArray<TSymbol>; const AValue: TSymbol);
var
  K: Integer;
begin
  K:= 0;
  while (K < Length(AValues)) and ((AValues[K].StartLine > AValue.StartLine)
         or ((AValues[K].StartLine = AValue.StartLine) and (AValues[K].StartCol > AValue.StartCol))) do Inc(K);
  Insert(AValue, AValues, K);
end;

function TCallResolver.ScopeWriteTarget(const AScope: TWriteScope; const AName: string;
  AFileId: Int64; ALine, ACol: Integer; out AReason: string): Int64;
var
  Pending: TArray<Int64>;
begin
  Result:= ScopeWriteTarget(AScope, AName, AFileId, ALine, ACol, AReason, Pending);
end;

function TCallResolver.ScopeWriteTarget(const AScope: TWriteScope; const AName: string;  // dl:ok too-many-exit-points@cb80 -- REVIEWED 2026-12-05 (1.67 EXT-CATCH UBA-1): six exits, one per scope rung that answers or declines (value, ambiguous, routine, own-name, class member, class routine) -- the same six the routine had before the pending-level skip; a single exit would need a flag per rung
  AFileId: Int64; ALine, ACol: Integer; out AReason: string; out APendingLevels: TArray<Int64>): Int64;
var
  Kids   : TList<TSymbol>;
  S      : TSymbol       ;
  Id     : Int64         ;
  Routine: Boolean       ;
  Values : TArray<TSymbol>;
  Pending: Boolean       ;
  AllPend: Boolean       ;
begin
  Result        := 0;
  AReason       := '';
  APendingLevels:= [];
  { 1. Lexical levels, innermost first; the first level that declares the name
    answers. A routine there is a nested routine's name -- not a variable. }
  for Id in AScope.Chain do
  begin
    Kids:= ChildrenOf(Id);
    if Kids = nil then Continue;
    Routine:= False;
    Values := [];
    for S in Kids do
      if SameText(S.Name, AName) then
      begin
        if S.Kind in [skLocalVar, skParam, skConstDecl, skVarDecl] then InsertNearestFirst(Values, S);
        Routine:= Routine or (S.Kind in METHOD_KINDS);
      end;
    { Review 2026-10-23: the NEAREST declaration at or before the site whose
      scope covers it -- two `for var i` loops declare two i's. }
    if Length(Values) > 0 then
    begin
      AllPend:= True;
      for S in Values do
      begin
        if LocalScopeCovers(S, AFileId, ALine, ACol, Pending) then Exit(S.Id);
        AllPend:= AllPend and Pending;
      end;
      { 1.67 EXT-CATCH UBA-1: the site is inside the declaration of every value of the name here
        (`var Syn:= Lines(SYN)`): this level does not declare it yet -- look further out. }
      if not (AllPend and not Routine) then
      begin
        AReason:= 'ambiguous';
        Exit;
      end;
      APendingLevels:= APendingLevels + [Id];
      Continue;
    end;
    if Routine then
    begin
      AReason:= 'routine';
      Exit;
    end;
  end;
  { 2. The name of the enclosing function or of one around it: its RESULT. }
  if Pos('|' + LowerCase(AName) + '|', AScope.FnNames) > 0 then
  begin
    AReason:= 'own-name';
    Exit;
  end;
  { 3. The owning type, then its ancestors, NEAREST FIRST whatever the member
    kind: a field of the class hides a property of the same name further up. }
  for Id in AScope.ClassChain do
  begin
    S:= FindChildOfKind(Id, AName, [skProperty, skField, skVarDecl, skConstDecl], False);
    if S.Id > 0 then Exit(S.Id);
    if FindChildOfKind(Id, AName, METHOD_KINDS, False).Id > 0 then
    begin
      AReason:= 'routine';
      Exit;
    end;
  end;
end;

function TCallResolver.UnitScopeWriteTarget(ARefFileId: Int64; const ALc: string;
  out AReason: string): Int64;

  { Whether a declaration in AFileId / ASection belongs to rung ARung: 1 is the
    writing file itself (both sections), 2 the interface of a unit it uses. }
  function OnRung(ARung: Integer; AFileId: Int64; const ASection: string): Boolean;
  begin
    Result:= if ARung = 1 then DeclInRefUnit(AFileId, ARefFileId)
             else (AFileId <> ARefFileId) and SameText(ASection, 'interface')
                  and CandInScope(ARefFileId, AFileId);
  end;

  { Non-value declarations of the name on rung ARung: routines, types, enum values. }
  function OthersOnRung(ARung: Integer): Integer;
  var
    L: TList<TSymbol>       ;
    E: TList<TEnumValueDecl>;
    S: TSymbol              ;
    V: TEnumValueDecl       ;
  begin
    Result:= 0;
    if FNameToRoutines.TryGetValue(ALc, L) then
      for S in L do
        if OnRung(ARung, S.FileId, S.Section) then Inc(Result);
    if FNameToCands.TryGetValue(ALc, L) then
      for S in L do
        if OnRung(ARung, S.FileId, S.Section) then Inc(Result);
    if FNameToEnumValues.TryGetValue(ALc, E) then
      for V in E do
        if not V.Scoped and OnRung(ARung, V.FileId, V.Section) then Inc(Result);  { E14: a scoped value competes with nothing }
  end;

var
  Rung   : Integer       ;
  L      : TList<TSymbol>;
  S      : TSymbol       ;
  Values : Integer       ;
  Others : Integer       ;
  Found  : Int64         ;
begin
  Result := 0;
  AReason:= 'not-found';
  for Rung:= 1 to 2 do
  begin
    Values:= 0;
    Found := 0;
    if FNameToUnitValues.TryGetValue(ALc, L) then
      for S in L do
        if OnRung(Rung, S.FileId, S.Section) then
        begin
          Inc(Values);
          Found:= S.Id;
        end;
    Others:= OthersOnRung(Rung);
    if Values + Others = 0 then Continue;       { nothing here: look farther out }
    if (Values = 1) and (Others = 0) then
    begin
      AReason:= '';
      Exit(Found);
    end;
    AReason:= if Values = 0 then 'routine' else 'ambiguous';
    Exit;                                         { the nearest rung ANSWERS }
  end;
end;

procedure TCallResolver.TallyWrite(const AReason: string);
begin
  if AReason = '' then Inc(FWriteStats.Bound)
  else if AReason = 'result' then Inc(FWriteStats.ResultVar)
  else if AReason = 'own-name' then Inc(FWriteStats.OwnName)
  else if AReason = 'with-scope' then Inc(FWriteStats.WithScope)
  else if AReason = 'ambiguous' then Inc(FWriteStats.Ambiguous)
  else if AReason = 'not-found' then Inc(FWriteStats.NotFound)
  else if AReason = 'routine' then Inc(FWriteStats.Routine)
  else Inc(FWriteStats.Unreadable);
end;

function TCallResolver.ResolveWriteRef(const ARef: TReference; out AReason: string): Int64;
var
  Lines  : TStringList    ;
  Scope  : TWriteScope    ;
  WType  : Int64          ;
  WKind  : TWithMemberKind;
  Verd   : TWithVerdict   ;
  ClassId: Int64          ;
  ViaSelf: Boolean        ;
begin
  if MultiHostRef(ARef) then Exit(AcrossHosts(ARef, ResolveWriteRef, AReason)); { v151 INC (OQ18) }
  Result := 0;
  AReason:= '';
  Verd   := wvNone;
  WType  := 0;
  WKind  := wmNone;
  ViaSelf:= False;
  FWriteReceiver:= 0;
  Lines  := LinesOf(ARef.FileId);
  Scope  := WriteScopeOf(ARef.EnclosingSymbolId);
  { The `with` scope reads the file's text, so a line that no longer matches
    the index is a decline, never a guess -- the rule every rung here follows. }
  if (Lines = nil) or FileIsStale(ARef.FileId) or (ARef.NameText = '')
     or (ARef.StartLine < 1) or (ARef.StartLine > Lines.Count) then
    AReason:= 'unreadable'
  else if SameText(ARef.NameText, 'Result') then
    AReason:= 'result'
  else if SameText(if ARef.ReceiverText <> '' then ARef.ReceiverText    { T-11: parse fact first }
                   else ExtractReceiverExpr(Lines[ARef.StartLine - 1], ARef.StartCol), 'Self') then
  begin
    { `Self.X := v` (2026-09-28): the explicit qualifier names the member of the
      enclosing class whatever a local or a `with` target declares -- the rule
      ResolveBareMemberRead already applies to `Self.X` reads. Neither the with
      scope nor the lexical rungs run for it. }
    ViaSelf:= True;
    EnclosingClassChainDeclares(ARef.EnclosingSymbolId, '', ClassId);
    Result:= LookupMemberOnType(ClassId, ARef.NameText).Id;
    FWriteReceiver:= ClassId;
    if Result <= 0 then
    begin
      Result := 0;
      AReason:= 'not-found';
    end;
  end
  else
    { Merge of D13 with D14: the with scope at THIS position, nearer than every
      scope below, replaces the pre-merge "any `with` above the site in the
      routine declines". A property/field of the target binds; a method is not
      assignable ('routine'); a class const/var or nested type, a target that
      cannot be typed, or one whose surface leaves the index declines. }
    Verd:= WithScopeAt(ARef, ARef.StartLine, ARef.StartCol, ARef.NameText, WType, WKind);
  if Verd = wvUndecided then AReason:= 'with-scope'
  else if Verd = wvMember then
  begin
    if WKind = wmValue then Result:= LookupMemberOnType(WType, ARef.NameText).Id;
    FWriteReceiver:= WType;
    if Result <= 0 then
    begin
      Result := 0;
      AReason:= (if WKind = wmRoutine then 'routine' else 'with-scope');
    end;
  end
  else if (AReason = '') and not ViaSelf then
  begin
    Result:= ScopeWriteTarget(Scope, ARef.NameText, ARef.FileId, ARef.StartLine, ARef.StartCol, AReason);
    { Nothing nearer declares the name: the unit, then the units it uses. }
    if (Result = 0) and (AReason = '') then
      Result:= UnitScopeWriteTarget(ARef.FileId, LowerCase(ARef.NameText), AReason);
  end;
  TallyWrite(AReason);
end;

function TCallResolver.ValueUseEdge(const ARef: TReference; ATargetId: Int64; const AMode: string): TCallEdge;
begin
  Result               := Default(TCallEdge);
  Result.RefId         := ARef.Id;
  Result.TargetSymbolId:= ATargetId;
  if ATargetId <= 0 then Exit;
  var V: TSymbol:= SymbolById(ATargetId);
  if V.Kind not in [skVarDecl, skConstDecl, skEnumValue] then Exit;
  var P: TSymbol:= if V.ParentId > 0 then SymbolById(V.ParentId) else Default(TSymbol);
  if (P.Id > 0) and (P.Kind not in [skUnit, skProgram, skClass, skRecord, skEnum]) then Exit; // routine-local
  Result.Confidence:= 'certain';
  Result.MemberMode:= AMode;
  if P.Kind in [skClass, skRecord, skEnum] then Result.ReceiverTypeSymbolId:= P.Id;
end;
function TCallResolver.ResolveWriteEdge(const ARef: TReference; out AReason: string): TCallEdge;
var
  M      : TSymbol;
  Acc    : TSymbol;
  ClassId: Int64  ;
begin
  if MultiHostRef(ARef) then Exit(AcrossHostsEdge(ARef, ResolveWriteEdge, AReason)); { v151 INC (OQ18) }
  Result               := Default(TCallEdge);
  Result.RefId         := ARef.Id;
  Result.TargetSymbolId:= ResolveWriteRef(ARef, AReason);
  if Result.TargetSymbolId <= 0 then Exit;
  M:= SymbolById(Result.TargetSymbolId);
  if M.Kind in [skVarDecl, skConstDecl] then Exit(ValueUseEdge(ARef, Result.TargetSymbolId, 'write'));
  if M.Kind not in [skProperty, skField] then Exit;
  Result.Confidence := 'certain';
  Result.MemberMode := 'write';
  { The scope walk found a member on the enclosing class chain: that class is
    the receiver, as ResolveBareMemberRead records for a bare read. }
  if FWriteReceiver > 0 then Result.ReceiverTypeSymbolId:= FWriteReceiver
  else
  begin
    EnclosingClassChainDeclares(ARef.EnclosingSymbolId, '', ClassId);
    Result.ReceiverTypeSymbolId:= ClassId;
  end;
  if M.Kind = skProperty then
  begin
    Acc:= ResolveAccessor(M, 'write');
    if Acc.Id > 0 then
    begin
      Result.AccessorSymbolId:= Acc.Id;
      Result.AccessorKind    := (if Acc.Kind = skField then 'field' else 'method');
    end;
  end;
end;

function TCallResolver.LocalScopeCovers(const ADecl: TSymbol; AFileId: Int64; ALine, ACol: Integer): Boolean;
var
  Pending: Boolean;
begin
  Result:= LocalScopeCovers(ADecl, AFileId, ALine, ACol, Pending);
end;

function TCallResolver.LocalScopeCovers(const ADecl: TSymbol; AFileId: Int64; ALine, ACol: Integer;
  out APending: Boolean): Boolean;
var
  Lines: TStringList;
  IsFor: Boolean    ;
begin
  APending:= False;
  { 1.71: an inline const lives in its block like an inline var; a section const covers its routine. }
  if (ADecl.Kind <> skLocalVar) and not IsInlineConst(ADecl) then Exit(True);
  Lines:= LinesOf(AFileId);
  if (Lines = nil) or (ADecl.StartLine < 1) or (ADecl.StartLine > Lines.Count) then Exit(False);
  { Never a declaration after the site -- an anonymous method's var section
    can follow it. A var-section variable then covers the rest of its routine. }
  Result:= (ADecl.StartLine < ALine) or ((ADecl.StartLine = ALine) and (ADecl.StartCol <= ACol));
  if Result and InlineVarAt(Lines, ADecl.StartLine, ADecl.StartCol, IsFor) then
  begin
    { 1.67 EXT-CATCH UBA-1: inside its own declaration (initializer, for-var header) the new
      local is not in scope yet. }
    var Toks: TArray<TCodeTok>:= CodeTokens(Lines, ADecl.StartLine, ADecl.StartCol, ALine, ACol);
    APending:= InlineDeclOpen(Toks, (if IsFor then 'do' else ';'));
    Result  := not APending and InlineScopeOpen(Toks, IsFor);
  end
  { Item 4 (extractor 1.27.0): `on E: T do` declares E for its handler clause
    only -- the local_var's range IS the clause, so a site past its end (a
    sibling handler's E, a routine-level E after the try) is not covered. }
  else if Result and SameText(Copy(Lines[ADecl.StartLine - 1], ADecl.StartCol, 2), 'on')
          and (Length(Lines[ADecl.StartLine - 1]) >= ADecl.StartCol + 2)
          and CharInSet(Lines[ADecl.StartLine - 1][ADecl.StartCol + 2], [' ', #9]) then
    Result:= PosAtOrBefore(ALine, ACol, ADecl.EndLine, ADecl.EndCol);
end;

const
  { What may follow a complete initializer expression, as '|tok|' tests. }
  INLINE_INIT_END = '|;|end|else|until|except|finally|';

type
  { 1.43: the parts of the one initializer shape an inline var is typed from. }
  TInlineInit = record
    Head    : string ; // the first identifier: a type or a unit qualifier
    Leaf    : string ; // the type's own name
    TypeText: string ; // [Unit.]TType[<args>], source spelling
    Member  : string ; // the last identifier
    Line    : Integer; // where the expression starts
    Col     : Integer;
    Call    : string ; // the whole expression when it ends in a call and holds no comment; ''
  end;

{ 1.43 (INLINE-VAR-CTOR-UNTYPED): parses `Name := A[.B...][<args>].Member[(args)]`,
  or `Name := F(args)`, at ADecl into AInit; with AForIn the same after `Name in`, up to
  `do`. False for every other text: an operator
  or a further segment after the chain, a call in the middle of it, an inner `:` type.
  The tokens skip comments and string literals, so `;` in an argument cannot end it.
  Also a staleness guard: the name must be at the declaration's own position. }
function ParseInlineInit(ALines: TStringList; const ADecl: TSymbol; out AInit: TInlineInit; AForIn: Boolean = False): Boolean;
const
  MAX_INIT_LINES = 16;
  MIN_INIT_TOKENS = 4; // name, :=, type, dot
var
  Toks: TArray<TCodeTok>;
  Segs: TArray<string>  ;
  Args: string          ;
  I   : Integer         ;
  GenericAt: Integer    ;

  function Raw(const ATok: TCodeTok): string;
  begin
    Result:= Copy(ALines[ATok.Line - 1], ATok.Col, Length(ATok.Text));
  end;

  { The source from Toks[2] up to Toks[I], or '' when a comment could be inside it. }
  function ExprText: string;
  var
    Parts: TArray<string>;
  begin
    Parts:= [];
    for var Ln: Integer:= Toks[2].Line to Toks[I].Line do
    begin
      var FromCol: Integer:= if Ln = Toks[2].Line then Toks[2].Col else 1;
      var ToCol: Integer:= if Ln = Toks[I].Line then Toks[I].Col else MaxInt;
      Parts:= Parts + [Trim(Copy(ALines[Ln - 1], FromCol, ToCol - FromCol))];
    end;
    Result:= string.Join(' ', Parts);
    if Result.Contains('//') or Result.Contains('{') or Result.Contains('(*') then Result:= '';
  end;

  { Past the balanced group opening at Toks[I], collecting its source text. }
  function SkipGroup(const AOpen, AClose: string; out AText: string): Boolean;
  var
    Depth: Integer       ;
    Parts: TArray<string>;
  begin
    Result:= False;
    Depth := 0;
    Parts := [];
    while (I <= High(Toks)) and not Result do
    begin
      if Toks[I].Text = AOpen then Inc(Depth)
      else if Toks[I].Text = AClose then Dec(Depth);
      Parts := Parts + [Raw(Toks[I])];
      Result:= Depth = 0;
      Inc(I);
    end;
    AText:= string.Join('', Parts);
  end;

begin
  Result:= False;
  AInit := Default(TInlineInit);
  Toks  := CodeTokens(ALines, ADecl.StartLine, ADecl.StartCol, Min(ADecl.StartLine + MAX_INIT_LINES, ALines.Count), MaxInt);
  if (Length(Toks) < MIN_INIT_TOKENS) or (Toks[0].Text <> LowerCase(ADecl.Name))
     or (Toks[1].Text <> (if AForIn then 'in' else ':=')) then Exit;
  AInit.Line:= Toks[2].Line;
  AInit.Col := Toks[2].Col;
  Args:= '';
  I   := 2;
  GenericAt:= -1;
  while (I <= High(Toks)) and IsIdentStart(Toks[I].Text[1]) do
  begin
    Segs:= Segs + [Raw(Toks[I])];
    Inc(I);
    if (I <= High(Toks)) and (Toks[I].Text = '<') then
    begin
      if (Args <> '') or not SkipGroup('<', '>', Args) then Exit;
      if (I > High(Toks)) or (Toks[I].Text <> '.') then Exit;
      GenericAt:= High(Segs);
    end;
    if (I > High(Toks)) or (Toks[I].Text <> '.') then Break;
    Inc(I);
  end;
  { Generic arguments belong to the type itself, the segment before the member. }
  if (Length(Segs) = 0) or ((Args <> '') and (GenericAt <> High(Segs) - 1)) then Exit;
  var Group: string;
  if (I <= High(Toks)) and (Toks[I].Text = '(') and not SkipGroup('(', ')', Group) then Exit;
  Result:= (I <= High(Toks)) and (if AForIn then Toks[I].Text = 'do' else INLINE_INIT_END.Contains('|' + Toks[I].Text + '|'))
    and ((Length(Segs) >= 2) or (Group <> ''));
  AInit.Head:= Segs[0];
  if Length(Segs) >= 2 then
  begin
    AInit.Leaf    := Segs[High(Segs) - 1];
    AInit.Member  := Segs[High(Segs)];
    AInit.TypeText:= string.Join('.', Segs, 0, High(Segs)) + Args;
  end;
  if Result and (Group <> '') then AInit.Call:= ExprText;
end;

function TCallResolver.LocalTypeText(const ADecl: TSymbol): string;
begin
  Result:= ADecl.Signature;
  if (Result <> '') or (ADecl.Kind <> skLocalVar) or (ADecl.Id <= 0) then Exit;
  if FInlineInitTypes.TryGetValue(ADecl.Id, Result) then Exit;
  { Declined while it is being decided: `var X := X.Mk` reads itself through the ladder. }
  FInlineInitTypes.Add(ADecl.Id, '');
  Result:= DecideInlineInitType(ADecl);
  FInlineInitTypes[ADecl.Id]:= Result;
end;

function TCallResolver.InlineInitCallType(const ASite: TReference; const AHead, ACall: string): string;
var
  Txt     : TRcvTypeText;
  Declared: Boolean     ;
  Handled : Boolean     ;
begin
  Result:= '';
  var Saved: TWithScopeStats:= FWith.Stats;
  try
    TypeReceiverThroughWith(ASite, AHead, Handled);
    if Handled then Exit;
    { `F(x)` on a local of the name is a procedural value; the rung would read a routine. }
    LocalInScopeAt(ASite, AHead, Declared);
    if Declared and not ACall.Substring(Length(AHead)).TrimLeft.StartsWith('.') then Exit;
    var TypeId: Int64:= TypeReceiver(ASite, ACall, Txt);
    if (TypeId > 0) and (Txt.Pending = '') and (Txt.Text <> '')
       and (DerefPointerAlias(ResolveTypeNameToSymbol(Txt.Text, ASite.FileId)) = TypeId) then
      Result:= Txt.Text;
  finally
    FWith.Stats:= Saved;
  end;
end;

function TCallResolver.InlineInitHeadIsValue(const ASite: TReference; const AHead: string): Boolean;
var
  Declared: Boolean;
  ClassId : Int64  ;
  Handled : Boolean;
begin
  LocalInScopeAt(ASite, AHead, Declared);
  var Keyword: Boolean:= SameText(AHead, 'Self') or SameText(AHead, 'Result');
  var UnitLevel: Boolean:= FNameToRoutines.ContainsKey(LowerCase(AHead)) or FNameToUnitValues.ContainsKey(LowerCase(AHead));
  if Declared or Keyword or UnitLevel or EnclosingClassChainDeclares(ASite.EnclosingSymbolId, AHead, ClassId) then Exit(True);
  var Saved: TWithScopeStats:= FWith.Stats;
  TypeReceiverThroughWith(ASite, AHead, Handled);
  FWith.Stats:= Saved;
  Result:= Handled;
end;

function TCallResolver.InlineInitMemberType(ATypeId: Int64; const ATypeText, AMember: string; AFileId: Int64): string;
var
  Matches: TList<TSymbol>;
  Ctors  : Integer       ;
begin
  var PfMark: Int64:= ProfBegin(cpsInlineInitMemberType); { 151 PF: DRAGLINT_PROFILE_CALLS }
  try
  Result:= '';
  var Owner: TSymbol:= SymbolById(ATypeId);
  if Owner.Kind = skInterface then Exit;
  Matches:= TList<TSymbol>.Create;
  try
    AddMethodsOnTypeChain(ATypeId, AMember, Matches);
    Ctors:= 0;
    for var S: TSymbol in Matches do
      if S.Kind = skConstructor then Inc(Ctors);
    if Matches.Count = 0 then
    begin
      if SameText(AMember, 'Create') and (LookupMemberOnType(ATypeId, AMember).Id = 0) then Result:= ATypeText;
    end
    else if Ctors = Matches.Count then
      Result:= ATypeText
    else if (Matches.Count = 1) and (Owner.GenericParams = '') then
    begin
      { The same text must name the same type where the method declares it and where
        the initializer reads it, since the local is resolved from the latter. }
      var Ret: string:= SignatureReturnType(Matches[0].Signature);
      if (Ret <> '') and (ResolveTypeNameToSymbol(Ret, Matches[0].FileId) = ResolveTypeNameToSymbol(Ret, AFileId)) then
        Result:= Ret;
    end;
  finally
    Matches.Free;
  end;
  finally
    ProfEnd(cpsInlineInitMemberType, PfMark);
  end;
end;

{ True when AParams -- a level's generic parameter list as indexed, e.g.
  'K, V: class' or 'I: IMicObject' -- names ALc as a PARAMETER. 151 RB-A item 2: a
  constraint is not a parameter name. Each ';' group (outside nested '<>') is
  `names[: constraints]`; only the names before its first ':' count, so in
  'I: IMicObject' the type IMicObject is no longer shadowed (the last unbound
  IMicObject type_use on ORM3 CLIENT). Pinned by
  tests\callresolve\DLTester DLT.CR.GenericConstraintTypeuse. }
function NamesGenericParam(const AParams, ALc: string): Boolean;
var
  GroupStart: Integer; // first char of the current ';' group
  NamesEnd  : Integer; // its first depth-0 ':' (0 = none yet)
  Depth     : Integer;
begin
  Result:= False;
  var Text: string:= Trim(AParams);
  if Text.StartsWith('<') and Text.EndsWith('>') then Text:= Copy(Text, 2, Length(Text) - 2);
  Text      := Text + ';';
  GroupStart:= 1;
  NamesEnd  := 0;
  Depth     := 0;
  for var I: Integer:= 1 to Length(Text) do
    if (Text[I] = ';') and (Depth = 0) then
    begin
      var Names: string:= Copy(Text, GroupStart, (if NamesEnd > 0 then NamesEnd else I) - GroupStart);
      for var Tok: string in LowerCase(Names).Split([',', ' ', '<', '>'], TStringSplitOptions.ExcludeEmpty) do
        if Tok = ALc then Exit(True);
      GroupStart:= I + 1;
      NamesEnd  := 0;
    end
    else if Text[I] = '<' then Inc(Depth)
    else if Text[I] = '>' then Dec(Depth)
    else if (Text[I] = ':') and (Depth = 0) and (NamesEnd = 0) then NamesEnd:= I;
end;

{ 1.43 (recv2): [Unit.]Name[<args>], and nothing an array, a pointer, a `set of`, a
  subrange, `string[n]` or a typed-var initializer can be: a blank only follows a comma. }
function IsPlainTypeRef(const AText: string): Boolean;
begin
  Result:= (AText <> '') and IsIdentStart(AText[1]);
  for var I: Integer:= 1 to Length(AText) do
  begin
    var BlankAfterComma: Boolean:= (AText[I] = ' ') and (I > 1) and (AText[I - 1] = ',');
    Result:= Result and (IsIdentPart(AText[I]) or CharInSet(AText[I], ['.', '<', '>', ',']) or BlankAfterComma);
  end;
end;

{ 1.43 (recv2): `Name in Ident do` at ADecl, a for-in over a bare identifier. }
function ParseForInIdent(ALines: TStringList; const ADecl: TSymbol; out AIdent: string; out ALine, ACol: Integer): Boolean;
const
  COLLECTION_TOK = 2; // name, in, Ident, do
var
  Toks: TArray<TCodeTok>;
begin
  AIdent:= '';
  ALine := 0;
  ACol  := 0;
  Toks  := CodeTokens(ALines, ADecl.StartLine, ADecl.StartCol, Min(ADecl.StartLine + 1, ALines.Count), MaxInt);
  Result:= (Length(Toks) > COLLECTION_TOK + 1) and (Toks[0].Text = LowerCase(ADecl.Name)) and (Toks[1].Text = 'in')
    and IsIdentStart(Toks[COLLECTION_TOK].Text[1]) and (Toks[COLLECTION_TOK + 1].Text = 'do');
  if not Result then Exit;
  AIdent:= Toks[COLLECTION_TOK].Text;
  ALine := Toks[COLLECTION_TOK].Line;
  ACol  := Toks[COLLECTION_TOK].Col;
end;

{ 1.43 (recv2): `Name := Ident[one subscript]` at ADecl, then the statement's end. A comma
  at the group's own depth is a second dimension, whichever way it is read. }
function ParseIndexInit(ALines: TStringList; const ADecl: TSymbol; out AIdent: string; out ALine, ACol: Integer): Boolean;
const
  MAX_INIT_LINES = 16;
  IDENT_TOK = 2;     // name, :=, Ident, [
var
  Toks : TArray<TCodeTok>;
  I    : Integer         ;
  Depth: Integer         ;
begin
  Result:= False;
  AIdent:= '';
  ALine := 0;
  ACol  := 0;
  Toks  := CodeTokens(ALines, ADecl.StartLine, ADecl.StartCol, Min(ADecl.StartLine + MAX_INIT_LINES, ALines.Count), MaxInt);
  if (Length(Toks) <= IDENT_TOK + 1) or (Toks[0].Text <> LowerCase(ADecl.Name)) or (Toks[1].Text <> ':=') then Exit;
  if (not IsIdentStart(Toks[IDENT_TOK].Text[1])) or (Toks[IDENT_TOK + 1].Text <> '[') then Exit;
  I    := IDENT_TOK + 1;
  Depth:= 0;
  repeat
    if (Toks[I].Text = '[') or (Toks[I].Text = '(') then Inc(Depth)
    else if (Toks[I].Text = ']') or (Toks[I].Text = ')') then Dec(Depth)
    else if (Toks[I].Text = ',') and (Depth = 1) then Exit;
    Inc(I);
  until (Depth = 0) or (I > High(Toks));
  if (Depth <> 0) or (I > High(Toks)) or not INLINE_INIT_END.Contains('|' + Toks[I].Text + '|') then Exit;
  AIdent:= Toks[IDENT_TOK].Text;
  ALine := Toks[IDENT_TOK].Line;
  ACol  := Toks[IDENT_TOK].Col;
  Result:= True;
end;

{ 1.43 (recv2): `Name := Value as [Unit.]TType[<args>]` at ADecl, then the statement's end.
  `as` binds tighter than `+` and as tight as `*`, so any operator outside a group before it
  means the cast is not the whole expression: only a selector chain may stand there. }
function ParseAsInit(ALines: TStringList; const ADecl: TSymbol; out AType: string): Boolean;
const
  MAX_INIT_LINES = 16;
  VALUE_TOK = 2;     // name, :=, value...
  WORD_OPS = '|not|and|or|xor|div|mod|shl|shr|in|is|inherited|nil|';
var
  Toks : TArray<TCodeTok>;
  I    : Integer         ;
  Depth: Integer         ;
begin
  Result:= False;
  AType := '';
  Toks  := CodeTokens(ALines, ADecl.StartLine, ADecl.StartCol, Min(ADecl.StartLine + MAX_INIT_LINES, ALines.Count), MaxInt);
  if (Length(Toks) <= VALUE_TOK) or (Toks[0].Text <> LowerCase(ADecl.Name)) or (Toks[1].Text <> ':=') then Exit;
  I    := VALUE_TOK;
  Depth:= 0;
  while (I <= High(Toks)) and ((Depth > 0) or (Toks[I].Text <> 'as')) do
  begin
    var Tok: string:= Toks[I].Text;
    var Grouping: Boolean:= CharInSet(Tok[1], ['(', '[', ')', ']']);
    if (Tok = '(') or (Tok = '[') then Inc(Depth)
    else if (Tok = ')') or (Tok = ']') then Dec(Depth);
    var Selector: Boolean:= (IsIdentStart(Tok[1]) and not WORD_OPS.Contains('|' + Tok + '|')) or (Tok = '.') or (Tok = '^');
    if (Depth < 0) or ((Depth = 0) and not (Grouping or Selector)) then Exit;
    Inc(I);
  end;
  if (I = VALUE_TOK) or (I >= High(Toks)) then Exit;
  Inc(I);
  var Parts: TArray<string>:= [];
  var Generic: Integer:= 0;
  while (I <= High(Toks)) and ((Generic > 0) or not INLINE_INIT_END.Contains('|' + Toks[I].Text + '|')) do
  begin
    { Two names in a row are a second operator, Y as A as B. }
    if (Generic = 0) and IsIdentStart(Toks[I].Text[1]) and (Length(Parts) > 0) and (Parts[High(Parts)] <> '.') then Exit;
    if Toks[I].Text = '<' then Inc(Generic)
    else if Toks[I].Text = '>' then Dec(Generic);
    Parts:= Parts + [Copy(ALines[Toks[I].Line - 1], Toks[I].Col, Length(Toks[I].Text))];
    Inc(I);
  end;
  if I > High(Toks) then Exit;
  AType := string.Join('', Parts);
  Result:= AType <> '';
end;

function TCallResolver.ScopeNamesGeneric(AScopeId: Int64; const ALc: string): Boolean;
begin
  Result:= False;
  var Cur: Int64:= AScopeId;
  var Depth: Integer:= 0;
  while (Cur > 0) and (Depth < MAX_LEXICAL_DEPTH) do
  begin
    Inc(Depth);
    var S: TSymbol:= SymbolById(Cur);
    if NamesGenericParam(S.GenericParams, ALc) then Exit(True);
    Cur:= S.ParentId;
  end;
end;

function TCallResolver.TypeTextSameAt(const AText: string; ADeclFile, ADeclScope, ASiteFile, ASiteScope: Int64): Boolean;
begin
  Result:= IsPlainTypeRef(AText);
  if not Result then Exit;
  for var Name: string in AText.Split(['<', '>', ',', ' '], TStringSplitOptions.ExcludeEmpty) do
  begin
    var Lc: string:= LowerCase(Name);
    if ScopeNamesGeneric(ADeclScope, Lc) or ScopeNamesGeneric(ASiteScope, Lc) then Exit(False);
    var AtSite: Int64:= ResolveTypeNameToSymbol(Name, ASiteFile);
    if AtSite <> ResolveTypeNameToSymbol(Name, ADeclFile) then Exit(False);
    if (AtSite = 0) and FNameToCands.ContainsKey(Lc.Substring(Lc.LastDelimiter('.') + 1)) then Exit(False);
  end;
end;

function TCallResolver.ValueDeclaredText(const ASite: TReference; const AName: string; AIterating: Boolean;  // dl:ok too-many-exit-points@7b27 -- REVIEWED 2026-11-05: each exit is one independent decline (with member, uncovered local, local const, non-value member, outer class, library ancestor); a found flag would only hide them.
  out ADecl: TSymbol): string;
var
  Handled : Boolean       ;
  Declared: Boolean       ;
  ClassId : Int64         ;
  L       : TList<TSymbol>;
begin
  Result:= '';
  ADecl := Default(TSymbol);
  var Saved: TWithScopeStats:= FWith.Stats;
  TypeReceiverThroughWith(ASite, AName, Handled);
  FWith.Stats:= Saved;
  if Handled then Exit;
  var Lc: string:= LowerCase(AName);
  ADecl:= LocalInScopeAt(ASite, AName, Declared);
  if ADecl.Id > 0 then Exit(Trim(LocalTypeText(ADecl)));
  if Declared then Exit;
  { A local const or type: a name the routine declares that no local symbol answered. }
  var Scope: TSymbol:= SymbolById(ASite.EnclosingSymbolId);
  while (Scope.Id > 0) and (Scope.Kind in METHOD_KINDS) do
  begin
    if LocalDeclNamesOf(Scope.Id, ASite.FileId).Contains('|' + Lc + '|') then Exit;
    Scope:= SymbolById(Scope.ParentId);
  end;
  EnclosingClassChainDeclares(ASite.EnclosingSymbolId, '', ClassId);
  if ClassId > 0 then
  begin
    ADecl:= NearestClassMember(ClassId, AName);
    if ADecl.Id > 0 then
      Exit(if (ADecl.Kind = skField) or (AIterating and (ADecl.Kind = skProperty)) then Trim(ADecl.Signature) else '');
    { Nothing on the project chain: an outer class or a library ancestor may still declare it. }
    var Outer: TSymbol:= SymbolById(SymbolById(ClassId).ParentId);
    if (Outer.Id > 0) and (Outer.Kind in TYPE_KINDS) then Exit;
    for var Anc: TTypeAncestor in AncestorsOf(ClassId) do
      if not Anc.Resolved then Exit;
  end;
  if FNameToRoutines.ContainsKey(Lc) or FNameToCands.ContainsKey(Lc) or not FNameToUnitValues.TryGetValue(Lc, L) then Exit;
  var Hits: Integer:= 0;
  for var S: TSymbol in L do
    if DeclInRefUnit(S.FileId, ASite.FileId) or (SameText(S.Section, 'interface') and CandInScope(ASite.FileId, S.FileId)) then
    begin
      Inc(Hits);
      ADecl:= S;
    end;
  if (Hits = 1) and (ADecl.Kind = skVarDecl) then Result:= Trim(ADecl.Signature);
end;

function TCallResolver.ValueElementTypeText(const ASite: TReference; const AName: string; AIterating: Boolean): string;
var
  Decl: TSymbol;
begin
  Result:= ValueDeclaredText(ASite, AName, AIterating, Decl);
  if Result = '' then Exit;
  var Declared: string:= Result;
  Result:= CollectionElementOfText(Declared, Decl.FileId, Decl.ParentId, ASite.FileId, ASite.EnclosingSymbolId);
  { 1.52 BK-TAILS-ENG (HBFIX gap): `X[K]` on a TDictionary / TObjectDictionary / Spring IDictionary
    subscripts to its VALUE type -- iterating one yields pairs, so only the subscript path asks. }
  if (Result = '') and not AIterating then
  begin
    var Element: string:= LibraryIndexedElementText(Declared, Decl.FileId);
    if (Element <> '') and TypeTextSameAt(Element, Decl.FileId, Decl.ParentId, ASite.FileId, ASite.EnclosingSymbolId) then
      Result:= Element;
  end;
  { 1.52 TAILS-ENG2: the project's OWN class with a default indexer (generic or not). }
  if (Result = '') and not AIterating then
  begin
    var ElemFile, ElemScope: Int64;
    var Element: string:= OwnIndexedElementText(Declared, Decl.FileId, Decl.ParentId, ElemFile, ElemScope);
    if (Element <> '') and TypeTextSameAt(Element, ElemFile, ElemScope, ASite.FileId, ASite.EnclosingSymbolId) then
      Result:= Element;
  end;
end;

{ 1.52.3 EXT-RES-TAILS: AText's type arguments split at depth-0 commas (nil for ''). }
function SplitTypeArgList(const AText: string): TArray<string>;
var
  Depth: Integer;
begin
  Result:= nil;
  if Trim(AText) = '' then Exit;
  var From: Integer:= 0;
  Depth:= 0;
  for var I: Integer:= 0 to Length(AText) - 1 do
    if AText.Chars[I] = '<' then Inc(Depth)
    else if AText.Chars[I] = '>' then Dec(Depth)
    else if (AText.Chars[I] = ',') and (Depth = 0) then
    begin
      Result:= Result + [Trim(AText.Substring(From, I - From))];
      From:= I + 1;
    end;
  Result:= Result + [Trim(AText.Substring(From))];
end;

{ 1.52.3 EXT-RES-TAILS: True when AText names one of AParams anywhere (`T`, `TList<T>`). }
function TypeTextNamesParam(const AText: string; const AParams: TArray<string>): Boolean;
begin
  Result:= False;
  for var Part: string in AText.Split(['<', '>', ',', ' ', '.'], TStringSplitOptions.ExcludeEmpty) do
    for var Prm: string in AParams do
      if SameText(Part, Prm) then Exit(True);
end;

function TCallResolver.OwnIndexedElementText(const AText: string; ADeclFile, ADeclScope: Int64; out AFile, AScope: Int64): string;
begin
  Result:= '';
  AFile := 0;
  AScope:= 0;
  var Text: string:= Trim(AText);
  var Open: Integer:= Text.IndexOf('<');
  var Head: string:= if Open > 0 then Trim(Text.Substring(0, Open)) else Text;
  var BadShape: Boolean:= (Open = 0) or ((Open > 0) and not Text.EndsWith('>'));
  if BadShape or not IsPlainTypeRef(Head) or Head.Contains('<') or ScopeNamesGeneric(ADeclScope, LowerCase(Head)) then Exit;
  var Args: TArray<string>:= if Open > 0 then SplitTypeArgList(Text.Substring(Open + 1, Length(Text) - Open - 2)) else nil;
  Result:= OwnTypeIndexedElement(SymbolById(ResolveTypeNameToSymbol(Head, ADeclFile, Open > 0)), Args, ADeclFile, ADeclScope, AFile, AScope);
end;

{ 1.69 E-RENAME-RESIDUE: one heritage edge's arguments carried up (OwnTypeIndexedElement, LibraryAncestorInstance):
  an argument that IS one of AParams passes the matching AArgs entry (APassed), one that names none is written in
  the declaring type. False when an argument WRAPS a parameter (`TList<T>`) or the edge mixes the two kinds. }
function HeritageArgsUp(const ATypeArgs: string; const AParams, AArgs: TArray<string>; out AUp: TArray<string>;
  out APassed: Boolean): Boolean;
begin
  AUp    := nil;
  APassed:= False;
  var Written: Boolean:= False;
  for var A: string in SplitTypeArgList(ATypeArgs) do
  begin
    var Ix: Integer:= -1;
    for var I: Integer:= 0 to High(AParams) do
      if SameText(A, AParams[I]) then Ix:= I;
    if Ix > High(AArgs) then Ix:= -1;
    if Ix >= 0 then
    begin
      AUp    := AUp + [AArgs[Ix]];
      APassed:= True;
    end
    else if TypeTextNamesParam(A, AParams) then Exit(False)
    else
    begin
      AUp    := AUp + [A];
      Written:= True;
    end;
  end;
  Result:= not (APassed and Written);
end;

function TCallResolver.OwnTypeIndexedElement(const AOwner: TSymbol; const AArgs: TArray<string>; AArgFile, AArgScope: Int64;  // dl:ok too-many-exit-points@0a32 -- REVIEWED 2026-12-15 v169 INT-ROLL6: each of the 10 exits is one independent decline or one found element (own property, parameter argument, library ancestor); a found flag would only hide them
  out AFile, AScope: Int64): string;
const
  MAX_ANCESTOR_HOPS = 8; // a class-parent chain longer than this declines
begin
  Result:= '';
  AFile := 0;
  AScope:= 0;
  var Owner: TSymbol:= AOwner;
  var Args: TArray<string>:= AArgs;
  var ArgFile: Int64:= AArgFile;
  var ArgScope: Int64:= AArgScope;
  for var Hop: Integer:= 0 to MAX_ANCESTOR_HOPS do
  begin
    if (Owner.Id <= 0) or (Owner.Kind not in TYPE_KINDS) then Exit;
    var Params: TArray<string>:= GenericParamNames(Owner.GenericParams);
    if Length(Params) <> Length(Args) then Exit;
    { the default indexed property this type declares itself }
    var Prop: TSymbol:= Default(TSymbol);
    var Kids: TList<TSymbol>:= ChildrenOf(Owner.Id);
    if Kids <> nil then
      for var P: TSymbol in Kids do
        if (P.Kind = skProperty) and SameText(P.Directives, PROPERTY_INDEXED_DIRECTIVE + ' ' + PROPERTY_DEFAULT_DIRECTIVE) then
        begin
          Prop:= P;
          Break;
        end;
    if Prop.Id > 0 then
    begin
      var PropType: string:= Trim(Prop.Signature);
      for var I: Integer:= 0 to High(Params) do
        if SameText(PropType, Params[I]) then
        begin
          AFile := ArgFile;
          AScope:= ArgScope;
          Exit(Args[I]);
        end;
      { a property type that wraps a parameter (TList<V>) is not substituted }
      if TypeTextNamesParam(PropType, Params) then Exit;
      AFile := Prop.FileId;
      AScope:= Prop.ParentId;
      Exit(PropType);
    end;
    { 1.52.3 EXT-RES-TAILS: none here -- climb to the class parent (the first heritage entry), carrying
      the arguments: an edge argument that IS one of Owner's parameters passes the matching argument
      up (still written at ArgFile); one that names no parameter is written in Owner's declaration. }
    var Ancs: TArray<TTypeAncestor>:= AncestorsOf(Owner.Id);
    if Length(Ancs) = 0 then Exit;
    var Anc: TTypeAncestor:= Ancs[0];
    var Up: TArray<string>;
    var Passed: Boolean;
    if not HeritageArgsUp(Anc.TypeArgs, Params, Args, Up, Passed) then Exit;
    if not Passed then
    begin
      ArgFile := Owner.FileId;
      ArgScope:= Owner.Id;
    end;
    if not Anc.Resolved then
    begin
      { a library ancestor: TList<E> / TObjectList<E> / TDictionary<K, V> / Spring IList / IDictionary }
      if (Length(Up) = 0) or Anc.Name.Contains('.') then Exit;
      var Element: string:= LibraryIndexedElementText(Anc.Name + '<' + string.Join(', ', Up) + '>', Owner.FileId);
      if Element = '' then Exit;
      AFile := ArgFile;
      AScope:= ArgScope;
      Exit(Element);
    end;
    Owner:= SymbolById(Anc.SymbolId);
    Args := Up;
  end;
end;

function TCallResolver.LibraryAncestorInstance(AOwner: Int64; out AFile, AScope: Int64): string;  // dl:ok too-many-exit-points@b496 -- REVIEWED 2026-12-13 E-RENAME-RESIDUE: one decline per unprovable hop, as OwnTypeIndexedElement
const
  MAX_ANCESTOR_HOPS = 8; // a class-parent chain longer than this declines
begin
  Result:= '';
  AFile := 0;
  AScope:= 0;
  var Owner: TSymbol:= SymbolById(AOwner);
  var Args: TArray<string>:= nil;
  var ArgFile : Int64:= Owner.FileId;
  var ArgScope: Int64:= Owner.Id;
  for var Hop: Integer:= 0 to MAX_ANCESTOR_HOPS do
  begin
    if (Owner.Id <= 0) or (Owner.Kind not in TYPE_KINDS) then Exit;
    var Params: TArray<string>:= GenericParamNames(Owner.GenericParams);
    if Length(Params) <> Length(Args) then Exit;
    var Ancs: TArray<TTypeAncestor>:= AncestorsOf(Owner.Id);
    if Length(Ancs) = 0 then Exit;
    var Anc: TTypeAncestor:= Ancs[0];
    var Up: TArray<string>;
    var Passed: Boolean;
    if not HeritageArgsUp(Anc.TypeArgs, Params, Args, Up, Passed) then Exit;
    if not Passed then
    begin
      ArgFile := Owner.FileId;
      ArgScope:= Owner.Id;
    end;
    if not Anc.Resolved then
    begin
      if (Length(Up) = 0) or Anc.Name.Contains('.') then Exit;
      AFile := ArgFile;
      AScope:= ArgScope;
      Exit(Anc.Name + '<' + string.Join(', ', Up) + '>');
    end;
    Owner:= SymbolById(Anc.SymbolId);
    Args := Up;
  end;
end;

function TCallResolver.GenericCallStep(const ACallRef: TReference; AOwnerType: Int64;  // dl:ok too-many-exit-points@6c88 -- REVIEWED 2026-12-13 E-RENAME-RESIDUE: one decline per unprovable step (segment shape, no owner text, no answer, site disagrees)
  const AOwnerText: TRcvTypeText; const ASeg: string; out AText: string): Int64;

  { The call's arguments split at depth-0 commas (parens, brackets and quotes nest). }
  function SplitCallArgs(const AList: string): TArray<string>;
  begin
    Result:= [];
    if Trim(AList) = '' then Exit;
    var Depth: Integer:= 0;
    var Quote: Boolean:= False;
    var From : Integer:= 1;
    for var I: Integer:= 1 to Length(AList) do
      if AList[I] = '''' then Quote:= not Quote
      else if Quote then Continue
      else if CharInSet(AList[I], ['(', '[']) then Inc(Depth)
      else if CharInSet(AList[I], [')', ']']) then Dec(Depth)
      else if (AList[I] = ',') and (Depth = 0) then
      begin
        Result:= Result + [Trim(Copy(AList, From, I - From))];
        From  := I + 1;
      end;
    Result:= Result + [Trim(Copy(AList, From, MaxInt))];
  end;

  { An argument's type text: ARG_KIND_NUM / ARG_KIND_STR for a literal, the declared type name of an
    identifier chain, '' otherwise. }
  function ArgTypeText(const AArg: string): string;
  begin
    Result:= '';
    if AArg = '' then Exit;
    var First: Char:= AArg[1];
    if CharInSet(First, ['0'..'9', '$']) or ((First = '-') and (Length(AArg) > 1) and CharInSet(AArg[2], ['0'..'9'])) then
    begin
      for var C: Char in Copy(AArg, 2, MaxInt) do
        if not CharInSet(C, ['0'..'9', 'A'..'F', 'a'..'f', '.', '+', '-']) then Exit;
      Exit(ARG_KIND_NUM);
    end;
    if CharInSet(First, ['''', '#']) then Exit(ARG_KIND_STR);
    if not IsIdentChain(AArg.Split(['.'])) then Exit;
    var T: TRcvTypeText;
    var Id: Int64:= TypeReceiver(ACallRef, AArg, T);
    Result:= if Id > 0 then SymbolById(Id).Name else if T.Pending = '' then T.Text else '';
  end;

var
  Matches: TList<TSymbol>;
begin
  Result:= 0;
  AText := '';
  { Name [<explicit>] [(args)] }
  var P: Integer:= 1;
  while (P <= Length(ASeg)) and IsIdentPart(ASeg[P]) do Inc(P);
  if (P = 1) or not IsIdentStart(ASeg[1]) then Exit;
  var Name    : string:= Copy(ASeg, 1, P - 1);
  var Rest    : string:= Trim(Copy(ASeg, P, MaxInt));
  var Explicit: TArray<string>:= nil;
  if Rest.StartsWith('<') then
  begin
    var Depth: Integer:= 0;
    var Close: Integer:= 0;
    for var I: Integer:= 1 to Length(Rest) do
    begin
      if Rest[I] = '<' then Inc(Depth)
      else if Rest[I] = '>' then Dec(Depth);
      if (Depth = 0) and (Close = 0) then Close:= I;
    end;
    if Close = 0 then Exit;
    Explicit:= SplitTypeArgList(Copy(Rest, 2, Close - 2));
    Rest    := Trim(Copy(Rest, Close + 1, MaxInt));
  end;
  var IsCall: Boolean:= Rest <> '';
  if IsCall and not (Rest.StartsWith('(') and Rest.EndsWith(')') and IsOneParenGroup(Rest)) then Exit;
  var ArgTypes: TArray<string>:= [];
  for var A: string in SplitCallArgs(Copy(Rest, 2, Length(Rest) - 2)) do
    ArgTypes:= ArgTypes + [ArgTypeText(A)];
  var Indexed: Boolean;
  var Sub    : string:= '';
  var SubFile: Int64 := ACallRef.FileId;
  if AOwnerType > 0 then
  begin
    Matches:= TList<TSymbol>.Create;
    try
      AddMethodsOnTypeChain(AOwnerType, Name, Matches);
      if Matches.Count > 0 then
      begin
        { a project generic METHOD: only a result that IS one of its own parameters (bound at the site) }
        for var M: TSymbol in Matches do
        begin
          var MP: TArray<string>:= GenericParamNames(M.GenericParams);
          var Bare: Boolean:= False;
          for var N: string in MP do
            Bare:= Bare or SameText(Trim(SignatureReturnType(M.Signature)), N);
          if not Bare then Exit;
        end;
        var Owner: TSymbol:= SymbolById(Matches[0].ParentId);
        var OwnerParams: TArray<string>:= GenericParamNames(Owner.GenericParams);
        var Blank: TArray<string>;
        SetLength(Blank, Length(OwnerParams));
        Sub:= SelectGenericResult(Matches.ToArray, OwnerParams, Blank, Explicit, IsCall, ArgTypes, Indexed);
      end
      else if Length(FExtraStores) > 0 then
      begin
        var AncFile, AncScope: Int64;
        var Inst: string:= LibraryAncestorInstance(AOwnerType, AncFile, AncScope);
        if Inst <> '' then
        begin
          Sub    := FOracle.GenericMemberText(Inst, Name, FileUsesUnits(AncFile), IsCall, ArgTypes, Explicit, Indexed);
          SubFile:= AncFile;
        end;
      end;
    finally
      Matches.Free;
    end;
  end
  else if (Length(FExtraStores) > 0) and (AOwnerText.Text <> '') and (AOwnerText.Pending = '') and (AOwnerText.Head = '') then
  begin
    SubFile:= if AOwnerText.DeclFile > 0 then AOwnerText.DeclFile else ACallRef.FileId;
    Sub    := FOracle.GenericMemberText(AOwnerText.Text + AOwnerText.Args, Name, FileUsesUnits(SubFile), IsCall,
                ArgTypes, Explicit, Indexed);
  end;
  if Sub = '' then Exit;
  { the text mixes arguments written where the owner was declared and at the site: both must mean one type }
  var IdA: Int64:= ResolveTypeNameToSymbol(Sub, SubFile);
  var IdB: Int64:= if SubFile = ACallRef.FileId then IdA else ResolveTypeNameToSymbol(Sub, ACallRef.FileId);
  if IdA <> IdB then Exit;
  AText := Sub;
  Result:= DerefPointerAlias(IdA);
end;

function TCallResolver.ProjectDeclaresTypeName(const ALc: string): Boolean;
var
  Cands: TList<TSymbol>;
begin
  Result:= False;
  if not FNameToCands.TryGetValue(ALc, Cands) then Exit;
  for var S: TSymbol in Cands do
    if not FCopyFiles.ContainsKey(S.FileId) then Exit(True);
end;

procedure TCallResolver.DropCopiesBesideOwn(AMatches: TList<TSymbol>; AFrom: Integer);
begin
  if FCopyFiles.Count = 0 then Exit;
  var HasOwn: Boolean:= False;
  for var I: Integer:= AFrom to AMatches.Count - 1 do
    HasOwn:= HasOwn or not FCopyFiles.ContainsKey(AMatches[I].FileId);
  if not HasOwn then Exit;
  for var I: Integer:= AMatches.Count - 1 downto AFrom do
    if FCopyFiles.ContainsKey(AMatches[I].FileId) then AMatches.Delete(I);
end;

function TCallResolver.CopyArityMismatch(const ACand: TSymbol; ASiteGeneric: Integer): Boolean;
begin
  if (ASiteGeneric < 0) or not FCopyFiles.ContainsKey(ACand.FileId) then Exit(False);
  Result:= (Trim(SymbolById(ACand.Id).GenericParams) <> '') <> (ASiteGeneric = 1);
end;

function TCallResolver.SharedResultOverload(ATypeId: Int64; const AName: string): Int64;
var
  Matches: TList<TSymbol>;
begin
  Result := 0;
  Matches:= TList<TSymbol>.Create;
  try
    AddMethodsOnTypeChain(ATypeId, AName, Matches);
    if Matches.Count = 0 then Exit;
    var Ret: string:= LowerCase(NormalizeTypeLeaf(SignatureReturnType(Matches[0].Signature)));
    if Ret = '' then Exit;
    for var S: TSymbol in Matches do
      if LowerCase(NormalizeTypeLeaf(SignatureReturnType(S.Signature))) <> Ret then Exit;
    Result:= Matches[0].Id;
  finally
    Matches.Free;
  end;
end;

function TCallResolver.DefaultIndexedProperty(ATypeId: Int64): Int64;

  { the `indexed default` property AId itself declares, or 0 }
  function OwnDefault(AId: Int64): Int64;
  begin
    Result:= 0;
    var Kids: TList<TSymbol>:= ChildrenOf(AId);
    if Kids = nil then Exit;
    for var P: TSymbol in Kids do
      if (P.Kind = skProperty) and SameText(P.Directives, PROPERTY_INDEXED_DIRECTIVE + ' ' + PROPERTY_DEFAULT_DIRECTIVE) then Exit(P.Id);
  end;

begin
  if ATypeId <= 0 then Exit(0);
  Result:= OwnDefault(ATypeId);
  for var A: TTypeAncestor in AncestorsOf(ATypeId) do
    if (Result = 0) and A.Resolved and (A.SymbolId > 0) then Result:= OwnDefault(A.SymbolId);
end;

function TCallResolver.LibraryListElementText(const AText: string; AFileId: Int64): string;
var
  Depth: Integer;
begin
  Result:= '';
  var Open: Integer:= AText.IndexOf('<');
  if (Open <= 0) or not AText.EndsWith('>') then Exit;
  var Head: string:= LowerCase(AText.Substring(0, Open));
  var IsSystem: Boolean:= (Head = 'tlist') or (Head = 'tobjectlist');
  if not (IsSystem or (Head = 'ilist') or (Head = 'ireadonlylist')) or ProjectDeclaresTypeName(Head) then Exit;
  var UsesUnit: Boolean:= False;
  for var U: string in FileUsesUnits(AFileId) do
    UsesUnit:= UsesUnit or (if IsSystem then (U = 'system.generics.collections') or (U = 'generics.collections') else U = 'spring.collections');
  if not UsesUnit then Exit;
  var Arg: string:= AText.Substring(Open + 1, Length(AText) - Open - 2);
  Depth:= 0;
  for var C: Char in Arg do
    if C = '<' then Inc(Depth)
    else if C = '>' then Dec(Depth)
    else if (C = ',') and (Depth = 0) then Exit;
  Result:= Trim(Arg);
end;

function TCallResolver.LibraryIndexedElementText(const AText: string; AFileId: Int64): string;

  { The name-listed dictionaries: TDictionary / TObjectDictionary / Spring IDictionary / IReadOnlyDictionary<K, V> -> V. }
  function DictionaryValue: string;
  var
    Depth: Integer;
    Comma: Integer;
  begin
    Result:= '';
    var Open: Integer:= AText.IndexOf('<');
    if (Open <= 0) or not AText.EndsWith('>') then Exit;
    var Head: string:= LowerCase(AText.Substring(0, Open));
    var IsSystem: Boolean:= (Head = 'tdictionary') or (Head = 'tobjectdictionary');
    { 149-RB1 (146 b3): Spring's IReadOnlyDictionary<K, V> subscripts to V like IDictionary. }
    if not (IsSystem or (Head = 'idictionary') or (Head = 'ireadonlydictionary')) or ProjectDeclaresTypeName(Head) then Exit;
    var UsesUnit: Boolean:= False;
    for var U: string in FileUsesUnits(AFileId) do
      UsesUnit:= UsesUnit or (if IsSystem then (U = 'system.generics.collections') or (U = 'generics.collections') else U = 'spring.collections');
    if not UsesUnit then Exit;
    Depth:= 0;
    Comma:= -1;
    for var I: Integer:= Open + 1 to Length(AText) - 2 do
      if AText.Chars[I] = '<' then Inc(Depth)
      else if AText.Chars[I] = '>' then Dec(Depth)
      else if (AText.Chars[I] = ',') and (Depth = 0) then
      begin
        if Comma >= 0 then Exit;
        Comma:= I;
      end;
    if Comma >= 0 then Result:= Trim(AText.Substring(Comma + 1, Length(AText) - Comma - 2));
  end;

begin
  Result:= LibraryListElementText(AText, AFileId);
  if Result = '' then Result:= DictionaryValue;
  { 1.69 E-RENAME-RESIDUE: any other LIBRARY generic -- its default indexed property typed by a parameter,
    declared on it or a library ancestor, takes the matching argument (the oracle substitutes). A head the
    project declares is the project's (OwnIndexedElementText). }
  var Open: Integer:= AText.IndexOf('<');
  if (Result = '') and (Open > 0) and (Length(FExtraStores) > 0)
     and not ProjectDeclaresTypeName(LowerCase(Trim(AText.Substring(0, Open)))) then
  begin
    var Indexed: Boolean;
    Result:= FOracle.GenericMemberText(AText, '', FileUsesUnits(AFileId), False, nil, nil, Indexed);
  end;
end;

function TCallResolver.CollectionElementOfText(const AText: string; ADeclFile, ADeclScope, ASiteFile, ASiteScope: Int64): string;
const
  MAX_ALIAS_HOPS = 4; // the bound TypeOfSelectorChain walks aliases to
begin
  Result:= '';
  var Text: string:= AText;
  var FromFile: Int64:= ADeclFile;
  var FromScope: Int64:= ADeclScope;
  var Element: string:= ArrayElementTypeText(Text);
  if Element = '' then Element:= LibraryListElementText(Text, FromFile);
  if (Element = '') and (Length(FExtraStores) > 0) and IsPlainTypeRef(Copy(Text, 1, Pos('<', Text) - 1))
     and not ProjectDeclaresTypeName(LowerCase(Trim(Copy(Text, 1, Pos('<', Text) - 1)))) then
  begin
    { 1.69 E-RENAME-RESIDUE round 2 (W3): any other LIBRARY generic -- what `for .. in` enumerates is its
      GetEnumerator's Current, both with the arguments substituted (`TDictionary<string, TItem>` ->
      `TEnumerator<TPair<string, TItem>>` -> `TPair<string, TItem>`) }
    var Ix: Boolean;
    var InUses: TArray<string>:= FileUsesUnits(FromFile);
    var Enum: string:= FOracle.GenericMemberText(Text, 'GetEnumerator', InUses, False, nil, nil, Ix);
    if Enum <> '' then Element:= FOracle.GenericMemberText(Enum, 'Current', InUses, False, nil, nil, Ix);
  end;
  var Hop: Integer:= 0;
  while (Element = '') and (Hop < MAX_ALIAS_HOPS) do
  begin
    Inc(Hop);
    if (not IsPlainTypeRef(Text)) or Text.Contains('<') or ScopeNamesGeneric(FromScope, LowerCase(Text)) then Exit;
    var Alias: TSymbol:= SymbolById(ResolveTypeNameToSymbol(Text, FromFile));
    if (Alias.Kind <> skTypeAlias) or (Alias.GenericParams <> '') then Exit;
    Text     := Trim(Alias.Signature);
    FromFile := Alias.FileId;
    FromScope:= Alias.ParentId;
    Element  := ArrayElementTypeText(Text);
    if Element = '' then Element:= LibraryListElementText(Text, FromFile);
  end;
  if TypeTextSameAt(Element, FromFile, FromScope, ASiteFile, ASiteScope) then Result:= Element;
end;

function TCallResolver.MemberResultText(AOwnerId: Int64; const AName: string; out AFile, AScope: Int64): string;
var
  Matches: TList<TSymbol>;
begin
  Result:= '';
  AFile := 0;
  AScope:= 0;
  Matches:= TList<TSymbol>.Create;
  try
    AddMethodsOnTypeChain(AOwnerId, AName, Matches);
    if Matches.Count = 1 then
    begin
      Result:= SignatureReturnType(Matches[0].Signature);
      AFile := Matches[0].FileId;
      AScope:= Matches[0].Id;
    end
    else if Matches.Count = 0 then
    begin
      var Member: TSymbol:= NearestClassMember(AOwnerId, AName);
      if Member.Kind in [skField, skProperty] then
      begin
        Result:= Trim(Member.Signature);
        AFile := Member.FileId;
        AScope:= Member.ParentId;
      end;
    end;
  finally
    Matches.Free;
  end;
end;

function TCallResolver.InitResultText(const ASite: TReference; const AHead, AChain, AMember: string; out AFile, AScope: Int64): string;
var
  Handled: Boolean;
begin
  Result:= '';
  AFile := 0;
  AScope:= 0;
  var Saved: TWithScopeStats:= FWith.Stats;
  TypeReceiverThroughWith(ASite, AHead, Handled);
  FWith.Stats:= Saved;
  if Handled then Exit;
  if AMember = '' then
    Result:= InitBareResultText(ASite, AHead, AFile, AScope)
  else if SameText(AChain, AHead) then
    Result:= InitMemberResultText(ASite, AHead, AMember, AFile, AScope);
end;

function TCallResolver.InitMemberResultText(const ASite: TReference; const AHead, AMember: string; out AFile, AScope: Int64): string;
var
  Decl: TSymbol;
begin
  Result:= '';
  AFile := 0;
  AScope:= 0;
  var Text: string:= ValueDeclaredText(ASite, AHead, True, Decl);
  if Text.Contains('<') or not TypeTextSameAt(Text, Decl.FileId, Decl.ParentId, ASite.FileId, ASite.EnclosingSymbolId) then Exit;
  var OwnerId: Int64:= DerefPointerAlias(ResolveTypeNameToSymbol(Text, ASite.FileId));
  if (OwnerId > 0) and (SymbolById(OwnerId).Kind in TYPE_KINDS) then
    Result:= MemberResultText(OwnerId, AMember, AFile, AScope);
end;

function TCallResolver.RoutineDeclaresName(const ASite: TReference; const AName: string): Boolean;
begin
  LocalInScopeAt(ASite, AName, Result);
  var Scope: TSymbol:= SymbolById(ASite.EnclosingSymbolId);
  while (not Result) and (Scope.Id > 0) and (Scope.Kind in METHOD_KINDS) do
  begin
    Result:= LocalDeclNamesOf(Scope.Id, ASite.FileId).Contains('|' + LowerCase(AName) + '|')
      or (FindChildOfKind(Scope.Id, AName, METHOD_KINDS).Id > 0);
    Scope := SymbolById(Scope.ParentId);
  end;
end;

function TCallResolver.InitBareResultText(const ASite: TReference; const AHead: string; out AFile, AScope: Int64): string;
var
  ClassId: Int64         ;
  L      : TList<TSymbol>;
begin
  Result:= '';
  AFile := 0;
  AScope:= 0;
  if RoutineDeclaresName(ASite, AHead) then Exit;
  EnclosingClassChainDeclares(ASite.EnclosingSymbolId, '', ClassId);
  if ClassId > 0 then
  begin
    if NearestClassMember(ClassId, AHead).Id > 0 then Exit(MemberResultText(ClassId, AHead, AFile, AScope));
    { Nothing on the project chain: an outer class or a library ancestor may still declare it. }
    var Outer: TSymbol:= SymbolById(SymbolById(ClassId).ParentId);
    var Hidden: Boolean:= (Outer.Id > 0) and (Outer.Kind in TYPE_KINDS);
    for var Anc: TTypeAncestor in AncestorsOf(ClassId) do
      Hidden:= Hidden or not Anc.Resolved;
    if Hidden then Exit;
  end;
  var Lc: string:= LowerCase(AHead);
  if FNameToCands.ContainsKey(Lc) or FNameToUnitValues.ContainsKey(Lc) or not FNameToRoutines.TryGetValue(Lc, L) then Exit;
  var Hit: TSymbol:= Default(TSymbol);
  var Hits: Integer:= 0;
  for var S: TSymbol in L do
    if DeclInRefUnit(S.FileId, ASite.FileId) or (SameText(S.Section, 'interface') and CandInScope(ASite.FileId, S.FileId)) then
    begin
      Inc(Hits);
      Hit:= S;
    end;
  if Hits = 1 then
  begin
    Result:= SignatureReturnType(Hit.Signature);
    AFile := Hit.FileId;
    AScope:= Hit.Id;
  end;
end;

{ 1.70 EXT170-B: `Name := Chain` (AForIn: `Name in Chain do`) at ADecl, where Chain is ONE selector chain -- an
  identifier, then `.Name`, `(..)`, `[..]` or `^` steps -- up to the end of the expression. Any operator, an
  if-expression, `as`, a generic argument list or a comment inside makes it False: the chain is then not the whole
  value. AExpr is the source text on one line, AHead its first identifier. }
function ParseChainInit(ALines: TStringList; const ADecl: TSymbol; AForIn: Boolean; out AExpr, AHead: string;
  out ALine, ACol: Integer): Boolean;
const
  MAX_INIT_LINES = 16;
  VALUE_TOK = 2;     // name, := or in, value...
  NOT_A_HEAD = '|if|not|inherited|nil|function|procedure|';
var
  Toks : TArray<TCodeTok>;
  Parts: TArray<string>  ;
begin
  Result:= False;
  AExpr := '';
  AHead := '';
  ALine := 0;
  ACol  := 0;
  Toks  := CodeTokens(ALines, ADecl.StartLine, ADecl.StartCol, Min(ADecl.StartLine + MAX_INIT_LINES, ALines.Count), MaxInt);
  if (Length(Toks) <= VALUE_TOK + 1) or (Toks[0].Text <> LowerCase(ADecl.Name)) or (Toks[1].Text <> (if AForIn then 'in' else ':='))
     or not IsIdentStart(Toks[VALUE_TOK].Text[1]) or NOT_A_HEAD.Contains('|' + Toks[VALUE_TOK].Text + '|') then Exit;
  var I: Integer:= VALUE_TOK + 1;
  var Depth: Integer:= 0;
  var AfterDot: Boolean:= False;
  var InChain: Boolean:= True;
  while InChain and (I <= High(Toks)) do
  begin
    var Tok: string:= Toks[I].Text;
    if (Tok = '(') or (Tok = '[') then Inc(Depth)
    else if (Tok = ')') or (Tok = ']') then Dec(Depth)
    else if Depth = 0 then
    begin
      InChain := if AfterDot then IsIdentStart(Tok[1]) else (Tok = '.') or (Tok = '^');
      AfterDot:= InChain and (Tok = '.');
    end;
    if Depth < 0 then Exit;
    if InChain then Inc(I);
  end;
  if InChain or (Depth <> 0) or (I > High(Toks)) then Exit;
  if not (if AForIn then Toks[I].Text = 'do' else INLINE_INIT_END.Contains('|' + Toks[I].Text + '|')) then Exit;
  for var Ln: Integer:= Toks[VALUE_TOK].Line to Toks[I].Line do
  begin
    var FromCol: Integer:= if Ln = Toks[VALUE_TOK].Line then Toks[VALUE_TOK].Col else 1;
    var ToCol: Integer:= if Ln = Toks[I].Line then Toks[I].Col else MaxInt;
    Parts:= Parts + [Trim(Copy(ALines[Ln - 1], FromCol, ToCol - FromCol))];
  end;
  AExpr := Trim(string.Join(' ', Parts));
  Result:= not (AExpr.Contains('//') or AExpr.Contains('{') or AExpr.Contains('(*') or AExpr.EndsWith('.'));
  AHead := Copy(ALines[Toks[VALUE_TOK].Line - 1], Toks[VALUE_TOK].Col, Length(Toks[VALUE_TOK].Text));
  ALine := Toks[VALUE_TOK].Line;
  ACol  := Toks[VALUE_TOK].Col;
end;

{ 1.70 EXT170-B: the last segment of a chain apart from what stands before it. False for one segment or an unbalanced text. }
function SplitLastSegment(const AExpr: string; out APrefix, ALast: string): Boolean;
var
  Segs    : TArray<string>;
  HasParen: Boolean       ;
begin
  APrefix:= '';
  ALast  := '';
  Result := SplitChainSegments(AExpr, Segs, HasParen) and (Length(Segs) >= 2);
  if not Result then Exit;
  ALast  := Segs[High(Segs)];
  APrefix:= string.Join('.', Segs, 0, High(Segs));
end;

{ 1.70 EXT170-B: `Name` or `Name(args)` -> the name, and whether it has an argument list; False for a subscript. }
function ReadMemberSegment(const ASeg: string; out AName: string; out AIsCall: Boolean): Boolean;
begin
  var P: Integer:= 1;
  while (P <= Length(ASeg)) and IsIdentPart(ASeg[P]) do Inc(P);
  AName:= Copy(ASeg, 1, P - 1);
  var Rest: string:= Trim(Copy(ASeg, P, MaxInt));
  AIsCall:= Rest <> '';
  Result := IsValidIdent(AName) and ((Rest = '') or IsOneParenGroup(Rest));
end;

function TCallResolver.ChainValueType(const ASite: TReference; const AExpr: string; out AText: TRcvTypeText): Int64;
begin
  var Dotted: Boolean:= AExpr.Contains('.') or AExpr.Contains('[') or AExpr.Contains('^');
  Result:= if Dotted and not AExpr.Contains('(') and not AExpr.StartsWith('Self.', True)
           then DerefPointerAlias(TypeOfSelectorChain(ASite, AExpr, AText)) else TypeReceiver(ASite, AExpr, AText);
  if AText.Pending <> '' then Result:= 0;
end;

function TCallResolver.ChainMemberText(AOwnerId: Int64; const AName: string; AIsCall: Boolean; out AFile, AScope: Int64): string;
var
  Matches: TList<TSymbol>;
begin
  Result:= '';
  AFile := 0;
  AScope:= 0;
  if (AOwnerId <= 0) or (SymbolById(AOwnerId).Kind not in TYPE_KINDS) then Exit;
  Matches:= TList<TSymbol>.Create;
  try
    AddMethodsOnTypeChain(AOwnerId, AName, Matches);
    if Matches.Count = 0 then
    begin
      if not AIsCall then Result:= MemberResultText(AOwnerId, AName, AFile, AScope);
      Exit;
    end;
    var Text: string:= SignatureReturnType(Matches[0].Signature);
    for var M: TSymbol in Matches do
      if (Matches.Count > 1) and ((M.GenericParams <> '') or (M.ParentId <> Matches[0].ParentId)
         or not SameText(SignatureReturnType(M.Signature), Text)) then Exit;
    Result:= Text;
    AFile := Matches[0].FileId;
    AScope:= Matches[0].Id;
  finally
    Matches.Free;
  end;
end;

function TCallResolver.ChainDeclaredText(const ASite: TReference; const AExpr: string; out AFile, AScope: Int64): string;
var
  Prefix: string      ;
  Last  : string      ;
  Name  : string      ;
  IsCall: Boolean     ;
  Txt   : TRcvTypeText;
begin
  Result:= '';
  AFile := 0;
  AScope:= 0;
  if SplitLastSegment(AExpr, Prefix, Last) and ReadMemberSegment(Last, Name, IsCall) then
  begin
    Result:= ChainMemberText(ChainValueType(ASite, Prefix, Txt), Name, IsCall, AFile, AScope);
    if (Result <> '') or IsCall then Exit;
  end;
  { a subscript or `^` at the end, or a member of a library generic: the selector walk }
  TypeOfSelectorChain(ASite, AExpr, Txt);
  Result:= Txt.RawText;
  AFile := Txt.RawFile;
  AScope:= Txt.RawScope;
end;

function TCallResolver.ChainEnumeratedText(const ASite: TReference; const AExpr: string; out AFile, AScope: Int64): string;
var
  Txt: TRcvTypeText;
begin
  Result:= '';
  AFile := 0;
  AScope:= 0;
  var Owner: Int64:= ChainValueType(ASite, AExpr, Txt);
  if (Owner <= 0) or (SymbolById(Owner).Kind not in TYPE_KINDS) then Exit;
  var Enum: string:= ChainMemberText(Owner, FORIN_GET_ENUMERATOR, True, AFile, AScope);
  if Enum <> '' then
  begin
    if IsPlainTypeRef(Enum) and not Enum.Contains('<') and not ScopeNamesGeneric(AScope, LowerCase(Enum)) then
      Result:= ChainMemberText(ResolveTypeNameToSymbol(Enum, AFile), FORIN_CURRENT, False, AFile, AScope);
    Exit;
  end;
  if LookupMemberOnType(Owner, FORIN_GET_ENUMERATOR).Id > 0 then Exit;
  var Inst: string:= LibraryAncestorInstance(Owner, AFile, AScope);
  if Inst <> '' then Result:= CollectionElementOfText(Inst, AFile, AScope, ASite.FileId, ASite.EnclosingSymbolId);
  if Result <> '' then
  begin
    AFile := ASite.FileId;
    AScope:= ASite.EnclosingSymbolId;
  end;
end;

function TCallResolver.ChainLibraryText(const ASite: TReference; const AHead, AExpr: string; AElement: Boolean): string;
var
  Prefix: string      ;
  Last  : string      ;
  Name  : string      ;
  Conf  : string      ;
  IsCall: Boolean     ;
  Txt   : TRcvTypeText;
begin
  Result:= '';
  Txt   := Default(TRcvTypeText);
  if (Length(FExtraStores) = 0) or not SplitLastSegment(AExpr, Prefix, Last) or Prefix.Contains('(')
     or not ReadMemberSegment(Last, Name, IsCall) then Exit;
  var Owner: string:= Prefix;
  var OwnerFile: Int64:= ASite.FileId;
  if InlineInitHeadIsValue(ASite, AHead) then
  begin
    { one declared value without a dot is LibraryMemberResultText's; a project type and a generic parameter decline }
    Owner    := if Prefix.Contains('.') and (ChainValueType(ASite, Prefix, Txt) <= 0) then Txt.RawText else '';
    OwnerFile:= Txt.RawFile;
    if ScopeNamesGeneric(Txt.RawScope, LowerCase(Owner)) then Owner:= '';
  end
  else
  begin
    { a type name (`TRegEx.Match(..)`): only one that reads as a type }
    var Leaf: string:= Prefix.Substring(Prefix.LastIndexOf('.') + 1);
    if (Length(Leaf) < 2) or (Leaf[1] <> 'T') or not CharInSet(Leaf[2], ['A'..'Z']) then Owner:= '';
  end;
  if not IsValidIdent(Owner, True) or (ResolveTypeNameToSymbol(Owner, OwnerFile) > 0)
     or ProjectDeclaresTypeName(LowerCase(Owner.Substring(Owner.LastIndexOf('.') + 1))) then Exit;
  var Member: TReference:= ASite;
  Member.NameText:= Name;
  if LookupLibraryTypeHelper(Member, Owner, 0, False, Conf) > 0 then Exit;
  var SiteUses: TArray<string>:= FileUsesUnits(ASite.FileId);
  Result:= FOracle.MemberResultText(Owner, Name, FileUsesUnits(OwnerFile), SiteUses, AElement);
  if (Result <> '') or not AElement then Exit;
  { no array: the Current of the result's own GetEnumerator (`for var M in TRegEx.Matches(S, P)`). Each text names
    the same library type at the site, so the next step reads it there. }
  var Step: string:= FOracle.MemberResultText(Owner, Name, FileUsesUnits(OwnerFile), SiteUses, False);
  for var StepName: string in [FORIN_GET_ENUMERATOR, FORIN_CURRENT] do
    if Step <> '' then Step:= FOracle.MemberResultText(Step, StepName, SiteUses, SiteUses, False);
  Result:= Step;
end;

function TCallResolver.HelperChainText(const ASite: TReference; const AHead, AExpr: string; AElement: Boolean): string;
var
  Segs    : TArray<string>;
  HasParen: Boolean;
  Decl    : TSymbol;
  Name    : string ;
  IsCall  : Boolean;
  StepFile : Int64;
  StepScope: Int64;
begin
  Result:= '';
  if not SplitChainSegments(AExpr, Segs, HasParen) or (Length(Segs) < 2) or not SameText(Segs[0], AHead) then Exit;
  var Text: string:= ValueDeclaredText(ASite, AHead, True, Decl);
  if (Decl.Id <= 0) or (Decl.Kind in METHOD_KINDS) or not IsValidIdent(Text, True)
     or not TypeTextSameAt(Text, Decl.FileId, Decl.ParentId, ASite.FileId, ASite.EnclosingSymbolId) then Exit;
  var TextFile: Int64:= Decl.FileId;
  var SiteUses: TArray<string>:= FileUsesUnits(ASite.FileId);
  for var K: Integer:= 1 to High(Segs) do
  begin
    { a project type's members are ChainDeclaredText's; this walk is for the types the project only helps or uses }
    if not ReadMemberSegment(Segs[K], Name, IsCall) or (ResolveTypeNameToSymbol(Text, TextFile) > 0) then Exit;
    var Last: Boolean:= K = High(Segs);
    var Next: string:= '';
    var Helper: Int64:= ActiveTypeHelper(ASite, Text);
    if Helper > 0 then
    begin
      Next:= ChainMemberText(Helper, Name, IsCall, StepFile, StepScope);
      if (Next <> '') and Last and AElement then
        Next:= CollectionElementOfText(Next, StepFile, StepScope, ASite.FileId, ASite.EnclosingSymbolId)
      else if (Next <> '') and not TypeTextSameAt(Next, StepFile, StepScope, ASite.FileId, ASite.EnclosingSymbolId) then
        Next:= '';
    end
    else if Length(FExtraStores) > 0 then
      Next:= FOracle.MemberResultText(Text, Name, FileUsesUnits(TextFile), SiteUses, Last and AElement);
    if (Next = '') or (not Last and Next.Contains('<')) then Exit;
    Text    := Next;
    TextFile:= ASite.FileId; { each step's text names its type at the site, so the next step reads it there }
  end;
  Result:= Text;
end;

function TCallResolver.DecideInlineInitType(const ADecl: TSymbol): string;  // dl:ok too-many-exit-points@a4e7, cyclomatic-complexity@de85, cognitive-complexity@92d5 -- REVIEWED 2026-12-21 v220 X5: + the one-line string form (Copy of a string, a sum led by a string), one more Exit and the nested StringExprText; one Exit per initializer form (for-in, as, index, call), each a decision with its own result (REVIEWED 2026-12-13 L-OPAQUE-REST: +1 Exit for the parenless project-function form; 2026-12-16 EXT170-A: + the library-member form, no new Exit); REVIEWED 2026-12-17 INT-170: one Exit per initializer form (for-in, as, index, call, library member, chain), each a decision with its own result; EXT170-B added the chain form; REVIEWED 2026-12-17 INT-170: one branch per initializer form, read top to bottom; EXT170-B added the chain form
var
  Lines: TStringList;
  IsFor: Boolean    ;
  Init : TInlineInit;
  FromFile : Int64  ;
  FromScope: Int64  ;

  { True when AText, a declared result read at FromFile / FromScope, may type the var: it names the same type at
    the var and that type is a PROJECT type or a collection (FACTS-REF-3 gate, shared by the call forms), or
    (1.70 L-OPAQUE-a2) one library type both units see. }
  function ProjectResultTypes(const AText: string): Boolean;
  begin
    Result:= (AText <> '') and TypeTextSameAt(AText, FromFile, FromScope, ADecl.FileId, ADecl.ParentId)
             and ((ResolveTypeNameToSymbol(AText, ADecl.FileId) > 0)
                  or (CollectionElementOfText(AText, FromFile, FromScope, ADecl.FileId, ADecl.ParentId) <> '')
                  or FOracle.NamesSameType(AText, FileUsesUnits(FromFile), FileUsesUnits(ADecl.FileId)));
  end;

  { 1.69 L-OPAQUE-REST (a1): `for var G in FooList do` -- with no value of the name in scope, AName is a PARENLESS
    project function / method; its declared result's element types the var, as `FooList()` does. '' otherwise. }
  function ParenlessElementText(const ASite: TReference; const AName: string): string;
  var
    ColDecl: TSymbol;
  begin
    Result:= '';
    ValueDeclaredText(ASite, AName, False, ColDecl);
    var ColText: string:= if (ColDecl.Id = 0) or (ColDecl.Kind in METHOD_KINDS) then InitBareResultText(ASite, AName, FromFile, FromScope) else '';
    if ColText <> '' then Result:= CollectionElementOfText(ColText, FromFile, FromScope, ADecl.FileId, ADecl.ParentId);
  end;

  { 1.70 EXT170-B: the forms below decided nothing and the whole value is one selector chain of any length. It is
    typed step by step as a receiver of the same text is; '' when a step, or the type's name at the var, is not proved. }
  function SelectorChainText: string;
  var
    Expr   : string ;
    Head   : string ;
    Handled: Boolean;
  begin
    Result:= '';
    var Site: TReference:= Default(TReference);
    Site.FileId           := ADecl.FileId;
    Site.EnclosingSymbolId:= ADecl.ParentId;
    if not ParseChainInit(Lines, ADecl, IsFor, Expr, Head, Site.StartLine, Site.StartCol) then Exit;
    var Saved: TWithScopeStats:= FWith.Stats;
    var SavedProp: Int64:= FIndexDefaultProp;
    var SavedOwner: Int64:= FIndexDefaultOwner;
    try
      TypeReceiverThroughWith(Site, Head, Handled);
      if Handled then Exit;
      var Selected: Boolean:= Expr.Contains('.') or Expr.Contains('[') or Expr.Contains('^');
      var Text: string:= if Selected then ChainDeclaredText(Site, Expr, FromFile, FromScope) else '';
      if IsFor then
      begin
        if Text <> '' then Result:= CollectionElementOfText(Text, FromFile, FromScope, ADecl.FileId, ADecl.ParentId);
        if Result <> '' then Exit;
        var Element: string:= ChainEnumeratedText(Site, Expr, FromFile, FromScope);
        if ProjectResultTypes(Element) then Exit(Element);
      end
      else if ProjectResultTypes(Text) then Exit(Text);
      if Text = '' then Result:= ChainLibraryText(Site, Head, Expr, IsFor);
      if (Text = '') and (Result = '') then Result:= HelperChainText(Site, Head, Expr, IsFor); { 2.2 X5 }
    finally
      FWith.Stats       := Saved;
      FIndexDefaultProp := SavedProp;
      FIndexDefaultOwner:= SavedOwner;
    end;
  end;

  { 2.2 X5: a one-line value that is a string whatever else it holds -- the intrinsic `Copy(T, ..)` of a string T,
    or a sum whose first operand is a string literal, a string value or a helper chain giving a string. '' otherwise
    (a project or class-chain `Copy` declines; the operand after the first `+` is not read). }
  function StringExprText(const ARhs: string; ACol: Integer): string;
  const
    STRING_TYPES = '|string|unicodestring|ansistring|widestring|';
    COPY_HEAD    = 'copy(';
  var
    Decl: TSymbol;
  begin
    Result:= '';
    if not ARhs.EndsWith(';') then Exit;
    var Body: string:= Trim(Copy(ARhs, 1, Length(ARhs) - 1));
    var Site: TReference:= Default(TReference);
    Site.FileId           := ADecl.FileId;
    Site.EnclosingSymbolId:= ADecl.ParentId;
    Site.StartLine        := ADecl.StartLine;
    Site.StartCol         := ACol;
    { the first operand: up to the first `+` or `,` outside quotes and brackets }
    var IsCopy: Boolean:= StartsText(COPY_HEAD, Body) and IsOneParenGroup(Copy(Body, Length(COPY_HEAD), MaxInt))
                          and not InlineInitHeadIsValue(Site, Copy(Body, 1, Length(COPY_HEAD) - 1));
    var From: Integer:= if IsCopy then Length(COPY_HEAD) + 1 else 1;
    var Stop: Char:= if IsCopy then ',' else '+';
    var Depth: Integer:= 0;
    var Quoted: Boolean:= False;
    var At: Integer:= 0;
    for var I: Integer:= From to Length(Body) do
    begin
      var C: Char:= Body[I];
      if C = '''' then Quoted:= not Quoted
      else if Quoted then Continue
      else if CharInSet(C, ['(', '[']) then Inc(Depth)
      else if CharInSet(C, [')', ']']) then Dec(Depth)
      else if (C = Stop) and (Depth = 0) then
      begin
        At:= I;
        Break;
      end;
    end;
    var Operand: string:= if At > From then Trim(Copy(Body, From, At - From)) else '';
    if Operand = '' then Exit;
    if not IsCopy and CharInSet(Operand[1], ['''', '#']) then Exit('string');
    var Dot: Integer:= Pos('.', Operand);
    var Head: string:= if Dot > 0 then Copy(Operand, 1, Dot - 1) else Operand;
    if not IsValidIdent(Head) then Exit;
    Decl:= Default(TSymbol);
    var Text: string:= if Dot > 0 then HelperChainText(Site, Head, Operand, False) else ValueDeclaredText(Site, Head, False, Decl);
    if (Decl.Id = ADecl.Id) and (Dot = 0) then Exit;
    if STRING_TYPES.Contains('|' + LowerCase(Text) + '|') then Result:= Text;
  end;

begin
  var PfMark: Int64:= ProfBegin(cpsDecideInlineInitType); { 151 PF: DRAGLINT_PROFILE_CALLS }
  try
  Result:= '';
  Lines := LinesOf(ADecl.FileId);
  if (Lines = nil) or FileIsStale(ADecl.FileId) or (ADecl.StartLine < 1) or (ADecl.StartLine > Lines.Count) then Exit;
  if not InlineVarAt(Lines, ADecl.StartLine, ADecl.StartCol, IsFor) then Exit;
  var Site: TReference:= Default(TReference);
  Site.FileId           := ADecl.FileId;
  Site.EnclosingSymbolId:= ADecl.ParentId;
  if IsFor then
  begin
    var Collection: string;
    if ParseForInIdent(Lines, ADecl, Collection, Site.StartLine, Site.StartCol) then
    begin
      Result:= ValueElementTypeText(Site, Collection, True);
      if Result = '' then Result:= ParenlessElementText(Site, Collection);
    end
    else if ParseInlineInit(Lines, ADecl, Init, True) then
    begin
      Site.StartLine:= Init.Line;
      Site.StartCol := Init.Col;
      var Text: string:= InitResultText(Site, Init.Head, Init.TypeText, Init.Member, FromFile, FromScope);
      Result:= if Text <> '' then CollectionElementOfText(Text, FromFile, FromScope, ADecl.FileId, ADecl.ParentId)
               else LibraryMemberResultText(Site, Init.Head, Init.TypeText, Init.Member, True);
    end;
    if Result = '' then Result:= SelectorChainText;
    Exit;
  end;
  { 149-RB1 (146 b3): `var X := Default(T);` on one line is a T -- the intrinsic, unless the project declares a
    routine named Default. Only a plain (dotted) type name; anything else falls to the forms below. }
  var DefLine: string:= Lines[ADecl.StartLine - 1];
  var AssignAt: Integer:= Pos(':=', DefLine, ADecl.StartCol);
  var DefRhs: string:= if AssignAt > 0 then Trim(Copy(DefLine, AssignAt + 2, MaxInt)) else '';
  if StartsText('Default', DefRhs) and not FNameToRoutines.ContainsKey('default') then
  begin
    var DefArg: string:= Trim(Copy(DefRhs, Length('Default') + 1, MaxInt));
    var CloseAt: Integer:= Pos(')', DefArg);
    var DefType: string:= if DefArg.StartsWith('(') and (CloseAt > 2) then Trim(Copy(DefArg, 2, CloseAt - 2)) else '';
    var DefTail: string:= Trim(Copy(DefArg, CloseAt + 1, MaxInt));
    if (DefType <> '') and IsIdentChain(DefType.Split(['.'])) and ((DefTail = '') or DefTail.StartsWith(';')) then
      Exit(DefType);
  end;
  if AssignAt > 0 then
  begin
    var StrText: string:= StringExprText(DefRhs, AssignAt + Length(':=')); { 2.2 X5 }
    if StrText <> '' then Exit(StrText);
  end;
  var CastType: string;
  if ParseAsInit(Lines, ADecl, CastType) then
    Exit(if TypeTextSameAt(CastType, ADecl.FileId, ADecl.ParentId, ADecl.FileId, ADecl.ParentId) then CastType else '');
  var Subscripted: string;
  if ParseIndexInit(Lines, ADecl, Subscripted, Site.StartLine, Site.StartCol) then
  begin
    Result:= ValueElementTypeText(Site, Subscripted, False);
    if Result = '' then Result:= SelectorChainText;
    Exit;
  end;
  if not ParseInlineInit(Lines, ADecl, Init) then
  begin
    Result:= SelectorChainText;
    if Result <> '' then Exit;
    { 1.51.1 B06: `var R := LibFn;` -- a lone identifier is no chain for ParseInlineInit; a
      library function of the name gives its declared result. }
    var Semi: Integer:= Pos(';', DefRhs);
    var Lone: string:= if Semi > 1 then Trim(Copy(DefRhs, 1, Semi - 1)) else '';
    if IsValidIdent(Lone) then
    begin
      Site.StartLine:= ADecl.StartLine;
      Site.StartCol := AssignAt + Length(':=');
      { 1.69 EXT169-RES-A (L-OPAQUE (a) / FACTS-REF-3): `var R := AObj;` -- a lone VALUE in scope (parameter,
        local, field, unit var) gives its declared type, when that text names the same type here; it shadows a
        library function of the name. Declined for the variable itself (LocalTypeText's '' guard). }
      var ValDecl: TSymbol;
      var ValText: string:= ValueDeclaredText(Site, Lone, False, ValDecl);
      if (ValDecl.Id > 0) and (ValDecl.Id <> ADecl.Id) and (ValText <> '')
         and TypeTextSameAt(ValText, ValDecl.FileId, ValDecl.ParentId, ADecl.FileId, ADecl.ParentId) then
        Exit(ValText);
      { 1.69 L-OPAQUE-REST (a1): `var F := MakeFoo;` -- no value of the name, so a PARENLESS project function /
        method call; its declared result types the var under the same gate as `MakeFoo()` below (a project
        type, a collection, or 1.70 one library type both units see, named the same at the var). }
      var BareText: string:= if (ValDecl.Id = 0) or (ValDecl.Kind in METHOD_KINDS) then InitBareResultText(Site, Lone, FromFile, FromScope) else '';
      if ProjectResultTypes(BareText) then Exit(BareText);
      Result:= LibraryFunctionResultText(Site, Lone);
    end;
    Exit;
  end;
  Site.StartLine        := Init.Line;
  Site.StartCol         := Init.Col;
  if (Init.Member <> '') and not InlineInitHeadIsValue(Site, Init.Head) then
  begin
    var TypeId: Int64:= ResolveTypeNameToSymbol(Init.TypeText, ADecl.FileId);
    if TypeId > 0 then
      Result:= InlineInitMemberType(TypeId, Init.TypeText, Init.Member, ADecl.FileId)
    { No type of the name here: a library class, recorded by NAME for the oracle. Only
      `Create`, the one member whose result is its own type without looking, and only a
      name that reads as a type: an inherited library value must not become a type name. }
    else if (not ProjectDeclaresTypeName(LowerCase(Init.Leaf))) and SameText(Init.Member, 'Create') { 1.67 COPYBIND-167 }
       and (Length(Init.Leaf) >= 2) and (Init.Leaf[1] = 'T') and CharInSet(Init.Leaf[2], ['A'..'Z']) then
      Result:= Init.TypeText;
  end;
  if (Result = '') and (Init.Call <> '') then
    Result:= InlineInitCallType(Site, Init.Head, Init.Call);
  if Result = '' then
  begin
    var Text: string:= InitResultText(Site, Init.Head, Init.TypeText, Init.Member, FromFile, FromScope);
    { 1.69 EXT169-RES-A (FACTS-REF-3): a declared result naming a PROJECT type, not only a collection (RECV2's
      slice) -- `var LB := pBox.B; var LA := pBox.GetA;` -- as long as the text names the same type at the var.
      1.70 L-OPAQUE-a2: a library result (`F(..): TJObj`) too, when both units see the one library type. }
    if ProjectResultTypes(Text) then Result:= Text
    else if Text = '' then Result:= LibraryMemberResultText(Site, Init.Head, Init.TypeText, Init.Member, False);
  end;
  { 1.51.1 B06: `var R := LibFn;` / `var R := LibFn(..);` -- nothing in this index types the
    bare initializer: a library function's declared result, by name. }
  if (Result = '') and (Init.Member = '') then
    Result:= LibraryFunctionResultText(Site, Init.Head);
  if Result = '' then Result:= SelectorChainText;
  finally
    ProfEnd(cpsDecideInlineInitType, PfMark);
  end;
end;

function TCallResolver.LocalInScopeAt(const ARef: TReference; const AName: string;
  out ADeclared: Boolean): TSymbol;
var
  Kids  : TList<TSymbol>  ;
  S     : TSymbol         ;
  Values: TArray<TSymbol> ;
begin
  var PfMark: Int64:= ProfBegin(cpsLocalInScopeAt); { 151 PF: DRAGLINT_PROFILE_CALLS }
  try
  Result   := Default(TSymbol);
  ADeclared:= False;
  Kids     := ChildrenOf(ARef.EnclosingSymbolId);
  if Kids = nil then Exit;
  Values:= [];
  for S in Kids do
    if (S.Kind in [skLocalVar, skParam]) and SameText(S.Name, AName) then InsertNearestFirst(Values, S);
  ADeclared:= Length(Values) > 0;
  for S in Values do
    if LocalScopeCovers(S, ARef.FileId, ARef.StartLine, ARef.StartCol) then Exit(S);
  if not ADeclared then Result:= OuterLocalInScopeAt(ARef, AName);
  ADeclared:= ADeclared or (Result.Id > 0);
  finally
    ProfEnd(cpsLocalInScopeAt, PfMark);
  end;
end;

function TCallResolver.OuterLocalInScopeAt(const ARef: TReference; const AName: string): TSymbol;
var
  Values: TArray<TSymbol>;
begin
  Result:= Default(TSymbol);
  var Scope: TSymbol:= SymbolById(SymbolById(ARef.EnclosingSymbolId).ParentId);
  while (Scope.Id > 0) and (Scope.Kind in METHOD_KINDS) do
  begin
    var Kids: TList<TSymbol>:= ChildrenOf(Scope.Id);
    Values:= [];
    if Kids <> nil then
      for var S: TSymbol in Kids do
        if (S.Kind in [skLocalVar, skParam]) and SameText(S.Name, AName) then InsertNearestFirst(Values, S);
    for var S: TSymbol in Values do
      if LocalScopeCovers(S, ARef.FileId, ARef.StartLine, ARef.StartCol) then Exit(S);
    Scope:= SymbolById(Scope.ParentId);
  end;
end;

{ The return type text of the anonymous method whose `function` keyword is
  AToks[AHeader]: the tokens after the optional parameter list's `:` up to the
  body or a declaration section, joined (already lowercased, so `tlist<tjob>`).
  '' for a procedure or a header this does not read. }
function AnonReturnType(const AToks: TArray<TCodeTok>; AHeader: Integer): string;
const
  BODY_START = '|begin|var|const|type|label|';
var
  K    : Integer;
  Depth: Integer;
  Parts: TArray<string>;
begin
  Result:= '';
  K     := AHeader + 1;
  Depth := 0;
  while (K <= High(AToks)) and ((Depth > 0) or (AToks[K].Text = '(')) do
  begin
    if AToks[K].Text = '(' then Inc(Depth)
    else if AToks[K].Text = ')' then Dec(Depth);
    Inc(K);
  end;
  if (K > High(AToks)) or (AToks[K].Text <> ':') then Exit;
  Parts:= [];
  Inc(K);
  while (K <= High(AToks)) and (Pos('|' + AToks[K].Text + '|', BODY_START) = 0) do
  begin
    Parts:= Parts + [AToks[K].Text];
    Inc(K);
  end;
  Result:= string.Join('', Parts);
end;

function TCallResolver.InsideAnonymousMethod(const ARef: TReference; out AReturnType: string): Boolean;
var
  Encl   : TSymbol         ;
  Lines  : TStringList     ;
  Toks   : TArray<TCodeTok>;
  K      : Integer         ;
  T      : string          ;
  P      : string          ;
  Depth  : Integer         ;
  Headers: TArray<Integer> ;
  Opened : TArray<Integer> ;
  OpenHdr: TArray<Integer> ;
begin
  AReturnType:= '';
  Encl := SymbolById(ARef.EnclosingSymbolId);
  Lines:= LinesOf(ARef.FileId);
  if (Lines = nil) or (Encl.ImplStartLine <= 0) then Exit(True);
  Toks   := CodeTokens(Lines, Encl.ImplStartLine, 1, ARef.StartLine, ARef.StartCol);
  Depth  := 0;
  Headers:= [];
  Opened := [];
  OpenHdr:= [];
  for K:= 0 to High(Toks) do
  begin
    T:= Toks[K].Text;
    P:= (if K > 0 then Toks[K - 1].Text else '');
    if ((T = 'function') or (T = 'procedure')) and (Pos('|' + P + '|', '|:=|(|,|[|') > 0) then
      Headers:= Headers + [K]                       { an anonymous method's header }
    else if (T = 'begin') and (Length(Headers) > 0) then
    begin
      Opened := Opened + [Depth];                   { its body: closes back at Depth }
      OpenHdr:= OpenHdr + [Headers[High(Headers)]];
      SetLength(Headers, Length(Headers) - 1);
      Inc(Depth);
    end
    else
    begin
      Inc(Depth, BlockDelta(T));
      if (Length(Opened) > 0) and (Depth = Opened[High(Opened)]) then
      begin
        SetLength(Opened, Length(Opened) - 1);
        SetLength(OpenHdr, Length(OpenHdr) - 1);
      end;
    end;
  end;
  Result:= (Length(Opened) > 0) or (Length(Headers) > 0);
  if (Length(Headers) = 0) and (Length(OpenHdr) > 0) then
    AReturnType:= AnonReturnType(Toks, OpenHdr[High(OpenHdr)]);
end;

function TCallResolver.ResultTypeAt(const ARef: TReference; out ADeclined: Boolean): string;
var
  AnonType: string;
begin
  Result    := SignatureReturnType(SymbolById(ARef.EnclosingSymbolId).Signature);
  ADeclined := InsideAnonymousMethod(ARef, AnonType)
               and ((AnonType = '') or (StripUnitQualifiers(AnonType) <> StripUnitQualifiers(Result)));
  if ADeclined then Result:= '';
end;

function TCallResolver.StripUnitQualifiers(const ATypeText: string): string;
var
  K     : Integer;
  J     : Integer;
  Chain : string ;
  Segs  : TArray<string>;
  Cut   : Integer;
  Prefix: string ;
  Out   : TStringBuilder;
begin
  Out:= TStringBuilder.Create;
  try
    K:= 1;
    while K <= Length(ATypeText) do
    begin
      if not (CharInSet(ATypeText[K], ['A'..'Z', 'a'..'z', '_', '&'])) then
      begin
        if ATypeText[K] > ' ' then Out.Append(LowerCase(ATypeText[K]));
        Inc(K);
        Continue;
      end;
      J:= K;
      while (J <= Length(ATypeText)) and CharInSet(ATypeText[J], ['A'..'Z', 'a'..'z', '0'..'9', '_', '&', '.']) do Inc(J);
      Chain:= LowerCase(Copy(ATypeText, K, J - K));
      K    := J;
      Segs := Chain.Split(['.']);
      { The longest leading run of segments that names a unit is dropped; `System`
        is always in scope, so it counts without an index row. }
      for Cut:= High(Segs) downto 1 do
      begin
        Prefix:= string.Join('.', Segs, 0, Cut);
        if (Prefix = 'system') or (UnitNameToFileId(Prefix) <> 0) then
        begin
          Chain:= string.Join('.', Segs, Cut, Length(Segs) - Cut);
          Break;
        end;
      end;
      Out.Append(Chain);
    end;
    Result:= Out.ToString;
  finally
    Out.Free;
  end;
end;

function TCallResolver.LocalDeclNamesOf(ARoutineId, AFileId: Int64): string;
var
  Toks: TArray<TCodeTok>;

  { True when token AIdx exists and is an identifier. }
  function IsName(AIdx: Integer): Boolean;
  begin
    Result:= (AIdx <= High(Toks)) and IsIdentStart(Toks[AIdx].Text[1]);
  end;

  { True when token AIdx exists and is a declaration's `=` or `:`. }
  function IsDeclMark(AIdx: Integer): Boolean;
  begin
    Result:= (AIdx <= High(Toks)) and ((Toks[AIdx].Text = '=') or (Toks[AIdx].Text = ':'));
  end;

const
  { After a `;`, one of these ends a const / type section. }
  SECTION_END = '|var|begin|procedure|function|constructor|destructor|label|asm|threadvar|';
var
  S     : TSymbol    ;
  Lines : TStringList;
  K, J  : Integer    ;
  T     : string     ;
  Names : string     ;
  Paren : Integer    ;
  InSect: Boolean    ;
begin
  if FLocalDecls.TryGetValue(ARoutineId, Result) then Exit;
  Result:= '|';
  S     := SymbolById(ARoutineId);
  Lines := LinesOf(AFileId);
  if (Lines <> nil) and (S.ImplStartLine > 0) then
  begin
    { Review 2026-10-23: tokens, not line starts -- `begin const X = 1;` declares
      X mid-line; a parameter list's `const A` (inside parentheses) does not. }
    Toks  := CodeTokens(Lines, S.ImplStartLine, 1, Min(S.ImplEndLine, Lines.Count) + 1, 1);
    Paren := 0;
    InSect:= False;
    for K:= 0 to High(Toks) do
    begin
      T:= Toks[K].Text;
      if T = '(' then Inc(Paren)
      else if T = ')' then Dec(Paren)
      else if Paren <> 0 then Continue
      else if (T = 'const') or (T = 'var') or (T = 'type') then
      begin
        { The name list after the keyword: `const X = 1`, `var A, B: T`, `var X := F`. }
        InSect:= T <> 'var';
        Names := '';
        J     := K + 1;
        while IsName(J) do
        begin
          Names:= Names + Toks[J].Text + '|';
          Inc(J);
          if (J <= High(Toks)) and (Toks[J].Text = ',') then Inc(J) else Break;
        end;
        if (Names <> '') and (IsDeclMark(J) or ((J <= High(Toks)) and (Toks[J].Text = ':='))) then
          Result:= Result + Names;  // dl:ok concat-in-loop@e316 -- REVIEWED 2026-10-23: a routine declares a handful of local names; the cached string stays tiny.
      end
      else if InSect and (T = ';') and IsName(K + 1) then
      begin
        { A const / type section goes on with `Name = ..` / `Name: T = ..`; a
          record's closing `end` keeps it open; anything else ends it. }
        if Pos('|' + Toks[K + 1].Text + '|', SECTION_END) > 0 then InSect:= False
        else if IsDeclMark(K + 2) then Result:= Result + Toks[K + 1].Text + '|'
        else InSect:= Toks[K + 1].Text = 'end';
      end;
    end;
  end;
  FLocalDecls.Add(ARoutineId, Result);
end;

function TCallResolver.FileTypesOf(AFileId: Int64): TArray<TSymbol>;
const
  TYPE_LIKE: TSymbolKindSet = [skClass, skInterface, skRecord, skTypeAlias, skEnum, skClassRef];
var
  S: TSymbol;
begin
  if FFileTypes.TryGetValue(AFileId, Result) then Exit;
  Result:= [];
  for S in FStore.FindSymbolsByFile(FStore.GetFilePath(AFileId)) do
    if (S.Kind in TYPE_LIKE) or (S.ParentId <= 0) then Result:= Result + [S];
  FFileTypes.Add(AFileId, Result);
end;

function TCallResolver.ScopeSymbolAt(const ARef: TReference): TSymbol;
begin
  if ARef.EnclosingSymbolId > 0 then Exit(SymbolById(ARef.EnclosingSymbolId));
  Result:= Default(TSymbol);
  var Types : TArray<TSymbol>:= FileTypesOf(ARef.FileId);
  var RootAt: Integer:= -1;
  var BestAt: Integer:= -1;
  { 1.71 LOOKUPSPEED: compared in place -- the enumerator copied every type of the file, strings and all, per ref }
  for var I: Integer:= 0 to High(Types) do
    if Types[I].ParentId <= 0 then RootAt:= I
    else if InRange(ARef.StartLine, Types[I].StartLine, Types[I].EndLine)
            and ((BestAt < 0) or (Types[I].StartLine >= Types[BestAt].StartLine)) then BestAt:= I;
  if BestAt < 0 then BestAt:= RootAt;
  if BestAt >= 0 then Result:= Types[BestAt];
end;

function TCallResolver.ResolveTypeUse(const ARef: TReference; out AReason: string): Int64;
begin
  Result:= LookupTypeName(ARef, AReason);
  if AReason = '' then Inc(FTypeUseStats.Bound)
  else if AReason = 'generic' then Inc(FTypeUseStats.Generic)
  else if AReason = 'qualified' then Inc(FTypeUseStats.Qualified)
  else if AReason = 'unlisted' then Inc(FTypeUseStats.Unlisted)
  else if AReason = 'ambiguous' then Inc(FTypeUseStats.Ambiguous)
  else if AReason = 'not-found' then Inc(FTypeUseStats.NotFound)
  else Inc(FTypeUseStats.Unreadable);
end;

function TCallResolver.ResolveExceptionType(const ARef: TReference; out AReason: string): Int64;
begin
  Result:= LookupTypeName(ARef, AReason);
end;

function TCallResolver.ResolveAttribute(const ARef: TReference; out AReason: string): Int64;
const
  ATTRIBUTE_CLASS_SUFFIX = 'Attribute';
var
  Probe    : TReference;
  AsWritten: Int64;
  Suffixed : Int64;
  ProbeWhy : string;
begin
  Result:= 0;
  AsWritten:= LookupTypeName(ARef, AReason);
  if (AsWritten > 0) and (SymbolById(AsWritten).Kind <> skClass) then
  begin
    AsWritten:= 0;
    AReason  := 'not-class';
  end;
  Probe:= ARef;
  Probe.NameText:= ARef.NameText + ATTRIBUTE_CLASS_SUFFIX;
  Suffixed:= LookupTypeName(Probe, ProbeWhy);
  if (Suffixed > 0) and (SymbolById(Suffixed).Kind <> skClass) then Suffixed:= 0;
  if (AsWritten > 0) and (Suffixed > 0) and (AsWritten <> Suffixed) then
  begin
    AReason:= 'ambiguous';
    Exit;
  end;
  Result:= if Suffixed > 0 then Suffixed else AsWritten;
  if Result > 0 then AReason:= '';
end;

function TCallResolver.ResolveEnumCast(const ARef: TReference; out AReason: string): Int64;
begin
  Result:= LookupTypeName(ARef, AReason);
  if (Result > 0) and (SymbolById(Result).Kind <> skEnum) then
  begin
    Result := 0;
    AReason:= 'not-enum';
  end;
end;

function TCallResolver.ResolveTypeRead(const ARef: TReference; out AReason: string): Int64;
begin
  Result:= LookupTypeName(ARef, AReason);
end;

function TCallResolver.LookupTypeName(const ARef: TReference; out AReason: string): Int64;
const
  TYPE_LIKE: TSymbolKindSet = [skClass, skInterface, skRecord, skTypeAlias, skEnum, skClassRef];

var
  Lines: TStringList     ;
  Rcv  : string          ;
  Lc   : string          ;
  Cur  : TSymbol         ;
  Depth: Integer         ;
  Cands: TList<TSymbol>  ;
  S    : TSymbol         ;
  Full : TSymbol         ;
  Count: Integer         ;
  Anc  : TTypeAncestor   ;
  DropGen: Boolean       ;

  { 150-RS2 (7) / 150-RB2-d: ORM3 IuMicObject.pas declares `IDataService = interface;`, `IDataService<I> =
    interface;` and both full declarations -- four candidates of one name, so every use declined (443 of the
    444 ambiguous type_use refs on CLIENT). Drops (a) a one-line forward (no heritage, no members, start line =
    end line) that a LATER same-kind candidate of the same file completes, and (b) the generic twin the site
    cannot name: a site followed by `<` names a generic declaration, a bare site a non-generic one. Arity
    beyond generic-or-not is not split (a `<A>` / `<A,B>` pair stays a tie). Answers ACands unchanged when
    the site text cannot be read or the filter would leave nothing. }
  { The site's text: 1 the name is followed by `<` (a generic instantiation), 0 bare, -1 unreadable. }
  function SiteGenericAt(const ASite: TReference; ASiteLines: TStringList): Integer;
  begin
    Result:= -1;
    if (ASiteLines <> nil) and (ASite.StartLine >= 1) and (ASite.StartLine <= ASiteLines.Count) then
    begin
      var L: string:= ASiteLines[ASite.StartLine - 1];
      if SameText(Copy(L, ASite.StartCol, Length(ASite.NameText)), ASite.NameText) then
      begin
        var P: Integer:= ASite.StartCol + Length(ASite.NameText);
        while (P <= Length(L)) and (L[P] = ' ') do Inc(P);
        Result:= if (P <= Length(L)) and (L[P] = '<') then 1 else 0;
      end;
    end;
  end;

  { 1.67 PTR167: the BARE site of a System built-in name (`P: Pointer`) never names a GENERIC type of that name
    (Spring4D's Pointer<T>): DropGen is set for such a site, and the generic is no candidate at any step -- the use
    stays 'not-found' like the built-in it is. }
  function GenericTwinOfBuiltin(AId: Int64): Boolean;
  begin
    Result:= DropGen and (Trim(SymbolById(AId).GenericParams) <> '');
  end;

  { 1.71 LOOKUPSPEED: FindChildOfKind(AParentId, the name, TYPE_LIKE, False).Id, answered from the name's own
    candidates. FNameToCands holds every symbol of the TYPE_LIKE kinds with the parent_id its row stores, so no
    candidate under AParentId means no such child, and one is the answer; only two or more (a forward and its
    completion, generic twins) need the ordered walk. Walking the children instead read a whole unit's
    declarations for every type mention -- up to tens of thousands for an import unit. }
  function ChildType(AParentId: Int64): Int64;
  var
    Named: TList<TSymbol>;
  begin
    Result:= 0;
    if not FNameToCands.TryGetValue(Lc, Named) then Exit;
    for var I: Integer:= 0 to Named.Count - 1 do
      if Named.List[I].ParentId = AParentId then
      begin
        if Result > 0 then Exit(FindChildOfKind(AParentId, ARef.NameText, TYPE_LIKE, False).Id);
        Result:= Named.List[I].Id;
      end;
  end;

  function DropForwardsAndTwins(const ACands: TArray<Int64>; const ASite: TReference;
    ASiteLines: TStringList): TArray<Int64>;
  begin
    Result:= [];
    var SiteGeneric: Integer:= SiteGenericAt(ASite, ASiteLines); // -1 unknown, 0 bare, 1 generic
    for var Id: Int64 in ACands do
    begin
      var C: TSymbol:= SymbolById(Id);
      if (SiteGeneric >= 0) and ((Trim(C.GenericParams) <> '') <> (SiteGeneric = 1)) then Continue;
      var IsForward: Boolean:= False;
      if (Trim(C.Heritage) = '') and (C.StartLine = C.EndLine) and (ChildrenOf(C.Id).Count = 0) then
        for var Other: Int64 in ACands do
        begin
          var D: TSymbol:= SymbolById(Other);
          if (D.Id <> C.Id) and (D.FileId = C.FileId) and (D.Kind = C.Kind) and (D.StartLine > C.StartLine) then
            IsForward:= True;
        end;
      if not IsForward then Result:= Result + [Id];
    end;
    if Length(Result) = 0 then Result:= ACands;
  end;

  { 150-T3 G4: a UNIT-qualified type use (`V: uTypes.TRunner`, `X is Unit.TFoo`) names exactly
    the type of that name declared at the top level of that unit -- in its interface section, or
    anywhere when the unit is the site's own. The qualifier must name a unit in the site's scope
    (the own unit, a used unit; `Classes` also matches `System.Classes`, the namespace-scope
    form). A qualifier that names no such unit (a type: `TOuter.TInner`, a library unit the
    index does not hold) answers 0 and the use stays declined 'qualified', as before. }
  function UnitQualifiedType(const AQualifier: string): Int64;
  begin
    Result:= 0;
    var QCands: TList<TSymbol>;
    if not FNameToCands.TryGetValue(LowerCase(ARef.NameText), QCands) then Exit;
    var Hits: Integer:= 0;
    for var C: TSymbol in QCands do
    begin
      var T: TSymbol:= SymbolById(C.Id);
      var OwnerId: Int64:= T.ParentId;
      var IncH: TIncludeHostRow;
      if (OwnerId <= 0) and FIncHost.TryGetValue(T.FileId, IncH) then OwnerId:= IncH.HostUnitId;  { 152c RINC }
      if (T.Kind not in TYPE_LIKE) or (OwnerId <= 0) or GenericTwinOfBuiltin(T.Id) then Continue;
      { v151 INC: a forward and the declaration that completes it are one type -- count the full one. }
      if (T.ParentId > 0) and IsOneLineForward(T) and (FindChildOfKind(T.ParentId, T.Name, [T.Kind]).Id <> T.Id) then Continue;
      var Owner: TSymbol:= SymbolById(OwnerId);
      if (Owner.ParentId > 0) or not (SameText(Owner.Name, AQualifier) or EndsText('.' + AQualifier, Owner.Name)) then
        Continue;
      if not DeclInRefUnit(T.FileId, ARef.FileId)
         and not (CandInScope(ARef.FileId, T.FileId) and SameText(T.Section, 'interface')) then Continue;
      Inc(Hits);
      Result:= T.Id;
    end;
    if Hits <> 1 then Result:= 0;
  end;

begin
  if MultiHostRef(ARef) then Exit(AcrossHosts(ARef, LookupTypeName, AReason)); { v151 INC (OQ18) }
  var PfMark: Int64:= ProfBegin(cpsLookupTypeName); { 151 PF: DRAGLINT_PROFILE_CALLS }
  try
  Result := 0;
  AReason:= BareReadSite(ARef, Lines, Rcv);
  DropGen:= FNameToCands.ContainsKey(LowerCase(ARef.NameText)) and IsSystemBuiltinTypeName(LowerCase(ARef.NameText))
            and (SiteGenericAt(ARef, Lines) = 0); { 1.67 PTR167 }
  if (AReason = '') and (Rcv <> '') then AReason:= 'qualified';
  if (AReason = 'qualified') and (Rcv <> '') then
  begin
    Result:= UnitQualifiedType(Rcv);
    if Result > 0 then
    begin
      AReason:= '';
      Exit;
    end;
  end;
  Lc:= LowerCase(ARef.NameText);
  { 1. The ref's scope outwards: enclosing routines, types, the own unit. }
  Cur  := ScopeSymbolAt(ARef);
  Depth:= 0;
  while (AReason = '') and (Result = 0) and (Cur.Id > 0) and (Depth < MAX_LEXICAL_DEPTH) do
  begin
    Inc(Depth);
    if NamesGenericParam(Cur.GenericParams, Lc) then AReason:= 'generic'
    else if (Cur.Kind in METHOD_KINDS) and (Pos('|' + Lc + '|', LocalDeclNamesOf(Cur.Id, ARef.FileId)) > 0) then
      AReason:= 'unlisted'
    else
    begin
      Result:= ChildType(Cur.Id);
      { Review 2026-10-23: an ancestor's nested type is in scope too, nearest
        ancestor first, before any enclosing or used-unit type. }
      if (Result = 0) and (Cur.Kind in [skClass, skRecord, skInterface]) then
        for Anc in AncestorsOf(Cur.Id) do
          if Anc.Resolved and (Anc.SymbolId > 0) then
          begin
            Result:= ChildType(Anc.SymbolId);
            if Result > 0 then Break;
          end;
      if (Result > 0) and GenericTwinOfBuiltin(Result) then Result:= 0; { 1.67 PTR167: look further out }
      Cur:= if Cur.ParentId <= 0 then Default(TSymbol) else SymbolById(Cur.ParentId);
    end;
  end;
  { 1b. 152c RINC2: a top-level type of one of this unit's own code includes (either section) --
    the include is text of this unit, so it shadows the used units like step 1 does. }
  if (AReason = '') and (Result = 0) and (FIncHost.Count > 0) and FNameToCands.TryGetValue(Lc, Cands) then
  begin
    Count:= 0;
    for S in Cands do
      if (S.FileId <> ARef.FileId) and DeclInRefUnit(S.FileId, ARef.FileId) and IsUnitLevelDecl(SymbolById(S.Id))
         and not GenericTwinOfBuiltin(S.Id) then
      begin
        Inc(Count);
        Result:= S.Id;
      end;
    if Count > 1 then Result:= 0;
  end;
  { 2. The used units: exactly one top-level interface type of the name. }
  if (AReason = '') and (Result = 0) then
  begin
    Count:= 0;
    { 1.67 COPYBIND-167: a COND-SEL copy's type the site's genericity cannot name is no candidate (CopyArityMismatch) }
    var SiteG: Integer:= if FCopyFiles.Count > 0 then SiteGenericAt(ARef, Lines) else -1;
    if FNameToCands.TryGetValue(Lc, Cands) then
      for S in Cands do
        if (S.FileId <> ARef.FileId) and CandInScope(ARef.FileId, S.FileId) and not CopyArityMismatch(S, SiteG)
           and not GenericTwinOfBuiltin(S.Id) then
        begin
          Full:= SymbolById(S.Id);
          if SameText(Full.Section, 'interface') and IsUnitLevelDecl(Full) then
          begin
            Inc(Count);
            Result:= S.Id;
          end;
        end;
    if Count = 0 then AReason:= 'not-found'
    else if Count > 1 then
    begin
      var Ids: TArray<Int64>:= [];
      for S in Cands do
        if (S.FileId <> ARef.FileId) and CandInScope(ARef.FileId, S.FileId) and not CopyArityMismatch(S, SiteG)
           and not GenericTwinOfBuiltin(S.Id) then
        begin
          Full:= SymbolById(S.Id);
          if SameText(Full.Section, 'interface') and IsUnitLevelDecl(Full) then Ids:= Ids + [S.Id];
        end;
      Ids:= DropForwardsAndTwins(Ids, ARef, Lines);
      if Length(Ids) = 1 then Exit(Ids[0]);
      Result:= UsesOrderPick(Ids, ARef.FileId, ARef.StartLine);
      if Result = 0 then AReason:= 'ambiguous';
    end;
  end;
  finally
    ProfEnd(cpsLookupTypeName, PfMark);
  end;
end;

function TCallResolver.UsesOrderPick(const ACandIds: TArray<Int64>; AFile: Int64; ALine: Integer): Int64;
var
  BestLine, BestCol: Integer;
begin
  Result  := 0;
  BestLine:= -1;
  BestCol := -1;
  var UsesList: TArray<TUnitUse>;
  if not FDeclFileUses.TryGetValue(AFile, UsesList) then { 1.71 LOOKUPSPEED: one read per file, not one per ambiguous mention }
  begin
    UsesList:= FStore.GetUnitUsesForFile(AFile);
    FDeclFileUses.Add(AFile, UsesList);
  end;
  for var Id: Int64 in ACandIds do
  begin
    var UnitName: string:= ChangeFileExt(ExtractFileName(FStore.GetFilePath(UnitFileOfDecl(SymbolById(Id).FileId))), '');
    var Hits: Integer:= 0;
    var Hit : TUnitUse:= Default(TUnitUse);
    for var U: TUnitUse in UsesList do
      if SameText(U.UnitName, UnitName) or EndsText('.' + U.UnitName, UnitName) then
      begin
        Inc(Hits);
        Hit:= U;
      end;
    if Hits <> 1 then Exit(0);
    { Not yet visible: an implementation-uses unit, for a mention above its clause. }
    if Hit.StartLine > ALine then Continue;
    if (Hit.StartLine > BestLine) or ((Hit.StartLine = BestLine) and (Hit.StartCol > BestCol)) then
    begin
      BestLine:= Hit.StartLine;
      BestCol := Hit.StartCol;
      Result  := Id;
    end
    else if (Hit.StartLine = BestLine) and (Hit.StartCol = BestCol) then Exit(0); // two types of one unit
  end;
end;

function TCallResolver.ResolveBareValueRead(const ARef: TReference; out AReason: string): Int64;
const
  VALUE_KINDS: TSymbolKindSet = [skLocalVar, skParam, skConstDecl, skVarDecl];
var
  Lines: TStringList    ;
  Rcv  : string         ;
  WType: Int64          ;
  WKind: TWithMemberKind;
  Scope: TWriteScope    ;
  Id     : Int64          ;
  Lc     : string         ;
  Parent : Int64          ;
  Pending: TArray<Int64>  ;
begin
  if MultiHostRef(ARef) then Exit(AcrossHosts(ARef, ResolveBareValueRead, AReason)); { v151 INC (OQ18) }
  Pending:= [];
  Result := 0;
  AReason:= BareReadSite(ARef, Lines, Rcv);
  if (AReason = '') and (Rcv <> '') then AReason:= 'qualified'
  else if (AReason = '') and SameText(ARef.NameText, 'Result') then AReason:= 'result';
  if AReason = '' then
    case WithScopeAt(ARef, ARef.StartLine, ARef.StartCol, ARef.NameText, WType, WKind) of
      wvUndecided: AReason:= 'with-scope';
      wvMember   : AReason:= 'member';
    end;
  if AReason = '' then
  begin
    Scope := WriteScopeOf(ARef.EnclosingSymbolId);
    Lc    := LowerCase(ARef.NameText);
    Result:= ScopeWriteTarget(Scope, ARef.NameText, ARef.FileId, ARef.StartLine, ARef.StartCol, AReason, Pending);
    if (Result = 0) and (AReason = '') then
      Result:= UnitScopeWriteTarget(ARef.FileId, Lc, AReason);
    if (Result > 0) and (SymbolById(Result).Kind not in VALUE_KINDS) then
    begin
      Result := 0;
      AReason:= 'member';
    end;
    { A local const or inline declaration the index does not list is nearer
      than the scope that answered when a routine INSIDE that scope declares
      it: every lexical level below the answering one (all of them when the
      class or unit answered) must not declare the name in its text. Review
      2026-10-23: a nested routine's const hides the outer routine's param. }
    if Result > 0 then
    begin
      Parent:= SymbolById(Result).ParentId;
      for Id in Scope.Chain do
      begin
        if Id = Parent then Break;
        { 1.67 EXT-CATCH UBA-1: the text of a level ScopeWriteTarget looked past declares the
          name in the very declaration the read sits in -- the listed inline var, not yet in scope. }
        if LocalDeclNamesOf(Id, ARef.FileId).Contains('|' + Lc + '|') and not TArray.Contains<Int64>(Pending, Id) then
        begin
          Result := 0;
          AReason:= 'unlisted';
          Break;
        end;
      end;
    end;
  end;
  if AReason = '' then Inc(FValueReadStats.Bound)
  else if AReason = 'result' then Inc(FValueReadStats.ResultVar)
  else if AReason = 'own-name' then Inc(FValueReadStats.OwnName)
  else if AReason = 'with-scope' then Inc(FValueReadStats.WithScope)
  else if AReason = 'member' then Inc(FValueReadStats.Member)
  else if AReason = 'ambiguous' then Inc(FValueReadStats.Ambiguous)
  else if AReason = 'not-found' then Inc(FValueReadStats.NotFound)
  else if AReason = 'routine' then Inc(FValueReadStats.Routine)
  else if AReason = 'qualified' then Inc(FValueReadStats.Qualified)
  else if AReason = 'unlisted' then Inc(FValueReadStats.Unlisted)
  else Inc(FValueReadStats.Unreadable);
end;

{ The element text of an inline array type, Marks reduced by its dimensions; False when AText is not one. }
function TakeInlineArray(var AText: string; var AMarks: Integer): Boolean;
const
  COf = ' of ';
begin
  var P:= AText.ToLower.LastIndexOf(COf);
  Result:= AText.StartsWith('array', True) and (P > 0);
  if not Result then Exit;
  Dec(AMarks, 1 + AText.CountChar(','));
  if AMarks < 0 then AMarks:= 0;
  AText:= Trim(Copy(AText, P + 1 + Length(COf), MaxInt));
end;

function TCallResolver.TypeOfInheritedReceiver(const ACallRef: TReference; const AReceiverExpr: string;
  var AText: TRcvTypeText): Int64;
const
  CImplicitRoot = 'TObject';
  CHeadLen = Length('inherited');
var
  Cls: TSymbol;
begin
  Result:= 0;
  Cls   := SymbolById(ACallRef.EnclosingSymbolId);
  var Depth:= 0;
  while (Cls.Id > 0) and (Cls.Kind <> skClass) and (Depth < MAX_LEXICAL_DEPTH) do
  begin
    Inc(Depth);
    Cls:= SymbolById(Cls.ParentId);
  end;
  if (Cls.Id <= 0) or (Cls.Kind <> skClass) then Exit;
  var Anc:= AncestorsOf(Cls.Id);
  if (Length(Anc) = 0) or (Anc[0].Ordinal <> 0) then AText.Text:= CImplicitRoot
  else if not Anc[0].Resolved or (Anc[0].SymbolId <= 0) then AText.Text:= NormalizeTypeLeaf(Anc[0].Name)
  else if SymbolById(Anc[0].SymbolId).Kind = skInterface then AText.Text:= CImplicitRoot
  else Result:= Anc[0].SymbolId;
  var Rest:= Trim(Copy(AReceiverExpr, CHeadLen + 1, MaxInt));
  if Rest = '' then Exit;
  { `inherited X` / `inherited X(a)`: X on the parent. A longer chain stays untyped. }
  var Stop:= Rest.IndexOf('(');
  if Stop >= 0 then
    Rest:= if Rest.EndsWith(')') and (Rest.IndexOf(')') = Length(Rest) - 1) then Copy(Rest, 1, Stop) else '';
  var Parent:= Result;
  Result:= 0;
  AText := Default(TRcvTypeText);
  if (Rest = '') or (Parent <= 0) or not IsIdentChain([Rest]) then Exit;
  Result:= TypeOfMember(Parent, Rest);
  if Result > 0 then Exit;
  var Conf: string;
  var Target:= LookupMethodOnType(Parent, Rest, 0, False, Conf);
  if (Target > 0) and (Conf = 'certain') then
    Result:= ResolveTypeNameToSymbol(SignatureReturnType(SymbolById(Target).Signature), SymbolById(Target).FileId);
end;

{ 1.71: a type text that is an inline `record ..` (packed or not), not a name. }
function IsInlineRecordText(const AText: string): Boolean;
begin
  Result:= AText.StartsWith('record ', True) or AText.StartsWith('packed record ', True);
end;

function TCallResolver.TypeOfRecordFieldPath(const ARef: TReference; var AText: TRcvTypeText): Int64;
const
  CMark  = '[]';
  KW_END = ' end';
var
  FileId : Int64;
  Params : TArray<string>; // 1.71: the generic parameters of the type the next field belongs to
  Args   : TArray<string>; // and the arguments the constant's type gave them, written in ArgFile
  ArgFile: Int64;

  { 1.71: a leaf that IS a parameter becomes its argument. }
  procedure TakeArgument(var ALeaf: string);
  begin
    for var I: Integer:= 0 to Min(High(Params), High(Args)) do
      if SameText(ALeaf, Params[I]) then
      begin
        ALeaf := Args[I];
        FileId:= ArgFile;
        Params:= nil;
        Args  := nil;
        Exit;
      end;
  end;

  { 1.71: Params / Args for the fields of AType, whose type text was ALeaf (`TGen<TPt>`, or `TGen<T>` inside a
    generic); none when the arguments cannot be carried. }
  procedure EnterInstance(AType: Int64; const ALeaf: string);
  begin
    var Own: TArray<string>:= GenericParamNames(SymbolById(AType).GenericParams);
    var Up: TArray<string>:= nil;
    var Passed: Boolean:= False;
    var Open: Integer:= Pos('<', ALeaf);
    if (Open > 1) and ALeaf.EndsWith('>')
       and HeritageArgsUp(Copy(ALeaf, Open + 1, Length(ALeaf) - Open - 1), Params, Args, Up, Passed) and not Passed then
      ArgFile:= FileId;
    if Length(Own) <> Length(Up) then
    begin
      Own:= nil;
      Up := nil;
    end;
    Params:= Own;
    Args  := Up;
  end;

  { Takes AMarks array levels off ATypeText, through named array types; the leaf's id. }
  function Step(const ATypeText: string; AMarks: Integer; out ALeaf: string): Int64;
  begin
    Result:= 0;
    ALeaf := Trim(ATypeText);
    TakeArgument(ALeaf);
    var Depth:= 0;
    while (AMarks > 0) or ALeaf.StartsWith('array', True) do
    begin
      Inc(Depth);
      if Depth > MAX_LEXICAL_DEPTH then
      begin
        ALeaf:= '';
        Exit;
      end;
      if TakeInlineArray(ALeaf, AMarks) then
      begin
        TakeArgument(ALeaf);
        Continue;
      end;
      var Named:= ResolveTypeNameToSymbol(ALeaf, FileId);
      if (Named <= 0) or (AMarks <= 0) then
      begin
        ALeaf:= '';
        Exit;
      end;
      var Sym:= SymbolById(Named);
      if Sym.Kind <> skTypeAlias then
      begin
        ALeaf:= '';
        Exit;
      end;
      ALeaf := Trim(Sym.Signature);
      FileId:= Sym.FileId;
      Params:= nil;
      Args  := nil;
    end;
    Result:= ResolveTypeNameToSymbol(ALeaf, FileId);
    EnterInstance(Result, ALeaf);
  end;

  { 1.71: the constant or variable whose initializer holds ARef, when its type is an inline record that owns its
    fields: the last declaration of the scope that starts before ARef. 0 otherwise. }
  function InlineRecordOwner: Int64;

    function Before(ALine1, ACol1, ALine2, ACol2: Integer): Boolean;
    begin
      Result:= (ALine1 < ALine2) or ((ALine1 = ALine2) and (ACol1 < ACol2));
    end;

  begin
    Result:= 0;
    var Last: TSymbol:= Default(TSymbol);
    var Kids: TList<TSymbol>:= ChildrenOf(ScopeSymbolAt(ARef).Id);
    if Kids = nil then Exit;
    for var S: TSymbol in Kids do
      if (S.Kind in [skConstDecl, skVarDecl, skLocalVar]) and (S.FileId = ARef.FileId)
         and Before(S.StartLine, S.StartCol, ARef.StartLine, ARef.StartCol)
         and Before(Last.StartLine, Last.StartCol, S.StartLine, S.StartCol) then Last:= S;
    if (Last.Id > 0) and (DeclaredTypeId(Last.Signature, Last, Last.FileId) = Last.Id) then Result:= Last.Id;
  end;

  function Marks(const ASeg: string; out AName: string): Integer;
  begin
    AName := ASeg;
    Result:= 0;
    while AName.EndsWith(CMark) do
    begin
      Inc(Result);
      AName:= Copy(AName, 1, Length(AName) - Length(CMark));
    end;
  end;

begin
  Result:= 0;
  if ARef.ReceiverText = '' then Exit;
  FileId := ARef.FileId;
  ArgFile:= FileId;
  Params := nil;
  Args   := nil;
  var Name, Leaf: string;
  var Mk: Integer;
  { 1.71: `record .. end` / `record .. end.P`: no type name, the declaration itself is the type }
  var InlineEnd: Integer:= ARef.ReceiverText.ToLower.LastIndexOf(KW_END) + Length(KW_END);
  var AsInline: Boolean:= IsInlineRecordText(ARef.ReceiverText) and (InlineEnd >= Length(KW_END))
    and ((InlineEnd = Length(ARef.ReceiverText)) or (ARef.ReceiverText.Chars[InlineEnd] = '.'));
  var Segs:= (if AsInline then 'record' + ARef.ReceiverText.Substring(InlineEnd) else ARef.ReceiverText).Split(['.']);
  if AsInline then Result:= InlineRecordOwner
  else
  begin
    Mk    := Marks(Segs[0], Name);
    Result:= Step(Name, Mk, Leaf);
  end;
  for var i:= 1 to High(Segs) do
  begin
    if Result <= 0 then
    begin
      { Off this index: the library walks what is left, unless an array level is in it. }
      if (Leaf = '') or Segs[i].Contains(CMark) then
      begin
        Leaf:= '';
        Break;
      end;
      AText.Pending:= if AText.Pending = '' then Segs[i] else AText.Pending + '.' + Segs[i];
      Continue;
    end;
    Mk:= Marks(Segs[i], Name);
    var M:= NearestClassMember(Result, Name);
    if M.Id <= 0 then Exit(0);
    FileId:= M.FileId;
    Result:= Step(M.Signature, Mk, Leaf);
  end;
  if Result <= 0 then AText.Text:= Leaf;
end;

procedure TCallResolver.ResolveIndexAccess(const ARef: TReference; var AEdge: TCallEdge);
var
  RcvText: TRcvTypeText;
begin
  AEdge.ReceiverText:= ARef.ReceiverText;
  if ARef.ReceiverText = '' then Exit;
  FIndexDefaultProp := 0;
  FIndexDefaultOwner:= 0;
  if SameText(ARef.ReceiverText, 'Self') then
  begin
    { `Self[0]`: the enclosing class's own chain, with no library fallback. }
    var Owner: Int64:= SymbolById(ARef.EnclosingSymbolId).ParentId;
    var Chain: TArray<Int64>:= [Owner];
    for var A: TTypeAncestor in AncestorsOf(Owner) do
      if A.Resolved and (A.SymbolId > 0) then Chain:= Chain + [A.SymbolId];
    for var Id: Int64 in Chain do
    begin
      if (Id <= 0) or (FIndexDefaultProp > 0) then Break;
      var Kids: TList<TSymbol>:= ChildrenOf(Id);
      if Kids <> nil then
        for var P: TSymbol in Kids do
          if (P.Kind = skProperty) and SameText(P.Directives, PROPERTY_INDEXED_DIRECTIVE + ' ' + PROPERTY_DEFAULT_DIRECTIVE) then
          begin
            FIndexDefaultProp := P.Id;
            FIndexDefaultOwner:= Owner;
            Break;
          end;
    end;
  end
  else
    TypeOfSelectorChain(ARef, ARef.ReceiverText + '[0]', RcvText);
  var PropId: Int64:= FIndexDefaultProp;
  FIndexDefaultProp:= 0;
  if PropId <= 0 then
  begin
    { 1.65 EXT165-RES X1: no project default property -- a receiver of a LIBRARY type (`L[0]`, `DS.Fields[0]`,
      `TRxList(O)[0]`) names the library's default property (refs.external_target), as `L.Items[0]` names it;
      the property's own index (`L.Items[0]`), an array, a string and a project type stay unbound
      (BindExternally, TLibraryOracle.Bind on REF_NAME_INDEX_ACCESS). Self is the project's. }
    if not SameText(ARef.ReceiverText, 'Self') then
    begin
      var Saved  : TWithScopeStats:= FWith.Stats;
      var LibText: TRcvTypeText;
      var LibId  : Int64:= TypeReceiver(ARef, ARef.ReceiverText, LibText);
      FWith.Stats      := Saved;
      FIndexDefaultProp:= 0;
      { 1.67 COPYBIND-167: a receiver of a COND-SEL copy type (`L[0]`, L: TList<TFoo> from a copied
        System.Generics.Collections): its element is typed through the library collection rule, so no default
        property was recorded -- the copy's own default property answers `[]` locally, as COND-ORACLE binds a
        copy's members, instead of the shadowed library name nothing would answer any more. }
      if (LibId > 0) and FCopyFiles.ContainsKey(SymbolById(LibId).FileId) then
      begin
        PropId:= DefaultIndexedProperty(LibId);
        if PropId > 0 then FIndexDefaultOwner:= LibId;
      end;
      if PropId <= 0 then
      begin
        FOracle.OwnUses:= FileOwnUses(ARef.FileId);
        try
          AEdge.ExternalTarget:= BindExternally(ARef, ARef.ReceiverText, LibId, LibText);
        finally
          FOracle.OwnUses:= nil;
        end;
        if AEdge.ExternalTarget <> '' then AEdge.ExternalKind:= FOracle.LastKind;
        { 1.69 COND-ORACLE-REST: `D[0]`, D of a LIBRARY descendant of a COND-SEL copied class -- the oracle found
          the default property in the copy (LastLocalId): that is this index's symbol, not the library name. }
        PropId:= CopyDefaultProperty(AEdge);
      end;
    end;
    if PropId <= 0 then Exit;
  end;
  var Prop: TSymbol:= SymbolById(PropId);
  if Prop.Id <= 0 then Exit;
  AEdge.TargetSymbolId      := Prop.Id;
  AEdge.Confidence          := 'certain';
  AEdge.ReceiverTypeSymbolId:= FIndexDefaultOwner;
  AEdge.ReceiverTypeText    := SymbolById(FIndexDefaultOwner).Name;
  { The mode: `:=` right after the bracket group (EndCol is the column just past `]`) writes. }
  AEdge.MemberMode:= 'read';
  var Lines: TStringList:= LinesOf(ARef.FileId);
  if (Lines <> nil) and (ARef.EndLine >= 1) and (ARef.EndLine <= Lines.Count) then
  begin
    var Line: string:= Lines[ARef.EndLine - 1];
    var P: Integer:= Max(ARef.EndCol, 1);
    while (P <= Length(Line)) and CharInSet(Line[P], [' ', #9]) do Inc(P);
    if (P < Length(Line)) and (Line[P] = ':') and (Line[P + 1] = '=') then AEdge.MemberMode:= 'write';
  end;
  var Acc: TSymbol:= ResolveAccessor(Prop, AEdge.MemberMode);
  if Acc.Id > 0 then
  begin
    AEdge.AccessorSymbolId:= Acc.Id;
    AEdge.AccessorKind    := (if Acc.Kind = skField then 'field' else 'method');
  end;
end;

procedure TCallResolver.ResolveDeclaredMember(const ARef: TReference; var AEdge: TCallEdge);
var
  Text: TRcvTypeText;
begin
  Text := Default(TRcvTypeText);
  AEdge.ReceiverText:= ARef.ReceiverText;
  var Owner: Int64:= 0;
  if SameText(ARef.Kind, REF_KIND_REC_FIELD) then Owner:= TypeOfRecordFieldPath(ARef, Text)
  else
    for var S in FileTypesOf(ARef.FileId) do
      if SameText(S.QualifiedName, ARef.ReceiverText) then
      begin
        Owner:= S.Id;
        Break;
      end;
  AEdge.ReceiverTypeSymbolId:= Owner;
  if Owner > 0 then
  begin
    var M:= NearestClassMember(Owner, ARef.NameText);
    if M.Id > 0 then
    begin
      AEdge.TargetSymbolId:= M.Id;
      AEdge.Confidence    := 'certain';
      AEdge.ValueOnly     := True;
      Exit;
    end;
  end;
  if ARef.ReceiverText <> '' then
  begin
    FOracle.OwnUses:= FileOwnUses(ARef.FileId); // 149 RB2 item 3: a library tie is re-decided on the file's own uses
    try
      AEdge.ExternalTarget:= BindExternally(ARef, ARef.ReceiverText, Owner, Text);
    finally
      FOracle.OwnUses:= nil;
    end;
  end;
  if AEdge.ExternalTarget <> '' then AEdge.ExternalKind:= FOracle.LastKind; // D08 / D10 mark
end;

function TCallResolver.ResolveOne(const ACallRef: TReference): TCallEdge;
var
  Lines   : TStringList;
  Line    : string     ;
  Rcv     : string     ;
  TypeId  : Int64      ;
  Conf    : string     ;
  Target  : Int64      ;
  ArgCount: Integer    ;
  ArgsKnown: Boolean   ;
  RcvType : TRcvTypeText;
begin
  if MultiHostRef(ACallRef) then Exit(AcrossHostsCall(ACallRef)); { v151 INC (OQ18) }
  Result:= Default(TCallEdge);
  Result.RefId:= ACallRef.Id;
  Result.TargetSymbolId      := 0;
  Result.ReceiverTypeSymbolId:= 0;
  Result.Confidence          := '';
  { rb5-ovl: no site until the arguments are counted below. }
  FSiteLines      := nil;
  FSiteShapesState:= 0;

  if ACallRef.NameText = '' then Exit;

  { 1.52 EXTGAPS2 (HB6): an `exports` entry names a routine the way a bare / qualified call does,
    so it binds by the call ladder -- but identity only (ValueOnly): refs.symbol_id, no call edge. }
  if SameText(ACallRef.Kind, REF_KIND_EXPORT) then
  begin
    var AsCall: TReference:= ACallRef;
    AsCall.Kind:= REF_KIND_CALL;
    Result:= ResolveOne(AsCall);
    Result.RefId    := ACallRef.Id;
    Result.ValueOnly:= True;
    Exit;
  end;

  if SameText(ACallRef.Kind, REF_KIND_PROP_SPEC) or SameText(ACallRef.Kind, REF_KIND_REC_FIELD) then
  begin
    ResolveDeclaredMember(ACallRef, Result);
    Exit;
  end;
  if SameText(ACallRef.Kind, REF_KIND_INDEX_ACCESS) then
  begin
    ResolveIndexAccess(ACallRef, Result); // 1.52 RENFACT: `Bag[0]` -> the default property
    Exit;
  end;

  // 1. the receiver expression left of '.M'. T-11 (extractor 1.25.0): the
  // parser records it from the CST in refs.receiver_text, which is the FACT --
  // whole across line breaks and true for the parse even when the file has
  // changed since. Only a row without it (a bare call, a pre-1.25 parse) falls
  // back to reading the source line.
  Rcv  := ACallRef.ReceiverText;
  Lines:= LinesOf(ACallRef.FileId);
  if (Rcv = '') and (Lines <> nil) and (ACallRef.StartLine >= 1) and (ACallRef.StartLine <= Lines.Count) then
  begin
    Line:= Lines[ACallRef.StartLine - 1];
    Rcv := ExtractReceiverExpr(Line, ACallRef.StartCol);
  end;
  { v20: hand the receiver text back so ResolveCallTargets can persist it. Set
    HERE, immediately after it is computed and before any of the resolution
    rungs can Exit, so every return path carries it -- a path that leaves
    earlier legitimately has '' (no name, or no readable source line). This is a
    pure record write; the value was already being computed and dropped. }
  Result.ReceiverText:= Rcv;
  { A receiver derived from a line that no longer corresponds to this ref is a
    GUESS, not a fact. Flag it so ResolveCallTargets withholds the write and the
    stored value -- computed against the source that actually produced the ref --
    survives. Resolution below still runs: a name-based rung can be right even
    when the source line is unusable. }
  Result.ReceiverUnknown:= (ACallRef.ReceiverText = '') and FileIsStale(ACallRef.FileId); { T-11: a parse fact is never a guess }
  { v159 RESOLVE: no receiver from the parse nor the line, yet a '.' precedes the name (a chain
    continued from an earlier line past the receiver_text cap): a member of a receiver nothing
    here can type. Declined -- never bound as the bare call it is not. }
  if (Rcv = '') and (ACallRef.ReceiverText = '') and not FileIsStale(ACallRef.FileId)
     and DotQualifiedName(Lines, ACallRef.StartLine, ACallRef.StartCol) then Exit;

  // 1b. B1: count the arguments at this site, from the same cached lines. Unlike
  // the receiver scan -- which reads LEFT and cannot leave the line -- an
  // argument list reads RIGHT and legitimately spans lines, so this is given the
  // whole file rather than the single line.
  ArgCount:= CountCallArgs(Lines, ACallRef.StartLine, ACallRef.StartCol, ArgsKnown);
  { 1.61 EXT item 11: an implied for-in member is spanned on the ITERABLE, so the text after the
    span is the iterable's own arguments (`for X in Make(1) do`); the compiler's call takes none. }
  if (Lines <> nil) and (ACallRef.StartLine >= 1) and (ACallRef.StartLine <= Lines.Count)
     and IsForInImplicitSite(ACallRef.NameText, ACallRef.ReceiverText, Lines[ACallRef.StartLine - 1], ACallRef.StartCol) then
  begin
    ArgCount := 0;
    ArgsKnown:= True;
  end;
  FSiteRef     := ACallRef;
  FSiteLines   := Lines;
  FSiteArgCount:= if ArgsKnown then ArgCount else -1;

  // 1c. NESTED-CALL RESOLUTION: a BARE call is resolved by Delphi's lexical
  // scope chain BEFORE any receiver typing, because the innermost declaration
  // wins outright -- a nested routine shadows a same-named method of the
  // enclosing class, so consulting the class first would answer the wrong one.
  // Falls through untouched when no scope on the chain declares the name, which
  // is the common case (an intrinsic, an RTL call, a unit-level routine).
  if Rcv = '' then
  begin
    { 1b'. THE WITH SCOPE (1.8.0, D14) is nearer still: inside `with A do`, a
      bare M that A's type declares IS A.M, whatever the lexical chain, the
      class or the unit say. Before this rung a bare call in a with body bound
      to the ENCLOSING class's same-named method -- the one the compiler does
      not pick. When the with scope decides (bound, or declined), nothing below
      may run for the call. }
    if BareCallInNearScopes(ACallRef, ArgCount, ArgsKnown, Result) then Exit;
    { 1c'. 1.68 EXT168-PARSE2 (P2-2): `PLocBytes(@X)^` / `PDoubleBytes(AMemory).B[8]` (MStreams.pas) -- a
      one-argument bare call naming a type the enclosing routine chain declares is a HARD CAST, not an
      unbound call. Nothing nearer claimed the name (with scope, nested routine), and a routine-local
      declaration is nearer than the class and the unit, so it is decided here: identity only (ValueOnly)
      -- refs.symbol_id = the local type, no call_edges row; RefStaticType then types it 'cast'. }
    if SameText(ACallRef.Kind, REF_KIND_CALL) and ArgsKnown and (ArgCount = 1) then
    begin
      Target:= LocalCastTypeAt(ACallRef);
      { 1.69 EXT169-RES-A (HARDCAST-TYPE): the same hard cast to a UNIT-LEVEL or imported type (`TShape(pObj)`,
        `PInt(pP)^`, `TOther(pObj)`), when nothing nearer can own the name -- see UnitCastTypeAt. }
      if Target = 0 then Target:= UnitCastTypeAt(ACallRef);
      if Target > 0 then
      begin
        Result.TargetSymbolId:= Target;
        Result.Confidence    := 'certain';
        Result.ValueOnly     := True;
        Exit;
      end;
    end;
    { 1.69 EXT169-RES-A (PROCVAR-TYPES): `GHook();` / `FHook;` -- a bare call whose name the scope chain answers
      with a VALUE (local, parameter, field, unit var) calls the procedural variable: identity only, the value is
      the target (RefStaticType types it from its declaration), no call_edges row. }
    if SameText(ACallRef.Kind, REF_KIND_CALL) then
    begin
      var ValDecl: TSymbol;
      ValueDeclaredText(ACallRef, ACallRef.NameText, False, ValDecl);
      if (ValDecl.Id > 0) and (ValDecl.Kind in [skLocalVar, skParam, skField, skVarDecl]) then
      begin
        Result.TargetSymbolId:= ValDecl.Id;
        Result.Confidence    := 'certain';
        Result.ValueOnly     := True;
        Exit;
      end;
    end;
  end;

  // 2. type the receiver -> a class/interface/record symbol id.
  TypeId:= TypeReceiver(ACallRef, Rcv, RcvType);
  Result.ReceiverTypeSymbolId:= TypeId; // 0 when the receiver type is unknown
  { 151 RB-A X4-r: a bare / Self call in a routine that is not a method is typed by kind 1 as the
    routine's parent -- the PROGRAM (.dpr) or UNIT symbol. Rung 3 may still find the routine there
    (the bind is unchanged), but the edge must not claim a receiver the source never wrote: rung 4
    clears it for the same reason. Pinned by tests\callresolve\DLTester DLT.CR.X4rDprReceiver. }
  if (TypeId > 0) and ((Rcv = '') or SameText(Rcv, 'Self'))
    and (SymbolById(TypeId).Kind in [skUnit, skProgram, skPackage]) then
    Result.ReceiverTypeSymbolId:= 0;
  { Item 4: the declared type TEXT, set here so every exit below carries it
    (spec s.4.1): '' for a bare / Self receiver and for one nothing types. }
  Result.ReceiverTypeText:= RcvType.Text + (if (RcvType.Text <> '') and (RcvType.Pending <> '') then '.' + RcvType.Pending else '');
  if (Rcv <> '') and not SameText(Rcv, 'Self') then
    if TypeId > 0 then Inc(FReceiverStats.TypedLocal)
    else if RcvType.Text <> '' then Inc(FReceiverStats.TypedByNameOnly)
    else Inc(FReceiverStats.Untyped);

  // 3. look the method up on the resolved type + its ancestor chain.
  if TypeId > 0 then
  begin
    Target:= LookupMethodOnType(TypeId, ACallRef.NameText, ArgCount, ArgsKnown, Conf);
    if Target <= 0 then Target:= LookupMethodOnType(ReExportedType(TypeId), ACallRef.NameText, ArgCount, ArgsKnown, Conf);
    if Target > 0 then
    begin
      Result.TargetSymbolId:= Target;
      Result.Confidence    := Conf;
      { 1.52 EXTGAPS (HBROOTS item 5): `H.OnEvt := H.Handler` names a PROCEDURE without calling
        it -- a procedure has no value, so as the whole right-hand side of `:=` it is its address
        (an event binding). A function stays a call (its value is the common reading).
        1.68 EXT168-GH24ADDR (GitHub #24): a CERTAIN address site earns a call_edges row of kind
        'address' (the store writes refs.symbol_id with it, as the identity-only bind did);
        an ambiguous one keeps the 1.52 identity-only bind (ValueOnly), no edge. }
      if SameText(ACallRef.Kind, 'member-access') and IsAddressTakenProcedure(ACallRef, Target) then
        if SameText(Conf, 'certain') then
        begin
          Result.EdgeKind:= CALL_EDGE_KIND_ADDRESS;
          Inc(FAddressEdges);
        end
        else Result.ValueOnly:= True;
      Exit;
    end;
    { 3b. PROPERTY / FIELD (2026-09-16, property-refs-resolve). A member-access
      ref that names no routine on the typed receiver may name a property or
      field, and until now that was the end of it: the ref stayed unbound and a
      public property with 207 dependents reported "0 place(s)" when removed.
      Only for member-access refs -- a 'call' ref naming a property would be a
      parse oddity, not a call -- and only with a typed receiver: a bare name
      inside the class is a 'read'/'write' ref, out of scope here. The owner's
      ruling: a READ is also a call to the getter, a WRITE to the setter; a
      field-backed accessor is a use of that field. The mode and accessor ride
      on the edge; ResolveCallTargets decides what each earns. }
    if SameText(ACallRef.Kind, 'member-access') then
    begin
      var Member: TSymbol:= LookupMemberOnType(TypeId, ACallRef.NameText);
      if Member.Id > 0 then
      begin
        Result.TargetSymbolId:= Member.Id;
        Result.Confidence    := 'certain';
        Result.MemberMode    := MemberAccessMode(ACallRef);
        if Result.MemberMode = '' then Result.MemberMode:= 'read';
        if Member.Kind = skProperty then
        begin
          var Acc: TSymbol:= ResolveAccessor(Member, Result.MemberMode);
          if Acc.Id > 0 then
          begin
            Result.AccessorSymbolId:= Acc.Id;
            Result.AccessorKind    := (if Acc.Kind = skField then 'field' else 'method');
          end;
        end;
        Exit;
      end;
    end;
  end;

  { 3c. ENUM VALUE through a qualified receiver (2026-09-23,
    enum-value-ref-binding, spec rule R6). `TEnum.value` types its receiver to
    the enum -- enums joined GetTypeCandidates on 2026-08-30 -- then finds no
    routine and no property/field, and until now fell out unbound; the store's
    routine branch then refused it (QIsRoutine) and wrote NOTHING, so
    refs.symbol_id stayed NULL. `Unit.value` never types at all.

    Placed AFTER 3b and BEFORE rung 4 on purpose: a routine or a property on the
    receiver still wins, and rungs 4/5 still see the ref when this does not fire.
    Gated on the name map first, so the common case costs one dictionary miss.

    `Rcv <> ''` is load-bearing rather than tidiness: TypeReceiver returns the
    ENCLOSING CLASS for a bare or `Self` receiver, so without it a bare call
    could reach this rung carrying a receiver the source never wrote.

    Marks the edge ValueOnly -- refs.symbol_id and nothing else: no call_edges
    row (CanBeCallTarget stays routine-only) and no member_accesses row (an enum
    value carries no mode and no accessor to record).

    3d. UNIT-QUALIFIED VAR / CONST (2026-09-24, D22, resolver 1.9.0-alpha), the
    rest of `Unit.value` and the value twin of rung 4b: `uStyles.SkipRefresh`,
    read or written -- the extractor emits the write as a member-access too, with
    no separate `write` ref. 4 unbound sites on ORM3 CLIENT at 1.8.0, all writes.
    NOT ValueOnly (ruling R15): a unit variable IS read or written, and an
    identity-only binding made `find-callers --resolved` call every write a
    read. It carries a MemberMode exactly as 3b's dotted field/property does, so
    the store writes refs.symbol_id AND a member_accesses row (mode, no
    accessor, no call edge). Both rungs live in QualifiedValueTarget, 3c first;
    FUnitValueBound moving is how 3d's answer is told from 3c's. }
  if SameText(ACallRef.Kind, 'member-access') and (Rcv <> '') then
  begin
    var UnitValuesBefore: Int64:= FUnitValueBound;
    Target:= QualifiedValueTarget(ACallRef, Rcv, TypeId);
    if Target > 0 then
    begin
      Result.TargetSymbolId:= Target;
      Result.Confidence    := 'certain';
      if FUnitValueBound > UnitValuesBefore then
      begin
        Result.MemberMode:= MemberAccessMode(ACallRef);
        if Result.MemberMode = '' then Result.MemberMode:= 'read';
      end
      else
      begin
        { 150-RS2 (3) / 150-RB2-b: rung 3c (`TCmd.cmdLoad`) gets the use edge its bare form gets from
          ResolveEnumValueRefs -- a member_accesses row with the mode, receiver = the declaring enum /
          class / record. ValueOnly stays set: the store counts it on the values line, not as an edge. }
        var Mode: string:= MemberAccessMode(ACallRef);
        var Use: TCallEdge:= ValueUseEdge(ACallRef, Target, if Mode = '' then 'read' else Mode);
        Result.MemberMode:= Use.MemberMode; // '' (identity only) for a routine-local value
        if Use.ReceiverTypeSymbolId > 0 then Result.ReceiverTypeSymbolId:= Use.ReceiverTypeSymbolId;
        Result.ValueOnly := True;
      end;
      Exit;
    end;
  end;

  // 4. OPTION 4 -- the UNIT-LEVEL rung, and the LAST one. Reached only for a
  // BARE call that no nearer scope claimed: not a nested routine, and not a
  // method of the enclosing class or its ancestors. That ordering is the whole
  // correctness argument -- running this earlier would rebind calls that today
  // resolve correctly to a method.
  //
  // A DOTTED call is excluded outright. `Obj.Format` names a member of Obj and
  // must never bind to a free `Format`, so the guard is Rcv = '' and not merely
  // "the receiver failed to type": an unresolvable receiver is unknown, not
  // absent, and treating the two alike is how a resolver invents edges.
  //
  // Note this is now also the path for a bare call whose receiver typing yielded
  // nothing at all (TypeId = 0) -- previously an early Exit. A free routine
  // calling another free routine in a unit it uses has no receiver to type, and
  // that shape was the larger half of what this rung recovers.
  //
  // 4b. UNIT-QUALIFIED FREE ROUTINE (2026-09-23, ENG-16, resolver 1.8.0-alpha),
  // the one dotted shape this rung does take. `Pipes.Commands.DispatchCommand(...)`
  // names a routine THROUGH ITS UNIT: the receiver is a unit, not a value, so it
  // never types, rung 3c is for enum values only, and until now these sites fell
  // out unbound -- 6 sites on ORM3 CLIENT at 1.7.0. The routine twin of 3c's
  // `Unit.value` half; LookupUnitQualifiedRoutine declines unless receiver
  // typing answered 0 (a receiver that TYPED is a value, and a routine missing
  // from its type must not be looked up in a unit instead) and unless the
  // receiver resolves to exactly one unit that nothing nearer shadows.
  { 4-. 2.2 X6 (b): the latest unit in uses order that declares the name declares a procedural VARIABLE
    (ELowLevel.FreeAndNil after System.SysUtils): the call goes through it -- identity only, like rung 1c''. }
  if (Rcv = '') and SameText(ACallRef.Kind, REF_KIND_CALL) then
  begin
    Target:= UsedUnitValueWinner(ACallRef);
    if Target > 0 then
    begin
      Result.ReceiverTypeSymbolId:= 0;
      Result.TargetSymbolId      := Target;
      Result.Confidence          := 'certain';
      Result.ValueOnly           := True;
      Exit;
    end;
  end;
  Target:= if Rcv = '' then LookupUnitLevelRoutine(ACallRef.FileId, ACallRef.NameText, ACallRef.StartLine, ArgCount, ArgsKnown, Conf) else LookupUnitQualifiedRoutine(ACallRef, Rcv, TypeId, ArgCount, ArgsKnown, Conf);
  if Target > 0 then
  begin
    // ReceiverTypeSymbolId is CLEARED, matching the lexical rung above. For a
    // bare call inside a method, TypeReceiver returns the enclosing class --
    // the implicit Self, not a receiver the source wrote. Leaving it set would
    // record "this call went through a TFoo receiver" for a call that has no
    // receiver at all, and the two bare-call rungs would disagree about the
    // same field. A unit receiver has no type either.
    Result.ReceiverTypeSymbolId:= 0;
    Result.TargetSymbolId:= Target;
    Result.Confidence    := Conf;
  end;

  { 4c. E-RECV-UNDECIDABLE D01: a receiver typed BY NAME to a type this index does not
    hold, and a PROJECT helper for that name in scope (`LIni.ReadBoolean`, MSCTYPES'
    TMemIniFileHelper on the library's TMemIniFile). Before rung 5 on purpose: in Delphi
    a helper's method hides a same-named method of the type it helps, so the library is
    asked only for what the helper does not declare.
    1.71 USESSUFFIX: also for a receiver typed to a type of that very name whose helper edge names no symbol
    (Vcl.Skia's TSkBitmapHelper): no method or member of the type answered above. }
  if (Result.TargetSymbolId = 0) and ((TypeId = 0) or SameText(SymbolById(TypeId).Name, RcvType.Text)) and (Rcv <> '') and (RcvType.Pending = '') then
  begin
    Target:= LookupLibraryTypeHelper(ACallRef, RcvType.Text, ArgCount, ArgsKnown, Conf);
    if Target > 0 then
    begin
      Result.TargetSymbolId:= Target;
      Result.Confidence    := Conf;
      Exit;
    end;
  end;

  { 4d. 1.68 EXT168-PROCVAR: a CALL through a procedure-typed SLOT -- `vF(1)` on a local,
    `pF(2)` on a parameter, `FOnPing(Self)` on a field, `pT[0].GetVal(1)` on a record field, a
    global of the own unit -- names that slot, and no routine rung above found a routine of the
    name. The slot is nearer than anything a library declares, so this runs before rung 5. The
    identity only (ValueOnly): refs.symbol_id = the slot, no call_edges row (a call edge targets a
    routine; the routine bound INTO the slot is indirect_edges' job). }
  if (Result.TargetSymbolId = 0) and BindProceduralSlot(ACallRef, Rcv, TypeId, Result) then Exit;


  // 5. v21 CROSS-DB, and it runs LAST for a reason: only a call this index could
  // not resolve locally is offered to another index. A local answer always wins,
  // so adding a library store can never change an edge that already existed.
  //
  // The answer is a qualified NAME, not an id. call_edges.target_symbol_id is a
  // NOT NULL FK into THIS db's symbols, so an edge to a library symbol cannot be
  // written at all; the name lands on refs.external_target instead. See the v21
  // note in Migrate for why the alternative (nullable FK + target_qname) was
  // rejected.
  //
  // Item 4 (resolver 1.16.0-alpha): through the library oracle, for a VALUE
  // receiver typed by name too, and called with no store open as well -- the
  // oracle then counts the site as no-store at once, which is the number the
  // `receivers:` line exists to print.
  { 5a. 1.61 EXT item 11: an implied for-in member over an array / string / set is the
    compiler's own enumeration -- a built-in, never an unresolved call. After every project
    rung (a local answer always wins), before the library, which declares nothing for it. }
  if Result.TargetSymbolId = 0 then
  begin
    Result.ExternalTarget:= ForInIntrinsicTarget(ACallRef, Rcv, RcvType);
    if Result.ExternalTarget <> '' then
    begin
      Result.ExternalKind:= EXTERNAL_KIND_INTRINSIC;
      Exit;
    end;
  end;
  if Result.TargetSymbolId = 0 then
  begin
    FOracle.OwnUses:= FileOwnUses(ACallRef.FileId); // 149 RB2 item 3: a library tie is re-decided on the file's own uses
    try
      Result.ExternalTarget:= BindExternally(ACallRef, Rcv, TypeId, RcvType);
    finally
      FOracle.OwnUses:= nil;
    end;
    if Result.ExternalTarget <> '' then Result.ExternalKind:= FOracle.LastKind // D08 / D10 mark
    else if not BindCompilerName(ACallRef, Rcv, Result) { 2.2 X3 / X4: a namespace segment, a System intrinsic }
            and not ((Rcv = '') and BindBareIntrinsic(ACallRef, TypeId, Result)) then { 2.2 X6 (c): `Length(S)` }
      KeepStoredExternal(ACallRef, Result); { 1.52 EXTR: no library store -> keep, never clear }
    AdoptCopyAnswer(ACallRef, ArgCount, ArgsKnown, Result); { 1.67 COND-ORACLE: an answer from a project copy is local }
    { BindHead typed a head the project could not: that text is the fact now. }
    if (Result.ReceiverTypeText = '') and (RcvType.Text <> '') then
      Result.ReceiverTypeText:= RcvType.Text;
  end;
end;

function TCallResolver.TargetStaticType(const ATarget: TSymbol): TRefStaticType;
var
  TypeText: string;
begin
  if FTargetStaticTypes.TryGetValue(ATarget.Id, Result) then Exit;
  Result  := Default(TRefStaticType);
  TypeText:= '';
  case ATarget.Kind of
    skFunction, skMethod:
    begin
      TypeText  := SignatureReturnType(ATarget.Signature);
      Result.Via:= 'result';
    end;
    skProperty, skField:
    begin
      TypeText  := ATarget.Signature;
      Result.Via:= 'member';
    end;
    skVarDecl, skConstDecl, skParam:
    begin
      TypeText  := ATarget.Signature;
      Result.Via:= 'decl';
    end;
    skLocalVar:
    begin
      TypeText  := LocalTypeText(ATarget);
      Result.Via:= if ATarget.Signature = '' then 'inline' else 'decl';
    end;
    skEnumValue:
    begin
      Result.TypeSymbolId:= ATarget.ParentId;
      Result.TypeQName   := if ATarget.ParentId > 0 then SymbolById(ATarget.ParentId).QualifiedName else '';
      Result.Via         := 'decl';
    end;
  end;
  if TypeText <> '' then
  begin
    { In the DECLARING unit's scope, where the type is written, as TypeOfFunctionResult does. }
    Result.TypeSymbolId:= ResolveTypeNameToSymbol(TypeText, ATarget.FileId);
    Result.TypeQName   := if Result.TypeSymbolId > 0 then SymbolById(Result.TypeSymbolId).QualifiedName
                          else NormalizeTypeLeaf(TypeText);
  end;
  if Result.TypeQName = '' then Result:= Default(TRefStaticType);
  FTargetStaticTypes.Add(ATarget.Id, Result);
end;

function TCallResolver.RefStaticType(const ARef: TReference; AReceiverTypeId: Int64;
  const AReceiverTypeText: string; out AType: TRefStaticType): Boolean;
const
  CTOR_NAME  = 'Create';
  RESULT_VAR = 'Result';
var
  Target  : TSymbol;
  RcvText : TRcvTypeText;
  WithType: Int64;
  WithKind: TWithMemberKind;
begin
  AType:= Default(TRefStaticType);
  if ARef.SymbolId > 0 then
  begin
    Target:= SymbolById(ARef.SymbolId);
    if Target.Kind = skConstructor then
    begin
      AType.TypeSymbolId:= if AReceiverTypeId > 0 then AReceiverTypeId else Target.ParentId;
      AType.Via         := 'ctor';
    end
    else if SameText(ARef.Kind, REF_KIND_CALL) and (Target.Kind in [skClass, skInterface, skRecord, skEnum, skTypeAlias]) then
    begin
      AType.TypeSymbolId:= Target.Id; { a hard cast the enum-cast stream bound }
      AType.Via         := 'cast';
    end
    else
      AType:= TargetStaticType(Target);
    if (AType.TypeQName = '') and (AType.TypeSymbolId > 0) then
      AType.TypeQName:= SymbolById(AType.TypeSymbolId).QualifiedName;
  end
  else if ARef.ReceiverText <> '' then
  begin
    { An unbound Create on a typed receiver: a constructor no project symbol declares.
      A '.' in the text is a chain the ladder did not finish: no type. }
    if SameText(ARef.NameText, CTOR_NAME) and (AReceiverTypeText <> '') and not AReceiverTypeText.Contains('.') then
    begin
      { 1.67 COPYBIND-167: `TList<X>.Create` keeps its type arguments, so the GENERIC TList answers, never a
        non-generic type of the name (System.Classes.TList in a project copy). }
      var CtorText: string:= if ARef.ReceiverText.StartsWith(AReceiverTypeText + '<', True) then ARef.ReceiverText else AReceiverTypeText;
      AType.TypeSymbolId:= if AReceiverTypeId > 0 then AReceiverTypeId else ResolveTypeNameToSymbol(CtorText, ARef.FileId);
      AType.TypeQName   := if AType.TypeSymbolId > 0 then SymbolById(AType.TypeSymbolId).QualifiedName else AReceiverTypeText;
      AType.Via         := 'ctor';
    end;
  end
  else if SameText(ARef.NameText, RESULT_VAR) then
  begin
    AType.TypeSymbolId:= TypeReceiverCore(ARef, RESULT_VAR, RcvText);
    AType.TypeQName   := if AType.TypeSymbolId > 0 then SymbolById(AType.TypeSymbolId).QualifiedName else RcvText.Text;
    AType.Via         := 'result';
  end
  else if SameText(ARef.Kind, REF_KIND_CALL) and FNameToCands.ContainsKey(LowerCase(ARef.NameText))
          and (WithScopeAt(ARef, ARef.StartLine, ARef.StartCol, ARef.NameText, WithType, WithKind) = wvNone) then
  begin
    { 149-RB1 (145 gaps b): inside `with U do TBox(1)` the name may be U's member, which the compiler reads
      before the type; only a with scope that proves no layer declares it (wvNone) lets the cast stand. }
    AType.TypeSymbolId:= VisibleCastType(ARef);
    if AType.TypeSymbolId > 0 then
    begin
      AType.TypeQName:= SymbolById(AType.TypeSymbolId).QualifiedName;
      AType.Via      := 'cast';
    end;
  end
  else if SameText(ARef.Kind, REF_KIND_CALL) and HasLibraryStore and not ProjectDeclaresBare(ARef, ARef.NameText)
          and (WithScopeAt(ARef, ARef.StartLine, ARef.StartCol, ARef.NameText, WithType, WithKind) = wvNone) then
  begin
    { 1.69 EXT169-RES-A (W2-5): `TLibCast(pLib)` -- an unbound bare call naming a LIBRARY type is a hard cast to
      it: typed by the oracle's type-name binding (site uses, scope, with: ResolveLibraryTypeUse's rules), by name. }
    var LibKind: string;
    AType.TypeQName:= ResolveLibraryTypeUse(ARef, LibKind);
    if AType.TypeQName <> '' then AType.Via:= 'cast';
  end;
  Result:= AType.TypeQName <> '';
end;

function TCallResolver.RefElementType(const ARef: TReference; out AType: TRefStaticType): Boolean;
var
  RcvText: TRcvTypeText;
begin
  AType := Default(TRefStaticType);
  Result:= ARef.ReceiverText.EndsWith(']');
  if not Result then Exit;
  var Saved: TWithScopeStats:= FWith.Stats;
  AType.TypeSymbolId:= TypeReceiver(ARef, ARef.ReceiverText, RcvText);
  FWith.Stats:= Saved;
  AType.TypeQName:= if AType.TypeSymbolId > 0 then SymbolById(AType.TypeSymbolId).QualifiedName
                    else if RcvText.Pending = '' then RcvText.Text else '';
  AType.Via:= 'element';
  Result   := AType.TypeQName <> '';
end;

{ 1.63 FOLD-RES F5/F6: the subscript groups that follow a name on its line, from AFrom (just past the name):
  `[i]`, `[i][j]`, `[a, F(b)]`, spaces between them dropped; '' when no `[` follows, a group does not close on the
  line, or a quote or comment opens inside one (the text could not be trusted). }
function SubscriptGroupsText(const ALine: string; AFrom: Integer): string;
begin
  Result:= '';
  var I:= AFrom;
  while (I <= Length(ALine)) and (ALine[I] = ' ') do Inc(I);
  var Groups:= TStringBuilder.Create;
  try
    while (I <= Length(ALine)) and (ALine[I] = '[') do
    begin
      var Open := I;
      var Depth:= 0;
      var Close:= 0;
      while (I <= Length(ALine)) and (Close = 0) do
      begin
        if CharInSet(ALine[I], ['''', '{']) or ((ALine[I] = '/') and (I < Length(ALine)) and (ALine[I + 1] = '/')) then Exit('');
        if CharInSet(ALine[I], ['[', '(']) then Inc(Depth)
        else if CharInSet(ALine[I], [']', ')']) then
        begin
          Dec(Depth);
          if Depth = 0 then Close:= I;
        end;
        Inc(I);
      end;
      if (Close = 0) or (ALine[Close] <> ']') then Exit('');
      Groups.Append(Copy(ALine, Open, Close - Open + 1));
      while (I <= Length(ALine)) and (ALine[I] = ' ') do Inc(I);
    end;
    Result:= Groups.ToString;
  finally
    Groups.Free;
  end;
end;

function TCallResolver.RefSubscriptType(const ARef: TReference; out AType: TRefStaticType): Boolean;
const
  INHERITED_WORD = 'inherited';
var
  RcvText: TRcvTypeText;
begin
  AType := Default(TRefStaticType);
  Result:= False;
  if (ARef.NameText = '') or (ARef.StartLine < 1) or (ARef.StartCol < 1) or SameText(ARef.ReceiverText, INHERITED_WORD)
     or ARef.ReceiverText.StartsWith(INHERITED_WORD + ' ', True) then Exit;
  var Lines:= LinesOf(ARef.FileId);
  if (Lines = nil) or FileIsStale(ARef.FileId) or (ARef.StartLine > Lines.Count) then Exit;
  var Line:= Lines[ARef.StartLine - 1];
  var Groups:= if SameText(Copy(Line, ARef.StartCol, Length(ARef.NameText)), ARef.NameText)
               then SubscriptGroupsText(Line, ARef.StartCol + Length(ARef.NameText)) else '';
  if Groups = '' then Exit;
  var Text:= if ARef.ReceiverText <> '' then ARef.ReceiverText + '.' + ARef.NameText + Groups else ARef.NameText + Groups;
  var Saved: TWithScopeStats:= FWith.Stats;
  AType.TypeSymbolId:= TypeReceiver(ARef, Text, RcvText);
  FWith.Stats:= Saved;
  AType.TypeQName:= if AType.TypeSymbolId > 0 then SymbolById(AType.TypeSymbolId).QualifiedName
                    else if RcvText.Pending = '' then RcvText.Text else '';
  AType.Via:= 'subscript';
  Result   := AType.TypeQName <> '';
end;

function TCallResolver.OracleStats: TOracleStats;
begin
  Result:= FOracle.Stats;
end;

function TCallResolver.FirstUnresolvedAncestorName(ATypeId: Int64): string;
begin
  Result:= '';
  for var A: TTypeAncestor in AncestorsOf(ATypeId) do
    if not A.Resolved and (A.Ordinal = 0) then Exit(A.Name);
  for var A: TTypeAncestor in AncestorsOf(ATypeId) do
    if not A.Resolved then Exit(A.Name);
end;

function TCallResolver.ChainDeclaresName(ATypeId: Int64; const AName: string): Boolean;
var
  AnyMember: TSymbolKindSet;
begin
  AnyMember:= METHOD_KINDS + [skProperty, skField, skVarDecl, skConstDecl];
  Result:= FindChildOfKind(ATypeId, AName, AnyMember).Id > 0;
  if Result then Exit;
  for var A: TTypeAncestor in AncestorsOf(ATypeId) do
    if A.Resolved and (A.SymbolId > 0) and (FindChildOfKind(A.SymbolId, AName, AnyMember).Id > 0) then Exit(True);
end;

{ 150-RS1 (4): the unit scope names (DCC_Namespace) the project file ADproj declares, every
  configuration's, lower-cased, first occurrence kept; `$(..)` references dropped. [] when the
  file is missing or unreadable. Read from the .dproj text until EX3's stored project fact
  (project_settings 'DCC_Namespace', GetProjectSettings) is merged -- then this reads that. }
function DprojNamespaces(const ADproj: string): TArray<string>;
begin
  Result:= [];
  if not TFile.Exists(ADproj) then Exit;
  var Text: string;
  try
    Text:= TFile.ReadAllText(ADproj);
  except  // dl:ok try-except-swallowed@7e54 -- 150-RS1: an unreadable .dproj means no scope names are known (the documented [] answer); the resolve pass must not abort on a side file
    on EInOutError do Exit;
    on EFileStreamError do Exit;
  end;
  for var M: TMatch in TRegEx.Matches(Text, '<DCC_Namespace>([^<]*)</DCC_Namespace>', [roIgnoreCase]) do
    for var Part: string in M.Groups[1].Value.Split([';']) do
    begin
      var Ns: string:= LowerCase(Trim(Part));
      if (Ns <> '') and not Ns.StartsWith('$(') and (IndexStr(Ns, Result) < 0) then Result:= Result + [Ns];
    end;
end;

{ 150 INT (RS1 handover): the scope names of the project file AProjectFileId -- EX3's stored
  fact (project_settings 'DCC_Namespace', lower-cased, first occurrence kept) when the index
  has it; otherwise (a DB written before the table, e.g. `--resolve-only` on an older index)
  the .dproj text beside the .dpr, as RS1 read it. }
function TCallResolver.ProjectNamespaces(AProjectFileId: Int64): TArray<string>;
begin
  Result:= [];
  for var V: string in FStore.GetProjectSettings('DCC_Namespace', AProjectFileId) do
  begin
    var Ns: string:= LowerCase(Trim(V));
    if (Ns <> '') and not Ns.StartsWith('$(') and (IndexStr(Ns, Result) < 0) then Result:= Result + [Ns];
  end;
  if Length(Result) = 0 then Result:= DprojNamespaces(ChangeFileExt(FStore.GetFilePath(AProjectFileId), '.dproj'));
end;

function TCallResolver.FileOwnUses(AFileId: Int64): TArray<string>;
begin
  var AllUses: TArray<string>:= FileUsesUnits(AFileId); // loads FDprUses first
  { FP170 C3: a copy's list starts with its own unit name, not with the .dpr uses }
  var Skip: Integer:= if FCopyFiles.ContainsKey(AFileId) then 1 else Length(FDprUses);
  Result:= Copy(AllUses, Skip, MaxInt);
end;

function TCallResolver.FileUsesUnits(AFileId: Int64): TArray<string>;
begin
  var PfMark: Int64:= ProfBegin(cpsFileUsesUnits); { 151 PF: DRAGLINT_PROFILE_CALLS }
  try
  if FFileUses.TryGetValue(AFileId, Result) then Exit;
  if not FDprLoaded then
  begin
    FDprLoaded:= True;
    for var Id: Int64 in FStore.GetAllFileIds do
      if SameText(ExtractFileExt(FStore.GetFilePath(Id)), '.dpr') then
      begin
        for var U: TUnitUse in FStore.GetUnitUsesForFile(Id) do FDprUses:= FDprUses + [LowerCase(U.UnitName)];
        FOracle.Namespaces:= FOracle.Namespaces + ProjectNamespaces(Id);
      end;
  end;
  { FP170 C3: a conditional library copy sees its own declarations and its own uses clause, never the program's
    .dpr uses -- else its bindings changed with the project (System.SysUtils's S.Length / S.Chars bound
    TStringHelper only where the .dpr itself named System.SysUtils: 114 edges, Shop vs CircularDemo). }
  if FCopyFiles.ContainsKey(AFileId) then
    Result:= [LowerCase(ChangeFileExt(ExtractFileName(FStore.GetFilePath(AFileId)), ''))]
  else
    Result:= FDprUses;
  for var U: TUnitUse in FStore.GetUnitUsesForFile(AFileId) do Result:= Result + [LowerCase(U.UnitName)];
  FFileUses.Add(AFileId, Result);
  finally
    ProfEnd(cpsFileUsesUnits, PfMark);
  end;
end;

{ Item 4. A wrong external name is a wrong FACT rendered in documentation, so
  every path below hands the oracle something THIS index could not answer and
  never overrides what it could:
    * a PROJECT type (typed receiver, or a type text naming one): only when no
      type on its project chain declares the member -- then the oracle starts at
      the first ancestor this index did not resolve (`AStream.Position`,
      TABZMemoryStream -> TStream);
    * a type known by name only (`FMemTable.Post`): the oracle as is;
    * an untyped identifier chain (`Application.ProcessMessages`): BindHead,
      unless the head names a type or a unit-level value of THIS index (a
      duplicated project type declines here, it is not a library one);
    * a bare call: unless a local / parameter of the name is in scope (a
      procedural value) or the project declares a routine / class member of
      the name, BindBare -- the enclosing class's library ancestor,
      then a library routine of a used unit. }
function TCallResolver.BindExternally(const ACallRef: TReference; const AReceiver: string; ATypeId: Int64;  // dl:ok too-many-exit-points@48d3, cyclomatic-complexity@f69a -- REVIEWED 2026-12-02 (v163 INT2, after FOLD-RES F5 mark strip; first 2026-10-28 item 4, lane R4R): one exit per receiver shape -- bare, project type, by-name type, untyped head -- plus the declines that keep a library name from overriding the project's own declaration; each is a distinct outcome the comment above lists in order; complexity 35 is the same shape ladder (FOLD-RES F5 added the subscript-mark strip).
  var AText: TRcvTypeText): string;
var
  Reason  : string;
  Kind    : TExternalKind;
  ProjId  : Int64 ;
  Declared: Boolean;
  HeadText: string;

  function ScopeType: string;
  var
    ClassId: Int64;
  begin
    EnclosingClassChainDeclares(ACallRef.EnclosingSymbolId, '', ClassId);
    Result:= if ClassId > 0 then FirstUnresolvedAncestorName(ClassId) else '';
    { 149-RB1 (146 b7 leftover): a bare `Free` in `TFoo = class` -- a complete chain ends at the implicit
      root, exactly as the typed-receiver path below takes it (IMPLICIT_ROOT_CLASS). }
    if (Result = '') and (ClassId > 0) and (SymbolById(ClassId).Kind = skClass) then Result:= IMPLICIT_ROOT_CLASS;
  end;

begin
  var PfMark: Int64:= ProfBegin(cpsBindExternally); { 151 PF: DRAGLINT_PROFILE_CALLS }
  try
  Result:= '';
  if AReceiver = '' then
  begin
    LocalInScopeAt(ACallRef, ACallRef.NameText, Declared);
    var ClassId: Int64;
    { A routine of the name in THIS index (unit level, or on the enclosing class
      chain) that local resolution declined -- arity, an overload tie -- is still
      the project's: never answer it from a library. }
    if Declared or FNameToRoutines.ContainsKey(LowerCase(ACallRef.NameText))
       or EnclosingClassChainDeclares(ACallRef.EnclosingSymbolId, ACallRef.NameText, ClassId) then Exit;
    { 149 RB2 item 3: FileUsesUnits is the .dpr's uses followed by the file's own; the oracle
      decides on the file's own first (a unit does not see what the program uses). }
    { 1.69 150-RB2-c: a tie between used units is decided by the uses order at the site. }
    FOracle.SiteUses:= SiteUsesInOrder(ACallRef);
    try
      Exit(FOracle.BindBare(ACallRef.NameText, FileUsesUnits(ACallRef.FileId), ScopeType, Reason, FileOwnUses(ACallRef.FileId)));
    finally
      FOracle.SiteUses:= nil;
    end;
  end;
  Kind:= if SameText(ACallRef.Kind, 'member-access') or SameText(ACallRef.Kind, REF_KIND_PROP_SPEC)
           or SameText(ACallRef.Kind, REF_KIND_REC_FIELD) or SameText(ACallRef.Kind, REF_KIND_INDEX_ACCESS) then ekMemberAccess else ekCall;
  ProjId:= 0;
  if AText.Text <> '' then
    ProjId:= if (ATypeId > 0) and (AText.Pending = '') then ATypeId else ResolveTypeNameToSymbol(AText.Text, ACallRef.FileId)
  else if ATypeId > 0 then
    ProjId:= ATypeId; // Self, a with target
  { 1.67 COPYBIND-167: a type of a COND-SEL project copy is the LIBRARY's -- before 1.67 it was never a
    project type here. When the project's own rungs could not answer a member of it, the oracle answers
    from the copy (SetShadow) and AdoptCopyAnswer binds what it can, else the library name stays (Loader:
    TStopwatch.StartNew / ElapsedMilliseconds; COND-ORACLE O3 / O4: a library routine typed by the copied class). }
  if (ProjId > 0) and (AText.Text <> '') and FCopyFiles.ContainsKey(SymbolById(ProjId).FileId) then ProjId:= 0;
  if ProjId > 0 then
  begin
    var First: string:= if AText.Pending <> '' then AText.Pending.Split(['.'])[0] else ACallRef.NameText;
    if First.IndexOf('[') >= 0 then First:= Copy(First, 1, First.IndexOf('[')); { 1.63 F5: `Fields[]` names Fields }
    if First = '' then Exit; { 1.63 F5: `[]` first -- the element of a PROJECT type is the project's to answer }
    var Anc: string:= FirstUnresolvedAncestorName(ProjId);
    { A class whose chain is complete ends at the root no ancestor row records. }
    if (Anc = '') and (SymbolById(ProjId).Kind = skClass) then Anc:= IMPLICIT_ROOT_CLASS;
    { Wave-146 b7 leftover: a GENERIC alias (`TAccountList = TList<TAccountInfo>`) records no
      ancestor row; the type text it declares is the library type it names, unless the
      generic's name is a project type (then this index, not the library, owns the answer). }
    if Anc = '' then
    begin
      var Alias: TSymbol:= SymbolById(ProjId);
      var Lt: Integer:= Pos('<', Alias.Signature);
      { 1.67 COPYBIND-167: a generic declared in a COND-SEL project COPY is still the library's -- the oracle
        answers it from the copy (SetShadow) and AdoptCopyAnswer binds the member locally. }
      var HeadId: Int64:= if (Alias.Kind = skTypeAlias) and (Lt > 1)
                          then ResolveTypeNameToSymbol(Trim(Copy(Alias.Signature, 1, Lt - 1)), ACallRef.FileId, True) else -1;
      if (HeadId = 0) or ((HeadId > 0) and FCopyFiles.ContainsKey(SymbolById(HeadId).FileId)) then
        Anc:= Trim(Alias.Signature);
    end;
    if (Anc = '') or ChainDeclaresName(ProjId, First) then Exit;
    Exit(FOracle.Bind(Anc, AText.Pending, ACallRef.NameText, Kind, FileUsesUnits(ACallRef.FileId), Reason));
  end;
  if AText.Text <> '' then
  begin
    { 150-RS1 (5): the type text is a name looked up where it was DECLARED -- System, SysInit, the
      interface uses, then the implementation uses written before the declaration, in source order. }
    var PfDecl: Int64:= ProfBegin(cpsDeclUses); { 151 PF: was a GetUnitUsesForFile read per ref }
    var DeclUses: TArray<string>:= [];
    if AText.DeclFile > 0 then
    begin
      var Impl: TArray<string>:= [];
      DeclUses:= ['system', 'sysinit'];
      var FileUses: TArray<TUnitUse>;
      if not FDeclFileUses.TryGetValue(AText.DeclFile, FileUses) then
      begin
        FileUses:= FStore.GetUnitUsesForFile(AText.DeclFile);
        FDeclFileUses.Add(AText.DeclFile, FileUses);
      end;
      for var U: TUnitUse in FileUses do
        if U.Section <> uusImplementation then DeclUses:= DeclUses + [LowerCase(U.UnitName)]
        else if (U.OriginPath = '') and (U.StartLine < AText.DeclLine) then Impl:= Impl + [LowerCase(U.UnitName)];
      DeclUses:= DeclUses + Impl;
    end;
    ProfEnd(cpsDeclUses, PfDecl);
    FOracle.DeclUses:= DeclUses;
    try
      Exit(FOracle.Bind(AText.Text + AText.Args, AText.Pending, ACallRef.NameText, Kind, FileUsesUnits(ACallRef.FileId), Reason));
    finally
      FOracle.DeclUses:= nil;
    end;
  end;
  if AText.Head = '' then
  begin
    { E-RECV-UNDECIDABLE D08: `TArray<Integer>.Create(1)` has no head text (generic
      arguments); a dynamic-array constructor binds to the synthetic built-in name. }
    if Kind = ekCall then Result:= FOracle.BindIntrinsic(AReceiver, ACallRef.NameText, FileUsesUnits(ACallRef.FileId));
    Exit;
  end;
  var HeadLc: string:= LowerCase(Trim(AText.Head.Split(['.'])[0]));
  if ProjectDeclaresTypeName(HeadLc) or FNameToUnitValues.ContainsKey(HeadLc) then Exit; { 1.67 COPYBIND-167: a copy's type is the library's }
  Result:= FOracle.BindHead(AText.Head, ACallRef.NameText, Kind, FileUsesUnits(ACallRef.FileId), ScopeType,
    Reason, HeadText);
  if HeadText <> '' then AText.Text:= HeadText;
  finally
    ProfEnd(cpsBindExternally, PfMark);
  end;
end;

function TCallResolver.ForInIntrinsicText(const ATypeText: string; AFileId: Int64; ADepth: Integer): Boolean;
const
  MAX_FORIN_ALIAS_HOPS = 4;
  STRING_TYPES: array[0..7] of string = ('string', 'ansistring', 'widestring', 'unicodestring',
    'shortstring', 'rawbytestring', 'utf8string', 'tarray');
  INTRINSIC_PREFIXES: array[0..4] of string = ('array', 'set of', 'string[', 'tarray<', 'system.tarray<');
begin
  var T: string:= LowerCase(Trim(ATypeText));
  if T.StartsWith('packed ') then T:= Trim(Copy(T, Length('packed ') + 1, MaxInt));
  if (T = '') or (ADepth > MAX_FORIN_ALIAS_HOPS) then Exit(False);
  for var P: string in INTRINSIC_PREFIXES do
    if T.StartsWith(P) then Exit(True);
  for var S: string in STRING_TYPES do
    if (T = S) or (T = 'system.' + S) then Exit(True);
  var Id: Int64:= ResolveTypeNameToSymbol(Trim(ATypeText), AFileId);
  if Id > 0 then
  begin
    var Sym: TSymbol:= SymbolById(Id);
    Exit((Sym.Kind = skTypeAlias) and ForInIntrinsicText(Sym.Signature, Sym.FileId, ADepth + 1));
  end;
  Result:= FOracle.IsForInIntrinsicType(Trim(ATypeText), FileUsesUnits(AFileId));
end;

{ 2.2 X3: True when AText is identifiers joined by single dots and nothing else (`X2.Lib`). }
function IsDottedIdent(const AText: string): Boolean;
begin
  Result:= (AText <> '') and IsIdentStart(AText[1]);
  for var i: Integer:= 2 to Length(AText) do
    if AText[i] = '.' then
    begin
      if (i = Length(AText)) or not IsIdentStart(AText[i + 1]) then Exit(False);
    end
    else if not IsIdentPart(AText[i]) then Exit(False);
end;

const
  { 2.2 X4: compiler intrinsics written as `System.Name` that System.pas declares nowhere (compiler magic).
    A routine System.pas DOES declare (`Move`, `UniqueString`) is not here: a library index binds it. }
  SYSTEM_INTRINSICS: array[0..53] of string = (
    'Abs', 'Addr', 'Assert', 'Assigned', 'AtomicCmpExchange', 'AtomicDecrement', 'AtomicExchange',
    'AtomicIncrement', 'Break', 'Chr', 'Concat', 'Continue', 'Copy', 'Dec', 'Default', 'Delete', 'Dispose',
    'Exclude', 'Exit', 'FillChar', 'Finalize', 'GetTypeKind', 'Halt', 'HasWeakRef', 'Hi', 'High', 'Inc',
    'Include', 'Initialize', 'Insert', 'IsConstValue', 'IsManagedType', 'Length', 'Lo', 'Low', 'New', 'Odd',
    'Ord', 'Pi', 'Pred', 'ReturnAddress', 'Round', 'SetLength', 'SetString', 'SizeOf', 'Slice', 'Sqr', 'Str',
    'Succ', 'Swap', 'Trunc', 'TypeHandle', 'TypeInfo', 'Val');

function TCallResolver.BindCompilerName(const ACallRef: TReference; const ARcv: string;
  var AEdge: TCallEdge): Boolean;
begin
  Result:= False;
  if (AEdge.TargetSymbolId <> 0) or not IsDottedIdent(ARcv) then Exit;
  if not (SameText(ACallRef.Kind, REF_KIND_CALL) or SameText(ACallRef.Kind, 'member-access')) then Exit;
  { X4: `System.Length(S)` -- the call and its member-access twin. }
  if SameText(ARcv, 'System') then
    for var Name: string in SYSTEM_INTRINSICS do
      if SameText(Name, ACallRef.NameText) then
      begin
        AEdge.ExternalTarget:= INTRINSIC_SYSTEM_PREFIX + Name;
        AEdge.ExternalKind  := EXTERNAL_KIND_INTRINSIC;
        Exit(True);
      end;
  { X3: a segment of a dotted unit name is a member-access with no call twin; the dotted name so far must be a
    unit the file names -- in its uses clause, or itself -- or a namespace prefix of one. }
  if not SameText(ACallRef.Kind, 'member-access') then Exit;
  var Dotted: string:= ARcv + '.' + ACallRef.NameText;
  var Lc: string:= LowerCase(Dotted);
  var Own: string:= LowerCase(ChangeFileExt(ExtractFileName(FStore.GetFilePath(ACallRef.FileId)), ''));
  for var U: string in FileOwnUses(ACallRef.FileId) + [Own] do
    if (U = Lc) or U.StartsWith(Lc + '.') then
    begin
      AEdge.ExternalTarget:= Dotted;
      AEdge.ExternalKind  := EXTERNAL_KIND_NAMESPACE;
      Exit(True);
    end;
end;

{ 2.2 X6 (c): an unresolved uses entry in an Embarcadero namespace (or its pre-XE2 bare name) re-declares no compiler
  intrinsic; any other unresolved unit may. }
function IsEmbarcaderoUnitName(const ALc: string): Boolean;
const
  PREFIXES: array[0..12] of string = ('system.', 'winapi.', 'vcl.', 'data.', 'firedac.', 'xml.', 'soap.', 'web.',
    'rest.', 'fmx.', 'datasnap.', 'bde.', 'ibx.');
  BARE: string = '|windows|messages|sysutils|classes|variants|graphics|controls|forms|dialogs|stdctrls|extctrls|' +
    'comctrls|math|strutils|dateutils|types|typinfo|activex|comobj|shellapi|shlobj|registry|inifiles|syncobjs|' +
    'contnrs|db|menus|buttons|grids|imglist|commctrl|richedit|multimon|wininet|zlib|sysconst|rtlconsts|uitypes|' +
    'printers|clipbrd|jpeg|pngimage|mmsystem|winsock|winsock2|ansistrings|widestrings|character|ioutils|rtti|';
begin
  Result:= ContainsStr(BARE, '|' + ALc + '|');
  for var P: string in PREFIXES do
    Result:= Result or ALc.StartsWith(P);
end;

function TCallResolver.BindBareIntrinsic(const ACallRef: TReference; ATypeId: Int64; var AEdge: TCallEdge): Boolean;
begin
  Result:= False;
  if (AEdge.TargetSymbolId <> 0) or not SameText(ACallRef.Kind, REF_KIND_CALL) then Exit;
  var Name: string:= '';
  for var N: string in SYSTEM_INTRINSICS do
    if SameText(N, ACallRef.NameText) then Name:= N;
  if Name = '' then Exit;
  var Lc: string:= LowerCase(Name);
  { an ancestor the index does not hold, or a member of the chain, may own the name }
  if (ATypeId > 0) and (SymbolById(ATypeId).Kind not in [skUnit, skProgram, skPackage])
     and ((FirstUnresolvedAncestorName(ATypeId) <> '') or ChainDeclaresName(ATypeId, Name)) then Exit;
  var Host: Int64:= RefUnitFile(ACallRef.FileId);
  if UnitDeclares(Host, Lc, True) then Exit;
  for var Slot: TUsesSlot in UsesSlotsOf(Host) do
  begin
    var Declares: Boolean:= if Slot.Target > 0 then UnitDeclares(Slot.Target, Lc, True)
                            else not IsEmbarcaderoUnitName(Slot.Name) and UnresolvedMayDeclare(Slot.Name, Lc);
    if Declares then Exit;
  end;
  AEdge.ExternalTarget:= INTRINSIC_SYSTEM_PREFIX + Name;
  AEdge.ExternalKind  := EXTERNAL_KIND_INTRINSIC;
  Result:= True;
end;

function TCallResolver.UsedUnitValueWinner(const ACallRef: TReference): Int64;
var
  Syms: TList<TSymbol>;
begin
  Result:= 0;
  var Lc: string:= LowerCase(ACallRef.NameText);
  if not FNameToUnitValues.TryGetValue(Lc, Syms) then Exit;
  var Values: TArray<TSymbol>:= Syms.ToArray;
  { rung 1 of LookupUnitLevelRoutine: an own-unit routine answers alone }
  if FNameToRoutines.TryGetValue(Lc, Syms) then
    for var S: TSymbol in Syms do
      if DeclInRefUnit(S.FileId, ACallRef.FileId) then Exit;
  var Host: Int64:= RefUnitFile(ACallRef.FileId);
  var Line: Integer:= if Host <> ACallRef.FileId then MaxInt else ACallRef.StartLine;
  if UnitDeclares(Host, Lc, True) then Exit; { an own-unit value or type is not this rung's }
  var Slots: TArray<TUsesSlot>:= UsesSlotsOf(Host);
  for var I: Integer:= High(Slots) downto 0 do
  begin
    if Slots[I].Line > Line then Continue; { the implementation uses, for a site above them }
    if Slots[I].Target = 0 then
    begin
      if UnresolvedMayDeclare(Slots[I].Name, Lc) then Exit;
      Continue;
    end;
    if not UnitDeclares(Slots[I].Target, Lc, True) then Continue;
    { the latest declaring unit decides: one interface variable wins, a routine or type ends the search }
    var Hits: Integer:= 0;
    var Hit : Int64  := 0;
    for var V: TSymbol in Values do
      if (UnitFileOfDecl(V.FileId) = Slots[I].Target) and not SameText(V.Section, 'implementation') then
      begin
        Inc(Hits);
        Hit:= V.Id;
      end;
    if (Hits = 1) and (SymbolById(Hit).Kind = skVarDecl) then Result:= Hit;
    Exit;
  end;
end;

function TCallResolver.ForInIntrinsicTarget(const ARef: TReference; const ARcv: string;
  const ARcvType: TRcvTypeText): string;
begin
  Result:= '';
  if FForInIntrinsicOff or (ARcv = '') or (ARcv = REF_RECEIVER_TOO_LONG) then Exit;
  var Lines: TStringList:= LinesOf(ARef.FileId);
  if (Lines = nil) or (ARef.StartLine < 1) or (ARef.StartLine > Lines.Count)
     or not IsForInImplicitSite(ARef.NameText, ARcv, Lines[ARef.StartLine - 1], ARef.StartCol) then Exit;
  var Iterable: string:= ARcv;
  if not SameText(ARef.NameText, FORIN_GET_ENUMERATOR) then
  begin
    if not ARcv.EndsWith(FORIN_ENUMERATOR_SUFFIX) then Exit;
    Iterable:= Copy(ARcv, 1, Length(ARcv) - Length(FORIN_ENUMERATOR_SUFFIX));
  end;
  var TypeText: string:= ARcvType.Text;
  if IsValidIdent(Iterable) then
  begin
    var Declared: Boolean;
    var Local: TSymbol:= LocalInScopeAt(ARef, Iterable, Declared);
    if Local.Id > 0 then TypeText:= Local.Signature
    { G79 (1.61, E6 b): a field declared with an anonymous array type has no named
      type TypeReceiver could reach; its stored signature IS the declared type. }
    else if not Declared and (TypeText = '') then
    begin
      var ClassId: Int64;
      EnclosingClassChainDeclares(ARef.EnclosingSymbolId, '', ClassId);
      var Member: TSymbol:= if ClassId > 0 then LookupMemberOnType(ClassId, Iterable) else Default(TSymbol);
      if (Member.Id > 0) and (Member.Kind = skField) then TypeText:= Member.Signature;
    end;
  end;
  if not ForInIntrinsicText(TypeText, ARef.FileId, 0) then Exit;
  if SameText(ARef.NameText, FORIN_GET_ENUMERATOR) then Result:= INTRINSIC_FORIN_GET_ENUMERATOR
  else if SameText(ARef.NameText, FORIN_MOVE_NEXT) then Result:= INTRINSIC_FORIN_MOVE_NEXT
  else Result:= INTRINSIC_FORIN_CURRENT;
end;

function TCallResolver.LibraryScopeType(AEnclosingSymbolId: Int64): string;
var
  ClassId: Int64;
begin
  Result:= '';
  if AEnclosingSymbolId <= 0 then Exit;
  EnclosingClassChainDeclares(AEnclosingSymbolId, '', ClassId);
  if ClassId <= 0 then Exit;
  Result:= FirstUnresolvedAncestorName(ClassId);
  { A class whose chain is complete ends at the root no ancestor row records. }
  if (Result = '') and (SymbolById(ClassId).Kind = skClass) then Result:= IMPLICIT_ROOT_CLASS;
end;

function TCallResolver.ProjectDeclaresBare(const ASite: TReference; const AName: string): Boolean;
var
  ClassId: Int64;
begin
  var Lc: string:= LowerCase(AName);
  Result:= FNameToCands.ContainsKey(Lc) or FNameToUnitValues.ContainsKey(Lc) or FNameToRoutines.ContainsKey(Lc)
    or FNameToEnumValues.ContainsKey(Lc);
  if Result or (ASite.EnclosingSymbolId <= 0) then Exit;
  Result:= RoutineDeclaresName(ASite, AName)
    or EnclosingClassChainDeclares(ASite.EnclosingSymbolId, AName, ClassId);
end;

{ 1.67 TYU1B. The contract lives on the declaration. }
function TCallResolver.ProjectDeclaresTypeAtSite(const ASite: TReference): Boolean;

  { A declaration counts unless a project copy holds it and the site is outside that unit. }
  function Counts(ADeclFileId: Int64): Boolean;
  begin
    Result:= not FCopyFiles.ContainsKey(ADeclFileId) or DeclInRefUnit(ADeclFileId, ASite.FileId);
  end;

  function AnyCounts(AMap: TObjectDictionary<string, TList<TSymbol>>; const ALc: string): Boolean;
  var
    L: TList<TSymbol>;
  begin
    Result:= False;
    if AMap.TryGetValue(ALc, L) then
      for var S: TSymbol in L do Result:= Result or Counts(S.FileId);
  end;

var
  E      : TList<TEnumValueDecl>;
  ClassId: Int64                ;
begin
  var Lc: string:= LowerCase(ASite.NameText);
  Result:= AnyCounts(FNameToCands, Lc) or AnyCounts(FNameToUnitValues, Lc) or AnyCounts(FNameToRoutines, Lc);
  if not Result and FNameToEnumValues.TryGetValue(Lc, E) then
    for var V: TEnumValueDecl in E do Result:= Result or (not V.Scoped and Counts(V.FileId));  { E14: a scoped value hides no bare name }
  if Result or (ASite.EnclosingSymbolId <= 0) then Exit;
  Result:= RoutineDeclaresName(ASite, ASite.NameText)
    or EnclosingClassChainDeclares(ASite.EnclosingSymbolId, ASite.NameText, ClassId);
end;

function TCallResolver.LibraryFunctionResultText(const ASite: TReference; const AName: string): string;
var
  Handled: Boolean;
begin
  Result:= '';
  if (Length(FExtraStores) = 0) or not IsValidIdent(AName) or ProjectDeclaresBare(ASite, AName) then Exit;
  if ASite.EnclosingSymbolId > 0 then
  begin
    var Saved: TWithScopeStats:= FWith.Stats;
    TypeReceiverThroughWith(ASite, AName, Handled);
    FWith.Stats:= Saved;
    if Handled then Exit;
  end;
  var Text: string:= FOracle.RoutineResultText(AName, FileUsesUnits(ASite.FileId),
    LibraryScopeType(ASite.EnclosingSymbolId), FileOwnUses(ASite.FileId));
  { A generic result (`TList<TFoo>`) would lose its arguments as a leaf name: declined. }
  if not Text.Contains('<') then Result:= NormalizeTypeLeaf(Text);
end;

function TCallResolver.LibraryMemberResultText(const ASite: TReference; const AHead, AChain, AMember: string; AElement: Boolean): string;
var
  Decl   : TSymbol;
  Handled: Boolean;
  Conf   : string ;
begin
  Result:= '';
  if (Length(FExtraStores) = 0) or (AMember = '') or not SameText(AChain, AHead) then Exit;
  var Saved: TWithScopeStats:= FWith.Stats;
  TypeReceiverThroughWith(ASite, AHead, Handled);
  FWith.Stats:= Saved;
  if Handled then Exit;
  var Text: string:= ValueDeclaredText(ASite, AHead, True, Decl);
  if (Decl.Id <= 0) or not IsValidIdent(Text, True) or (ResolveTypeNameToSymbol(Text, Decl.FileId) > 0)
     or not TypeTextSameAt(Text, Decl.FileId, Decl.ParentId, ASite.FileId, ASite.EnclosingSymbolId) then Exit;
  var Member: TReference:= ASite;
  Member.NameText:= AMember;
  if LookupLibraryTypeHelper(Member, Text, 0, False, Conf) > 0 then Exit;
  Result:= FOracle.MemberResultText(Text, AMember, FileUsesUnits(Decl.FileId), FileUsesUnits(ASite.FileId), AElement);
end;

function TCallResolver.ResolveLibraryRead(const ARef: TReference; out AExternalKind: string): string;
var
  Lines  : TStringList    ;
  Rcv    : string         ;
  WType  : Int64          ;
  WKind  : TWithMemberKind;
  Kind   : TSymbolKind    ;
  Sigs   : TArray<string> ;
  Forms  : TArray<string> ;
  Probe  : TSymbol        ;
  AllBare: Boolean        ;
  Seen   : Boolean        ;
begin
  Result       := '';
  AExternalKind:= '';
  { Every decline below leaves the ref as it was; MultiHostRef: an include with several hosts
    has no single uses clause to decide a library name on (the include-host lane's rows). }
  Lines:= nil;
  Kind := Default(TSymbolKind);
  Sigs := [];
  var Open: Boolean:= (Length(FExtraStores) > 0) and not MultiHostRef(ARef) and IsValidIdent(ARef.NameText);
  Open:= Open and not SameText(ARef.NameText, 'Result') and not SameText(ARef.NameText, 'Self');
  { 1.69 E4W X3: `Self.Name` reaches the enclosing class's members as a bare name does -- and only
    them (BindBareRead AMembersOnly); any other receiver stays the resolve stream's. }
  Open:= Open and (BareReadSite(ARef, Lines, Rcv) = '');
  var SelfRcv: Boolean:= SameText(Rcv, 'Self');
  Open:= Open and ((Rcv = '') or SelfRcv);
  Open:= Open and (WithScopeAt(ARef, ARef.StartLine, ARef.StartCol, ARef.NameText, WType, WKind) = wvNone);
  if Open and not ProjectDeclaresBare(ARef, ARef.NameText) then
  begin
    FOracle.SiteUses:= SiteUsesInOrder(ARef); { 1.69 150-RB2-c: the unit used last at the site wins }
    try
      Result:= FOracle.BindBareRead(ARef.NameText, FileUsesUnits(ARef.FileId),
        LibraryScopeType(ARef.EnclosingSymbolId), Kind, Sigs, FileOwnUses(ARef.FileId), SelfRcv);
    finally
      FOracle.SiteUses:= nil;
    end;
  end;
  if Result = '' then
  begin
    Inc(FLibReadStats.Declined);
    Exit;
  end;
  if Kind in [skVarDecl, skConstDecl, skEnumValue, skField, skProperty] then { 1.69 149-RB2 (b): + enum value }
  begin
    AExternalKind:= EXTERNAL_KIND_VALUE;
    Inc(FLibReadStats.Values);
    Exit;
  end;
  if Kind in [skProcedure, skFunction, skMethod] then
  begin
    { The distinct written signatures: one per overload. }
    Forms:= [];
    for var S: string in Sigs do
    begin
      Seen:= False;
      for var F: string in Forms do Seen:= Seen or SameText(F, S);
      if not Seen then Forms:= Forms + [S];
    end;
    if Length(Forms) = 0 then Forms:= [''];
    { The rules of ResolveParenlessRead: EVERY overload callable bare -> a call, unless the site
      takes the routine as a value; ONE routine not callable bare -> its identity, when it is a
      procedure or the site is a procedure-value site; anything else is not decidable here. }
    AllBare:= True;
    Probe  := Default(TSymbol);
    Probe.Kind:= Kind;
    for var F: string in Forms do
    begin
      Probe.Signature:= F;
      AllBare:= AllBare and IsParenlessCallable(Probe);
    end;
    var RetType: string:= SignatureReturnType(Forms[0]);
    if AllBare then
      AExternalKind:= if ParenlessIsProcValue(ARef, Lines, '', RetType) then EXTERNAL_KIND_PROC_VALUE
                      else EXTERNAL_KIND_PARENLESS_CALL
    else if (Length(Forms) = 1) and ((RetType = '') or ParenlessIsProcValue(ARef, Lines, '', RetType)) then
      AExternalKind:= EXTERNAL_KIND_PROC_VALUE;
  end;
  if AExternalKind = '' then
  begin
    Result:= '';
    Inc(FLibReadStats.Declined);
  end
  else if AExternalKind = EXTERNAL_KIND_PARENLESS_CALL then Inc(FLibReadStats.Calls)
  else Inc(FLibReadStats.ProcValues);
end;

function TCallResolver.ResolveLibraryTypeUse(const ARef: TReference; out AExternalKind: string): string;
const
  LOCAL_TYPE_KINDS: TSymbolKindSet = [skClass, skInterface, skRecord, skTypeAlias, skEnum, skClassRef];
var
  Lines: TStringList;
  Rcv  : string     ;

  { LookupTypeName's first rung: a generic parameter, or a type an enclosing routine or type
    declares itself (listed or only in its text), hides any library type of the name. }
  function DeclaredInScope: Boolean;
  begin
    var Lc   : string := LowerCase(ARef.NameText);
    var Cur  : TSymbol:= ScopeSymbolAt(ARef);
    var Depth: Integer:= 0;
    while (Cur.Id > 0) and (Depth < MAX_LEXICAL_DEPTH) do
    begin
      Inc(Depth);
      if NamesGenericParam(Cur.GenericParams, Lc)
         or ((Cur.Kind in METHOD_KINDS) and LocalDeclNamesOf(Cur.Id, ARef.FileId).Contains('|' + Lc + '|'))
         or (FindChildOfKind(Cur.Id, ARef.NameText, LOCAL_TYPE_KINDS, False).Id > 0) then Exit(True);
      Cur:= if Cur.ParentId <= 0 then Default(TSymbol) else SymbolById(Cur.ParentId);
    end;
    Result:= False;
  end;

  { 1 when generic arguments follow the name at the site, 0 when none do, -1 when the line
    does not hold the name at the ref's column. }
  function SiteGeneric: Integer;
  begin
    var L: string:= Lines[ARef.StartLine - 1];
    if not SameText(Copy(L, ARef.StartCol, Length(ARef.NameText)), ARef.NameText) then Exit(-1);
    var P: Integer:= ARef.StartCol + Length(ARef.NameText);
    while (P <= Length(L)) and (L[P] = ' ') do Inc(P);
    Result:= if (P <= Length(L)) and (L[P] = '<') then 1 else 0;
  end;

begin
  Result       := '';
  AExternalKind:= '';
  Lines        := nil;
  var Open: Boolean:= (Length(FExtraStores) > 0) and not MultiHostRef(ARef) and IsValidIdent(ARef.NameText);
  { 1.69 B1018-B-31: `LibTy.TLibCls` (BareReadSite: 'qualified') -- a unit-qualified name asks that unit only;
    a project type of the name does not hide it (the project stream binds a qualifier naming a project unit
    before this). }
  if Open then
  begin
    var Why: string:= BareReadSite(ARef, Lines, Rcv);
    Open:= ((Why = '') and (Rcv = '')) or ((Why = 'qualified') and IsIdentChain([Rcv]));
  end;
  if not Open or ((Rcv = '') and (ProjectDeclaresTypeAtSite(ARef) or DeclaredInScope)) then Exit;
  { 1.69 PERF-INDEX: a qualifier no library unit is named ('FList.Count', 'Self.Caption') cannot bind -- BindTypeName
    keeps only candidates of that unit -- so the oracle is not asked (64k of 160k DL type-use sites). }
  if (Rcv <> '') and not FOracle.NamesLibraryUnit(Rcv) then Exit;
  FOracle.OwnUses:= FileOwnUses(ARef.FileId); // a tie is re-decided on the file's own uses
  try
    Result:= FOracle.BindTypeName(ARef.NameText, SiteGeneric, FileUsesUnits(ARef.FileId), SiteUsesInOrder(ARef), Rcv);
  finally
    FOracle.OwnUses:= nil;
  end;
  if Result <> '' then AExternalKind:= EXTERNAL_KIND_TYPE;
end;

function TCallResolver.CopyInheritedMember(const ARef: TReference; AClassId: Int64): TSymbol;
var
  Kind: TSymbolKind;
  Sigs: TArray<string>;
begin
  Result:= Default(TSymbol);
  if (AClassId <= 0) or (FCopyFiles.Count = 0) or (Length(FExtraStores) = 0) then Exit;
  var Anc: string:= FirstUnresolvedAncestorName(AClassId);
  if Anc = '' then Exit;
  if FOracle.BindBareRead(ARef.NameText, FileUsesUnits(ARef.FileId), Anc, Kind, Sigs, FileOwnUses(ARef.FileId)) = '' then Exit;
  if FOracle.LastLocalId <= 0 then Exit;
  var Hit: TSymbol:= SymbolById(FOracle.LastLocalId);
  if Hit.Kind in [skField, skProperty] then Result:= Hit;
end;

function TCallResolver.CopyDefaultProperty(var AEdge: TCallEdge): Int64;
begin
  Result:= 0;
  if (AEdge.ExternalTarget = '') or (FOracle.LastKind <> '') or (FOracle.LastLocalId <= 0) then Exit;
  var Prop: TSymbol:= SymbolById(FOracle.LastLocalId);
  if Prop.Kind <> skProperty then Exit;
  Result              := Prop.Id;
  FIndexDefaultOwner  := Prop.ParentId;
  AEdge.ExternalTarget:= '';
  AEdge.ExternalKind  := '';
end;

function TCallResolver.SiteUsesInOrder(const ARef: TReference): TArray<string>;
var
  FileUses: TArray<TUnitUse>;
begin
  if ARef.FileId <> FSiteUsesFile then
  begin
    if not FDeclFileUses.TryGetValue(ARef.FileId, FileUses) then
    begin
      FileUses:= FStore.GetUnitUsesForFile(ARef.FileId);
      FDeclFileUses.Add(ARef.FileId, FileUses);
    end;
    FSiteUsesHead := ['system', 'sysinit'];
    FSiteUsesImpl := [];
    FSiteUsesLines:= [];
    FSiteUsesAsc  := True;
    for var U: TUnitUse in FileUses do
      if U.Section <> uusImplementation then FSiteUsesHead:= FSiteUsesHead + [LowerCase(U.UnitName)]
      else if U.OriginPath = '' then
      begin
        if (FSiteUsesLines <> nil) and (U.StartLine < FSiteUsesLines[High(FSiteUsesLines)]) then FSiteUsesAsc:= False;
        FSiteUsesImpl := FSiteUsesImpl + [LowerCase(U.UnitName)];
        FSiteUsesLines:= FSiteUsesLines + [U.StartLine];
      end;
    FSiteUsesFile:= ARef.FileId;
    FSiteUsesK   := -1;
  end;
  if not FSiteUsesAsc then
  begin { lines out of order: filter one by one, as written }
    Result:= FSiteUsesHead;
    for var I: Integer:= 0 to High(FSiteUsesImpl) do
      if FSiteUsesLines[I] < ARef.StartLine then Result:= Result + [FSiteUsesImpl[I]];
    Exit;
  end;
  var K: Integer:= 0;
  while (K <= High(FSiteUsesLines)) and (FSiteUsesLines[K] < ARef.StartLine) do Inc(K);
  if K <> FSiteUsesK then
  begin
    FSiteUsesLast:= FSiteUsesHead + Copy(FSiteUsesImpl, 0, K);
    FSiteUsesK   := K;
  end;
  Result:= FSiteUsesLast;
end;
function TCallResolver.LookupLibraryTypeHelper(const ACallRef: TReference; const ATypeText: string;
  AArgCount: Integer; AArgsKnown: Boolean; out AConfidence: string): Int64;
begin
  Result     := 0;
  AConfidence:= '';
  var Active: Int64:= ActiveTypeHelper(ACallRef, ATypeText);
  if Active > 0 then Result:= LookupMethodOnType(Active, ACallRef.NameText, AArgCount, AArgsKnown, AConfidence);
end;

function TCallResolver.ActiveTypeHelper(const ACallRef: TReference; const ATypeText: string): Int64;
var
  Helpers: TArray<THelperEdge>;
  Active : Int64;
begin
  Result:= 0;
  if not IsValidIdent(ATypeText) then Exit;
  var Lc: string:= LowerCase(ATypeText);
  if not FLibTypeHelpers.TryGetValue(Lc, Helpers) then
  begin
    Helpers:= FStore.FindHelpersOfType(ATypeText);
    FLibTypeHelpers.Add(Lc, Helpers);
  end;
  Active:= 0;
  for var HE: THelperEdge in Helpers do
  begin
    if (HE.TargetSymbolId > 0) or (HE.HelperSymbolId <= 0) then Continue;
    var Helper: TSymbol:= SymbolById(HE.HelperSymbolId);
    if Helper.Id <= 0 then Continue;
    if (Helper.FileId <> ACallRef.FileId)
       and not (SameText(Helper.Section, 'interface') and CandInScope(ACallRef.FileId, Helper.FileId)) then Continue;
    if Active > 0 then Exit; // a second helper in scope: which one is active rests on uses order
    Active:= Helper.Id;
  end;
  Result:= Active;
end;

end.
