unit DRagLint.LSP.Context;

{ The LSP feature registry: the seam every new LSP method plugs into.

  WHY IT EXISTS. Before S0 every method the server answered was one more
  `else if Method = '...'` in TLSPServer.Run and one more pair in
  HandleInitialize, all inside a 3,000-line unit. Each new method meant editing
  the same two hot spots of the same file, which is where parallel lanes collide.
  A feature unit now declares its methods and capabilities and registers itself
  from `initialization`; the server asks the registry and never names it.

  WHAT A FEATURE MAY TOUCH. Only ILspServerContext -- never TLSPServer -- so a
  feature unit does not use DRagLint.LSP.Server, and the server's private state
  (stores, the ephemeral index, the live-buffer overlay) stays behind one
  narrow, documented surface. }

interface

uses
  System.SysUtils
  , System.JSON
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.Linter
  ;

type
  /// <summary>What a registered LSP feature may ask of the running server:
  /// URI/path mapping, the open symbol stores, the server's own position
  /// resolution and the replies it would send, and the reply channel.</summary>
  /// <remarks>
  /// <para>Lines and columns are 0-BASED everywhere on this interface (the LSP
  /// convention). The stores are 1-based; converting is the server's job.</para>
  /// <para>Every JSON value returned is NEW and owned by the caller; every JSON
  /// value passed to Reply / Notify is CONSUMED.</para>
  /// <para>Not thread-safe: call only from inside TLspFeature.Handle, which runs
  /// on the server's message loop.</para>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.LSP.Context.pas), declaration (DRagLint.LSP.Feature.CallHierarchy.pas), DRagLint.LSP.Feature.CallHierarchy.Incoming (DRagLint.LSP.Feature.CallHierarchy.pas), DRagLint.LSP.Feature.CallHierarchy.NodesToJson (DRagLint.LSP.Feature.CallHierarchy.pas), DRagLint.LSP.Feature.CallHierarchy.Outgoing (DRagLint.LSP.Feature.CallHierarchy.pas) (+55 more)</para>
  /// <para>Used in units: DRagLint.LSP.Context, DRagLint.LSP.Feature.CallHierarchy, DRagLint.LSP.Feature.CallView, DRagLint.LSP.Feature.CodeLens, DRagLint.LSP.Feature.DocumentHighlight, DRagLint.LSP.Feature.DocumentSymbol, DRagLint.LSP.Feature.ExecuteCommand, DRagLint.LSP.Feature.FoldingRange, DRagLint.LSP.Feature.ImplDecl, DRagLint.LSP.Feature.InactiveRegions (+8 more)</para>
  /// <para>Implemented by: TLspCaptureContext, TLspServerContextAdapter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ILspServerContext = interface
    ['{6C2A0E51-3B7D-4F2A-9C1E-5D8B7A4F0E21}']
    /// <summary>Maps a `file:///` URI from the client to a local path.</summary>
    /// <param name="AUri">The URI as the client sent it.</param>
    /// <returns>The local path; '' for an empty URI.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Feature.CallHierarchy.Prepare (DRagLint.LSP.Feature.CallHierarchy.pas), DRagLint.LSP.Feature.CodeLens.TLspCodeLensFeature.Handle (DRagLint.LSP.Feature.CodeLens.pas), DRagLint.LSP.Feature.DocumentHighlight.TLspDocumentHighlightFeature.Handle (DRagLint.LSP.Feature.DocumentHighlight.pas), DRagLint.LSP.Feature.DocumentSymbol.TLspDocumentSymbolFeature.Handle (DRagLint.LSP.Feature.DocumentSymbol.pas), DRagLint.LSP.Feature.ExecuteCommand.TLspExecuteCommandFeature.Handle (DRagLint.LSP.Feature.ExecuteCommand.pas) (+8 more)</para>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.CallerCounts"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.Definition"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionFactsAt"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionLenses"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.FileToUri"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FileFromUri(const AUri: string): string;
    /// <summary>Maps a local path to the `file:///` URI form the server
    /// answers with.</summary>
    /// <param name="APath">A local path.</param>
    /// <returns>The URI.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Feature.ExecuteCommand.ShowCallers (DRagLint.LSP.Feature.ExecuteCommand.pas), DRagLint.LSP.Feature.ImplDecl.SymbolUri (DRagLint.LSP.Feature.ImplDecl.pas), DRagLint.LSP.Feature.Rename.BuildWorkspaceEdit (DRagLint.LSP.Feature.Rename.pas), DRagLint.LSP.HierarchyUtil.BuildHierarchyItem (DRagLint.LSP.HierarchyUtil.pas)</para>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.CallerCounts"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.Definition"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionFactsAt"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionLenses"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.FileFromUri"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FileToUri(const APath: string): string;
    /// <summary>The configured --db stores in command-line order; for a
    /// position in a file use StoresForFile, which prepends that file's own
    /// ephemeral index.</summary>
    /// <returns>A copy of the store list; may be empty. Never contains a loose
    /// file's cached index, whatever was hovered before.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Feature.ImplDecl.AddDescendantMethods (DRagLint.LSP.Feature.ImplDecl.pas), DRagLint.LSP.Feature.InactiveRegions.TLspInactiveRegionsFeature.Handle (DRagLint.LSP.Feature.InactiveRegions.pas), DRagLint.LSP.Feature.Ping.TPingFeature.Handle (DRagLint.LSP.Feature.Ping.pas), DRagLint.LSP.Feature.TypeDefinition.UniqueType (DRagLint.LSP.Feature.TypeDefinition.pas), DRagLint.LSP.HierarchyUtil.FindItemSymbol (DRagLint.LSP.HierarchyUtil.pas) (+1 more)</para>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.CallerCounts"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.Definition"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionFactsAt"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionLenses"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.FileFromUri"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Stores: TArray<ISymbolStore>;
    /// <summary>The stores to consult for a position in APath: the configured
    /// stores, with an ephemeral index of APath prepended when no configured
    /// store owns that file.</summary>
    /// <param name="APath">The local path of the document.</param>
    /// <returns>The store list, in lookup order.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Feature.CallView.ProjectStores (DRagLint.LSP.Feature.CallView.pas), DRagLint.LSP.Feature.DocumentSymbol.TLspDocumentSymbolFeature.Handle (DRagLint.LSP.Feature.DocumentSymbol.pas), DRagLint.LSP.Feature.ExecuteCommand.ShowCallers (DRagLint.LSP.Feature.ExecuteCommand.pas), DRagLint.LSP.Feature.InactiveRegions.TLspInactiveRegionsFeature.Handle (DRagLint.LSP.Feature.InactiveRegions.pas), DRagLint.LSP.Feature.InlayHint.TLspInlayHintFeature.Handle (DRagLint.LSP.Feature.InlayHint.pas) (+5 more)</para>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.CallerCounts"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.Definition"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionFactsAt"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionLenses"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.FileFromUri"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function StoresForFile(const APath: string): TArray<ISymbolStore>;
    /// <summary>The identifier under a position, read from the live buffer
    /// when the editor sent one, else from disk.</summary>
    /// <param name="APath">The local path.</param>
    /// <param name="ALine0">0-based line.</param>
    /// <param name="ACol0">0-based CHARACTER (UTF-16) column -- the LSP client's unit and, since 1.52, the index's;
    /// mapped to the tree's UTF-8 byte column inside (1.52 COLS).</param>
    /// <returns>The identifier text; '' when the cursor is not on one.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Feature.CallView.ViewResult (DRagLint.LSP.Feature.CallView.pas), DRagLint.LSP.Feature.Rename.BuildWorkspaceEdit (DRagLint.LSP.Feature.Rename.pas), DRagLint.LSP.Feature.Rename.HandlePrepare (DRagLint.LSP.Feature.Rename.pas)</para>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.CallerCounts"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.Definition"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionFactsAt"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionLenses"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.FileFromUri"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IdentifierAtPosition(const APath: string; ALine0, ACol0: Integer): string;
    /// <summary>The single symbol a position refers to: IdentifierAtPosition,
    /// an exact-name lookup across StoresForFile, declaration/implementation
    /// matching, TTypeAtResolver narrowing at a call site, and
    /// DedupAndPreferSource when nothing narrowed.</summary>
    /// <param name="APath">The local path.</param>
    /// <param name="ALine0">0-based line.</param>
    /// <param name="ACol0">0-based CHARACTER (UTF-16) column, as IdentifierAtPosition (1.52 COLS).</param>
    /// <param name="ASym">Receives the symbol; valid only on True.</param>
    /// <param name="AStore">Receives the store ASym belongs to; valid only on
    /// True. Further queries about ASym must go to THIS store.</param>
    /// <returns>False when nothing resolves (no identifier, a compiler
    /// intrinsic, no indexed symbol, or only the inherited-member owner-type
    /// floor).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Feature.CallHierarchy.Prepare (DRagLint.LSP.Feature.CallHierarchy.pas), DRagLint.LSP.Feature.ImplDecl.TLspImplDeclFeature.Handle (DRagLint.LSP.Feature.ImplDecl.pas), DRagLint.LSP.Feature.TypeDefinition.TLspTypeDefinitionFeature.Handle (DRagLint.LSP.Feature.TypeDefinition.pas), DRagLint.LSP.Feature.TypeHierarchy.Prepare (DRagLint.LSP.Feature.TypeHierarchy.pas)</para>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.CallerCounts"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.Definition"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionFactsAt"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionLenses"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.FileFromUri"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveSymbolAt(const APath: string; ALine0, ACol0: Integer; out ASym: TSymbol; out AStore: ISymbolStore): Boolean;
    /// <summary>The body `textDocument/definition` answers for a position.</summary>
    /// <param name="APath">The local path.</param>
    /// <param name="ALine0">0-based line.</param>
    /// <param name="ACol0">0-based column.</param>
    /// <returns>A new Location[] array, possibly empty; the caller owns it.</returns>
    function Definition(const APath: string; ALine0, ACol0: Integer): TJSONArray;
    /// <summary>The body `textDocument/references` answers for a position.</summary>
    /// <param name="APath">The local path.</param>
    /// <param name="ALine0">0-based line.</param>
    /// <param name="ACol0">0-based column.</param>
    /// <param name="AIncludeDecl">Also list the declarations of the name.</param>
    /// <returns>A new Location[] array, possibly empty; the caller owns it.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Feature.DocumentHighlight.TLspDocumentHighlightFeature.Handle (DRagLint.LSP.Feature.DocumentHighlight.pas)</para>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.CallerCounts"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.Definition"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionFactsAt"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionLenses"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.FileFromUri"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function References(const APath: string; ALine0, ACol0: Integer; AIncludeDecl: Boolean): TJSONArray;
    /// <summary>The `counts` array `draglint/callerCounts` answers for a file.</summary>
    /// <param name="APath">The local path.</param>
    /// <returns>A new array of {line, count} with 0-based lines; empty for a
    /// file no store knows. The caller owns it.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Feature.CodeLens.TLspCodeLensFeature.Handle (DRagLint.LSP.Feature.CodeLens.pas)</para>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.Definition"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionFactsAt"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionLenses"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.FileFromUri"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.FileToUri"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CallerCounts(const APath: string): TJSONArray;
    /// <summary>The `implementors` array `draglint/callerCounts` answers for a file.</summary>
    /// <param name="APath">The local path.</param>
    /// <returns>A new array of {line, count} with 0-based lines; empty for a file no store knows. The caller owns it.</returns>
    function ImplementorCounts(const APath: string): TJSONArray;
    /// <summary>D1 (wave 148): the exception code lenses of a file, [{line, title}] with line
    /// 0-based on the routine's declaration; [] when lsp --no-exception-facts is set.</summary>
    /// <param name="APath">The local path.</param>
    /// <returns>A new array the caller frees.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Feature.CodeLens.TLspCodeLensFeature.Handle (DRagLint.LSP.Feature.CodeLens.pas)</para>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.CallerCounts"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.Definition"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionFactsAt"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.FileFromUri"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.FileToUri"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ExceptionLenses(const APath: string): TJSONArray;
    /// <summary>Wave 149 LX (spec P1, executeCommand draglint.exceptionFacts): the raise and
    /// handler sites of the routine whose declaration starts on ALine0 -- the line an exception
    /// code lens sits on -- for a client quick pick that jumps to a site.</summary>
    /// <param name="APath">The local path.</param>
    /// <param name="ALine0">0-based line of the routine's declaration (the lens line).</param>
    /// <returns>A new array the caller frees: [{uri, line, character, action, type, via,
    /// routine}] with 0-based positions, in the reader's order (routine, line, column);
    /// [] when lsp --no-exception-facts is set, the file is not indexed or no routine on
    /// that line raises or handles.</returns>
    /// <remarks>
    /// Same reader as the lens and the exception-facts verb
    /// (DRagLint.Query.ExceptionFacts.ExceptionFactsOfFile), so the pick lists exactly the
    /// sites the lens title counts.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Feature.ExecuteCommand.TLspExecuteCommandFeature.Handle (DRagLint.LSP.Feature.ExecuteCommand.pas)</para>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.CallerCounts"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.Definition"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionLenses"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.FileFromUri"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.FileToUri"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ExceptionFactsAt(const APath: string; ALine0: Integer): TJSONArray;
    /// <summary>The markdown `textDocument/hover` shows for a position.</summary>
    /// <param name="APath">The local path.</param>
    /// <param name="ALine0">0-based line.</param>
    /// <param name="ACol0">0-based column.</param>
    /// <returns>The markdown; '' when hover would answer null.</returns>
    function HoverMarkdown(const APath: string; ALine0, ACol0: Integer): string;
    /// <summary>The server's linter, created on first use.</summary>
    /// <returns>The shared TLinter; owned by the server, never free it.</returns>
    function Linter: TLinter;
    /// <summary>Sends {jsonrpc, id, result}.</summary>
    /// <param name="AId">The request id (cloned; nil omits the id pair, the
    /// shape the built-in handlers have always sent).</param>
    /// <param name="AResult">The result value; CONSUMED, even on failure.
    /// nil sends result null.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Feature.CallHierarchy.TLspCallHierarchyFeature.Handle (DRagLint.LSP.Feature.CallHierarchy.pas), DRagLint.LSP.Feature.CallView.TLspCallViewFeature.Handle (DRagLint.LSP.Feature.CallView.pas), DRagLint.LSP.Feature.CodeLens.TLspCodeLensFeature.Handle (DRagLint.LSP.Feature.CodeLens.pas), DRagLint.LSP.Feature.DocumentHighlight.TLspDocumentHighlightFeature.Handle (DRagLint.LSP.Feature.DocumentHighlight.pas), DRagLint.LSP.Feature.DocumentSymbol.TLspDocumentSymbolFeature.Handle (DRagLint.LSP.Feature.DocumentSymbol.pas) (+11 more)</para>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.CallerCounts"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.Definition"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionFactsAt"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionLenses"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.FileFromUri"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Reply(const AId: TJSONValue; AResult: TJSONValue);
    /// <summary>Sends {jsonrpc, id, error:{code, message}}.</summary>
    /// <param name="AId">The request id (cloned; nil sends id null).</param>
    /// <param name="ACode">The JSON-RPC error code, e.g. -32602.</param>
    /// <param name="AMessage">Human-readable message.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Feature.ExecuteCommand.TLspExecuteCommandFeature.Handle (DRagLint.LSP.Feature.ExecuteCommand.pas), DRagLint.LSP.Feature.Rename.HandleRename (DRagLint.LSP.Feature.Rename.pas)</para>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.CallerCounts"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.Definition"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionFactsAt"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionLenses"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.FileFromUri"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ReplyError(const AId: TJSONValue; ACode: Integer; const AMessage: string);
    /// <summary>Sends a notification {jsonrpc, method, params}.</summary>
    /// <param name="AMethod">The notification method.</param>
    /// <param name="AParams">The params object; CONSUMED. nil omits params.</param>
    procedure Notify(const AMethod: string; AParams: TJSONObject);
    /// <summary>GATE-B (1.66): whether `textDocument/rename` builds its proved edits before it replies, and the
    /// client's project and platform that build uses.</summary>
    /// <param name="AProject">Out: the client's project (initializationOptions / setContext / settingsFile, expanded);
    /// '' when the client named none -- the caller then resolves one from the index (ResolveFixerGate).</param>
    /// <param name="APlatform">Out: the client's platform; '' = Win64.</param>
    /// <returns>True when the client turned `renameCompileGate` on (initializationOptions or the drag-lint
    /// settings section of workspace/didChangeConfiguration); False (the default) = rename replies unbuilt.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Feature.Rename.CompileGateReason (DRagLint.LSP.Feature.Rename.pas)</para>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.CallerCounts"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.Definition"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionFactsAt"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionLenses"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.FileFromUri"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RenameCompileGate(out AProject, APlatform: string): Boolean;
  end;

  /// <summary>Base class of one LSP feature: the methods it answers, the
  /// capabilities it advertises, and its handler.</summary>
  /// <remarks>
  /// <para>A feature unit declares a descendant and calls RegisterLspFeature
  /// from its `initialization`; DRagLint.LSP.Features lists every feature
  /// unit so the registrations happen. The server creates ONE instance per
  /// registered class for its lifetime and owns it.</para>
  /// <para>Built-in methods answered directly by TLSPServer.Run win over the
  /// table; a feature cannot shadow one. Two features claiming one method:
  /// the first registered keeps it.</para>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.LSP.Context.pas), declaration (DRagLint.LSP.Feature.CallHierarchy.pas), declaration (DRagLint.LSP.Feature.CallView.pas), declaration (DRagLint.LSP.Feature.CodeLens.pas), declaration (DRagLint.LSP.Feature.DocumentHighlight.pas) (+16 more)</para>
  /// <para>Used in units: DRagLint.LSP.Context, DRagLint.LSP.Feature.CallHierarchy, DRagLint.LSP.Feature.CallView, DRagLint.LSP.Feature.CodeLens, DRagLint.LSP.Feature.DocumentHighlight, DRagLint.LSP.Feature.DocumentSymbol, DRagLint.LSP.Feature.ExecuteCommand, DRagLint.LSP.Feature.FoldingRange, DRagLint.LSP.Feature.ImplDecl, DRagLint.LSP.Feature.InactiveRegions (+7 more)</para>
  /// <para>Directives: abstract</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLspFeature = class abstract
  public
    /// <summary>Creates the feature. Virtual so the server's
    /// `TLspFeatureClass.Create` reaches a descendant's own constructor.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Server.TLSPServer.Create/1 (DRagLint.LSP.Server.pas)</para>
    /// <para>virtual</para>
    /// <para>constructor</para>
    /// <para>Directives: virtual</para>
    /// <seealso cref="DRagLint.LSP.Context.TLspFeature.AddCapabilities"/>
    /// <seealso cref="DRagLint.LSP.Context.TLspFeature.Handle"/>
    /// <seealso cref="DRagLint.LSP.Context.TLspFeature.Methods"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create; virtual;
    /// <summary>The JSON-RPC methods this feature answers.</summary>
    /// <returns>Method names, e.g. ['textDocument/documentSymbol'].</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Server.TLSPServer.Create/1 (DRagLint.LSP.Server.pas)</para>
    /// <para>Overridden by: DRagLint.LSP.Feature.CallHierarchy.TLspCallHierarchyFeature.Methods, DRagLint.LSP.Feature.CallView.TLspCallViewFeature.Methods, DRagLint.LSP.Feature.CodeLens.TLspCodeLensFeature.Methods, DRagLint.LSP.Feature.DocumentHighlight.TLspDocumentHighlightFeature.Methods, DRagLint.LSP.Feature.DocumentSymbol.TLspDocumentSymbolFeature.Methods, DRagLint.LSP.Feature.ExecuteCommand.TLspExecuteCommandFeature.Methods (+10 more)</para>
    /// <para>abstract</para>
    /// <para>virtual</para>
    /// <para>Directives: virtual; abstract</para>
    /// <seealso cref="DRagLint.LSP.Context.TLspFeature.AddCapabilities"/>
    /// <seealso cref="DRagLint.LSP.Context.TLspFeature.Create"/>
    /// <seealso cref="DRagLint.LSP.Context.TLspFeature.Handle"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Methods: TArray<string>; virtual; abstract;
    /// <summary>Adds this feature's pairs to initialize.result.capabilities.</summary>
    /// <param name="ACaps">The capabilities object being built; add pairs,
    /// never free it. A pair named like an existing one is added anyway, so
    /// a feature must only use names nothing else uses.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleInitialize (DRagLint.LSP.Server.pas)</para>
    /// <para>Overridden by: DRagLint.LSP.Feature.CallHierarchy.TLspCallHierarchyFeature.AddCapabilities, DRagLint.LSP.Feature.CallView.TLspCallViewFeature.AddCapabilities, DRagLint.LSP.Feature.CodeLens.TLspCodeLensFeature.AddCapabilities, DRagLint.LSP.Feature.DocumentHighlight.TLspDocumentHighlightFeature.AddCapabilities, DRagLint.LSP.Feature.DocumentSymbol.TLspDocumentSymbolFeature.AddCapabilities, DRagLint.LSP.Feature.ExecuteCommand.TLspExecuteCommandFeature.AddCapabilities (+10 more)</para>
    /// <para>abstract</para>
    /// <para>virtual</para>
    /// <para>Directives: virtual; abstract</para>
    /// <seealso cref="DRagLint.LSP.Context.TLspFeature.Create"/>
    /// <seealso cref="DRagLint.LSP.Context.TLspFeature.Handle"/>
    /// <seealso cref="DRagLint.LSP.Context.TLspFeature.Methods"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure AddCapabilities(ACaps: TJSONObject); virtual; abstract;
    /// <summary>Answers one request or notification.</summary>
    /// <param name="ACtx">The server surface; valid for this call only.</param>
    /// <param name="AMethod">The method, one of Methods.</param>
    /// <param name="AId">The request id; nil for a notification (send nothing).</param>
    /// <param name="AParams">The params object; nil when absent or not an
    /// object. Owned by the server; do not keep it.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeFeatureResult (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
    /// <para>Overridden by: DRagLint.LSP.Feature.CallHierarchy.TLspCallHierarchyFeature.Handle, DRagLint.LSP.Feature.CallView.TLspCallViewFeature.Handle, DRagLint.LSP.Feature.CodeLens.TLspCodeLensFeature.Handle, DRagLint.LSP.Feature.DocumentHighlight.TLspDocumentHighlightFeature.Handle, DRagLint.LSP.Feature.DocumentSymbol.TLspDocumentSymbolFeature.Handle, DRagLint.LSP.Feature.ExecuteCommand.TLspExecuteCommandFeature.Handle (+10 more)</para>
    /// <para>abstract</para>
    /// <para>virtual</para>
    /// <para>Directives: virtual; abstract</para>
    /// <seealso cref="DRagLint.LSP.Context.TLspFeature.AddCapabilities"/>
    /// <seealso cref="DRagLint.LSP.Context.TLspFeature.Create"/>
    /// <seealso cref="DRagLint.LSP.Context.TLspFeature.Methods"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Handle(const ACtx: ILspServerContext; const AMethod: string; const AId: TJSONValue; const AParams: TJSONObject); virtual; abstract;
  end;

  /// <summary>A registered feature class.</summary>
  TLspFeatureClass = class of TLspFeature;

