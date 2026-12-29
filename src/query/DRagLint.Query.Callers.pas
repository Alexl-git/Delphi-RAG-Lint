unit DRagLint.Query.Callers;

{ Shared caller queries -- the ONE place resolved callers and name-matched
  callers are computed.

  WHY THIS UNIT EXISTS. The resolved-caller rules (call_edges plus the
  callback-reach rules below) lived inline inside DRagLint.CLI.DoQuery, so the
  only way to ask the question was to SPAWN drag-lint.exe. The IDE hover did
  exactly that -- twice per hover, each spawn re-opening indexes the already
  running LSP server had open and warm. Serving the hover over the LSP needed
  the same computation callable in-process, and duplicating it would have left
  two copies of the callback rules to drift apart. So it moved here, and the CLI
  now renders from these functions rather than owning them.

  The CLI's rendered output -- text and --json alike -- is unchanged by the
  move, which is what DLTester DLT.T4fs5.QueryCallersSharedGuard pins. }

interface

uses
  System.SysUtils           ,
  System.Generics.Collections,
  DRagLint.Core.Model       ,
  DRagLint.Core.Interfaces  ;


type
  /// <summary>One caller row, in the shape both the CLI renderer and the LSP
  /// hoverBundle reply need.</summary>
  /// <remarks>
  /// FilePath is file-NAME-only for resolved and callback rows (the
  /// idempotency design the JSON contract already carries) and the FULL path
  /// for name-matched rows, because the hover popup navigates to them. Line is
  /// meaningful only when HasLine is True: a resolved or callback row whose
  /// caller symbol id is unknown deliberately carries no caller line, and the
  /// JSON renderer must omit the pair rather than emit 0.
  /// TWO LINES, TWO FIELDS: CallSiteLine is the site on every row; Line is the
  /// caller ROUTINE's declaration line on resolved and callback rows (the
  /// CLI's `caller_line`) and the reference's own line on name-matched rows.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Charts.MemberAccess.GroupRoutines (DRagLint.Charts.MemberAccess.pas) ?, DRagLint.Charts.MemberAccess.HitsOf (DRagLint.Charts.MemberAccess.pas) ?, DRagLint.Query.Callers.NameCallersForName (DRagLint.Query.Callers.pas), DRagLint.Query.Callers.ResolvedCallersForName (DRagLint.Query.Callers.pas), DRagLint.Query.Callers.RowOfCaller (DRagLint.Query.Callers.pas) (+18 more)</para>
  /// <para>Used in units: DRagLint.Charts.MemberAccess, DRagLint.CLI.QueryVerbs, DRagLint.LSP.Server, DRagLint.Query.Callers, DRagLint.Query.CopyShadow, DRagLint.Query.FileCallers</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TQueryCallerRow = record
    CallerQName: string ;
    FilePath   : string ;
    Line       : Integer;
    HasLine    : Boolean;
    /// <summary>'certain' | 'ambiguous' (from call_edges) | 'callback' (a
    /// by-name reach; see ResolvedCallersForName's remarks).</summary>
    Confidence : string ;
    TargetQName: string ;
    /// <summary>True on the first row of each TARGET's caller run.</summary>
    /// <remarks>Grouping cannot be recovered from TargetQName alone: OVERLOADS
    /// are distinct target symbols that share one qualified name, and the CLI's
    /// text form prints a header per TARGET -- so `TFoo.Create:` appears twice
    /// for two overloads that both have callers. Deriving the header from "the
    /// name changed" would silently merge them into one group. Always False on
    /// callback rows, which the text form prints with no header at all.</remarks>
    FirstOfTarget: Boolean;
    /// <summary>The call site's own source line, already trimmed. Filled by
    /// NameCallersForName only; always empty for resolved rows.</summary>
    /// <remarks>A resolved row's text is NOT filled here on purpose: this
    /// function answers from the index alone, and the text a reader wants is
    /// the one in the editor's UNSAVED buffer. Only the LSP has that, so it
    /// renders the line itself from FullPath + CallSiteLine.</remarks>
    CodeText   : string ;
    /// <summary>FilePath, fully qualified. Filled for resolved and callback
    /// rows, where FilePath is filename-only by contract.</summary>
    /// <remarks>Equal to FilePath for name-matched rows, which already carry
    /// the full path.</remarks>
    FullPath   : string ;
    /// <summary>The line of the CALL ITSELF, as opposed to Line, which for a
    /// resolved or callback row is the caller ROUTINE's start line.</summary>
    /// <remarks>Both are wanted and neither substitutes for the other.
    /// CallSiteLine is what a reader means by "called from": the exact
    /// statement, and it is what the CLI prints as `line` on EVERY row
    /// (2026-09-23, C1). Until then the CLI printed Line there for the
    /// call_edges rows and the site for callback rows -- one key, two meanings
    /// chosen by the arm that produced the row. Line survives as the CLI's
    /// `caller_line`. 0 when unknown.</remarks>
    CallSiteLine: Integer;
    /// <summary>1-based column of the site on CallSiteLine; 0 when unknown. Filled for resolved rows only.</summary>
    CallSiteCol : Integer;
    /// <summary>Id of the symbol whose body contains this reference; 0 at unit
    /// level. Filled by NameCallersForName, and on the rows of a resolved or an interface caller.</summary>
    /// <remarks>The scoping key for a PARAMETER or LOCAL, which cannot be
    /// referenced outside the routine that declares it. Without it a usage list
    /// gathered by bare name sweeps in every same-named parameter in the index
    /// -- reported 2026-08-19 for two constructors that both take `btn`.
    /// Ids are per-DATABASE, so it is only meaningful against the store the row
    /// came from.</remarks>
    EnclosingSymbolId: Int64;
    /// <summary>'read' | 'write' when the target is a PROPERTY or FIELD and
    /// this row is an access bound by the resolver (2026-09-16); '' for a
    /// routine call. Rendered as a trailing key/bracket only when set, so
    /// routine rows are byte-identical to what they were.</summary>
    Mode       : string ;
    /// <summary>XERJ item 3: how sure the row is, DERIVED -- 'exact' | 'ambiguous' |
    /// 'external' | 'name-only' (RESOLUTION_* in DRagLint.Core.Model). Rendered as the
    /// LAST key of every caller JSON row.</summary>
    /// <remarks>A resolved row maps from its call_edges Confidence; a 'callback' reach is
    /// by-name and so 'name-only'; a name-matched row carries the TReference.Resolution the
    /// store derived from call_edges / refs.external_target / refs.symbol_id.</remarks>
    Resolution : string ;
    /// <summary>Qualified name of the INTERFACE method this site calls, when
    /// the row is a caller that reaches TargetQName only through interface
    /// dispatch (RB-5 P1); '' for a direct caller.</summary>
    Via        : string ;
    /// <summary>'interface' on a via row; '' otherwise. Reserved for other
    /// dispatch kinds.</summary>
    ViaKind    : string ;
    /// <summary>On the FIRST row of a via group: the number of sites in the
    /// group (the group is the consecutive rows sharing TargetQName and Via);
    /// 0 on every other row. The text renderer prints its header from it.</summary>
    ViaCount   : Integer;
    /// <summary>'certain' | 'ambiguous': the dispatch_edges confidence of the
    /// implements edge that links TargetQName to Via. Set on via rows only.</summary>
    ViaEdge    : string ;
    /// <summary>1.68 READ168 (GitHub #24): CALL_EDGE_KIND_ADDRESS on a 'callback' row whose site owns
    /// an ADDRESS call_edges row (the routine is assigned or passed there, not called); '' otherwise.
    /// The CLI's --json adds "edge" only when it is set.</summary>
    EdgeKind   : string ;
    /// <summary>2.2 LSPS7P: RESOLVED_BY_LSP when the row's call edge was bound from a DelphiLSP type fact; '' for a DL
    /// edge and every other row. Text adds LSP_EDGE_TAG, --json adds "resolved_by": "lsp", only when it is set.</summary>
    ResolvedBy : string ;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Charts.MemberAccess.HitsOf (DRagLint.Charts.MemberAccess.pas), DRagLint.Charts.MemberAccess.SplitHits (DRagLint.Charts.MemberAccess.pas), DRagLint.CLI.Wiring.DoImpact (DRagLint.CLI.Wiring.pas), DRagLint.LSP.Server.HoverResolvedCallers (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas) (+13 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TQueryCallerRows = TArray<TQueryCallerRow>;

  /// <summary>Counts of caller/callee rows per derived resolution kind, for the text
  /// totals `12 callers (9 exact, 1 ambiguous, 2 name-only)` and the context JSON
  /// `caller_resolution` object.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), DRagLint.Context.Bundler.TContextBundler.RenderJson (DRagLint.Context.Bundler.pas)</para>
  /// <para>Used in units: DRagLint.CLI.QueryVerbs, DRagLint.Context.Bundler</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TResolutionTally = record
    Exact    : Integer;
    Ambiguous: Integer;
    External : Integer;
    NameOnly : Integer;
    /// <summary>Counts one row of kind <paramref name="AKind"/> (a RESOLUTION_* value; an
    /// unknown or empty kind is not counted).</summary>
    /// <param name="AKind"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), DRagLint.Context.Bundler.TContextBundler.RenderJson (DRagLint.Context.Bundler.pas), DRagLint.Doc.Document.ScanDocRegions.ClosePiece (DRagLint.Doc.Document.pas) ?, DRagLint.FormsMap.BuildEdges.TryAddEdge (DRagLint.FormsMap.pas) ?</para>
    /// <para>Writes: Exact, Ambiguous, External, NameOnly</para>
    /// <seealso cref="DRagLint.Query.Callers.TResolutionTally.ToText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Add(const AKind: string);
    /// <summary>`9 exact, 1 ambiguous, 2 name-only`: only the kinds seen, in the order
    /// exact, ambiguous, external, name-only; '' when nothing was counted.</summary>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas)</para>
    /// <para>Calls: DRagLint.Query.Callers.TResolutionTally.ToText.Part, Format</para>
    /// <para>Reads: Exact, Ambiguous, External, NameOnly</para>
    /// <seealso cref="DRagLint.Query.Callers.TResolutionTally.ToText.Part"/>
    /// <seealso cref="DRagLint.Query.Callers.TResolutionTally.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ToText: string;
  end;

/// <summary>Maps a call_edges confidence (or 'callback') to the derived resolution kind.</summary>
/// <param name="AConfidence">'certain' | 'ambiguous' | 'callback' | anything else.</param>
/// <returns>'ambiguous' for 'ambiguous'; 'name-only' for 'callback' (a by-name reach, no
/// edge); 'exact' for every other stored edge ('certain').</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CallGraph.DoFindCallees (DRagLint.CLI.CallGraph.pas), DRagLint.Query.Callers.MemberUsersForName.AddRows (DRagLint.Query.Callers.pas), DRagLint.Query.Callers.RowOfCaller (DRagLint.Query.Callers.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: RESOLUTION_AMBIGUOUS; RESOLUTION_NAME_ONLY; RESOLUTION_EXACT</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolutionOfConfidence(const AConfidence: string): string;

/// <summary>Precise callers of every symbol matching <paramref name="AName"/>
/// in one store, keyed by resolved call edges rather than by name.</summary>
/// <param name="AStore">An open store; must not be nil.</param>
/// <param name="AName">Bare or qualified callee name, matched exactly.</param>
/// <param name="AWithDispatch"><!-- drag-lint:auto type -->Boolean = False</param>
/// <returns>Rows in the CLI's historical emission order: all resolved callers
/// grouped per matching target, then the callback reaches. Empty when nothing
/// matches.</returns>
/// <remarks>
/// <para>CALLBACK REACHES. A routine handed somewhere BY NAME --
/// <c>Register(Pred)</c>, <c>@Handler</c>, <c>OnFoo := Handler</c> -- is
/// reached from that site but is not CALLED there, so the indexer records a
/// refs.kind='read' row and no call_edges row. Without reporting those, the
/// query that is documented as the PRECISE one answers 0 for a live predicate
/// while the plain name path answers 1, and the honest reading of that 0 is
/// "dead code".</para>
/// <para>call_edges is deliberately NOT widened to carry these. An edge there
/// means a call, with a call site and arguments; inventing one would make
/// callgraph, impact and call-path assert control flow that does not exist at
/// that line. So the reach is reported here and marked 'callback', where it can
/// never be mistaken for a call.</para>
/// <para>A CALL AT THE SAME SITE means the read is part of an ordinary
/// invocation, not a callback pass. <c>Self.Run</c> emits THREE refs at one
/// line -- 'call', 'member-access', and a 'read' whose receiver is NULL -- so
/// neither kind nor receiver alone can tell it from <c>Register(Pred)</c>. The
/// position can: a genuine callback has no call of the SAME NAME at its own
/// line. An earlier attempt filtered on receiver_text and let Self.Run through,
/// because that ref's receiver is NULL.</para>
/// <para>Still name-keyed, so a local variable sharing a routine's name can
/// produce a spurious row; the 'callback' marker is what keeps that honest.</para>
/// <para>A 'read' that OWNS a call_edges row is a PARENLESS CALL
/// (<c>N := NextId</c>, bound since resolver 1.7.0-alpha) and is already a
/// resolved row, so a line holding one is not listed again as a callback.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.MemberAccess.CollectMemberAccess (DRagLint.Charts.MemberAccess.pas), DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), DRagLint.LSP.Server.HoverResolvedCallers (DRagLint.LSP.Server.pas), DRagLint.MCP.Server.TMCPServer.FindCallersText (DRagLint.MCP.Server.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName, DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName, DRagLint.Core.Interfaces.ISymbolStore.FindResolvedCallers, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Query.Callers.DispatchCallersOf, DRagLint.Query.Callers.RowOfCaller, DRagLint.Query.Callers.TakeAddressRow (+7 more)</para>
/// <para>Complexity: 20 (cyclomatic, outer body), 129 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindResolvedCallers"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolvedCallersForName(const AStore: ISymbolStore; const AName: string; AWithDispatch: Boolean = False): TQueryCallerRows;

/// <summary>The callers that reach one implementing method only through the
/// INTERFACE method it implements (RB-5 P1).</summary>
/// <param name="AStore">An open store; must not be nil.</param>
/// <param name="AImplId">Symbol id of the implementing method.</param>
/// <returns>For every dispatch_edges 'implements' edge into AImplId (climbing
/// through 'override' edges, bounded), the resolved callers of the interface
/// method, as rows with Via = the interface method's qualified name, ViaKind =
/// 'interface', TargetQName = AImplId's qualified name and ViaCount set on the
/// first row of each group. Empty on a database without dispatch_edges or when
/// nothing implements through an interface.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// Only 'implements' edges are reported: a virtual override is not
/// part of the owner ruling and would churn every class-hierarchy answer. A call
/// whose receiver is class-typed binds to the class method (a direct caller) and
/// never appears here. Rows keep the call edge's own confidence; the dispatch
/// edge's confidence is ViaEdge, and an 'ambiguous' edge is marked by the
/// renderers.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Wiring.DoImpact (DRagLint.CLI.Wiring.pas), DRagLint.Context.Bundler.TContextBundler.Build (DRagLint.Context.Bundler.pas), DRagLint.LSP.Server.HoverResolvedCallers (DRagLint.LSP.Server.pas), DRagLint.Query.Callers.ResolvedCallersForName (DRagLint.Query.Callers.pas), DRagLint.Query.CallerSites.AddDispatchAndEvents (DRagLint.Query.CallerSites.pas) (+4 more)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindDispatchLinks, DRagLint.Core.Interfaces.ISymbolStore.FindResolvedCallers, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Core.Model.ResolvedCallsOnly, DRagLint.Query.Callers.RowOfCaller, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TQueue.Create/0, System.Generics.Collections.TQueue.Dequeue, System.Generics.Collections.TQueue.Enqueue</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindDispatchLinks"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindResolvedCallers"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
/// <seealso cref="DRagLint.Core.Model.ResolvedCallsOnly"/>
/// <seealso cref="DRagLint.Query.Callers.RowOfCaller"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DispatchCallersOf(const AStore: ISymbolStore; AImplId: Int64): TQueryCallerRows;

/// <summary>Name-matched callers of <paramref name="AName"/> in one store,
/// each carrying its own source line.</summary>
/// <param name="AStore">An open store; must not be nil.</param>
/// <param name="AName">Callee name, matched exactly (kind-blind).</param>
/// <param name="AContextLines">Context radius to read; 1 is enough to recover
/// the call site's own line, which is all CodeText needs. 0 = no source file is read and CodeText stays empty
/// (2.12, for a list that is cut first; FillCodeText reads the lines of the rows that are left).</param>
/// <returns>One row per reference, FilePath fully qualified, CodeText set to
/// the call site's own trimmed source line (empty when the file could not be
/// read). Confidence and TargetQName are empty: a name match asserts neither.</returns>
/// <remarks>
/// Kind-blind by design -- this is the wide net the resolved query is
/// checked against, not a claim that each row is a call.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName, DRagLint.Core.Interfaces.ISymbolStore.FindCallersByNameWithContext, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Query.Callers.CodeLineFromContext, System.SysUtils.Trim</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindCallersByNameWithContext"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
/// <seealso cref="DRagLint.Query.Callers.CodeLineFromContext"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NameCallersForName(const AStore: ISymbolStore; const AName: string; AContextLines: Integer = 1): TQueryCallerRows;

const
  /// <summary>The caller rows a hover shows at most (DL_MAX_CALLERS of the IDE plugin).</summary>
  BUNDLE_MAX_CALLERS = 200;

/// <summary>Cuts the caller rows of a hover to those the pop-up can show. A common name (BeginUpdate) has thousands.</summary>
/// <param name="pTargetQName">The routine the hover is about.</param>
/// <param name="pResolved">Rows of ResolvedCallersForName, for every routine of that name; cut in place.</param>
/// <param name="pNames">Rows of NameCallersForName; cut in place.</param>
/// <returns>True when rows were left out.</returns>
/// <remarks>Lists of up to BUNDLE_MAX_CALLERS rows stay as they are. The choice is the one SelectCallers of the plugin makes: the
/// sites of the routine itself, else the lines that name its class, else all; so the pop-up shows the same rows from the cut lists
/// as from the whole ones. Those rows stand first; other rows fill each list up to the limit. A name row without its CodeText is
/// read from its source file, but only when the text decides.</remarks>
function CutBundleCallers(const pTargetQName: string; var pResolved, pNames: TQueryCallerRows): Boolean;

/// <summary>Reads the source line of every row that has no CodeText yet (2.12).</summary>
/// <param name="pRows">Rows of NameCallersForName with 0 context lines; CodeText is set in place, empty when the file cannot be read.</param>
/// <remarks>The same text NameCallersForName gives with one context line. Rows of one file that follow each other read it once.</remarks>
procedure FillCodeText(var pRows: TQueryCallerRows);

/// <summary>The references `usages` reports for <paramref name="AName"/> in one
/// store: the CLI verb and the LSP `draglint/usages` reply both call this, so
/// the two cannot disagree on which rows exist.</summary>
/// <param name="AStore">An open store; must not be nil.</param>
/// <param name="AName">A bare name (`Streaming`) or a qualified one
/// (`TJob.Streaming`, `uJob.TJob.Streaming`).</param>
/// <param name="ADecls">The declarations AStore.FindSymbolsByExactName returned
/// for AName; used only for a qualified name.</param>
/// <returns>A bare name: every ref whose name_text matches, kind-blind (the
/// historical behaviour). A qualified name: the refs named by its LAST segment
/// that the resolver bound to one of ADecls -- refs.name_text never carries a
/// dot, so matching the dotted string answered 0 for everything -- plus (1.52 EXTGAPS) the
/// unbound refs whose external_target IS AName (a library symbol a project index never
/// declares, e.g. Vcl.Forms.Application).</returns>
/// <remarks>
/// A qualified query drops UNBOUND refs: an unbound `X.Streaming`
/// cannot be attributed to TJob rather than to any other Streaming.
/// 1.51.1 INC2 (B10): a ref inside a multi-host code include that one host binds to a queried
/// declaration (ISymbolStore.GetHostBoundRefIds) IS kept, with that declaration as SymbolId.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoUsages (DRagLint.CLI.QueryVerbs.pas), DRagLint.LSP.Server.TLSPServer.AddBoundReferences (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleUsages (DRagLint.LSP.Server.pas), DRagLint.MCP.Server.UsagesText (DRagLint.MCP.Server.pas), DRagLint.Query.UsageScope.BoundUsageRefs (DRagLint.Query.UsageScope.pas)</para>
/// <para>Calls: Copy, DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName, DRagLint.Core.Interfaces.ISymbolStore.GetHostBoundRefIds, DRagLint.Query.Callers.DefaultIndexRefsOf, DRagLint.Query.Callers.DropMemberAccessUnderCall, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.LastDelimiter, System.SysUtils.SameText/2</para>
/// <para>Returns: DropMemberAccessUnderCall(Kept.ToArray) + DefaultIndexRefsOf(AStore, ADecls)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetHostBoundRefIds"/>
/// <seealso cref="DRagLint.Query.Callers.DefaultIndexRefsOf"/>
/// <seealso cref="DRagLint.Query.Callers.DropMemberAccessUnderCall"/>
/// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UsageRefsForName(const AStore: ISymbolStore; const AName: string; const ADecls: TArray<TSymbol>): TArray<TReference>;

const
  /// <summary>Access of an argument of a call nobody knows the parameters of: a read for certain, a write perhaps.</summary>
  ACCESS_MAYBE_BY_REFERENCE = 'maybe by reference';

/// <summary>Says what a routine argument really is. The index stores access 'var' for every argument (`F(Order.Total)`).</summary>
/// <param name="AStore">The store the references came from; must not be nil.</param>
/// <param name="ARefs">References, as UsageRefsForName returned them.</param>
/// <param name="ADecls">The declarations of the name; decides for a reference that is bound to none.</param>
/// <returns>ARefs, same order. The access of a 'var' row becomes '' for a routine (its result is passed: a call),
/// 'read' for a property and for a parameter by value or const, ACCESS_MAYBE_BY_REFERENCE when the called routine is not
/// known. It stays 'var' for a var / out parameter.</returns>
/// <remarks>Reads the source file of each such row once. UsageBucketIn puts the new values under reads.</remarks>
function WithArgumentUse(const AStore: ISymbolStore; const ARefs: TArray<TReference>; const ADecls: TArray<TSymbol>): TArray<TReference>;

/// <summary>The `usages` bucket a reference belongs to, given what the
/// resolver BOUND it to (HARDCAST-CALL, 1.42).</summary>
/// <param name="ARef">A reference from UsageRefsForName.</param>
/// <param name="ADecls">The declarations of the queried name in the SAME store
/// as ARef (symbol ids are per store); may be empty.</param>
/// <returns>'types' for a 'call' ref bound to one of ADecls whose kind is a
/// TYPE (class, interface, record, enum, type alias, class reference) -- a hard
/// cast `TEnum(X)`, which the parse cannot tell from a one-argument call and
/// the resolver binds to the enum (ResolveEnumCast) without a call edge.
/// Otherwise exactly UsageBucketOf(ARef).</returns>
/// <remarks>
/// The ref row itself stays kind 'call': enum-ordinal-persisted
/// selects those rows. Only the usages bucket changes. A call ref bound to a
/// routine, or unbound, is untouched. Shared by the CLI verb and the LSP
/// draglint/usages reply. Pinned by DLTester DLT.T4fs5.Refs142Shapes.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoUsages.GroupFor (DRagLint.CLI.QueryVerbs.pas), DRagLint.LSP.Server.TLSPServer.HandleUsages.GroupFor (DRagLint.LSP.Server.pas), DRagLint.MCP.Server.UsagesText (DRagLint.MCP.Server.pas), DRagLint.Query.CallView.UsesJson (DRagLint.Query.CallView.pas)</para>
/// <para>Calls: DRagLint.Query.Callers.UsageBucketOf</para>
/// <para>Returns: UsageBucketOf(ARef)</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="DRagLint.Query.Callers.UsageBucketOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UsageBucketIn(const ARef: TReference; const ADecls: TArray<TSymbol>): string;

/// <summary>A name match's refs, minus those that cannot be a call of the name:
/// writes, and reads of a same-named local or parameter of the enclosing routine.</summary>
/// <param name="AStore">The store the refs came from; nil returns ARefs unchanged.</param>
/// <param name="ARefs">Name-matched refs (FindCallersByName and friends).</param>
/// <returns>The refs that can still be calls, in order. Shared by `query
/// find-callers` and the MCP find_callers tool.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), DRagLint.MCP.Server.TMCPServer.FindCallersText (DRagLint.MCP.Server.pas)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName, System.SysUtils.SameText/2</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DropRefsThatCannotBeCallers(const AStore: ISymbolStore;
  const ARefs: TArray<TReference>): TArray<TReference>;

