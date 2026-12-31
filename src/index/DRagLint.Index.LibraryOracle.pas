unit DRagLint.Index.LibraryOracle;

{ Item 4 (untypable receivers), spec 2026-10-28-untypable-receivers s.5 item 4.
  Binds a call or member access whose receiver the PROJECT index typed only BY
  NAME (the type lives in the platform library) to the qualified NAME of the
  member in one of the extra (library) stores. The answer lands on
  refs.external_target; it is a name, never an id, because call_edges can only
  point into the project's own symbols table.

  The rules are deliberately narrow -- a wrong external name is a wrong FACT:
    * exactly ONE type of the leaf name across the stores (forward declarations
      and the body share one qualified name and count once; a nested type never
      counts; a `type X = Y` alias counts only when its ordinal-0 ancestor row
      lands on a class / record / interface), else the candidates whose
      declaring unit the referencing file uses, else decline ambiguous-type;
    * the member is looked up on that type, then its library ancestors in
      breadth-first order; the FIRST type declaring the name decides, and when
      what it declares is not of an acceptable kind the answer is no-member --
      a nearer declaration hides a farther one in Delphi, so the oracle never
      skips past it;
    * same-named overloads on the deciding type are ONE qualified name;
    * 1.67 COND-ORACLE: a library file the PROJECT holds as a copy (project_copies, SetShadow)
      never answers -- the copy does, through the project store as an overlay (LastLocalId).
  No reference to the resolver: readers (find-callees, context) can use it. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Index.LibraryOracle.Lookup;

type
  /// <summary>Kind of site being bound.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.AgreedMember (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.MemberOf (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.SimpleTypeHelper (DRagLint.Index.LibraryOracle.pas) (+3 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TExternalKind = (ekCall, ekMemberAccess, ekBareCall);

  /// <summary>Counters of the oracle's outcomes, printed on the resolve: summary line.</summary>
  /// <remarks>
  /// Every Bind / BindHead / BindBare call increments exactly one counter.
  /// Intrinsic and LateBound (E-RECV-UNDECIDABLE D08 / D10, owner ruling 2026-11-08) count the
  /// binds that are not a routine: a dynamic-array constructor (`TBytes.Create`, bound to the
  /// synthetic INTRINSIC_DYNARRAY_CREATE) and a call through an event property or procedural
  /// field (`V.OnColumnSizeChanged(V, nil)`, bound to the property). They are not in Bound;
  /// LastKind tells the caller which kind the last answer was.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas), declaration (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.CallResolver.TCallResolver.JoinLibraryOverloads (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.OracleStats (DRagLint.Index.CallResolver.pas)</para>
  /// <para>Used in units: DRagLint.Index.CallResolver, DRagLint.Index.LibraryOracle</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOracleStats = record
    Bound, AmbiguousType, NoMember, NoStore, NoType, Intrinsic, LateBound: Integer;
  end;


  /// <summary>2.12: one type of a library, as TLibraryOracle.FindTypeRow found it.</summary>
  TLibraryTypeRow = record
    /// <summary>The qualified name.</summary>
    QName: string;
    /// <summary>A class, interface, record, enumeration or alias.</summary>
    Kind: TSymbolKind;
    /// <summary>What an alias is written as.</summary>
    Signature: string;
    /// <summary>A record with an Implicit operator.</summary>
    Converts: Boolean;
    /// <summary>The units its declaration sees, its own first.</summary>
    UnitUses: TArray<string>;
  end;

  /// <summary>Binds a receiver typed BY NAME to a qualified symbol name in one of the extra
  /// (library) stores. Pure reader: owns no store, writes nothing, caches per type.</summary>
  /// <remarks>
  /// Not thread-safe. One instance per resolve pass or reader; the caches assume the
  /// stores do not change while it lives. The stores, caches and scope lookups live in the
  /// ancestor TLibraryOracleLookup (DRagLint.Index.LibraryOracle.Lookup); this class adds the
  /// binding rules and the outcome counters.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Context.Bundler.pas) ?, [drag-lint]declaration (DRagLint.Index.CallResolver.pas) ?, [drag-lint]declaration (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.DoFindCallees (DRagLint.CLI.CallGraph.pas), [drag-lint]DRagLint.CLI.CallGraph.EmitExternalCallees (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoContext (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.Context.Bundler.CollectLibraryCalls (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.OracleTarget (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.TContextBundler.Build (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.Create (DRagLint.Lint.OpaqueToAnalysis.pas), [drag-lint]DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.CallGraph, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Context.Bundler, [drag-lint]DRagLint.Index.CallResolver, [drag-lint]DRagLint.Lint.OpaqueToAnalysis, [drag-lint]DRagLint.MCP.Server</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLibraryOracle = class(TLibraryOracleLookup)  // dl:ok high-response@1163 -- REVIEWED 2026-12-23 ORACLESPLIT24: the response set is carried from the pre-split class; the split moved the lookup half to TLibraryOracleLookup and did not add calls
  strict private type
    { The lookup layer's candidate and chain-link records, by their short names (identical types). }
    TLibCand    = TLibraryOracleLookup.TLibCand;
    TOracleLink = TLibraryOracleLookup.TOracleLink;
  strict private
    FLastHelps  : string;      // 2.3 XRES23J: LastHelps
    FLastHelper : string;      // 2.3 XRES23J: LastHelper
    FStats    : TOracleStats;
    FLastKind     : string;
    /// <param name="ALeaf"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TLibCand&gt;</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.HelpersInScope (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindHelpersOfType, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.UnitStemOf, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Reads: FHelperTypes, FStores</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindHelpersOfType"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.UnitStemOf"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HelperCands(const ALeaf: string): TArray<TLibCand>;
    /// <summary>2.12: the candidate behind BindTypeName and FindTypeRow; the parameters are those of BindTypeName.</summary>
    /// <param name="AName">See BindTypeName.</param>
    /// <param name="ASiteGeneric">See BindTypeName.</param>
    /// <param name="AUsesUnits">See BindTypeName.</param>
    /// <param name="ADeclUses">See BindTypeName.</param>
    /// <param name="AUnit">See BindTypeName.</param>
    /// <param name="C">Out: the candidate.</param>
    /// <returns>False when none is visible or the choice is open.</returns>
    function PickTypeName(const AName: string; ASiteGeneric: Integer; const AUsesUnits, ADeclUses: TArray<string>;
      const AUnit: string; out C: TLibCand): Boolean;
    /// <summary>2.3 XRESHELP23: the helpers of the type named ALeaf that are IN SCOPE at a site whose units in scope
    /// are AVisible -- HelperCands narrowed to the ones the compiler can see there.</summary>
    /// <param name="ALeaf">The helped type's name (as HelperCands takes it).</param>
    /// <param name="AVisible">The calling file's units in scope, its uses order kept: for a project copy the list
    /// starts with the copy's own unit (FileUsesUnits), then System / SysInit last.</param>
    /// <returns>The helpers in scope; empty when none is.</returns>
    /// <remarks>A helper is in scope when its unit is named by an entry of AVisible (InUses) the way the compiler
    /// finds it (ScopeVisible: a namespace-less `Types` is System.Types under namespace System, never
    /// dxRichEdit.Utils.Types). A helper declared in an IMPLEMENTATION section is visible in its own unit only: a
    /// library-store one never (a site is a project row, never a library unit), a project copy's (overlay) one only
    /// when AVisible is that copy's own list (its first entry is the copy's unit).</remarks>
    function HelpersInScope(const ALeaf: string; const AVisible: TArray<string>): TArray<TLibCand>;
    /// <param name="ATypeText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ATypeUses"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <param name="AHelperUses"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <param name="ACand"><!-- drag-lint:auto type -->out TLibCand</param>
    /// <param name="AReason"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: PickType(ATypeText,
    /// ATypeUses, ACand, AReason); PickType(Pointee, LibraryUses(Ptrs[0].Store,
    /// Ptrs[0].FileId) + [IMPLICIT_ROOT_UNIT, 'sysinit'], ACand, AReason); True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto -->A type name no library type answers may still have members: a
    /// built-in type's helper (`S.Split`, `B.ToString`). Only one helper per type is active in
    /// Delphi, so exactly one visible helper answers; two decline. The helper's scope is the
    /// CALLING file's (AHelperUses), whatever unit named the type.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.Bind (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.MemberResultText (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.StepPending.Pick (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.LibraryOracle.Lookup.IsIdent, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.InQualifier, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.LibraryUses, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.PickType, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisibleOf, DRagLint.Index.LibraryOracle.NormalizeTypeLeaf, DRagLint.Index.LibraryOracle.TLibraryOracle.HelpersInScope, System.SysUtils.Trim, System.SysUtils.TStringHelper.StartsWith/1</para>
    /// <para>Complexity: 18 (cyclomatic, outer body), 49 lines (full implementation)</para>
    /// <para>Reads: FAliases, FTypes</para>
    /// <para>Mutates: ACand (out), AReason (out)</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.IsIdent"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.InQualifier"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.LibraryUses"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.PickType"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function PickTypeOrHelper(const ATypeText: string; const ATypeUses, AHelperUses: TArray<string>;
      out ACand: TLibCand; out AReason: string): Boolean;
    /// <summary>2.2 X11: a member of a built-in simple type NAMED as a receiver head, bound through the type's
    /// library helper -- `Integer.MaxValue` (TIntegerHelper), `string.Join` (TStringHelper),
    /// `Char.ConvertFromUtf32` (TCharHelper).</summary>
    /// <param name="AChain">The receiver as written (`Integer`, `string`); no library type of the name answered
    /// it. 2.3: one dotted step (`Integer.MaxValue` as the receiver of `.ToString`) is a member of the head's
    /// helper, typed by its declaration, whose own one visible helper answers AMember; a longer chain declines.</param>
    /// <param name="AMember">The member named.</param>
    /// <param name="AKind">Call or member access.</param>
    /// <param name="AVisible">The calling file's uses plus System and SysInit: the helper's scope.</param>
    /// <param name="ASeenValues">The visible library values named the head; any one of them makes it a value, not
    /// a type, and this declines.</param>
    /// <param name="ATypeText">Set to the helper name when a member binds; untouched otherwise.</param>
    /// <param name="AReason">Set to the bind's reason when a member binds; untouched otherwise.</param>
    /// <returns>The member's qualified name; '' when no single helper or no member of the name answers.</returns>
    /// <remarks>Delphi has one active helper per type, so two visible helpers decline (which one is active rests
    /// on uses order). A head the project declares never gets here: the resolver keeps it. A helper CONST binds
    /// on a member access (`Integer.MaxValue`, `Double.NaN`); the general member kinds stay as they are.</remarks>
    function SimpleTypeHelper(const AChain, AMember: string; AKind: TExternalKind;
      const AVisible: TArray<string>; const ASeenValues: TArray<TLibCand>; var ATypeText, AReason: string): string;
    /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
    /// <param name="AStoreTag"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ATypeName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AMember"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: Names.Contains(';' +
    /// LowerCase(AMember) + ';').</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.CandProvesAbsent (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindAllChildSymbols, DRagLint.Core.Interfaces.ISymbolStore.FindHelpersOfType, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1, System.SysUtils.TStringHelper.Contains/1</para>
    /// <para>Reads: FHelperMembers</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindAllChildSymbols"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindHelpersOfType"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HelpersDeclare(const AStore: ISymbolStore; const AStoreTag, ATypeName, AMember: string): Boolean;
    /// <param name="ACand"><!-- drag-lint:auto type -->const TLibCand</param>
    /// <param name="AMember"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AProjectStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.MemberProvablyAbsent (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: DRagLint.Index.LibraryOracle.IsRootAncestorName, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember/3, DRagLint.Index.LibraryOracle.NormalizeTypeLeaf, DRagLint.Index.LibraryOracle.TLibraryOracle.HelpersDeclare, System.SysUtils.IntToStr/1</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 20 lines (full implementation)</para>
    /// <para>Reads: FStores, FOverlay</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.IsRootAncestorName"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.NormalizeTypeLeaf"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.HelpersDeclare"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CandProvesAbsent(const ACand: TLibCand; const AMember: string; const AProjectStore: ISymbolStore): Boolean;
    /// <summary><!-- drag-lint:auto sum -->One target whichever candidate the type name
    /// means: every candidate is a class and each declares the member under the same
    /// qualified name. Only the candidates AUses can see are asked when any is visible (a
    /// unit the file does not use cannot be what the name means -- wave-146 b7 leftover,
    /// `List.Free` on TList&lt;T&gt; beside Spring's unseen TList); with none visible,
    /// every candidate is asked as before.</summary>
    /// <param name="ATypeText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AMember"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AKind"><!-- drag-lint:auto type -->TExternalKind</param>
    /// <param name="AUses"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''; Hit.QualifiedName.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.Bind (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember/4, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.NoteLocal, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisibleOf, DRagLint.Index.LibraryOracle.NormalizeTypeLeaf, System.SysUtils.SameText/2</para>
    /// <para>Reads: FTypes</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.NoteLocal"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisibleOf"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.NormalizeTypeLeaf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AgreedMember(const ATypeText, AMember: string; AKind: TExternalKind; const AUses: TArray<string>): string;
    /// <param name="ACand"><!-- drag-lint:auto type -->var TLibCand</param>
    /// <param name="APending"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AHelperUses"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <param name="AReason"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.Bind (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindHead.Finish (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.IndexDefaultTarget (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: Copy, Default, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember/4, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.LibraryUses, DRagLint.Index.LibraryOracle.MemberTypeText, DRagLint.Index.LibraryOracle.StepArrayDims, DRagLint.Index.LibraryOracle.TLibraryOracle.DefaultProperty, DRagLint.Index.LibraryOracle.TLibraryOracle.NamesOwnerGeneric, DRagLint.Index.LibraryOracle.TLibraryOracle.StepPending.Pick, PickTypeOrHelper (+8 more)</para>
    /// <para>Complexity: 22 (cyclomatic, outer body), 105 lines (full implementation)</para>
    /// <para>Mutates: AReason (out)</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.LibraryUses"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.MemberTypeText"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.StepArrayDims"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.DefaultProperty"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function StepPending(var ACand: TLibCand; const APending: string; const AHelperUses: TArray<string>;
      out AReason: string): Boolean;
    { 1.63 FOLD-RES F5: the `indexed default` property ACand or its nearest ancestor declares (what `X[i]` reads).
      1.65 EXT165-RES X4: an OVERLOADED default property (several rows of one name) answers only when every
      overload has the same type -- the oracle cannot tell which overload the site's index picks. }
    /// <summary><!-- drag-lint:auto sum -->1.63 FOLD-RES F5: the `indexed default`
    /// property ACand or its nearest ancestor declares (what `X[i]` reads). 1.65
    /// EXT165-RES X4: an OVERLOADED default property (several rows of one name) answers
    /// only when every overload has the same type -- the oracle cannot tell which
    /// overload the site's index picks.</summary>
    /// <param name="ACand"><!-- drag-lint:auto type -->const TLibCand</param>
    /// <param name="AHit"><!-- drag-lint:auto type -->out TSymbol</param>
    /// <param name="AHitStore"><!-- drag-lint:auto type -->out Integer</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.StepPending (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.LibraryOracle.MemberTypeText, DRagLint.Index.LibraryOracle.TLibraryOracle.DefaultProperties, System.SysUtils.SameText/2</para>
    /// <para>Mutates: AHit (out)</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.MemberTypeText"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.DefaultProperties"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.AgreedMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.AliasText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DefaultProperty(const ACand: TLibCand; out AHit: TSymbol; out AHitStore: Integer): Boolean;
    { 1.65 EXT165-RES X4: every `indexed default` property row of the nearest type in ACand's lookup order that
      declares one ([] when none does); `indexed` and `default` are matched as WORDS, never inside `nodefault`.
      1.67 COND-ORACLE: AStore = the store those rows belong to. }
    /// <summary><!-- drag-lint:auto sum -->1.65 EXT165-RES X4: every `indexed default`
    /// property row of the nearest type in ACand's lookup order that declares one ([]
    /// when none does); `indexed` and `default` are matched as WORDS, never inside
    /// `nodefault`. 1.67 COND-ORACLE: AStore = the store those rows belong to.</summary>
    /// <param name="ACand"><!-- drag-lint:auto type -->const TLibCand</param>
    /// <param name="AStore"><!-- drag-lint:auto type -->out Integer</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TSymbol&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.DefaultProperty (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.IndexDefaultTarget (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: DRagLint.Index.LibraryOracle.HasDirectiveWord, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Kids, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks</para>
    /// <para>Mutates: AStore (out)</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.HasDirectiveWord"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Kids"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.AgreedMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.AliasText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DefaultProperties(const ACand: TLibCand; out AStore: Integer): TArray<TSymbol>;
    { 1.65 EXT165-RES X1: the qualified name of the default property an `index-access` ref (`L[0]`) reaches on the
      library type ATypeText after APending; '' (AReason no-member) for the OWN index of an indexed property
      (`L.Items[0]`), an array or string value, or no default property. Overloads share one qualified name. }
    /// <summary><!-- drag-lint:auto sum -->1.65 EXT165-RES X1: the qualified name of the
    /// default property an `index-access` ref (`L[0]`) reaches on the library type
    /// ATypeText after APending; '' (AReason no-member) for the OWN index of an indexed
    /// property (`L.Items[0]`), an array or string value, or no default property.
    /// Overloads share one qualified name.</summary>
    /// <param name="ATypeText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="APending"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AUses"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <param name="AReason"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''; Props[0].QualifiedName.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.Bind (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.LibraryOracle.ArrayElementText, DRagLint.Index.LibraryOracle.HasDirectiveWord, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember/3, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.NoteLocal, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.PickType, DRagLint.Index.LibraryOracle.MemberTypeText, DRagLint.Index.LibraryOracle.TLibraryOracle.DefaultProperties, DRagLint.Index.LibraryOracle.TLibraryOracle.StepPending, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.EndsWith/1, System.SysUtils.TStringHelper.LastIndexOf/1</para>
    /// <para>Complexity: 13 (cyclomatic, outer body), 29 lines (full implementation)</para>
    /// <para>Mutates: AReason (out)</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.ArrayElementText"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.HasDirectiveWord"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.NoteLocal"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.PickType"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IndexDefaultTarget(const ATypeText, APending: string; const AUses: TArray<string>;
      out AReason: string): string;
    { 1.63 FOLD-RES F5: True when ATypeText names a generic parameter of the type declaring AMember (`TList<T>.Items: T`):
      the library declaration cannot say what T is at the site, so the step declines. }
    /// <param name="AStore"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AMember"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <param name="ATypeText"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.MemberResultText (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.StepPending (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: Copy, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, System.SysUtils.SameText/2, System.SysUtils.Trim, System.SysUtils.TStringHelper.IndexOf/1, System.SysUtils.TStringHelper.Split/2</para>
    /// <para>Reads: FStores</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="System.SysUtils.TStringHelper.IndexOf"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Split"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function NamesOwnerGeneric(AStore: Integer; const AMember: TSymbol; const ATypeText: string): Boolean;
    /// <param name="ACand"><!-- drag-lint:auto type -->const TLibCand</param>
    /// <param name="AMember"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AKind"><!-- drag-lint:auto type -->TExternalKind</param>
    /// <param name="AReason"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: Hit.QualifiedName; ''.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.Bind (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindHead.Finish (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.HelperMemberWins (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.SimpleTypeHelper (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember/4, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.NoteLocal, DRagLint.Index.LibraryOracle.TLibraryOracle.NoteHelper</para>
    /// <para>Mutates: AReason (out)</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.NoteLocal"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.NoteHelper"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.AgreedMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.AliasText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MemberOf(const ACand: TLibCand; const AMember: string; AKind: TExternalKind;
      out AReason: string): string;
    { 2.3 XRES23J: LastHelps / LastHelper from ACand (both '' when ACand is no helper) }
    procedure NoteHelper(const ACand: TLibCand);
    /// <summary>2.3 XRES23D: a member of a library TYPE that a visible library helper of that type declares itself
    /// (`TGUID.NewGuid`, System.SysUtils.TGuidHelper) -- in Delphi the helper's member hides the type's.</summary>
    /// <param name="ACand">The library type the member is asked of (never itself a helper).</param>
    /// <param name="AMember">The member name.</param>
    /// <param name="AKind">Call or member access.</param>
    /// <param name="AVisible">The calling file's units in scope (a helper's scope is the site's).</param>
    /// <param name="AResult">The helper member's qualified name; '' when the decision is a decline.</param>
    /// <param name="AReason">'' or R_AMBIGUOUS (two visible helpers, one declares it: the active one rests on uses
    /// order) or MemberOf's reason.</param>
    /// <returns>True when a helper decided (bound or declined); False when no visible helper declares AMember and the
    /// type's own member answers.</returns>
    function HelperMemberWins(const ACand: TLibCand; const AMember: string; AKind: TExternalKind;
      const AVisible: TArray<string>; out AResult, AReason: string): Boolean;
    /// <summary>1.51.1 (B02 / B04 / B06): the library unit-level var, const, function or
    /// procedure a bare AName stands for.</summary>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AUsesUnits"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <param name="AOwnUses"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <param name="ACand"><!-- drag-lint:auto type -->out TLibCand</param>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: 0; Decide(ExactTypes,
    /// ExactNamed, ACand); Decide(Types, Named, ACand).</returns>
    /// <returns>How many visible declarations carry the name (ACand set only for exactly 1); 0
    /// also when a visible library TYPE has the name. AOwnUses decide first, as in BindBare.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.BindBareRead (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.RoutineResultText (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: CountVisible, Default, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.LastUsedOfSite, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.SpelledAs, DRagLint.Index.LibraryOracle.TLibraryOracle.BareUnitLevel.Decide, DRagLint.Index.LibraryOracle.TLibraryOracle.BareUnitLevel.Hidden, Reaches, VisibleOf</para>
    /// <para>Reads: FTypes, FRoutines, FValues</para>
    /// <para>Mutates: ACand (out)</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.LastUsedOfSite"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.SpelledAs"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.BareUnitLevel.Decide"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.BareUnitLevel.Hidden"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BareUnitLevel(const AName: string; const AUsesUnits, AOwnUses: TArray<string>; out ACand: TLibCand): Integer;
    /// <param name="AResult"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AReason"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: AResult.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.Bind (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindBare (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindHead (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindIntrinsic (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 20 lines (full implementation)</para>
    /// <para>Reads: FStats   Writes: FLastKind, FLastLocalId</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.AgreedMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.AliasText"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.AncestorRows"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.BareUnitLevel"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.Bind"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Count(const AResult, AReason: string): string;
  public
    /// <summary>Binds AMember on the type named ATypeText, after stepping the pending segments.</summary>
    /// <param name="ATypeText">spec s.4.1 value without the pending segments; '' for a bare call.</param>
    /// <param name="APending">Dot-joined pending segments or ''.</param>
    /// <param name="AMember">The called member name.</param>
    /// <param name="AKind">Site kind; ekBareCall delegates to BindBare with no scope type.</param>
    /// <param name="AUsesUnits">Lower-cased unit names the referencing file uses (both sections + the .dpr).</param>
    /// <param name="AReason">ambiguous-type|no-member|no-store|no-type when the result is ''.</param>
    /// <returns>The qualified name, or '' with AReason set.</returns>
    /// <remarks>
    /// A type name Pick cannot choose still answers when every candidate is a class
    /// and all of them give the SAME member (`Acc.Free` on TList): the choice cannot matter.
    /// A name no library type answers (a built-in such as string or Boolean, at the head or
    /// as a pending segment's type) is answered by its one library helper visible from the
    /// calling file (`S.Split` -> TStringHelper.Split); two visible helpers decline.
    /// 1.65 EXT165-RES: a name only a visible library POINTER alias answers (`PRxRec = ^TRxRec`)
    /// is read as its pointee -- Delphi dereferences `PRxRec(P).Count` implicitly. A pending
    /// subscript mark carries its group's arity (`[]` one index, `[,]` two), so `Grid[0][1]` and
    /// `Grid[0, 1]` both take the two dimensions of `array [a, b] of X`. AMember =
    /// REF_NAME_INDEX_ACCESS (`[]`, an `index-access` ref) answers the default property the
    /// subscript reaches (IndexDefaultTarget).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.CallGraph.EmitExternalCallees (DRagLint.CLI.CallGraph.pas), DRagLint.Context.Bundler.OracleTarget (DRagLint.Context.Bundler.pas), DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.IsDataField.LibraryHas (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.WithLayerLibraryMember (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.EnumMember, DRagLint.Index.LibraryOracle.TLibraryOracle.AgreedMember, DRagLint.Index.LibraryOracle.TLibraryOracle.BindBare, DRagLint.Index.LibraryOracle.TLibraryOracle.Count, DRagLint.Index.LibraryOracle.TLibraryOracle.HelperMemberWins, DRagLint.Index.LibraryOracle.TLibraryOracle.IndexDefaultTarget, DRagLint.Index.LibraryOracle.TLibraryOracle.MemberOf, DRagLint.Index.LibraryOracle.TLibraryOracle.NoteHelper, DRagLint.Index.LibraryOracle.TLibraryOracle.PickTypeOrHelper, DRagLint.Index.LibraryOracle.TLibraryOracle.StepPending</para>
    /// <para>Complexity: 15 (cyclomatic, outer body), 32 lines (full implementation)</para>
    /// <para>Reads: FStores   Writes: FLastLocalId</para>
    /// <para>Mutates: AReason (out)</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.EnumMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.AgreedMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.BindBare"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.Count"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.HelperMemberWins"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Bind(const ATypeText, APending, AMember: string; AKind: TExternalKind;
      const AUsesUnits: TArray<string>; out AReason: string): string;
    /// <summary>E-RECV-UNDECIDABLE D08: binds a dynamic-array constructor call whose receiver
    /// is a generic type text no head rung reads (`TArray&lt;Integer&gt;.Create(1)`) to the
    /// synthetic INTRINSIC_DYNARRAY_CREATE.</summary>
    /// <param name="AReceiver">The call's receiver text as written.</param>
    /// <param name="AMember">The called member; only `Create` binds.</param>
    /// <param name="AUsesUnits">The calling file's used units.</param>
    /// <returns>INTRINSIC_DYNARRAY_CREATE, or '' (and no counter moves) when it is not one.</returns>
    /// <remarks>
    /// A hit counts as Stats.Intrinsic and sets LastKind to EXTERNAL_KIND_INTRINSIC.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Copy, Default, DRagLint.Index.LibraryOracle.Lookup.IsIdent, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.IsDynArrayType, DRagLint.Index.LibraryOracle.TLibraryOracle.Count, DRagLint.Index.LibraryOracle.TLibraryOracle.NoteHelper, Pos, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.EndsWith/1</para>
    /// <para>Returns: ''; Count(INTRINSIC_DYNARRAY_CREATE, R_INTRINSIC)</para>
    /// <para>Reads: FStores   Writes: FLastKind, FLastLocalId</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.IsIdent"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.IsDynArrayType"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.Count"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.NoteHelper"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BindIntrinsic(const AReceiver, AMember: string; const AUsesUnits: TArray<string>): string;
    /// <summary>1.61 EXT item 11: is ATypeText a LIBRARY type alias the compiler enumerates
    /// itself in a for-in -- a dynamic array (`TBytes`, `TStringDynArray`), a set
    /// (`TSysCharSet`) or a string type?</summary>
    /// <param name="ATypeText">The declared type text, as written.</param>
    /// <param name="AUsesUnits">The calling file's used units.</param>
    /// <returns>True when every visible library alias of the name is one; False with no store open.</returns>
    /// <remarks>
    /// No counter moves: the caller binds the site itself (EXTERNAL_KIND_INTRINSIC).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.ForInIntrinsicText (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.InQualifier, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.IsDynArrayType, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.NamesVisibleType, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisibleOf, DRagLint.Index.LibraryOracle.NormalizeTypeLeaf, DRagLint.Index.LibraryOracle.TLibraryOracle.IsForInIntrinsicType.IntrinsicSig, System.SysUtils.LowerCase/1, System.SysUtils.Trim, System.SysUtils.TStringHelper.StartsWith/1</para>
    /// <para>Reads: FStores, FAliases</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.InQualifier"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.IsDynArrayType"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.NamesVisibleType"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisibleOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsForInIntrinsicType(const ATypeText: string; const AUsesUnits: TArray<string>): Boolean;
    /// <summary>The kind of the last non-empty answer of Bind / BindHead / BindBare /
    /// BindIntrinsic: '' (a routine), EXTERNAL_KIND_INDIRECT or EXTERNAL_KIND_INTRINSIC.</summary>
    /// <remarks>Read it right after the call whose answer it describes; the next call resets it.</remarks>
    property LastKind: string read FLastKind;
    /// <summary>1.67 COND-ORACLE: the PROJECT symbol id behind the last non-empty answer of Bind /
    /// BindHead / BindBare (and, since 1.69, BindBareRead's inherited-member answer) when it came from a
    /// project copy (SetShadow); 0 otherwise.</summary>
    /// <remarks>Read it right after the call whose answer it describes; each of those calls resets
    /// it. The answer's qualified name is the copy's; a resolve pass that writes edges into the
    /// project index binds this id instead of the name (TCallResolver.AdoptCopyAnswer).</remarks>
    property LastLocalId: Int64 read FLastLocalId;
    /// <summary>2.8 CTORCALL28: the written signatures of the library ROUTINE the last answer named, one per overload.</summary>
    /// <param name="AQName">The answer: the qualified name Bind or BindHead gave.</param>
    /// <param name="AKind">The kind of the routine; only meaningful when the result is not empty.</param>
    /// <returns>nil when the answer is no routine (a property, a field, an enum value) or is not the last one bound.</returns>
    /// <remarks>Ask right after the call. Overloads of an ancestor class are not among them.</remarks>
    function BoundRoutineForms(const AQName: string; out AKind: TSymbolKind): TArray<string>;
    /// <summary>2.8 CTORCALL28: the declared type of the library property or field the last answer named.</summary>
    /// <param name="AQName">The answer: the qualified name Bind or BindHead gave.</param>
    /// <returns>The type as written; '' when the answer is no property or field, or is not the last one bound.</returns>
    /// <remarks>Ask right after the call.</remarks>
    function BoundValueType(const AQName: string): string;
    /// <summary>2.8 CTORCALL28: what a library type declared by an equals sign stands for (`function: Boolean of object`).</summary>
    /// <param name="AName">The type name as written, without a unit.</param>
    /// <param name="AUsesUnits">The units the asking file uses.</param>
    /// <returns>The declared text; '' when no used library unit declares such a type.</returns>
    function AliasText(const AName: string; const AUsesUnits: TArray<string>): string;
    /// <summary>2.3 XRES23J: the helped type name (lower case, the LongInt / LongWord aliases folded) when the last
    /// answer of Bind / BindHead is a member found on a library HELPER; '' when it is the type's own member or no
    /// helper's.</summary>
    /// <remarks>Read right after the call it describes; each call that resets LastLocalId resets it. With
    /// LastHelper it lets the resolver apply the project half of Delphi's one-active-helper rule
    /// (TCallResolver's ProjectHelperHides): this oracle sees only library helpers.</remarks>
    property LastHelps: string read FLastHelps;
    /// <summary>2.3 XRES23J: the name of the helper behind LastHelps ('' with it).</summary>
    property LastHelper: string read FLastHelper;
    /// <summary>Binds a receiver whose HEAD identifier no project rung typed: in Delphi's
    /// order, a member inherited by the enclosing class from AScopeType, a routine of a used
    /// unit the whole chain names (`System.SysUtils.DeleteFile`), a library type, a library
    /// unit-level var / const, then `Unit.Name.TType` as a unit-qualified type.</summary>
    /// <param name="AChain">The receiver, a dot-joined identifier chain (`CodeSite`, `TEncoding.UTF8`).</param>
    /// <param name="AMember">The called member name.</param>
    /// <param name="AKind">ekCall or ekMemberAccess.</param>
    /// <param name="AUsesUnits">As for Bind.</param>
    /// <param name="AScopeType">The enclosing class's first library ancestor name, or ''.</param>
    /// <param name="AReason">As for Bind.</param>
    /// <param name="ATypeText">The receiver's type text as the head typed it, leaf-normalised,
    /// with the pending segments appended -- the value to persist; '' when the head was not typed.</param>
    /// <returns>The qualified name, or '' with AReason set.</returns>
    /// <remarks>
    /// A type in a unit the file does not use cannot be what the head names: when a
    /// library var / const of the name IS visible, the value rung answers, and only a visible
    /// value (`Application` beside typelib interfaces of that name). Without a visible value
    /// the type rung behaves as it always did. Several visible values decline.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BindExternally.BindScopedHead (DRagLint.Index.CallResolver.pas), DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.JudgeHead (DRagLint.Lint.OpaqueToAnalysis.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember/4, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.EnumMember, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.InUnit, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.IsDynArrayType, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.LibraryUses, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Pick, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.PickType, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Seen (+16 more)</para>
    /// <para>Returns: ''; Count('', R_NO_MEMBER); Count(Finish(C.Name), AReason); SimpleTypeHelper(AChain, AMember, AKind, Visible, SeenValues, ATypeText, AReason); Count('', Why); Count(INTRINSIC_DYNARRAY_CREATE, R_INTRINSIC)</para>
    /// <para>Complexity: 33 (cyclomatic, outer body), 116 lines (full implementation)</para>
    /// <para>Reads: FDeclUses, FStores, FValues, FTypes   Writes: FLastLocalId, FDeclUses</para>
    /// <para>Mutates: AReason (out), ATypeText (out)</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.EnumMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.InUnit"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.IsDynArrayType"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BindHead(const AChain, AMember: string; AKind: TExternalKind; const AUsesUnits: TArray<string>;
      const AScopeType: string; out AReason: string; out ATypeText: string): string;
    /// <summary>Binds a BARE call: a method the enclosing class inherits from AScopeType, else
    /// exactly one library unit-level routine of the name whose unit the file uses.</summary>
    /// <param name="AName">The called name.</param>
    /// <param name="AUsesUnits">As for Bind; the System unit is always visible.</param>
    /// <param name="AScopeType">The enclosing class's first library ancestor name, or ''.</param>
    /// <param name="AReason">As for Bind.</param>
    /// <param name="AOwnUses">The calling file's OWN uses (both sections, lower-cased), or nil.
    /// When given, the free-routine rung is decided on AOwnUses + System / SysInit first: a unit
    /// sees what its uses clauses name, not what the program file uses (149 RB2: the ORM3 .dpr's
    /// EurekaLog units declare IntToStr / FreeAndNil / UpperCase and made every unit's call
    /// ambiguous). Only when that set holds NO routine of the name does AUsesUnits decide, as
    /// before (a uses list the parser read short still binds).</param>
    /// <returns>The qualified name, or '' with AReason set.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LibraryHidesBareCall (DRagLint.Index.CallResolver.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.Bind (DRagLint.Index.LibraryOracle.pas), DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.JudgeBare (DRagLint.Lint.OpaqueToAnalysis.pas)</para>
    /// <para>Calls: CountVisible, Default, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember/4, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.LastUsedOfSite, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.NoteLocal, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.PickType, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.SpelledAs, DRagLint.Index.LibraryOracle.TLibraryOracle.BindBare.Decide, DRagLint.Index.LibraryOracle.TLibraryOracle.Count, DRagLint.Index.LibraryOracle.TLibraryOracle.NoteHelper, Reaches</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 62 lines (full implementation)</para>
    /// <para>Reads: FStores, FRoutines   Writes: FLastLocalId</para>
    /// <para>Mutates: AReason (out)</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.LastUsedOfSite"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.NoteLocal"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.PickType"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BindBare(const AName: string; const AUsesUnits: TArray<string>; const AScopeType: string;
      out AReason: string; const AOwnUses: TArray<string> = nil): string;
    /// <summary>1.51.1 B02 / B04: what a BARE name that is READ stands for in the library -- a
    /// member the enclosing class inherits from AScopeType (field, property or method), else
    /// exactly one library unit-level var, const, function or procedure of the name whose unit
    /// the file uses (`Application`, a paren-less `GetTickCount`).</summary>
    /// <param name="AName">The identifier read.</param>
    /// <param name="AUsesUnits">As for Bind; the System unit is always visible.</param>
    /// <param name="AScopeType">The enclosing class's first library ancestor name, or ''.</param>
    /// <param name="AKind">The kind of the declaration bound; meaningful only for a non-empty result.</param>
    /// <param name="ASignatures">The signature of every interface-section row of the bound name (one
    /// per overload); of every row when none is in an interface section; empty for an empty result.</param>
    /// <param name="AOwnUses">As for BindBare: the reading file's own uses decide first.</param>
    /// <param name="AMembersOnly">1.69 E4W X3: True for a `Self.` receiver -- only a member of
    /// AScopeType's chain binds; the unit-level fallback is skipped (`Self.Name` never names a global).</param>
    /// <returns>The qualified name, or '' when no store is open, a visible library TYPE has the
    /// name (the read names the type), or the visible declarations of the name are none or
    /// several.</returns>
    /// <remarks>
    /// Never counted into Stats: the `receivers:` line describes the calls stream only.
    /// Enum values are not unit-level declarations and are not bound.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.CopyInheritedMember (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LibraryAncestorMember (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryRead (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember/4, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.NoteLocal, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.PickType, DRagLint.Index.LibraryOracle.TLibraryOracle.BareUnitLevel, DRagLint.Index.LibraryOracle.TLibraryOracle.NoteHelper, System.SysUtils.SameText/2</para>
    /// <para>Returns: ''; Hit.QualifiedName; C.QName</para>
    /// <para>Reads: FStores   Writes: FLastLocalId</para>
    /// <para>Mutates: AKind (out), ASignatures (out)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.NoteLocal"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.PickType"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.BareUnitLevel"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BindBareRead(const AName: string; const AUsesUnits: TArray<string>; const AScopeType: string;
      out AKind: TSymbolKind; out ASignatures: TArray<string>; const AOwnUses: TArray<string> = nil;
      AMembersOnly: Boolean = False): string;
    /// <summary>1.67 EXT-CATCH TYU-1: the LIBRARY class, interface or record a type name written
    /// in the project stands for (`Memo1: TMemo`).</summary>
    /// <param name="AName">The type name as written: unqualified, without generic arguments.</param>
    /// <param name="ASiteGeneric">1 when generic arguments follow the name at the site
    /// (`TList&lt;Integer&gt;`), 0 when none do, -1 when the site text is not known. A generic
    /// site names only a generic declaration, a bare site only a non-generic one.</param>
    /// <param name="AUsesUnits">As for Bind; the System unit is always visible.</param>
    /// <param name="ADeclUses">The uses visible at the site in source order (System, SysInit,
    /// the interface uses, then the implementation uses written above it), lower-cased; nil =
    /// not known.</param>
    /// <param name="AUnit">1.69 B1018-B-31: the unit the site qualifies the name with
    /// (`LibTy.TLibCls` -> 'LibTy'); only a declaration of that unit counts. '' = unqualified.</param>
    /// <returns>The qualified name; '' when no store is open, no declaration of the name is
    /// visible, or several are and the tie rules of Pick do not split them.</returns>
    /// <remarks>
    /// Only a declaration in a unit the file can see counts: a library type of the name in a
    /// unit it does not use, or in the implementation section of one it does (1.67 TYU1B), is
    /// not what it names. Among several visible ones the file's own uses
    /// decide (OwnUses), then the unit used LAST in ADeclUses wins, as the compiler does. A type
    /// alias of a class, record or interface answers its target. Since 1.69 (B1018-B-31), when no
    /// class, record or interface of the name is visible, an enum or a `type` row (set, subrange,
    /// `type string`, plain alias) answers itself, by the same visibility and tie rules. A project copy (SetShadow) takes part in the pick in place of the
    /// library file it shadows; its qualified name is the library unit's. Never counted into
    /// Stats.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LibraryNamesCastType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LibraryTypeLaterInUses (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryTypeUse (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol.GlobalFallback (DRagLint.Index.CallResolver.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.NamesSameType (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: DRagLint.Index.LibraryOracle.TLibraryOracle.PickTypeName</para>
    /// <para>Returns: if PickTypeName(AName, ASiteGeneric, AUsesUnits, ADeclUses, AUnit, C) then C.QName</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.PickTypeName"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.AgreedMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.AliasText"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.AncestorRows"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.BareUnitLevel"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BindTypeName(const AName: string; ASiteGeneric: Integer;
      const AUsesUnits, ADeclUses: TArray<string>; const AUnit: string = ''): string;
    /// <summary>2.12: the row of the type that BindTypeName names.</summary>
    /// <param name="AName">The name, with or without its unit.</param>
    /// <param name="ASiteGeneric">1 with type arguments, 0 without.</param>
    /// <param name="AUsesUnits">As for BindTypeName.</param>
    /// <param name="ADeclUses">As for BindTypeName.</param>
    /// <param name="ARow">Out: what the library says about it.</param>
    /// <returns>False when no library type of this name is visible, or more than one.</returns>
    function FindTypeRow(const AName: string; ASiteGeneric: Integer; const AUsesUnits, ADeclUses: TArray<string>;
      out ARow: TLibraryTypeRow): Boolean;
    /// <summary>2.12: the ancestors of a library class or interface, nearest first, with the interfaces it implements.</summary>
    /// <param name="AQName">Its qualified name, in any case.</param>
    /// <param name="ARows">Out: QName and Kind of each.</param>
    /// <returns>False when the type is not found or one of its ancestors has no row.</returns>
    function AncestorRows(const AQName: string; out ARows: TArray<TLibraryTypeRow>): Boolean;
    /// <summary>2.12: a library type declares a member of the name AMember itself, whatever its visibility.</summary>
    /// <param name="AQName">The qualified name of the type.</param>
    /// <param name="AMember">The name of the member.</param>
    /// <returns>False also when the type is not found.</returns>
    function TypeDeclares(const AQName, AMember: string): Boolean;
    /// <summary>1.51.1 B06: the declared result type text of the ONE library unit-level
    /// FUNCTION a bare name stands for (`HiLibReg` in `HiLibReg.OpenKey`, `var R := HiLibReg`).</summary>
    /// <param name="AName">The function name as written, without arguments.</param>
    /// <param name="AUsesUnits">As for Bind.</param>
    /// <param name="AScopeType">The enclosing class's first library ancestor name, or ''. A member
    /// of that name it declares is nearer than any unit-level function: the answer is ''.</param>
    /// <param name="AOwnUses">As for BindBare.</param>
    /// <returns>The type text as the library declares it; '' when the name is not exactly one
    /// visible library function, a visible library type or value shares the name, or its
    /// overloads disagree on the result type.</returns>
    /// <remarks>
    /// The text names a type in the LIBRARY unit's scope; the caller looks it up by
    /// name from the project file, so a type name two visible units declare stays undecided.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LibraryFunctionResultText (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember/3, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.PickType, DRagLint.Index.LibraryOracle.MemberTypeText, DRagLint.Index.LibraryOracle.TLibraryOracle.BareUnitLevel, System.SysUtils.SameText/2</para>
    /// <para>Returns: ''; Text</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 20 lines (full implementation)</para>
    /// <para>Reads: FStores</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.PickType"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.MemberTypeText"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.BareUnitLevel"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RoutineResultText(const AName: string; const AUsesUnits: TArray<string>; const AScopeType: string;
      const AOwnUses: TArray<string> = nil): string;
    /// <summary>2.16: the declared type of the one unit-level variable of the library that AName means at a site.</summary>
    /// <param name="AName">A plain name.</param>
    /// <param name="AUsesUnits">The units the site can see, lower case.</param>
    /// <param name="AScopeType">The library ancestor of the enclosing class, '' for none; its member AName hides the variable.</param>
    /// <param name="AOwnUses">The units of the file's own uses clauses.</param>
    /// <returns>The type name; '' when no or more than one variable answers, the type is no plain name, or the site
    /// means another type by that name than the unit of the variable does.</returns>
    function VariableTypeText(const AName: string; const AUsesUnits: TArray<string>; const AScopeType: string;
      const AOwnUses: TArray<string>): string;
    /// <summary>1.69 E-RENAME-RESIDUE: the type a member of a LIBRARY generic instance stands for at the site --
    /// the instance's type argument substituted for the generic parameter the member is declared with
    /// (`TList&lt;TItem&gt;` + `Items` / `First` -> `TItem`; AMember '' = the `indexed default` property).</summary>
    /// <param name="ATypeText">The instance as the site wrote it, `Head&lt;Arg, ..&gt;`.</param>
    /// <param name="AMember">The member name, or '' for the default indexed property (`A[i]`).</param>
    /// <param name="AUsesUnits">The lower-cased uses of the unit that wrote ATypeText (System is added).</param>
    /// <param name="AIsCall">True when the site passes an argument list (`F(..)`), as SelectGenericResult.</param>
    /// <param name="AArgTypes">The call's argument type texts, as SelectGenericResult.</param>
    /// <param name="AExplicit">Explicit method type arguments (`F&lt;TFoo&gt;`), or nil.</param>
    /// <param name="AIndexed">True when the member is an indexed property: the site's next `[..]` is its own
    /// index, not an element step.</param>
    /// <returns>The member's type with every generic parameter substituted (round 2: also wrapped --
    /// `TArray&lt;T&gt;`, `TEnumerator&lt;TPair&lt;K, V&gt;&gt;`), as written at the site; '' (decline) when
    /// ATypeText is not exactly one visible library type of that arity, the member is not declared on it or
    /// its library ancestors, SelectGenericResult declines (arity, argument kinds, overloads disagree, unbound
    /// method parameter, nothing substituted), or a library type name the template writes means another
    /// declaration from the site's uses (TemplateNamesVisible).</returns>
    /// <remarks>Climbs the class-parent chain (first heritage entry) carrying the arguments; an ancestor edge
    /// whose arguments are not each one of the current parameters (`class(TBase&lt;Integer, T&gt;)`) declines,
    /// so a substitution is never guessed. A non-generic owner answers only through a generic METHOD's own
    /// parameters. The answer is a TEXT the caller resolves in the site's unit.</remarks>
    /// <remarks>1.69 PERF-INDEX: memoised on every input plus OwnUses (the only oracle state the walk reads;
    /// DeclUses is set aside for it): a repeat answers from the memo. GenericMemberTextCore is the walk.</remarks>
    function GenericMemberText(const ATypeText, AMember: string; const AUsesUnits: TArray<string>;
      AIsCall: Boolean; const AArgTypes, AExplicit: TArray<string>; out AIndexed: Boolean): string;
    /// <summary>2.2 X8: the type a parenless member step (`Owner.Name` / `Owner.Name&lt;TFoo&gt;`) of a library
    /// type yields -- GenericMemberText, but a concrete result every fitting overload agrees on is answered too
    /// (`TContainer` + `RegisterType&lt;TFoo&gt;` -> `TRegistration`).</summary>
    /// <param name="ATypeText">The owner type as written, plain or `Head&lt;Arg, ..&gt;`.</param>
    /// <param name="AMember">The member name.</param>
    /// <param name="AUsesUnits">The lower-cased uses of the unit that wrote ATypeText (System is added).</param>
    /// <param name="AExplicit">Explicit method type arguments, or nil.</param>
    /// <param name="ASubstituted">True when a generic parameter was replaced: the answer names a site type
    /// (`TFoo`); False: the answer is a library declaration's own text.</param>
    /// <returns>The type text; '' on every GenericMemberText decline except "nothing substituted".</returns>
    /// <remarks>Memoised with GenericMemberText's memo (its own key mark).</remarks>
    function GenericMemberResultText(const ATypeText, AMember: string; const AUsesUnits: TArray<string>;
      const AExplicit: TArray<string>; out ASubstituted: Boolean): string;
    /// <summary>1.69 PERF-INDEX: the uncached walk behind GenericMemberText; same contract.</summary>
    /// <param name="ATypeText">As GenericMemberText.</param>
    /// <param name="AMember">As GenericMemberText.</param>
    /// <param name="AUsesUnits">As GenericMemberText.</param>
    /// <param name="AIsCall">As GenericMemberText.</param>
    /// <param name="AArgTypes">As GenericMemberText.</param>
    /// <param name="AExplicit">As GenericMemberText.</param>
    /// <param name="APlainOk">2.2 X8: also answer a concrete result (GenericMemberResultText).</param>
    /// <param name="AIndexed">As GenericMemberText.</param>
    /// <param name="ASubstituted">As GenericMemberResultText.</param>
    /// <returns>As GenericMemberText.</returns>
    /// <remarks>2.2 X8: two visible library types of the name and arity (System.Generics.Collections and
    /// Spring.Collections both declare `TPair&lt;K, V&gt;`) are decided as Delphi does -- the unit used LAST in
    /// AUsesUnits wins.</remarks>
    function GenericMemberTextCore(const ATypeText, AMember: string; const AUsesUnits: TArray<string>;
      AIsCall: Boolean; const AArgTypes, AExplicit: TArray<string>; APlainOk: Boolean;
      out AIndexed, ASubstituted: Boolean): string;
    /// <summary>2.3 XRES23D4: the non-generic type named AName declared inside AOwner (`TDictionary.TPairEnumerator`).</summary>
    /// <param name="AStore">The store AOwner lives in.</param>
    /// <param name="AOwner">The generic library type's symbol id.</param>
    /// <param name="AName">The nested type's name.</param>
    /// <returns>Its symbol id; 0 when none, more than one, or the nested type has parameters of its own.</returns>
    function NestedTypeId(AStore: Integer; AOwner: Int64; const AName: string): Int64;
    /// <summary>2.3 XRES23D4: `Outer&lt;Args&gt;.Nested` when every candidate's result is the same plain name of a
    /// type nested in ALevel (a member typed by an enumerator or collection class of its own generic owner).</summary>
    /// <param name="AStore">The store ALevel lives in.</param>
    /// <param name="ALevel">The generic level the candidates belong to (the outer type of a nested one).</param>
    /// <param name="ACands">The member's overloads; must not be empty.</param>
    /// <param name="AArgs">ALevel's instance arguments.</param>
    /// <returns>The qualified instance text, or '' (the caller then substitutes as before).</returns>
    function NestedResultText(AStore: Integer; ALevel: Int64; const ACands: TArray<TSymbol>;
      const AArgs: TArray<string>): string;
    /// <summary>1.69 E-RENAME-RESIDUE: every library type name the candidates' result templates write (not a
    /// generic parameter, not a built-in, not TArray) is the same declaration from ASiteUses as from
    /// ADeclUses.</summary>
    /// <param name="ACands">The overloads GenericMemberText found.</param>
    /// <param name="AParams">The owner level's generic parameter names.</param>
    /// <param name="ASiteUses">The uses the substituted text is read in.</param>
    /// <param name="ADeclUses">The declaring library unit's uses.</param>
    /// <returns>False when any name is invisible or ambiguous from either side, or means two declarations.</returns>
    function TemplateNamesVisible(const ACands: TArray<TSymbol>; const AParams, ASiteUses,
      ADeclUses: TArray<string>): Boolean;
    /// <summary>True only when the library PROVES that a type named ATypeText cannot supply
    /// AMember, so a `with` target descending from it does not hide an outer AMember.</summary>
    /// <param name="ATypeText">The ancestor's name as the project wrote it; generics and unit
    /// qualifier are ignored.</param>
    /// <param name="AMember">The bare name being looked up.</param>
    /// <param name="AProjectStore">The project's store: a helper the project declares on a
    /// library type counts as a member. May be nil.</param>
    /// <returns>True when at least one library type has that leaf name and EVERY one of them
    /// has a chain wholly inside its store (TObject / IInterface / IUnknown excepted) that
    /// declares no AMember and carries no helper declaring it. False for anything else: no
    /// store, no such type, a chain leaving the library, a declaration, a helper.</returns>
    /// <remarks>
    /// Every same-leaf candidate must agree, instead of Pick's uses-based choice,
    /// because the ancestor's name was written in the DECLARING unit of a type possibly far
    /// from the site. Helper targets match by exact name (type_helpers.target_name). Does not
    /// touch the outcome counters: it binds nothing.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.IsNoDataField (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LayerVerdict.IsAbsent (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.LibraryProvesAbsent (DRagLint.Index.CallResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached, DRagLint.Index.LibraryOracle.NormalizeTypeLeaf, DRagLint.Index.LibraryOracle.TLibraryOracle.CandProvesAbsent, System.SysUtils.TStringHelper.StartsWith/1</para>
    /// <para>Reads: FStores, FTypes</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.NormalizeTypeLeaf"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.CandProvesAbsent"/>
    /// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.TLibraryOracle.AgreedMember"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MemberProvablyAbsent(const ATypeText, AMember: string; const AProjectStore: ISymbolStore): Boolean;
    /// <summary>1.70 L-OPAQUE-a2: True when the plain type name AText means the same LIBRARY type read from two
    /// units: a built-in number or string type, or one declaration visible from both.</summary>
    /// <param name="AText">A type name without arguments; anything else answers False.</param>
    /// <param name="ADeclUses">The lower-cased uses of the unit the text is written in (System is added).</param>
    /// <param name="ASiteUses">The same for the unit that reads it.</param>
    /// <returns>False with no store open, and when either side sees no such type or cannot pick one.</returns>
    function NamesSameType(const AText: string; const ADeclUses, ASiteUses: TArray<string>): Boolean;
    /// <summary>1.70 L-OPAQUE-a2: the type text a member of a library type or of its visible helper yields at the
    /// site (`pText.Trim` with pText: string -> string; AElement: what `for .. in pText.Split(..)` runs over).</summary>
    /// <param name="ATypeText">The receiver's declared type, a name without type arguments.</param>
    /// <param name="AMember">A function, field or property of that type.</param>
    /// <param name="ATypeUses">The lower-cased uses of the unit that wrote ATypeText.</param>
    /// <param name="ASiteUses">The lower-cased uses of the calling unit: helpers are looked up there.</param>
    /// <param name="AElement">True for the element type of an array result (directly or through one alias).</param>
    /// <returns>The text, which names the same type at the site (NamesSameType); empty when the type or member is
    /// not exactly one, overloads of the member disagree on the result, or the result names an owner's generic
    /// parameter.</returns>
    function MemberResultText(const ATypeText, AMember: string; const ATypeUses, ASiteUses: TArray<string>;
      AElement: Boolean): string;
    /// <summary>2.16: the declared type of a property as the library writes it, also when the site cannot name that type
    /// (`property Font;` in a unit without Vcl.Graphics). For display and storage; a name to resolve comes from MemberResultText.</summary>
    /// <param name="ATypeText">The library class the property is looked up from.</param>
    /// <param name="AProperty">The name of the property.</param>
    /// <param name="ATypeUses">The lower-cased uses of the unit that wrote ATypeText.</param>
    /// <returns>A type name; '' when the class or property is not exactly one, or the type is more than a name.</returns>
    function PropertyTypeAsWritten(const ATypeText, AProperty: string; const ATypeUses: TArray<string>): string;
    /// <summary>Outcome counters since Create.</summary>
    property Stats: TOracleStats read FStats write FStats;
    /// <summary>149 RB2 item 3: the calling file's OWN uses (lower-cased, both sections), set by
    /// the resolver around one external binding and cleared after it; nil = not known.</summary>
    /// <remarks>When set, Pick re-decides a tie (2+ visible candidates) on these + System /
    /// SysInit: a unit sees what its own uses clauses name, not what the program file uses
    /// (the ORM3 .dpr's EurekaLog units). It never overrides a single visible answer, and an
    /// own-uses tie stays ambiguous. Not thread-safe: one resolver thread owns the oracle.</remarks>
    property OwnUses: TArray<string> read FOwnUses write FOwnUses;
    /// <summary>150-RS1 (5): the uses VISIBLE at the declaration whose type text is being picked
    /// (lower-cased, interface before implementation, source order; implementation entries only
    /// when the declaration follows them), set by the resolver around one by-name binding and
    /// cleared after it; nil = not known.</summary>
    /// <remarks>When set, Pick decides an own-uses tie the way the compiler does: the candidate
    /// whose unit comes LAST in this list wins (a later uses entry shadows an earlier one; System
    /// and SysInit come first), a candidate in none of them is not visible there; and a type text
    /// WITHOUT generic arguments names only a non-generic declaration (`TList` is never
    /// TList&lt;T&gt;). Not thread-safe: one resolver thread owns the oracle.</remarks>
    property DeclUses: TArray<string> read FDeclUses write FDeclUses;
    /// <summary>1.69 150-RB2-c: the uses VISIBLE at a bare value or routine site (lower-cased: System,
    /// SysInit, the interface uses, then the implementation uses written above the site, in source
    /// order), set by the resolver around one BindBare / BindBareRead and cleared after it; nil = not
    /// known.</summary>
    /// <remarks>When set, a name two or more used library units declare is decided the way the
    /// compiler does: the unit used LAST wins, whatever the spelling at the site (identifiers are
    /// case-insensitive, so `IDYES` after `uses LibWin, LibGfx` is LibGfx.idYes). A visible library
    /// TYPE of the name still declines a value read, and a name no listed unit declares falls back to
    /// the own-uses / spelling rules. A private member of a library ancestor is passed over while it is
    /// set: no unit of the project sees one. Not thread-safe: one resolver thread owns the oracle.</remarks>
    property SiteUses: TArray<string> read FSiteUses write FSiteUses;
    /// <summary>150-RS1 (4): the project's unit scope names (DCC_Namespace, lower-cased), set once
    /// by the resolver; nil = not known.</summary>
    /// <remarks>A bare uses entry (`Forms`) names `scope.Forms` only for a listed scope: a library
    /// candidate reached through such an entry under any OTHER prefix (FMX.Forms in a VCL project)
    /// is not visible, and Pick does not count it.</remarks>
    property Namespaces: TArray<string> read FNamespaces write FNamespaces;
  end;

