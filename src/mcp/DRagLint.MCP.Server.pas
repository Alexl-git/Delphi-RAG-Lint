unit DRagLint.MCP.Server;

interface

uses
  System.Classes
  , System.IOUtils
  , System.JSON
  , System  .Generics   .Collections
  , DRagLint.Core       .Model
  , DRagLint.Core       .Interfaces
  , DRagLint.Storage    .SQLite
  , DRagLint.Refactor   .Rename
  ;

type
  // Newline-delimited JSON-RPC 2.0 server speaking MCP-2024-11-05 over stdio.
  // Holds one open ISymbolStore for the lifetime of the session.
  /// <summary><!-- drag-lint:auto sum -->Newline-delimited JSON-RPC 2.0 server speaking
  /// MCP-2024-11-05 over stdio. Holds one open ISymbolStore for the lifetime of the
  /// session.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
  /// <para>Used in units: DRagLint.CLI</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TMCPServer = class
    strict private
      FStore  : ISymbolStore  ;
      FDbPaths: TArray<string>;
      { v151 SERVE (OQ3): the stores of FDbPaths[1..] that opened, in the given order
        (project DB first, then every library section), with their paths. FStore stays
        the FIRST database; these answer the declaration questions it cannot. }
      FMoreStores: TArray<ISymbolStore>;
      FMorePaths : TArray<string>;
      { Gitea #34 (2026-10-15): why the --db store is not open ('' when it is),
        and the same for the last per-call "db" argument -- named in the error
        instead of a bare "no database loaded". }
      FStoreError    : string;
      FLastStoreError: string;
      { The freshness note of the store this tools/call reads ('' when fresh),
        returned as a SECOND text item so the first stays parseable JSON. }
      FCallNote      : string;
      { 2.2 LSPS7P: the stores one tools/call put in DlOnly mode (argument dl_only); reset when the call ends. }
      FDlOnly        : Boolean;
      FDlOnlyStores  : TArray<TSQLiteSymbolStore>;
      { 1.40: the freshness probe is throttled -- one probe per DB per window
        (DRAGLINT_MCP_PROBE_TTL_MS, default 5000, 0 = every call). }
      FProbeDb       : string;
      FProbeTick     : UInt64;
      FProbeNote     : string;
      /// <summary>Opens ADbPath READ-ONLY, as the CLI's read verbs do: no Migrate,
      /// and an index at an old schema is refused with the reason in AError.</summary>
      /// <param name="ADbPath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AError"><!-- drag-lint:auto type -->out string</param>
      /// <returns><!-- drag-lint:auto -->ISymbolStore -- Observed: nil;
      /// TSQLiteSymbolStore.Create(ADbPath, True).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.Create (DRagLint.MCP.Server.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), DRagLint.MCP.Server.TMCPServer.ResolveStore (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.CLI.RenewHint.RenewIndexArgs, DRagLint.Core.Interfaces.ISymbolStore.IsSchemaCurrent, DRagLint.Storage.Schema.IsSchemaReadable, DRagLint.Storage.SQLite.TSQLiteSymbolStore.Create, System.SysUtils.Format/2</para>
      /// <para>Mutates: AError (out)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.CLI.RenewHint.RenewIndexArgs"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.IsSchemaCurrent"/>
      /// <seealso cref="DRagLint.Storage.Schema.IsSchemaReadable"/>
      /// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.Create"/>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function OpenStore(const ADbPath: string; out AError: string): ISymbolStore; static;
      /// <summary>Stores the messages of run_compile_check in an index, opened for writing just for this.</summary>
      /// <param name="ADbPath">The index the call names; it must exist and have the schema of this engine.</param>
      /// <param name="ATarget">The file or project that was compiled.</param>
      /// <param name="AFindings">The messages, with absolute paths.</param>
      /// <returns>'' when they are stored, otherwise why not.</returns>
      /// <remarks>The messages are the answer and the index only keeps them, so a failure to store never fails the call.</remarks>
      class function StoreCompilerMessages(const ADbPath, ATarget: string; const AFindings: TArray<TCompilerFinding>): string; static;
      /// <summary>FreshnessNote for AStore when its files changed since it was
      /// built; '' when fresh or when the probe cannot tell.</summary>
      /// <param name="ADbPath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: ''; FProbeNote;
      /// StaleIndexNote(Rep, AStore, ADbPath).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), DRagLint.MCP.Server.TMCPServer.ResolveStore (DRagLint.MCP.Server.pas), DRagLint.MCP.Server.TMCPServer.StoreForQName (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.CLI.RenewHint.StaleIndexNote, DRagLint.Core.IndexRunState.IndexRunNote, DRagLint.Core.Interfaces.ISymbolStore.GetMetaValue, DRagLint.Core.Interfaces.ISymbolStore.IsSchemaCurrent, DRagLint.Index.Freshness.ProbeIndexFreshness, DRagLint.Storage.IndexAge.IsOlderIndex, DRagLint.Storage.IndexAge.OlderIndexSentence, GetTickCount64, System.SysUtils.GetEnvironmentVariable, System.SysUtils.SameText/2, System.SysUtils.StrToUInt64Def</para>
      /// <para>Complexity: 12 (cyclomatic, outer body), 28 lines (full implementation)</para>
      /// <para>Reads: FProbeDb, FProbeTick, FProbeNote   Writes: FProbeDb, FProbeTick, FProbeNote</para>
      /// <seealso cref="DRagLint.CLI.RenewHint.StaleIndexNote"/>
      /// <seealso cref="DRagLint.Core.IndexRunState.IndexRunNote"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetMetaValue"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.IsSchemaCurrent"/>
      /// <seealso cref="DRagLint.Index.Freshness.ProbeIndexFreshness"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function NoteFor(const ADbPath: string; const AStore: ISymbolStore): string;
      /// <summary>The error a tool returns when it has no store: the reason the
      /// store could not be opened, else the usage hint.</summary>
      /// <returns><!-- drag-lint:auto -->string -- Observed: 'no database loaded; pass
      /// --db on serve or "db" in the arguments'.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Reads: FLastStoreError, FStoreError</para>
      /// <para>Effect-free (proven)</para>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Create"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Destroy"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.DfmCallerSection"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.DispatchToolsCall"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.DlOnlyFor"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function NoStoreMessage: string;
      /// <summary>The find_callers answer for AName: its callers resolved through
      /// the call graph, else the name match filtered as `query find-callers`
      /// filters it, said to be a name match.</summary>
      /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AContext">Source lines around each place.</param>
      /// <param name="ACallsOnly">True leaves out references that are no call (address taken, .dfm events).</param>
      /// <returns><!-- drag-lint:auto type -->string</returns>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: Copy, DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName, DRagLint.Core.Interfaces.ISymbolStore.FindCallersByNameWithContext, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.MCP.Server.TMCPServer.DfmCallerSection, DRagLint.MCP.Server.TMCPServer.FormatReferences, DRagLint.MCP.Server.TMCPServer.FormatReferencesWithContext, DRagLint.Query.Callers.CallRefsOnly, DRagLint.Query.Callers.CallRowsOnly (+16 more)</para>
      /// <para>Complexity: 25 (cyclomatic, outer body), 99 lines (full implementation)</para>
      /// <para>Reads: FStore</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindCallersByNameWithContext"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.DfmCallerSection"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function FindCallersText(const AName: string; AContext: Integer; ACallsOnly: Boolean): string;
      function DfmCallerSection(const AName: string): string;
      /// <summary>1.65 ORMQ165 (T14): the find_callers answer with receiver_type -- the call sites of AName whose
      /// receiver's static type matches AMask, one line each, then a total line (as query find-callers --receiver-type).</summary>
      /// <param name="AName">Bare routine name.</param>
      /// <param name="AMask">Type name, qualified name or * / ? mask; case-insensitive.</param>
      /// <returns>The rows and a total line naming how many sites were left out.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: Default, DRagLint.Query.Callers.ReceiverTypedCallersForName, System.SysUtils.Format/2, System.SysUtils.IntToStr/1, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.AppendLine/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
      /// <para>Returns: 'receiver_type needs the SQLite project store: ' + IntToStr(Unsupported) + ' served store(s) are of another kind, so no call-site answer is possible.'; SB.ToString</para>
      /// <para>Reads: FMoreStores, FStore</para>
      /// <seealso cref="DRagLint.Query.Callers.ReceiverTypedCallersForName"/>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <seealso cref="System.SysUtils.IntToStr"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.AppendLine"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ReceiverCallersText(const AName, AMask: string): string;
      /// <summary>The tool dispatch itself; HandleToolsCall wraps it so an
      /// exception becomes an isError reply instead of ending the server.</summary>
      /// <param name="AId"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <param name="AParams"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <exception cref="ESchemaUnreadable"><!-- drag-lint:auto exc -->via DRagLint.Storage.SQLite.TSQLiteSymbolStore.CreateReadable: :</exception>
      /// <exception cref="Exception"><!-- drag-lint:auto exc -->impact: no symbol %s in this database; via DRagLint.MCP.Server.ShortestPathText: shortest_path: symbol not found: %s</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.HandleToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: Copy, Default, DRagLint.CLI.Unreadable.AnswerWithSkippedFiles, DRagLint.Context.Bundler.TContextBundler.Build, DRagLint.Context.Bundler.TContextBundler.RenderJson, DRagLint.Core.Interfaces.ISymbolStore.FindByDocTag, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName, DRagLint.Core.Interfaces.ISymbolStore.FindUndocumented, DRagLint.Core.Interfaces.ISymbolStore.GetClassSurface, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolSlice (+99 more)</para>
      /// <para>Complexity: 213 (cyclomatic, outer body), 806 lines (full implementation)</para>
      /// <para>Reads: FStore, FDbPaths, FMoreStores, FDlOnlyStores, FCallNote   Writes: FDlOnly, FCallNote, FProbeDb, FDlOnlyStores</para>
      /// <para>Catches: EHbUsage (swallowed); EImplementorsTarget (swallowed); Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.CLI.Unreadable.AnswerWithSkippedFiles"/>
      /// <seealso cref="DRagLint.Context.Bundler.TContextBundler.Build"/>
      /// <seealso cref="DRagLint.Context.Bundler.TContextBundler.RenderJson"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindByDocTag"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DispatchToolsCall(const AId: TJSONValue; const AParams: TJSONObject);
      { 2.2 LSPS7P: dl_only -- AStore ignores lsp edges for the rest of this tools/call. }
      procedure DlOnlyFor(const AStore: ISymbolStore);
      /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
      /// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetBytes</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.SendError (DRagLint.MCP.Server.pas), DRagLint.MCP.Server.TMCPServer.SendResult (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DWORD, Flush, GetStdHandle, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TEncoding.GetUTF8, WriteFile</para>
      /// <para>Pure</para>
      /// <para>Catches: Exception (empty)</para>
      /// <para>Directives: static</para>
      /// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
      /// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Create"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Destroy"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.DfmCallerSection"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure SendRaw(const AText: string); static;
      /// <param name="AId"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <param name="AResult"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), DRagLint.MCP.Server.TMCPServer.HandleInitialize (DRagLint.MCP.Server.pas), DRagLint.MCP.Server.TMCPServer.HandleToolsCall (DRagLint.MCP.Server.pas), DRagLint.MCP.Server.TMCPServer.HandleToolsList (DRagLint.MCP.Server.pas), DRagLint.MCP.Server.TMCPServer.Run (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.MCP.Server.TMCPServer.SendRaw, System.JSON.TJSONAncestor.Clone, System.JSON.TJSONAncestor.Create, System.JSON.TJSONAncestor.ToJSON/0, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.SendRaw"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Clone"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Create"/>
      /// <seealso cref="System.JSON.TJSONAncestor.ToJSON"/>
      /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SendResult(const AId: TJSONValue; const AResult: TJSONValue);
      /// <param name="AId"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <param name="ACode"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="AMessage"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), DRagLint.MCP.Server.TMCPServer.Run (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.MCP.Server.TMCPServer.SendRaw, System.JSON.TJSONAncestor.Clone, System.JSON.TJSONAncestor.Create, System.JSON.TJSONAncestor.ToJSON/0, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.SendRaw"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Clone"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Create"/>
      /// <seealso cref="System.JSON.TJSONAncestor.ToJSON"/>
      /// <seealso cref="System.JSON.TJSONNumber.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SendError(const AId: TJSONValue; ACode: Integer; const AMessage: string);
      /// <param name="AId"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.Run (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.MCP.Server.TMCPServer.SendResult, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.SendResult"/>
      /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
      /// <seealso cref="System.JSON.TJSONObject.Create"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Create"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleInitialize(const AId: TJSONValue);
      /// <param name="AId"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.Run (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.MCP.Server.TMCPServer.SendResult, DRagLint.MCP.Server.TMCPServer.ToolDescriptor/1, DRagLint.MCP.Server.TMCPServer.ToolDescriptor/3, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.SendResult"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.ToolDescriptor"/>
      /// <seealso cref="System.JSON.TJSONArray.AddElement"/>
      /// <seealso cref="System.JSON.TJSONArray.Create"/>
      /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleToolsList(const AId: TJSONValue);
      /// <param name="AId"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <param name="AParams"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.Run (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.CLI.Unreadable.BeginRequestWatch, DRagLint.CLI.Unreadable.EndRequestWatch, DRagLint.MCP.Server.TMCPServer.DispatchToolsCall, DRagLint.MCP.Server.TMCPServer.SendResult, DRagLint.MCP.Server.TMCPServer.TextContent, System.JSON.TJSONBool.Create, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.JSON.TJSONValue.GetValue/2, System.StrUtils.MatchText, System.StrUtils.StartsText, System.SysUtils.Format/2</para>
      /// <para>Writes: FCallNote, FLastStoreError</para>
      /// <para>Catches: Exception (empty); Exception (swallowed)</para>
      /// <seealso cref="DRagLint.CLI.Unreadable.BeginRequestWatch"/>
      /// <seealso cref="DRagLint.CLI.Unreadable.EndRequestWatch"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.DispatchToolsCall"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.SendResult"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.TextContent"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleToolsCall(const AId: TJSONValue; const AParams: TJSONObject);
      /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ADesc"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ASchemaJSON"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TJSONObject -- Observed: TJSONObject.Create.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.HandleToolsList (DRagLint.MCP.Server.pas), DRagLint.MCP.Server.TMCPServer.ToolDescriptor/1 (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.JSON.TJSONValue.ParseJSONValue/3</para>
      /// <para>Overload 1 of 2</para>
      /// <para>Owns returned: new (caller owns)</para>
      /// <para>Pure</para>
      /// <para>Directives: overload; static</para>
      /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
      /// <seealso cref="System.JSON.TJSONObject.Create"/>
      /// <seealso cref="System.JSON.TJSONValue.ParseJSONValue"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Create"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ToolDescriptor(const AName, ADesc: string; const ASchemaJSON: string): TJSONObject     ; overload; static;
      /// <summary>The tools/list entry of a command-line tool, its text and schema taken from DRagLint.MCP.CliTools.</summary>
      /// <param name="ACliTool">A name IsCliTool accepts.</param>
      /// <returns>A new object; the caller owns it.</returns>
      class function ToolDescriptor(const ACliTool: string): TJSONObject; overload; static;
      /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TJSONArray -- Observed: TJSONArray .Create.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), DRagLint.MCP.Server.TMCPServer.HandleToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
      /// <para>Owns returned: new (caller owns)</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="System.JSON.TJSONArray.AddElement"/>
      /// <seealso cref="System.JSON.TJSONArray.Create"/>
      /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
      /// <seealso cref="System.JSON.TJSONObject.Create"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function TextContent(const AText: string): TJSONArray                                           ; static;
      /// <summary>find_symbol's text answer: one `kind qname (name) - file:line:col`
      /// row per symbol, then the match count.</summary>
      /// <param name="ASymbols"><!-- drag-lint:auto type -->const TArray&lt;TSymbol &gt;</param>
      /// <param name="AFiles">v151 SERVE: the file of each symbol, resolved in the
      /// database that holds it (a file id is per database); same length as ASymbols.</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: Sb.ToString.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Model.TSymbolKindHelper.ToText, System.SysUtils.Format/2, System.SysUtils.TStringBuilder.AppendLine/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Model.TSymbolKindHelper.ToText"/>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.AppendLine"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function FormatSymbols   (const ASymbols : TArray<TSymbol     >; const AFiles: TArray<string>): string; static;
      /// <param name="ARefs"><!-- drag-lint:auto type -->const TArray&lt;TReference &gt;</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: Sb.ToString.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.FindCallersText (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, System.SysUtils.Format/2, System.SysUtils.TStringBuilder.AppendLine/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
      /// <para>Reads: FStore</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.AppendLine"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function FormatReferences(const ARefs    : TArray<TReference  >): string;
      /// <param name="AFindings"><!-- drag-lint:auto type -->const TArray&lt;TLintFinding&gt;</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: Sb.ToString.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Notices.PartitionNotices, DRagLint.Lint.RuleGuard.RuleSkipSummarySuffix, System.SysUtils.Format/2, System.SysUtils.TStringBuilder.AppendLine/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Notices.PartitionNotices"/>
      /// <seealso cref="DRagLint.Lint.RuleGuard.RuleSkipSummarySuffix"/>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.AppendLine"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function FormatFindings  (const AFindings: TArray<TLintFinding>): string; static;
      /// <param name="AQName"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ADoc"><!-- drag-lint:auto type -->const TParsedDoc</param>
      /// <returns><!-- drag-lint:auto type -->string</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Model.DocFormatToStr, DRagLint.Core.Model.JsonEscape, DRagLint.Doc.Regions.TDocRegions.StripForDisplay</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Model.DocFormatToStr"/>
      /// <seealso cref="DRagLint.Core.Model.JsonEscape"/>
      /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.StripForDisplay"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Create"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function FormatDocAsJson(const AQName: string; const ADoc: TParsedDoc): string                  ; static;
      /// <param name="ASymbols"><!-- drag-lint:auto type -->const TArray&lt;TSymbol&gt;</param>
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: '[]'; '[' + string.Join(',',
      /// Parts) + ']'.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Model.JsonEscape, DRagLint.Core.Model.TSymbolKindHelper.ToText, System.SysUtils.IntToStr/1, System.SysUtils.TStringHelper.Join/2</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
      /// <seealso cref="DRagLint.Core.Model.JsonEscape"/>
      /// <seealso cref="DRagLint.Core.Model.TSymbolKindHelper.ToText"/>
      /// <seealso cref="System.SysUtils.IntToStr"/>
      /// <seealso cref="System.SysUtils.TStringHelper.Join"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function FormatSymbolsAsJsonArray(const ASymbols: TArray<TSymbol>; const AStore: ISymbolStore): string; static;
      /// <param name="ARefs"><!-- drag-lint:auto type -->const TArray&lt;TReference&gt;</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: '{"callers":[]}';
      /// '{"callers":[' + string.Join(',', Parts) + ']}'.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.FindCallersText (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Model.JsonEscape, System.SysUtils.IntToStr/1, System.SysUtils.TStringHelper.Join/2</para>
      /// <para>Reads: FStore</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
      /// <seealso cref="DRagLint.Core.Model.JsonEscape"/>
      /// <seealso cref="System.SysUtils.IntToStr"/>
      /// <seealso cref="System.SysUtils.TStringHelper.Join"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function FormatReferencesWithContext(const ARefs: TArray<TReference>): string                   ;
      /// <param name="AQName"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ALevels"><!-- drag-lint:auto type -->const TArray&lt;TImpactLevel&gt;</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: '{"qname":"' +
      /// JsonEscape(AQName) + '","levels":[]}'; '{"qname":"' + JsonEscape(AQName) + '"' +
      /// ',"levels":[' + string.Join(',', Parts) + ']}'.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Model.JsonEscape, System.SysUtils.IntToStr/1, System.SysUtils.TStringHelper.Join/2</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Model.JsonEscape"/>
      /// <seealso cref="System.SysUtils.IntToStr"/>
      /// <seealso cref="System.SysUtils.TStringHelper.Join"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Create"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function FormatImpactAsJson (const AQName: string; const ALevels: TArray<TImpactLevel>): string; static;
      /// <param name="AQName"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ALines"><!-- drag-lint:auto type -->const TArray&lt;TSurfaceLine&gt;</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: '{"qname":"' +
      /// JsonEscape(AQName) + '","lines":[]}'; '{"qname":"' + JsonEscape(AQName) + '"' +
      /// ',"lines":[' + string.Join(',', Parts) + ']}'.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Model.JsonEscape, System.SysUtils.IntToStr/1, System.SysUtils.TStringHelper.Join/2</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Model.JsonEscape"/>
      /// <seealso cref="System.SysUtils.IntToStr"/>
      /// <seealso cref="System.SysUtils.TStringHelper.Join"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Create"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function FormatSurfaceAsJson(const AQName: string; const ALines : TArray<TSurfaceLine>): string; static;
      /// <param name="AQName"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AChunks"><!-- drag-lint:auto type -->const TArray&lt;TSliceChunk &gt;</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: '{"qname":"' +
      /// JsonEscape(AQName) + '","chunks":[]}'; '{"qname":"' + JsonEscape(AQName) + '"' +
      /// ',"chunks":[' + string.Join(',', Parts) + ']}'.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Model.JsonEscape, System.SysUtils.IntToStr/1, System.SysUtils.TStringHelper.Join/2</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Model.JsonEscape"/>
      /// <seealso cref="System.SysUtils.IntToStr"/>
      /// <seealso cref="System.SysUtils.TStringHelper.Join"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Create"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function FormatSliceAsJson  (const AQName: string; const AChunks: TArray<TSliceChunk >): string; static;
      /// <param name="AEdits"><!-- drag-lint:auto type -->const TArray&lt;TRenameEdit&gt;</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: '[]'; '[' + string.Join(',',
      /// Parts) + ']'.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Model.JsonEscape, System.SysUtils.IntToStr/1, System.SysUtils.TStringHelper.Join/2</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Model.JsonEscape"/>
      /// <seealso cref="System.SysUtils.IntToStr"/>
      /// <seealso cref="System.SysUtils.TStringHelper.Join"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Create"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function FormatRenameEditsAsJson(const AEdits: TArray<TRenameEdit>): string                     ; static;
      /// <param name="AArgs"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <returns><!-- drag-lint:auto -->ISymbolStore -- Observed: OpenStore(DbPath,
      /// FLastStoreError); FStore.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), DRagLint.MCP.Server.TMCPServer.StoreForQName (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.MCP.Server.TMCPServer.NoteFor, DRagLint.MCP.Server.TMCPServer.OpenStore, System.JSON.TJSONAncestor.Value, System.JSON.TJSONObject.GetValue</para>
      /// <para>Reads: FLastStoreError, FStore, FDbPaths   Writes: FCallNote</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.NoteFor"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.OpenStore"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Value"/>
      /// <seealso cref="System.JSON.TJSONObject.GetValue"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ResolveStore(const AArgs: TJSONObject): ISymbolStore                                   ;
      /// <summary>v151 SERVE (OQ3): the store that DECLARES AQName. A per-call "db"
      /// argument wins (ResolveStore). Otherwise the first served database when it
      /// holds AQName, else the first further database (a library section) that does,
      /// else the first database, so a miss is answered where it always was.</summary>
      /// <param name="AArgs">The tools/call arguments; may be nil.</param>
      /// <param name="AQName">The qualified name the tool asks about.</param>
      /// <returns>The store to answer from; nil only when no database is served.</returns>
      /// <remarks>
      /// Sets FCallNote to the freshness note of the store it returns. Only
      /// declaration questions use it (doc, surface, slice, bundle); call-graph
      /// questions stay on the first database, which holds the project's call sites.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName, DRagLint.MCP.Server.TMCPServer.NoteFor, DRagLint.MCP.Server.TMCPServer.ResolveStore, System.JSON.TJSONObject.GetValue</para>
      /// <para>Returns: ResolveStore(AArgs); FMoreStores[I]</para>
      /// <para>Reads: FMoreStores, FMorePaths   Writes: FCallNote</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.NoteFor"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.ResolveStore"/>
      /// <seealso cref="System.JSON.TJSONObject.GetValue"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function StoreForQName(const AArgs: TJSONObject; const AQName: string): ISymbolStore;
      /// <summary>The answer of the tool lint: the verb `lint` of the command line on the first served database that holds the file
      /// or a file of the folder.</summary>
      /// <param name="APath">An existing file or folder.</param>
      /// <returns>The findings and, as notices, the rules and files without an answer.</returns>
      /// <exception cref="ECliToolError">The verb gave no answer.</exception>
      function LintFindings(const APath: string): TArray<TLintFinding>;
      /// <summary>v151 SERVE (OQ3): find_symbol over EVERY served database, first
      /// database first, then each further one in order. Exact name (or qname) first;
      /// only when no database has an exact match, a fuzzy search over all of them,
      /// at most AFuzzyCap rows in total.</summary>
      /// <param name="AName">Bare name ('' when AQName is given).</param>
      /// <param name="AQName">Qualified name; wins over AName when not ''.</param>
      /// <param name="AFuzzyCap">Row cap for the fuzzy fallback.</param>
      /// <param name="AFiles">Out: each symbol's file, resolved in ITS database
      /// (file ids are per database), same length as the result.</param>
      /// <returns>The concatenated symbols; empty when nothing matches.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsFuzzy, DRagLint.MCP.Server.TMCPServer.FindSymbolsInAll.Add, DRagLint.Query.CopyShadow.LoadShadow/1, KeepSymbols</para>
      /// <para>Returns: Syms</para>
      /// <para>Reads: FMoreStores, FStore</para>
      /// <para>Mutates: AFiles (out)</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsFuzzy"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.FindSymbolsInAll.Add"/>
      /// <seealso cref="DRagLint.Query.CopyShadow.LoadShadow"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function FindSymbolsInAll(const AName, AQName: string; AFuzzyCap: Integer; out AFiles: TArray<string>): TArray<TSymbol>;
    public
      /// <summary>Opens EVERY database of ADbPaths read-only (v151 SERVE, OQ3): the
      /// first is the session store (find_callers, impact, lint store, ...), the rest
      /// (the platform's library sections, or further --db files) answer the
      /// declaration questions the first cannot. One that does not open is named on
      /// stderr and skipped; with more than one database the served list is printed
      /// on stderr, never on the JSON-RPC stdout.</summary>
      /// <param name="ADbPaths"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
      /// <para>Calls: DRagLint.MCP.Server.TMCPServer.OpenStore, Flush, System.SysUtils.Format/2, System.SysUtils.SameText/2, Writeln</para>
      /// <para>constructor</para>
      /// <para>Reads: FDbPaths, FStoreError, FStore, FMoreStores, FMorePaths   Writes: FDbPaths, FStore, FMoreStores, FMorePaths</para>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.OpenStore"/>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Destroy"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.DfmCallerSection"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create(const ADbPaths: TArray<string>);
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Writes: FMoreStores, FStore</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.Create"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.DfmCallerSection"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.DispatchToolsCall"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.DlOnlyFor"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.FindCallersText"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      destructor Destroy; override;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.MCP.Server.TMCPServer.HandleInitialize, DRagLint.MCP.Server.TMCPServer.HandleToolsCall, DRagLint.MCP.Server.TMCPServer.HandleToolsList, DRagLint.MCP.Server.TMCPServer.SendError, DRagLint.MCP.Server.TMCPServer.SendResult, Eof, ReadLn, SetTextCodePage, System.JSON.TJSONArray.Create/0, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.JSON.TJSONObject.GetValue, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.Trim, TJSONObject</para>
      /// <para>Complexity: 19 (cyclomatic, outer body), 63 lines (full implementation)</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.HandleInitialize"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.HandleToolsCall"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.HandleToolsList"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.SendError"/>
      /// <seealso cref="DRagLint.MCP.Server.TMCPServer.SendResult"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure Run;
  end;

implementation

uses
  DRagLint.CLI.Support, { NormalizeFindings; first, so that no name of it hides one of the units below }
  DRagLint.Wiring,
  DRagLint.Diagnostics.AstChecks,
  DRagLint.Diagnostics.CompileCheck,
  DRagLint.Resolver.TypeAt,
  DRagLint.Context.Bundler,
  System.SysUtils,
  DRagLint.CLI.RenewHint,
  DRagLint.CLI.PathConditions, { the conditional list of shortest_path }
  DRagLint.Core.JsonFile, { JsonDocText }
  DRagLint.Refactor.RenameProof,
  DRagLint.Refactor.MultiProjectRename,
  DRagLint.Core.Notices,
  DRagLint.Lint.RuleGuard,
  Winapi.Windows
  , DRagLint.Index.LibraryOracle { 1.69 CTXLIB1: get_context_bundle binds the served libraries by default }
  , DRagLint.Query.CopyShadow { 1.67 COND-READ: find_symbol / find_usages drop a library row of a copied unit }
  , DRagLint.Query.NamedInStrings
  , DRagLint.Query.DfmRefs { 2.7 MCPCLI27: find_callers lists the .dfm bindings }
  , FireDAC.Comp.Client
  , DRagLint.Query.ProjectNotes { 1.67 COND-DOC: get_symbol_doc lists every build's notes + the divergence line }
  , System.Math
  , System.StrUtils
  , System.Generics.Defaults
  , DRagLint.Storage.IndexAge { EIndexTooOld, the note on an index of an older version }
  , DRagLint.Core.Versions { INDEXER_FINGERPRINT_META_KEY }
  , DRagLint.Core.IndexRunState  // dl:unit DRagLint.Core.IndexRunState accepted -- the schema_meta key travels with the parser and the wording of its value
  , DRagLint.Storage.Schema { 150 SC: IsSchemaReadable, the read gate of OpenStore }  // dl:unit DRagLint.Storage.Schema accepted -- 150 SC: SCHEMA_READ_MIN (and SCHEMA_VERSION) are the read-compat bounds every read gate compares; they travel with the schema
  , DRagLint.Doc.Regions
  , DRagLint.Query.Implementors { get_implementors (interface report, 1.40) }
  , DRagLint.Query.ExceptionFacts { get_exception_facts (wave 148 D1) }
  , DRagLint.Query.HappensBefore.Types { check_init (1.52 HBMCP): the answer contract }
  , DRagLint.Query.HappensBefore.Render { check_init: the same JSON as `check-init --json` }
, DRagLint.Query.HappensBefore { check_init (1.52 HBSOLVER): CheckInit, the solver }
  , DRagLint.Query.Callers   { Gitea #31: the CLI's resolved callers and name filters }
  , DRagLint.Index.Freshness { Gitea #34: the freshness note of the store a tool reads }
  , DRagLint.Query.GroupMcp { find_callers / get_impact with group }
  , DRagLint.Query.UsageScope { find_usages (1.52 FUSCOPE): the four scopes, shared with the CLI and the LSP }
  , DRagLint.Query.Flow.Route { 2.8 FLOW28: run_time of shortest_path and get_neighbors }
  , DRagLint.Query.CallPath { shortest_path (1.69 GRAPHIFY-5): the call-path walk, shared with the CLI }
  , DRagLint.CLI.Unreadable { 2.7 LOCK27: a file another program holds is named in the answer }
  , DRagLint.Core.Encoding { ESourceUnreadable }
  , DRagLint.MCP.CliTools { 2.1 MCPTOOLS: the tools that are a command-line verb (find_unit, search_text, outline ...) }
  , DRagLint.MCP.GraphTools { 2.1 G05: god_nodes, get_community, graph_stats }
  , DRagLint.Doc.FromBase { get_symbol_doc: the text of the base }
  , DRagLint.Query.HandlerNotes { get_symbol_doc (1.69 FPORM-B): the note of an undocumented form handler }
  ;

/// <summary>The find_usages answer (1.52 FUSCOPE): the usages of a name or of the
/// symbol at a position, in one of the four scopes, as text.</summary>
/// <param name="AHome">The project's store; must not be nil.</param>
/// <param name="AHomePath">Its database path ('' when unknown).</param>
/// <param name="AName">The name; '' takes the identifier at AFile:ALine:ACol.</param>
/// <param name="AFile">The source file of the position, or ''.</param>
/// <param name="ALine">1-based line, 0 = no position.</param>
/// <param name="ACol">1-based column, 0 = any on the line.</param>
/// <param name="AScope">The scope asked for.</param>
/// <param name="AGroup">The .groupproj scope group reads, or ''.</param>
/// <param name="AOpen">Opens another database read-only; nil result = skipped.</param>
/// <returns>A header naming the scope answered (and what it is bound to), a note when
/// it is not the one asked, one line per declaration and per usage row
/// (bucket file:line:col), and the databases read. Same rules as `usages --scope`.</returns>
function UsagesText(const AHome: ISymbolStore; const AHomePath, AName, AFile: string; ALine, ACol: Integer;  // dl:ok too-many-parameters@3f3e -- REVIEWED 2026-11-18 FUSCOPE: the find_usages tool arguments one for one; a record would be filled at its single call site only
  AScope: TUsageScope; const AGroup: string; const AOpen: TFunc<string, ISymbolStore>): string;
begin
  var Name: string:= AName;
  var HasPos: Boolean:= (AFile <> '') and (ALine > 0);
  if (Name = '') and HasPos then Name:= IdentifierAtFilePosition(AFile, ALine, ACol);
  if Name = '' then Exit('find_usages: no name and no identifier at the position');
  var Scope: TUsageScope:= AScope;
  var Note: string:= '';
  var B: TUsageBinding:= Default(TUsageBinding);
  if Scope = usSymbol then
  begin
    if HasPos then
    begin
      B:= BindUsageAt(AHome, ExpandFileName(AFile), Copy(Name, LastDelimiter('.', Name) + 1, MaxInt), ALine, ACol);
      if B.Bound and not B.HasDecl then Name:= B.QName
      else if not B.Bound then
      begin
        Scope:= usProject;
        Note:= Format('nothing is bound at %s:%d; answered scope project', [AFile, ALine]);
      end;
    end
    else if not Name.Contains('.') then
    begin
      Scope:= usProject;
      Note:= USAGE_NOTE_BARE_NAME;
    end;
  end;
  if Scope <> usSymbol then Name:= Copy(Name, LastDelimiter('.', Name) + 1, MaxInt);
  var Stores: TArray<ISymbolStore>:= [AHome];
  var Paths : TArray<string>:= [AHomePath];
  if Scope in [usGroup, usEverywhere] then
  begin
    var WideNote: string;
    for var D: string in UsageScopeDbs(Scope, [AHomePath], AGroup, '', WideNote) do
    begin
      if SameText(D, ExpandFileName(AHomePath)) or not Assigned(AOpen) then Continue;
      var Extra: ISymbolStore:= AOpen(D);
      if Extra = nil then
      begin
        AddUnreadIndex(WideNote, D);
        Continue;
      end;
      Stores:= Stores + [Extra];
      Paths := Paths + [D];
    end;
    if WideNote <> '' then Note:= WideNote;
  end;
  var Shadow: ICopyShadow:= LoadShadow(Stores); { 1.67 COND-READ: group / everywhere merge a library with its project copy }
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    SB.Append(Format('usages of "%s" -- scope %s', [Name, USAGE_SCOPE_NAMES[Scope]]));
    if B.Bound then SB.Append(' (' + B.QName + ')');
    SB.AppendLine;
    if Note <> '' then SB.AppendLine('note: ' + Note + ' (asked ' + USAGE_SCOPE_NAMES[AScope] + ')');
    for var St: ISymbolStore in Stores do
    begin
      var Decls: TArray<TSymbol>;
      var Refs : TArray<TReference>;
      if (Scope = usSymbol) and B.HasDecl then Refs:= BoundUsageRefs(St, B, Decls)
      else
      begin
        Decls:= St.FindSymbolsByExactName(Name);
        Refs := UsageRefsForName(St, Name, Decls);
      end;
      Refs:= WithArgumentUse(St, Refs, Decls);
      for var D: TSymbol in KeepSymbols(Shadow, St.DbPath, St, Decls) do
        SB.AppendLine(Format('declaration %s  %s:%d', [D.QualifiedName, St.GetFilePath(D.FileId), D.StartLine]));
      for var R: TReference in KeepRefs(Shadow, St.DbPath, St, Refs) do
        SB.AppendLine(Format('%s  %s:%d:%d%s%s', [UsageBucketIn(R, Decls), St.GetFilePath(R.FileId), R.StartLine, R.StartCol,
          (if R.AccessMode = ACCESS_MAYBE_BY_REFERENCE then '  [' + R.AccessMode + ']' else ''), (if R.ResolvedBy = RESOLVED_BY_LSP then LSP_EDGE_TAG else '')]));
    end;
    SB.Append('databases: ' + string.Join('; ', Paths));
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

const
  { JSON-RPC 2.0 implementation-defined server error: the tool could not answer
    (no store, store refused). }
  JSONRPC_SERVER_ERROR = -32000;
  { Beside the find_ tools: they answer over many files and go on without one that cannot be read, as their commands do. }
  SKIPPING_TOOLS: array[0..2] of string = ('lint', 'run_ast_checks', 'search_text');
  JSONRPC_INVALID_PARAMS = -32602; { a missing or unknown argument }
  JSONRPC_UNKNOWN_METHOD = -32601;

  { get_neighbors bounds: the hop radius a client may ask for and the row cap. }
  NEIGHBOR_MAX_HOPS = 3;
  NEIGHBOR_MAX_ROWS = 200;

  { The MCP initialize `instructions`: shown to the client's model. Same rule as
    the CLI's own "index first" guidance. ASCII only. }
  MCP_INSTRUCTIONS =
    'drag-lint first: for any question about Delphi/Pascal code in this project (where a symbol is declared, '
    + 'who calls it, what a change would break, which unit to add to uses, what a message says), ask this server '
    + 'BEFORE grepping or reading whole files. Where is X: find_symbol. Who calls X: find_callers; what X calls: '
    + 'find_callees. What a change breaks: get_impact, get_neighbors. Before editing X: get_context_bundle. Which unit to '
    + 'add to uses: find_unit. Message, caption or SQL text: search_text. What a file contains: outline. Who uses a '
    + 'unit: get_unit_usage. To see what a refactoring would change without changing it: safe_delete, extract_method, '
    + 'extract_interface, lazy_init, narrow_param, unwith, create_enum_helper, move_member, create_overload, extract_superclass (plan only, they never write). How to cut a data module into smaller ones (plan only): datamodule_split_plan, and the edits of one part: datamodule_split_preview. Where DL binds fewer calls than DelphiLSP, and where the two disagree (read-only, writes nothing): lsp_stats. Uses entries that can move or go: uses_audit; circular units: unit_cycles; a '
    + 'multi-level call tree: call_tree; what a type descends from: type_ancestors; who helps a type: helpers_of; did A happen before B: happens_before; what can run after a routine, through messages and timers too: flow; with many lint findings, where to start: repair_order; what nothing uses: find_deadcode; how large and complex the code is: metrics. If an answer looks short or empty, or carries a note that files changed, the index may be '
    + 'stale: ask index_status, call reindex with the .dproj (it writes the index, never a source file), then ask again '
    + 'rather than falling back to grep silently. Never open the .sqlite file yourself: these tools and the drag-lint '
    + 'command line are the supported ways to read it.';

/// <summary>The get_neighbors answer: the call-graph neighbourhood of AQName as JSON.</summary>
/// <param name="AStore">The store to read; must not be nil.</param>
/// <param name="AQName">Qualified symbol name; an unknown name yields an empty list.</param>
/// <param name="AHops">Hop radius, already clamped to 1..NEIGHBOR_MAX_HOPS.</param>
/// <param name="ARunTime">True adds run_time_links: what the symbol starts without a direct call.</param>
/// <returns>{"qname":..,"hops":N,"neighbors":[{"qname":..,"hop":N}],"omitted":N}; sorted by hop then name,
/// capped at NEIGHBOR_MAX_ROWS with "omitted" the count dropped by the cap.</returns>
/// <remarks>Read-only. Wraps ISymbolStore.FindSymbolsWithinHops (callers and callees alike).</remarks>
function NeighborsText(const AStore: ISymbolStore; const AQName: string; AHops: Integer; ARunTime: Boolean): string;
var
  Seeds: TArray<TSymbol>;
  Rows : TList<TSymbolHop>;
  Seen : TDictionary<string, Integer>;
  S    : TSymbol;
  H    : TSymbolHop;
  Cur  : Integer;
  Arr  : TJSONArray;
  Obj  : TJSONObject;
  Item : TJSONObject;
  I    : Integer;
begin
  Seen:= TDictionary<string, Integer>.Create;
  Rows:= TList<TSymbolHop>.Create;
  try
    Seeds:= AStore.FindSymbolsByQualifiedName(AQName);
    for S in Seeds do
      for H in AStore.FindSymbolsWithinHops(S.Id, AHops, False) do
        if (not Seen.TryGetValue(H.QualifiedName, Cur)) or (H.Hop < Cur) then Seen.AddOrSetValue(H.QualifiedName, H.Hop);
    for var P in Seen do
    begin
      H.QualifiedName:= P.Key;
      H.Hop          := P.Value;
      Rows.Add(H);
    end;
    Rows.Sort(TComparer<TSymbolHop>.Construct(
      function(const L, R: TSymbolHop): Integer
      begin
        Result:= L.Hop - R.Hop;
        if Result = 0 then Result:= CompareText(L.QualifiedName, R.QualifiedName);
      end));
    Obj:= TJSONObject.Create;
    try
      Arr:= TJSONArray.Create;
      Obj.AddPair('qname', AQName);
      Obj.AddPair('hops', TJSONNumber.Create(AHops));
      Obj.AddPair('neighbors', Arr);
      for I:= 0 to Min(Rows.Count, NEIGHBOR_MAX_ROWS) - 1 do
      begin
        Item:= TJSONObject.Create;
        Item.AddPair('qname', Rows[I].QualifiedName);
        Item.AddPair('hop', TJSONNumber.Create(Rows[I].Hop));
        Arr.AddElement(Item);
      end;
      Obj.AddPair('omitted', TJSONNumber.Create(Max(Rows.Count - NEIGHBOR_MAX_ROWS, 0)));
      if ARunTime then
      begin
        var SeedIds: TArray<Int64>:= nil;
        for S in Seeds do SeedIds:= SeedIds + [S.Id];
        Obj.AddPair('run_time_links', FlowNeighborsJson(AStore, SeedIds, AHops));
      end;
      Result:= Obj.ToJSON;
    finally
      Obj.Free;
    end;
  finally
    Rows.Free;
    Seen.Free;
  end;
end; // function

/// <summary>The shortest_path answer (1.69 GRAPHIFY-5): the fewest-hop call path from AFrom to ATo as JSON,
/// the same walk as `drag-lint call-path` (DRagLint.Query.CallPath.FindShortestCallPath).</summary>
/// <param name="AStore">The store to read; must not be nil.</param>
/// <param name="AFrom">Source routine, a bare or a qualified name.</param>
/// <param name="ATo">Target routine, a bare or a qualified name.</param>
/// <param name="AMaxDepth">Hop cap, already clamped to 1..CALL_PATH_DEFAULT_DEPTH.</param>
/// <param name="ACallsOnly">True drops address-of edges (call-path --calls-only).</param>
/// <param name="ARunTime">True counts messages, timers, events, forms, threads and datasets as steps and adds links.</param>
/// <returns>{"from":..,"to":..,"found":B,"hops":N,"path":[qname,..],"conditional":[..]}; conditional = the calls of the path that run only under a
/// condition, as call-path --json gives them; found false = an empty path and hops -1
/// (no path within the cap is an answer, not an error).</returns>
/// <exception cref="Exception">Raised when AFrom or ATo names no symbol; HandleToolsCall answers it as isError.</exception>
/// <remarks>Read-only.</remarks>
function ShortestPathText(const AStore: ISymbolStore; const AFrom, ATo: string; AMaxDepth: Integer;
  ACallsOnly, ARunTime: Boolean): string;
begin
  var FromIds: TArray<Int64>:= ResolveCallPathEndpoint(AStore, AFrom);
  if Length(FromIds) = 0 then
    raise Exception.CreateFmt('shortest_path: symbol not found: %s', [AFrom]);  // dl:ok raise-bare-exception@1e82 -- HandleToolsCall's contract: every tool failure raises Exception and is mapped to an isError answer (GitHub #20)
  var ToIds: TArray<Int64>:= ResolveCallPathEndpoint(AStore, ATo);
  if Length(ToIds) = 0 then
    raise Exception.CreateFmt('shortest_path: symbol not found: %s', [ATo]);  // dl:ok raise-bare-exception@cfd9 -- HandleToolsCall's contract: every tool failure raises Exception and is mapped to an isError answer (GitHub #20)
  var Route: TFlowRoute:= Default(TFlowRoute);
  if ARunTime then Route:= FindFlowRoute(AStore, FromIds, ToIds, AMaxDepth)
  else
  begin
    Route.CallIds:= FindShortestCallPath(AStore, FromIds, ToIds, AMaxDepth, ACallsOnly);
    for var Id: Int64 in Route.CallIds do Route.Names:= Route.Names + [AStore.GetSymbolById(Id).QualifiedName];
  end;
  var Obj: TJSONObject:= TJSONObject.Create;
  try
    var Arr: TJSONArray:= TJSONArray.Create;
    Obj.AddPair('from', AFrom);
    Obj.AddPair('to', ATo);
    Obj.AddPair('found', TJSONBool.Create(Length(Route.Names) > 0));
    Obj.AddPair('hops', TJSONNumber.Create(Length(Route.Names) - 1));
    Obj.AddPair('path', Arr);
    for var Name: string in Route.Names do Arr.Add(Name);
    if ARunTime then Obj.AddPair('links', Route.LinksJson);
    Obj.AddPair('conditional', PathConditionsJson(ConditionsOnPath(AStore.DbPath, AStore, Route.CallIds, ACallsOnly and not ARunTime)));
    Result:= Obj.ToJSON;
  finally
    Obj.Free;
  end;
end; // function

constructor TMCPServer.Create(const ADbPaths: TArray<string>);
var
  I: Integer;
begin
  inherited Create;
  FDbPaths:= ADbPaths;
  if Length(FDbPaths) > 0 then
  begin
    { READ-ONLY, NO MIGRATE (Gitea #34). The server answers questions; it used
      to open the shared index for WRITING and migrate it on every start, while
      every read verb of the CLI opens it query_only and refuses an old schema. }
    FStore:= OpenStore(FDbPaths[0], FStoreError);
    if FStore = nil then
    begin
      Writeln(ErrOutput, 'drag-lint serve: ' + FStoreError);
      Flush(ErrOutput);
    end;
  end;
  { v151 SERVE (OQ3): every further database is OPENED, not only named. Until 1.50
    they were held and ignored (with a stderr WARNING), so a question about a library
    routine answered "nothing found" although the configured library holds it. The
    served list is NAMED on stderr (never stdout, the JSON-RPC stream), so a reader
    can see which corpus answers; one that fails to open says why and is skipped. }
  if Length(FDbPaths) > 1 then
  begin
    for I:= 1 to High(FDbPaths) do
    begin
      if SameText(FDbPaths[I], FDbPaths[0]) then Continue;
      var MoreError: string;
      var More:= OpenStore(FDbPaths[I], MoreError);
      if More = nil then
      begin
        Writeln(ErrOutput, 'drag-lint serve: ' + MoreError + ' -- not served');
        Continue;
      end;
      FMoreStores:= FMoreStores + [More];
      FMorePaths := FMorePaths + [FDbPaths[I]];
    end;
    Writeln(ErrOutput, Format('drag-lint serve: serving %d database(s):', [Ord(FStore <> nil) + Length(FMorePaths)]));
    if FStore <> nil then Writeln(ErrOutput, '  ' + FDbPaths[0]);
    for var P: string in FMorePaths do Writeln(ErrOutput, '  ' + P);
    Flush(ErrOutput);
  end;
end;

destructor TMCPServer.Destroy;
begin
  FMoreStores:= nil;
  FStore:= nil;
  inherited;
end;

class procedure TMCPServer.SendRaw(const AText: string);  // dl:ok method-order@7a60 -- REVIEWED 2026-12-06 INTFIX-167 ITEM2: carried from 1.66 (the line was only touched by LOOPZERO-DL); moving method bodies is a move-only refactor with a merge-conflict cost, out of scope for a lint pass
var
  Bytes  : TBytes;
  Done   : DWORD ;
  Written: DWORD ;
begin
  // UTF-8 BYTES straight to the stdout handle, after whatever the text layer
  // holds. Not through Write: that re-encodes to the Output code page, which is
  // UTF-8 itself under --output-encoding utf8 and would encode twice (Gitea #35).
  // GetStdHandle, not TTextRec(Output).Handle: the RTL opens Output on its first
  // write, so before one that handle is 0.
  Bytes:= TEncoding.UTF8.GetBytes(AText + #10);
  try
    Flush(Output);
  except  // dl:ok try-except-swallowed@767f -- 1.40: a closed pipe makes Flush raise; the write below reports it by returning
    on Exception do ; // dl:ok empty-on-handler@17b2 -- 1.40: same; nobody is left to answer
  end;
  Done:= 0;
  while Done < DWORD(Length(Bytes)) do
  begin
    // a failed write is a client that closed the pipe: nobody is left to answer
    if not WriteFile(GetStdHandle(STD_OUTPUT_HANDLE), Bytes[Done], DWORD(Length(Bytes)) - Done, Written, nil) or (Written = 0) then Exit;
    Inc(Done, Written);
  end;
end;

procedure TMCPServer.SendResult(const AId: TJSONValue; const AResult: TJSONValue);
var
  Reply: TJSONObject;
  Wire : string     ;
begin
  Reply:= TJSONObject.Create;
  try
    Reply.AddPair('jsonrpc', '2.0');
    if AId <> nil then Reply.AddPair('id', AId.Clone as TJSONValue)
    else Reply.AddPair('id', TJSONNull.Create);
    Reply.AddPair('result', AResult);
    Wire:= Reply.ToJSON;
    SendRaw(Wire);
  finally
    Reply.Free;
  end;
end;

procedure TMCPServer.SendError(const AId: TJSONValue; ACode: Integer; const AMessage: string);
var
  Reply: TJSONObject;
  Err  : TJSONObject;
begin
  Reply:= TJSONObject.Create;
  try
    Reply.AddPair('jsonrpc', '2.0');
    if AId <> nil then Reply.AddPair('id', AId.Clone as TJSONValue)
    else Reply.AddPair('id', TJSONNull.Create);
    Err:= TJSONObject.Create;
    Err.AddPair('code', TJSONNumber.Create(ACode));
    Err  .AddPair('message', AMessage);
    Reply.AddPair('error'  , Err     );
    SendRaw(Reply.ToJSON);
  finally
    Reply.Free;
  end;
end; // procedure

procedure TMCPServer.HandleInitialize(const AId: TJSONValue);
var
  Res : TJSONObject;
  Caps: TJSONObject;
  Info: TJSONObject;
begin
  Res:= TJSONObject.Create;
  Res.AddPair('protocolVersion', '2024-11-05');
  Caps:= TJSONObject.Create;
  Caps.AddPair('tools', TJSONObject.Create);
  Res.AddPair('capabilities', Caps);
  Info:= TJSONObject.Create;
  { NOT a literal, for the reason DRAGLINT_VERSION exists: an MCP client shows
    serverInfo in its logs, and the hardcoded copy here had drifted about forty
    releases behind the CLI banner. Core.Model's own doc-comment names the LSP
    and the CLI as the consumers -- this server was simply missed. }
  Info.AddPair('name'      , 'drag-lint'      );
  Info.AddPair('version'   , DRAGLINT_VERSION );
  Res .AddPair('serverInfo', Info             );
  { Guidance a client shows its model (MCP 'instructions'): ask the index first. }
  Res .AddPair('instructions', MCP_INSTRUCTIONS);
  SendResult(AId, Res);
end;

class function TMCPServer.ToolDescriptor(const AName, ADesc, ASchemaJSON: string): TJSONObject;
var
  Schema: TJSONValue;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('name'       , AName);
  Result.AddPair('description', ADesc);
  Schema:= TJSONObject.ParseJSONValue(ASchemaJSON);
  if Schema = nil then Schema:= TJSONObject.Create;
  Result.AddPair('inputSchema', Schema);
end;

class function TMCPServer.ToolDescriptor(const ACliTool: string): TJSONObject;
begin
  Result:= ToolDescriptor(ACliTool, CliToolDescription(ACliTool), CliToolSchema(ACliTool));
end;

procedure TMCPServer.HandleToolsList(const AId: TJSONValue);
var
  Res  : TJSONObject;
  Tools: TJSONArray ;
begin
  Res  := TJSONObject.Create;
  Tools:= TJSONArray .Create;

  Tools.AddElement(ToolDescriptor(
      'find_symbol', 'USE FOR "where is X declared / what is its signature" -- instead of grep. '
        + 'Find Delphi/Pascal symbols by exact name (with fuzzy fallback) or by ' + 'qualified name (e.g. UnitName.TClass.MethodName). Returns matching '
        + 'symbols with file:line:col.',
      '{"type":"object","properties":{' + '"name":{"type":"string","description":"Bare symbol name"},' + '"qname":{"type":"string","description":"Qualified name"}'
        + '},"additionalProperties":false}'));

  Tools.AddElement(ToolDescriptor(
      'find_callers', 'USE FOR "who calls Y" -- pass the BARE member name (Bar, not TFoo.Bar). '
        + 'Find the callers of a method/event-handler (bare or qualified name), resolved through the '
        + 'call graph like `query find-callers --resolved`: one row per caller with file:line and confidence; a '
        + 'routine passed as a value is marked [callback] [address]; .dfm event and component bindings are listed apart, '
        + 'not as calls (calls_only leaves all of those out). Only when nothing resolves does it fall back to '
        + 'references by name (said so; may include homonyms). When context > 0 each result includes surrounding '
        + 'source lines.',
      '{"type":"object","properties":{' + '"name":{"type":"string","description":"Callee/handler name"},'
        + '"context":{"type":"integer","description":"Number of surrounding source lines to include (optional, default 0)"},'
        + '"group":{"type":"string","description":"Optional: ask several projects at once: a group of the manifest (indexes.groups), a .groupproj, or all; the answer names the index of each row and every index that could not answer (CLI --group)"},'
        + '"receiver_type":{"type":"string","description":"Optional: keep only the call sites whose receiver''s static type matches this type name, qualified name or * / ? mask (case-insensitive), like query find-callers --receiver-type"},'
        + '"dl_only":{"type":"boolean","description":"Optional: answer from the reproducible DL edges alone, hiding call edges bound from DelphiLSP type facts (CLI --dl-only)"},'
        + '"calls_only":{"type":"boolean","description":"Optional: list calls only, without address-of sites, [callback] rows and .dfm bindings (CLI --calls-only); no effect with receiver_type"}' + '},"required":["name"],"additionalProperties":false}'
    ));

  Tools.AddElement(ToolDescriptor(
      'find_usages', 'USE FOR "where is X used" (reads, writes, calls, type uses, ...). Scope (same words as '
        + '`usages --scope`): symbol (default) = the declaration a position (file/line/col) or a qualified name is '
        + 'BOUND to, in this project; project = every object of the name in this project; group = the name in every '
        + 'project of a .groupproj; everywhere = the name in every index the manifest knows. A bare name with no '
        + 'position binds nothing and is answered as scope project (said so).',
      '{"type":"object","properties":{' + '"name":{"type":"string","description":"Bare or qualified name (optional when file+line are given)"},'
        + '"file":{"type":"string","description":"Source file of the position (optional)"},'
        + '"line":{"type":"integer","description":"1-based line of the position (optional)"},'
        + '"col":{"type":"integer","description":"1-based column of the position (optional)"},'
        + '"scope":{"type":"string","enum":["symbol","project","group","everywhere"],"description":"Default symbol"},'
        + '"group":{"type":"string","description":"The .groupproj scope group reads (optional)"},'
        + '"dl_only":{"type":"boolean","description":"Optional: answer from the reproducible DL edges alone, hiding call edges bound from DelphiLSP type facts (CLI --dl-only)"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional)"}' + '},"additionalProperties":false}'));

  Tools.AddElement(ToolDescriptor(
      'lint', 'Run the linter on a file or folder. Returns each finding with rule id, ' + 'severity, file:line:col, and message: the answer of `drag-lint lint <path>` '
        + 'on the served database that holds the file, with the project''s lint settings; a finding reviewed with a dl:ok comment is not reported. '
        + 'Rules of your own (*.dlrule.json) of a project run only after the user has allowed them.',
      '{"type":"object","properties":{' + '"path":{"type":"string","description":"File or folder to lint"}' + '},"required":["path"],"additionalProperties":false}'));

  Tools.AddElement(ToolDescriptor(
      'get_symbol_doc', 'Return the structured doc comment for a Delphi symbol by its qualified ' + 'name. Returns format, summary, params, returns, exceptions, since, '
        + 'deprecated flag, and raw_block; when the loaded indexes compile the unit differently (conditional defines), '
        + 'also project_notes (each build''s notes under its project label) and conditional_divergence. An undocumented '
        + 'form event handler answers with its handler-notes line as summary and doc_source "handler-notes".', '{"type":"object","properties":{' + '"qname":{"type":"string","description":"Qualified symbol name (e.g. Unit.TClass.Method)"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional if --db passed at startup)"}' + '},"required":["qname"]}'));

  Tools.AddElement(ToolDescriptor(
      'find_by_doc_tag', 'Find symbols whose doc comment has a given tag. Supported tags: ' + '"deprecated" (symbols marked deprecated) and "since" (symbols with '
        + 'a @since / <since> annotation).', '{"type":"object","properties":{' + '"tag":{"type":"string","description":"Tag to search: deprecated | since"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional)"}' + '},"required":["tag"]}'));

  Tools.AddElement(ToolDescriptor(
      'find_undocumented', 'Find symbols that have no doc comment. Optionally filter by symbol kind ' + '(method, function, procedure, class, ...) and restrict to public symbols.',
      '{"type":"object","properties":{' + '"kind":{"type":"string","description":"Symbol kind filter (optional)"},'
        + '"public_only":{"type":"boolean","description":"Only include public symbols (optional)"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional)"}' + '}}'));

  Tools.AddElement(ToolDescriptor(
      'get_impact', 'USE FOR "what would a change to X break". Return the transitive blast-radius of a symbol: how many callers and ' + 'units are impacted at each depth level. Uses a recursive CTE over the '
        + 'refs table. Input: qualified name (last segment used for lookup) and ' + 'optional depth (default 3).',
      '{"type":"object","properties":{' + '"qname":{"type":"string","description":"Qualified symbol name (e.g. Unit.TClass.Method)"},'
        + '"depth":{"type":"integer","description":"Maximum recursion depth (optional, default 3)"},'
        + '"group":{"type":"string","description":"Optional: ask several projects at once: a group of the manifest (indexes.groups), a .groupproj, or all; the answer names the index of each row and every index that could not answer (CLI --group)"},'
        + '"dl_only":{"type":"boolean","description":"Optional: answer from the reproducible DL edges alone, hiding call edges bound from DelphiLSP type facts (CLI --dl-only)"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional)"}' + '},"required":["qname"]}'));

  Tools.AddElement(ToolDescriptor(
      'get_neighbors', 'The call-graph neighbourhood of one symbol: every symbol reachable within hops (1..3, default 1) '
        + 'over resolved call edges, callers and callees alike, each with its fewest hops. Bounded: at most 200 rows, '
        + 'with the number omitted by that cap stated.',
      '{"type":"object","properties":{' + '"qname":{"type":"string","description":"Qualified symbol name (e.g. Unit.TClass.Method)"},'
        + '"hops":{"type":"integer","description":"Hop radius 1..3 (optional, default 1)"},'
        + '"run_time":{"type":"boolean","description":"Add run_time_links: what the symbol starts by messages, timers, events, forms, threads and datasets (optional, default false)"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional)"}' + '},"required":["qname"]}'));

  { 1.69 GRAPHIFY-5: the fewest-hop call path, the same walk as the CLI `call-path`. }
  Tools.AddElement(ToolDescriptor(
      'shortest_path', 'The shortest call path from one routine to another: the fewest hops over resolved call '
        + 'edges (and interface -> implementing method), source first. found false with an empty path when none '
        + 'exists within max_depth; an unknown name is an error. conditional lists the calls of the path that run only '
        + 'under a condition (from, to, at, only_when; condition_not_read when the source changed after it was indexed). path, links and conditional are those of drag-lint call-path --json; '
        + 'from, to and hops are added.',
      '{"type":"object","properties":{' + '"from":{"type":"string","description":"Source routine, bare or qualified name"},'
        + '"to":{"type":"string","description":"Target routine, bare or qualified name"},'
        + '"max_depth":{"type":"integer","description":"Hop cap 1..20 (optional, default 20)"},'
        + '"calls_only":{"type":"boolean","description":"Walk call edges only, not address-of edges (optional, default false)"},'
        + '"run_time":{"type":"boolean","description":"Count messages, timers, events, forms, threads and datasets as steps too and add links (optional, default false; wins over calls_only)"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional)"}' + '},"required":["from","to"]}'));

  { 2.1 G05: the graph tools, the same answers as `report --json` and `communities --json`. }
  Tools.AddElement(ToolDescriptor(
      'god_nodes', 'The god nodes of the project: the routines (or, with level unit, the units) whose degree is far above '
        + 'the rest (mean + 3 sd), most connected first, each with fan-in, fan-out and role. The rows of drag-lint report '
        + '--json. Bounded: at most 200 rows (limit lowers it), with the number omitted by the cap stated.',
      '{"type":"object","properties":{' + '"limit":{"type":"integer","description":"Rows wanted, 1..200 (optional, default 200)"},'
        + '"level":{"type":"string","enum":["routine","unit"],"description":"routine (default) or unit"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional)"}' + '}}'));

  Tools.AddElement(ToolDescriptor(
      'get_community', 'The community (group of units that use each other, found by the Louvain method) that holds a unit '
        + 'or one of its routines: its label, folder, size, cohesion and members (at most 200, the omitted count stated). '
        + 'The same members as drag-lint communities --json. An unknown name is found false with an empty list, not an error.',
      '{"type":"object","properties":{' + '"qname":{"type":"string","description":"Unit name, or a qualified routine or type name (Unit.TClass.Method)"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional)"}' + '},"required":["qname"]}'));

  Tools.AddElement(ToolDescriptor(
      'graph_stats', 'The size of the project graph at a glance: own files, units, links between them, isolated units, '
        + 'communities, routines, call edges and the number of god nodes and god units. Counts of drag-lint communities '
        + '--json and report --json.',
      '{"type":"object","properties":{' + '"db":{"type":"string","description":"Path to .sqlite database (optional)"}' + '}}'));
  { D1 (wave 148): the raise / handle facts, the same reader and JSON as `exception-facts --json. }
  Tools.AddElement(ToolDescriptor(
      'get_exception_facts', 'Which routine raises and handles which exception type: every raise, re-raise and '
        + 'except-handler site of one routine (target) or of one type (name), each with the type, how it is known '
        + '(bound, handler, local, name, spelled, unknown) and file:line:col. Returns the JSON of '
        + 'drag-lint exception-facts --json. Exact type, no ancestry; no escape analysis.',
      '{"type":"object","properties":{' + '"target":{"type":"string","description":"A routine, qualified or by its trailing part"},'
        + '"name":{"type":"string","description":"An exception type, bare or qualified"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional)"}' + '}}'));

  { 1.52 HBMCP: the happens-before verdict, the same answer and JSON as `check-init --json`. }
  Tools.AddElement(ToolDescriptor(
      'check_init', 'Is a unit variable or field set before it is used: the verdict SET, NEVER-SET or MAY-BE-UNSET for one '
        + 'variable (target, qualified) or for the variable at a source position (at, file:line[:col]), with the routines '
        + 'and events that set it and the reason for each use. Read-only. Returns the JSON of drag-lint check-init --json.',
      '{"type":"object","properties":{' + '"target":{"type":"string","description":"Qualified variable or field (e.g. UnitA.GCache, UnitA.TFoo.FBar)"},'
        + '"at":{"type":"string","description":"file:line[:col] of a use; used when target is absent"},'
        + '"explain":{"type":"boolean","description":"Add the roots and per-use reasons (optional, default false)"},'
        + '"max_routines":{"type":"integer","description":"Most routines analysed; 0 or absent = the default budget"},'
        + '"max_seconds":{"type":"number","description":"Wall-clock cap in seconds; absent = 60, 0 = no cap. A capped answer is never SET (budget.timed_out)"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional)"}' + '}}'));
  Tools.AddElement(ToolDescriptor(
      'get_implementors', 'The interface report: for an interface, the classes implementing it (directly, '
        + 'through a derived interface, inherited from an ancestor class, or by implements delegation); for an '
        + 'interface method, the method answering it in each class (resolution clauses included); for an '
        + 'interface member, its call/read/write sites (attributed to the interface member); for a class, the '
        + 'interfaces it implements and what answers each member; for a class method, the interface members it '
        + 'answers. Returns the implementors/1 JSON document of `drag-lint implementors --json`.',
      '{"type":"object","properties":{' + '"qname":{"type":"string","description":"Interface, interface member, class or class method (qualified, IFoo.Bar, or bare)"},'
        + '"uses":{"type":"boolean","description":"Add call/use sites (always on for interface members)"},'
        + '"max_sites":{"type":"integer","description":"Cap on the listed sites (default 50; sites_total is the full count)"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional)"}' + '},"required":["qname"]}'));

  Tools.AddElement(ToolDescriptor(
      'get_wiring', 'Return framework-aware wiring edges for a name: Spring4D DI ' + 'implementations (interface -> impl class + lifetime) and resolve-sites, '
        + 'plus DFM event handlers (a form''s methods bound to component events). ' + 'Pass an interface name for DI, or a form/class name for event handlers. '
        + 'Answers "which class does the container bind IFoo to / where is it resolved / what handles this ' + 'form''s events" in one call. '
        + 'Spring4D registrations only: for every class that implements an interface, use get_implementors.',
      '{"type":"object","properties":{' + '"qname":{"type":"string","description":"Interface name (DI) or form/class name (DFM handlers)"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional)"}' + '},"required":["qname"]}'));

  Tools.AddElement(ToolDescriptor(
      'get_surface', 'Return the public interface of a class or record: the lines of its ' + 'declaration in the interface section. By default private/strict-private '
        + 'sections are excluded. Use all_visibility to include them.',
      '{"type":"object","properties":{' + '"qname":{"type":"string","description":"Qualified class/record name (e.g. Unit.TClass)"},'
        + '"include_impl":{"type":"boolean","description":"Include implementation bodies (optional, default false)"},'
        + '"all_visibility":{"type":"boolean","description":"Include private sections (optional, default false)"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional)"}' + '},"required":["qname"]}'));

  Tools.AddElement(ToolDescriptor(
      'get_slice', 'Return a minimal, self-contained slice of the source unit for a given ' + 'class: unit header, class declaration, and implementation bodies for '
        + 'each method. Useful for LLM context with only the relevant code.',
      '{"type":"object","properties":{' + '"qname":{"type":"string","description":"Qualified class name (e.g. Unit.TClass)"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional)"}' + '},"required":["qname"]}'));

  Tools.AddElement(ToolDescriptor(
      'get_context_bundle',
      'USE FOR "modify / understand X without reading the whole file" -- the first call before editing a symbol. '
        + 'Return a curated context bundle for a symbol as JSON: the summary counts plus the content -- doc, '
        + 'class surface, impl slice, callers with their context and the impact summary. Useful for preparing '
        + 'minimal AI-ready context for refactoring, inspection, or deletion tasks.',
      '{"type":"object","properties":{' + '"task":{"type":"string","description":"Task description (verb qname, e.g. \"modify Foo.Bar\")"},'
        + '"qname":{"type":"string","description":"Qualified symbol name (e.g. Unit.TClass.Method)"},'
        + '"verb":{"type":"string","description":"Action verb: modify|inspect|refactor|delete|extend (default modify)"},'
        + '"caller_context":{"type":"integer","description":"Number of surrounding source lines for each caller (optional, default 3)"},'
        + '"max_callers":{"type":"integer","description":"Maximum number of callers to include (optional, default 5)"},'
        + '"max_body_tokens":{"type":"integer","description":"Body budget in estimated tokens for a whole TYPE target (optional, default 20000; 0 = uncapped). Over the budget, the lowest-ranked method bodies are listed as header + line range under omitted_bodies and their member docs leave the class surface; a member target is never cut"},'
        + '"full_surface":{"type":"boolean","description":"Keep the auto-generated DFM component fields in the class surface (optional, default false = lean; set true only when working on the form components/DFM)"},'
        + '"library_db":{"type":"string","description":"Pass none to skip the served library stores when counting library calls (optional; by default a call the served library binds at query time is counted, json library_calls.via oracle)"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional)"}' + '},"required":["qname"]}'));

  Tools.AddElement(ToolDescriptor(
      'get_type_at_position',
      'Resolve the identifier at a given file/line/col position to a symbol in ' + 'the index. Returns token, containing symbol, resolved symbol, signature, '
        + 'and a note when the position is unresolvable (e.g. local variable).',
      '{"type":"object","properties":{' + '"file":{"type":"string","description":"Absolute or relative path to the source file"},'
        + '"line":{"type":"integer","description":"1-based line number"},' + '"col":{"type":"integer","description":"1-based column number"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional)"}' + '},"required":["file","line","col"]}'));

  Tools.AddElement(ToolDescriptor(
      'rename_symbol', 'Rename every occurrence of a Delphi symbol (declaration + all references) ' + 'by its qualified name. In dry_run mode returns the edit list without '
        + 'modifying files; otherwise proves every occurrence and writes through the compile gate (needs project; a rename it cannot prove answers applied:false with the reason). A write reads a library ONLY when library_db is passed explicitly; dry_run keeps the served-library default.',
      '{"type":"object","properties":{' + '"qname":{"type":"string","description":"Qualified name of the symbol to rename (e.g. Unit.TClass.Method)"},'
        + '"to":{"type":"string","description":"New short name for the symbol"},'
        + '"dry_run":{"type":"boolean","description":"If true, return edits without applying them (optional, default false)"},'
        + '"project":{"type":"string","description":"The .dproj the compile gate builds; required unless dry_run"},'
        + '"library_db":{"type":"string","description":"The platform library database the proof reads; a write reads a library ONLY when this is passed (never the served library); without it a proof that needs a library refuses"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional if --db passed at startup)"}' + '},"required":["qname","to"]}'));

  // v0.31: run AST-based diagnostics (no compiler required).
  Tools.AddElement(ToolDescriptor(
      'run_ast_checks', 'Run compiler-less AST diagnostics on a Delphi source file. ' + 'Checks: unbalanced begin/end, undeclared identifiers (vs symbol index). '
        + 'Works in Zed / VS Code / any editor without dcc.exe installed.',
      '{"type":"object","properties":{' + '"target":{"type":"string","description":"Absolute path to a .pas file"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional -- enables undeclared-identifier check)"}'
        + '},"required":["target"],"additionalProperties":false}'));

  // v0.26: run dcc64/msbuild and return compiler findings as JSON.
  Tools.AddElement(ToolDescriptor(
      'run_compile_check', 'SLOW, NOT read-only: spawns a compiler; prefer the delphi-build recipe. Spawn dcc64 or msbuild against a .pas or .dproj file, parse the output ' + 'for H/W/E/F diagnostic lines, and return the findings as JSON. '
        + 'When db is supplied the findings are also stored in that index (compiler_findings) ' + 'for later LSP publishDiagnostics merging, and the answer says "stored". Without db nothing is stored.',
      '{"type":"object","properties":{' + '"target":{"type":"string","description":"Absolute path to a .pas file or .dproj project"},'
        + '"msbuild_path":{"type":"string","description":"Absolute path to msbuild.exe (optional)"},'
        + '"db":{"type":"string","description":"Path to .sqlite database (optional -- stores findings)"}' + '},"required":["target"],"additionalProperties":false}'));

  { 2.1 MCPTOOLS: the command-line verbs offered as tools; name, text and schema come from their table. }
  Tools.AddElement(ToolDescriptor('find_unit'));
  Tools.AddElement(ToolDescriptor('search_text'));
  Tools.AddElement(ToolDescriptor('outline'));
  Tools.AddElement(ToolDescriptor('get_unit_usage'));
  Tools.AddElement(ToolDescriptor('find_callees'));
  Tools.AddElement(ToolDescriptor('index_status'));
  Tools.AddElement(ToolDescriptor('reindex'));
  Tools.AddElement(ToolDescriptor('change_signature'));
  { 2.1 F13: plan-only refactoring tools (refactor-preview/1); they never apply. }
  Tools.AddElement(ToolDescriptor('safe_delete'));
  Tools.AddElement(ToolDescriptor('extract_method'));
  Tools.AddElement(ToolDescriptor('extract_interface'));
  Tools.AddElement(ToolDescriptor('lazy_init'));
  Tools.AddElement(ToolDescriptor('narrow_param'));
  Tools.AddElement(ToolDescriptor('unwith'));
  Tools.AddElement(ToolDescriptor('create_enum_helper'));
  Tools.AddElement(ToolDescriptor('move_member')); { 2.1 F21 }
  Tools.AddElement(ToolDescriptor('rename_unit')); { 2.13 RENUNIT314 }
  Tools.AddElement(ToolDescriptor('create_overload')); { 2.1 F15 }
  Tools.AddElement(ToolDescriptor('extract_superclass'));
  Tools.AddElement(ToolDescriptor('datamodule_split_plan'));
  Tools.AddElement(ToolDescriptor('datamodule_split_preview'));
  Tools.AddElement(ToolDescriptor('lsp_stats')); { 2.3 SMALL23A: read-only, runs lsp-stats --no-record }
  { 2.7 MCPCLI27: read-only verbs }
  Tools.AddElement(ToolDescriptor('uses_audit'));
  Tools.AddElement(ToolDescriptor('unit_cycles'));
  Tools.AddElement(ToolDescriptor('call_tree'));
  Tools.AddElement(ToolDescriptor('type_ancestors'));
  Tools.AddElement(ToolDescriptor('helpers_of'));
  Tools.AddElement(ToolDescriptor('happens_before'));
  Tools.AddElement(ToolDescriptor('flow'));
  Tools.AddElement(ToolDescriptor('repair_order'));
  Tools.AddElement(ToolDescriptor('border_links'));
  Tools.AddElement(ToolDescriptor('find_deadcode'));
  Tools.AddElement(ToolDescriptor('metrics'));
  Tools.AddElement(ToolDescriptor('run_order'));

  Res.AddPair('tools', Tools);
  SendResult(AId, Res);
end; // procedure

class function TMCPServer.TextContent(const AText: string): TJSONArray;
var
  Obj: TJSONObject;
begin
  Result:= TJSONArray .Create;
  Obj   := TJSONObject.Create;
  Obj.AddPair('type', 'text');
  Obj.AddPair('text', AText );
  Result.AddElement(Obj);
end;

class function TMCPServer.FormatSymbols(const ASymbols: TArray<TSymbol>; const AFiles: TArray<string>): string;
var
  Sb: TStringBuilder;
begin
  Sb:= TStringBuilder.Create;
  try
    { file:line:col, as the tool description has always promised: the row used to
      carry only `line L:C`, so a caller had to search for the file separately. }
    for var I:= 0 to High(ASymbols) do  // dl:ok index-possibly-out-of-range@e579 -- REVIEWED 2026-11-19 SLZ-MARK: AFiles is parallel to ASymbols (caller contract)
      Sb.AppendLine(Format('%s %s (%s) - %s:%d:%d', [ASymbols[I].Kind.ToText, ASymbols[I].QualifiedName, ASymbols[I].Name,
        AFiles[I], ASymbols[I].StartLine, ASymbols[I].StartCol]));
    if Length(ASymbols) = 0 then Sb.AppendLine('No matches.')
    else Sb.AppendLine(Format('%d match(es).', [Length(ASymbols)]));
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

function TMCPServer.FormatReferences(const ARefs: TArray<TReference>): string;
var
  R   : TReference    ;
  Sb  : TStringBuilder;
  Path: string        ;
begin
  Sb:= TStringBuilder.Create;
  try
    for R in ARefs do
    begin
      Path:= FStore.GetFilePath(R.FileId);
      Sb.AppendLine(Format('%s:%d:%d  %s  [%s]%s', [Path, R.StartLine, R.StartCol, R.NameText, R.Kind,
        (if R.EdgeKind <> '' then '  [' + R.EdgeKind + ']' else '') + (if R.ResolvedBy = RESOLVED_BY_LSP then LSP_EDGE_TAG else '')]));  { 2.6 ADDREDGE26: + address }
    end;
    if Length(ARefs) = 0 then Sb.AppendLine('No references.')
    else Sb.AppendLine(Format('%d reference(s).', [Length(ARefs)]));
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end; // function

class function TMCPServer.FormatFindings( const AFindings: TArray<TLintFinding>): string;
var
  F : TLintFinding  ;
  Sb: TStringBuilder;
  Notices: TArray<TLintFinding>;
  Own: TArray<TLintFinding>;
begin
  { 2.4 META24: a run notice (rule-skipped-budget) is no finding: it is listed after the count, under its own heading. }
  Own:= PartitionNotices(AFindings, Notices);
  Sb:= TStringBuilder.Create;
  try
    for F in Own do Sb.AppendLine(Format('%s:%d:%d  [%s] %s: %s', [F.FilePath, F.StartLine, F.StartCol, F.Severity, F.RuleId, F.Message]));
    if Length(Own) = 0 then Sb.AppendLine('No findings' + RuleSkipSummarySuffix + '.')
    else Sb.AppendLine(Format('%d finding(s)%s.', [Length(Own), RuleSkipSummarySuffix]));
    if Length(Notices) > 0 then Sb.AppendLine('notices:');
    for F in Notices do Sb.AppendLine(Format('%s  [%s] %s: %s', [F.FilePath, F.Severity, F.RuleId, F.Message]));
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

function TMCPServer.ResolveStore(const AArgs: TJSONObject): ISymbolStore;
var
  DbVal : TJSONValue;
  DbPath: string    ;
begin
  // If the caller supplies a "db" argument, open a per-call store.
  // Otherwise fall back to the session-level FStore.
  DbVal:= if AArgs <> nil then AArgs.GetValue('db') else nil;
  if DbVal <> nil then
  begin
    DbPath:= DbVal.Value;
    Result:= OpenStore(DbPath, FLastStoreError);
  end
  else
  begin
    Result:= FStore;
    if Length(FDbPaths) > 0 then DbPath:= FDbPaths[0];
  end;
  FCallNote:= NoteFor(DbPath, Result);
end; // function

const
  FIND_SYMBOL_FUZZY_CAP = 10; // find_symbol's fuzzy fallback: rows over all served DBs

function TMCPServer.LintFindings(const APath: string): TArray<TLintFinding>;

  function Holds(const AStore: ISymbolStore; const AFullPath: string; AIsFolder: Boolean): Boolean;
  begin
    if not AIsFolder then Exit(AStore.FindFileIdByPath(AFullPath) > 0);
    Result:= False;
    for var Id: Int64 in AStore.GetAllFileIds do
      if StartsText(AFullPath, AStore.GetFilePath(Id)) then Exit(True);
  end;

begin
  var IsFolder: Boolean:= TDirectory.Exists(APath);
  var FullPath: string:= ExpandFileName(APath);
  if IsFolder then FullPath:= IncludeTrailingPathDelimiter(FullPath);
  var Stores: TArray<ISymbolStore>:= FMoreStores;
  if FStore <> nil then Stores:= [FStore] + Stores;
  var Db: string:= '';
  var LibraryDb: string:= '';
  for var Store: ISymbolStore in Stores do
  begin
    if (LibraryDb = '') and IsServedLibrary(Store.DbPath) then LibraryDb:= Store.DbPath;
    if (Db = '') and Holds(Store, FullPath, IsFolder) then Db:= Store.DbPath;
  end;
  var Note: string;
  Result:= RunLintTool(APath, Db, LibraryDb, Note);
  FCallNote:= Note;
end;

function TMCPServer.StoreForQName(const AArgs: TJSONObject; const AQName: string): ISymbolStore;
begin
  Result:= ResolveStore(AArgs);
  if ((AArgs <> nil) and (AArgs.GetValue('db') <> nil)) or (AQName = '') then Exit;
  if (Result <> nil) and (Length(Result.FindSymbolsByQualifiedName(AQName)) > 0) then Exit;
  for var I:= 0 to High(FMoreStores) do
    if Length(FMoreStores[I].FindSymbolsByQualifiedName(AQName)) > 0 then
    begin
      Result:= FMoreStores[I];
      FCallNote:= NoteFor(FMorePaths[I], Result);
      Exit;
    end;
end; // function

function TMCPServer.FindSymbolsInAll(const AName, AQName: string; AFuzzyCap: Integer; out AFiles: TArray<string>): TArray<TSymbol>;
var
  Stores: TArray<ISymbolStore>;
  Syms  : TArray<TSymbol>     ;
  Files : TArray<string>      ;
  Shadow: ICopyShadow         ; { 1.67 COND-READ: a library row of a file the project index holds as a copy is dropped }

  procedure Add(const AStore: ISymbolStore; const AFound: TArray<TSymbol>);
  begin
    var Kept: TArray<TSymbol>:= KeepSymbols(Shadow, AStore.DbPath, AStore, AFound); { 1.67 COND-READ }
    for var Sym: TSymbol in Kept do Files:= Files + [AStore.GetFilePath(Sym.FileId)];
    Syms:= Syms + Kept;
  end;

begin
  Syms := nil;
  Files:= nil;
  Stores:= FMoreStores;
  if FStore <> nil then Stores:= [FStore] + Stores;
  Shadow:= LoadShadow(Stores);
  for var S: ISymbolStore in Stores do
    if AQName <> '' then Add(S, S.FindSymbolsByQualifiedName(AQName))
    else Add(S, S.FindSymbolsByExactName(AName));
  if (Length(Syms) = 0) and (AQName = '') then
    for var S: ISymbolStore in Stores do
    begin
      if Length(Syms) >= AFuzzyCap then Break;
      Add(S, S.FindSymbolsFuzzy(AName, AFuzzyCap - Length(Syms)));
    end;
  AFiles:= Files;
  Result:= Syms;
end; // function

class function TMCPServer.OpenStore(const ADbPath: string; out AError: string): ISymbolStore;
var
  Found   : Integer;
  Expected: Integer;
begin
  AError:= '';
  Result:= nil;
  if not TFile.Exists(ADbPath) then
  begin
    AError:= 'database not found: ' + ADbPath;
    Exit;
  end;
  Result:= TSQLiteSymbolStore.Create(ADbPath, {AReadOnly=}True);
  Result.IsSchemaCurrent(Found, Expected);
  if not IsSchemaReadable(Found) then // 150 SC: the schema read gate
  begin
    AError:= Format('index schema v%d < v%d in %s: the index was built by an older drag-lint -- nothing was answered. Update it: ' +
      '"drag-lint %s" for a project index, or ' +
      '"drag-lint index <dir> --db <db>" for a library index', [Found, SCHEMA_READ_MIN, ADbPath, RenewIndexArgs(ADbPath)]);
    Result:= nil;
  end;
end;

class function TMCPServer.StoreCompilerMessages(const ADbPath, ATarget: string; const AFindings: TArray<TCompilerFinding>): string;
var
  Found   : Integer;
  Expected: Integer;
begin
  try
    var Reader: ISymbolStore:= OpenStore(ADbPath, Result);
    if Reader = nil then Exit;
    if not Reader.IsSchemaCurrent(Found, Expected) then
      Exit(Format('index schema v%d in %s, this drag-lint writes v%d: update the index first', [Found, ADbPath, Expected]));
    Reader:= nil;
    var Store: ISymbolStore:= TSQLiteSymbolStore.Create(ADbPath);
    TCompileChecker.InsertFindings(Store, AFindings, ATarget);
  except
    on E: Exception do Result:= E.Message;
  end;
end;

const
  PROBE_TTL_DEFAULT_MS = 5000; // freshness-probe throttle window

function TMCPServer.NoteFor(const ADbPath: string; const AStore: ISymbolStore): string;
begin
  Result:= '';
  if (AStore = nil) or (ADbPath = '') then Exit;
  { Throttled (1.40): a session outlives reindexes, so the note is re-probed, but
    at most once per window per DB -- a note that stays after the index caught up
    is the warning nobody reads again, and the probe stats every source file. }
  var Ttl: UInt64:= PROBE_TTL_DEFAULT_MS;
  var TtlEnv: string:= GetEnvironmentVariable('DRAGLINT_MCP_PROBE_TTL_MS');
  if TtlEnv <> '' then Ttl:= StrToUInt64Def(TtlEnv, PROBE_TTL_DEFAULT_MS);
  var NowTick: UInt64:= GetTickCount64;
  if (Ttl > 0) and SameText(FProbeDb, ADbPath) and (FProbeTick <> 0) and (NowTick - FProbeTick < Ttl) then
  begin
    Result:= FProbeNote;
    Exit;
  end;
  var Rep: TFreshnessReport:= ProbeIndexFreshness(AStore);
  var StoredSchema, EngineSchema: Integer;
  AStore.IsSchemaCurrent(StoredSchema, EngineSchema);
  var Built: string:= AStore.GetMetaValue(INDEXER_FINGERPRINT_META_KEY);
  if IsOlderIndex(StoredSchema, Built) then Result:= 'drag-lint: note: ' + OlderIndexSentence(ADbPath, StoredSchema, Built, AStore.GetMetaValue('scan_type'), OLDER_INDEX_ANSWERS)
  else if Rep.Verdict = fvStale then Result:= StaleIndexNote(Rep, AStore, ADbPath);
  { 2.6: first, because it is the stronger statement: files or edges are missing, not just old }
  var RunNote: string:= IndexRunNote(ADbPath, AStore.GetMetaValue(INDEX_RUN_STATE_META_KEY));
  if RunNote <> '' then Result:= 'drag-lint: note: ' + RunNote + (if Result = '' then '' else sLineBreak + Result);
  FProbeDb  := ADbPath;
  FProbeTick:= NowTick;
  FProbeNote:= Result;
end;

function TMCPServer.ReceiverCallersText(const AName, AMask: string): string;
begin
  var Tally: TReceiverCallerTally:= Default(TReceiverCallerTally);
  { TAILS166-F N12: every served database answers (FStore and FMoreStores), like `query find-callers --receiver-type`;
    a store that is not the SQLite project store cannot answer, and says so instead of a silent 0 }
  var Rows : TArray<TReceiverCallerRow>:= nil;
  var Unsupported: Integer:= 0;
  var Stores: TArray<ISymbolStore>:= FMoreStores;
  if FStore <> nil then Stores:= [FStore] + Stores;
  for var St: ISymbolStore in Stores do
  begin
    if (St as TObject) is not TSQLiteSymbolStore then Inc(Unsupported);
    Rows:= Rows + ReceiverTypedCallersForName(St, AName, AMask, Tally);
  end;
  if (Length(Rows) = 0) and (Unsupported > 0) then
    Exit('receiver_type needs the SQLite project store: ' + IntToStr(Unsupported) + ' served store(s) are of another kind, so no call-site answer is possible.');
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    for var R: TReceiverCallerRow in Rows do
      SB.AppendLine(Format('%s:%d:%d  %s  -> %s  receiver %s  [%s]',
        [R.FullPath, R.Line, R.Col, R.CallerQName, R.TargetQName, R.ReceiverType, R.Confidence]));
    SB.Append(Format('%d caller(s) with receiver type matching "%s" (left out: %d other-type, %d untyped)',
      [Length(Rows), AMask, Tally.OtherType, Tally.Untyped]));
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ 2.7 MCPCLI27: the .dfm rows of `query find-callers --resolved`: the handler's event bindings, then the properties
  naming a component of that name. '' when there is none or the store is not the SQLite project store. }
function TMCPServer.DfmCallerSection(const AName: string): string;
begin
  Result:= '';
  if (FStore as TObject) is not TSQLiteSymbolStore then Exit;
  var Conn: TFDConnection:= (FStore as TSQLiteSymbolStore).GetConnection;
  var Rows: TArray<TDfmBinding>:= DfmEventBindingsOf(Conn, AName);
  var DeclFiles: TArray<string>:= nil;
  for var Decl: TSymbol in FStore.FindSymbolsByExactName(AName) do DeclFiles:= DeclFiles + [FStore.GetFilePath(Decl.FileId)];
  if Length(DeclFiles) > 0 then Rows:= Rows + DfmBindingsOf(Conn, AName, DeclFiles);
  if Length(DeclFiles) > 0 then
  begin
    var Named: string:= string.Join(sLineBreak, NamedInStringsText(NamedInStringsOf(Conn, AName, DeclFiles), ''));
    if Named <> '' then Result:= sLineBreak + Named;
  end;
  if Length(Rows) = 0 then Exit;
  Result:= Result + sLineBreak + 'dfm bindings (not calls):';
  for var B: TDfmBinding in Rows do Result:= Result + sLineBreak + '  ' + DfmBindingText(B);  // dl:ok concat-in-loop@9462 -- REVIEWED 2026-12-24 MCPCLI27: a handful of .dfm bindings of one name
end;

function TMCPServer.FindCallersText(const AName: string; AContext: Integer; ACallsOnly: Boolean): string;
var
  Sb     : TStringBuilder;
  LastSeg: string;
begin
  LastSeg:= AName;
  if LastDelimiter('.', LastSeg) > 0 then LastSeg:= Copy(LastSeg, LastDelimiter('.', LastSeg) + 1, MaxInt);
  { RESOLVED FIRST (Gitea #31). The tool matched refs by NAME with no kind
    filter, so writes, same-named locals and every other X answered "who calls
    X". It now answers from the call graph, exactly as `query find-callers
    --resolved` does (DRagLint.Query.Callers, shared with the LSP). }
  var Rows: TQueryCallerRows:= ResolvedCallersForName(FStore, AName);
  { A LOCAL OR PARAMETER IS NOT A CALLEE HERE. The shared function lists every
    symbol of the name as a target -- `query find-callers --resolved` shows a
    local's writes on purpose (D31) -- but this tool answers "who calls this
    method", and a routine's own local `Run` is not an answer to that. }
  var Routines: TQueryCallerRows:= nil;
  var LocalTarget: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var Row in Rows do
    begin
      var IsLocal: Boolean:= False;
      if (Row.TargetQName <> '') and not LocalTarget.TryGetValue(Row.TargetQName, IsLocal) then
      begin
        var Syms: TArray<TSymbol>:= FStore.FindSymbolsByQualifiedName(Row.TargetQName);
        IsLocal:= Length(Syms) > 0;
        for var Sym in Syms do
          if Sym.Kind not in [skLocalVar, skParam] then IsLocal:= False;
        LocalTarget.Add(Row.TargetQName, IsLocal);
      end;
      if not IsLocal then Routines:= Routines + [Row];
    end;
  finally
    LocalTarget.Free;
  end;
  var Dfm: string:= if ACallsOnly then '' else DfmCallerSection(AName);
  { The by-name fallback below is for an index that binds NOTHING: a .dfm binding alone, with no code reference, is
    answered as "0 callers" plus the binding, like the command line. }
  var Resolved: Boolean:= Length(Routines) > 0;
  if (not Resolved) and (Dfm <> '') then
  begin
    Resolved:= True;
    for var Ref: TReference in DropRefsThatCannotBeCallers(FStore, FStore.FindCallersByName(LastSeg)) do
      if Ref.Kind <> DFM_EVENT_KIND then Resolved:= False;
  end;
  Rows:= CallRowsOnly(Routines, ACallsOnly);
  if Resolved then
  begin
    if AContext > 0 then
    begin
      { The same sites with their source around them: the name-matched refs that
        sit at a resolved site, one per site. }
      var Sites: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
      try
        for var Row in Rows do
          if (Row.FullPath <> '') and (Row.CallSiteLine > 0) then
            Sites.AddOrSetValue(LowerCase(Row.FullPath) + '|' + IntToStr(Row.CallSiteLine), True);
        var Kept: TArray<TReference>:= nil;
        for var Ref in CollapseRefsAtSameSite(FStore.FindCallersByNameWithContext(LastSeg, AContext)) do
          if Sites.ContainsKey(LowerCase(FStore.GetFilePath(Ref.FileId)) + '|' + IntToStr(Ref.StartLine)) then
            Kept:= Kept + [Ref];
        if Length(Kept) > 0 then
          Exit(FormatReferencesWithContext(Kept) + sLineBreak +
            Format('%d caller(s), resolved through the call graph.', [Length(Rows)]) + Dfm);
      finally
        Sites.Free;
      end;
    end;
    Sb:= TStringBuilder.Create;
    try
      for var Row in Rows do
      begin
        var Where: string:= if Row.FullPath <> '' then Row.FullPath else Row.FilePath;
        if Row.CallSiteLine > 0 then Where:= Format('%s:%d', [Where, Row.CallSiteLine]);
        if Row.Confidence = 'callback' then
          Sb.AppendLine(Format('  %s  (%s)  [callback]%s', [Row.CallerQName, Where, (if Row.EdgeKind <> '' then '  [' + Row.EdgeKind + ']' else '')]))
        else
        begin
          if Row.FirstOfTarget then Sb.AppendLine(Row.TargetQName + ':');
          var Tag: string:= Row.Confidence;
          if Row.Mode <> '' then Tag:= Tag + ', ' + Row.Mode;
          Sb.AppendLine(Format('  %s  (%s)  [%s]%s', [Row.CallerQName, Where, Tag, (if Row.ResolvedBy = RESOLVED_BY_LSP then LSP_EDGE_TAG else '')]));
        end;
      end;
      Sb.Append(Format('%d caller(s), resolved through the call graph.', [Length(Rows)])).Append(Dfm);
      Result:= Sb.ToString;
    finally
      Sb.Free;
    end;
    Exit;
  end;
  { No resolved caller -- an index without a call pass, or a name nothing binds
    to. The name match, with the filters `query find-callers` applies, SAID to
    be a name match: it can still hold homonyms. }
  var Refs: TArray<TReference>;
  Refs:= if AContext > 0 then FStore.FindCallersByNameWithContext(LastSeg, AContext) else FStore.FindCallersByName(LastSeg);
  Refs:= CallRefsOnly(CollapseRefsAtSameSite(DropRefsThatCannotBeCallers(FStore, Refs)), ACallsOnly);
  Result:= 'No caller resolved through the call graph; references by NAME (may include homonyms):' + sLineBreak;
  Result:= Result + (if AContext > 0 then FormatReferencesWithContext(Refs) else FormatReferences(Refs)) + Dfm;
end;

function TMCPServer.NoStoreMessage: string;
begin
  if FLastStoreError <> '' then Exit(FLastStoreError);
  if FStoreError <> '' then Exit(FStoreError);
  Result:= 'no database loaded; pass --db on serve or "db" in the arguments';
end;

class function TMCPServer.FormatDocAsJson(const AQName: string; const ADoc: TParsedDoc): string;
var
  DepStr: string;
begin
  DepStr:= if ADoc.Deprecated then 'true' else 'false';
  // v(ADP3 T1) review fix (finding 1): strip the ownership marker before it
  // reaches this MCP-facing JSON -- see TDocRegions.StripForDisplay's own
  // comment; ADoc.Summary/ReturnsText/ParamsJsonRaw themselves must keep
  // carrying it for the read path (MergeComment/drift). ParamsJsonRaw is a
  // raw JSON-array-shaped blob (one {"name":...,"desc":...} per param), so
  // the marker can sit MID-STRING, not just at position 1 -- StripForDisplay
  // removes every embedded occurrence, not only a leading one, so this is
  // safe to call on the whole raw blob. "raw_block" is deliberately NOT
  // cleaned: it is the verbatim source comment, not a rendered field.
  Result:= '{"qname":"' + JsonEscape(AQName) + '"' + ',"format":"' + JsonEscape(DocFormatToStr(ADoc.Format)) + '"' + ',"summary":"' + JsonEscape(TDocRegions.StripForDisplay(ADoc.Summary)) + '"' +
  ',"returns":"' + JsonEscape(TDocRegions.StripForDisplay(ADoc.ReturnsText)) + '"' + ',"since":"' + JsonEscape(ADoc.SinceText) + '"' + ',"deprecated":' + DepStr +
  ',"params_json":"' + JsonEscape(TDocRegions.StripForDisplay(ADoc.ParamsJsonRaw)) + '"' + ',"exceptions_json":"' + JsonEscape(ADoc.ExceptionsJsonRaw) + '"' +
  ',"seealso_json":"' + JsonEscape(ADoc.SeeAlsoJsonRaw) + '"' + ',"raw_block":"' + JsonEscape(ADoc.RawBlock) + '"' + '}';
end;

class function TMCPServer.FormatSymbolsAsJsonArray(const ASymbols: TArray<TSymbol>; const AStore: ISymbolStore): string;
var
  Parts   : TArray<string>;
  I       : Integer       ;
  FilePath: string        ;
begin
  if Length(ASymbols) = 0 then
  begin
    Result:= '[]';
    Exit;
  end;
  SetLength(Parts, Length(ASymbols));
  for I:= 0 to High(ASymbols) do
  begin
    FilePath:= if AStore <> nil then AStore.GetFilePath(ASymbols[I].FileId) else '';
    Parts[I]:= '{"qname":"' + JsonEscape(ASymbols[I].QualifiedName) + '"' + ',"kind":"' + JsonEscape(ASymbols[I].Kind.ToText) + '"' + ',"file":"' + JsonEscape(FilePath) + '"' +
    ',"line":' + IntToStr(ASymbols[I].StartLine) + '}';
  end;
  Result:= '[' + string.Join(',', Parts) + ']';
end; // function

function TMCPServer.FormatReferencesWithContext( const ARefs: TArray<TReference>): string;
// Formats callers as a JSON array; each element includes a "context" field
// when ContextText is non-empty (populated by FindCallersByNameWithContext).
var
  Parts   : TArray<string>;
  I       : Integer       ;
  FilePath: string        ;
  Store   : ISymbolStore  ;
begin
  Store:= FStore;
  if Length(ARefs) = 0 then
  begin
    Result:= '{"callers":[]}';
    Exit;
  end;
  SetLength(Parts, Length(ARefs));
  for I:= 0 to High(ARefs) do
  begin
    FilePath:= if Store <> nil then Store.GetFilePath(ARefs[I].FileId) else '';
    Parts[I]:= '{"file":"' + JsonEscape(FilePath) + '"' + ',"line":' + IntToStr(ARefs[I].StartLine) + ',"col":' + IntToStr(ARefs[I].StartCol) +
    ',"context":"' + JsonEscape(ARefs[I].ContextText) + '"' +
    (if ARefs[I].EdgeKind <> '' then ',"edge":"' + JsonEscape(ARefs[I].EdgeKind) + '"' else '') +
    (if ARefs[I].ResolvedBy <> '' then ',"resolved_by":"' + JsonEscape(ARefs[I].ResolvedBy) + '"' else '') +  { 2.2 LSPS7P }
    (if ARefs[I].Kind = DFM_EVENT_KIND then ',"kind":"' + DFM_EVENT_KIND + '"' else '') + '}';
  end;
  Result:= '{"callers":[' + string.Join(',', Parts) + ']}';
end; // function

class function TMCPServer.FormatImpactAsJson(const AQName: string; const ALevels: TArray<TImpactLevel>): string;
// Returns: {"qname":"X","levels":[{"depth":1,"callers":12,"units":5,"delta":0},...]}
var
  Parts    : TArray<string>;
  I        : Integer       ;
  PrevCount: Integer       ;
  Delta    : Integer       ;
begin
  if Length(ALevels) = 0 then
  begin
    Result:= '{"qname":"' + JsonEscape(AQName) + '","levels":[]}';
    Exit;
  end;
  SetLength(Parts, Length(ALevels));
  PrevCount:= 0;
  for I:= 0 to High(ALevels) do
  begin
    Delta:= ALevels[I].CallerCount - PrevCount;
    Parts[I]:= '{"depth":' + IntToStr(ALevels[I].Depth) + ',"callers":' + IntToStr(ALevels[I].CallerCount) + ',"units":' + IntToStr(ALevels[I].UnitCount) +
    ',"delta":' + IntToStr(Delta) +
    (if ALevels[I].LspCallerCount > 0 then ',"lsp_callers":' + IntToStr(ALevels[I].LspCallerCount) else '') + '}';  { 2.2 LSPS7P }
    PrevCount:= ALevels[I].CallerCount;
  end;
  Result:= '{"qname":"' + JsonEscape(AQName) + '"' + ',"levels":[' + string.Join(',', Parts) + ']}';
end; // function

class function TMCPServer.FormatSurfaceAsJson(const AQName: string; const ALines: TArray<TSurfaceLine>): string;
// Returns: {"qname":"X","lines":[{"kind":"source","text":"...","start_line":10,"end_line":10},...]}
var
  Parts: TArray<string>;
  I    : Integer       ;
begin
  if Length(ALines) = 0 then
  begin
    Result:= '{"qname":"' + JsonEscape(AQName) + '","lines":[]}';
    Exit;
  end;
  SetLength(Parts, Length(ALines));
  for I:= 0 to High(ALines) do Parts[I]:= '{"kind":"' + JsonEscape(ALines[I].Kind) + '"' + ',"text":"' + JsonEscape(ALines[I].Text) + '"' +
  ',"start_line":' + IntToStr(ALines[I].StartLine) + ',"end_line":' + IntToStr(ALines[I].EndLine) + '}';
  Result:= '{"qname":"' + JsonEscape(AQName) + '"' + ',"lines":[' + string.Join(',', Parts) + ']}';
end; // function

class function TMCPServer.FormatSliceAsJson(const AQName: string; const AChunks: TArray<TSliceChunk>): string;  // dl:ok duplicate-code@dffb -- REVIEWED 2026-12-06 INTFIX-167 ITEM2: design-level finding, not a local equivalent edit; merging the two blocks is a refactor of its own with risk to the shared path, out of scope for a lint pass
// Returns: {"qname":"X","chunks":[{"kind":"unit-header","text":"...","start_line":1,"end_line":3},...]}
var
  Parts: TArray<string>;
  I    : Integer       ;
begin
  if Length(AChunks) = 0 then
  begin
    Result:= '{"qname":"' + JsonEscape(AQName) + '","chunks":[]}';
    Exit;
  end;
  SetLength(Parts, Length(AChunks));
  for I:= 0 to High(AChunks) do Parts[I]:= '{"kind":"' + JsonEscape(AChunks[I].Kind) + '"' + ',"text":"' + JsonEscape(AChunks[I].Text) + '"' +
  ',"start_line":' + IntToStr(AChunks[I].StartLine) + ',"end_line":' + IntToStr(AChunks[I].EndLine) + '}';
  Result:= '{"qname":"' + JsonEscape(AQName) + '"' + ',"chunks":[' + string.Join(',', Parts) + ']}';
end; // function

class function TMCPServer.FormatRenameEditsAsJson( const AEdits: TArray<TRenameEdit>): string;
// Returns a JSON array of edit objects:
// [{"file":"...","line":N,"col":N,"old":"OldName","new":"NewName"}, ...]
var
  Parts: TArray<string>;
  I    : Integer       ;
begin
  if Length(AEdits) = 0 then
  begin
    Result:= '[]';
    Exit;
  end;
  SetLength(Parts, Length(AEdits));
  for I:= 0 to High(AEdits) do Parts[I]:= '{"file":"' + JsonEscape(AEdits[I].FilePath) + '"' + ',"line":' + IntToStr(AEdits[I].Line) + ',"col":' + IntToStr(AEdits[I].Col) +
  ',"old":"' + JsonEscape(AEdits[I].OldName) + '"' + ',"new":"' + JsonEscape(AEdits[I].NewName) + '"' + '}';
  Result:= '[' + string.Join(',', Parts) + ']';
end; // function

procedure TMCPServer.HandleToolsCall(const AId: TJSONValue; const AParams: TJSONObject);
begin
  FCallNote      := '';
  FLastStoreError:= '';
  var CallName: string:= '';
  if Assigned(AParams) then CallName:= AParams.GetValue<string>('name', '');
  BeginRequestWatch(StartsText('find_', CallName) or MatchText(CallName, SKIPPING_TOOLS)); { 2.7 LOCK27 }
  { AN EXCEPTION IN ONE TOOL IS THAT CALL'S ANSWER, NOT THE SERVER'S END (Gitea
    #33). There was no except anywhere in this unit: an exception left Run,
    reached the CLI's top-level handler and ended the process, so the client
    lost every later call too. }
  try
    DispatchToolsCall(AId, AParams);
  except
    on E: Exception do
    begin
      var Reply: TJSONObject:= TJSONObject.Create;
      Reply.AddPair('content', TextContent(if (E is EIndexTooOld) or (E is ESourceUnreadable) then Format('drag-lint: %s: %s', [CallName, E.Message])
        else Format('drag-lint: tool %s failed: %s: %s', [CallName, E.ClassName, E.Message])));
      Reply.AddPair('isError', TJSONBool.Create(True));
      try
        SendResult(AId, Reply);
      except  // dl:ok try-except-swallowed@767f -- 1.40: the client closed the pipe; the error handler must not raise out of Run
        on Exception do ; // dl:ok empty-on-handler@17b2 -- 1.40: same; nobody is left to answer
      end;
    end;
  end;
  EndRequestWatch; { the answer has named them }
end;

procedure TMCPServer.DlOnlyFor(const AStore: ISymbolStore);
begin
  if not FDlOnly or (AStore = nil) or (AStore is not TSQLiteSymbolStore) then Exit;
  var DlStore: TSQLiteSymbolStore:= AStore as TSQLiteSymbolStore;
  DlStore.DlOnly:= True;
  FDlOnlyStores:= FDlOnlyStores + [DlStore];
end;

procedure TMCPServer.DispatchToolsCall(const AId: TJSONValue; const AParams: TJSONObject);
var
  ToolName  : string              ;
  Args      : TJSONObject         ;
  ResultText: string              ;
  Reply     : TJSONObject         ;
  Name      : string              ;
  QName     : string              ;
  Symbols   : TArray<TSymbol>     ;
  LintPath  : string              ;
begin
  if (AParams = nil) or (AParams.GetValue('name') = nil) then
  begin
    SendError(AId, JSONRPC_INVALID_PARAMS, 'tools/call requires name + arguments');
    Exit;
  end;
  ToolName:= AParams.GetValue('name').Value;
  var ArgsVal:= AParams.GetValue('arguments');
  Args:= if ArgsVal is TJSONObject then TJSONObject(ArgsVal) else TJSONObject.Create;
  FDlOnly:= (Args.GetValue('dl_only') is TJSONBool) and TJSONBool(Args.GetValue('dl_only')).AsBoolean; { 2.2 LSPS7P }
  try
    if IsCliTool(ToolName) then
    begin
      if (FStore = nil) and (Args.GetValue('db') = nil) then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      var CliAnswer: TCliToolAnswer:= RunCliTool(ToolName, Args, FDbPaths);
      if CliAnswer.ArgError <> '' then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, ToolName + ': ' + CliAnswer.ArgError);
        Exit;
      end;
      ResultText:= CliAnswer.Text;
      FCallNote := CliAnswer.Note;
      FProbeDb  := ''; { a reindex may just have run: the next call probes the freshness again }
    end // if
    else if ToolName = 'find_symbol' then
    begin
      if Length(FDbPaths) > 0 then FCallNote:= NoteFor(FDbPaths[0], FStore);
      if FStore = nil then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      Name := '';
      QName:= '';
      if Args.GetValue('name' ) <> nil then Name := Args.GetValue('name' ).Value;
      if Args.GetValue('qname') <> nil then QName:= Args.GetValue('qname').Value;
      if (QName = '') and (Name = '') then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'find_symbol requires name or qname');
        Exit;
      end;
      var SymFiles: TArray<string>;
      Symbols:= FindSymbolsInAll(Name, QName, FIND_SYMBOL_FUZZY_CAP, SymFiles); { v151 SERVE: every served DB }
      ResultText:= FormatSymbols(Symbols, SymFiles);
    end // if
    else if ((ToolName = 'find_callers') or (ToolName = 'get_impact')) and (Args.GetValue<string>('group', '') <> '') then
      ResultText:= GroupToolText(ToolName, Args)
    else if ToolName = 'find_callers' then
    begin
      if FStore = nil then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      if Args.GetValue('name') = nil then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'find_callers requires name');
        Exit;
      end;
      Name:= Args.GetValue('name').Value;
      DlOnlyFor(FStore);
      if Length(FDbPaths) > 0 then FCallNote:= NoteFor(FDbPaths[0], FStore);
      var CtxLines:= 0;
      if Args.GetValue('context') <> nil then CtxLines:= StrToIntDef(Args.GetValue('context').Value, 0);
      { 1.65 ORMQ165 (T14): receiver_type -> the same rows as query find-callers --receiver-type. }
      var RcvMask: string:= if Args.GetValue('receiver_type') <> nil then Args.GetValue('receiver_type').Value else '';
      ResultText:= if RcvMask <> '' then ReceiverCallersText(Name, RcvMask) else FindCallersText(Name, CtxLines, (Args.GetValue('calls_only') is TJSONBool) and TJSONBool(Args.GetValue('calls_only')).AsBoolean);
    end // if
    else if ToolName = 'find_usages' then
    begin
      var UStore:= ResolveStore(Args);
      if UStore = nil then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      DlOnlyFor(UStore);
      var UPath: string:= '';
      if (Args <> nil) and (Args.GetValue('db') <> nil) then UPath:= Args.GetValue('db').Value
      else if Length(FDbPaths) > 0 then UPath:= FDbPaths[0];
      var UName : string:= Args.GetValue<string>('name' , '');
      var UFile : string:= Args.GetValue<string>('file' , '');
      var UGroup: string:= Args.GetValue<string>('group', '');
      var ULine : Integer:= 0;
      var UCol  : Integer:= 0;
      if Args.GetValue('line') <> nil then ULine:= StrToIntDef(Args.GetValue('line').Value, 0);
      if Args.GetValue('col' ) <> nil then UCol := StrToIntDef(Args.GetValue('col' ).Value, 0);
      var UScope: TUsageScope:= USAGE_SCOPE_DEFAULT;
      var UScopeWord: string:= Args.GetValue<string>('scope', '');
      if (UScopeWord <> '') and not TryParseUsageScope(UScopeWord, UScope) then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'find_usages: unknown scope "' + UScopeWord + '"; use ' + UsageScopeChoices);
        Exit;
      end;
      if (UName = '') and ((UFile = '') or (ULine <= 0)) then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'find_usages requires name, or file and line');
        Exit;
      end;
      ResultText:= UsagesText(UStore, UPath, UName, UFile, ULine, UCol, UScope, UGroup,
        function(pDb: string): ISymbolStore
        var
          OpenError: string;
        begin
          try
            Result:= OpenStore(pDb, OpenError);
          except
            on Exception do Result:= nil; { damaged: named in the answer, the others still answer }
          end;
        end);
    end // if
    else if ToolName = 'lint' then
    begin
      if Args.GetValue('path') = nil then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'lint requires path');
        Exit;
      end;
      LintPath:= Args.GetValue('path').Value;
      if not TFile.Exists(LintPath) and not TDirectory.Exists(LintPath) then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'lint path does not exist');
        Exit;
      end;
      ResultText:= FormatFindings(LintFindings(LintPath)); { 2.7: a rule that raised is named under notices }
    end // if
    else if ToolName = 'get_symbol_doc' then
    begin
      var CallStore:= StoreForQName(Args, Args.GetValue<string>('qname', ''));
      if CallStore = nil then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      var QNameVal:= '';
      if Args.GetValue('qname') <> nil then QNameVal:= Args.GetValue('qname').Value;
      if QNameVal = '' then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'get_symbol_doc requires qname');
        Exit;
      end;
      var SymsForDoc:= CallStore.FindSymbolsByQualifiedName(QNameVal);
      if Length(SymsForDoc) = 0 then ResultText:= '{"error":"symbol not found","qname":"' + JsonEscape(QNameVal) + '"}'
      else
      begin
        var Shown: TShownDoc:= ShownDoc(CallStore, SymsForDoc[0].Id);
        var DocResult:= Shown.Doc;
        { 1.69 FPORM-B: an undocumented form handler answers with its handler-notes line. }
        var DocFromNote: Boolean:= False;
        if not DocResult.HasContent then
        begin
          var HandlerNote: string:= THandlerNotes.NoteFor(CallStore, SymsForDoc[0]);
          if HandlerNote <> '' then
          begin
            DocResult.Summary   := HandlerNote;
            DocResult.HasContent:= True;
            DocFromNote         := True;
          end;
        end;
        { 1.67 COND-DOC (help): another index of the session holds the unit with different active
          code -> every build's notes under its project label plus the divergence line. }
        var DocStores: TArray<ISymbolStore>:= FMoreStores;
        if FStore <> nil then DocStores:= [FStore] + DocStores;
        var DocNotes: TProjectNotes:= FindProjectBuilds(CallStore, SymsForDoc[0], DocStores);
        if (not DocResult.HasContent) and (not DocNotes.Diverges) then ResultText:= '{"error":"no doc comment","qname":"' + JsonEscape(QNameVal) + '"}'
        else
        begin
          ResultText:= FormatDocAsJson(SymsForDoc[0].QualifiedName, DocResult);
          if DocFromNote then ResultText:= Copy(ResultText, 1, Length(ResultText) - 1) + ',"doc_source":"handler-notes"}';
          if Shown.InheritedFrom <> '' then
            ResultText:= Copy(ResultText, 1, Length(ResultText) - 1) + ',"doc_source":"inherited","inherited_from":"' + JsonEscape(Shown.InheritedFrom) + '"}';
          if DocNotes.Diverges then
          begin
            FillBuildFacts(DocNotes, 0);
            ResultText:= Copy(ResultText, 1, Length(ResultText) - 1) + ',"project_notes":' +
              ProjectNotesJson(DocNotes, DocNotes.Builds[0].FactLines) +
              ',"conditional_divergence":"' + JsonEscape(DocNotes.Divergence) + '"}';
          end;
        end;
      end;
    end // if
    else if ToolName = 'find_by_doc_tag' then
    begin
      var CallStore2:= ResolveStore(Args);
      if CallStore2 = nil then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      var TagVal:= '';
      if Args.GetValue('tag') <> nil then TagVal:= Args.GetValue('tag').Value;
      if TagVal = '' then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'find_by_doc_tag requires tag');
        Exit;
      end;
      var TagSyms:= CallStore2.FindByDocTag(TagVal);
      ResultText:= FormatSymbolsAsJsonArray(TagSyms, CallStore2);
    end // if
    else if ToolName = 'find_undocumented' then
    begin
      var CallStore3:= ResolveStore(Args);
      if CallStore3 = nil then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      var KindVal:= '';
      var PubOnly:= False;
      if Args.GetValue('kind') <> nil then KindVal:= Args.GetValue('kind').Value;
      if Args.GetValue('public_only') <> nil then PubOnly:= Args.GetValue('public_only').Value = 'true';
      var UndocSyms:= CallStore3.FindUndocumented(KindVal, PubOnly);
      ResultText:= FormatSymbolsAsJsonArray(UndocSyms, CallStore3);
    end // if
    else if ToolName = 'get_impact' then
    begin
      var ImpStore:= ResolveStore(Args);
      if ImpStore = nil then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      DlOnlyFor(ImpStore);
      var ImpQName:= '';
      if Args.GetValue('qname') <> nil then ImpQName:= Args.GetValue('qname').Value;
      if ImpQName = '' then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'get_impact requires qname');
        Exit;
      end;
      var ImpDepth:= 3;
      if Args.GetValue('depth') <> nil then ImpDepth:= StrToIntDef(Args.GetValue('depth').Value, 3);
      { GitHub #20: the same resolved-callers walk as the CLI `impact` (DRagLint.Wiring.ImpactLevelsForQName);
        a qname that names no symbol is an error answer (HandleToolsCall turns the raise into isError true). }
      var ImpLevels: TArray<TImpactLevel>;
      if not ImpactLevelsForQName(ImpStore, ImpQName, ImpDepth, ImpLevels) then
        raise Exception.CreateFmt('impact: no symbol %s in this database', [ImpQName]);  // dl:ok raise-bare-exception@1b81 -- HandleToolsCall's contract: every tool failure raises Exception and is mapped to an isError answer (GitHub #20)
      ResultText:= FormatImpactAsJson(ImpQName, ImpLevels);
    end // if
    else if ToolName = 'get_neighbors' then
    begin
      var NbStore:= ResolveStore(Args);
      if NbStore = nil then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      var NbQName:= '';
      if Args.GetValue('qname') <> nil then NbQName:= Args.GetValue('qname').Value;
      if NbQName = '' then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'get_neighbors requires qname');
        Exit;
      end;
      var NbHops:= 1;
      if Args.GetValue('hops') <> nil then NbHops:= StrToIntDef(Args.GetValue('hops').Value, 1);
      ResultText:= NeighborsText(NbStore, NbQName, Min(Max(NbHops, 1), NEIGHBOR_MAX_HOPS),
        (Args.GetValue('run_time') <> nil) and SameText(Args.GetValue('run_time').Value, 'true'));
    end // if
    else if ToolName = 'shortest_path' then
    begin
      var SpStore:= ResolveStore(Args);
      if SpStore = nil then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      var SpFrom: string:= '';
      var SpTo  : string:= '';
      if Args.GetValue('from') <> nil then SpFrom:= Args.GetValue('from').Value;
      if Args.GetValue('to') <> nil then SpTo:= Args.GetValue('to').Value;
      if (SpFrom = '') or (SpTo = '') then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'shortest_path requires from and to');
        Exit;
      end;
      var SpDepth:= CALL_PATH_DEFAULT_DEPTH;
      if Args.GetValue('max_depth') <> nil then
        SpDepth:= StrToIntDef(Args.GetValue('max_depth').Value, CALL_PATH_DEFAULT_DEPTH);
      var SpCallsOnly:= (Args.GetValue('calls_only') <> nil) and SameText(Args.GetValue('calls_only').Value, 'true');
      ResultText:= ShortestPathText(SpStore, SpFrom, SpTo, Min(Max(SpDepth, 1), CALL_PATH_DEFAULT_DEPTH), SpCallsOnly,
        (Args.GetValue('run_time') <> nil) and SameText(Args.GetValue('run_time').Value, 'true'));
    end // if
    else if (ToolName = 'god_nodes') or (ToolName = 'get_community') or (ToolName = 'graph_stats') then
    begin
      var GtDb: string:= if Args.GetValue('db') <> nil then Args.GetValue('db').Value
        else if Length(FDbPaths) > 0 then FDbPaths[0] else '';
      if (GtDb = '') or not FileExists(GtDb) then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      if ToolName = 'get_community' then
      begin
        var GtName: string:= if Args.GetValue('qname') <> nil then Args.GetValue('qname').Value else '';
        if GtName = '' then
        begin
          SendError(AId, JSONRPC_INVALID_PARAMS, 'get_community requires qname');
          Exit;
        end;
        ResultText:= GetCommunityText(GtDb, GtName);
      end
      else if ToolName = 'graph_stats' then
        ResultText:= GraphStatsText(GtDb)
      else
      begin
        var GtLimit:= GRAPH_TOOL_MAX_ROWS;
        if Args.GetValue('limit') <> nil then GtLimit:= StrToIntDef(Args.GetValue('limit').Value, GRAPH_TOOL_MAX_ROWS);
        ResultText:= GodNodesText(GtDb, GtLimit, (Args.GetValue('level') <> nil) and SameText(Args.GetValue('level').Value, 'unit'));
      end;
    end // if
    else if ToolName = 'get_exception_facts' then
    begin
      var ExTarget: string:= '';
      var ExName  : string:= '';
      if Args.GetValue('target') <> nil then ExTarget:= Args.GetValue('target').Value;
      if Args.GetValue('name') <> nil then ExName:= Args.GetValue('name').Value;
      if (ExTarget = '') = (ExName = '') then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'get_exception_facts requires exactly one of target or name');
        Exit;
      end;
      var ExDb: string:= '';
      if Args.GetValue('db') <> nil then ExDb:= Args.GetValue('db').Value
      else if Length(FDbPaths) > 0 then ExDb:= FDbPaths[0];
      if (ExDb = '') or not FileExists(ExDb) then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      ResolveStore(Args); { sets FCallNote: the freshness note of the store this answer reads }
      ResultText:= ExceptionFactsJson(ExceptionFactsOf(ExDb, ExTarget, ExName));
    end // if
    else if ToolName = 'check_init' then
    begin
      var CiTarget: string:= '';
      var CiAt    : string:= '';
      if Args.GetValue('target') <> nil then CiTarget:= Args.GetValue('target').Value;
      if Args.GetValue('at') <> nil then CiAt:= Args.GetValue('at').Value;
      var CiAtSite: THbSite:= Default(THbSite);
      if (CiTarget = '') and (CiAt = '') then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'check_init requires target or at');
        Exit;
      end;
      if (CiAt <> '') and not HbParseAt(CiAt, CiAtSite) then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'check_init: at must be file:line[:col] with line and col >= 1');
        Exit;
      end;
      var CiMax:= 0;
      if Args.GetValue('max_routines') <> nil then CiMax:= StrToIntDef(Args.GetValue('max_routines').Value, -1);
      if CiMax < 0 then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'check_init: max_routines needs a whole number >= 0');
        Exit;
      end;
      { v152 HBFIX H3 (INT11): as check-init --max-seconds -- absent = the default cap, 0 = no cap. }
      var CiMaxS: Double:= 0;
      if (Args.GetValue('max_seconds') <> nil) and not (TryStrToFloat(Args.GetValue('max_seconds').Value, CiMaxS,
        TFormatSettings.Invariant) and (CiMaxS >= 0)) then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'check_init: max_seconds needs a number >= 0 (0 = no cap)');
        Exit;
      end;
      var CiStore:= ResolveStore(Args); { sets FCallNote; the same read-only store every other tool reads }
      if CiStore = nil then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      try
        { 1.52 HBSOLVER H-CLI (applied by INT): the solver answers; the db path as in get_exception_facts. }
        var CiDb: string:= '';
        if Args.GetValue('db') <> nil then CiDb:= Args.GetValue('db').Value
        else if Length(FDbPaths) > 0 then CiDb:= FDbPaths[0];
        var CiOpts:= Default(THbOptions);
        CiOpts.MaxRoutines:= if CiMax = 0 then HB_DEFAULT_MAX_ROUTINES else CiMax;
        CiOpts.MaxSeconds:= if Args.GetValue('max_seconds') = nil then 0 else if CiMaxS <= 0 then -1 else CiMaxS;
        CiOpts.Explain:= (Args.GetValue('explain') <> nil) and SameText(Args.GetValue('explain').Value, 'true');
        ResultText:= HbAnswerJson(CheckInit(CiDb, CiTarget, CiAt, CiOpts));
      except
        on E: EHbUsage do
        begin
          SendError(AId, JSONRPC_INVALID_PARAMS, 'check_init: ' + E.Message);
          Exit;
        end;
      end;
    end // if
    else if ToolName = 'get_implementors' then
    begin
      var IStore:= ResolveStore(Args);
      if IStore = nil then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      var IQName:= '';
      if Args.GetValue('qname') <> nil then IQName:= Args.GetValue('qname').Value;
      if IQName = '' then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'get_implementors requires qname');
        Exit;
      end;
      var IOpts:= TImplementorsOptions.Defaults;
      if Args.GetValue('uses') <> nil then IOpts.WithUses:= SameText(Args.GetValue('uses').Value, 'true');
      if Args.GetValue('max_sites') <> nil then IOpts.MaxSites:= StrToIntDef(Args.GetValue('max_sites').Value, IOpts.MaxSites);
      var IReport: TImplementorsReport;
      try
        IReport:= BuildImplementorsReport(IStore, IQName, IOpts);
      except
        on E: EImplementorsTarget do
        begin
          SendError(AId, JSONRPC_INVALID_PARAMS, E.Message);
          Exit;
        end;
      end;
      var IJson:= ImplementorsReportToJson(IReport);
      try
        ResultText:= IJson.ToJSON;
      finally
        IJson.Free;
      end;
    end // if
    else if ToolName = 'get_wiring' then    begin
      var WStore:= ResolveStore(Args);
      if WStore = nil then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      var WQName:= '';
      if Args.GetValue('qname') <> nil then WQName:= Args.GetValue('qname').Value;
      if WQName = '' then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'get_wiring requires qname');
        Exit;
      end;
      var WJson:= BuildWiringJson(WQName, WStore);
      try
        ResultText:= JsonDocText(WJson);
      finally
        WJson.Free;
      end;
    end // if
    else if ToolName = 'get_surface' then
    begin
      var SurfStore:= StoreForQName(Args, Args.GetValue<string>('qname', ''));
      if SurfStore = nil then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      var SurfQName:= '';
      if Args.GetValue('qname') <> nil then SurfQName:= Args.GetValue('qname').Value;
      if SurfQName = '' then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'get_surface requires qname');
        Exit;
      end;
      var SurfIncImpl:= False;
      var SurfAllVis := False;
      if Args.GetValue('include_impl'  ) <> nil then SurfIncImpl:= Args.GetValue('include_impl'  ).Value = 'true';
      if Args.GetValue('all_visibility') <> nil then SurfAllVis := Args.GetValue('all_visibility').Value = 'true';
      var SurfLines:= SurfStore.GetClassSurface(SurfQName, SurfIncImpl, SurfAllVis);
      ResultText:= FormatSurfaceAsJson(SurfQName, SurfLines);
    end // if
    else if ToolName = 'get_slice' then
    begin
      var SliceStore:= StoreForQName(Args, Args.GetValue<string>('qname', ''));
      if SliceStore = nil then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      var SliceQName:= '';
      if Args.GetValue('qname') <> nil then SliceQName:= Args.GetValue('qname').Value;
      if SliceQName = '' then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'get_slice requires qname');
        Exit;
      end;
      var SliceChunks:= SliceStore.GetSymbolSlice(SliceQName);
      ResultText:= FormatSliceAsJson(SliceQName, SliceChunks);
    end // if
    else if ToolName = 'get_context_bundle' then
    begin
      var BundleStore:= StoreForQName(Args, Args.GetValue<string>('qname', ''));
      if BundleStore = nil then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;

      DlOnlyFor(BundleStore);
      // Parse qname (required)
      var BundleQName:= '';
      if Args.GetValue('qname') <> nil then BundleQName:= Args.GetValue('qname').Value;
      if BundleQName = '' then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'get_context_bundle requires qname');
        Exit;
      end;

      // Parse verb and task
      var BundleVerb:= 'modify';
      var BundleTask:= '';
      if Args.GetValue('task') <> nil then
      begin
        BundleTask:= Args.GetValue('task').Value;
        // Parse "verb qname" or just "qname"
        var Parts:= BundleTask.Split([' ']);
        if Length(Parts) >= 2 then
        begin
          BundleVerb:= Parts[0];
          // qname is already from Args, or take from parts[1] if different
        end;
      end;
      if Args.GetValue('verb') <> nil then BundleVerb:= Args.GetValue('verb').Value;

      // Parse optional args
      var BundleCallerContext:= 3;
      if Args.GetValue('caller_context') <> nil then BundleCallerContext:= StrToIntDef(Args.GetValue('caller_context').Value, 3);

      var BundleMaxCallers:= 5;
      if Args.GetValue('max_callers') <> nil then BundleMaxCallers:= StrToIntDef(Args.GetValue('max_callers').Value, 5);

      // CTX-TYPECAP default (same as the CLI --max-body-tokens); 0 = uncapped
      var BundleMaxBodyTokens:= CONTEXT_BODY_TOKEN_CAP;
      if Args.GetValue('max_body_tokens') <> nil then BundleMaxBodyTokens:= StrToIntDef(Args.GetValue('max_body_tokens').Value, CONTEXT_BODY_TOKEN_CAP);

      // Lean by default: strip auto-generated DFM component fields from the
      // class surface unless full_surface=true.
      var BundleFullSurface:= False;
      if Args.GetValue('full_surface') <> nil then BundleFullSurface:= SameText(Args.GetValue('full_surface').Value, 'true');

      // Build the bundle
      { BundleTask, not BundleQName: the wiki lookup matches a HUMAN phrase, and
        the qname has already been reduced to an identifier by the split above. }
      { 1.69 CTXLIB1: the served library stores (FMoreStores) bind the Library calls count by default,
        like context (E-CONTEXT-LIBCALLS); measured +26 ms median, well under the owner's 300 ms line.
        library_db=none is the opt-out; a target that lives in a served library is not bound to itself. }
      var BundleOracle: TLibraryOracle:= nil;
      var BundleLibDb:= '';
      if Args.GetValue('library_db') <> nil then BundleLibDb:= Args.GetValue('library_db').Value;
      if (Length(FMoreStores) > 0) and not SameText(BundleLibDb, 'none') and (BundleStore = FStore) then
      begin
        BundleOracle:= TLibraryOracle.Create(FMoreStores);
        BundleOracle.SetShadow(BundleStore); { 1.67 COND-READ: as context }
      end;
      try
        var Bundle:= TContextBundler.Build(BundleStore, BundleVerb, BundleQName, BundleCallerContext, BundleMaxCallers, True, True, True, {AExcludeDfmFields=} not BundleFullSurface, {ATaskText=} BundleTask, {AOracle=} BundleOracle, {ABodyTokenCap=} BundleMaxBodyTokens);

        // Render as JSON
        ResultText:= TContextBundler.RenderJson(Bundle);
      finally
        BundleOracle.Free;
      end;
    end // if
    else if ToolName = 'get_type_at_position' then
    begin
      var TAPosStore:= ResolveStore(Args);
      if TAPosStore = nil then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      var TAPosFile:= '';
      var TAPosLine:= 0;
      var TAPosCol := 0;
      if Args.GetValue('file') <> nil then TAPosFile:= Args.GetValue('file').Value;
      if Args.GetValue('line') <> nil then TAPosLine:= StrToIntDef(Args.GetValue('line').Value, 0);
      if Args.GetValue('col' ) <> nil then TAPosCol := StrToIntDef(Args.GetValue('col' ).Value, 0);
      if TAPosFile = '' then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'get_type_at_position requires file');
        Exit;
      end;
      if (TAPosLine <= 0) or (TAPosCol <= 0) then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'get_type_at_position: line and col must be positive integers');
        Exit;
      end;
      var TAPosResult:= TTypeAtResolver.Resolve( TAPosStore, TAPosFile, TAPosLine, TAPosCol);
      ResultText:= TTypeAtResolver.RenderJson(TAPosResult);
    end // if
    else if ToolName = 'rename_symbol' then
    begin
      var RenStore:= ResolveStore(Args);
      if RenStore = nil then
      begin
        SendError(AId, JSONRPC_SERVER_ERROR, NoStoreMessage);
        Exit;
      end;
      var RenQName := '';
      var RenTo    := '';
      var RenDryRun:= False;
      if Args.GetValue('qname') <> nil then RenQName:= Args.GetValue('qname').Value;
      if Args.GetValue('to'   ) <> nil then RenTo   := Args.GetValue('to'   ).Value;
      if Args.GetValue('dry_run') <> nil then RenDryRun:= Args.GetValue('dry_run').Value = 'true';
      if RenQName                                                                        = '' then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'rename_symbol requires qname');
        Exit;
      end;
      if RenTo = '' then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'rename_symbol requires to');
        Exit;
      end;
      { same refusal order as the CLI rename: conflict, include use, binary dfm }
      var RenRefuse:= TRenameRefactoring.ConflictReason(RenStore, RenQName, RenTo);
      if RenRefuse = '' then RenRefuse:= TRenameRefactoring.IncludeUseReason(RenStore, RenQName);
      if RenRefuse = '' then RenRefuse:= TRenameRefactoring.BinaryDfmReason(RenStore, RenQName);
      var RenEdits: TArray<TRenameEdit>:= nil;
      if RenRefuse = '' then RenEdits:= TRenameRefactoring.Build(RenStore, RenQName, RenTo);
      if (RenRefuse = '') and (Length(RenEdits) > 0) then RenRefuse:= TRenameRefactoring.StaleEditReason(RenEdits);
      if RenRefuse <> '' then
        ResultText:= '{"edits":[],"files_touched":0,"applied":false,' + '"error":"cannot rename -- ' + JsonEscape(RenRefuse) + '"}'
      else if Length(RenEdits) = 0 then
      begin
        ResultText:= '{"edits":[],"files_touched":0,"applied":false,' + '"error":"symbol not found: ' + JsonEscape(RenQName) + '"}';
      end
      else
      begin
        var RenEditsJson:= FormatRenameEditsAsJson(RenEdits);
        var RenApplyError: string:= '';
        var RenFilesTouched: Integer;
        var RenApplied     : Boolean;
        if RenDryRun then
        begin
          // Count distinct files from the edits array
          var RenFileSet:= TDictionary<string, Boolean>.Create;
          try
            var RenEd: TRenameEdit;
            for RenEd in RenEdits do RenFileSet.AddOrSetValue(RenEd.FilePath, True);
            RenFilesTouched:= RenFileSet.Count;
          finally
            RenFileSet.Free;
          end;
          RenApplied:= False;
        end
        else
        begin
          { lane 144 item 3: a write is proved occurrence by occurrence and passes the compile gate. }
          RenApplied:= False;
          RenFilesTouched:= 0;
          var RenLibs: TArray<ISymbolStore>:= nil;
          if Args.GetValue('library_db') <> nil then
            RenLibs:= [TSQLiteSymbolStore.CreateReadable(Args.GetValue('library_db').Value, True) as ISymbolStore];
          { Q17 (owner 2026-11-19): without library_db a write reads NO library; the served library (v151 OQ3) is dry-run only. }
          var RenOwners:= Default(TRenameOwnersRequest);
          RenOwners.ExeDir:= ExtractFilePath(ParamStr(0));
          if Args.GetValue('db') <> nil then RenOwners.PrimaryDb:= Args.GetValue('db').Value
          else if Length(FDbPaths) > 0 then RenOwners.PrimaryDb:= FDbPaths[0];
          if Args.GetValue('project') <> nil then RenOwners.PrimaryProject:= Args.GetValue('project').Value;
          RenOwners.QName:= RenQName;
          RenOwners.NewName:= RenTo;
          RenOwners.Libraries:= RenLibs;
          RenOwners.Writing:= True;
          var RenReach:= RenameAcrossOwners(RenOwners, ProveRename(RenStore, RenLibs, RenQName, RenTo));
          var RenProof:= RenReach.Proof;
          RenEdits:= RenProof.Edits;
          RenEditsJson:= FormatRenameEditsAsJson(RenEdits);
          if Length(RenProof.Refusals) > 0 then
            RenApplyError:= RefusalLine(RenProof.Refusals[0]) + Format(' (%d not proved)', [Length(RenProof.Refusals)])
          else if RenameUngatedSeam(RenEdits) then
          begin
            RenFilesTouched:= TRenameRefactoring.Apply(RenEdits, True);
            RenApplied:= True;
          end
          else if Args.GetValue('project') = nil then
            RenApplyError:= 'refused [' + CRefuseNoProject + ']: dry_run=false writes through the compile gate: pass project';
          if (RenApplyError = '') and not RenApplied then
          begin
            var RenOpts:= Default(TRenameGateOptions);
            RenOpts.Project:= Args.GetValue('project').Value;
            RenOpts.AlsoProjects:= RenReach.AlsoProjects;
            var RenGate:= ApplyRenameGated(RenEdits, RenOpts);
            RenApplied:= RenGate.Applied;
            if RenApplied then RenFilesTouched:= Length(RenGate.Tx.Written)
            else RenApplyError:= 'refused [' + RenGate.Refusal + ']: ' + RenGate.Detail;
          end;
        end;
        var RenAppliedStr: string;
        RenAppliedStr:= if RenApplied then 'true' else 'false';
        { W5-D: form files rename leaves alone (binary / unindexed .dfm) are reported, never refused }
        var RenSkipped: string:= '';
        for var RenNote: string in TRenameRefactoring.SkippedDfmNotes(RenStore, RenQName) do
          RenSkipped:= RenSkipped + (if RenSkipped = '' then '' else ',') + '"' + JsonEscape(RenNote) + '"';
        { E5: unbound refs another symbol also names are left unrenamed and reported }
        var RenCands: string:= '';
        for var RenCand: string in TRenameRefactoring.UnresolvedCandidateNotes(RenStore, RenQName) do
          RenCands:= RenCands + (if RenCands = '' then '' else ',') + '"' + JsonEscape(RenCand) + '"';
        ResultText:= '{"edits":' + RenEditsJson + ',"files_touched":' + IntToStr(RenFilesTouched) + ',"applied":' + RenAppliedStr +
          ',"skipped_dfm":[' + RenSkipped + '],"unresolved_candidates":[' + RenCands + ']' +
          (if RenApplyError = '' then '' else ',"error":"cannot rename -- ' + JsonEscape(RenApplyError) + '"') + '}';
      end; // else
    end // if
    else if ToolName = 'run_ast_checks' then
    begin
      var AstTarget:= '';
      if Args.GetValue('target') <> nil then AstTarget:= Args.GetValue('target').Value;
      if AstTarget = '' then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'run_ast_checks requires target');
        Exit;
      end;
      var AstStore:= ResolveStore(Args);
      ForgetRuleSkips;
      var AstFindings:= TAstChecker.Check(AstStore, AstTarget);
      var AstParts: TArray<string>;
      SetLength(AstParts, Length(AstFindings));
      var AstIdx: Integer;
      for AstIdx:= 0 to High(AstFindings) do
      begin
        var AF:= AstFindings[AstIdx];
        AstParts[AstIdx]:= '{"file":"' + JsonEscape(AF.FilePath) + '"' + ',"line":' + IntToStr(AF.StartLine) + ',"col":' + IntToStr(AF.StartCol) +
        ',"severity":"' + JsonEscape(AF.Severity) + '"' + ',"rule":"' + JsonEscape(AF.RuleId) + '"' + ',"message":"' + JsonEscape(AF.Message) + '"' + '}';
      end;
      var SkippedMember: string:= ''; { 2.7: a check that raised }
      for var Skip: TRuleSkip in RuleSkips do SkippedMember:= SkippedMember + (if SkippedMember = '' then '' else ',') + '"' + JsonEscape(Skip.Text) + '"';
      if SkippedMember <> '' then SkippedMember:= ',"skipped":[' + SkippedMember + ']';
      ResultText:= '{"findings":[' + string.Join(',', AstParts) + ']' + ',"count":' + IntToStr(Length(AstFindings)) + SkippedMember + '}';
    end // if
    else if ToolName = 'run_compile_check' then
    begin
      var CCTarget := '';
      var CCMsbuild:= '';
      if Args.GetValue('target') <> nil then CCTarget:= Args.GetValue('target').Value;
      if CCTarget = '' then
      begin
        SendError(AId, JSONRPC_INVALID_PARAMS, 'run_compile_check requires target');
        Exit;
      end;
      if Args.GetValue('msbuild_path') <> nil then CCMsbuild:= Args.GetValue('msbuild_path').Value;

      // Run the compiler / msbuild.
      var CCResult:= TCompileChecker.Run(CCTarget, {AFullBuild=}False, CCMsbuild);
      CCResult.Findings:= NormalizeFindings(CCResult.Findings, ExtractFilePath(CCTarget.Replace('/', '\')));

      { 2.14: stored only in the index the call names. The served stores are read-only: writing to one made every call an error. }
      var CCStored: string:= '';
      if Args.GetValue('db') <> nil then
      begin
        var CCWhyNot: string:= StoreCompilerMessages(Args.GetValue('db').Value, CCTarget, CCResult.Findings);
        CCStored:= if CCWhyNot = '' then ',"stored":true' else ',"stored":false,"not_stored_because":"' + JsonEscape(CCWhyNot) + '"';
      end;

      // Count by severity.
      var CCErrors  := 0;
      var CCWarnings:= 0;
      var CCHints   := 0;
      var CF: TCompilerFinding;
      for CF in CCResult.Findings do
      begin
        if SameText(CF.Severity, 'Error') then Inc(CCErrors)
        else if SameText(CF.Severity, 'Warning') then Inc(CCWarnings)
        else Inc(CCHints);
      end;

      // Build findings JSON array.
      var CCParts: TArray<string>;
      SetLength(CCParts, Length(CCResult.Findings));
      var CCIdx: Integer;
      for CCIdx:= 0 to High(CCResult.Findings) do
      begin
        CF:= CCResult.Findings[CCIdx];
        CCParts[CCIdx]:= '{"file":"' + JsonEscape(CF.RawPath) + '"' + ',"line":' + IntToStr(CF.LineNo) + ',"col":' + IntToStr(CF.ColNo) +
        ',"severity":"' + JsonEscape(CF.Severity) + '"' + ',"code":"' + JsonEscape(CF.Code) + '"' + ',"message":"' + JsonEscape(CF.Message) + '"' + '}';
      end;

      ResultText:= '{"findings":[' + string.Join(',', CCParts) + ']' + ',"by_severity":{' + '"errors":' + IntToStr(CCErrors) + ',"warnings":' + IntToStr(CCWarnings) +
      ',"hints":' + IntToStr(CCHints) + '}' + ',"exit_code":' + IntToStr(CCResult.ExitCode) + CCStored + '}';
    end // if
    else
    begin
      SendError(AId, JSONRPC_UNKNOWN_METHOD, 'unknown tool: ' + ToolName);
      Exit;
    end;
  finally
    { 2.2 LSPS7P: the next call sees lsp edges again unless it asks for dl_only too. }
    for var DlStore: TSQLiteSymbolStore in FDlOnlyStores do DlStore.DlOnly:= False;
    FDlOnlyStores:= nil;
    FDlOnly:= False;
    { 1.39.1: free the stand-in whenever `arguments` was not an object -- missing,
      a string, an array -- not only when missing (DLTester DLT.T4fs6.McpArgsLeak). }
    if ArgsVal is not TJSONObject then Args.Free;
  end; // try

  Reply:= TJSONObject.Create;
  var Content: TJSONArray:= TextContent(AnswerWithSkippedFiles(ResultText, FCallNote));
  if FCallNote <> '' then
    Content.AddElement(TJSONObject.Create.AddPair('type', 'text').AddPair('text', FCallNote));
  Reply.AddPair('content', Content);
  Reply.AddPair('isError', TJSONBool.Create(False));
  SendResult(AId, Reply);
end; // procedure

procedure TMCPServer.Run;
var
  Line  : string     ;
  Msg   : TJSONObject;
  Method: string     ;
  Id    : TJSONValue ;
  Params: TJSONObject;
  Parsed: TJSONValue ;
  Uri   : string     ;
begin
  // A request is UTF-8 (MCP frames stdio as UTF-8), the same as SendRaw's replies;
  // the default Input code page is ANSI and turned C3 A9 into two characters.
  SetTextCodePage(Input, CP_UTF8);
  while not Eof(Input) do
  begin
    ReadLn(Input, Line);
    Line:= Trim(Line);
    if Line = '' then Continue;
    Parsed:= TJSONObject.ParseJSONValue(Line);
    if (Parsed is not TJSONObject) then
    begin
      Parsed.Free;
      Continue;
    end;
    Msg:= TJSONObject(Parsed);
    try
      Method:= '';
      if Msg.GetValue('method') <> nil then Method:= Msg.GetValue('method').Value;
      Id:= Msg.GetValue('id');
      var ParamsVal:= Msg.GetValue('params');
      Params:= if ParamsVal is TJSONObject then TJSONObject(ParamsVal) else nil;

      if Method = 'initialize' then HandleInitialize(Id)
      else if (Method = 'initialized') or (Method = 'notifications/initialized') then
        // notification, no response
      else if Method = 'tools/list' then HandleToolsList(Id)
      else if Method = 'tools/call' then HandleToolsCall(Id, Params)
      else if Method = 'ping' then SendResult(Id, TJSONObject.Create)
      // We expose no prompts and no resources -- but each method must answer
      // with ITS OWN key. Sharing one branch made resources/list reply
      // {"prompts":[]}: a SUCCESS carrying no `resources` member, which is
      // harder on a client than a clean -32601, because it walks straight into
      // result.resources.length. Guarded by DLTester DLT.T4fs5.McpProtocolGuard.
      else if Method = 'prompts/list' then
        SendResult(Id, TJSONObject.Create.AddPair('prompts'  , TJSONArray.Create))
      else if Method = 'resources/list' then
        SendResult(Id, TJSONObject.Create.AddPair('resources', TJSONArray.Create))
      else if Method = 'resources/templates/list' then
        SendResult(Id, TJSONObject.Create.AddPair('resourceTemplates', TJSONArray.Create))
      else if Method = 'resources/read' then
      begin
        // Every URI is unknown because we advertise none. -32002 is the MCP
        // convention for that; -32601 would claim the METHOD is missing, which
        // is a different and misleading thing to tell a client.
        Uri:= '';
        if (Params <> nil) and (Params.GetValue('uri') <> nil) then Uri:= Params.GetValue('uri').Value;
        SendError(Id, -32002, 'resource not found: ' + Uri);
      end
      else if Method <> '' then SendError(Id, JSONRPC_UNKNOWN_METHOD, 'method not found: ' + Method);
    finally
      Msg.Free;
    end; // try
  end; // while
end; // procedure

end.