/// <summary>One ref per call SITE (file + line + column), keeping the
/// highest-ranked kind there ('call' over 'member-access' over 'read').</summary>
/// <param name="ARefs">Refs in display order.</param>
/// <returns>The refs with same-site duplicates collapsed, order preserved.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), DRagLint.MCP.Server.TMCPServer.FindCallersText (DRagLint.MCP.Server.pas)</para>
/// <para>Calls: DRagLint.Query.Callers.CollapseRefsAtSameSite.KindRank, SameText, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.Format/2</para>
/// <seealso cref="DRagLint.Query.Callers.CollapseRefsAtSameSite.KindRank"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollapseRefsAtSameSite(const ARefs: TArray<TReference>): TArray<TReference>;

/// <summary>2.6 CALLSONLY26: the name-matched refs `query find-callers --calls-only` lists -- without the sites
/// that only take a routine's address: an ADDRESS edge (TReference.EdgeKind set) and a .dfm event binding.</summary>
/// <param name="ARefs">Name-matched refs, in display order.</param>
/// <param name="AApply">The verb's --calls-only switch; False returns ARefs unchanged.</param>
/// <returns>The other rows, in their original order.</returns>
/// <remarks>Pure. An unmarked read or write (a field, a property) is not an address site and stays. Pinned by
/// DLTester DLT.V260callsonly26.CallsOnly.</remarks>
function CallRefsOnly(const ARefs: TArray<TReference>; AApply: Boolean): TArray<TReference>;

/// <summary>2.6 CALLSONLY26: the resolved rows `query find-callers --resolved --calls-only` lists -- without the
/// [callback] reaches, which hand the routine on instead of calling it (the address edges among them).</summary>
/// <param name="ARows">Rows of ResolvedCallersForName.</param>
/// <param name="AApply">The verb's --calls-only switch; False returns ARows unchanged.</param>
/// <returns>The other rows, in their original order; a [callback] row never carries a group header, so the
/// headers of the rows kept are right.</returns>
/// <remarks>Pure. Pinned by DLTester DLT.V260callsonly26.CallsOnly.</remarks>
function CallRowsOnly(const ARows: TQueryCallerRows; AApply: Boolean): TQueryCallerRows;

type
  /// <summary>1.65 ORMQ165 (T14): one resolved call site of `find-callers --receiver-type`.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Query.Callers.pas), DRagLint.CLI.Repo.LoadAssignICallerSites (DRagLint.CLI.Repo.pas), DRagLint.CLI.Support.DoFindCallersByReceiverType (DRagLint.CLI.Support.pas), DRagLint.MCP.Server.TMCPServer.ReceiverCallersText (DRagLint.MCP.Server.pas), DRagLint.Query.Callers.ReceiverTypedCallersForName (DRagLint.Query.Callers.pas)</para>
  /// <para>Used in units: DRagLint.CLI.Repo, DRagLint.CLI.Support, DRagLint.MCP.Server, DRagLint.Query.Callers</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReceiverCallerRow = record
    /// <summary>Qualified name of the routine that holds the site; '(unit level)' when unknown.</summary>
    CallerQName      : string ;
    /// <summary>Full path of the caller's file.</summary>
    FullPath         : string ;
    /// <summary>1-based line / column of the site (refs.start_line / start_col).</summary>
    Line             : Integer;
    Col              : Integer;
    /// <summary>Qualified name of the routine the call resolved to (call_edges.target_symbol_id), or for a
    /// library-bound site refs.external_target (System.Classes.TStrings.Assign).</summary>
    TargetQName      : string ;
    /// <summary>call_edges.confidence ('certain' | 'ambiguous'), or 'external' for a library-bound site.</summary>
    Confidence       : string ;
    /// <summary>The receiver as written left of the dot; '' for an unqualified (implicit Self) call.</summary>
    ReceiverText     : string ;
    /// <summary>The receiver's static type name: the symbol of call_edges.receiver_type_symbol_id, or
    /// failing that refs.receiver_type_text when it names one type.</summary>
    ReceiverType     : string ;
    /// <summary>The receiver type's qualified name; '' when it came from refs.receiver_type_text.</summary>
    ReceiverTypeQName: string ;
  end;

  /// <summary>1.65 ORMQ165 (T14): what `find-callers --receiver-type` left out, for its total line.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Query.Callers.pas) ?, DRagLint.CLI.Repo.LoadAssignICallerSites (DRagLint.CLI.Repo.pas), DRagLint.CLI.Support.DoFindCallersByReceiverType (DRagLint.CLI.Support.pas), DRagLint.MCP.Server.TMCPServer.ReceiverCallersText (DRagLint.MCP.Server.pas), DRagLint.Query.Callers.ReceiverTypedCallersForName (DRagLint.Query.Callers.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.Repo, DRagLint.CLI.Support, DRagLint.MCP.Server, DRagLint.Query.Callers</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReceiverCallerTally = record
    /// <summary>Resolved sites whose receiver type is known and does not match the mask.</summary>
    OtherType: Integer;
    /// <summary>Resolved sites whose receiver type the index does not know.</summary>
    Untyped  : Integer;
  end;

/// <summary>1.65 ORMQ165 (T14): the RESOLVED call sites of every routine named AName whose receiver's
/// static type matches AMask -- e.g. only the Assign calls made on a generated class.</summary>
/// <param name="AStore">An open store; must be a TSQLiteSymbolStore, otherwise the answer is empty.</param>
/// <param name="AName">The bare routine name (find-callers spelling), case-insensitive.</param>
/// <param name="AMask">The receiver type mask (see ReceiverTypeMatches); must not be ''.</param>
/// <param name="ATally">Accumulates the sites left out; the caller initialises it (several stores add up).</param>
/// <returns>The kept sites ordered by file path, line, column.</returns>
/// <remarks>
/// Reads call_edges (ref, target, receiver_type_symbol_id) joined to refs / symbols / files: facts
/// the index already stores, so no extraction change. The type is the receiver's STATIC type, not the
/// class that declares the target: `Bar.Assign` with Bar: TGenBar (a TGenFoo descendant that does not
/// override Assign) has receiver type TGenBar and target TGenFoo.Assign. Calls only -- no property or
/// field accesses. Read-only; not thread-shared.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.LoadAssignICallerSites (DRagLint.CLI.Repo.pas), DRagLint.CLI.Support.DoFindCallersByReceiverType (DRagLint.CLI.Support.pas), DRagLint.MCP.Server.TMCPServer.ReceiverCallersText (DRagLint.MCP.Server.pas)</para>
/// <para>Calls: DRagLint.Core.Model.CallsOnlyEdgeSql, DRagLint.Core.Model.ExternalRoutineOnlySql, DRagLint.Query.Callers.ReceiverTypeMatches, DRagLint.Sql.WideBind.BindText, DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection, DRagLint.Storage.SQLite.TSQLiteSymbolStore.HasCallEdgeKind, System.Classes.TStrings.SetTextStr, System.SysUtils.Format/2, System.SysUtils.Trim, System.SysUtils.TStringHelper.Contains/1, TSQLiteSymbolStore</para>
/// <para>Complexity: 14 (cyclomatic, outer body), 76 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.Model.CallsOnlyEdgeSql"/>
/// <seealso cref="DRagLint.Core.Model.ExternalRoutineOnlySql"/>
/// <seealso cref="DRagLint.Query.Callers.ReceiverTypeMatches"/>
/// <seealso cref="DRagLint.Sql.WideBind.BindText"/>
/// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReceiverTypedCallersForName(const AStore: ISymbolStore; const AName, AMask: string;
  var ATally: TReceiverCallerTally): TArray<TReceiverCallerRow>;