/// <summary>Registers a feature class; call from the feature unit's
/// `initialization`.</summary>
/// <param name="AClass">The class; registering the same class twice is a no-op.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.LSP.Feature.CallHierarchy.initialization (DRagLint.LSP.Feature.CallHierarchy.pas), DRagLint.LSP.Feature.CallView.initialization (DRagLint.LSP.Feature.CallView.pas), DRagLint.LSP.Feature.CodeLens.initialization (DRagLint.LSP.Feature.CodeLens.pas), DRagLint.LSP.Feature.DocumentHighlight.initialization (DRagLint.LSP.Feature.DocumentHighlight.pas), DRagLint.LSP.Feature.DocumentSymbol.initialization (DRagLint.LSP.Feature.DocumentSymbol.pas) (+10 more)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RegisterLspFeature(AClass: TLspFeatureClass);

/// <summary>Every registered feature class, in registration order.</summary>
/// <returns>A copy of the registry.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.LSP.Server.TLSPServer.Create/1 (DRagLint.LSP.Server.pas)</para>
/// <para>Calls: Copy</para>
/// <para>Returns: Copy(GFeatures)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RegisteredLspFeatures: TArray<TLspFeatureClass>;

implementation

var
  GFeatures: TArray<TLspFeatureClass>;

constructor TLspFeature.Create;
begin
  inherited Create;
end;

procedure RegisterLspFeature(AClass: TLspFeatureClass);
begin
  if AClass = nil then Exit;
  for var C: TLspFeatureClass in GFeatures do
    if C = AClass then Exit;
  GFeatures:= GFeatures + [AClass];
end;

function RegisteredLspFeatures: TArray<TLspFeatureClass>;
begin
  Result:= Copy(GFeatures);
end;

end.