/// <summary>A declared type text reduced to the name the oracle and refs.receiver_type_text
/// carry: generic arguments and unit qualifier stripped, a leading '^' kept.</summary>
/// <param name="ATypeText">A declaration's type text, e.g. 'System.Classes.TStream', 'TList&lt;T&gt;'.</param>
/// <returns>The leaf (`TStream`, `TList`, `^TRec`), or '' when the text is not a plain type
/// name (`array of T`, `class of T`, a set, a procedural type).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.AgreedMember (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.CandProvesAbsent (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.IsForInIntrinsicType (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.MemberProvablyAbsent (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.MemberResultText (DRagLint.Index.LibraryOracle.pas) (+3 more)</para>
/// <para>Calls: DRagLint.Index.LibraryOracle.Lookup.NormalizeTypeLeaf</para>
/// <para>Returns: DRagLint.Index.LibraryOracle.Lookup.NormalizeTypeLeaf(ATypeText)</para>
/// <para>Directives: inline</para>
/// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.NormalizeTypeLeaf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NormalizeTypeLeaf(const ATypeText: string): string; inline;

/// <summary>True for an ancestor every class or interface has whether or not it is indexed.</summary>
/// <param name="AName">The ancestor's name as written, possibly unit-qualified.</param>
/// <returns>True for TObject, IInterface and IUnknown, whose members the caller answers from
/// its own floor list.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.AncestorRows (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.CandProvesAbsent (DRagLint.Index.LibraryOracle.pas)</para>
/// <para>Calls: DRagLint.Index.LibraryOracle.Lookup.IsRootAncestorName</para>
/// <para>Returns: DRagLint.Index.LibraryOracle.Lookup.IsRootAncestorName(AName)</para>
/// <para>Directives: inline</para>
/// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.IsRootAncestorName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRootAncestorName(const AName: string): Boolean; inline;