type
  /// <summary>One user of a member, as `usages --rw` lists it.</summary>
  /// <remarks>
  /// Via says by which route the site reaches the member: 'property'
  /// (through a property), 'field' (a mention of the property's backing field),
  /// 'getter' / 'setter' (a direct call of the accessor method), 'direct' (the
  /// member has no property in front of it). ViaName is the qualified name of the
  /// symbol the site is bound to. Arg says why a site that the index stores as a
  /// read is listed as a write: 'inc-dec' (the argument of Inc or Dec), 'var-arg'
  /// (the argument bound to a var parameter of a resolved call; the site is
  /// listed as a reader AND a writer) or 'out-arg' (an out parameter; a writer
  /// only); '' for every other site. Access is 'write-through' (REF_KIND_WRITE_THROUGH)
  /// on a writer row whose site writes a member reached through this one
  /// (`Edt.Binding.Field := X` for Edt and for Binding); '' for every other row.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoUsagesReadersWriters.RowsJson (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoUsagesReadersWriters.WriteRows (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.Query.Callers.MemberUsersForName (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.MemberUsersForName.AddRow (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.MemberUsersForName.AddRows (DRagLint.Query.Callers.pas), [drag-lint]DRagLint.Query.CopyShadow.KeepUserRows (DRagLint.Query.CopyShadow.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.QueryVerbs, [drag-lint]DRagLint.Query.Callers, [drag-lint]DRagLint.Query.CopyShadow</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TMemberUserRow = record
    CallerQName: string ;
    FullPath   : string ;
    Line       : Integer;
    Via        : string ;
    ViaName    : string ;
    Confidence : string ;
    Resolution : string ;
    Arg        : string ;
    Access     : string ;
  end;

  /// <summary>The users of one declaration, split into readers and writers.</summary>
  /// <remarks>
  /// Calls holds the sites that neither read nor write: the callers of a
  /// routine that is no property's accessor. ReadAccessor / WriteAccessor are set
  /// for a property only, as written in its declaration; their Kind is 'field',
  /// 'method' or 'unresolved' (declared by an ancestor, or a source the index no
  /// longer matches), '' when the property has no such accessor.
  /// BacksProperties names the properties a field or accessor method stands behind.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Query.Callers.pas) ?, [drag-lint]declaration (DRagLint.Query.CopyShadow.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoUsagesReadersWriters (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.Query.Callers.MemberUsersForName (DRagLint.Query.Callers.pas), [drag-lint]DRagLint.Query.CopyShadow.KeepMemberUsers (DRagLint.Query.CopyShadow.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.QueryVerbs, [drag-lint]DRagLint.Query.Callers, [drag-lint]DRagLint.Query.CopyShadow</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TMemberUsers = record
    Target           : TSymbol;
    FilePath         : string ;
    ReadAccessor     : string ;
    ReadAccessorKind : string ;
    WriteAccessor    : string ;
    WriteAccessorKind: string ;
    BacksProperties  : TArray<string>;
    Readers          : TArray<TMemberUserRow>;
    Writers          : TArray<TMemberUserRow>;
    Calls            : TArray<TMemberUserRow>;
  end;

  /// <summary>The refs carrying a name that the resolver bound to nothing, by
  /// usage direction. They may belong to any symbol of that name.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Query.Callers.pas) ?, DRagLint.CLI.QueryVerbs.DoUsagesReadersWriters (DRagLint.CLI.QueryVerbs.pas), DRagLint.Query.Callers.UnboundUsersForName (DRagLint.Query.Callers.pas)</para>
  /// <para>Used in units: DRagLint.CLI.QueryVerbs, DRagLint.Query.Callers</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUnboundUsers = record
    Reads : TArray<TReference>;
    Writes: TArray<TReference>;
    Other : TArray<TReference>;
  end;

/// <summary>Finds the users of a property, field or routine, split into readers and
/// writers (`usages --rw`, owner Q1 2026-11-04).</summary>
/// <param name="AStore">An open store; nil answers nothing.</param>
/// <param name="AName">A bare or qualified name; one result per declaration.</param>
/// <returns>One TMemberUsers per declaration of AName. A property gathers its own
/// bound accesses, the mentions of a backing field and the direct calls of its
/// accessor methods. A field gathers the same for each property it backs, plus its own
/// mentions. A getter gathers only reads (and writes through the object it returns), a
/// setter only writes. One site appears once per direction, under its first route in that
/// order; sites are per line, so a line that holds a direct write and a write through the
/// same member is listed once, as the direct write.</returns>
/// <remarks>
/// The accessor NAMES come from the property's declaration text, read from
/// the file on disk, because symbols.prop_access keeps only 'ro'/'rw'/'wo' and
/// member_accesses names an accessor only for a property somebody accesses: a property
/// with no users must still lead to its field. A source that cannot be read leaves
/// the accessors empty and the bound sites intact. Directions are the index's:
/// the index stores a var/out argument and Inc/Dec of a field as reads, so this
/// function RECLASSIFIES them when it reports (no extractor change). Covered: a
/// site that is a whole argument of Inc/Dec (a write), of a var parameter (read and
/// write) or of an out parameter (write) of a RESOLVED call (a certain call_edge
/// or a bound call ref). Not covered, and left a reader: an argument of an
/// unresolved or ambiguous call, a part of a longer expression (`Foo(F + 1)`,
/// `Foo(F.X)`, `Foo(@F)`, `Foo(F[I])`), a call whose argument list is more than
/// 12 lines long, and a site the source no longer matches (stale file).
/// A write through a member chain (`Edt.Binding.Field := X`) stays a reader of Edt and of
/// Binding and is ALSO a writer of each, with Access 'write-through', as plain `usages`
/// counts it; the index holds a write-through ref at the same token. It is no writer of
/// Binding's setter, which the assignment does not call. A chain with a call, a cast or an
/// index in it, Inc of a chain and a `with` body have no such ref and stay readers.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoUsagesReadersWriters (DRagLint.CLI.QueryVerbs.pas)</para>
/// <para>Calls: AccessorSymbol, AddAccessorRows, AddRows, Copy, DeclaredAccessors, Default, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Query.Callers.MemberUsersForName.AddRow, DRagLint.Query.Callers.MemberUsersForName.GatherMember (+12 more)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
/// <seealso cref="DRagLint.Query.Callers.MemberUsersForName.AddRow"/>
/// <seealso cref="DRagLint.Query.Callers.MemberUsersForName.GatherMember"/>
/// <seealso cref="DRagLint.Query.Callers.MemberUsersForName.GatherProperty"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MemberUsersForName(const AStore: ISymbolStore; const AName: string): TArray<TMemberUsers>;

/// <summary>The refs named by a BARE name that the resolver left unbound.</summary>
/// <param name="AStore">An open store; nil answers nothing.</param>
/// <param name="AName">The name; a qualified name answers nothing, because an
/// unbound site cannot be attributed to one owner.</param>
/// <returns>The unbound refs, split with the `usages` buckets.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoUsagesReadersWriters (DRagLint.CLI.QueryVerbs.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName, DRagLint.Query.Callers.DropMemberAccessUnderCall, DRagLint.Query.Callers.UsageBucketOf, DRagLint.Query.Callers.WithArgumentUse, System.SysUtils.LastDelimiter, System.SysUtils.Trim</para>
/// <para>Returns: Default(TUnboundUsers)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName"/>
/// <seealso cref="DRagLint.Query.Callers.DropMemberAccessUnderCall"/>
/// <seealso cref="DRagLint.Query.Callers.UsageBucketOf"/>
/// <seealso cref="DRagLint.Query.Callers.WithArgumentUse"/>
/// <seealso cref="System.SysUtils.LastDelimiter"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UnboundUsersForName(const AStore: ISymbolStore; const AName: string): TUnboundUsers;

type
  /// <summary>The direction(s) a moded member-access site is listed under, the way
  /// `usages --rw` lists it.</summary>
  /// <remarks>
  /// The index stores the whole argument of Inc/Dec and of a var / out
  /// parameter as a READ; this folds those back the way MemberUsersForName does, so the
  /// autodoc / hover 'Used in:' line (Doc.Facts) and `usages --rw` give one site one
  /// direction. Caches source lines and verdicts for its lifetime: one per query, not
  /// thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Query.Callers.pas), DRagLint.Doc.Facts.TDocFactsBuilder.Build.AddUseRows (DRagLint.Doc.Facts.pas), DRagLint.Query.Callers.NewUseDirections (DRagLint.Query.Callers.pas), DRagLint.Query.Callers.SetterArgWriteEchoes (DRagLint.Query.Callers.pas)</para>
  /// <para>Used in units: DRagLint.Doc.Facts, DRagLint.Query.Callers</para>
  /// <para>Implemented by: TUseDirections</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IUseDirections = interface
    ['{6B0F2C9E-4C1D-4E7A-9A51-2D7C3E8B1F04}']
    /// <summary>The directions of one resolved site.</summary>
    /// <param name="ARC">A site with Mode, FullPath, CallSiteLine and CallSiteCol.</param>
    /// <returns>['write'] for an Inc/Dec or out argument, ['read', 'write'] for a var
    /// argument, else [ARC.Mode]. Only a stored 'read' is classified.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Facts.TDocFactsBuilder.Build.AddUseRows (DRagLint.Doc.Facts.pas), DRagLint.Query.Callers.SetterArgWriteEchoes (DRagLint.Query.Callers.pas)</para>
    /// <seealso cref="DRagLint.Query.Callers.IUseDirections.ChangeModesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ModesOf(const ARC: TResolvedCaller): TArray<string>;
    /// <summary>As ModesOf, and an argument the compiler intrinsics and the RTL take by reference counts as a write:
    /// `SetLength(FItems, 3)`, `FreeAndNil(FList)`, `Include(FFlags, x)`.</summary>
    /// <param name="ARow">One resolved caller row with Mode, FullPath, CallSiteLine, CallSiteCol and EnclosingSymbolId.</param>
    /// <returns>As ModesOf; ['write'] for such an argument.</returns>
    function ChangeModesOf(const ARow: TQueryCallerRow): TArray<string>;
  end;

/// <summary>An IUseDirections over one store: a new one, or inside a use-directions run
/// (BeginUseDirectionsRun) the run's one classifier for that store.</summary>
/// <param name="AStore">The store the classified sites come from; must not be nil.</param>
/// <returns>A reference-counted classifier; drop it when the query is done.</returns>
/// <remarks>
/// <para>2.1 N27: doc-drift asked for a new classifier per declaration, so each one read the
/// same source files and name lookups again. Within a run the answers are kept: a store
/// does not change while a lint run holds it open.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.MemberAccess.SplitHits (DRagLint.Charts.MemberAccess.pas), DRagLint.Doc.Facts.TDocFactsBuilder.Build.AddArgWriteEchoes (DRagLint.Doc.Facts.pas), DRagLint.Doc.Facts.TDocFactsBuilder.Build.AddUseRows (DRagLint.Doc.Facts.pas)</para>
/// <para>Calls: DRagLint.Query.Callers.TUseDirections.Create, System.Classes.TThread.GetCurrentThread</para>
/// <para>Returns: TUseDirections.Create(AStore)</para>
/// <seealso cref="DRagLint.Query.Callers.TUseDirections.Create"/>
/// <seealso cref="System.Classes.TThread.GetCurrentThread"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NewUseDirections(const AStore: ISymbolStore): IUseDirections;

/// <summary>Opens a use-directions run on the calling thread: until EndUseDirectionsRun,
/// NewUseDirections answers one shared classifier per store on this thread.</summary>
/// <remarks>Opened and closed by TDocDrift.BeginRunMemo / EndRunMemo (one doc-drift lint
/// phase). Another thread keeps getting new classifiers. Opening a run closes an open one.</remarks>
procedure BeginUseDirectionsRun;

/// <summary>Closes the use-directions run and drops its classifiers.</summary>
procedure EndUseDirectionsRun;

/// <summary>The setter echo rows the index cannot store: sites of a property whose WRITE
/// accessor is ASetter that the index stores as a READ (through the property's read
/// accessor) but that write it -- the whole argument of Inc/Dec or of an out / var parameter
/// (1.52 B42). FindAccessorEchoUses lists only the rows stored against ASetter itself.</summary>
/// <param name="AStore">The store ASetter comes from; must not be nil.</param>
/// <param name="ASetter">A routine; a routine of no class, or of a class with no writable
/// property, answers [] without reading a source file.</param>
/// <param name="ADirs">The direction classifier of the query (NewUseDirections over AStore).</param>
/// <param name="ALinesOf">Reads the lines of a source file, none when it cannot (2.11: the caller keeps what it read).</param>
/// <returns>One TAccessorEchoUse per such site: MemberName = the property's name and
/// Caller.Mode = 'write', the direction `usages --rw` gives the setter for it.</returns>
/// <remarks>
/// Reads the declaring file of ASetter once (the property's accessor names; see
/// MemberUsersForName) and, through ADirs, the files of the stored-read sites.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.Facts.TDocFactsBuilder.Build.AddArgWriteEchoes (DRagLint.Doc.Facts.pas)</para>
/// <para>Calls: ALinesOf, Default, DRagLint.Core.Interfaces.ISymbolStore.FindAllChildSymbols, DRagLint.Core.Interfaces.ISymbolStore.FindResolvedCallers, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Query.Callers.DeclaredAccessors, DRagLint.Query.Callers.IUseDirections.ModesOf, System.Generics.Collections.TArray.Contains/2, System.SysUtils.SameText/2</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 29 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindAllChildSymbols"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindResolvedCallers"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
/// <seealso cref="DRagLint.Query.Callers.DeclaredAccessors"/>
/// <seealso cref="DRagLint.Query.Callers.IUseDirections.ModesOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SetterArgWriteEchoes(const AStore: ISymbolStore; const ASetter: TSymbol;
  const ADirs: IUseDirections; const ALinesOf: TFunc<string, TArray<string>>): TArray<TAccessorEchoUse>;

/// <summary>Is the identifier that starts at (ALine, ACol) a WHOLE argument of a call?
/// The text half of the var / out / Inc-Dec argument classifier, shared with the calls
/// pass that persists the mode (150-RS2 (2)).</summary>
/// <param name="ALines">The file's source lines (0-based array, 1-based ALine).</param>
/// <param name="ALine">1-based line of the identifier.</param>
/// <param name="ACol">1-based column of the identifier.</param>
/// <param name="ACallee">Receives the called identifier before the opening parenthesis.</param>
/// <param name="ACalleeLine">Receives the callee's 1-based line.</param>
/// <param name="ACalleeCol">Receives the callee's 1-based column.</param>
/// <param name="AArgIndex">Receives the 0-based index of the argument.</param>
/// <returns>False when the site is not a whole argument of a call (or the text does not match).</returns>
/// <remarks>
/// Text only: strings are skipped, comments are not parsed; looks back at most 12 lines.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Query.Callers.TArgClassifier.AccessOf (DRagLint.Query.Callers.pas), DRagLint.Query.Callers.TArgClassifier.Classify (DRagLint.Query.Callers.pas), DRagLint.Query.Callers.TArgClassifier.IsIntrinsicWrite (DRagLint.Query.Callers.pas), DRagLint.Storage.SQLite.PersistArgUses (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.PersistGlobalArgWrites (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: DRagLint.Query.Callers.ArgumentEndsAt, DRagLint.Query.Callers.CalleeBefore, DRagLint.Query.Callers.CharAtPos, DRagLint.Query.Callers.IsIdentChar, DRagLint.Query.Callers.SkipReceiverBack, DRagLint.Query.Callers.StepBack, DRagLint.Query.Callers.WalkToOpenParen, System.Math.InRange/3, System.Math.Max/2, System.SysUtils.CharInSet/2</para>
/// <para>Returns: False; CharInSet(CharAtPos(ALines, L, C), ['(', ','])</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 21 lines (full implementation)</para>
/// <para>Mutates: ACallee (out), ACalleeLine (out), ACalleeCol (out), AArgIndex (out)</para>
/// <seealso cref="DRagLint.Query.Callers.ArgumentEndsAt"/>
/// <seealso cref="DRagLint.Query.Callers.CalleeBefore"/>
/// <seealso cref="DRagLint.Query.Callers.CharAtPos"/>
/// <seealso cref="DRagLint.Query.Callers.IsIdentChar"/>
/// <seealso cref="DRagLint.Query.Callers.SkipReceiverBack"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LocateArgument(const ALines: TArray<string>; ALine, ACol: Integer;
  out ACallee: string; out ACalleeLine, ACalleeCol, AArgIndex: Integer): Boolean;

/// <summary>The mode word of the AIndex-th (0-based) parameter of a routine signature.</summary>
/// <param name="ASig">A signature such as `(A, B: T; var C: U)`.</param>
/// <param name="AIndex">0-based parameter index.</param>
/// <returns>'var' | 'out' | 'const' | 'in' | '' (by value, or past the list).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Query.Callers.TArgClassifier.Classify (DRagLint.Query.Callers.pas), DRagLint.Storage.SQLite.PersistArgUses (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.PersistGlobalArgWrites (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: Copy, Pos, System.SysUtils.CharInSet/2, System.SysUtils.LowerCase/1, System.SysUtils.Trim, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.TStringHelper.StartsWith/2</para>
/// <para>Returns: ''</para>
/// <para>Complexity: 18 (cyclomatic, outer body), 40 lines (full implementation)</para>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParamModeAt(const ASig: string; AIndex: Integer): string;

implementation

uses
  DRagLint.Sql.WideBind,
  DRagLint.Core.Encoding, { TSourceFile }
  System.Classes, { 2.1 N27: TThread -- the thread a use-directions run belongs to }
  System.IOUtils,
  System.Math,
  System.Masks,
  System.RegularExpressions,
  System.StrUtils,
  FireDAC.Comp.Client,
  DRagLint.Storage.SQLite;  // dl:ok circular-uses@b527 -- REVIEWED 2026-12-03 INT-165: implementation-section use of Storage.SQLite only; no unit initialization depends on the other (ORMQ165 receiver-type query)

{ Whether a receiver type passes a `--receiver-type` mask (a type name, a qualified name, or a mask with * / ?; case-insensitive; an unknown type never matches). Private: the MCP find_callers receiver_type calls ReceiverTypedCallersForName, which applies it. }
function ReceiverTypeMatches(const AMask, ATypeName, ATypeQName: string): Boolean;
begin
  if (AMask = '') or ((ATypeName = '') and (ATypeQName = '')) then Exit(False);
  if AMask.Contains('*') or AMask.Contains('?') then
    Exit(((ATypeName <> '') and MatchesMask(ATypeName, AMask)) or ((ATypeQName <> '') and MatchesMask(ATypeQName, AMask)));
  Result:= SameText(ATypeName, AMask) or SameText(ATypeQName, AMask);
end;

function ReceiverTypedCallersForName(const AStore: ISymbolStore; const AName, AMask: string;
  var ATally: TReceiverCallerTally): TArray<TReceiverCallerRow>;
const
  SQL_SITES =
    'SELECT f.path, r.start_line, r.start_col, COALESCE(enc.qualified_name, ''''), t.qualified_name, ce.confidence, ' +
    '       COALESCE(rt.name, ''''), COALESCE(rt.qualified_name, ''''), COALESCE(r.receiver_text, ''''), ' +
    '       COALESCE(r.receiver_type_text, '''') ' +
    'FROM call_edges ce ' +
    'JOIN refs r     ON r.id = ce.ref_id ' +
    'JOIN symbols t  ON t.id = ce.target_symbol_id ' +
    'JOIN files f    ON f.id = r.file_id ' +
    'LEFT JOIN symbols rt  ON rt.id  = ce.receiver_type_symbol_id ' +
    'LEFT JOIN symbols enc ON enc.id = r.enclosing_symbol_id ' +
    'WHERE t.name = :n COLLATE NOCASE AND %s ' +
    { A LIBRARY-bound site (RTL / VCL / DevExpress Assign) has no call_edges row: its target is
      refs.external_target and its type only refs.receiver_type_text. A site stored as both a 'call'
      and a 'member-access' row is deduplicated below by position. }
    'UNION ALL ' +
    'SELECT f.path, r.start_line, r.start_col, COALESCE(enc.qualified_name, ''''), r.external_target, ''external'', ' +
    '       '''', '''', COALESCE(r.receiver_text, ''''), COALESCE(r.receiver_type_text, '''') ' +
    'FROM refs r ' +
    'JOIN files f ON f.id = r.file_id ' +
    'LEFT JOIN symbols enc ON enc.id = r.enclosing_symbol_id ' +
    'WHERE r.name_text = :n2 COLLATE NOCASE AND r.kind IN (''call'', ''member-access'') ' +
    '  AND COALESCE(r.external_target, '''') <> '''' ' +
    { 2.2 EXTRNREAD: an 'intrinsic' target (`System.@intrinsic.Length`) or a 'namespace' segment is no library
      routine a caller of the name reaches. }
    '  AND %s ' +
    '  AND NOT EXISTS (SELECT 1 FROM call_edges x WHERE x.ref_id = r.id) ' +
    'ORDER BY 1, 2, 3';
begin
  Result:= nil;
  if (AStore = nil) or (Trim(AName) = '') or (AMask = '') then Exit;
  var Obj: TObject:= AStore as TObject;
  if Obj is not TSQLiteSymbolStore then Exit;
  var Q: TFDQuery:= TFDQuery.Create(nil);
  try
    Q.Connection:= TSQLiteSymbolStore(Obj).GetConnection;
    Q.ResourceOptions.MacroCreate:= False;
    Q.SQL.Text:= Format(SQL_SITES, [CallsOnlyEdgeSql('ce', TSQLiteSymbolStore(Obj).HasCallEdgeKind), ExternalRoutineOnlySql('r')]); { 1.68: call sites only }
    BindText(Q.ParamByName('n' ), Trim(AName));
    BindText(Q.ParamByName('n2'), Trim(AName));
    Q.Open;
    var LastSite: string:= '';
    while not Q.Eof do
    begin
      var Site: string:= Format('%s:%d:%d', [Q.Fields[0].AsString, Q.Fields[1].AsInteger, Q.Fields[2].AsInteger]);
      if Site = LastSite then
      begin
        Q.Next;
        Continue;
      end;
      LastSite:= Site;
      var R: TReceiverCallerRow;
      R.FullPath         := Q.Fields[0].AsString ;
      R.Line             := Q.Fields[1].AsInteger;
      R.Col              := Q.Fields[2].AsInteger;
      R.CallerQName      := Q.Fields[3].AsString ;
      if R.CallerQName = '' then R.CallerQName:= '(unit level)';
      R.TargetQName      := Q.Fields[4].AsString ;
      R.Confidence       := Q.Fields[5].AsString ;
      R.ReceiverType     := Q.Fields[6].AsString ;
      R.ReceiverTypeQName:= Q.Fields[7].AsString ;
      R.ReceiverText     := Q.Fields[8].AsString ;
      { No typed symbol: refs.receiver_type_text names the type when it is ONE leaf type name; a
        '<Type>.<seg>' value is a chain typed only part way, so it says nothing about the receiver. }
      var TypeText: string:= Q.Fields[9].AsString;
      if (R.ReceiverType = '') and (TypeText <> '') and not TypeText.Contains('.') then R.ReceiverType:= TypeText;
      if (R.ReceiverType = '') and (R.ReceiverTypeQName = '') then Inc(ATally.Untyped)
      else if not ReceiverTypeMatches(AMask, R.ReceiverType, R.ReceiverTypeQName) then Inc(ATally.OtherType)
      else Result:= Result + [R];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ Pull the call site's OWN line out of the indexed context blob.
  FindCallersByNameWithContext formats each line as '%5d: %s', so after Trim the
  wanted line starts with '<StartLine>:'. Reading the file again here instead
  would be a second source of truth and would disagree with the index whenever
  the file has moved on. }
function CodeLineFromContext(const AContextText: string; ALine: Integer): string;
var
  Lines  : TArray<string>;
  L      : string        ;
  Trimmed: string        ;
  Prefix : string        ;