const
  /// <summary>1.69 E-RENAME-RESIDUE: the argument-type text of an integer / real literal
  /// (SelectGenericResult's AArgTypes).</summary>
  ARG_KIND_NUM = '#num';
  /// <summary>1.69 E-RENAME-RESIDUE: the argument-type text of a string / char literal.</summary>
  ARG_KIND_STR = '#str';

/// <summary>1.69 E-RENAME-RESIDUE: the type ONE member access / call yields once generic arguments are
/// substituted -- the owner type's (AOwnerParams -> AOwnerArgs) and the member's own method parameters
/// (explicit AExplicit, else inferred from an argument passed for a parameter typed exactly by one).</summary>
/// <param name="ACands">Every member of the name one type declares (overloads); rows of kind field, property
/// (AIndexed answers an indexed one), method or function. For AMember '' callers pass the default property.</param>
/// <param name="AOwnerParams">The owner type's generic parameter names, in order.</param>
/// <param name="AOwnerArgs">The arguments for AOwnerParams, as written at the site; same length.</param>
/// <param name="AExplicit">Explicit method type arguments (`F&lt;TFoo&gt;`), or nil.</param>
/// <param name="AIsCall">True when the site has an argument list (`F(..)`); False for `F` / `F&lt;X&gt;`.</param>
/// <param name="AArgTypes">One text per call argument: ARG_KIND_NUM, ARG_KIND_STR, a type name, or '' unknown.</param>
/// <param name="AIndexed">True when the one answering member is an indexed property.</param>
/// <returns>The substituted type text; '' (decline) when no candidate fits the arity, the candidates left
/// after the argument-kind check disagree, a method parameter the result names is not bound, or NOTHING
/// was substituted (a concrete result is left to the other paths).</returns>
/// <remarks>An argument excludes an overload only when it is a literal or a built-in number / string type
/// and the parameter is of another built-in family or a named non-builtin type; a class-typed argument
/// never excludes (it may be a descendant), so an undecidable pick declines. Pure.</remarks>
function SelectGenericResult(const ACands: TArray<TSymbol>; const AOwnerParams, AOwnerArgs, AExplicit: TArray<string>;
  AIsCall: Boolean; const AArgTypes: TArray<string>; out AIndexed: Boolean): string;