begin
  Result:= '';
  if (AContextText = '') or (ALine <= 0) then Exit;
  Prefix:= IntToStr(ALine) + ':';
  Lines := AContextText.Split([#10]);
  for L in Lines do
  begin
    Trimmed:= Trim(L);
    if Pos(Prefix, Trimmed) = 1 then Exit(Trim(Copy(Trimmed, Length(Prefix) + 1, MaxInt)));  // dl:ok pos-for-contains@b7ea -- needle is a variable that may be empty (Pos(empty)=0 but StartsWith(empty)=True); not equivalent, kept -- SLZ-S10 2026-11-22
  end;
end;

procedure TResolutionTally.Add(const AKind: string);
begin
  if AKind = RESOLUTION_EXACT then Inc(Exact)
  else if AKind = RESOLUTION_AMBIGUOUS then Inc(Ambiguous)
  else if AKind = RESOLUTION_EXTERNAL then Inc(External)
  else if AKind = RESOLUTION_NAME_ONLY then Inc(NameOnly);
end; // procedure

function TResolutionTally.ToText: string;
  procedure Part(ACount: Integer; const ALabel: string);
  begin
    if ACount = 0 then Exit;
    if Result <> '' then Result:= Result + ', ';
    Result:= Result + Format('%d %s', [ACount, ALabel]);
  end;
begin
  Result:= '';
  Part(Exact    , RESOLUTION_EXACT    );
  Part(Ambiguous, RESOLUTION_AMBIGUOUS);
  Part(External , RESOLUTION_EXTERNAL );
  Part(NameOnly , RESOLUTION_NAME_ONLY);
end; // function

function ResolutionOfConfidence(const AConfidence: string): string;
begin
  if SameText(AConfidence, 'ambiguous') then Result:= RESOLUTION_AMBIGUOUS
  else if SameText(AConfidence, 'callback') then Result:= RESOLUTION_NAME_ONLY
  else Result:= RESOLUTION_EXACT;
end; // function


{ One TResolvedCaller -> one row, the shape both arms of ResolvedCallersForName
  and DispatchCallersOf emit. }
function RowOfCaller(const AStore: ISymbolStore; const ARC: TResolvedCaller; const ATargetQName: string): TQueryCallerRow;
begin
  Result:= Default(TQueryCallerRow);
  Result.CallerQName := ARC.EnclosingQName;
  Result.FilePath    := ARC.Location      ;  { file name only, by contract }
  Result.FullPath    := ARC.FullPath      ;  { ...and the openable one beside it }
  Result.CallSiteLine:= ARC.CallSiteLine  ;
  Result.CallSiteCol := ARC.CallSiteCol   ;
  Result.Confidence  := ARC.Confidence    ;
  Result.Resolution  := ResolutionOfConfidence(ARC.Confidence);
  Result.Mode        := ARC.Mode          ;
  Result.TargetQName := ATargetQName      ;
  Result.EdgeKind    := ARC.EdgeKind      ;  { 1.68: '' for a call }
  Result.ResolvedBy  := ARC.ResolvedBy    ;  { 2.2 LSPS7P: '' for a DL edge }
  Result.EnclosingSymbolId:= ARC.EnclosingSymbolId;
  { Line is the caller SYMBOL's own start line (routine-granular; the CLI's
    caller_line, omitted when the enclosing symbol is unknown). The site
    is CallSiteLine above. }
  if ARC.EnclosingSymbolId > 0 then
  begin
    Result.Line   := AStore.GetSymbolById(ARC.EnclosingSymbolId).StartLine;
    Result.HasLine:= True;
  end;
end;

function DispatchCallersOf(const AStore: ISymbolStore; AImplId: Int64): TQueryCallerRows;
const
  MAX_BASE_HOPS = 8;
var
  Todo    : TQueue<Int64>               ;
  Seen    : TDictionary<Int64, Boolean> ;
  Cur     : Int64                       ;
  Hops    : Integer                     ;
  ImplName: string                      ;
  Row     : TQueryCallerRow             ;
  First   : Integer                     ;
begin
  SetLength(Result, 0);
  if AStore = nil then Exit;
  ImplName:= AStore.GetSymbolById(AImplId).QualifiedName;
  Todo:= TQueue<Int64>.Create;
  Seen:= TDictionary<Int64, Boolean>.Create;
  try
    Todo.Enqueue(AImplId);
    Seen.Add(AImplId, True);
    Hops:= 0;
    while (Todo.Count > 0) and (Hops < MAX_BASE_HOPS) do
    begin
      Inc(Hops);
      Cur:= Todo.Dequeue;
      for var Link in AStore.FindDispatchLinks(Cur, True) do
      begin
        if Seen.ContainsKey(Link.OtherId) then Continue;
        Seen.Add(Link.OtherId, True);
        Todo.Enqueue(Link.OtherId);
        if Link.Kind <> 'implements' then Continue;
        First:= Length(Result);
        for var RC in ResolvedCallsOnly(AStore.FindResolvedCallers(Link.OtherId)) do
        begin
          Row:= RowOfCaller(AStore, RC, ImplName);
          Row.Via    := Link.OtherQName;
          Row.ViaKind:= 'interface'    ;
          Row.ViaEdge:= Link.Confidence;
          SetLength(Result, Length(Result) + 1);  // dl:ok setlength-in-loop@ccdf -- result sets are small (callers of one symbol); growth by one is immaterial -- SLZ-S10 2026-11-22
          Result[High(Result)]:= Row;
        end;
        if Length(Result) > First then Result[First].ViaCount:= Length(Result) - First;
      end; // for Link
    end; // while
  finally
    Seen.Free;
    Todo.Free;
  end; // try
end; // function

{ 1.68 READ168 (GitHub #24): the EdgeKind of the ADDRESS row at APath:ALine, removed from ARows so
  the caller appends only the address sites the by-name callback loop did not list; '' when none. }
function TakeAddressRow(var ARows: TQueryCallerRows; const APath: string; ALine: Integer): string;
begin
  Result:= '';
  for var I:= 0 to High(ARows) do
    if SameText(ARows[I].FullPath, APath) and (ARows[I].CallSiteLine = ALine) then
    begin
      Result:= ARows[I].EdgeKind;
      Delete(ARows, I, 1);
      Exit;
    end;
end;

function ResolvedCallersForName(const AStore: ISymbolStore; const AName: string; AWithDispatch: Boolean): TQueryCallerRows;var
  Targets     : TArray<TSymbol>;
  Row         : TQueryCallerRow;
  NameIsRoutine: Boolean       ;
  AddressRows : TQueryCallerRows; { 1.68: rows of ADDRESS edges, reported as callback reaches }
begin
  SetLength(Result, 0);
  AddressRows:= nil;
  if (AStore = nil) or (Trim(AName) = '') then Exit;

  Targets:= AStore.FindSymbolsByExactName(AName);

  for var T in Targets do
  begin
    var RCallers:= AStore.FindResolvedCallers(T.Id);
    var First: Boolean:= True;
    for var RC in RCallers do
    begin
      { 1.68 READ168 (GitHub #24): an ADDRESS edge is not a call -- it is reported below as the
        [callback] reach it was before 1.68 (same row, same place), marked "edge": "address". }
      if RC.EdgeKind <> '' then
      begin
        AddressRows:= AddressRows + [RowOfCaller(AStore, RC, AName)];
        Continue;
      end;
      Row:= RowOfCaller(AStore, RC, T.QualifiedName);
      Row.FirstOfTarget:= First;
      First:= False;
      SetLength(Result, Length(Result) + 1);  // dl:ok setlength-in-loop@ccdf -- result sets are small (callers of one symbol); growth by one is immaterial -- SLZ-S10 2026-11-22
      Result[High(Result)]:= Row;
    end; // for RC
    { RB-5 P1: then the sites that reach T only through its interface. A target
      with no direct caller still needs its header, so the first via row takes
      FirstOfTarget when nothing direct came first. }
    if AWithDispatch and (T.Kind in [skProcedure, skFunction, skMethod]) then
      for var VR in DispatchCallersOf(AStore, T.Id) do
      begin
        Row:= VR;
        Row.FirstOfTarget:= First;
        First:= False;
        SetLength(Result, Length(Result) + 1);  // dl:ok setlength-in-loop@ccdf -- result sets are small (callers of one symbol); growth by one is immaterial -- SLZ-S10 2026-11-22
        Result[High(Result)]:= Row;
      end;
  end; // for T

  { Callback reaches -- only when the name denotes a ROUTINE. A 'read' of a
    variable that merely shares a class's or field's name is not a callback. }
  NameIsRoutine:= False;
  for var T in Targets do
    if T.Kind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor] then
    begin
      NameIsRoutine:= True;
      Break;
    end;
  if not NameIsRoutine then Exit;

  var CallSites: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  { 2026-09-23 (resolver 1.7.0-alpha): a PARENLESS call in an expression is a
    'read' ref that now owns a call_edges row, so it is already listed above as
    a resolved caller. Its line is recorded here so the callback loop does not
    list the same site a second time. Keyed by path, because a resolved row
    carries the path and not the file id. }
  var ResolvedSites: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var R in Result do
      if (R.Mode = '') and (R.CallSiteLine > 0) then
        ResolvedSites.AddOrSetValue(Format('%s:%d', [LowerCase(R.FullPath), R.CallSiteLine]), True);
    var AllRefs:= AStore.FindCallersByName(AName);
    for var PosRef in AllRefs do
      if (PosRef.Kind = 'call') or (PosRef.Kind = 'member-access') then
        CallSites.AddOrSetValue(Format('%d:%d', [PosRef.FileId, PosRef.StartLine]), True);

    for var CbRef in AllRefs do
    begin
      if CbRef.Kind <> 'read' then Continue;
      if CallSites.ContainsKey(Format('%d:%d', [CbRef.FileId, CbRef.StartLine])) then Continue;
      { A read of a same-named local or parameter of the enclosing routine reads
        THAT, not the routine -- the rule DropRefsThatCannotBeCallers applies to
        the name path. `if Run > 0` in a routine with a local Run was listed as a
        callback reach of every routine named Run. }
      if CbRef.EnclosingSymbolId > 0 then
      begin
        var Shadow: TSymbol:= AStore.FindChildSymbolByName(CbRef.EnclosingSymbolId, CbRef.NameText);
        if (Shadow.Id > 0) and (Shadow.Kind in [skLocalVar, skParam, skVarDecl, skConstDecl]) then Continue;
      end;

      var CbWhere: string:= AStore.GetFilePath(CbRef.FileId);
      if ResolvedSites.ContainsKey(Format('%s:%d', [LowerCase(CbWhere), CbRef.StartLine])) then Continue;
      var CbWho  : string:= '';
      var CbDecl : Integer:= 0;
      if CbRef.EnclosingSymbolId > 0 then
      begin
        var CbSym: TSymbol:= AStore.GetSymbolById(CbRef.EnclosingSymbolId);
        CbWho := CbSym.QualifiedName;
        CbDecl:= CbSym.StartLine;
      end;
      if CbWho = '' then CbWho:= '(unit level)';

      Row:= Default(TQueryCallerRow);
      Row.CallerQName := CbWho                    ;
      Row.FilePath    := ExtractFileName(CbWhere) ;
      Row.FullPath    := CbWhere                  ;
      { Same two lines as a resolved row: Line = the caller's declaration,
        CallSiteLine = the site. Before C1 this row put the SITE in Line, which
        is what made `line` mean two things across arms. }
      Row.Line        := CbDecl                   ;
      Row.CallSiteLine:= CbRef.StartLine          ;
      Row.HasLine     := CbDecl > 0               ;
      Row.Confidence := 'callback'               ;
      Row.Resolution := RESOLUTION_NAME_ONLY     ;
      Row.TargetQName:= AName                    ;
      Row.EdgeKind   := TakeAddressRow(AddressRows, CbWhere, CbRef.StartLine);
      SetLength(Result, Length(Result) + 1);  // dl:ok setlength-in-loop@ccdf -- result sets are small (callers of one symbol); growth by one is immaterial -- SLZ-S10 2026-11-22
      Result[High(Result)]:= Row;
    end; // for CbRef
    { 1.68: an ADDRESS site the by-name loop above did not list (a member access, pO.Tick) is a
      callback reach as well -- same shape, marked. }
    for var AR in AddressRows do
    begin
      Row:= AR;
      Row.Confidence:= 'callback';
      Row.Resolution:= RESOLUTION_NAME_ONLY;
      SetLength(Result, Length(Result) + 1);  // dl:ok setlength-in-loop@ccdf -- result sets are small (callers of one symbol); growth by one is immaterial
      Result[High(Result)]:= Row;
    end;
  finally
    ResolvedSites.Free;
    CallSites.Free;
  end; // try
end; // function

const
  { 2.6 CALLSONLY26: what --calls-only leaves out -- a .dfm event binding (refs.kind) and a [callback] row }
  KIND_EVENT_BINDING = 'event-binding';
  CONF_CALLBACK_ROW  = 'callback';

function CallRefsOnly(const ARefs: TArray<TReference>; AApply: Boolean): TArray<TReference>;  // dl:ok boolean-flag-parameter@5810 -- REVIEWED 2026-12-24 CALLSONLY26: the verb's --calls-only switch passed through, as CallEdgesOnly / ResolvedCallsOnly
begin
  if not AApply then Exit(ARefs);
  Result:= nil;
  for var R: TReference in ARefs do
    if (R.EdgeKind = '') and not SameText(R.Kind, KIND_EVENT_BINDING) then Result:= Result + [R];
end;

function CallRowsOnly(const ARows: TQueryCallerRows; AApply: Boolean): TQueryCallerRows;  // dl:ok boolean-flag-parameter@2716 -- REVIEWED 2026-12-24 CALLSONLY26: the verb's --calls-only switch passed through, as CallRefsOnly
begin
  if not AApply then Exit(ARows);
  Result:= nil;
  for var Row: TQueryCallerRow in ARows do
    if Row.Confidence <> CONF_CALLBACK_ROW then Result:= Result + [Row];
end;

function NameCallersForName(const AStore: ISymbolStore; const AName: string; AContextLines: Integer): TQueryCallerRows;
var
  Refs: TArray<TReference>;
  Row : TQueryCallerRow   ;
  i   : Integer           ;
begin
  SetLength(Result, 0);
  if (AStore = nil) or (Trim(AName) = '') then Exit;

  Refs:= if AContextLines < 1 then AStore.FindCallersByName(AName) else AStore.FindCallersByNameWithContext(AName, AContextLines);
  SetLength(Result, Length(Refs));
  var LastFile: Int64:= 0; { the rows of a file follow each other: its path is asked for once }
  var LastPath: string:= '';
  for i:= Low(Refs) to High(Refs) do
  begin
    Row:= Default(TQueryCallerRow);
    Row.CallerQName:= '';
    if (i = 0) or (Refs[i].FileId <> LastFile) then
    begin
      LastFile:= Refs[i].FileId;
      LastPath:= AStore.GetFilePath(LastFile);
    end;
    Row.FilePath   := LastPath;
    Row.FullPath   := Row.FilePath;
    Row.Line       := Refs[i].StartLine;
    Row.CallSiteLine:= Refs[i].StartLine;
    Row.HasLine    := Refs[i].StartLine > 0;
    Row.Confidence := '';
    Row.Resolution := Refs[i].Resolution;
    { D08 / D10 (owner ruling 2026-11-08): a site bound to an event property fires it
      (`event`); one bound to a compiler intrinsic calls no user routine (`built-in`). }
    if Refs[i].ExternalKind = EXTERNAL_KIND_INDIRECT then Row.Mode:= CALLER_MODE_EVENT
    else if Refs[i].ExternalKind = EXTERNAL_KIND_INTRINSIC then Row.Mode:= CALLER_MODE_BUILT_IN;
    Row.TargetQName:= '';
    Row.CodeText   := CodeLineFromContext(Refs[i].ContextText, Refs[i].StartLine);
    Row.EnclosingSymbolId:= Refs[i].EnclosingSymbolId;
    Result[i]:= Row;
  end;
end; // function

{ The path and the line a row opens. }
function RowPathOf(const pRow: TQueryCallerRow): string;
begin
  Result:= if pRow.FullPath <> '' then pRow.FullPath else pRow.FilePath;
end;

function RowLineOf(const pRow: TQueryCallerRow): Integer;
begin
  Result:= if pRow.CallSiteLine > 0 then pRow.CallSiteLine else if pRow.HasLine then pRow.Line else 0;
end;

{ One site for both kinds of rows: file name and line, as SameCallSite of the plugin compares them. }
function SiteKeyOf(const pRow: TQueryCallerRow): string;
begin
  Result:= LowerCase(ExtractFileName(RowPathOf(pRow))) + '|' + IntToStr(RowLineOf(pRow));
end;

type
  { Source lines by path and number; keeps the file it read last. }
  TSiteLines = class
  strict private
    FPath : string        ;
    FLines: TArray<string>;
  public
    { The CodeText of a row, or the trimmed line it stands on; empty when the file cannot be read. }
    function TextOf(const pRow: TQueryCallerRow): string;
  end;

function TSiteLines.TextOf(const pRow: TQueryCallerRow): string;
begin
  if pRow.CodeText <> '' then Exit(pRow.CodeText);
  if RowPathOf(pRow) <> FPath then
  begin
    FPath := RowPathOf(pRow);
    FLines:= if TFile.Exists(FPath) then ReadSourceFileLines(FPath) else nil;
  end;
  var Line: Integer:= RowLineOf(pRow);
  Result:= if (Line > 0) and (Line <= Length(FLines)) then Trim(FLines[Line - 1]) else '';
end;

procedure FillCodeText(var pRows: TQueryCallerRows);
begin
  var Source: TSiteLines:= TSiteLines.Create;
  try
    for var I: Integer:= 0 to High(pRows) do pRows[I].CodeText:= Source.TextOf(pRows[I]);
  finally
    Source.Free;
  end;
end;

{ The first BUNDLE_MAX_CALLERS different sites that pWanted takes. }
function FirstSites(const pRows: TQueryCallerRows; const pWanted: TFunc<TQueryCallerRow, Boolean>): TQueryCallerRows;
begin
  Result:= nil;
  var Seen: THashSet<string>:= THashSet<string>.Create;
  try
    for var R: TQueryCallerRow in pRows do
    begin
      if Length(Result) = BUNDLE_MAX_CALLERS then Break;
      if (RowPathOf(R) <> '') and pWanted(R) and Seen.Add(LowerCase(RowPathOf(R)) + '|' + IntToStr(RowLineOf(R))) then
        Result:= Result + [R];
    end;
  finally
    Seen.Free;
  end;
end;

{ pFirst, then the rows of pAll at other sites that pWanted takes, BUNDLE_MAX_CALLERS at most. }
function FilledUp(const pFirst, pAll: TQueryCallerRows; const pWanted: TFunc<TQueryCallerRow, Boolean>): TQueryCallerRows;
begin
  var Taken: THashSet<string>:= THashSet<string>.Create;
  try
    for var R: TQueryCallerRow in pFirst do Taken.Add(SiteKeyOf(R));
    Result:= pFirst + FirstSites(pAll, function(pRow: TQueryCallerRow): Boolean begin Result:= pWanted(pRow) and not Taken.Contains(SiteKeyOf(pRow)); end);
    if Length(Result) > BUNDLE_MAX_CALLERS then SetLength(Result, BUNDLE_MAX_CALLERS);
  finally
    Taken.Free;
  end;
end;

{ 'Class.Member' of a qualified name; a name with one dot or none stays whole. }
function ClassMemberOf(const pQName: string): string;
begin
  var Parts: TArray<string>:= pQName.Split(['.']);
  Result:= if Length(Parts) > 2 then Parts[High(Parts) - 1] + '.' + Parts[High(Parts)] else pQName;
end;

function CutBundleCallers(const pTargetQName: string; var pResolved, pNames: TQueryCallerRows): Boolean;
begin
  Result:= (Length(pResolved) > BUNDLE_MAX_CALLERS) or (Length(pNames) > BUNDLE_MAX_CALLERS);
  if not Result then Exit;
  var Qualified: string:= ClassMemberOf(Trim(pTargetQName));
  var All      : TFunc<TQueryCallerRow, Boolean>:= function(pRow: TQueryCallerRow): Boolean begin Result:= True; end;
  var AllBound : TQueryCallerRows:= pResolved;
  var AllNames : TQueryCallerRows:= pNames;
  var Mine     : THashSet<string>:= THashSet<string>.Create;
  var Sent     : THashSet<string>:= THashSet<string>.Create;
  var Source   : TSiteLines      := TSiteLines.Create;
  try
    for var R: TQueryCallerRow in pResolved do
      if (pTargetQName <> '') and SameText(R.TargetQName, Trim(pTargetQName)) then Mine.Add(SiteKeyOf(R));
    if Mine.Count = 0 then
    begin
      { no site is bound to the routine: the rows of the others only say that the resolver knows the name }
      var OfClass: TQueryCallerRows:= FirstSites(pNames,
        function(pRow: TQueryCallerRow): Boolean begin Result:= (Qualified <> '') and Source.TextOf(pRow).Contains(Qualified); end);
      pNames   := FilledUp(OfClass, AllNames, All);
      pResolved:= FirstSites(pResolved, All);
      Exit;
    end;
    pNames:= FirstSites(pNames, function(pRow: TQueryCallerRow): Boolean begin Result:= Mine.Contains(SiteKeyOf(pRow)); end);
    for var R: TQueryCallerRow in pNames do Sent.Add(SiteKeyOf(R));
    var NoNames: Boolean:= Sent.Count = 0;
    pResolved:= FirstSites(pResolved,
      function(pRow: TQueryCallerRow): Boolean
      begin
        { each site once: the rows that stand for the name rows sent, or the first ones when no name row fits }
        Result:= SameText(pRow.TargetQName, Trim(pTargetQName)) and (NoNames or Sent.Contains(SiteKeyOf(pRow)));
        if Result and not NoNames then Sent.Remove(SiteKeyOf(pRow));
      end);
    { the card looks only at the rows above; the others keep the lists as full as they were for another reader }
    pNames   := FilledUp(pNames, AllNames, All);
    pResolved:= FilledUp(pResolved, AllBound, function(pRow: TQueryCallerRow): Boolean begin Result:= not SameText(pRow.TargetQName, Trim(pTargetQName)); end);
  finally
    Source.Free;
    Sent.Free;
    Mine.Free;
  end;
end;

{ USAGES-DOUBLE-COUNT (1.42). A QUALIFIED call `FHost.FeedHarvest(x)` stores two refs at ONE position:
  the 'call' and a 'member-access' (see CollapseRefsAtSameSite). `usages` buckets by kind, so the one
  call site was counted twice (calls + reads, or calls twice). Both rows stay in the store -- rename and
  --resolved read them -- so this is a READ-TIME screen: a member-access sharing file+line+col with a
  'call' is dropped from the usages list. Keyed on the column, so two calls on one line both survive.
  A member-access with no call beside it (a field/property read or write) is untouched. Order kept. }
function DropMemberAccessUnderCall(const ARefs: TArray<TReference>): TArray<TReference>;
var
  CallSites: TDictionary<string, Boolean>;
  R        : TReference;
begin
  Result:= nil;
  CallSites:= TDictionary<string, Boolean>.Create;
  try
    for R in ARefs do
      if SameText(R.Kind, 'call') then CallSites.AddOrSetValue(Format('%d:%d:%d', [R.FileId, R.StartLine, R.StartCol]), True);
    for R in ARefs do
      if not (SameText(R.Kind, 'member-access') and CallSites.ContainsKey(Format('%d:%d:%d', [R.FileId, R.StartLine, R.StartCol]))) then
        Result:= Result + [R];
  finally
    CallSites.Free;
  end;
end; // function

{ E-RENAME-RESIDUE (1.52, lane RENFACT): the implicit sites of a DEFAULT property among ADecls -- `Bag[0]`
  reads TBag.Items without naming it, so no name lookup finds it. The resolver bound each such subscript's
  index-access ref to the property; this keeps exactly those. Empty when no declaration is a property. }
function DefaultIndexRefsOf(const AStore: ISymbolStore; const ADecls: TArray<TSymbol>): TArray<TReference>;
begin
  Result:= nil;
  var AnyProp: Boolean:= False;
  for var D: TSymbol in ADecls do AnyProp:= AnyProp or (D.Kind = skProperty);
  if not AnyProp then Exit;
  for var R: TReference in AStore.FindCallersByName(REF_NAME_INDEX_ACCESS) do
    if SameText(R.Kind, REF_KIND_INDEX_ACCESS) and (R.SymbolId > 0) then
      for var D: TSymbol in ADecls do
        if R.SymbolId = D.Id then
        begin
          Result:= Result + [R];
          Break;
        end;
end; // function

function UsageRefsForName(const AStore: ISymbolStore; const AName: string; const ADecls: TArray<TSymbol>): TArray<TReference>;
var
  DotAt: Integer;
  Kept : TList<TReference>;
begin
  DotAt:= LastDelimiter('.', AName);
  if DotAt = 0 then Exit(DropMemberAccessUnderCall(AStore.FindCallersByName(AName)) + DefaultIndexRefsOf(AStore, ADecls));
  Kept:= TList<TReference>.Create;
  { 1.51.1 INC2 (B10): refs.id -> the declaration one host of its include binds it to, for a ref
    whose hosts differ (SymbolId 0 on the row). }
  var HostBound: TDictionary<Int64, Int64>:= TDictionary<Int64, Int64>.Create;
  try
    for var D in ADecls do
      for var RefId: Int64 in AStore.GetHostBoundRefIds(D.Id) do HostBound.AddOrSetValue(RefId, D.Id);
    for var R in AStore.FindCallersByName(Copy(AName, DotAt + 1, MaxInt)) do
    begin
      var HostDecl: Int64;
      if (R.SymbolId = 0) and HostBound.TryGetValue(R.Id, HostDecl) then
      begin
        var HR: TReference:= R;
        HR.SymbolId  := HostDecl;
        HR.Resolution:= RESOLUTION_EXACT;
        Kept.Add(HR);
        Continue;
      end;
      { 1.52 EXTGAPS (D7b): a project index holds no library declaration, so `usages --name
        Vcl.Forms.Application` found 0 while 261 refs carry that very external_target. A ref the
        resolver bound to the library name IS a usage of it. }
      if (R.SymbolId = 0) and SameText(R.ExternalTarget, AName) then
      begin
        Kept.Add(R);
        Continue;
      end;
      for var D in ADecls do
        if (R.SymbolId <> 0) and (R.SymbolId = D.Id) then
        begin
          Kept.Add(R);
          Break;
        end;
    end;
    Result:= DropMemberAccessUnderCall(Kept.ToArray) + DefaultIndexRefsOf(AStore, ADecls);
  finally
    HostBound.Free;
    Kept.Free;
  end;
end; // function

/// <summary>Private (1.42: callers go through UsageBucketIn). The `usages` bucket a reference belongs to.</summary>
/// <param name="ARef">A reference from UsageRefsForName.</param>
/// <returns>'reads' | 'writes' | 'calls' | 'types' | 'attributes' | 'events' |
/// 'raises' | 'handles'. A 'member-access' or (1.52) 'index-access' ref goes by its AccessMode
/// (refs.access_mode, else member_accesses.mode): 'read' -> 'reads'; 'write', (1.63) 'readwrite'
/// (Inc / Dec first argument) and 'var' (a var / out argument: a possible write) -> 'writes'; one with no
/// mode, and every unknown kind, stays in 'calls' as before. The exception facts
/// (1.36.0): raise / raise-expr / reraise -> 'raises', handle / handle-all ->
/// 'handles', so an exception class's raise and handler sites never inflate its
/// call count. Pinned by DLTester DLT.T4bs2.RaiseHandleRefs (E).</returns>
/// <remarks>Before 2026-10-19 the kind alone decided, so every qualified field
/// access (`AJob.Streaming`) was a CALL and `reads` read 0 for a field read
/// all over the plugin. Pinned by DLTester DLT.T4ds6.UsagesFieldAccess.</remarks>
function UsageBucketOf(const ARef: TReference): string;
begin
  if ARef.Kind      = 'read'          then Result:= 'reads'
  else if ARef.Kind = 'write'         then Result:= 'writes'
  else if ARef.Kind = REF_KIND_WRITE_THROUGH then Result:= 'writes'   { 1.52 EXTP H2 }
  else if ARef.Kind = 'type_use'      then Result:= 'types'
  else if ARef.Kind = 'attribute'     then Result:= 'attributes'
  else if ARef.Kind = 'event-binding' then Result:= 'events'
  else if (ARef.Kind = REF_KIND_RAISE) or (ARef.Kind = REF_KIND_RAISE_EXPR) or (ARef.Kind = REF_KIND_RERAISE) then Result:= 'raises'
  else if (ARef.Kind = REF_KIND_HANDLE) or (ARef.Kind = REF_KIND_HANDLE_ALL) then Result:= 'handles'
  else if ((ARef.Kind = 'member-access') or (ARef.Kind = REF_KIND_INDEX_ACCESS)) and
          ((ARef.AccessMode = 'read') or (ARef.AccessMode = ACCESS_MAYBE_BY_REFERENCE)) then Result:= 'reads'
  else if ((ARef.Kind = 'member-access') or (ARef.Kind = REF_KIND_INDEX_ACCESS)) and
          ((ARef.AccessMode = REF_ACCESS_WRITE) or (ARef.AccessMode = REF_ACCESS_READWRITE) or (ARef.AccessMode = REF_ACCESS_VAR)) then Result:= 'writes'
  else Result:= 'calls'; { call + anything else }
end; // function

function UsageBucketIn(const ARef: TReference; const ADecls: TArray<TSymbol>): string;
const
  TYPE_KINDS = [skClass, skInterface, skRecord, skEnum, skTypeAlias, skClassRef];
begin
  Result:= UsageBucketOf(ARef);
  if (Result <> 'calls') or (ARef.Kind <> REF_KIND_CALL) or (ARef.SymbolId <= 0) then Exit;
  for var D: TSymbol in ADecls do
    if (D.Id = ARef.SymbolId) and (D.Kind in TYPE_KINDS) then Exit('types');
end; // function

{ ITEM 1e -- `find-callers` stops calling a WRITE and a same-named LOCAL a caller.

  FindCallersByName is name-keyed and KIND-BLIND: it returns every ref carrying
  the name, of any kind. That is deliberate and must stay so -- it is SHARED by
  rename/refactor (which must rewrite every occurrence, writes included),
  `usages` (which GROUPS by kind and therefore needs the writes), the dead-code
  rules, the context bundler, and LSP/MCP references. The comment at
  DRagLint.Doc.Facts.pas:2580 already records that excluding rows inside the
  shared query breaks those callers, and screens locally instead. This does the
  same thing for the same reason: a POST-FILTER on the `find-callers` VERB, not
  a change to the store.

  MEASURED on the session-60 fixture, five shapes of the name `Ticks`:

    Consume(Ticks())  call   line 23  a real call        -> KEEP
    N := Ticks;       read   line 30  paren-less call    -> KEEP
    F := Ticks;       read   line 38  procedural VALUE   -> kept, see below
    Ticks := 7;       write  line 46  same-named local   -> DROP
    Consume(Ticks)    read   line 47  same-named local   -> DROP

  Two rules, and neither is a heuristic:

  * A WRITE is never a call. `Ticks := 7` assigns to something; it invokes
    nothing, whatever the name is. The kind alone settles it, with no resolution.
  * A READ whose enclosing routine DECLARES a local or parameter of that name is
    a read of THAT, not of the routine. Delphi scoping says the inner
    declaration wins. Answering "who calls X" with a reference to an unrelated
    local that merely shares the name is a worse failure than missing a caller.

  WHAT IS DELIBERATELY NOT FIXED HERE. `F := Ticks` takes a routine's ADDRESS --
  the shape of every VCL event wiring, `Button.OnClick := HandleClick`. It stays
  listed, because telling it apart from a paren-less call needs the reads bound
  to symbols scope-aware, which is the resolver batch (R1/R2) and an owner
  scheduling decision, not an afternoon. The guard asserts that shape SEPARATELY
  so this note is honest about what it does and does not cover.

  ONLY THE DIRECT ENCLOSING SCOPE is consulted. A nested routine reading an
  outer routine's local is not caught. That direction is safe: it leaves an
  over-report standing rather than removing a genuine call. }
function DropRefsThatCannotBeCallers(const AStore: ISymbolStore;
  const ARefs: TArray<TReference>): TArray<TReference>;
var
  R    : TReference;
  Child: TSymbol   ;
begin
  Result:= nil;
  if AStore = nil then Exit(ARefs);
  for R in ARefs do
  begin
    if SameText(R.Kind, 'write') then Continue;
    if SameText(R.Kind, 'read') and (R.EnclosingSymbolId > 0) then
    begin
      Child:= AStore.FindChildSymbolByName(R.EnclosingSymbolId, R.NameText);
      if (Child.Id > 0) and (Child.Kind in [skLocalVar, skParam, skVarDecl, skConstDecl]) then Continue;
    end;
    Result:= Result + [R];
  end;
end;

{ `find-callers` prints each CALL SITE once.

  THE DEFECT (INBOX-find-callers-duplicate-rows.md). `find-callers --name
  Migrate` printed 75 rows for 38 unique file:line:col on this repo's own index:
  38 refs of kind 'call' and 37 of kind 'member-access'.

  BOTH ROWS ARE CORRECT, WHICH IS THE WHOLE POINT. A QUALIFIED call `Obj.Run`
  emits one 'call' ref and one 'member-access' ref AT THE SAME POSITION; an
  UNQUALIFIED `Run` emits only the 'call'. That is why the doubling is 38/37 and
  not a clean 2x, and it is why the original note's "duplicates in the refs
  TABLE means an extractor defect" reading -- which would have billed a
  DRAGLINT_EXTRACTOR_VERSION bump and a ~5h15m re-parse of every database -- is
  wrong. Nothing is duplicated in the table. The refs are distinct, carry
  different kinds, and BOTH are load-bearing: `usages` groups by kind, rename
  must rewrite every occurrence, and ResolvedCallersForName reads the
  'call'-at-this-line fact to tell a callback reach from an ordinary member
  call.

  So this is a RENDERING fault in ONE verb -- the text form prints no kind, so
  two correct rows are indistinguishable to the reader. Hence a POST-FILTER
  here, for the same reason DropRefsThatCannotBeCallers above is one, and NOT a
  change to the shared store query.

  KEYED ON file+line+COL, NOT file+line. Two calls on one line is legal Pascal
  (`A.Run; B.Run;`) and they are two real sites at two columns; a line-keyed
  collapse would delete one, turning an over-report into an UNDER-report.
  DLTester DLT.T2e1.FindCallersNoDuplicateSites case 5 is the positive control for
  exactly that, and no ref in a 12,725-row sample of this index carries col 0,
  so a position identifies one token.

  The SURVIVING row is the highest-ranked kind at that position, so the one row
  a reader gets is the 'call' rather than the 'member-access'. Order is
  preserved: the winner keeps the slot the first ref at that position took. }
function CollapseRefsAtSameSite(const ARefs: TArray<TReference>): TArray<TReference>;
  function KindRank(const AKind: string): Integer;
  begin
    if SameText(AKind, 'call'         ) then Exit(3); // dl:ok magic-literal@ab99 -- a rank, ordered by these three lines
    if SameText(AKind, 'member-access') then Exit(2);
    if SameText(AKind, 'read'         ) then Exit(1);
    Result:= 0;
  end;
var
  Seen: TDictionary<string, Integer>;
  Key : string                      ;
  Idx : Integer                     ;
  R   : TReference                  ;
begin
  Result:= nil;
  Seen:= TDictionary<string, Integer>.Create;
  try
    for R in ARefs do
    begin
      Key:= Format('%d:%d:%d', [R.FileId, R.StartLine, R.StartCol]);
      if Seen.TryGetValue(Key, Idx) then
      begin
        if KindRank(R.Kind) > KindRank(Result[Idx].Kind) then Result[Idx]:= R;
        Continue;
      end;
      Result:= Result + [R];
      Seen.Add(Key, High(Result));
    end;
  finally
    Seen.Free;
  end; // try
end;

{ The read and write specifiers of a property declaration: the text after the
  type colon, up to the first semicolon, comments and array parameters removed.
  Only the first segment of `read FRec.Value` names a member of the class. }
procedure DeclaredAccessors(const ALines: TArray<string>; const AProp: TSymbol; out ARead, AWrite: string);
const
  COMMENTS = '\{[^}]*\}|\(\*.*?\*\)|//[^\r\n]*';
  ARRAY_PARAMS = '\[[^\]]*\]';
  ACCESSOR = '\b%s\s+([A-Za-z_]\w*)';
var
  Text: string;
begin
  ARead := '';
  AWrite:= '';
  if (AProp.StartLine < 1) or (AProp.EndLine > Length(ALines)) then Exit;
  for var I: Integer:= AProp.StartLine to AProp.EndLine do Text:= Text + ALines[I - 1] + sLineBreak;
  Text:= TRegEx.Replace(Text, COMMENTS, ' ', [roSingleLine]);
  Text:= TRegEx.Replace(Text, ARRAY_PARAMS, ' ');
  var ColonAt: Integer:= Pos(':', Text);
  if ColonAt = 0 then Exit;
  Text:= Copy(Text, ColonAt + 1, MaxInt);
  var SemiAt: Integer:= Pos(';', Text);
  if SemiAt > 0 then SetLength(Text, SemiAt - 1);
  var M: TMatch:= TRegEx.Match(Text, Format(ACCESSOR, ['read']), [roIgnoreCase]);
  if M.Success then ARead:= M.Groups[1].Value;
  M:= TRegEx.Match(Text, Format(ACCESSOR, ['write']), [roIgnoreCase]);
  if M.Success then AWrite:= M.Groups[1].Value;
end;

{ AName as a member of AProp's class; Id 0 and kind 'unresolved' when the class
  does not declare it, '' for no accessor at all. }
function AccessorSymbol(const AStore: ISymbolStore; const AProp: TSymbol; const AName: string; out AKind: string): TSymbol;
begin
  Result:= Default(TSymbol);
  AKind := '';
  if AName = '' then Exit;
  Result:= AStore.FindChildSymbolByName(AProp.ParentId, AName);
  AKind:= if Result.Id <= 0 then 'unresolved' else if Result.Kind in [skFunction, skProcedure, skMethod] then 'method' else 'field';
end;

function ReadLinesOrNothing(const APath: string): TArray<string>;
begin
  Result:= nil;
  try
    if TFile.Exists(APath) then Result:= TSourceFile.ReadAllLines(APath);
  except
    on E: EInOutError do Result:= nil; { the bound sites stand without the accessor names }
    on E: EEncodingError do Result:= nil;
  end;
end;

type
  { How a site that the index stores as a read really uses its target, as far as the
    source text and the resolved call say. }
  TArgUse = (auNone, auIncDec, auVarArg, auOutArg);

const
  ARG_SCAN_LINES = 12;
  ARG_LABELS: array[TArgUse] of string = ('', 'inc-dec', 'var-arg', 'out-arg');

function IsIdentChar(AChar: Char): Boolean;
begin
  Result:= CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

{ The character at a 1-based position; a blank outside the text, so column 0 acts
  as the line break. }
function CharAtPos(const ALines: TArray<string>; ALine, ACol: Integer): Char;
begin
  Result:= ' ';
  if InRange(ALine, 1, Length(ALines)) and InRange(ACol, 1, Length(ALines[ALine - 1])) then
    Result:= ALines[ALine - 1][ACol];
end;

{ One character back; column 0 stands for the line break. False at AFloorLine. }
function StepBack(const ALines: TArray<string>; var ALine, ACol: Integer; AFloorLine: Integer): Boolean;
begin
  Dec(ACol);
  if ACol < 0 then
  begin
    Dec(ALine);
    if (ALine < AFloorLine) or (ALine < 1) then Exit(False);
    ACol:= Length(ALines[ALine - 1]);
  end;
  Result:= True;
end;

{ Past blanks, backward. False at the floor. }
function SkipBlanksBack(const ALines: TArray<string>; var ALine, ACol: Integer; AFloorLine: Integer): Boolean;
begin
  Result:= True;
  while Result and CharInSet(CharAtPos(ALines, ALine, ACol), [' ', #9]) do
    Result:= StepBack(ALines, ALine, ACol, AFloorLine);
end;

{ Past an identifier, backward. False at the floor. }
function SkipIdentBack(const ALines: TArray<string>; var ALine, ACol: Integer; AFloorLine: Integer): Boolean;
begin
  Result:= True;
  while Result and IsIdentChar(CharAtPos(ALines, ALine, ACol)) do
    Result:= StepBack(ALines, ALine, ACol, AFloorLine);
end;

{ Does the next significant character after (ALine, AFromCol) end an argument? }
function ArgumentEndsAt(const ALines: TArray<string>; ALine, AFromCol: Integer): Boolean;
begin
  var NextLine: Integer:= ALine;
  var NextCol : Integer:= AFromCol;
  while (NextLine <= Length(ALines)) and (NextLine - ALine <= ARG_SCAN_LINES) do
  begin
    var Line: string:= ALines[NextLine - 1];
    while (NextCol <= Length(Line)) and CharInSet(Line[NextCol], [' ', #9]) do Inc(NextCol);
    if NextCol <= Length(Line) then Exit(CharInSet(Line[NextCol], [',', ')']));
    Inc(NextLine);
    NextCol:= 1;
  end;
  Result:= False;
end;

{ Backward past blanks and a `Receiver.` chain, stopping on the delimiter. }
function SkipReceiverBack(const ALines: TArray<string>; var ALine, ACol: Integer; AFloorLine: Integer): Boolean;
begin
  Result:= SkipBlanksBack(ALines, ALine, ACol, AFloorLine);
  while Result and (CharAtPos(ALines, ALine, ACol) = '.') do
    Result:= StepBack(ALines, ALine, ACol, AFloorLine) and SkipBlanksBack(ALines, ALine, ACol, AFloorLine)
      and IsIdentChar(CharAtPos(ALines, ALine, ACol)) and SkipIdentBack(ALines, ALine, ACol, AFloorLine)
      and SkipBlanksBack(ALines, ALine, ACol, AFloorLine);
end;

{ From a closing quote at ACol to its opening quote, on the same line. }
function SkipStringBack(const ALines: TArray<string>; ALine: Integer; var ACol: Integer): Boolean;
begin
  var QuoteAt: Integer:= ACol - 1;
  while (QuoteAt >= 1) and (ALines[ALine - 1][QuoteAt] <> '''') do Dec(QuoteAt);
  Result:= QuoteAt >= 1;
  if Result then ACol:= QuoteAt;
end;

{ Backward to the parenthesis that opens the argument list, counting the commas at
  depth 0. False on a `[` or `;` at depth 0, an open string, or at the floor. }
function WalkToOpenParen(const ALines: TArray<string>; var ALine, ACol: Integer; AFloorLine: Integer;
  var AArgIndex: Integer): Boolean;
begin
  var Depth: Integer:= 0;
  while True do
  begin
    var Ch: Char:= CharAtPos(ALines, ALine, ACol);
    case Ch of
      ')', ']': Inc(Depth);
      '(', '[':
        begin
          if Depth = 0 then Exit(Ch = '(');
          Dec(Depth);
        end;
      ',': if Depth = 0 then Inc(AArgIndex);
      ';': if Depth = 0 then Exit(False);
      '''': if not SkipStringBack(ALines, ALine, ACol) then Exit(False);
    end;
    if not StepBack(ALines, ALine, ACol, AFloorLine) then Exit(False);
  end;
end;

{ The identifier before the parenthesis at (ALine, ACol), unless it is a keyword (a
  grouping, not a call). }
function CalleeBefore(const ALines: TArray<string>; ALine, ACol, AFloorLine: Integer;
  out ACallee: string; out ACalleeLine, ACalleeCol: Integer): Boolean;
const
  NOT_CALLS: array[0..21] of string = ('if', 'while', 'until', 'and', 'or', 'not', 'in', 'of', 'then',
    'do', 'else', 'to', 'downto', 'case', 'with', 'xor', 'div', 'mod', 'shl', 'shr', 'is', 'as');
begin
  ACallee:= '';
  ACalleeLine:= 0;
  ACalleeCol:= 0;
  if not (StepBack(ALines, ALine, ACol, AFloorLine) and SkipBlanksBack(ALines, ALine, ACol, AFloorLine)) then Exit(False);
  if not IsIdentChar(CharAtPos(ALines, ALine, ACol)) then Exit(False);
  var LastCol: Integer:= ACol;
  if not SkipIdentBack(ALines, ALine, ACol, AFloorLine) then Exit(False);
  ACalleeLine:= ALine;
  ACalleeCol := ACol + 1;
  ACallee:= Copy(ALines[ALine - 1], ACalleeCol, LastCol - ACol);
  Result:= not MatchText(ACallee, NOT_CALLS);
end;

{ Is the identifier that starts at (ALine, ACol) a WHOLE argument of a call? That is:
  the next significant character is a comma or a closing parenthesis (so it is not
  followed by `.`, `[`, `^` or an operator), the characters before it, past any
  `Receiver.` prefix, are an opening parenthesis or a comma (so no `@`, no operator),
  and the parenthesis found by walking back is preceded by an identifier (so it is
  a call, not a grouping). Returns that identifier, where it starts, and the index of
  the argument. Strings are skipped; comments are not parsed. }
function LocateArgument(const ALines: TArray<string>; ALine, ACol: Integer;
  out ACallee: string; out ACalleeLine, ACalleeCol, AArgIndex: Integer): Boolean;
begin
  Result:= False;
  ACallee:= '';
  ACalleeLine:= 0;
  ACalleeCol:= 0;
  AArgIndex:= 0;
  if not InRange(ALine, 1, Length(ALines)) then Exit;
  var Text: string:= ALines[ALine - 1];
  if (not InRange(ACol, 1, Length(Text))) or (not IsIdentChar(Text[ACol])) then Exit;
  var EndCol: Integer:= ACol;
  while (EndCol <= Length(Text)) and IsIdentChar(Text[EndCol]) do Inc(EndCol);
  if not ArgumentEndsAt(ALines, ALine, EndCol) then Exit;
  var LowLine: Integer:= Max(ALine - ARG_SCAN_LINES, 1);
  var L: Integer:= ALine;
  var C: Integer:= ACol;
  if not (StepBack(ALines, L, C, LowLine) and SkipReceiverBack(ALines, L, C, LowLine)) then Exit;
  Result:= CharInSet(CharAtPos(ALines, L, C), ['(', ','])
    and WalkToOpenParen(ALines, L, C, LowLine, AArgIndex)
    and CalleeBefore(ALines, L, C, LowLine, ACallee, ACalleeLine, ACalleeCol);
end;

{ The mode word ('var' | 'out' | 'const' | '') of the AIndex-th parameter (0-based) in a
  routine signature `(A, B: T; var C: U)`. '' when the index is past the list. }
function ParamModeAt(const ASig: string; AIndex: Integer): string;
var
  Depth, GStart, Idx, Count, ColonAt: Integer;
  Group, Names, Mode: string;
begin
  Result:= '';
  var Open: Integer:= Pos('(', ASig);
  if Open = 0 then Exit;
  Depth:= 0;
  GStart:= Open + 1;
  Idx:= 0;
  for var I: Integer:= Open to Length(ASig) do
  begin
    var Ch: Char:= ASig[I];
    if CharInSet(Ch, ['(', '[', '<']) then Inc(Depth)
    else if CharInSet(Ch, [')', ']', '>']) then Dec(Depth);
    if not (((Ch = ';') and (Depth = 1)) or ((Ch = ')') and (Depth = 0))) then Continue;
    Group:= Trim(Copy(ASig, GStart, I - GStart));
    GStart:= I + 1;
    if Group <> '' then
    begin
      while Group.StartsWith('[') and Group.Contains(']') do Group:= Trim(Copy(Group, Pos(']', Group) + 1, MaxInt));
      Mode:= '';
      for var Word: string in ['var', 'out', 'const', 'in'] do
        if Group.StartsWith(Word + ' ', True) then
        begin
          Mode:= LowerCase(Word);
          Group:= Trim(Copy(Group, Length(Word) + 1, MaxInt));
          Break;
        end;
      ColonAt:= Pos(':', Group);
      Names:= if ColonAt > 0 then Copy(Group, 1, ColonAt - 1) else Group;
      Count:= 1;
      for var K: Integer:= 1 to Length(Names) do
        if Names[K] = ',' then Inc(Count);
      if AIndex < Idx + Count then Exit(Mode);
      Idx:= Idx + Count;
    end;
    if Depth = 0 then Break;
  end;
end;

type
  /// <summary>Decides, for a site the index stores as a read, whether the source makes
  /// it an Inc/Dec argument or an argument of a var / out parameter of a resolved call.</summary>
  /// <remarks>Caches source lines, name lookups and verdicts for one query. Not
  /// thread-safe; owned and freed by the caller.</remarks>
  TArgClassifier = class
  strict private
    FStore: ISymbolStore;
    FLines: TDictionary<string, TArray<string>>;
    FNamed: TDictionary<string, TArray<TReference>>;
    FPaths: TDictionary<Int64, string>;
    FEdges: TDictionary<Int64, TArray<TCallEdge>>;
    FUse  : TDictionary<string, TArgUse>;
    FThrough     : TDictionary<string, Boolean>; { the write-through sites of every name in FThroughNames }
    FThroughNames: TDictionary<string, Boolean>;
    function LinesOf(const APath: string): TArray<string>;
    function RefsNamed(const AName: string): TArray<TReference>;
    function PathOf(AFileId: Int64): string;
    function EdgesOf(AEnclosingId: Int64): TArray<TCallEdge>;
    function TargetOf(const ARC: TResolvedCaller; const ACallee: string; ALine, ACol: Integer): TSymbol;
  public
    constructor Create(const AStore: ISymbolStore);
    destructor Destroy; override;
    /// <summary>The argument use of one resolved site.</summary>
    /// <param name="ARC">A site with FullPath, CallSiteLine and CallSiteCol.</param>
    /// <returns>auNone when the site is no whole argument, the call is unresolved or
    /// ambiguous, the parameter is by value or const, or the source does not match.</returns>
    function Classify(const ARC: TResolvedCaller): TArgUse;
    /// <summary>The access of an argument the index stores as 'var' without having looked at the parameter.</summary>
    /// <param name="ARC">A site with FullPath, CallSiteLine and CallSiteCol.</param>
    /// <returns>'var', 'read' or ACCESS_MAYBE_BY_REFERENCE.</returns>
    function AccessOf(const ARC: TResolvedCaller): string;
    /// <summary>Is the site part of the receiver of a written member chain (`Edt` in `Edt.Binding.Field := X`)?</summary>
    /// <param name="ARC">A site with FullPath, CallSiteLine and CallSiteCol.</param>
    /// <param name="AName">The bare name the site mentions.</param>
    /// <returns>True when the index holds a write-through ref of that name at the same token.</returns>
    function IsWriteThrough(const ARC: TResolvedCaller; const AName: string): Boolean;
    /// <summary>Is the site a whole argument that an intrinsic or RTL routine changes (`SetLength(FItems, 3)`)?</summary>
    function IsIntrinsicWrite(const ARC: TResolvedCaller): Boolean;
  end;

{ One site as a dictionary key. }
function SiteKey(const APath: string; ALine, ACol: Integer): string;
begin
  Result:= Format('%s:%d:%d', [LowerCase(APath), ALine, ACol]);
end;

constructor TArgClassifier.Create(const AStore: ISymbolStore);
begin
  inherited Create;
  FStore:= AStore;
  FLines:= TDictionary<string, TArray<string>>.Create;
  FNamed:= TDictionary<string, TArray<TReference>>.Create;
  FPaths:= TDictionary<Int64, string>.Create;
  FEdges:= TDictionary<Int64, TArray<TCallEdge>>.Create;
  FUse  := TDictionary<string, TArgUse>.Create;
  FThrough     := TDictionary<string, Boolean>.Create;
  FThroughNames:= TDictionary<string, Boolean>.Create;
end;

destructor TArgClassifier.Destroy;
begin
  FThroughNames.Free;
  FThrough.Free;
  FUse.Free;
  FEdges.Free;
  FPaths.Free;
  FNamed.Free;
  FLines.Free;
  inherited Destroy;
end;

function TArgClassifier.LinesOf(const APath: string): TArray<string>;
begin
  var Key: string:= LowerCase(APath);
  if not FLines.TryGetValue(Key, Result) then
  begin
    Result:= ReadLinesOrNothing(APath);
    FLines.Add(Key, Result);
  end;
end;

function TArgClassifier.RefsNamed(const AName: string): TArray<TReference>;
begin
  var Key: string:= LowerCase(AName);
  if not FNamed.TryGetValue(Key, Result) then
  begin
    Result:= FStore.FindCallersByName(AName);
    FNamed.Add(Key, Result);
  end;
end;

function TArgClassifier.PathOf(AFileId: Int64): string;
begin
  if not FPaths.TryGetValue(AFileId, Result) then
  begin
    Result:= FStore.GetFilePath(AFileId);
    FPaths.Add(AFileId, Result);
  end;
end;

function TArgClassifier.EdgesOf(AEnclosingId: Int64): TArray<TCallEdge>;
begin
  if not FEdges.TryGetValue(AEnclosingId, Result) then
  begin
    Result:= CallEdgesOnly(FStore.GetCallEdgesFromSymbol(AEnclosingId)); { 1.68: argument modes are a call's }
    FEdges.Add(AEnclosingId, Result);
  end;
end;

function TArgClassifier.TargetOf(const ARC: TResolvedCaller; const ACallee: string; ALine, ACol: Integer): TSymbol;
begin
  Result:= Default(TSymbol);
  for var R: TReference in RefsNamed(ACallee) do
  begin
    if (R.StartLine <> ALine) or (R.StartCol <> ACol) then Continue;
    if not SameText(PathOf(R.FileId), ARC.FullPath) then Continue;
    if R.SymbolId > 0 then Exit(FStore.GetSymbolById(R.SymbolId));
    if ARC.EnclosingSymbolId > 0 then
      for var E: TCallEdge in EdgesOf(ARC.EnclosingSymbolId) do
        if (E.RefId = R.Id) and (E.TargetSymbolId > 0) and SameText(E.Confidence, 'certain') then
          Exit(FStore.GetSymbolById(E.TargetSymbolId));
  end;
end;

function TArgClassifier.Classify(const ARC: TResolvedCaller): TArgUse;
var
  Callee: string;
  CL, CC, Idx: Integer;
begin
  Result:= auNone;
  if (ARC.CallSiteLine < 1) or (ARC.CallSiteCol < 1) then Exit;
  var Key: string:= SiteKey(ARC.FullPath, ARC.CallSiteLine, ARC.CallSiteCol);
  if FUse.TryGetValue(Key, Result) then Exit;
  Result:= auNone;
  { 150-RS2 (2): the calls pass persisted the var / out use of a member_accesses row; read it
    first. A row without one (an identity-only local / parameter, a DB resolved before) falls
    through to the read-time classification below, so the answer is the same either way. }
  if SameText(ARC.ArgUse, ARG_LABELS[auVarArg]) then Result:= auVarArg
  else if SameText(ARC.ArgUse, ARG_LABELS[auOutArg]) then Result:= auOutArg;
  if Result <> auNone then
  begin
    FUse.Add(Key, Result);
    Exit;
  end;
  var Lines: TArray<string>:= LinesOf(ARC.FullPath);
  if (Length(Lines) > 0) and LocateArgument(Lines, ARC.CallSiteLine, ARC.CallSiteCol, Callee, CL, CC, Idx) then
  begin
    if (Idx = 0) and (SameText(Callee, 'Inc') or SameText(Callee, 'Dec')) then Result:= auIncDec
    else
    begin
      var Target: TSymbol:= TargetOf(ARC, Callee, CL, CC);
      if Target.Id > 0 then
      begin
        var Mode: string:= ParamModeAt(Target.Signature, Idx);
        if Mode = 'var' then Result:= auVarArg
        else if Mode = 'out' then Result:= auOutArg;
      end;
    end;
  end;
  FUse.Add(Key, Result);
end;

const
  { compiler intrinsics and RTL routines with var / out parameters, 'name:parameters'; * = all }
  BY_REFERENCE: TArray<string> = ['setlength:0', 'fillchar:0', 'freeandnil:0', 'new:0', 'dispose:0', 'delete:0', 'insert:1', 'str:1', 'val:12',
    'move:1', 'initialize:0', 'finalize:0', 'getmem:0', 'reallocmem:0', 'read:*', 'readln:*', 'setstring:0', 'uniquestring:0', 'decodedate:123',
    'decodetime:1234', 'decodedatetime:1234567', 'blockread:1', 'assignfile:0', 'assign:0', 'trystrtoint:1', 'trystrtofloat:1', 'supports:2',
    'interlockedincrement:0', 'interlockeddecrement:0', 'interlockedexchange:0', 'atomicincrement:0', 'atomicdecrement:0', 'atomicexchange:0'];
  { the intrinsics that change a set in place; kept apart: AccessOf answers 'var?' for them }
  BY_REFERENCE_SET: TArray<string> = ['include:0', 'exclude:0'];

{ Is argument AIdx of ACallee one of AKnown ('name:parameters')? AListed = the name is there at all. }
function TakenByReference(const AKnown: TArray<string>; const ACallee: string; AIdx: Integer; out AListed: Boolean): Boolean;
begin
  AListed:= False;
  Result:= False;
  for var Known: string in AKnown do
  begin
    var Parts: TArray<string>:= Known.Split([':']);
    if not SameText(Parts[0], ACallee) then Continue;
    AListed:= True;
    Exit((Parts[1] = '*') or Parts[1].Contains(AIdx.ToString));
  end;
end;

{ A site that is a whole argument the RTL changes. A call with a receiver (`List.Delete(FIndex)`) is a method of the
  same name, unless the receiver is the unit. }
function TArgClassifier.IsIntrinsicWrite(const ARC: TResolvedCaller): Boolean;
var
  Callee: string;
  CL, CC, Idx: Integer;
  Listed: Boolean;
begin
  Result:= False;
  var Lines: TArray<string>:= LinesOf(ARC.FullPath);
  if (Length(Lines) = 0) or not LocateArgument(Lines, ARC.CallSiteLine, ARC.CallSiteCol, Callee, CL, CC, Idx) then Exit;
  if not TakenByReference(BY_REFERENCE + BY_REFERENCE_SET, Callee, Idx, Listed) then Exit;
  var Before: string:= TrimRight(Copy(Lines[CL - 1], 1, CC - 1));
  if Before.EndsWith('.') and not (EndsText('System.', Before) or EndsText('SysUtils.', Before)) then Exit;
  Result:= TargetOf(ARC, Callee, CL, CC).Id = 0; { a routine of the project with that name: Classify saw its parameter }
end;

function TArgClassifier.AccessOf(const ARC: TResolvedCaller): string;
const
  { routines and casts that take every argument by value or const }
  BY_VALUE: TArray<string> = ['inttostr', 'inttohex', 'floattostr', 'floattostrf', 'formatfloat', 'currtostr', 'currtostrf', 'datetostr', 'timetostr',
    'datetimetostr', 'formatdatetime', 'strtoint', 'strtointdef', 'strtofloat', 'strtocurr', 'strtodate', 'strtotime', 'strtodatetime', 'booltostr',
    'vartostr', 'format', 'writeln', 'write', 'quotedstr', 'comparetext', 'comparestr', 'ansicomparetext', 'ansicomparestr', 'ansisametext',
    'ansiuppercase', 'ansilowercase', 'trimleft', 'trimright', 'round', 'trunc', 'int', 'frac', 'abs', 'sqr', 'sqrt', 'odd', 'pred', 'succ', 'max',
    'min', 'showmessage', 'messagedlg', 'fileexists', 'directoryexists', 'extractfilename', 'extractfilepath', 'extractfileext', 'extractfiledir',
    'expandfilename', 'includetrailingbackslash', 'includetrailingpathdelimiter', 'stringreplace', 'strpas', 'integer', 'cardinal', 'int64', 'word',
    'byte', 'longint', 'smallint', 'string', 'ansistring', 'widestring', 'pchar', 'char', 'double', 'extended', 'currency', 'boolean', 'pointer'];
var
  Callee: string;
  CL, CC, Idx: Integer;
  Listed: Boolean;
begin
  Result:= ACCESS_MAYBE_BY_REFERENCE;
  if Classify(ARC) <> auNone then Exit(REF_ACCESS_VAR);
  var Lines: TArray<string>:= LinesOf(ARC.FullPath);
  if (Length(Lines) = 0) or not LocateArgument(Lines, ARC.CallSiteLine, ARC.CallSiteCol, Callee, CL, CC, Idx) then Exit;
  if TargetOf(ARC, Callee, CL, CC).Id > 0 then Exit('read'); { Classify saw its parameter: by value or const }
  if MatchText(Callee, BY_VALUE) then Exit('read');
  if TakenByReference(BY_REFERENCE, Callee, Idx, Listed) then Result:= REF_ACCESS_VAR
  else if Listed then Result:= 'read';
end;

function TArgClassifier.IsWriteThrough(const ARC: TResolvedCaller; const AName: string): Boolean;
begin
  if FThroughNames.TryAdd(LowerCase(AName), True) then
    for var R: TReference in RefsNamed(AName) do
      if R.Kind = REF_KIND_WRITE_THROUGH then FThrough.AddOrSetValue(SiteKey(PathOf(R.FileId), R.StartLine, R.StartCol), True);
  Result:= FThrough.ContainsKey(SiteKey(ARC.FullPath, ARC.CallSiteLine, ARC.CallSiteCol));
end;

function WithArgumentUse(const AStore: ISymbolStore; const ARefs: TArray<TReference>; const ADecls: TArray<TSymbol>): TArray<TReference>;
const
  ROUTINES = [skFunction, skProcedure, skMethod, skConstructor, skDestructor];
begin
  Result:= Copy(ARefs);
  var AllKinds: TSymbolKindFilter:= [];
  for var D: TSymbol in ADecls do Include(AllKinds, D.Kind);
  var Args: TArgClassifier:= TArgClassifier.Create(AStore);
  try
    for var I: Integer:= 0 to High(Result) do
    begin
      if (Result[I].AccessMode <> REF_ACCESS_VAR) or not MatchText(Result[I].Kind, ['member-access', REF_KIND_INDEX_ACCESS]) then Continue;
      var Kinds: TSymbolKindFilter:= AllKinds;
      for var D: TSymbol in ADecls do
        if D.Id = Result[I].SymbolId then Kinds:= [D.Kind];
      if (Kinds <> []) and (Kinds <= ROUTINES) then Result[I].AccessMode:= ''
      else if Kinds = [skProperty] then Result[I].AccessMode:= 'read' { the compiler takes no property for a var parameter }
      else
      begin
        var Site: TResolvedCaller:= Default(TResolvedCaller);
        Site.FullPath:= AStore.GetFilePath(Result[I].FileId);
        Site.CallSiteLine:= Result[I].StartLine;
        Site.CallSiteCol := Result[I].StartCol;
        Site.EnclosingSymbolId:= Result[I].EnclosingSymbolId;
        Result[I].AccessMode:= Args.AccessOf(Site);
      end;
    end;
  finally
    Args.Free;
  end;
end;

{ The directions a site is listed under, given its argument use and its stored mode. }
function ModesForUse(AUse: TArgUse; const AMode: string): TArray<string>;
begin
  case AUse of
    auIncDec, auOutArg: Result:= ['write'];
    auVarArg          : Result:= ['read', 'write'];
  else Result:= [AMode];
  end;
end;

function MemberUsersForName(const AStore: ISymbolStore; const AName: string): TArray<TMemberUsers>;
const
  MODE_READ  = 'read' ;
  MODE_WRITE = 'write';
var
  Seen: TDictionary<string, Boolean>;
  Args: TArgClassifier;
  Cur : TMemberUsers;
  Through: TArray<TMemberUserRow>; { the write-through rows of Cur, listed after its direct writes }

  { Lists ARow in one direction of Cur, unless that direction has the line already. }
  procedure AddRow(const ARow: TMemberUserRow; const AMode: string);
  begin
    if not Seen.TryAdd(Format('%s:%d:%s', [LowerCase(ARow.FullPath), ARow.Line, AMode]), True) then Exit;
    if AMode = MODE_READ then Cur.Readers:= Cur.Readers + [ARow]
    else if AMode = MODE_WRITE then Cur.Writers:= Cur.Writers + [ARow]
    else Cur.Calls:= Cur.Calls + [ARow];
  end;

  { The resolved callers of ASymbolId into Cur. AForce is the direction of a row
    that has none (a call of an accessor method); AOnly keeps one direction. }
  procedure AddRows(ASymbolId: Int64; const AVia, AViaName, AForce, AOnly: string);
  begin
    var Leaf: string:= Copy(AViaName, LastDelimiter('.', AViaName) + 1, MaxInt);
    for var RC: TResolvedCaller in AStore.FindResolvedCallers(ASymbolId) do
    begin
      var Mode: string:= if RC.Mode <> '' then RC.Mode else AForce;
      { A stored read that is really an Inc/Dec or var/out argument: see MemberUsersForName.
        1.52 B42: a setter's view (AOnly = write) classifies it too, so `Inc(C.Count)` through a
        field-read property reaches the setter; a getter's view keeps the stored read as is. }
      var Use: TArgUse:= auNone;
      if ((AOnly = '') or (AOnly = MODE_WRITE)) and (RC.Mode = MODE_READ) then Use:= Args.Classify(RC);
      var Modes: TArray<string>:= ModesForUse(Use, Mode);
      var Row: TMemberUserRow:= Default(TMemberUserRow);
      Row.CallerQName:= RC.EnclosingQName;
      Row.FullPath   := RC.FullPath;
      Row.Line       := RC.CallSiteLine;
      Row.Via        := AVia;
      Row.ViaName    := AViaName;
      Row.Confidence := RC.Confidence;
      Row.Resolution := ResolutionOfConfidence(RC.Confidence);
      Row.Arg        := ARG_LABELS[Use];
      for var M: string in Modes do
        if (AOnly = '') or (M = AOnly) then AddRow(Row, M);
      { AOnly names an accessor's view of its property: a write THROUGH the property calls no setter. }
      if (AOnly = '') and Args.IsWriteThrough(RC, Leaf) then
      begin
        Row.Access:= REF_KIND_WRITE_THROUGH;
        Through:= Through + [Row];
      end;
    end;
  end;

  procedure AddAccessorRows(const AAccessor: TSymbol; const AKind, AMethodVia, AForce: string);
  begin
    if AKind = 'field' then AddRows(AAccessor.Id, 'field', AAccessor.QualifiedName, '', '')
    else if AKind = 'method' then AddRows(AAccessor.Id, AMethodVia, AAccessor.QualifiedName, AForce, '');
  end;

  procedure GatherProperty(const AProp: TSymbol; const ALines: TArray<string>);
  var
    RName, WName, RKind, WKind: string;
  begin
    DeclaredAccessors(ALines, AProp, RName, WName);
    var RSym: TSymbol:= AccessorSymbol(AStore, AProp, RName, RKind);
    var WSym: TSymbol:= AccessorSymbol(AStore, AProp, WName, WKind);
    Cur.ReadAccessor     := RName;
    Cur.ReadAccessorKind := RKind;
    Cur.WriteAccessor    := WName;
    Cur.WriteAccessorKind:= WKind;
    AddRows(AProp.Id, 'property', AProp.QualifiedName, '', '');
    AddAccessorRows(RSym, RKind, 'getter', MODE_READ);
    AddAccessorRows(WSym, WKind, 'setter', MODE_WRITE);
  end;

  { A field or method: the properties of its class it stands behind, then its own sites. }
  procedure GatherMember(const AMember: TSymbol; const ALines: TArray<string>);
  var
    RName, WName: string;
    Role: string;
  begin
    Role:= '';
    if AMember.ParentId > 0 then
      for var P: TSymbol in AStore.FindSymbolsByFile(Cur.FilePath) do
      begin
        if (P.Kind <> skProperty) or (P.ParentId <> AMember.ParentId) then Continue;
        DeclaredAccessors(ALines, P, RName, WName);
        var IsReader: Boolean:= SameText(RName, AMember.Name);
        var IsWriter: Boolean:= SameText(WName, AMember.Name);
        if not (IsReader or IsWriter) then Continue;
        Cur.BacksProperties:= Cur.BacksProperties + [P.QualifiedName];
        if AMember.Kind = skField then AddRows(P.Id, 'property', P.QualifiedName, '', '')
        else if IsReader then
        begin
          Role:= MODE_READ;
          AddRows(P.Id, 'property', P.QualifiedName, '', MODE_READ);
        end
        else
        begin
          Role:= MODE_WRITE;
          AddRows(P.Id, 'property', P.QualifiedName, '', MODE_WRITE);
        end;
      end;
    if Length(Cur.BacksProperties) = 0 then AddRows(AMember.Id, 'direct', AMember.QualifiedName, '', '')
    else if AMember.Kind = skField then AddRows(AMember.Id, 'field', AMember.QualifiedName, '', '')
    else if Role = MODE_READ then AddRows(AMember.Id, 'getter', AMember.QualifiedName, MODE_READ, '')
    else AddRows(AMember.Id, 'setter', AMember.QualifiedName, MODE_WRITE, '');
  end;

begin
  Result:= nil;
  if (AStore = nil) or (Trim(AName) = '') then Exit;
  Seen:= TDictionary<string, Boolean>.Create;
  Args:= TArgClassifier.Create(AStore);
  try
    for var T: TSymbol in AStore.FindSymbolsByExactName(AName) do
    begin
      Seen.Clear;
      Through:= nil;
      Cur:= Default(TMemberUsers);
      Cur.Target  := T;
      Cur.FilePath:= AStore.GetFilePath(T.FileId);
      var Lines: TArray<string>:= ReadLinesOrNothing(Cur.FilePath);
      if T.Kind = skProperty then GatherProperty(T, Lines)
      else GatherMember(T, Lines);
      for var Row: TMemberUserRow in Through do AddRow(Row, MODE_WRITE);
      Result:= Result + [Cur];
    end;
  finally
    Args.Free;
    Seen.Free;
  end; // try
end; // function

function UnboundUsersForName(const AStore: ISymbolStore; const AName: string): TUnboundUsers;
begin
  Result:= Default(TUnboundUsers);
  if (AStore = nil) or (Trim(AName) = '') or (LastDelimiter('.', AName) > 0) then Exit;
  for var R: TReference in WithArgumentUse(AStore, DropMemberAccessUnderCall(AStore.FindCallersByName(AName)), nil) do
  begin
    if R.SymbolId > 0 then Continue;
    var Bucket: string:= UsageBucketOf(R);
    if Bucket = 'reads' then Result.Reads:= Result.Reads + [R]
    else if Bucket = 'writes' then Result.Writes:= Result.Writes + [R]
    else if Bucket = 'calls' then Result.Other:= Result.Other + [R];
  end;
end; // function

type
  { IUseDirections over the private TArgClassifier (1.52 BK-USEEDGES). }
  TUseDirections = class(TInterfacedObject, IUseDirections)
  strict private
    FArgs: TArgClassifier;
  public
    constructor Create(const AStore: ISymbolStore);
    destructor Destroy; override;
    function ModesOf(const ARC: TResolvedCaller): TArray<string>;
    function ChangeModesOf(const ARow: TQueryCallerRow): TArray<string>;
  end;

constructor TUseDirections.Create(const AStore: ISymbolStore);
begin
  inherited Create;
  FArgs:= TArgClassifier.Create(AStore);
end;

destructor TUseDirections.Destroy;
begin
  FArgs.Free;
  inherited Destroy;
end;

function TUseDirections.ModesOf(const ARC: TResolvedCaller): TArray<string>;
begin
  var Use: TArgUse:= if SameText(ARC.Mode, 'read') then FArgs.Classify(ARC) else auNone;
  Result:= ModesForUse(Use, ARC.Mode);
end;

function TUseDirections.ChangeModesOf(const ARow: TQueryCallerRow): TArray<string>;
begin
  var Site: TResolvedCaller:= Default(TResolvedCaller);
  Site.Mode             := ARow.Mode;
  Site.FullPath         := ARow.FullPath;
  Site.CallSiteLine     := ARow.CallSiteLine;
  Site.CallSiteCol      := ARow.CallSiteCol;
  Site.EnclosingSymbolId:= ARow.EnclosingSymbolId;
  Result:= ModesOf(Site);
  if (Length(Result) = 1) and SameText(Result[0], 'read') and FArgs.IsIntrinsicWrite(Site) then Result:= ['write'];
end;

{ The open use-directions run: its thread (0 = none) and one classifier per store. The store is
  held, so its address cannot be reused by another store while the run is open. }
type
  TUseDirRun = record
    Thread: TThreadID;
    Stores: TArray<ISymbolStore>;
    Dirs  : TArray<IUseDirections>;
  end;

var
  GUseDirRun: TUseDirRun;

function NewUseDirections(const AStore: ISymbolStore): IUseDirections;
begin
  if (GUseDirRun.Thread = 0) or (GUseDirRun.Thread <> TThread.CurrentThread.ThreadID) then
    Exit(TUseDirections.Create(AStore));
  for var I: Integer:= 0 to High(GUseDirRun.Stores) do
    if GUseDirRun.Stores[I] = AStore then Exit(GUseDirRun.Dirs[I]);
  Result:= TUseDirections.Create(AStore);
  GUseDirRun.Stores:= GUseDirRun.Stores + [AStore];
  GUseDirRun.Dirs  := GUseDirRun.Dirs + [Result];
end;

procedure BeginUseDirectionsRun;
begin
  EndUseDirectionsRun;
  GUseDirRun.Thread:= TThread.CurrentThread.ThreadID;
end;

procedure EndUseDirectionsRun;
begin
  GUseDirRun:= Default(TUseDirRun);
end;

function SetterArgWriteEchoes(const AStore: ISymbolStore; const ASetter: TSymbol;
  const ADirs: IUseDirections; const ALinesOf: TFunc<string, TArray<string>>): TArray<TAccessorEchoUse>;
var
  RName, WName: string;
  Props: TArray<TSymbol>;
begin
  Result:= nil;
  if (AStore = nil) or (ADirs = nil) or (ASetter.ParentId <= 0) then Exit;
  Props:= nil;
  for var C: TSymbol in AStore.FindAllChildSymbols(ASetter.ParentId) do
    if (C.Kind = skProperty) and not SameText(C.PropAccess, 'ro') then Props:= Props + [C]; { a read-only property has no setter }
  if Props = nil then Exit;
  var Lines: TArray<string>:= ALinesOf(AStore.GetFilePath(ASetter.FileId));
  for var P: TSymbol in Props do
  begin
    DeclaredAccessors(Lines, P, RName, WName);
    if not SameText(WName, ASetter.Name) then Continue;
    for var RC: TResolvedCaller in AStore.FindResolvedCallers(P.Id) do
    begin
      if not SameText(RC.Mode, 'read') then Continue;
      if not TArray.Contains<string>(ADirs.ModesOf(RC), 'write') then Continue;
      var E: TAccessorEchoUse:= Default(TAccessorEchoUse);
      E.MemberSymbolId:= P.Id;
      E.MemberName    := P.Name;
      E.Caller        := RC;
      E.Caller.Mode   := 'write';
      Result:= Result + [E];
    end;
  end;
end;

end.