/// <summary>1.69 E-RENAME-RESIDUE: the generic parameter NAMES of a declaration, in order (`&lt;K, V&gt;`,
/// `T: class`, `A; B: record` -> constraints after a group's ':' dropped).</summary>
/// <param name="AParams">A symbol's generic_params text, with or without the angle brackets.</param>
/// <returns>The names; empty for ''.</returns>
function GenericParamNames(const AParams: string): TArray<string>;

/// <summary>1.69 E-RENAME-RESIDUE: the top-level comma-separated items of AText (`string, TList&lt;X&gt;` -> 2).</summary>
/// <param name="AText">An argument list without its brackets.</param>
/// <returns>The trimmed items; empty for ''.</returns>
function SplitTopLevel(const AText: string): TArray<string>;

const
  /// <summary>The class every class with no written parent descends from (re-exported from the lookup unit).</summary>
  IMPLICIT_ROOT_CLASS = DRagLint.Index.LibraryOracle.Lookup.IMPLICIT_ROOT_CLASS;
  /// <summary>1.51.1 B02: refs.external_kind of a `read` ref bound to a library var, const,
  /// field or property -- external_target names a VALUE, not a routine.</summary>
  EXTERNAL_KIND_VALUE          = 'value';
  /// <summary>1.51.1 B04: refs.external_kind of a `read` ref (2.8 CTORCALL28: or a `member-access` ref) that CALLS the
  /// library routine external_target names: written without parentheses, or with type arguments before them
  /// (`TArray.Sort<Integer>(Rest)`). Such a call has no row of kind `call`.</summary>
  EXTERNAL_KIND_PARENLESS_CALL = 'parenless-call';
  /// <summary>1.51.1 B04: refs.external_kind of a `read` or `member-access` ref that names a library routine as a
  /// VALUE (`@F`, a procedural argument): its identity, not a call.</summary>
  EXTERNAL_KIND_PROC_VALUE     = 'proc-value';

implementation

uses
  System.StrUtils,
  DRagLint.Core.Encoding;

const
  OK_CALL   : TOracleKindSet = [skProcedure, skFunction, skMethod, skConstructor, skDestructor];
  OK_ACCESS : TOracleKindSet = [skProcedure, skFunction, skMethod, skConstructor, skDestructor, skProperty, skField];
  { What a pending segment / an inherited head may be: a value or a parenless function. }
  STEP_KINDS: TOracleKindSet = [skField, skProperty, skMethod, skFunction];
  R_NO_MEMBER = 'no-member';
  R_NO_STORE  = 'no-store';
  R_INTRINSIC = 'intrinsic';   // D08: no declaration exists (`TBytes.Create`)
  R_LATE_BOUND= 'late-bound';  // D10: the routine is chosen at run time (an event property)

function NormalizeTypeLeaf(const ATypeText: string): string;
begin
  Result:= DRagLint.Index.LibraryOracle.Lookup.NormalizeTypeLeaf(ATypeText);
end;

function IsRootAncestorName(const AName: string): Boolean;
begin
  Result:= DRagLint.Index.LibraryOracle.Lookup.IsRootAncestorName(AName);
end;


{ 1.63 FOLD-RES F5: the element type text of an array type text -- `array of X`, `array [..] of X`, `TArray<X>`;
  '' for anything else (a named type is stepped through its default property instead). }
function ArrayElementText(const ATypeText: string): string;
const
  ARRAY_WORD = 'array';
  OF_WORD = ' of ';
  TARRAY_HEAD = 'tarray<';
begin
  Result:= '';
  var T: string:= Trim(ATypeText);
  var Lc: string:= LowerCase(T);
  if Lc.StartsWith(ARRAY_WORD) then
  begin
    var Depth: Integer:= 0;
    for var I: Integer:= Length(ARRAY_WORD) + 1 to Length(Lc) - Length(OF_WORD) + 1 do
    begin
      if Lc[I] = '[' then Inc(Depth)
      else if Lc[I] = ']' then Dec(Depth)
      else if (Depth = 0) and (Copy(Lc, I, Length(OF_WORD)) = OF_WORD) then Exit(Trim(Copy(T, I + Length(OF_WORD), MaxInt)));
    end;
  end
  else if (Lc.StartsWith(TARRAY_HEAD) or Lc.StartsWith('system.' + TARRAY_HEAD)) and Lc.EndsWith('>') then
    Result:= Trim(Copy(T, Pos('<', T) + 1, Length(T) - Pos('<', T) - 1));
end;

{ 1.65 EXT165-RES X4: AWord is one blank-separated word of ADirectives (`default` is not in `nodefault`). }
function HasDirectiveWord(const ADirectives, AWord: string): Boolean;
begin
  Result:= (' ' + LowerCase(Trim(ADirectives)) + ' ').Contains(' ' + LowerCase(AWord) + ' ');
end;

{ 1.65 EXT165-RES X5: the index ranges of a STATIC array type text, split at the top-level commas of its first
  bracket group -- `array [0 .. 1, Byte] of X` -> ['0 .. 1', 'Byte']; [] for `array of X`, `TArray<X>` or anything
  that is not an array text. }
function ArrayDimTexts(const ATypeText: string): TArray<string>;
begin
  Result:= [];
  var T: string:= Trim(ATypeText);
  if not T.StartsWith('array', True) then Exit;
  T:= Trim(Copy(T, Length('array') + 1, MaxInt));
  if not T.StartsWith('[') then Exit;
  var Depth: Integer:= 0;
  var Start: Integer:= 2;
  for var I: Integer:= 1 to Length(T) do
  begin
    if CharInSet(T[I], ['[', '(']) then Inc(Depth)
    else if CharInSet(T[I], [']', ')']) then
    begin
      Dec(Depth);
      if Depth = 0 then
      begin
        Result:= Result + [Trim(Copy(T, Start, I - Start))];
        Exit;
      end;
    end
    else if (T[I] = ',') and (Depth = 1) then
    begin
      Result:= Result + [Trim(Copy(T, Start, I - Start))];
      Start := I + 1;
    end;
  end;
  Result:= []; { unbalanced }
end;

{ 1.65 EXT165-RES X5: takes up to ALeft index dimensions off the array type text AText -- `array [a, b] of X` has
  two, `array of X` / `TArray<X>` one -- leaving the rest (`array [b] of X`) or the element X, and ALeft lowered by
  what was taken; False (both unchanged) when AText is not an array type text. }
function StepArrayDims(var AText: string; var ALeft: Integer): Boolean;
begin
  var Element: string:= ArrayElementText(AText);
  Result:= Element <> '';
  if not Result then Exit;
  var Dims: TArray<string>:= ArrayDimTexts(AText);
  if Length(Dims) <= ALeft then
  begin
    Dec(ALeft, if Length(Dims) = 0 then 1 else Length(Dims));
    AText:= Element;
    Exit;
  end;
  AText:= 'array [' + string.Join(', ', Dims, ALeft, Length(Dims) - ALeft) + '] of ' + Element;
  ALeft:= 0;
end;

{ The declared type text a member stands for: a field's type, a property's type
  (after any index parameters), a function's return type; '' for a procedure. }
function MemberTypeText(const AMember: TSymbol): string;
var
  S    : string ;
  Depth: Integer;
  K    : Integer;
begin
  S:= Trim(AMember.Signature);
  if AMember.Kind = skField then Exit(S);
  if (S <> '') and CharInSet(S[1], ['(', '[']) then
  begin
    Depth:= 0;
    for K:= 1 to Length(S) do
    begin
      if CharInSet(S[K], ['(', '[']) then Inc(Depth)
      else if CharInSet(S[K], [')', ']']) then
      begin
        Dec(Depth);
        if Depth = 0 then
        begin
          S:= TrimLeft(Copy(S, K + 1, MaxInt));
          Break;
        end;
      end;
    end;
    if Depth <> 0 then Exit('');
  end;
  if (S <> '') and (S[1] = ':') then S:= Trim(Copy(S, 2, MaxInt))
  else if AMember.Kind <> skProperty then Exit('');
  K:= Pos(';', S);
  if K > 0 then S:= Trim(Copy(S, 1, K - 1));
  K:= Pos(' ', S);
  if K > 0 then S:= Copy(S, 1, K - 1); // `TFoo read GetFoo write SetFoo`
  Result:= S;
end;


function TLibraryOracle.BindIntrinsic(const AReceiver, AMember: string; const AUsesUnits: TArray<string>): string;
begin
  var Lt: Integer:= Pos('<', AReceiver);
  var GenericHead: Boolean:= (Lt > 1) and AReceiver.EndsWith('>') and IsIdent(Copy(AReceiver, 1, Lt - 1));
  Result      := '';
  FLastKind   := '';
  FLastLocalId:= 0;
  NoteHelper(Default(TLibCand));
  if (Length(FStores) > 0) and SameText(AMember, 'Create') and GenericHead
     and IsDynArrayType(AReceiver, AUsesUnits + [IMPLICIT_ROOT_UNIT, 'sysinit'], 0) then
    Result:= Count(INTRINSIC_DYNARRAY_CREATE, R_INTRINSIC);
end;

function TLibraryOracle.IsForInIntrinsicType(const ATypeText: string; const AUsesUnits: TArray<string>): Boolean;
const
  { a library alias's signature, lower-cased: what the compiler enumerates itself }
  INTRINSIC_SIG_PREFIXES: array[0..5] of string = ('set of', 'array', 'packed array', 'string[', 'type ansistring',
    'type string');
  INTRINSIC_SIGS: array[0..6] of string = ('string', 'ansistring', 'widestring', 'unicodestring', 'rawbytestring',
    'utf8string', 'shortstring');

  function IntrinsicSig(const ASig: string): Boolean;
  begin
    Result:= False;
    for var P: string in INTRINSIC_SIG_PREFIXES do
      if ASig.StartsWith(P) then Exit(True);
    for var S: string in INTRINSIC_SIGS do
      if ASig = S then Exit(True);
  end;

begin
  var Vis: TArray<string>:= AUsesUnits + [IMPLICIT_ROOT_UNIT, 'sysinit'];
  if Length(FStores) = 0 then Exit(False);
  if IsDynArrayType(ATypeText, Vis, 0) then Exit(True);
  var Text: string:= Trim(ATypeText);
  var Leaf: string:= NormalizeTypeLeaf(Text);
  if (Leaf = '') or Leaf.StartsWith('^') or NamesVisibleType(Text, Leaf, Vis) then Exit(False);
  var Seen: TArray<TLibCand>:= InQualifier(Text, VisibleOf(Cached(FAliases, Leaf, [skTypeAlias], False), Vis));
  Result:= Length(Seen) > 0;
  for var C: TLibCand in Seen do
    Result:= Result and IntrinsicSig(LowerCase(Trim(C.Sig)));
end;

{ E-RECV-UNDECIDABLE D05: every library helper whose target is named ALeaf
  (`record helper for string` -> TStringHelper), one candidate per helper.
  2.3 XRES23E (R22E A6): LongInt / LongWord name the compiler's Integer / Cardinal on Windows (the
  platforms the library DBs hold), so their helpers are those types' helpers. }
function TLibraryOracle.HelperCands(const ALeaf: string): TArray<TLibCand>;  // dl:ok method-order@fa9e -- REVIEWED 2026-12-23 ORACLESPLIT24: body order carried unchanged by the pure move (before the split the same disorder was reviewed at Key)
begin
  var K: string:= LowerCase(ALeaf);
  if K = 'longint' then K:= 'integer'
  else if K = 'longword' then K:= 'cardinal';
  if FHelperTypes.TryGetValue(K, Result) then Exit;
  Result:= [];
  for var Si:= 0 to High(FStores) do
  begin
    if FStores[Si] = nil then Continue;
    for var H: THelperEdge in FStores[Si].FindHelpersOfType(K) do
    begin
      var S: TSymbol:= FStores[Si].GetSymbolById(H.HelperSymbolId);
      if (S.Id <= 0) or not Admits(Si, S.FileId) then Continue;
      var C: TLibCand:= Default(TLibCand);
      C.Store   := Si;
      C.Ids     := [S.Id];
      C.QName   := S.QualifiedName;
      C.Name    := S.Name;
      C.UnitStem:= UnitStemOf(Si, S.FileId);
      C.SeenIn  := [C.UnitStem];
      C.FileId  := S.FileId;
      C.Kind    := S.Kind;
      C.Sig     := S.Signature;
      C.HelpsId := H.TargetSymbolId;
      C.Helps   := K;
      C.ImplOnly:= SameText(S.Section, 'implementation');
      Result:= Result + [C];
    end;
  end;
  FHelperTypes.Add(K, Result);
end;

function TLibraryOracle.HelpersInScope(const ALeaf: string; const AVisible: TArray<string>): TArray<TLibCand>;
begin
  Result:= [];
  var OwnUnit: string:= if Length(AVisible) > 0 then AVisible[0] else '';
  for var H: TLibCand in HelperCands(ALeaf) do
  begin
    var InOwnCopy: Boolean:= (H.Store = FOverlay) and (OwnUnit = H.UnitStem);
    if InUses(H.UnitStem, AVisible) and ScopeVisible(H.UnitStem, AVisible) and (InOwnCopy or not H.ImplOnly) then
      Result:= Result + [H];
  end;
end;

{ A type name no library type answers may still have members: a built-in type's
  helper (`S.Split`, `B.ToString`). Only one helper per type is active in Delphi,
  so exactly one visible helper answers; two decline. The helper's scope is the
  CALLING file's (AHelperUses), whatever unit named the type. }
function TLibraryOracle.PickTypeOrHelper(const ATypeText: string; const ATypeUses, AHelperUses: TArray<string>;
  out ACand: TLibCand; out AReason: string): Boolean;
begin
  Result:= PickType(ATypeText, ATypeUses, ACand, AReason);
  if Result or (AReason <> R_NO_TYPE) then Exit;
  var Leaf: string:= NormalizeTypeLeaf(ATypeText);
  if (Leaf = '') or Leaf.StartsWith('^') then Exit;
  { 1.65 EXT165-RES X2: no type of the name, but exactly one visible library POINTER alias (`PRxRec = ^TRxRec`):
    `PRxRec(P).Count` dereferences implicitly, so the pointee answers, named in the unit that declared the alias. }
  var Ptrs: TArray<TLibCand>:= [];
  for var A: TLibCand in InQualifier(ATypeText, VisibleOf(Cached(FAliases, Leaf, [skTypeAlias], False), ATypeUses)) do
    if Trim(A.Sig).StartsWith('^') then Ptrs:= Ptrs + [A];
  { 2.2 R22B (X9): System is in scope before every unit a file uses, so a pointer alias a used unit declares hides
    System's of the same name (`PTypeInfo`: System.TypInfo's, not System's) }
  if Length(Ptrs) > 1 then
  begin
    var Used: TArray<TLibCand>:= [];
    for var A: TLibCand in Ptrs do
      if A.UnitStem <> IMPLICIT_ROOT_UNIT then Used:= Used + [A];
    if Length(Used) = 1 then Ptrs:= Used;
  end;
  if Length(Ptrs) = 1 then
  begin
    var Pointee: string:= Trim(Copy(Trim(Ptrs[0].Sig), 2, MaxInt));
    { 2.2 R22B (X9): the pointee is named where the alias is declared, and that unit's own types come before
      everything it uses (`PTypeInfo = ^TTypeInfo` in System.TypInfo is System.TypInfo.TTypeInfo, not System's) }
    if IsIdent(Pointee) then
    begin
      var Own: TArray<TLibCand>:= [];
      for var C: TLibCand in Cached(FTypes, NormalizeTypeLeaf(Pointee), TYPE_KINDS, True) do
        if (C.Store = Ptrs[0].Store) and (C.FileId = Ptrs[0].FileId) then Own:= Own + [C];
      if Length(Own) = 1 then
      begin
        ACand  := Own[0];
        AReason:= '';
        Exit(True);
      end;
    end;
    if (Pointee <> '') and not Pointee.StartsWith('^') then
      Exit(PickType(Pointee, LibraryUses(Ptrs[0].Store, Ptrs[0].FileId) + [IMPLICIT_ROOT_UNIT, 'sysinit'], ACand, AReason));
  end;
  var Seen: TArray<TLibCand>:= HelpersInScope(Leaf, AHelperUses); { 2.3 XRESHELP23 }
  if Length(Seen) = 1 then
  begin
    ACand  := Seen[0];
    AReason:= '';
    Exit(True);
  end;
  if Length(Seen) > 1 then AReason:= R_AMBIGUOUS;
end;

function TLibraryOracle.SimpleTypeHelper(const AChain, AMember: string; AKind: TExternalKind;
  const AVisible: TArray<string>; const ASeenValues: TArray<TLibCand>; var ATypeText, AReason: string): string;
var
  Hit     : TSymbol;
  HitStore: Integer;

  { 2.3 XRES23E (R22E A6): `Integer.MaxValue.ToString` -- the helpers of the type the helper member AStep is
    declared with (a typed const's `Integer = 2147483647` reads Integer); none when AStep is no plain member }
  function StepHelpers(const AHelper: TLibCand; const AStep: string): TArray<TLibCand>;
  begin
    Result:= [];
    if not IsValidIdent(AStep) or not DeclaringMember(AHelper, AStep, Hit, HitStore) then Exit;
    var Sig: string:= Trim(Hit.Signature);
    var Eq: Integer:= Pos('=', Sig);
    var StepType: string:= if (Hit.Kind = skConstDecl) and (Eq > 1) then Trim(Copy(Sig, 1, Eq - 1)) else MemberTypeText(Hit);
    if IsValidIdent(StepType) then Result:= HelpersInScope(NormalizeTypeLeaf(StepType), AVisible);
  end;

begin
  Result:= '';
  var Segs: TArray<string>:= AChain.Split(['.']);
  if (Length(ASeenValues) > 0) or (Length(Segs) > 2) then Exit;
  var Seen: TArray<TLibCand>:= HelpersInScope(NormalizeTypeLeaf(Segs[0]), AVisible); { 2.3 XRESHELP23 }
  if (Length(Segs) = 2) and (Length(Seen) = 1) then Seen:= StepHelpers(Seen[0], Trim(Segs[1]));
  if Length(Seen) <> 1 then Exit;
  var Why: string:= '';
  Result:= if (AKind = ekMemberAccess) and DeclaringMember(Seen[0], AMember, Hit, HitStore) and (Hit.Kind = skConstDecl)
           then Hit.QualifiedName else MemberOf(Seen[0], AMember, AKind, Why);
  if Result = '' then Exit;
  NoteHelper(Seen[0]);
  AReason  := Why;
  ATypeText:= Seen[0].Name;
end;

{ One target whichever candidate the type name means: every candidate is a class and each
  declares the member under the same qualified name. Only the candidates AUses can see are
  asked when any is visible (a unit the file does not use cannot be what the name means --
  wave-146 b7 leftover, `List.Free` on TList<T> beside Spring's unseen TList); with none
  visible, every candidate is asked as before. }
function TLibraryOracle.AgreedMember(const ATypeText, AMember: string; AKind: TExternalKind;
  const AUses: TArray<string>): string;
var
  Hit     : TSymbol;
  HitStore: Integer;
begin
  Result:= '';
  var Cands: TArray<TLibCand>:= Cached(FTypes, NormalizeTypeLeaf(ATypeText), TYPE_KINDS, True);
  var Seen: TArray<TLibCand>:= VisibleOf(Cands, AUses);
  if Length(Seen) > 0 then Cands:= Seen;
  for var C: TLibCand in Cands do
  begin
    if (C.Kind <> skClass) or not DeclaringMember(C, AMember, Hit, HitStore)
       or (Hit.Kind not in (if AKind = ekMemberAccess then OK_ACCESS else OK_CALL)) then Exit('');
    if (Result <> '') and not SameText(Result, Hit.QualifiedName) then Exit('');
    Result:= Hit.QualifiedName;
    NoteLocal(HitStore, Hit);
  end;
end;

function TLibraryOracle.HelpersDeclare(const AStore: ISymbolStore; const AStoreTag, ATypeName, AMember: string): Boolean;
var
  CacheKey: string;
  Names   : string;
begin
  { One `;name;name;` list per store and type: a with target is asked about many names. }
  CacheKey:= AStoreTag + '#' + LowerCase(ATypeName);
  if not FHelperMembers.TryGetValue(CacheKey, Names) then
  begin
    Names:= ';';
    for var H: THelperEdge in AStore.FindHelpersOfType(ATypeName) do
      for var S: TSymbol in AStore.FindAllChildSymbols(H.HelperSymbolId) do
        Names:= Names + LowerCase(S.Name) + ';';
    FHelperMembers.Add(CacheKey, Names);
  end;
  Result:= Names.Contains(';' + LowerCase(AMember) + ';');
end;

function TLibraryOracle.CandProvesAbsent(const ACand: TLibCand; const AMember: string;
  const AProjectStore: ISymbolStore): Boolean;
var
  Hit  : TSymbol;
  Chain: TArray<string>;
begin
  if DeclaringMember(ACand, AMember, Hit) then Exit(False);
  Chain:= [ACand.Name, 'TObject'];
  for var Id: Int64 in ACand.Ids do
    for var A: TTypeAncestor in Ancestors(ACand.Store, Id) do
      if A.Resolved and (A.SymbolId > 0) then Chain:= Chain + [NormalizeTypeLeaf(A.Name)]
      else if not IsRootAncestorName(A.Name) then Exit(False);
  for var TypeName: string in Chain do
  begin
    if (AProjectStore <> nil) and HelpersDeclare(AProjectStore, 'project', TypeName, AMember) then Exit(False);
    for var Si:= 0 to High(FStores) do  { the overlay is the project store: AProjectStore answers for it }
      if (Si <> FOverlay) and (FStores[Si] <> nil) and HelpersDeclare(FStores[Si], IntToStr(Si), TypeName, AMember) then
        Exit(False);
  end;
  Result:= True;
end;

function TLibraryOracle.MemberProvablyAbsent(const ATypeText, AMember: string;
  const AProjectStore: ISymbolStore): Boolean;
begin
  var Leaf: string:= NormalizeTypeLeaf(ATypeText);
  if (Length(FStores) = 0) or (Leaf = '') or Leaf.StartsWith('^') then Exit(False);
  var Cands: TArray<TLibCand>:= Cached(FTypes, Leaf, TYPE_KINDS, True);
  Result:= Length(Cands) > 0;
  for var C: TLibCand in Cands do
    Result:= Result and CandProvesAbsent(C, AMember, AProjectStore);
end;

function TLibraryOracle.StepPending(var ACand: TLibCand; const APending: string;  // dl:ok too-many-exit-points@0d5a -- 1.63 F5: one decline per step that cannot be proved (no member, generic parameter, no default property, no type); REVIEWED 2026-12-15 v169 INT-ROLL7: subscript marks carry their arity (EXT165-RES X5); each exit is still one step that cannot be proved
  const AHelperUses: TArray<string>; out AReason: string): Boolean;
const
  MARK_OPEN  = '[';
  MARK_CLOSE = ']';
  INDEXED_DIRECTIVE = 'indexed';
var
  Hit     : TSymbol ;
  HitStore: Integer ; { 1.67 COND-ORACLE: Hit's store -- the overlay when the chain reached a copy }
  Next    : TLibCand;

  { The type text in hand becomes the candidate: the text is named in Uses (the unit that wrote it). }
  function Pick(const AText: string; const AUses: TArray<string>): Boolean;
  begin
    Result:= PickTypeOrHelper(AText, AUses, AHelperUses, Next, AReason);
    if Result then ACand:= Next
    else if AReason = R_NO_TYPE then AReason:= R_NO_MEMBER;
  end;

begin
  AReason:= '';
  if APending = '' then Exit(True);
  for var Seg: string in APending.Split(['.']) do
  begin
    { 1.63 FOLD-RES F5: a segment is a member name, then one mark per subscript group; a mark alone is the
      element of the value so far. 1.65 EXT165-RES X5: a mark is `[` + one `,` per further index + `]` -- the
      group's ARITY, which is how many dimensions of a static array it takes. }
    var Name  : string:= Trim(Seg);
    var Groups: TArray<Integer>:= [];
    while Name.EndsWith(MARK_CLOSE) do
    begin
      var Open: Integer:= Name.LastIndexOf(MARK_OPEN);
      if (Open < 0) or (Copy(Name, Open + 2, Length(Name) - Open - 2).Replace(',', '') <> '') then
      begin
        AReason:= R_NO_MEMBER;
        Exit(False);
      end;
      Groups:= [Length(Name) - Open - 1] + Groups;
      Name  := TrimRight(Copy(Name, 1, Open));
    end;
    var Text    : string:= '';
    var TextUses: TArray<string>:= nil;
    var TextHit : TSymbol:= Default(TSymbol); { the member whose declaration wrote Text }
    var TextStore: Integer:= ACand.Store;     { TextHit's store }
    var OwnIndex: Boolean:= False;
    if Name <> '' then
    begin
      if not DeclaringMember(ACand, Name, Hit, HitStore) or (Hit.Kind not in STEP_KINDS) or Name.Contains('[') then
      begin
        AReason:= R_NO_MEMBER;
        Exit(False);
      end;
      { The member's type is named in ITS declaring unit: prefer that unit, then
        what that unit uses -- never the project file's uses. }
      Text     := MemberTypeText(Hit);
      TextUses := LibraryUses(HitStore, Hit.FileId);
      TextHit  := Hit;
      TextStore:= HitStore;
      OwnIndex:= (Hit.Kind = skProperty) and StartsText(INDEXED_DIRECTIVE, Hit.Directives);
      if NamesOwnerGeneric(HitStore, Hit, Text) then
      begin
        AReason:= R_NO_MEMBER;
        Exit(False);
      end;
    end
    else if Length(Groups) = 0 then
    begin
      AReason:= R_NO_MEMBER;
      Exit(False);
    end;
    for var Arity: Integer in Groups do
    begin
      if OwnIndex then
      begin
        OwnIndex:= False; { an indexed property's own [..]: its type IS the element }
        Continue;
      end;
      var Left: Integer:= Arity;
      while Left > 0 do
      begin
        if StepArrayDims(Text, Left) then
        begin
          if NamesOwnerGeneric(TextStore, TextHit, Text) then { TArray<T> of a generic type: T is unknown here }
          begin
            AReason:= R_NO_MEMBER;
            Exit(False);
          end;
          Continue;
        end;
        if (Text <> '') and not Pick(Text, TextUses) then Exit(False);
        if not DefaultProperty(ACand, Hit, HitStore) or NamesOwnerGeneric(HitStore, Hit, MemberTypeText(Hit)) then
        begin
          AReason:= R_NO_MEMBER;
          Exit(False);
        end;
        Text     := MemberTypeText(Hit);
        TextUses := LibraryUses(HitStore, Hit.FileId);
        TextHit  := Hit;
        TextStore:= HitStore;
        Left    := 0; { a default property's own index takes the whole group }
      end;
    end;
    if (Text <> '') and not Pick(Text, TextUses) then Exit(False);
  end;
  Result:= True;
end;

function TLibraryOracle.DefaultProperty(const ACand: TLibCand; out AHit: TSymbol; out AHitStore: Integer): Boolean;
begin
  AHit := Default(TSymbol);
  var Props: TArray<TSymbol>:= DefaultProperties(ACand, AHitStore);
  if Length(Props) = 0 then Exit(False);
  for var P: TSymbol in Props do
    if not SameText(MemberTypeText(P), MemberTypeText(Props[0])) then Exit(False);
  AHit  := Props[0];
  Result:= True;
end;

function TLibraryOracle.DefaultProperties(const ACand: TLibCand; out AStore: Integer): TArray<TSymbol>;
begin
  Result:= [];
  AStore:= ACand.Store;
  for var L: TOracleLink in VisitLinks(ACand, 0) do
  begin
    for var S: TSymbol in Kids(L.Store, L.Id) do
      if (S.Kind = skProperty) and HasDirectiveWord(S.Directives, PROPERTY_INDEXED_DIRECTIVE)
         and HasDirectiveWord(S.Directives, PROPERTY_DEFAULT_DIRECTIVE) then
        Result:= Result + [S];
    if Length(Result) > 0 then
    begin
      AStore:= L.Store;
      Exit;
    end;
  end;
end;

function TLibraryOracle.IndexDefaultTarget(const ATypeText, APending: string; const AUses: TArray<string>;
  out AReason: string): string;
var
  C  : TLibCand;
  Hit: TSymbol;
begin
  Result:= '';
  var Dot : Integer:= APending.LastIndexOf('.');
  var Head: string:= if Dot >= 0 then Copy(APending, 1, Dot) else '';
  var Last: string:= Copy(APending, Dot + 2, MaxInt);
  if not PickType(ATypeText, AUses, C, AReason) or not StepPending(C, Head, AUses, AReason) then Exit;
  AReason:= R_NO_MEMBER;
  { A member the subscript follows directly: an indexed property's subscript is its OWN index (`L.Items[0]`),
    an array member's is the array's. }
  if (Last <> '') and not Last.EndsWith(']') and DeclaringMember(C, Last, Hit) then
  begin
    var OwnIndex: Boolean:= (Hit.Kind = skProperty) and HasDirectiveWord(Hit.Directives, PROPERTY_INDEXED_DIRECTIVE);
    if OwnIndex or (ArrayElementText(MemberTypeText(Hit)) <> '') then Exit;
  end;
  if not StepPending(C, Last, AUses, AReason) then Exit;
  var PropStore: Integer;
  var Props: TArray<TSymbol>:= DefaultProperties(C, PropStore);
  AReason:= R_NO_MEMBER;
  if Length(Props) = 0 then Exit;
  for var P: TSymbol in Props do
    if not SameText(P.QualifiedName, Props[0].QualifiedName) then Exit;
  AReason:= '';
  Result := Props[0].QualifiedName;
  NoteLocal(PropStore, Props[0]);
end;

function TLibraryOracle.NamesOwnerGeneric(AStore: Integer; const AMember: TSymbol; const ATypeText: string): Boolean;
begin
  Result:= False;
  if (ATypeText = '') or (AMember.ParentId <= 0) or (AStore < 0) or (AStore > High(FStores)) then Exit;
  var Params: string:= FStores[AStore].GetSymbolById(AMember.ParentId).GenericParams;
  if Params = '' then Exit;
  { the type ITSELF, not an argument of it: IEnumerator<T> is still a type whose members the library declares }
  var Leaf: string:= Trim(ATypeText);
  if Leaf.IndexOf('<') >= 0 then Leaf:= Trim(Copy(Leaf, 1, Leaf.IndexOf('<')));
  for var P: string in Params.Split([',', ';', ' ', '<', '>', ':'], TStringSplitOptions.ExcludeEmpty) do
    if SameText(Leaf, Trim(P)) then Exit(True);
end;

function TLibraryOracle.MemberOf(const ACand: TLibCand; const AMember: string; AKind: TExternalKind;
  out AReason: string): string;
var
  Hit     : TSymbol;
  HitStore: Integer;
begin
  AReason:= '';
  NoteHelper(Default(TLibCand));
  if DeclaringMember(ACand, AMember, Hit, HitStore) then
  begin
    NoteHelper(ACand);
    if Hit.Kind in (if AKind = ekMemberAccess then OK_ACCESS else OK_CALL) then
    begin
      NoteLocal(HitStore, Hit);
      Exit(Hit.QualifiedName);
    end;
    { D10: a call through a property or field -- an event; what runs is decided at run time,
      so the answer is the PROPERTY, marked late-bound (never a routine). }
    if (AKind = ekCall) and (Hit.Kind in [skProperty, skField]) then
    begin
      AReason:= R_LATE_BOUND;
      NoteLocal(HitStore, Hit);
      Exit(Hit.QualifiedName);
    end;
  end;
  NoteHelper(Default(TLibCand));
  AReason:= R_NO_MEMBER;
  Result := '';
end;

procedure TLibraryOracle.NoteHelper(const ACand: TLibCand);
begin
  FLastHelps := ACand.Helps;
  FLastHelper:= if ACand.Helps <> '' then ACand.Name else '';
end;

function TLibraryOracle.BoundRoutineForms(const AQName: string; out AKind: TSymbolKind): TArray<string>;
begin
  Result:= nil;
  var Hit: TSymbol:= if (FLastHit.Id > 0) and (FLastHit.QualifiedName = '') then FStores[FLastHitStore].GetSymbolById(FLastHit.Id) else FLastHit;
  AKind:= Hit.Kind;
  if (Hit.Id <= 0) or (AKind not in OK_CALL) or not SameText(Hit.QualifiedName, AQName) then Exit;
  if FLastHitIds <> nil then
    for var Id: Int64 in FLastHitIds do Result:= Result + [FStores[FLastHitStore].GetSymbolById(Id).Signature]
  else
    for var S: TSymbol in Kids(FLastHitStore, Hit.ParentId) do
      if (S.Kind in OK_CALL) and SameText(S.Name, Hit.Name) then Result:= Result + [S.Signature];
  if Result = nil then Result:= [Hit.Signature];
end;

function TLibraryOracle.BoundValueType(const AQName: string): string;
begin
  Result:= if (FLastHit.Id > 0) and (FLastHit.Kind in [skProperty, skField]) and SameText(FLastHit.QualifiedName, AQName) then
    MemberTypeText(FLastHit) else '';
end;

function TLibraryOracle.AliasText(const AName: string; const AUsesUnits: TArray<string>): string;
begin
  Result:= '';
  for var C: TLibCand in VisibleOf(Cached(FWideTypes, AName, WIDE_TYPE_KINDS, False), AUsesUnits + ['system', 'sysinit']) do
    if Result = '' then Result:= Trim(C.Sig);
end;

function TLibraryOracle.HelperMemberWins(const ACand: TLibCand; const AMember: string; AKind: TExternalKind;
  const AVisible: TArray<string>; out AResult, AReason: string): Boolean;
begin
  AResult:= '';
  AReason:= '';
  if ACand.Name = '' then Exit(False);
  { 2.3 XRES23H: a helper whose store resolved the type it helps helps THAT type only -- ArrayHelper.TArrayHelper
    helps System.Generics.Collections.TArray, never Spring.TArray of the same name. }
  var Seen: TArray<TLibCand>:= [];
  { 2.3 XRESCHK23 / XRESHELP23: only a helper in scope at the site can hide anything (HelpersInScope) -- one
    declared in another unit's IMPLEMENTATION section never does (dxXMLReader.TEncodingHelper.Convert never
    hides TEncoding.Convert), a project copy's one only inside the copy (dxRibbon.TdxBarItemControlHelper). }
  for var H: TLibCand in HelpersInScope(ACand.Name, AVisible) do
    if (H.HelpsId = 0) or (H.Store <> ACand.Store) or (TArray.IndexOf<Int64>(ACand.Ids, H.HelpsId) >= 0) then
      Seen:= Seen + [H];
  var Declares: Integer:= -1;
  for var I: Integer:= 0 to High(Seen) do
    for var Id: Int64 in Seen[I].Ids do
      for var S: TSymbol in Kids(Seen[I].Store, Id) do
        if SameText(S.Name, AMember) and (S.Kind <> skParam) then Declares:= I;
  if Declares < 0 then Exit(False);
  if Length(Seen) > 1 then
  begin
    AReason:= R_AMBIGUOUS;
    Exit(True);
  end;
  AResult:= MemberOf(Seen[Declares], AMember, AKind, AReason);
  Result := True;
end;
function TLibraryOracle.Count(const AResult, AReason: string): string;
begin
  Result   := AResult;
  FLastKind:= '';
  if AResult = '' then FLastLocalId:= 0; { 1.67 COND-ORACLE: no answer, no project symbol }
  if (AResult <> '') and (AReason = R_LATE_BOUND) then
  begin
    Inc(FStats.LateBound);
    FLastKind:= EXTERNAL_KIND_INDIRECT;
  end
  else if (AResult <> '') and (AReason = R_INTRINSIC) then
  begin
    Inc(FStats.Intrinsic);
    FLastKind:= EXTERNAL_KIND_INTRINSIC;
  end
  else if AResult <> '' then Inc(FStats.Bound)
  else if AReason = R_AMBIGUOUS then Inc(FStats.AmbiguousType)
  else if AReason = R_NO_STORE then Inc(FStats.NoStore)
  else if AReason = R_NO_TYPE then Inc(FStats.NoType)
  else Inc(FStats.NoMember);
end;

function TLibraryOracle.Bind(const ATypeText, APending, AMember: string; AKind: TExternalKind;
  const AUsesUnits: TArray<string>; out AReason: string): string;
var
  C: TLibCand;
begin
  if AKind = ekBareCall then Exit(BindBare(AMember, AUsesUnits, '', AReason));
  Result      := '';
  AReason     := '';
  FLastLocalId:= 0;
  NoteHelper(Default(TLibCand));
  if Length(FStores) = 0 then AReason:= R_NO_STORE
  else if AMember = REF_NAME_INDEX_ACCESS then
    Result:= IndexDefaultTarget(ATypeText, APending, AUsesUnits + ['system', 'sysinit'], AReason)
  else if PickTypeOrHelper(ATypeText, AUsesUnits + ['system', 'sysinit'], AUsesUnits + ['system', 'sysinit'], C, AReason)
          and StepPending(C, APending, AUsesUnits + ['system', 'sysinit'], AReason) then
  begin
    { 2.3 XRES23D: a visible helper of the type that declares AMember hides the type's own member. }
    if not HelperMemberWins(C, AMember, AKind, AUsesUnits + ['system', 'sysinit'], Result, AReason) then
      Result:= MemberOf(C, AMember, AKind, AReason);
  end
  else if (AReason = R_AMBIGUOUS) and (APending = '') then
  begin
    Result:= AgreedMember(ATypeText, AMember, AKind, AUsesUnits + ['system', 'sysinit']);
    if Result <> '' then AReason:= '';
  end;
  { 1.69 149-RB2 (b): a receiver typed by a library ENUM name -- `TAlignK.akTop`. }
  if (Result = '') and (AKind = ekMemberAccess) and (APending = '') and (Length(FStores) > 0) then
  begin
    Result:= EnumMember(ATypeText, AMember, AUsesUnits + ['system', 'sysinit']);
    if Result <> '' then AReason:= '';
  end;
  Result:= Count(Result, AReason);
end;

function TLibraryOracle.BindHead(const AChain, AMember: string; AKind: TExternalKind;  // dl:ok too-many-exit-points@75fe, cyclomatic-complexity@121b -- R22E (was 2026-12-12 EXT169-RES-B: item 4, lane R4R; 1.69 149-RB2 b) the exits are Delphi's name-lookup ORDER for an untyped head -- inherited member, unit routine / unit value, library type, simple-type helper (2.2 X11), library enum value, library global, unit-qualified type -- each answering and leaving, plus the declines that must stop the walk
  const AUsesUnits: TArray<string>; const AScopeType: string; out AReason: string;
  out ATypeText: string): string;
var
  Segs   : TArray<string>;
  Head   : string;
  Pending: string;
  Visible   : TArray<string>;
  C      : TLibCand;
  Hit    : TSymbol;
  HitStore: Integer;
  Why    : string;

  function Finish(const AText: string): string;
  begin
    ATypeText:= AText + (if Pending <> '' then '.' + Pending else '');
    Result:= '';
    if not StepPending(C, Pending, Visible, AReason) then Exit;
    { 2.3 XRES23D: a visible helper of the type that declares AMember hides the type's own member. }
    if not HelperMemberWins(C, AMember, AKind, Visible, Result, AReason) then
      Result:= MemberOf(C, AMember, AKind, AReason);
  end;

begin
  Result      := '';
  AReason     := '';
  ATypeText   := '';
  FLastLocalId:= 0;
  NoteHelper(Default(TLibCand));
  { 2.3 XRES23H: DeclUses, when set, is the SITE's uses for the head's own pick (rung 2) -- not the scope type's. }
  var HeadDecl: TArray<string>:= FDeclUses;
  FDeclUses:= nil;
  if Length(FStores) = 0 then Exit(Count('', R_NO_STORE));
  Segs   := AChain.Split(['.']);
  Head   := Trim(Segs[0]);
  Pending:= string.Join('.', Segs, 1, Length(Segs) - 1);
  Visible   := AUsesUnits + ['system', 'sysinit'];
  { 1. Self-less: a member the enclosing class inherits from the library is
       nearer than any type or global of the name. An undecidable scope type
       (absent / ambiguous) is passed over -- a project class's library parent
       that no store holds cannot be asked. }
  if (AScopeType <> '') and PickType(AScopeType, Visible, C, Why) and DeclaringMember(C, Head, Hit, HitStore) then
  begin
    if Hit.Kind not in STEP_KINDS then Exit(Count('', R_NO_MEMBER));
    var Step: TLibCand;
    if not PickType(MemberTypeText(Hit), LibraryUses(HitStore, Hit.FileId), Step, Why) then
      Exit(Count('', R_NO_MEMBER));
    C:= Step;
    Exit(Count(Finish(C.Name), AReason));
  end;
  var Values: TArray<TLibCand>:= Cached(FValues, Head, VALUE_KINDS, False);
  var SeenValues: TArray<TLibCand>:= VisibleOf(Values, Visible);
  var SeenType: Boolean:= Length(VisibleOf(Cached(FTypes, Head, TYPE_KINDS, True), Visible)) > 0;
  { 1b. `System.SysUtils.DeleteFile`: nothing visible is named Head, so the chain is a unit. }
  if not SeenType and (Length(SeenValues) = 0) then
  begin
    var Routine: string;
    var Routines: Integer:= UnitRoutine(AChain, AMember, Visible, Routine);
    { 1.69 149-RB2 (b): `LibEnum.LIB_MAX`, `LibEnum.akTop` -- a unit-level value of exactly that unit. }
    if (Routines = 0) and (AKind = ekMemberAccess) then Routines:= UnitValue(AChain, AMember, Visible, Routine);
    if Routines > 1 then Exit(Count('', R_AMBIGUOUS));
    if Routines = 1 then Exit(Count(Routine, ''));
  end;
  if SeenType or (Length(SeenValues) = 0) then
  begin
    { 2. The head IS a library type: `TEncoding.UTF8`, `TStringList.Create`. }
    FDeclUses:= HeadDecl;
    if PickType(Head, Visible, C, Why) then Exit(Count(Finish(C.Name), AReason));
    if Why = R_AMBIGUOUS then Exit(Count('', R_AMBIGUOUS));
    Result:= SimpleTypeHelper(AChain, AMember, AKind, Visible, SeenValues, ATypeText, AReason); { 2a. 2.2 X11 }
    if Result <> '' then Exit(Count(Result, AReason));
  end
  else
    Values:= SeenValues; // a type in an unused unit does not hide what the file can see
  { 2b. 1.69 149-RB2 (b): the chain names a library ENUM -- `TAlignK.akTop`, `LibEnum.TAlignK.akNone`. }
  if (AKind = ekMemberAccess) and (Length(SeenValues) = 0) then
  begin
    var EnumValue: string:= EnumMember(AChain, AMember, Visible);
    if EnumValue <> '' then Exit(Count(EnumValue, ''));
  end;
  { 3. A library unit-level var / const: `Application`, `CodeSite`. }
  if Length(Values) > 0 then
  begin
    var V: TLibCand;
    if not Pick(Values, Visible, V, Why, nil, Head) then Exit(Count('', R_AMBIGUOUS));
    if not PickType(Trim(V.Sig), LibraryUses(V.Store, V.FileId), C, Why) then
      Exit(Count('', Why));
    Exit(Count(Finish(C.Name), AReason));
  end;
  { 4. `Unit.Name.TType`: the trailing segment a type declared in exactly that unit. }
  if Length(Segs) >= 2 then
  begin
    var Leaf: string:= Trim(Segs[High(Segs)]);
    var Prefix: string:= LowerCase(string.Join('.', Segs, 0, High(Segs)));
    var Short: TArray<TLibCand>:= [];
    for var T: TLibCand in Cached(FTypes, Leaf, TYPE_KINDS, True) do
      if InUnit(T, Prefix, True) then
      begin
        C      := T;
        Pending:= '';
        Exit(Count(Finish(C.Name), AReason));
      end
      else if InUnit(T, Prefix) and Seen(T, Visible) then Short:= Short + [T];
    { 2.11: `Graphics.TBitmap.Create` -- the unit by its name without the unit scope. }
    if Length(Short) = 1 then
    begin
      C      := Short[0];
      Pending:= '';
      Exit(Count(Finish(C.Name), AReason));
    end;
  end;
  { D08: `TBytes.Create(1, 2)`, `TArray<Integer>.Create(1)` -- a dynamic array's constructor
    is a compiler intrinsic with no declaration: bind it to the synthetic built-in name. }
  if (AKind = ekCall) and (Pending = '') and SameText(AMember, 'Create') and IsDynArrayType(Head, Visible, 0) then
    Exit(Count(INTRINSIC_DYNARRAY_CREATE, R_INTRINSIC));
  Result:= Count('', R_NO_TYPE);
end;

function TLibraryOracle.BindBare(const AName: string; const AUsesUnits: TArray<string>;
  const AScopeType: string; out AReason: string; const AOwnUses: TArray<string>): string;
var
  C   : TLibCand;
  Hit : TSymbol ;
  Why : string  ;
  Hits: Integer ;
  HitStore: Integer;

  function CountVisible(const ACands: TArray<TLibCand>; const AVisible: TArray<string>; out AQName: string): Integer;
  begin
    Result:= 0;
    AQName:= '';
    for var R: TLibCand in ACands do
      if Reaches(R.UnitStem, AVisible) then
      begin
        Inc(Result);
        AQName:= R.QName;
      end;
  end;

  { The file's own uses decide first (AOwnUses); the program-wide set only when they name no
    such routine. }
  function Decide(const ACands: TArray<TLibCand>; const AVisible: TArray<string>; out AQName: string): Integer;
  begin
    Result:= 0;
    AQName:= '';
    if AOwnUses <> nil then Result:= CountVisible(ACands, AOwnUses + ['system', 'sysinit'], AQName);
    if Result = 0 then Result:= CountVisible(ACands, AVisible, AQName);
  end;

begin
  Result      := '';
  AReason     := '';
  FLastLocalId:= 0;
  NoteHelper(Default(TLibCand));
  if Length(FStores) = 0 then Exit(Count('', R_NO_STORE));
  var Visible: TArray<string>:= AUsesUnits + ['system', 'sysinit'];
  if (AScopeType <> '') and PickType(AScopeType, Visible, C, Why) and DeclaringMember(C, AName, Hit, HitStore) then
  begin
    if Hit.Kind not in OK_CALL then Exit(Count('', R_NO_MEMBER));
    NoteLocal(HitStore, Hit);
    Exit(Count(Hit.QualifiedName, ''));
  end;
  { A free routine: its unit must be one the file uses (System always is);
    exactly one such qualified name, or nothing. 1.67 STORE-CASE: the routines spelled as the
    site spells the name decide first -- the answer the exact-case lookup gave -- and every
    spelling only when they give none (`power(...)` -> System.Math.Power). }
  var All  : TArray<TLibCand>:= Cached(FRoutines, AName, ROUTINE_KINDS, False);
  { 1.69 150-RB2-c: the unit used last at the site wins, whatever the spelling (SiteUses). }
  if LastUsedOfSite(All, C) = 1 then Exit(Count(C.QName, ''));
  var Exact: TArray<TLibCand>:= SpelledAs(All, AName);
  Hits:= 0;
  if Length(Exact) > 0 then Hits:= Decide(Exact, Visible, Result);
  if (Hits <> 1) and (Length(Exact) < Length(All)) then Hits:= Decide(All, Visible, Result);
  if Hits > 1 then
  begin
    Result := '';
    AReason:= R_AMBIGUOUS;
  end
  else if Hits = 0 then AReason:= R_NO_MEMBER;
  Result:= Count(Result, AReason);
end;

function TLibraryOracle.BareUnitLevel(const AName: string; const AUsesUnits, AOwnUses: TArray<string>;
  out ACand: TLibCand): Integer;
var
  Visible: TArray<string>;

  function CountVisible(const ANamed: TArray<TLibCand>; const AVisible: TArray<string>; out AHit: TLibCand): Integer;
  begin
    Result:= 0;
    AHit  := Default(TLibCand);
    for var C: TLibCand in ANamed do
      if Reaches(C.UnitStem, AVisible) then
      begin
        Inc(Result);
        AHit:= C;
      end;
  end;

  { 2.11: the types that hide a value or routine of the name. Where the file's own uses reach one of ANamed, a type only
    another file uses hides nothing (ExceptionClass of System beside the class reference of a test unit). }
  function Hidden(const ATypes, ANamed: TArray<TLibCand>): Boolean;
  begin
    var Own: TArray<string>:= AOwnUses + ['system', 'sysinit'];
    Result:= Length(VisibleOf(ATypes, if (AOwnUses <> nil) and (Length(VisibleOf(ANamed, Own)) > 0) then Own else Visible)) > 0;
  end;

  function Decide(const ATypes, ANamed: TArray<TLibCand>; out AHit: TLibCand): Integer;
  begin
    Result:= 0;
    AHit  := Default(TLibCand);
    { A visible TYPE of the name: the name stands for the type, which is not bound here. }
    if Hidden(ATypes, ANamed) then Exit;
    if AOwnUses <> nil then Result:= CountVisible(ANamed, AOwnUses + ['system', 'sysinit'], AHit);
    if Result = 0 then Result:= CountVisible(ANamed, Visible, AHit);
  end;

begin
  ACand  := Default(TLibCand);
  Visible:= AUsesUnits + ['system', 'sysinit'];
  var Types: TArray<TLibCand>:= Cached(FTypes, AName, TYPE_KINDS, True);
  var Named: TArray<TLibCand>:= Cached(FRoutines, AName, ROUTINE_KINDS, False) + Cached(FValues, AName, VALUE_KINDS, False);
  { 1.67 STORE-CASE: the declarations spelled as the site spells the name decide first -- the
    answer the exact-case lookup gave -- and every spelling only when they give none. Since 1.69
    (150-RB2-c) this tier only decides when SiteUses is unknown or names none of the units. }
  { 1.69 150-RB2-c: with the site's uses known, the unit used last wins over every spelling -- unless
    a visible library TYPE of the name makes it a type reference. }
  if not Hidden(Types, Named) and (LastUsedOfSite(Named, ACand) = 1) then Exit(1);
  var ExactTypes: TArray<TLibCand>:= SpelledAs(Types, AName);
  var ExactNamed: TArray<TLibCand>:= SpelledAs(Named, AName);
  var ExactCount: Integer:= Length(ExactTypes) + Length(ExactNamed);
  Result:= 0;
  if ExactCount > 0 then Result:= Decide(ExactTypes, ExactNamed, ACand);
  if (Result <> 1) and (ExactCount < Length(Types) + Length(Named)) then Result:= Decide(Types, Named, ACand);
  if Result <> 1 then ACand:= Default(TLibCand);
end;

function TLibraryOracle.BindBareRead(const AName: string; const AUsesUnits: TArray<string>;
  const AScopeType: string; out AKind: TSymbolKind; out ASignatures: TArray<string>;
  const AOwnUses: TArray<string>; AMembersOnly: Boolean): string;
var
  C  : TLibCand;
  Hit: TSymbol ;
  Why: string  ;
begin
  Result      := '';
  AKind       := Default(TSymbolKind);
  ASignatures := [];
  FLastLocalId:= 0;
  NoteHelper(Default(TLibCand));
  if Length(FStores) = 0 then Exit;
  { The enclosing class's library ancestor first, as BindBare does: an inherited member is
    nearer than any unit-level name. 1.69 COND-ORACLE-REST: a member of a project COPY is noted
    (LastLocalId), as BindBare notes it. }
  var HitStore: Integer;
  if (AScopeType <> '') and PickType(AScopeType, AUsesUnits + ['system', 'sysinit'], C, Why)
     and DeclaringMember(C, AName, Hit, HitStore) then
  begin
    NoteLocal(HitStore, Hit);
    AKind      := Hit.Kind;
    ASignatures:= [Hit.Signature];
    Exit(Hit.QualifiedName);
  end;
  if AMembersOnly or (BareUnitLevel(AName, AUsesUnits, AOwnUses, C) <> 1) then Exit;
  AKind:= C.Kind;
  { The interface rows are the declarations (default values, overloads); a body may repeat a
    signature without them or omit it. Without any (a unit read short) every row counts. }
  var Bodies: TArray<string>:= [];
  for var Id: Int64 in C.Ids do
  begin
    var S: TSymbol:= FStores[C.Store].GetSymbolById(Id);
    if SameText(S.Section, 'interface') then ASignatures:= ASignatures + [S.Signature]
    else Bodies:= Bodies + [S.Signature];
  end;
  if Length(ASignatures) = 0 then ASignatures:= Bodies;
  Result:= C.QName;end;

function TLibraryOracle.BindTypeName(const AName: string; ASiteGeneric: Integer;
  const AUsesUnits, ADeclUses: TArray<string>; const AUnit: string): string;
var
  C: TLibCand;
begin
  Result:= if PickTypeName(AName, ASiteGeneric, AUsesUnits, ADeclUses, AUnit, C) then C.QName else '';
end;

function TLibraryOracle.FindTypeRow(const AName: string; ASiteGeneric: Integer; const AUsesUnits, ADeclUses: TArray<string>;
  out ARow: TLibraryTypeRow): Boolean;
var
  C: TLibCand;
begin
  ARow:= Default(TLibraryTypeRow);
  var Dot: Integer:= AName.LastIndexOf('.');
  Result:= PickTypeName(Copy(AName, Dot + 2, MaxInt), ASiteGeneric, AUsesUnits, ADeclUses, if Dot > 0 then Copy(AName, 1, Dot) else '', C);
  if not Result then Exit;
  ARow.QName    := C.QName;
  ARow.Kind     := C.Kind;
  ARow.Signature:= C.Sig;
  ARow.UnitUses := LibraryUses(C.Store, C.FileId);
  if C.Kind = skRecord then
    for var Id: Int64 in C.Ids do
      for var Kid: TSymbol in Kids(C.Store, Id) do
        if SameText(Kid.Name, 'Implicit') then ARow.Converts:= True;
end;

function TLibraryOracle.AncestorRows(const AQName: string; out ARows: TArray<TLibraryTypeRow>): Boolean;
begin
  Result:= False;
  ARows := [];
  for var C: TLibCand in Cached(FTypes, Copy(AQName, AQName.LastIndexOf('.') + 2, MaxInt), TYPE_KINDS, True) do
    if SameText(C.QName, AQName) and not C.ClassRef then
    begin
      Result:= True;
      for var Id: Int64 in C.Ids do
        for var A: TTypeAncestor in Ancestors(C.Store, Id) do
          if A.Resolved and (A.SymbolId > 0) then
          begin
            var S: TSymbol:= FStores[C.Store].GetSymbolById(A.SymbolId);
            var Row: TLibraryTypeRow:= Default(TLibraryTypeRow);
            Row.QName:= S.QualifiedName;
            Row.Kind := S.Kind;
            ARows:= ARows + [Row];
          end
          else if not IsRootAncestorName(A.Name) then Result:= False;
      Exit;
    end;
end;

function TLibraryOracle.TypeDeclares(const AQName, AMember: string): Boolean;
begin
  Result:= False;
  for var C: TLibCand in Cached(FTypes, Copy(AQName, AQName.LastIndexOf('.') + 2, MaxInt), TYPE_KINDS, True) do
    if SameText(C.QName, AQName) and not C.ClassRef then
      for var Id: Int64 in C.Ids do
        for var Kid: TSymbol in Kids(C.Store, Id) do
          if SameText(Kid.Name, AMember) then Exit(True);
end;

function TLibraryOracle.PickTypeName(const AName: string; ASiteGeneric: Integer;
  const AUsesUnits, ADeclUses: TArray<string>; const AUnit: string; out C: TLibCand): Boolean;
var
  Why    : string  ;
  Visible: TArray<string>;

  function Admissible(const AAll: TArray<TLibCand>): TArray<TLibCand>;
  begin
    Result:= [];
    var UnitLc: string:= LowerCase(AUnit);
    for var K: TLibCand in AAll do
    begin
      { by the unit of the target, not SeenIn: an alias whose target the file does not see is bound itself, below, from the wide types }
      if K.ClassRef or not (InUses(K.UnitStem, Visible) and ScopeVisible(K.UnitStem, Visible)) then Continue;
      if (UnitLc <> '') and (K.UnitStem <> UnitLc) and not K.UnitStem.EndsWith('.' + UnitLc) then Continue;
      { 2.12: IEnumerable and IEnumerable<T> stand in one unit and are one candidate here: only the rows of the asked form stay }
      var Kept: TLibCand:= K;
      Kept.Ids:= [];
      for var Id: Int64 in K.Ids do
      begin
        var Decl: TSymbol:= FStores[K.Store].GetSymbolById(Id);
        { 1.67 TYU1B: a type of another unit's implementation section is visible to no other unit. }
        if SameText(Decl.Section, 'implementation') then Continue;
        var IsGeneric: Boolean:= Trim(Decl.GenericParams) <> '';
        if (ASiteGeneric < 0) or (IsGeneric = (ASiteGeneric = 1)) then Kept.Ids:= Kept.Ids + [Id];
      end;
      if Kept.Ids <> nil then Result:= Result + [Kept];
    end;
  end;

begin
  Result:= False;
  C     := Default(TLibCand);
  if Length(FStores) = 0 then Exit;
  Visible:= AUsesUnits + ['system', 'sysinit'];
  var Cands: TArray<TLibCand>:= Admissible(Cached(FTypes, AName, TYPE_KINDS, True));
  { 1.69 B1018-B-31: no class / record / interface of the name -- an enum, set, subrange or alias type. }
  if Length(Cands) = 0 then Cands:= Admissible(Cached(FWideTypes, AName, WIDE_TYPE_KINDS, False));
  Result:= Pick(Cands, Visible, C, Why, ADeclUses, AName);
end;

function TLibraryOracle.RoutineResultText(const AName: string; const AUsesUnits: TArray<string>;
  const AScopeType: string; const AOwnUses: TArray<string>): string;
var
  C  : TLibCand;
  Hit: TSymbol ;
  Why: string  ;
begin
  Result:= '';
  if Length(FStores) = 0 then Exit;
  if (AScopeType <> '') and PickType(AScopeType, AUsesUnits + ['system', 'sysinit'], C, Why)
     and DeclaringMember(C, AName, Hit) then Exit;
  if (BareUnitLevel(AName, AUsesUnits, AOwnUses, C) <> 1) or (C.Kind <> skFunction) then Exit;
  for var Id: Int64 in C.Ids do
  begin
    { A body written without its signature has no type text: the declaration decides. }
    var Text: string:= MemberTypeText(FStores[C.Store].GetSymbolById(Id));
    if Text = '' then Continue;
    if Result = '' then Result:= Text
    else if not SameText(Result, Text) then Exit('');
  end;
end;

function TLibraryOracle.VariableTypeText(const AName: string; const AUsesUnits: TArray<string>;
  const AScopeType: string; const AOwnUses: TArray<string>): string;
var
  C, Declared, Meant: TLibCand;
  Hit: TSymbol;
  Why: string ;
begin
  Result:= '';
  if Length(FStores) = 0 then Exit;
  var Visible: TArray<string>:= AUsesUnits + ['system', 'sysinit'];
  if (AScopeType <> '') and PickType(AScopeType, Visible, C, Why) and DeclaringMember(C, AName, Hit) then Exit;
  if (BareUnitLevel(AName, AUsesUnits, AOwnUses, C) <> 1) or (C.Kind <> skVarDecl) then Exit;
  { the type is written in the unit of the variable: the text answers only where the site means the same type by it }
  var Text: string:= Trim(C.Sig);
  if IsValidIdent(Text) and PickType(Text, LibraryUses(C.Store, C.FileId), Declared, Why) and PickType(Text, Visible, Meant, Why)
     and SameText(Declared.QName, Meant.QName) then Result:= Text;
end;

function SplitTopLevel(const AText: string): TArray<string>;
begin
  Result:= [];
  if Trim(AText) = '' then Exit;
  var Depth: Integer:= 0;
  var From : Integer:= 1;
  for var I: Integer:= 1 to Length(AText) do
    if CharInSet(AText[I], ['<', '(', '[']) then Inc(Depth)
    else if CharInSet(AText[I], ['>', ')', ']']) then Dec(Depth)
    else if (AText[I] = ',') and (Depth = 0) then
    begin
      Result:= Result + [Trim(Copy(AText, From, I - From))];
      From  := I + 1;
    end;
  Result:= Result + [Trim(Copy(AText, From, MaxInt))];
end;

function GenericParamNames(const AParams: string): TArray<string>;
begin
  Result:= [];
  var Text: string:= Trim(AParams);
  if Text.StartsWith('<') and Text.EndsWith('>') then Text:= Copy(Text, 2, Length(Text) - 2);
  for var Group: string in Text.Split([';'], TStringSplitOptions.ExcludeEmpty) do
  begin
    var Colon: Integer:= Group.IndexOf(':');
    var Names: string:= if Colon >= 0 then Group.Substring(0, Colon) else Group;
    for var N: string in Names.Split([',', ' '], TStringSplitOptions.ExcludeEmpty) do
      Result:= Result + [N];
  end;
end;

type
  { 1.69 E-RENAME-RESIDUE: one declared routine parameter -- its type text ('' untyped) and whether it has a
    default value. }
  TSigParam = record
    TypeText  : string ;
    HasDefault: Boolean;
  end;

{ 1.69 E-RENAME-RESIDUE: AText split at depth-0 occurrences of ASep (brackets and parens nest). }
function SplitDepth0(const AText: string; ASep: Char): TArray<string>;
begin
  Result:= [];
  var Depth: Integer:= 0;
  var From : Integer:= 1;
  for var I: Integer:= 1 to Length(AText) do
    if CharInSet(AText[I], ['<', '(', '[']) then Inc(Depth)
    else if CharInSet(AText[I], ['>', ')', ']']) then Dec(Depth)
    else if (AText[I] = ASep) and (Depth = 0) then
    begin
      Result:= Result + [Trim(Copy(AText, From, I - From))];
      From  := I + 1;
    end;
  Result:= Result + [Trim(Copy(AText, From, MaxInt))];
end;

{ 1.69 E-RENAME-RESIDUE: the parameters of a routine signature `(const A, B: T; C: Integer = 0): R`, one row
  per NAME; none for a signature without a parameter list. AOk False when the list does not close. }
function SignatureParams(const ASig: string; out AOk: Boolean): TArray<TSigParam>;
const
  MODIFIERS: array[0..4] of string = ('const ', 'var ', 'out ', 'constref ', '[ref] ');
begin
  Result:= [];
  AOk   := True;
  var S: string:= Trim(ASig);
  if not S.StartsWith('(') then Exit;
  var Depth: Integer:= 0;
  var Close: Integer:= 0;
  for var I: Integer:= 1 to Length(S) do
  begin
    if S[I] = '(' then Inc(Depth)
    else if S[I] = ')' then Dec(Depth);
    if (Depth = 0) and (Close = 0) then Close:= I;
  end;
  if Close = 0 then
  begin
    AOk:= False;
    Exit;
  end;
  var Inner: string:= Trim(Copy(S, 2, Close - 2));
  if Inner = '' then Exit;
  for var Group: string in SplitDepth0(Inner, ';') do
  begin
    var G: string:= Group;
    for var M: string in MODIFIERS do
      if G.StartsWith(M, True) then G:= Trim(Copy(G, Length(M) + 1, MaxInt));
    var Colon: Integer:= Pos(':', G);
    var Names: string:= if Colon > 0 then Copy(G, 1, Colon - 1) else G;
    var P: TSigParam:= Default(TSigParam);
    if Colon > 0 then
    begin
      var T: string:= Trim(Copy(G, Colon + 1, MaxInt));
      var Eq: Integer:= Pos('=', T);
      P.HasDefault:= Eq > 0;
      if Eq > 0 then T:= Trim(Copy(T, 1, Eq - 1));
      P.TypeText:= T;
    end;
    for var N: string in Names.Split([','], TStringSplitOptions.ExcludeEmpty) do
      if Trim(N) <> '' then Result:= Result + [P];
  end;
end;

{ 1.69 E-RENAME-RESIDUE: the built-in family of a type text -- 'n' number, 's' string / char, 'a' accepts
  anything (untyped, Variant, TValue, TVarRec, Pointer, array of const), 'o' any other named type, 'u' unknown
  (''), for an ARGUMENT text also ARG_KIND_NUM / ARG_KIND_STR. }
function TypeFamily(const AText: string): Char;
const
  NUMS: array[0..19] of string = ('integer', 'cardinal', 'int64', 'uint64', 'nativeint', 'nativeuint', 'byte',
    'word', 'shortint', 'smallint', 'longint', 'longword', 'fixedint', 'fixeduint', 'double', 'single',
    'extended', 'currency', 'real', 'comp');
  STRS: array[0..9] of string = ('string', 'ansistring', 'widestring', 'unicodestring', 'rawbytestring',
    'utf8string', 'shortstring', 'char', 'ansichar', 'widechar');
  ANYS: array[0..5] of string = ('variant', 'olevariant', 'tvalue', 'tvarrec', 'pointer', 'array of const');
begin
  var T: string:= LowerCase(Trim(AText));
  var Dot: Integer:= T.LastIndexOf('.');
  if (Dot >= 0) and not T.Contains('<') then T:= Copy(T, Dot + 2, MaxInt);
  Result:= if T = '' then 'u' else if T = ARG_KIND_NUM then 'n' else if T = ARG_KIND_STR then 's' else 'o';
  for var N: string in NUMS do
    if T = N then Result:= 'n';
  for var N: string in STRS do
    if T = N then Result:= 's';
  for var N: string in ANYS do
    if T = N then Result:= 'a';
end;

{ 1.69 E-RENAME-RESIDUE: an argument of family AArg cannot be passed for a parameter typed AParam -- only a
  literal / built-in number or string against another family; a class-typed argument never excludes. }
function ArgExcludes(const AArg, AParam: string): Boolean;
begin
  var A: Char:= TypeFamily(AArg);
  var P: Char:= TypeFamily(AParam);
  Result:= CharInSet(A, ['n', 's']) and CharInSet(P, ['n', 's', 'o']) and (A <> P);
end;

{ 1.69 E-RENAME-RESIDUE: AText with every whole identifier that is one of ANames replaced by the matching
  AValues entry. AHit: something was replaced; AUnbound: a name whose value is '' occurs. }
function SubstituteParams(const AText: string; const ANames, AValues: TArray<string>; out AHit, AUnbound: Boolean): string;
var
  Sb: TStringBuilder;
begin
  AHit    := False;
  AUnbound:= False;
  Sb:= TStringBuilder.Create;
  try
  var I: Integer:= 1;
  while I <= Length(AText) do
  begin
    if not (CharInSet(AText[I], ['A'..'Z', 'a'..'z', '_']) or IsNameCharOutsideAscii(AText[I])) then
    begin
      Sb.Append(AText[I]);
      Inc(I);
      Continue;
    end;
    var J: Integer:= I;
    while (J <= Length(AText)) and (CharInSet(AText[J], ['A'..'Z', 'a'..'z', '0'..'9', '_']) or IsNameCharOutsideAscii(AText[J])) do Inc(J);
    var Tok: string:= Copy(AText, I, J - I);
    var Rep: string:= Tok;
    var Qualified: Boolean:= (I > 1) and (AText[I - 1] = '.');
    if not Qualified then
      for var K: Integer:= 0 to High(ANames) do
        if SameText(Tok, ANames[K]) then
        begin
          if (K <= High(AValues)) and (AValues[K] <> '') then
          begin
            Rep := AValues[K];
            AHit:= True;
          end
          else AUnbound:= True;
          Break;
        end;
    Sb.Append(Rep);
    I:= J;
  end;
  Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

{ 1.69 E-RENAME-RESIDUE: MemberTypeText for a generic result -- the text up to the first depth-0 space or ';'
  (`TEnumerator<TPair<K, V>>` whole; MemberTypeText cuts it at the space after the comma). }
function GenericResultText(const AMember: TSymbol): string;
begin
  Result:= '';
  var S: string:= Trim(AMember.Signature);
  if (AMember.Kind <> skField) and (S <> '') and CharInSet(S[1], ['(', '[']) then
  begin
    var Depth: Integer:= 0;
    var Close: Integer:= 0;
    for var K: Integer:= 1 to Length(S) do
    begin
      if CharInSet(S[K], ['(', '[']) then Inc(Depth)
      else if CharInSet(S[K], [')', ']']) then Dec(Depth);
      if (Depth = 0) and (Close = 0) then Close:= K;
    end;
    if Close = 0 then Exit;
    S:= TrimLeft(Copy(S, Close + 1, MaxInt));
  end;
  if AMember.Kind <> skField then
    if (S <> '') and (S[1] = ':') then S:= Trim(Copy(S, 2, MaxInt))
    else if AMember.Kind <> skProperty then Exit;
  var Depth: Integer:= 0;
  for var K: Integer:= 1 to Length(S) do
  begin
    if S[K] = '<' then Inc(Depth)
    else if S[K] = '>' then Dec(Depth)
    else if (Depth = 0) and CharInSet(S[K], [' ', ';']) then Exit(Copy(S, 1, K - 1));
  end;
  Result:= S;
end;

/// <summary>2.2 X8: SelectGenericResult that may also answer a result substituting NOTHING -- the concrete type
/// every fitting overload declares (`RegisterType&lt;T&gt;: TRegistration`).</summary>
/// <param name="ACands">As SelectGenericResult.</param>
/// <param name="AOwnerParams">As SelectGenericResult.</param>
/// <param name="AOwnerArgs">As SelectGenericResult.</param>
/// <param name="AExplicit">As SelectGenericResult.</param>
/// <param name="AIsCall">As SelectGenericResult.</param>
/// <param name="AArgTypes">As SelectGenericResult.</param>
/// <param name="APlainOk">True: a concrete answer is returned too (ASubstituted False); False: exactly
/// SelectGenericResult.</param>
/// <param name="AIndexed">As SelectGenericResult.</param>
/// <param name="ASubstituted">True when a generic parameter was replaced in the answer.</param>
/// <returns>As SelectGenericResult; with APlainOk also the concrete text all fitting overloads agree on.</returns>
/// <remarks>Every decline of SelectGenericResult still declines (arity, disagreeing overloads, an unbound method
/// parameter). Pure.</remarks>
function SelectGenericResultEx(const ACands: TArray<TSymbol>; const AOwnerParams, AOwnerArgs,
  AExplicit: TArray<string>; AIsCall: Boolean; const AArgTypes: TArray<string>; APlainOk: Boolean;
  out AIndexed, ASubstituted: Boolean): string; forward;

function SelectGenericResult(const ACands: TArray<TSymbol>; const AOwnerParams, AOwnerArgs, AExplicit: TArray<string>;
  AIsCall: Boolean; const AArgTypes: TArray<string>; out AIndexed: Boolean): string;
var
  Substituted: Boolean;
begin
  Result:= SelectGenericResultEx(ACands, AOwnerParams, AOwnerArgs, AExplicit, AIsCall, AArgTypes, False, AIndexed,
    Substituted);
end;

function SelectGenericResultEx(const ACands: TArray<TSymbol>; const AOwnerParams, AOwnerArgs,  // dl:ok too-many-parameters@7118 -- REVIEWED 2026-12-21 v220 X8: SelectGenericResult's seven inputs + the plain-answer switch and its out flag; a record would only wrap one private call
  AExplicit: TArray<string>; AIsCall: Boolean; const AArgTypes: TArray<string>; APlainOk: Boolean;
  out AIndexed, ASubstituted: Boolean): string;

  { The call's arguments against one candidate's parameters: a parameter typed by a method parameter binds it
    from a NAMED argument type (a literal's exact type is not known here; a second, different binding excludes);
    any other parameter excludes the candidate when ArgExcludes. False = the candidate does not fit. }
  function BindArgs(const AParams: TArray<TSigParam>; const AMParams: TArray<string>; var AMValues: TArray<string>): Boolean;
  begin
    Result:= True;
    for var I: Integer:= 0 to Length(AArgTypes) - 1 do
    begin
      if not AIsCall or (I > High(AParams)) then Break;
      var PT: string:= Trim(AParams[I].TypeText);
      var MIx: Integer:= -1;
      for var K: Integer:= 0 to High(AMParams) do
        if SameText(PT, AMParams[K]) and (K <= High(AMValues)) then MIx:= K;
      var H, U: Boolean;
      if MIx < 0 then Result:= Result and not ArgExcludes(AArgTypes[I], SubstituteParams(PT, AOwnerParams, AOwnerArgs, H, U))
      else if TypeFamily(AArgTypes[I]) = 'o' then
        if AMValues[MIx] = '' then AMValues[MIx]:= AArgTypes[I]
        else Result:= Result and SameText(AMValues[MIx], AArgTypes[I]);
    end;
  end;

begin
  Result      := '';
  AIndexed    := False;
  ASubstituted:= False;
  if Length(AOwnerParams) <> Length(AOwnerArgs) then Exit;
  var N     : Integer:= if AIsCall then Length(AArgTypes) else 0;
  var Answer: string := '';
  var Seen  : Boolean:= False;
  var AnyHit: Boolean:= False;
  var AnsIdx: Boolean:= False;
  for var S: TSymbol in ACands do
  begin
    var IsRoutine: Boolean:= S.Kind in [skMethod, skFunction];
    var MParams: TArray<string>:= if IsRoutine then GenericParamNames(S.GenericParams) else nil;
    if ((AExplicit <> nil) and (Length(MParams) <> Length(AExplicit))) or (AIsCall and not IsRoutine) then Continue;
    var Params: TArray<TSigParam>:= nil;
    if IsRoutine then
    begin
      var Ok: Boolean;
      Params:= SignatureParams(S.Signature, Ok);
      if not Ok then Exit;
      var Min: Integer:= 0;
      for var P: TSigParam in Params do
        if not P.HasDefault then Inc(Min);
      if (N < Min) or (N > Length(Params)) then Continue;
    end;
    var MValues: TArray<string>;
    SetLength(MValues, Length(MParams));
    if AExplicit <> nil then MValues:= Copy(AExplicit);
    if not BindArgs(Params, MParams, MValues) then Continue;
    var R: string:= GenericResultText(S);
    if R = '' then Exit; { a procedure, or an unreadable type, fits: undecidable }
    var Hit, Unbound: Boolean;
    R:= SubstituteParams(R, MParams + AOwnerParams, MValues + AOwnerArgs, Hit, Unbound);
    if Unbound then Exit;
    if Seen and not SameText(Answer, R) then Exit;
    Answer:= R;
    Seen  := True;
    AnyHit:= AnyHit or Hit;
    AnsIdx:= (S.Kind = skProperty) and HasDirectiveWord(S.Directives, PROPERTY_INDEXED_DIRECTIVE);
  end;
  if Seen and (AnyHit or APlainOk) then
  begin
    Result      := Answer;
    AIndexed    := AnsIdx;
    ASubstituted:= AnyHit;
  end;
end;

{ 1.69 E-RENAME-RESIDUE: the declared result text of the one candidate SelectGenericResult would take -- here
  every candidate's template; True when every library type NAME the templates write (not a generic parameter,
  not a built-in) is the same declaration from the site's uses as from the declaring unit's, so the substituted
  text read at the site means what the library meant. TArray is the compiler's. }
function TLibraryOracle.NamesSameType(const AText: string; const ADeclUses, ASiteUses: TArray<string>): Boolean;
begin
  Result:= False;
  if (Length(FStores) = 0) or not IsValidIdent(AText, True) then Exit;
  if CharInSet(TypeFamily(AText), ['n', 's']) or MatchText(AText, ['Boolean', 'ByteBool', 'WordBool', 'LongBool']) then Exit(True);
  var Declared: string:= BindTypeName(AText, 0, ADeclUses, nil);
  Result:= (Declared <> '') and SameText(Declared, BindTypeName(AText, 0, ASiteUses, nil));
end;

function TLibraryOracle.MemberResultText(const ATypeText, AMember: string; const ATypeUses, ASiteUses: TArray<string>;
  AElement: Boolean): string;
var
  C       : TLibCand;
  Hit     : TSymbol ;
  HitStore: Integer ;
  Why     : string  ;
  Left    : Integer ;
begin
  Result:= '';
  if (Length(FStores) = 0) or not PickTypeOrHelper(ATypeText, ATypeUses + [IMPLICIT_ROOT_UNIT, 'sysinit'],
     ASiteUses + [IMPLICIT_ROOT_UNIT, 'sysinit'], C, Why) or not DeclaringMember(C, AMember, Hit, HitStore)
     or (Hit.Kind not in STEP_KINDS) then Exit;
  var Text: string:= MemberTypeText(Hit);
  for var Twin: TSymbol in Kids(HitStore, Hit.ParentId) do
    if SameText(Twin.Name, AMember) and not SameText(MemberTypeText(Twin), Text) then Exit;
  if NamesOwnerGeneric(HitStore, Hit, Text) then Exit;
  var TextUses: TArray<string>:= LibraryUses(HitStore, Hit.FileId);
  if AElement then
  begin
    Left:= 1;
    if not StepArrayDims(Text, Left) then
    begin
      var Aliases: TArray<TLibCand>:= InQualifier(Text, VisibleOf(Cached(FAliases, NormalizeTypeLeaf(Text), [skTypeAlias], False), TextUses));
      if Length(Aliases) <> 1 then Exit;
      Text    := Aliases[0].Sig;
      TextUses:= LibraryUses(Aliases[0].Store, Aliases[0].FileId);
      if not StepArrayDims(Text, Left) then Exit;
    end;
  end;
  if NamesSameType(Text, TextUses, ASiteUses) then Result:= Text;
end;

function TLibraryOracle.PropertyTypeAsWritten(const ATypeText, AProperty: string; const ATypeUses: TArray<string>): string;
var
  C  : TLibCand;
  Hit: TSymbol ;
  Why: string  ;
begin
  Result:= '';
  if (Length(FStores) = 0) or not PickType(ATypeText, ATypeUses + [IMPLICIT_ROOT_UNIT, 'sysinit'], C, Why)
     or not DeclaringMember(C, AProperty, Hit) or (Hit.Kind <> skProperty) then Exit;
  var Text: string:= MemberTypeText(Hit);
  if IsValidIdent(Text, True) and not SameText(Text, 'array') then Result:= Text;
end;

function TLibraryOracle.TemplateNamesVisible(const ACands: TArray<TSymbol>; const AParams, ASiteUses,
  ADeclUses: TArray<string>): Boolean;
var
  A, B : TLibCand;
  Why  : string  ;
begin
  Result:= True;
  for var S: TSymbol in ACands do
  begin
    var T: string:= GenericResultText(S);
    var Names: TArray<string>:= AParams + GenericParamNames(S.GenericParams);
    var I: Integer:= 1;
    while I <= Length(T) do
    begin
      if not (CharInSet(T[I], ['A'..'Z', 'a'..'z', '_']) or IsNameCharOutsideAscii(T[I])) then
      begin
        Inc(I);
        Continue;
      end;
      var J: Integer:= I;
      while (J <= Length(T)) and (CharInSet(T[J], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) or IsNameCharOutsideAscii(T[J])) do Inc(J);
      var Tok: string:= Copy(T, I, J - I);
      var Text: string:= Tok;
      if (J <= Length(T)) and (T[J] = '<') then
      begin
        var Depth: Integer:= 0;
        var K: Integer:= J;
        while K <= Length(T) do
        begin
          if T[K] = '<' then Inc(Depth)
          else if T[K] = '>' then
          begin
            Dec(Depth);
            if Depth = 0 then Break;
          end;
          Inc(K);
        end;
        Text:= Copy(T, I, K - I + 1);
      end;
      I:= J;
      var IsParam: Boolean:= False;
      for var P: string in Names do
        IsParam:= IsParam or SameText(Tok, P);
      if IsParam or (TypeFamily(Tok) <> 'o') or SameText(Tok, 'TArray') or SameText(Tok, 'array')
         or SameText(Tok, 'of') then Continue;
      var Decl: TArray<string>:= FDeclUses;
      FDeclUses:= nil;
      try
        if not PickType(Text, ASiteUses, A, Why) or not PickType(Text, ADeclUses, B, Why)
           or not SameText(A.QName, B.QName) then Exit(False);
      finally
        FDeclUses:= Decl;
      end;
    end;
  end;
end;

function TLibraryOracle.NestedTypeId(AStore: Integer; AOwner: Int64; const AName: string): Int64;
begin
  Result:= 0;
  for var S: TSymbol in Kids(AStore, AOwner) do
    if (S.Kind in [skClass, skRecord, skInterface]) and SameText(S.Name, AName) then
    begin
      if (Result <> 0) or (S.GenericParams <> '') then Exit(0);
      Result:= S.Id;
    end;
end;

function TLibraryOracle.NestedResultText(AStore: Integer; ALevel: Int64; const ACands: TArray<TSymbol>;
  const AArgs: TArray<string>): string;
begin
  Result:= '';
  if (Length(AArgs) = 0) or (Length(ACands) = 0) or (AStore < 0) or (AStore > High(FStores)) then Exit;
  var Name: string:= Trim(MemberTypeText(ACands[0]));
  for var S: TSymbol in ACands do
    if not SameText(Trim(MemberTypeText(S)), Name) then Exit;
  if IsIdent(Name) and (NestedTypeId(AStore, ALevel, Name) > 0) then
    Result:= FStores[AStore].GetSymbolById(ALevel).Name + '<' + string.Join(', ', AArgs) + '>.' + Name;
end;

function TLibraryOracle.GenericMemberText(const ATypeText, AMember: string; const AUsesUnits: TArray<string>;
  AIsCall: Boolean; const AArgTypes, AExplicit: TArray<string>; out AIndexed: Boolean): string;
begin
  var K: string:= ATypeText + #1 + AMember + #1 + string.Join(',', AUsesUnits) + #1 + BoolToStr(AIsCall, False) + #1 +
    string.Join(#2, AArgTypes) + #1 + string.Join(#2, AExplicit) + #1 + string.Join(',', FOwnUses);
  var Hit: string;
  if FGenMemo.TryGetValue(K, Hit) then
  begin
    AIndexed:= Hit[1] = 'I';
    Exit(Copy(Hit, 2, MaxInt));
  end;
  var Substituted: Boolean;
  Result:= GenericMemberTextCore(ATypeText, AMember, AUsesUnits, AIsCall, AArgTypes, AExplicit, False, AIndexed,
    Substituted);
  FGenMemo.Add(K, (if AIndexed then 'I' else '-') + Result);
end;

function TLibraryOracle.GenericMemberResultText(const ATypeText, AMember: string; const AUsesUnits: TArray<string>;
  const AExplicit: TArray<string>; out ASubstituted: Boolean): string;
const
  PLAIN_KEY = #3; // GenericMemberText's keys never hold it
begin
  var K: string:= PLAIN_KEY + ATypeText + #1 + AMember + #1 + string.Join(',', AUsesUnits) + #1 +
    string.Join(#2, AExplicit) + #1 + string.Join(',', FOwnUses);
  var Hit: string;
  if FGenMemo.TryGetValue(K, Hit) then
  begin
    ASubstituted:= Hit[1] = 'S';
    Exit(Copy(Hit, 2, MaxInt));
  end;
  var Indexed: Boolean;
  Result:= GenericMemberTextCore(ATypeText, AMember, AUsesUnits, False, nil, AExplicit, True, Indexed, ASubstituted);
  FGenMemo.Add(K, (if ASubstituted then 'S' else '-') + Result);
end;

function TLibraryOracle.GenericMemberTextCore(const ATypeText, AMember: string; const AUsesUnits: TArray<string>;  // dl:ok too-many-exit-points@be33, too-many-parameters@b297, cyclomatic-complexity@352b -- REVIEWED 2026-12-15 PERF-INDEX (renamed from GenericMemberText, body unchanged); 2026-12-13 E-RENAME-RESIDUE: one decline per unprovable step (no instance, no type, arity, member kind, ancestor edge); a found flag would only hide them; REVIEWED 2026-12-21 v220 X8: + APlainOk / ASubstituted (the walk behind GenericMemberText and GenericMemberResultText: their inputs plus the plain switch and its out flag) and the uses-order tie, no new exit; INT23C: re-hashed (11 exits, unchanged since v220 X8); INT23D: + cyclomatic-complexity 37 (max 30) after the 2.3 merges -- each added arm is one more decline for an unprovable step of the same walk, kept inline by the E-RENAME-RESIDUE ruling above
  AIsCall: Boolean; const AArgTypes, AExplicit: TArray<string>; APlainOk: Boolean;
  out AIndexed, ASubstituted: Boolean): string;
const
  MAX_ANCESTOR_HOPS = 8; // a class-parent chain longer than this declines
var
  C  : TLibCand;
  Why: string  ;
begin
  Result      := '';
  AIndexed    := False;
  ASubstituted:= False;
  var Text: string:= Trim(ATypeText);
  { 2.3 XRES23D4: `Outer<Args>.Nested` -- a type nested in a generic library type; its parameters are Outer's }
  var Nested: string:= '';
  var Close : Integer:= Text.LastIndexOf('>');
  if (Close > 0) and (Close < Length(Text) - 1) and (Text.Chars[Close + 1] = '.') then
  begin
    Nested:= Trim(Text.Substring(Close + 2));
    Text  := Text.Substring(0, Close + 1);
    if not IsIdent(Nested) then Exit;
  end;
  var Lt  : Integer:= Pos('<', Text);
  var Head: string:= if Lt > 0 then Trim(Copy(Text, 1, Lt - 1)) else Text;
  if (Length(FStores) = 0) or not IsIdent(Head) or ((Lt > 0) and not Text.EndsWith('>')) then Exit;
  var Args: TArray<string>:= if Lt > 0 then SplitTopLevel(Copy(Text, Lt + 1, Length(Text) - Lt - 1)) else nil;
  var SiteUses: TArray<string>:= AUsesUnits + [IMPLICIT_ROOT_UNIT, 'sysinit'];
  var Decl: TArray<string>:= FDeclUses; { PickType consumes DeclUses: it belongs to the receiver's pick }
  { 2.2 X8: a tie of two visible declarations is decided where the text was written -- the unit used last }
  FDeclUses:= AUsesUnits;
  try
    if not PickType(Text, SiteUses, C, Why) then Exit;
  finally
    FDeclUses:= Decl;
  end;
  var Store: Integer:= C.Store;
  if (Store < 0) or (Store > High(FStores)) or (Length(C.Ids) = 0) then Exit;
  var Id   : Int64  := C.Ids[0];
  var Outer: Int64  := Id;
  if Nested <> '' then
  begin
    Id:= NestedTypeId(Store, Outer, Nested);
    if Id <= 0 then Exit;
  end;
  for var Hop: Integer:= 0 to MAX_ANCESTOR_HOPS do
  begin
    { the generic level whose parameters the members write: the outer type for a nested one at the first hop }
    var Level: Int64:= if (Hop = 0) and (Nested <> '') then Outer else Id;
    var Params: TArray<string>:= GenericParamNames(FStores[Store].GetSymbolById(Level).GenericParams);
    if Length(Params) <> Length(Args) then Exit;
    { the members of the name this type declares itself (overloads), or its default indexed property }
    var Cands: TArray<TSymbol>:= [];
    for var S: TSymbol in Kids(Store, Id) do
      if (if AMember = '' then (S.Kind = skProperty)
            and HasDirectiveWord(S.Directives, PROPERTY_INDEXED_DIRECTIVE)
            and HasDirectiveWord(S.Directives, PROPERTY_DEFAULT_DIRECTIVE)
          else SameText(S.Name, AMember) and (S.Kind <> skParam)) then
      begin
        if S.Kind not in [skProperty, skField, skFunction, skMethod] then Exit;
        Cands:= Cands + [S];
      end;
    if Length(Cands) > 0 then
    begin
      { 2.3 XRES23D4: a result naming a type nested in this generic level (`GetEnumerator: TPairEnumerator`)
        keeps the level's arguments: `TDictionary<string, TFoo>.TPairEnumerator` }
      Result:= NestedResultText(Store, Level, Cands, Args);
      if Result <> '' then
      begin
        ASubstituted:= True;
        Exit;
      end;
      Result:= SelectGenericResultEx(Cands, Params, Args, AExplicit, AIsCall, AArgTypes, APlainOk, AIndexed,
        ASubstituted);
      if (Result <> '') and not TemplateNamesVisible(Cands, Params, SiteUses,
           LibraryUses(Store, Cands[0].FileId) + [IMPLICIT_ROOT_UNIT, 'sysinit']) then Result:= '';
      Exit;
    end;
    { none here: climb to the class parent, each edge argument one of this type's parameters }
    var Ancs: TArray<TTypeAncestor>:= Ancestors(Store, Id);
    if (Length(Ancs) = 0) or not Ancs[0].Resolved or (Ancs[0].SymbolId <= 0) then Exit;
    var Up: TArray<string>:= [];
    for var A: string in SplitTopLevel(Ancs[0].TypeArgs) do
    begin
      var Ix: Integer:= -1;
      for var I: Integer:= 0 to High(Params) do
        if SameText(A, Params[I]) then Ix:= I;
      if Ix < 0 then Exit;
      Up:= Up + [Args[Ix]];
    end;
    Id  := Ancs[0].SymbolId;
    Args:= Up;
  end;
end;

end.
