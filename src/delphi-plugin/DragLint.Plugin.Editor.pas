unit DragLint.Plugin.Editor;

interface

uses
  System.SysUtils
  , System.Classes
  , System.JSON
  , Vcl.Menus
  , Vcl.Dialogs
  , ToolsAPI
  , DragLint.Plugin.LspClient
  , DragLint.Plugin.HoverForm
  ;

const (* v0.40.1: hardcoded version; build stamp resolved at runtime from the
     loaded BPL's file modtime (see PluginBuildTag). Compiler intrinsics
     like the dollar-I DATE/TIME macros emit unquoted strings in Delphi 13
     and don't fit in a const expression. *)
  PLUGIN_VERSION = 'v2.20.0';

  { Stamp every user-visible plugin dialog with the version + the actual
  build time of the BPL the IDE has loaded so the user can verify at a
  glance that they are testing the latest build. }
/// <summary><!-- drag-lint:auto sum -->Stamp every user-visible plugin dialog with the
/// version + the actual build time of the BPL the IDE has loaded so the user can verify
/// at a glance that they are testing the latest build.</summary>
/// <returns><!-- drag-lint:auto -->string -- Observed: 'drag-lint plugin ' +
/// PLUGIN_VERSION + ' (BPL built ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Age) + ')';
/// 'drag-lint plugin ' + PLUGIN_VERSION + ' (BPL build time unknown)'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.InvokeLintBuffer (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeOpenLog (DragLint.Plugin.Editor.pas), DragLint.Plugin.Wizard.TDragLintWizard.Execute (DragLint.Plugin.Wizard.pas)</para>
/// <para>Calls: FileAge, FormatDateTime, GetModuleName</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PluginBuildTag: string;

{ v0.40.3: exposed so HoverTracker can reuse the shared LSP client for
  dwell-triggered textDocument/hover queries. Returns nil if startup or
  initialize failed. Called only from main thread. }
/// <summary><!-- drag-lint:auto sum -->v0.40.3: exposed so HoverTracker can reuse the
/// shared LSP client for dwell-triggered textDocument/hover queries. Returns nil if
/// startup or initialize failed. Called only from main thread.</summary>
/// <returns><!-- drag-lint:auto -->TDragLintLspClient -- Observed: nil; GLspClient.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.BroadcastDidSaveForAffectedFiles (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.DoCompletion (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeDiagnostics (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeGoToDefinition (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeHover (DragLint.Plugin.Editor.pas) (+9 more)</para>
/// <para>Calls: DRagLint.Core.EngineHold.EngineHoldNote, DRagLint.Core.EngineHold.EngineIsHeld, DragLint.Plugin.DbResolver.GetActiveProjectFilePath, DragLint.Plugin.DbResolver.ResolveActiveIndexDbs, DragLint.Plugin.Editor.UpdateLspStatusIndicator, DragLint.Plugin.EditViewNotifier.DragLintForgetDiagnosticsAsked, DragLint.Plugin.ExeResolver.EngineExeOrEmpty, DragLint.Plugin.LspClient.DebugLog, DragLint.Plugin.LspClient.GetPluginLogPath, DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Create (+22 more)</para>
/// <para>Complexity: 25 (cyclomatic, outer body), 232 lines (full implementation)</para>
/// <para>Catches: Exception (empty); Exception (swallowed)</para>
/// <seealso cref="DRagLint.Core.EngineHold.EngineHoldNote"/>
/// <seealso cref="DRagLint.Core.EngineHold.EngineIsHeld"/>
/// <seealso cref="DragLint.Plugin.DbResolver.GetActiveProjectFilePath"/>
/// <seealso cref="DragLint.Plugin.DbResolver.ResolveActiveIndexDbs"/>
/// <seealso cref="DragLint.Plugin.Editor.UpdateLspStatusIndicator"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EnsureLspClient: TDragLintLspClient;

/// <summary>The shared LSP client if one already exists, WITHOUT starting one.</summary>
/// <returns>The live client, or nil when none has been created yet.</returns>
/// <remarks>
/// Exists for status/diagnostic readers. EnsureLspClient SPAWNS a server
/// as a side effect, so a status panel calling it would create the very thing it
/// was asked to report on -- and, before the 2026-08-17 spawn-storm fix, do it
/// while the machine was already saturated. Main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Diagnose.DiagConnections (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.Editor.CancelCallerCounts (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.LspCallerCounts (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.ShowServerText (DragLint.Plugin.Editor.pas) (+2 more)</para>
/// <para>Returns: GLspClient</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CurrentLspClient: TDragLintLspClient;

/// <summary>Drops the running count of a file's caller notes: the file is being closed.</summary>
/// <param name="AFilePath">The file; a count of another one goes on.</param>
/// <remarks>Main thread only. The file is asked for again when it is opened again.</remarks>
procedure CancelCallerCounts(const AFilePath: string);


{ v0.40.8c: exposed for the dwell tracker so it can produce the same
  "kind   name   --   unit.pas (line)" header that menu InvokeHover does. }
/// <summary><!-- drag-lint:auto sum -->v0.40.8c: exposed for the dwell tracker so it can
/// produce the same "kind name -- unit.pas (line)" header that menu InvokeHover does.</summary>
/// <param name="AMarkdown"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto type -->string</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.InvokeHover (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeHoverPlain (DragLint.Plugin.Editor.pas), DragLint.Plugin.HoverTracker.TDragLintHoverHelper.ShowHoverPopup (DragLint.Plugin.HoverTracker.pas)</para>
/// <para>Calls: CharInSet, Copy, Pos, Trim</para>
/// <para>Complexity: 31 (cyclomatic, outer body), 114 lines (full implementation)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExtractHoverHeader  (const AMarkdown: string): string;
/// <param name="AMarkdown"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: AMarkdown; SB.ToString.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.InvokeHover (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeHoverPlain (DragLint.Plugin.Editor.pas), DragLint.Plugin.HoverTracker.TDragLintHoverHelper.ShowHoverPopup (DragLint.Plugin.HoverTracker.pas)</para>
/// <para>Calls: Trim</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function StripFirstHeaderLine(const AMarkdown: string): string;


/// <summary>The identifier the caret is sitting in (or immediately after) in
/// the active editor.</summary>
/// <returns>The identifier, or an empty string when the caret is on
/// whitespace, punctuation or outside any word.</returns>
/// <remarks>
/// PROMOTED TO THE INTERFACE for the dwell tracker, which needs the
/// symbol name BEFORE it issues its hover request -- the name the SERVER
/// resolves arrives only in the answer, which is too late to put in a
/// "thinking" note. Shared rather than copied: two implementations of "what is
/// under the caret" would drift, and the menu path and the dwell path showing
/// different names for the same caret is exactly the confusion the note exists
/// to remove. Main thread only; never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Cmd.ChangeSignature.InvokeChangeSignature (DragLint.Plugin.Cmd.ChangeSignature.pas), DragLint.Plugin.Cmd.CreateOverload.InvokeCreateOverload (DragLint.Plugin.Cmd.CreateOverload.pas), DragLint.Plugin.Cmd.DmSplit.InvokeDmSplit (DragLint.Plugin.Cmd.DmSplit.pas), DragLint.Plugin.Cmd.EnumHelper.PrefillQNameThen (DragLint.Plugin.Cmd.EnumHelper.pas), DragLint.Plugin.Cmd.ExtractSuperclass.InvokeExtractSuperclass (DragLint.Plugin.Cmd.ExtractSuperclass.pas) (+15 more)</para>
/// <para>Calls: CharInSet, Copy, DragLint.Plugin.Editor.IdentifierAtCursor.IsIdentChar, PAnsiChar, SetString, Supports</para>
/// <para>Returns: ''; Copy(LineText, Lo, Hi - Lo + 1)</para>
/// <para>Complexity: 29 (cyclomatic, outer body), 84 lines (full implementation)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DragLint.Plugin.Editor.IdentifierAtCursor.IsIdentChar"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IdentifierAtCursor: string;

type
  /// <summary>How an asynchronous hover lookup ended.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeHoverPlain (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.ParseHoverBundleReply (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.RequestHoverBundleAsync (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.RequestHoverTextAsync (DragLint.Plugin.Editor.pas) (+4 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDLHoverStatus = (
    hvsOk         , { an answer with markdown (the model may still be empty) }
    hvsEmpty      , { the engine answered, but nothing is indexed there      }
    hvsUnsupported, { the engine answered with an error (predates the method) }
    hvsTimeout      { no answer in time -- the engine is busy                  }
  );

  /// <summary>Receives a hover bundle on the MAIN thread.</summary>
  /// <param name="AId">The request id RequestHoverBundleAsync returned.</param>
  /// <param name="AStatus">How the lookup ended; the other arguments are
  /// meaningful only for hvsOk.</param>
  /// <param name="AMarkdown"><!-- drag-lint:auto type -->const string</param>
  /// <param name="AQName"><!-- drag-lint:auto type -->const string</param>
  /// <param name="AModel"><!-- drag-lint:auto type -->const TDragLintHoverModel</param>
  /// <param name="ACallers"><!-- drag-lint:auto type -->const TArray&lt;TDragLintCallerInfo&gt;</param>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.RequestHoverBundleAsync (DragLint.Plugin.Editor.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDLHoverBundleDone = reference to procedure(AId: Integer; AStatus: TDLHoverStatus;
    const AMarkdown, AQName: string; const AModel: TDragLintHoverModel;
    const ACallers: TArray<TDragLintCallerInfo>);

  /// <summary>Receives plain hover markdown on the MAIN thread.</summary>
  /// <param name="AId"><!-- drag-lint:auto type -->Integer</param>
  /// <param name="AStatus"><!-- drag-lint:auto type -->TDLHoverStatus</param>
  /// <param name="AMarkdown"><!-- drag-lint:auto type -->const string</param>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.RequestHoverTextAsync (DragLint.Plugin.Editor.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDLHoverTextDone = reference to procedure(AId: Integer; AStatus: TDLHoverStatus; const AMarkdown: string);

/// <summary>Asks the running LSP server for hover markdown, the structured
/// model and the CALLED FROM rows in ONE request, WITHOUT waiting.</summary>
/// <param name="AUri">Document uri of the hovered file.</param>
/// <param name="ALine">0-based line, as the LSP counts them.</param>
/// <param name="ACol">0-based character offset.</param>
/// <param name="ADone">Called once on the main thread with the parsed answer --
/// unless the request is cancelled (TDragLintLspClient.CancelRequest) or the
/// client is stopped first, in which case never.</param>
/// <returns>The request id (&gt; 0), or 0 when nothing was sent (no connected
/// client, the bundle is known to be unsupported, the queue refused it); ADone
/// is then never called.</returns>
/// <remarks>
/// 2026-10-29: replaces the blocking FetchHoverBundle, which held the
/// IDE main thread for up to 5 s per dwell on a busy engine. Syncs the live
/// buffer (a queued, coalesced didChange) before asking. An hvsUnsupported
/// answer latches for the session; later calls return 0 and the caller falls
/// back to RequestHoverTextAsync. Main thread only; never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.InvokeHover (DragLint.Plugin.Editor.pas), DragLint.Plugin.HoverTracker.TDragLintHoverHelper.OnHoverBundleAnswer (DragLint.Plugin.HoverTracker.pas), DragLint.Plugin.HoverTracker.TDragLintHoverHelper.OnTick (DragLint.Plugin.HoverTracker.pas)</para>
/// <para>Calls: ADone, Default, DragLint.Plugin.Editor.EnsureLspClient, DragLint.Plugin.Editor.MakeTextDocumentPositionParams, DragLint.Plugin.Editor.ParseHoverBundleReply, DragLint.Plugin.Editor.SyncLiveBufferToLsp, DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.RequestAsync, DragLint.Plugin.Telemetry.DLT, Format, GetTickCount64</para>
/// <para>Returns: 0</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DragLint.Plugin.Editor.EnsureLspClient"/>
/// <seealso cref="DragLint.Plugin.Editor.MakeTextDocumentPositionParams"/>
/// <seealso cref="DragLint.Plugin.Editor.ParseHoverBundleReply"/>
/// <seealso cref="DragLint.Plugin.Editor.SyncLiveBufferToLsp"/>
/// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.RequestAsync"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RequestHoverBundleAsync(const AUri: string; ALine, ACol: Integer; const ADone: TDLHoverBundleDone): Integer;

/// <summary>Asks for plain textDocument/hover markdown WITHOUT waiting -- the
/// fallback for an engine that predates draglint/hoverBundle.</summary>
/// <param name="AUri">Document uri.</param>
/// <param name="ALine">0-based line.</param>
/// <param name="ACol">0-based character offset.</param>
/// <param name="ADone">Called once on the main thread, unless cancelled.</param>
/// <returns>The request id, or 0 when nothing was sent.</returns>
/// <remarks>
/// Main thread only; never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.InvokeHoverPlain (DragLint.Plugin.Editor.pas), DragLint.Plugin.HoverTracker.TDragLintHoverHelper.OnHoverBundleAnswer (DragLint.Plugin.HoverTracker.pas), DragLint.Plugin.HoverTracker.TDragLintHoverHelper.OnTick (DragLint.Plugin.HoverTracker.pas)</para>
/// <para>Calls: ADone, DragLint.Plugin.Editor.EnsureLspClient, DragLint.Plugin.Editor.ExtractHoverMarkdown, DragLint.Plugin.Editor.MakeTextDocumentPositionParams, DragLint.Plugin.Editor.SyncLiveBufferToLsp, DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.RequestAsync</para>
/// <para>Returns: 0</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DragLint.Plugin.Editor.EnsureLspClient"/>
/// <seealso cref="DragLint.Plugin.Editor.ExtractHoverMarkdown"/>
/// <seealso cref="DragLint.Plugin.Editor.MakeTextDocumentPositionParams"/>
/// <seealso cref="DragLint.Plugin.Editor.SyncLiveBufferToLsp"/>
/// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.RequestAsync"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RequestHoverTextAsync(const AUri: string; ALine, ACol: Integer; const ADone: TDLHoverTextDone): Integer;

/// <summary>True once the engine answered hoverBundle with an error this
/// session; the dwell then asks RequestHoverTextAsync instead.</summary>
/// <returns>The session latch.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.HoverTracker.TDragLintHoverHelper.OnTick (DragLint.Plugin.HoverTracker.pas)</para>
/// <para>Returns: FBundleUnsupported</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function HoverBundleUnsupported: Boolean;

/// <summary>Spawns ACmdLine via CreateProcessW with merged stdout+stderr
/// capture and blocks until the child exits (or ATimeoutMs elapses).</summary>
/// <param name="ACmdLine">Full command line (exe path already quoted by the caller).</param>
/// <param name="AOutput">Receives the full captured text output.</param>
/// <param name="ATimeoutMs">Wait budget in ms; 0 means INFINITE.</param>
/// <returns>The process exit code, or -1 on spawn failure.</returns>
/// <remarks>
/// v0.88: exposed so the Structure form's AutoFix menu can reuse the
/// one shared spawn helper instead of duplicating CreateProcess plumbing.
/// Synchronous -- call from a context where a brief block is acceptable.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.About.StartBackgroundSelfInfoFetch (DragLint.Plugin.About.pas), DragLint.Plugin.Editor.DLRunReport (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.FetchHoverCallers (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.FetchHoverModel (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeReverseCallTreeMessages (DragLint.Plugin.Editor.pas) (+4 more)</para>
/// <para>Calls: DragLint.Plugin.ProcRun.RunCaptureStdout</para>
/// <para>Returns: RunCaptureStdout(ACmdLine, AOutput, ATimeoutMs)</para>
/// <seealso cref="DragLint.Plugin.ProcRun.RunCaptureStdout"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunAndCaptureStdout(const ACmdLine: string; out AOutput: string; ATimeoutMs: Integer = 60000): Integer;

/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Wizard.Register (DragLint.Plugin.Wizard.pas)</para>
/// <para>Calls: BoolToStr, DRagLint.Core.ThreadJoin.QueueOwned, DragLint.Plugin.AutoComplete.StartAutoComplete, DragLint.Plugin.Cmd152.BuildCmd152Menu, DragLint.Plugin.Cmd152.Cmd152Table, DragLint.Plugin.Dialogs.IdePickFromList, DragLint.Plugin.Editor.AddIndexedItem, DragLint.Plugin.Editor.AddSectionHeader, DragLint.Plugin.Editor.AddSeparator, DragLint.Plugin.Editor.AddWrappedItem (+35 more)</para>
/// <para>Catches: Exception (empty)</para>
/// <seealso cref="DRagLint.Core.ThreadJoin.QueueOwned"/>
/// <seealso cref="DragLint.Plugin.AutoComplete.StartAutoComplete"/>
/// <seealso cref="DragLint.Plugin.Cmd152.BuildCmd152Menu"/>
/// <seealso cref="DragLint.Plugin.Cmd152.Cmd152Table"/>
/// <seealso cref="DragLint.Plugin.Dialogs.IdePickFromList"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RegisterDragLintMenu;
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.finalization (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DRagLint.Core.GhostText.TGhostTextServer.Stop, DragLint.Plugin.AboutForm.CloseAboutDialog, DragLint.Plugin.AutoComplete.StopAutoComplete, DragLint.Plugin.CallViewWindow.UnregisterDragLintCallView, DragLint.Plugin.ChartFrame.UnregisterDragLintChart, DragLint.Plugin.ConvertLaunch.ShutdownConvertLaunch, DragLint.Plugin.Editor.TDStep, DragLint.Plugin.EditorLocalMenu.UnregisterDragLintEditorLocalMenu, DragLint.Plugin.EditViewNotifier.UnregisterDragLintEditViewNotifier, DragLint.Plugin.GraphWindow.UnregisterDragLintGraph (+10 more)</para>
/// <para>Catches: Exception (empty)</para>
/// <seealso cref="DRagLint.Core.GhostText.TGhostTextServer.Stop"/>
/// <seealso cref="DragLint.Plugin.AboutForm.CloseAboutDialog"/>
/// <seealso cref="DragLint.Plugin.AutoComplete.StopAutoComplete"/>
/// <seealso cref="DragLint.Plugin.CallViewWindow.UnregisterDragLintCallView"/>
/// <seealso cref="DragLint.Plugin.ChartFrame.UnregisterDragLintChart"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure UnregisterDragLintMenu;


{ Invoke* procedures are also called by the keyboard binding unit }
/// <summary><!-- drag-lint:auto sum -->Invoke* procedures are also called by the keyboard
/// binding unit</summary>
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas), DragLint.Plugin.Keyboard.TDragLintKeyboardBinding.HoverKey (DragLint.Plugin.Keyboard.pas)</para>
/// <para>Calls: DragLint.Plugin.Editor.EnsureLspClient, DragLint.Plugin.Editor.ExtractHoverHeader, DragLint.Plugin.Editor.GetActiveEditorInfo, DragLint.Plugin.Editor.InvokeHoverPlain, DragLint.Plugin.Editor.MenuHoverToken, DragLint.Plugin.Editor.RequestHoverBundleAsync, DragLint.Plugin.Editor.StripFirstHeaderLine, DragLint.Plugin.EditorPopup.EditorPopupPoint, DragLint.Plugin.HoverForm.CloseDragLintHover, DragLint.Plugin.HoverForm.ShowDragLintHover/7 (+9 more)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DragLint.Plugin.Editor.EnsureLspClient"/>
/// <seealso cref="DragLint.Plugin.Editor.ExtractHoverHeader"/>
/// <seealso cref="DragLint.Plugin.Editor.GetActiveEditorInfo"/>
/// <seealso cref="DragLint.Plugin.Editor.InvokeHoverPlain"/>
/// <seealso cref="DragLint.Plugin.Editor.MenuHoverToken"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeHover     (Sender: TObject);
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas), DragLint.Plugin.Keyboard.TDragLintKeyboardBinding.CompletionKey (DragLint.Plugin.Keyboard.pas)</para>
/// <para>Calls: DragLint.Plugin.Editor.DoCompletion</para>
/// <seealso cref="DragLint.Plugin.Editor.DoCompletion"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeCompletion(Sender: TObject);
{ v0.46: silent auto-trigger (typed '.') -- no dialogs, only pops if items. }
/// <summary><!-- drag-lint:auto sum -->v0.46: silent auto-trigger (typed '.') -- no
/// dialogs, only pops if items.</summary>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AutoComplete.TAutoCompleter.OnTick (DragLint.Plugin.AutoComplete.pas)</para>
/// <para>Calls: DragLint.Plugin.Editor.DoCompletion</para>
/// <seealso cref="DragLint.Plugin.Editor.DoCompletion"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeCompletionAuto;
{ v0.46: quick-fix -- add the unit for the undeclared identifier at the cursor
  (bound to Ctrl+Alt+U). }
/// <summary><!-- drag-lint:auto sum -->v0.46: quick-fix -- add the unit for the
/// undeclared identifier at the cursor (bound to Ctrl+Alt+U).</summary>
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas), DragLint.Plugin.Keyboard.TDragLintKeyboardBinding.QuickFixUsesKey (DragLint.Plugin.Keyboard.pas)</para>
/// <para>Calls: DRagLint.Core.UsesInsert.TUsesText.SectionWord, DragLint.Plugin.Editor.DLAddUnitsToImplUses, DragLint.Plugin.Editor.DLCursorUndeclaredUnitThen, DragLint.Plugin.MissingUses.DLAddUnitToUsesSection, DragLint.Plugin.MissingUses.DLCursorMissingUses, DragLint.Plugin.ThemeHook.IdeShowMessage</para>
/// <seealso cref="DRagLint.Core.UsesInsert.TUsesText.SectionWord"/>
/// <seealso cref="DragLint.Plugin.Editor.DLAddUnitsToImplUses"/>
/// <seealso cref="DragLint.Plugin.Editor.DLCursorUndeclaredUnitThen"/>
/// <seealso cref="DragLint.Plugin.MissingUses.DLAddUnitToUsesSection"/>
/// <seealso cref="DragLint.Plugin.MissingUses.DLCursorMissingUses"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeQuickFixUses (Sender: TObject);
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: Default, DragLint.Plugin.Editor.DLParseSingleFieldLine, DragLint.Plugin.Editor.ReadActiveBufferText, DragLint.Plugin.FieldToPropertyModel.FieldToPropertyPreviewJson, DragLint.Plugin.FieldToPropertyModel.FieldToPropertyText, DragLint.Plugin.RefactorDialog.ShowSharedRefactorDialog, DragLint.Plugin.Telemetry.DLT, DragLint.Plugin.ThemeHook.IdeShowMessage, Format, pDone, Supports</para>
/// <seealso cref="DragLint.Plugin.Editor.DLParseSingleFieldLine"/>
/// <seealso cref="DragLint.Plugin.Editor.ReadActiveBufferText"/>
/// <seealso cref="DragLint.Plugin.FieldToPropertyModel.FieldToPropertyPreviewJson"/>
/// <seealso cref="DragLint.Plugin.FieldToPropertyModel.FieldToPropertyText"/>
/// <seealso cref="DragLint.Plugin.RefactorDialog.ShowSharedRefactorDialog"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeConvertFieldToProperty(Sender: TObject);
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas), DragLint.Plugin.Keyboard.TDragLintKeyboardBinding.SignatureKey (DragLint.Plugin.Keyboard.pas)</para>
/// <para>Calls: DragLint.Plugin.Editor.CaretStillAt, DragLint.Plugin.Editor.EnsureLspClient, DragLint.Plugin.Editor.GetActiveEditorInfo, DragLint.Plugin.Editor.MakeTextDocumentPositionParams, DragLint.Plugin.EditorPopup.EditorPopupPoint, DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.RequestAsync, DragLint.Plugin.MessageLoop.RunInMessageLoop, DragLint.Plugin.SignatureForm.ShowDragLintSignature, DragLint.Plugin.StatusBar.SetDragLintNote, DragLint.Plugin.ThemeHook.IdeShowMessage</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 72 lines (full implementation)</para>
/// <seealso cref="DragLint.Plugin.Editor.CaretStillAt"/>
/// <seealso cref="DragLint.Plugin.Editor.EnsureLspClient"/>
/// <seealso cref="DragLint.Plugin.Editor.GetActiveEditorInfo"/>
/// <seealso cref="DragLint.Plugin.Editor.MakeTextDocumentPositionParams"/>
/// <seealso cref="DragLint.Plugin.EditorPopup.EditorPopupPoint"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeSignatureHelp(Sender: TObject);
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.Keyboard.TDragLintKeyboardBinding.DiagnosticsKey (DragLint.Plugin.Keyboard.pas)</para>
/// <para>Calls: DragLint.Plugin.Editor.EnsureLspClient, DragLint.Plugin.Editor.GetActiveEditorInfo, DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Notify, DragLint.Plugin.ThemeHook.IdeShowMessage</para>
/// <seealso cref="DragLint.Plugin.Editor.EnsureLspClient"/>
/// <seealso cref="DragLint.Plugin.Editor.GetActiveEditorInfo"/>
/// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Notify"/>
/// <seealso cref="DragLint.Plugin.ThemeHook.IdeShowMessage"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeDiagnostics  (Sender: TObject);
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas), DragLint.Plugin.Keyboard.TDragLintKeyboardBinding.RenameKey (DragLint.Plugin.Keyboard.pas)</para>
/// <para>Calls: DragLint.Plugin.Editor.RenameAtCaret, DragLint.Plugin.IndexWait.WhenIndexReady, DragLint.Plugin.JobQueue.JobQueue, DragLint.Plugin.JobQueue.TDragLintJobQueue.IndexJobOpen, DragLint.Plugin.StatusBar.SetDragLintNote</para>
/// <seealso cref="DragLint.Plugin.Editor.RenameAtCaret"/>
/// <seealso cref="DragLint.Plugin.IndexWait.WhenIndexReady"/>
/// <seealso cref="DragLint.Plugin.JobQueue.JobQueue"/>
/// <seealso cref="DragLint.Plugin.JobQueue.TDragLintJobQueue.IndexJobOpen"/>
/// <seealso cref="DragLint.Plugin.StatusBar.SetDragLintNote"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeRename       (Sender: TObject);
{ Batch E Task 3: reverse call tree (Messages window), exposed to the
  keyboard binding unit (Ctrl+Alt+K) the same way InvokeRename etc. are --
  must be forward-declared here in the interface section, since Keyboard.pas
  can only see identifiers Editor.pas exports from its interface, not ones
  declared only in its implementation section (mutual implementation-uses
  does not itself grant visibility). }
/// <summary><!-- drag-lint:auto sum -->Batch E Task 3: reverse call tree (Messages
/// window), exposed to the keyboard binding unit (Ctrl+Alt+K) the same way InvokeRename
/// etc. are -- must be forward-declared here in the interface section, since Keyboard.pas
/// can only see identifiers Editor.pas exports from its interface, not ones declared only
/// in its implementation section (mutual implementation-uses does not itself grant
/// visibility).</summary>
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.InvokeReverseCallTreeChoose (DragLint.Plugin.Editor.pas), DragLint.Plugin.Keyboard.TDragLintKeyboardBinding.ReverseCallTreeKey (DragLint.Plugin.Keyboard.pas)</para>
/// <para>Calls: DRagLint.Core.ThreadJoin.CreateOwnedAnonymousThread, DRagLint.Core.ThreadJoin.QueueOwned, DragLint.Plugin.Editor.DLAskQName, DragLint.Plugin.Editor.DLExe64, DragLint.Plugin.Editor.ResolvePrimaryIndexDb, DragLint.Plugin.Editor.RunAndCaptureStdout, DragLint.Plugin.Editor.SliceJsonBracket, DragLint.Plugin.Editor.WalkCallers, DragLint.Plugin.Telemetry.DLT, DragLint.Plugin.ThemeHook.IdeShowMessage, Format, StringOfChar, Supports</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 114 lines (full implementation)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.Core.ThreadJoin.CreateOwnedAnonymousThread"/>
/// <seealso cref="DRagLint.Core.ThreadJoin.QueueOwned"/>
/// <seealso cref="DragLint.Plugin.Editor.DLAskQName"/>
/// <seealso cref="DragLint.Plugin.Editor.DLExe64"/>
/// <seealso cref="DragLint.Plugin.Editor.ResolvePrimaryIndexDb"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeReverseCallTreeMessages(Sender: TObject);
/// <summary>Builds the butterfly call graph (callers + callees) for the symbol
/// under the caret (prompts for a qname) and shows it in the dock's Call Graph
/// tab. Shells drag-lint reverse-calltree --format json twice (callers, then
/// --direction callees) on a background thread, then marshals both JSON docs to
/// the dock via TThread.Queue. Bound to Ctrl+Alt+B and a Uses &amp; Dependencies
/// menu item.</summary>
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas), DragLint.Plugin.Keyboard.TDragLintKeyboardBinding.ButterflyKey (DragLint.Plugin.Keyboard.pas)</para>
/// <para>Calls: DragLint.Plugin.Editor.DLAskQName, DragLint.Plugin.Editor.ResolvePrimaryIndexDb, DragLint.Plugin.Editor.ShowButterflyForQName, DragLint.Plugin.ThemeHook.IdeShowMessage</para>
/// <seealso cref="DragLint.Plugin.Editor.DLAskQName"/>
/// <seealso cref="DragLint.Plugin.Editor.ResolvePrimaryIndexDb"/>
/// <seealso cref="DragLint.Plugin.Editor.ShowButterflyForQName"/>
/// <seealso cref="DragLint.Plugin.ThemeHook.IdeShowMessage"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeButterfly(Sender: TObject);
/// <summary>Rebuilds the index of the active project (Rebuild Index for This Project) as a background job.</summary>
/// <param name="pWhy">Why this is offered, the first sentence of the question for a project that is in no manifest; '' = that no
/// index section owns the project yet.</param>
/// <remarks>A project in no manifest: shows its name and asks first; only a click on Yes registers it (the engine writes the
/// manifest) and then builds its index. Two sections that claim the project: explains it and changes nothing. Main thread only.</remarks>
procedure RebuildActiveProjectIndex(const pWhy: string = '');
/// <summary>Shells reverse-calltree --format json twice (callers, then --direction
/// callees) for AQName against ADb on a background thread, slices each stdout to
/// its JSON object, then marshals onto the main thread via TThread.Queue to show
/// the dock and call GDockFrame.PopulateButterfly with both slices. Factored out
/// of InvokeButterfly so other entry points (e.g. the Structure form's context
/// menu) can jump straight to the butterfly view without re-prompting for a
/// qname. Safe with a nil GDockFrame (no-op) or empty/failed CLI output
/// (PopulateButterfly renders "(0)" roots rather than erroring).</summary>
/// <param name="AQName"><!-- drag-lint:auto type -->const string</param>
/// <param name="ADb"><!-- drag-lint:auto type -->const string</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.InvokeButterfly (DragLint.Plugin.Editor.pas), DragLint.Plugin.StructureForm.TDragLintStructureForm.ShowInButterflyClick (DragLint.Plugin.StructureForm.pas)</para>
/// <para>Calls: DragLint.Plugin.DockForm.ShowDragLintDockButterfly, DragLint.Plugin.Editor.DLExe64, DragLint.Plugin.Editor.RunGraphStage, DragLint.Plugin.Editor.SliceJsonBracket, DragLint.Plugin.Telemetry.DLT, Format</para>
/// <seealso cref="DragLint.Plugin.DockForm.ShowDragLintDockButterfly"/>
/// <seealso cref="DragLint.Plugin.Editor.DLExe64"/>
/// <seealso cref="DragLint.Plugin.Editor.RunGraphStage"/>
/// <seealso cref="DragLint.Plugin.Editor.SliceJsonBracket"/>
/// <seealso cref="DragLint.Plugin.Telemetry.DLT"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ShowButterflyForQName(const AQName, ADb: string);
{ v0.26: compiler diagnostics }
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons (DragLint.Plugin.AboutForm.pas)</para>
/// <para>Calls: DragLint.Plugin.Editor.RunGhostRecover</para>
/// <seealso cref="DragLint.Plugin.Editor.RunGhostRecover"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeGhostRecover   (Sender: TObject);
{ v0.47: non-interactive recovery for a SPECIFIC project; the project-open
  notifier calls this once a .dproj is actually loaded (the BPL-load startup
  pass runs before any project exists and would otherwise miss the crash). }
/// <summary><!-- drag-lint:auto sum -->v0.47: non-interactive recovery for a SPECIFIC
/// project; the project-open notifier calls this once a .dproj is actually loaded (the
/// BPL-load startup pass runs before any project exists and would otherwise miss the
/// crash).</summary>
/// <param name="AProjFile"><!-- drag-lint:auto type -->const string</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.ProjectNotifier.TDragLintProjectNotifier.FileNotification (DragLint.Plugin.ProjectNotifier.pas)</para>
/// <para>Calls: DragLint.Plugin.Editor.RunGhostRecoverFor</para>
/// <seealso cref="DragLint.Plugin.Editor.RunGhostRecoverFor"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RunGhostRecoverForProject(const AProjFile: string);
{ v0.48: silent plain compile of a SPECIFIC project, for the project-open
  notifier's startup compile (AutoCompileOnStartup). }
/// <param name="AProjFile"><!-- drag-lint:auto type -->const string</param>
/// <remarks>
/// <!-- drag-lint:auto -->v0.48: silent plain compile of a SPECIFIC project, for the project-open
/// notifier's startup compile (AutoCompileOnStartup).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.ProjectNotifier.TDragLintProjectNotifier.FileNotification (DragLint.Plugin.ProjectNotifier.pas)</para>
/// <para>Calls: DragLint.Plugin.Editor.RunCompileDiagnoseAsync</para>
/// <seealso cref="DragLint.Plugin.Editor.RunCompileDiagnoseAsync"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure TriggerProjectCompile(const AProjFile: string);
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons (DragLint.Plugin.AboutForm.pas)</para>
/// <para>Calls: DragLint.Plugin.CliAsync.RunCliAsync, DragLint.Plugin.Editor.BroadcastDidSaveForAffectedFiles, DragLint.Plugin.Editor.DLExe64, DragLint.Plugin.Editor.ResolvePrimaryIndexDb, DragLint.Plugin.ThemeHook.IdeShowMessage, Format, LowerCase</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 69 lines (full implementation)</para>
/// <seealso cref="DragLint.Plugin.CliAsync.RunCliAsync"/>
/// <seealso cref="DragLint.Plugin.Editor.BroadcastDidSaveForAffectedFiles"/>
/// <seealso cref="DragLint.Plugin.Editor.DLExe64"/>
/// <seealso cref="DragLint.Plugin.Editor.ResolvePrimaryIndexDb"/>
/// <seealso cref="DragLint.Plugin.ThemeHook.IdeShowMessage"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeImportLog(Sender: TObject);
{ v0.27: YADF format integration }
/// <summary><!-- drag-lint:auto sum -->v0.27: YADF format integration</summary>
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DRagLint.Core.DirWalk.IsPascalSource, DragLint.Plugin.CliAsync.RunCliAsync, DragLint.Plugin.Editor.DLExe64, DragLint.Plugin.ModuleReload.BufferIsModified, DragLint.Plugin.ModuleReload.OpenFileStamps, DragLint.Plugin.ModuleReload.ReloadAfterRun, DragLint.Plugin.ThemeHook.IdeShowMessage, ExtractFileName, Format, Supports, Trim</para>
/// <seealso cref="DRagLint.Core.DirWalk.IsPascalSource"/>
/// <seealso cref="DragLint.Plugin.CliAsync.RunCliAsync"/>
/// <seealso cref="DragLint.Plugin.Editor.DLExe64"/>
/// <seealso cref="DragLint.Plugin.ModuleReload.BufferIsModified"/>
/// <seealso cref="DragLint.Plugin.ModuleReload.OpenFileStamps"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeFormatYadf(Sender: TObject);
{ v0.30: structure form }
{ v0.31: AST checks }
/// <summary><!-- drag-lint:auto sum -->v0.31: AST checks</summary>
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons (DragLint.Plugin.AboutForm.pas)</para>
/// <para>Calls: DragLint.Plugin.CliAsync.RunCliAsync, DragLint.Plugin.Editor.DLExe64, DragLint.Plugin.Editor.EnsureLspClient, DragLint.Plugin.Editor.ResolvePrimaryIndexDb, DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Notify, DragLint.Plugin.ThemeHook.IdeShowMessage, Format, StringReplace, Supports, Trim</para>
/// <seealso cref="DragLint.Plugin.CliAsync.RunCliAsync"/>
/// <seealso cref="DragLint.Plugin.Editor.DLExe64"/>
/// <seealso cref="DragLint.Plugin.Editor.EnsureLspClient"/>
/// <seealso cref="DragLint.Plugin.Editor.ResolvePrimaryIndexDb"/>
/// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Notify"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeRunAstChecks(Sender: TObject);
{ v0.33: find usages + symbol search }
/// <summary><!-- drag-lint:auto sum -->v0.33: find usages + symbol search</summary>
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas), DragLint.Plugin.Keyboard.TDragLintKeyboardBinding.FindUsagesKey (DragLint.Plugin.Keyboard.pas)</para>
/// <para>Calls: DragLint.Plugin.DbResolver.ResolveActiveIndexDbs, DragLint.Plugin.Editor.DLExe64, DragLint.Plugin.Editor.IdentifierAtCursor, DragLint.Plugin.Settings.LoadSettings, DragLint.Plugin.ThemeHook.IdeInputBox, DragLint.Plugin.UsagesForm.ShowFindUsages/3, GetKeyState, Trim</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DragLint.Plugin.DbResolver.ResolveActiveIndexDbs"/>
/// <seealso cref="DragLint.Plugin.Editor.DLExe64"/>
/// <seealso cref="DragLint.Plugin.Editor.IdentifierAtCursor"/>
/// <seealso cref="DragLint.Plugin.Settings.LoadSettings"/>
/// <seealso cref="DragLint.Plugin.ThemeHook.IdeInputBox"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeFindUsages  (Sender: TObject);
/// <summary><!-- drag-lint:auto sum -->v0.33: Symbol Search</summary>
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas), DragLint.Plugin.Keyboard.TDragLintKeyboardBinding.SymbolSearchKey (DragLint.Plugin.Keyboard.pas)</para>
/// <para>Calls: Copy, DragLint.Plugin.Editor.DLExe64, DragLint.Plugin.Editor.ResolvePrimaryIndexDb, DragLint.Plugin.SymbolSearchForm.ShowSymbolSearch, StrToIntDef, Supports</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 57 lines (full implementation)</para>
/// <seealso cref="DragLint.Plugin.Editor.DLExe64"/>
/// <seealso cref="DragLint.Plugin.Editor.ResolvePrimaryIndexDb"/>
/// <seealso cref="DragLint.Plugin.SymbolSearchForm.ShowSymbolSearch"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeSymbolSearch(Sender: TObject);
/// <summary>2.1 N49: opens the Find Command popup (menu items and engine verbs from console-commands.json beside the engine); Enter on a menu row clicks that item, on a verb row opens dl-console.exe.</summary>
/// <param name="Sender">Menu item or nil (hotkey).</param>
procedure InvokeFindCommand(Sender: TObject);
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons (DragLint.Plugin.AboutForm.pas)</para>
/// <para>Calls: DragLint.Plugin.Editor.PluginBuildTag, DragLint.Plugin.LspClient.GetPluginLogPath, DragLint.Plugin.ThemeHook.IdeShowMessage, FileExists, PChar, ShellExecute</para>
/// <seealso cref="DragLint.Plugin.Editor.PluginBuildTag"/>
/// <seealso cref="DragLint.Plugin.LspClient.GetPluginLogPath"/>
/// <seealso cref="DragLint.Plugin.ThemeHook.IdeShowMessage"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeOpenLog       (Sender: TObject);

var
  /// <summary>Extract Method entry point, set by DragLint.Plugin.Keyboard while
  /// its keystrokes are registered (that unit uses this one, so the menu cannot
  /// call it directly). Nil when Keyboard is not loaded.</summary>
  DLExtractMethodHandler: TProcedure = nil;

{ v0.40.3: lint the active editor BUFFER (unsaved changes included).
  Snapshots the in-memory text to %TEMP%\drag-lint-buffer-<n>.pas and
  runs drag-lint lint <tempfile> --json. Findings are merged into the
  diagnostic cache so inline markers update without saving the file. }
/// <summary><!-- drag-lint:auto sum -->v0.40.3: lint the active editor BUFFER (unsaved
/// changes included). Snapshots the in-memory text to
/// %TEMP%\drag-lint-buffer-&lt;n&gt;.pas and runs drag-lint lint &lt;tempfile&gt; --json.
/// Findings are merged into the diagnostic cache so inline markers update without saving
/// the file.</summary>
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons (DragLint.Plugin.AboutForm.pas)</para>
/// <para>Calls: CloseHandle, CreateProcessW, DRagLint.Core.ThreadJoin.QueueOwned, DragLint.Plugin.Editor.DLEngineFound, DragLint.Plugin.Editor.DLExe64, DragLint.Plugin.Editor.PluginBuildTag, DragLint.Plugin.Editor.ReadActiveBufferText, DragLint.Plugin.ThemeHook.IdeShowMessage, ExtractFileExt, ExtractFileName (+6 more)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.ThreadJoin.QueueOwned"/>
/// <seealso cref="DragLint.Plugin.Editor.DLEngineFound"/>
/// <seealso cref="DragLint.Plugin.Editor.DLExe64"/>
/// <seealso cref="DragLint.Plugin.Editor.PluginBuildTag"/>
/// <seealso cref="DragLint.Plugin.Editor.ReadActiveBufferText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeLintBuffer(Sender: TObject);

{ 2026-08-17: promoted from implementation-only to the interface because the
  About screen now hosts it as a button (menu restructure, session 27). }
/// <summary><!-- drag-lint:auto sum -->2026-08-17: promoted from implementation-only to
/// the interface because the About screen now hosts it as a button (menu restructure,
/// session 27).</summary>
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons (DragLint.Plugin.AboutForm.pas)</para>
/// <para>Calls: Copy, DragLint.Plugin.CliAsync.RunCliAsync, DragLint.Plugin.DiagnosticCache.Cache, DragLint.Plugin.DiagnosticCache.TDragLintDiagnosticCache.Update, DragLint.Plugin.Editor.DLExe64, DragLint.Plugin.Telemetry.DLT, DragLint.Plugin.ThemeHook.IdeShowMessage, ExtractFileName, FileExists, Format (+6 more)</para>
/// <para>Complexity: 21 (cyclomatic, outer body), 172 lines (full implementation)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DragLint.Plugin.CliAsync.RunCliAsync"/>
/// <seealso cref="DragLint.Plugin.DiagnosticCache.Cache"/>
/// <seealso cref="DragLint.Plugin.DiagnosticCache.TDragLintDiagnosticCache.Update"/>
/// <seealso cref="DragLint.Plugin.Editor.DLExe64"/>
/// <seealso cref="DragLint.Plugin.Telemetry.DLT"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeCopyDiagnostics(Sender: TObject);

/// <summary>Resolves the primary (project) index database for the active project.
/// Returns the full path if available, or empty string if no project/index found.</summary>
/// <returns><!-- drag-lint:auto -->string -- Observed: ''; WDb;
/// ManifestDbForFile(GetActiveEditorFilePath); ManifestDbForFile(GetActiveProjectFile);
/// DbList; GetActiveProjectDb.</returns>
/// <remarks>
/// Used by the About dialog to report which project index is active.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [dclDragLintWizard]DragLint.Plugin.Cmd.CheckInit.InvokeCheckInit (DragLint.Plugin.Cmd.CheckInit.pas), [dclDragLintWizard]DragLint.Plugin.Cmd.ExtractConst.InvokeExtractConst (DragLint.Plugin.Cmd.ExtractConst.pas), [dclDragLintWizard]DragLint.Plugin.Cmd.ExtractInterface.InvokeExtractInterface (DragLint.Plugin.Cmd.ExtractInterface.pas), [dclDragLintWizard]DragLint.Plugin.Cmd.FixMarker.InvokeFixMarker (DragLint.Plugin.Cmd.FixMarker.pas), [dclDragLintWizard]DragLint.Plugin.Editor.DLNeedDb (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.DLShowButterflyAsGraph (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeAllowFinding (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeAutoDocumentProject (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeButterfly (DragLint.Plugin.Editor.pas),
/// [dclDragLintWizard]DragLint.Plugin.Editor.InvokeCallTreeAsGraph (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeCircularUses (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeCircularUsesAsGraph (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeCircularUsesFix (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeClassSurface (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeCompilerHints (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeDepsReport (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeExportEnums (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeExportGraphAsGraph (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeExportGraphDot (DragLint.Plugin.Editor.pas),
/// [dclDragLintWizard]DragLint.Plugin.Editor.InvokeExportObsidian (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeFindDeadCode (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeFindUndocumented (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeFormatProjectYadf (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeFullCompileSweep (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeGenerateDocs (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeGenerateFormsCsv (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeGenerateTest (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeImpact (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeImplementorsAsGraph (DragLint.Plugin.Editor.pas),
/// [dclDragLintWizard]DragLint.Plugin.Editor.InvokeImportLog (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeReverseCallTree (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeReverseCallTreeMessages (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeRunAstChecks (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeSymbolSearch (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeSymbolSlice (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeTopSymbols (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeTypeAtCursor (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeUsesAudit (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeUsesFix (DragLint.Plugin.Editor.pas),
/// [dclDragLintWizard]DragLint.Plugin.Editor.InvokeUsesReportCsv (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.InvokeWiring (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.ReindexAfterRefactor (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.RenameAtCaret (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.ResolveGraphTarget (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.Editor.TriggerCompileOnSave (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.RefactorDialogIde.NewIdeRefactorSpec (DragLint.Plugin.RefactorDialogIde.pas), [dclDragLintWizard]DragLint.Plugin.Reports.CaretTargetThen (DragLint.Plugin.Reports.pas), [dclDragLintWizard]DragLint.Plugin.Reports.StartReport (DragLint.Plugin.Reports.pas)</para>
/// <para>Calls: DirectoryExists, DragLint.Plugin.DbResolver.GetActiveEditorFilePath, DragLint.Plugin.DbResolver.ManifestDbForFile/1, DragLint.Plugin.DbResolver.ManifestDbForProject/3, DragLint.Plugin.DbResolver.ResolveActiveIndexDbs, DragLint.Plugin.Editor.GetActiveProjectDb, DragLint.Plugin.Editor.GetActiveProjectFile, DragLint.Plugin.Settings.LoadSettings, ExtractFilePath, ForceDirectories</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DragLint.Plugin.DbResolver.GetActiveEditorFilePath"/>
/// <seealso cref="DragLint.Plugin.DbResolver.ManifestDbForFile"/>
/// <seealso cref="DragLint.Plugin.DbResolver.ManifestDbForProject"/>
/// <seealso cref="DragLint.Plugin.DbResolver.ResolveActiveIndexDbs"/>
/// <seealso cref="DragLint.Plugin.Editor.GetActiveProjectDb"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolvePrimaryIndexDb: string;

/// <summary>Queues an index run for the active project after a refactoring wrote its files.</summary>
/// <param name="pWhat">The command as the user knows it; names the job.</param>
/// <remarks>Main thread only. The engine's refactorings write the source, not the index: until this run has ended a command at
/// the caret asks an index with the old names. Files that did not change are skipped.</remarks>
procedure ReindexAfterRefactor(const pWhat: string);

/// <summary>Resolves the library index (RTL/VCL/third-party) database for the
/// active project's platform. Returns the full path if found, or empty string.</summary>
/// <returns><!-- drag-lint:auto -->string -- Observed:
/// GetPlatformAwareLibraryDbPath(LoadSettings); ''.</returns>
/// <remarks>
/// Used by the About dialog to report which library index is in use.
/// <!-- drag-lint:auto -->That was a SECOND resolver: DbResolver.GetPlatformAwareLibraryDbPath
/// already reads the manifest outDir and picks the ACTIVE PROJECT's platform, and the hover / Find
/// Usages / LSP paths were already using it. Two resolvers for one question is exactly the drift
/// DbResolver's own header was written to end back in v0.40.3, so this delegates rather than
/// repeating the probe. The BPL-relative candidates survive as GetLibraryDbPathEx's fallback, which
/// is where they belong.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Cmd.Unwith.InvokeUnwith (DragLint.Plugin.Cmd.Unwith.pas), DragLint.Plugin.Editor.DLCursorUndeclaredUnitThen (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.DLExistingLibraryDb (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.ExplorerDbFor (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeSuggestUses (DragLint.Plugin.Editor.pas) (+2 more)</para>
/// <para>Calls: DragLint.Plugin.DbResolver.GetPlatformAwareLibraryDbPath, DragLint.Plugin.Settings.LoadSettings</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DragLint.Plugin.DbResolver.GetPlatformAwareLibraryDbPath"/>
/// <seealso cref="DragLint.Plugin.Settings.LoadSettings"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DLLibraryDb: string;

/// <summary>The platform library index of the active project's platform, only when that file exists.</summary>
/// <returns>The path, or '' when no library resolves or its file is missing; a command then runs on the project index alone.</returns>
/// <remarks>The one answer every name-based IDE command passes beside the project index (DLRenameCmdLine, find-unit,
/// query ancestors, typeat). Never for a caller question: a library holds no caller of project code.
/// Main thread only (reads the settings).</remarks>
function DLExistingLibraryDb: string;

/// <summary>Saves all modified modules then shells out to drag-lint
/// forms-csv for the active project and opens the resulting CSV in the
/// IDE editor. Prompts the user for the output path via a save dialog.</summary>
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: ChangeFileExt, DragLint.Plugin.DbResolver.ResolveActiveIndexDbs, DragLint.Plugin.Editor.DLExe64, DragLint.Plugin.Editor.DLOpenInEditor, DragLint.Plugin.Editor.GetActiveProjectFile, DragLint.Plugin.Editor.ResolvePrimaryIndexDb, DragLint.Plugin.Editor.WarnIfStaleFormsCsv, DragLint.Plugin.JobQueue.JobQueue, DragLint.Plugin.JobQueue.TDragLintJob.Create, DragLint.Plugin.JobQueue.TDragLintJobQueue.Enqueue (+8 more)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DragLint.Plugin.DbResolver.ResolveActiveIndexDbs"/>
/// <seealso cref="DragLint.Plugin.Editor.DLExe64"/>
/// <seealso cref="DragLint.Plugin.Editor.DLOpenInEditor"/>
/// <seealso cref="DragLint.Plugin.Editor.GetActiveProjectFile"/>
/// <seealso cref="DragLint.Plugin.Editor.ResolvePrimaryIndexDb"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeGenerateFormsCsv(Sender: TObject);

implementation

uses
  DragLint.Plugin.AboutForm,
  DragLint.Plugin.SymbolSearchForm,
  DragLint.Plugin.UsagesForm,
  DragLint.Plugin.StructureForm,
  DragLint.Plugin.RefactorForm,
  DragLint.Plugin.SignatureForm,
  DragLint.Plugin.CompletionForm,
  DragLint.Plugin.Settings,
  DragLint.Plugin.ProjectNotifier,
  DragLint.Plugin.LintOutputParse, { SelectPaneRows/TPaneRow -- the testable half of the Messages-pane cap }
  DRagLint.Core.Encoding,
  DRagLint.Core.DirWalk, { IsPascalSource }
  DragLint.Plugin.EditorPopup,
  System.Generics.Collections
  , System.Generics.Defaults
  , DRagLint.Core.UsesInsert          { TUsesSection: the unit-missing-from-uses quick-fix }
  , DragLint.Plugin.CheckUnitAnswer   { which OTHER file stopped a check-unit compile }
  , DragLint.Plugin.MissingUses       { Ctrl+Alt+U for unit-missing-from-uses }
  , System.IOUtils
  , System.StrUtils
  , System.DateUtils
  , System.UITypes
  , Vcl.Forms
  , Vcl.Controls
  , Vcl.Clipbrd
  , Winapi.Windows
  , Winapi.ShellAPI
  , DragLint.Plugin.Keyboard
  , DragLint.Plugin.MessageLoop
  , DragLint.Plugin.CallerFilter   { v(hover-callers scope): pure caret-selection policy }
  , DragLint.Plugin.StatusBar      { SetDragLintNote -- the ONE drag-lint status strip }
  , DragLint.Plugin.LspNotices     { TDLLspNotices -- which server messages reach the Messages pane }
  , DragLint.Plugin.HoverNote      { DLCaretTokenInText / DLEmptyAnswerNote -- the hover note's text }
  , DragLint.Plugin.HoverSignature { v(property type): pure header-signature composer }
  , DRagLint.Core.GhostText        { v1.7 B3: the completion endpoint KAI calls }
  , DRagLint.Core.EngineHold       { the sentinel that lets a build reclaim the engine }
  , DRagLint.Core.StallJudge       { MSG312: STARVED_NOTE }
  , DragLint.Plugin.DiagnosticCache
  , DragLint.Plugin.EditViewNotifier
  , DragLint.Plugin.CodeLensCache  { SetCallerCountsHook -- the LSP fast path }
  , DragLint.Plugin.HoverTracker
  , DragLint.Plugin.DockForm
  , DragLint.Plugin.OptionsCall    { OpenOptionsPage -- drag-lint Options... }
  , DragLint.Plugin.Help           { DLOpenHelp -- every Help item opens a registry id }
  , DragLint.Plugin.GraphWindow
  , DragLint.Plugin.CallViewWindow
  , DragLint.Plugin.ChartFrame     { UnregisterDragLintChart -- teardown beside the Graph window }
  , DragLint.Plugin.ChartHost      { TChartTabMode of ShowChartBundle (1.69 SHOW-GRAPH) }
  , DRagLint.Core.ThreadJoin       { v1.62 SHUTDOWN-AV: abandon trace + teardown summary } // dl:unit DRagLint.Core.ThreadJoin accepted -- GThreadJoinTrace is the unit's one host hook, set here beside GGhostTextTrace
  , DragLint.Plugin.SaveNotifier
  , DragLint.Plugin.IndexWait
  , DragLint.Plugin.LiveDiagnostics
  , DragLint.Plugin.GhostDfm       { GHOST-1: the overlay manifest (pure) }
  , DragLint.Plugin.GhostDfmOta    { GHOST-1: an open form editor as IGhostFormSource }
  , { PLAN-lint-tree P3/P5: the interface-change fan-out. FanOut does NOT use
      Editor, so this arrow only goes one way. }
    DragLint.Plugin.FanOut
  , DragLint.Plugin.AutoComplete
  , DragLint.Plugin.Telemetry
  , { TEMP debug telemetry }
    DragLint.Plugin.DbResolver
  , DRagLint.Index.Manifest   { TProjectDbMatch: pdmUnique / pdmAmbiguous / pdmNone }
  , DragLint.Plugin.ProcRun
  , DragLint.Plugin.ApplyReload
  , DragLint.Plugin.ModuleReload
  , DragLint.Plugin.RefactorDialogModel
  , DragLint.Plugin.RefactorDialog
  , DragLint.Plugin.FieldToPropertyModel
  , DragLint.Plugin.CliAsync
  , DragLint.Plugin.SymbolRow
  , DragLint.Plugin.DiagList { NotReindexedNotice, REINDEX_LIMIT_ARG } // dl:unit DragLint.Plugin.DiagList accepted -- the notice and the limit belong to the list
  , DragLint.Plugin.JobQueue
  , DragLint.Plugin.ExeResolver
  , DragLint.Plugin.CommandSearch
  , DragLint.Plugin.CommandSearchForm
  , DragLint.Plugin.ReportProgress
  , DragLint.Plugin.Theme
  , DragLint.Plugin.Reports
  , DragLint.Plugin.ReportText  // dl:unit DragLint.Plugin.ReportText accepted -- the command builders of Find Unit, Ancestors and Type at Cursor live there beside their parsers, with no ToolsAPI, so a console test pins them
  , DragLint.Plugin.Cmd152
  , DragLint.Plugin.CodeMapsIde
  , DragLint.Plugin.ExplorerPage
  , DragLint.Plugin.GraphPages
  , DragLint.Plugin.FontReportIde
  , DragLint.Plugin.FormCheckIde
  , DragLint.Plugin.IndexJob
  , DragLint.Plugin.EditorLocalMenu
  , DragLint.Plugin.ConvertLaunch
  , DragLint.Plugin.Bookmarks // dl:unit DragLint.Plugin.Bookmarks accepted -- GBookmarkNavigate / GBookmarkPick are the hooks this unit assigns at wizard init, the GButterflyNav pattern
  , DragLint.Plugin.CycleFix // dl:unit DragLint.Plugin.CycleFix accepted -- CYCLE_FIX_TIMEOUT_MS is the one plugin cycle-fix time limit; a second copy here is what let it drift (see StructureForm)
  , DragLint.Plugin.ThemeHook
  , DragLint.Plugin.Dialogs
  , DragLint.Plugin.DiagnoseText // LibraryRebuildArgs
  , DragLint.Plugin.LibraryRebuild
  ;

{ ---- PluginBuildTag ---- }

function PluginBuildTag: string;
var
  ModName: string   ;
  Age    : TDateTime;
begin
  ModName:= GetModuleName(HInstance);
  if (ModName <> '') and FileAge(ModName, Age) then Result:= 'drag-lint plugin ' + PLUGIN_VERSION + ' (BPL built ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Age) + ')'
  else Result:= 'drag-lint plugin ' + PLUGIN_VERSION + ' (BPL build time unknown)';
end;

{ ---- TMenuActionWrapper ---- }
{ OnClick is TNotifyEvent (method pointer); plain procedures cannot be
  assigned to it directly.  This tiny helper bridges the gap. }

type
  TMenuProc = procedure(Sender: TObject);
  { a click that needs a value bound at menu-build time (1.51.2 RPT: Reports) }
  TMenuIndexProc = procedure(Sender: TObject; pIndex: Integer);

  TMenuActionWrapper = class
    private
      FProc     : TMenuProc;
      FIndexProc: TMenuIndexProc;
      FIndex    : Integer;
    public
      constructor Create(AProc: TMenuProc);
      constructor CreateIndexed(AProc: TMenuIndexProc; AIndex: Integer);
      procedure HandleClick(Sender: TObject);
  end;

constructor TMenuActionWrapper.Create(AProc: TMenuProc);
begin
  inherited Create;
  FProc:= AProc;
end;

constructor TMenuActionWrapper.CreateIndexed(AProc: TMenuIndexProc; AIndex: Integer);
begin
  inherited Create;
  FIndexProc:= AProc;
  FIndex    := AIndex;
end;

procedure TMenuActionWrapper.HandleClick(Sender: TObject);
begin
  if Assigned(FProc) then FProc(Sender)
  else if Assigned(FIndexProc) then FIndexProc(Sender, FIndex);
end;

{ ---- notification handler ---- }

type
  TDiagEntry = record
    FileName: string ;
    Msg     : string ;
    Rule    : string ;
    Line    : Integer;
    Col     : Integer;
  end;

var
  { What the language server's messages already said in this IDE session (main thread only). Not reset with the client:
    a restarted server repeats itself. }
  GServerNotices: TDLLspNotices;

{ 2.4 IDESETTINGS24, 2.5 SHOWMSG25: a window/showMessage or window/logMessage of the server goes to the plugin log and,
  when the user can act on it, to the IDE Messages pane, where the LSP diagnostics go too (DragLint.Plugin.LspNotices
  decides). No modal box: it arrives from a background save, and stacked modal boxes over a closing IDE crashed it
  once. Runs on the LSP reader thread; the decision and the pane line on the main thread. }
procedure ShowServerText(const AMethod: string; AShowType: Integer; const AText: string);
begin
  var ShowText: string:= AText;
  QueueOwned(
    procedure
    var
      MS: IOTAMessageServices;
    begin
      var Client: TDragLintLspClient:= CurrentLspClient; { never starts one }
      var ServedProject: string:= if Assigned(Client) then Client.ProjectFile else '';
      var Route: TDLLspMessageRoute:= GServerNotices.Route(ServedProject, AMethod, AShowType, ShowText);
      if Route = lmrNone then Exit;
      DebugLog('LSP ' + AMethod.Replace('window/', '') + ': ' + ShowText);
      if (Route <> lmrPane) or not Supports(BorlandIDEServices, IOTAMessageServices, MS) then Exit;
      MS.AddTitleMessage(LspPaneText(ShowText));
      DebugLog('Messages pane: ' + LspPaneText(ShowText));
    end);
end;

procedure ShowServerMessage(const AMethod: string; AParams: TJSONValue);
begin
  if AParams is not TJSONObject then Exit;
  var ShowText: string := '';
  var ShowType: Integer:= 0;
  (AParams as TJSONObject).TryGetValue<string>('message', ShowText);
  (AParams as TJSONObject).TryGetValue<Integer>('type', ShowType);
  ShowServerText(AMethod, ShowType, ShowText);
end;

procedure HandleNotification(const AMethod: string; AParams: TJSONValue);
var
  Diags   : TJSONArray        ;
  UriStr  : string            ;
  FileName: string            ;
  i       : Integer           ;
  DiagObj : TJSONObject       ;
  RangeObj: TJSONObject       ;
  StartObj: TJSONObject       ;
  Entries : TArray<TDiagEntry>;
  E       : TDiagEntry        ;
begin
  if (AMethod = LSP_METHOD_SHOW_MESSAGE) or (AMethod = LSP_METHOD_LOG_MESSAGE) then ShowServerMessage(AMethod, AParams);
  if AMethod <> 'textDocument/publishDiagnostics' then Exit;
  if (AParams is not TJSONObject) then Exit;

  if not (AParams as TJSONObject).TryGetValue<string>('uri', UriStr) then Exit;
  if not (AParams as TJSONObject).TryGetValue<TJSONArray>('diagnostics', Diags) then Exit;

  { Convert file URI to local Windows path }
  FileName:= UriStr;
  if (Length(FileName) > 8) and (SameText(Copy(FileName, 1, 8), 'file:///')) then FileName:= StringReplace(Copy(FileName, 9, MaxInt), '/', '\', [rfReplaceAll]);

  { v0.29: update the visual diagnostic cache (runs on the LSP reader thread;
    Cache.Update is thread-safe). }
  { Telemetry BEFORE the cache write, so the log shows the arrival even if the
    write itself throws. Cache.Update logs the before/after and the severity
    histogram; this line records that the notification arrived and when. }
  DLT('lsp', Format('publishDiagnostics %s -> %d diag(s) (own overlay; live runner owns the gutter once it has run)',
    [ExtractFileName(FileName), Diags.Count]));
  { dlpLsp: its OWN overlay. This used to write the same slot as the live
    runner, so whichever published last won and the marks flapped between 45 and
    11. The LSP's set is a strict subset -- .scm rules plus three built-ins --
    so it now serves only files the live runner has not reached yet. }
  Cache.Update(FileName, AParams, dlpLsp);
  DebugLog(Format('LSP publishDiagnostics: %s -> %d diag(s) (lsp overlay)', [ExtractFileName(FileName), Diags.Count]));

  { Collect diagnostic entries before queuing (Diags is owned by AMsg which
    will be freed after this call returns) }
  SetLength(Entries, Diags.Count);
  for i:= 0 to Diags.Count - 1 do
  begin
    E.FileName:= FileName;
    E.Msg     := '';
    E.Rule    := 'drag-lint';
    E.Line    := 1;
    E.Col     := 1;

    if (Diags[i] is not TJSONObject) then
    begin
      Entries[i]:= E;
      Continue;
    end;
    DiagObj:= Diags[i] as TJSONObject;

    DiagObj.TryGetValue<string>('message', E.Msg );
    if not DiagObj.TryGetValue<string>('code', E.Rule) then
      E.Rule:= 'drag-lint'; { TryGetValue empties a string it does not find }

    if DiagObj .TryGetValue<TJSONObject>('range', RangeObj) then
    if RangeObj.TryGetValue<TJSONObject>('start', StartObj) then
      begin
        { LSP 0-based -> IOTAMessageServices 1-based }
        StartObj.TryGetValue<Integer>('line'     , E.Line);
        StartObj.TryGetValue<Integer>('character', E.Col );
        Inc(E.Line);
        Inc(E.Col );
      end;

    Entries[i]:= E;
  end; // for

  { Post everything to the main thread for the IDE message pane }
  QueueOwned(
    procedure var MS: IOTAMessageServices; begin { v0.47: force the gutter to repaint so its glyphs match the cache we just
        updated (an LSP publish that clears/changes findings must not leave stale
        dots behind). } ForceGutterRepaint; if not Supports(BorlandIDEServices, IOTAMessageServices,
        MS) then Exit; if Length(Entries) = 0 then begin MS.AddTitleMessage( Format('drag-lint: no diagnostics for %s',
            [FileName])); Exit; end; MS.AddTitleMessage( Format('drag-lint: %d diagnostic(s) for %s', [Length(Entries),
            FileName])); for var Item in Entries do MS.AddToolMessage( Item.FileName, Item.Msg, Item.Rule, Item.Line, Item.Col); end
  );
end; // procedure

{ ---- teardown trace ---- }

var
  { Tick of the first teardown line, so every later one carries its offset. }
  GTeardownT0: UInt64 = 0;

{ One teardown step: to the telemetry log (as before) AND the plugin log, with
  the ms since teardown began. 2026-10-29: after an engine death RAD Studio took
  minutes to exit and the plugin log held NOTHING about it -- the steps went to
  the telemetry log only, so the log the owner reads first was silent. Logged
  BEFORE the step runs, so the last line names the step that did not return. }
procedure TDStep(const AMsg: string);
begin
  if GTeardownT0 = 0 then GTeardownT0:= GetTickCount64;
  DLT('teardown', AMsg);
  DebugLog(Format('teardown +%d ms: %s', [GetTickCount64 - GTeardownT0, AMsg]));
end;

{ v1.62 SHUTDOWN-AV: logs this BPL's load address and size once at start-up.
  The owner's shutdown AV read 57C80734 "in rtl370.bpl"; with this line a
  read address inside [base, base + size) names the plugin image as the one
  that was unmapped. }
procedure LogPluginModuleRange;
var
  Info: TMemoryBasicInformation;
  Base: Pointer;
  Size: NativeUInt;
begin
  try
    Base:= nil;
    Size:= 0;
    if VirtualQuery(@LogPluginModuleRange, Info, SizeOf(Info)) = SizeOf(Info) then
    begin
      Base:= Info.AllocationBase;
      { an image is one allocation: walk its regions to the first foreign one }
      while (VirtualQuery(PByte(Base) + Size, Info, SizeOf(Info)) = SizeOf(Info)) and
            (Info.AllocationBase = Base) do
        Inc(Size, Info.RegionSize);
    end;
    DLT('teardown', Format('plugin image base=%p size=%d (%s)', [Base, Size, GetModuleName(HInstance)]));
  except
    { a diagnostic must never stop the plugin loading }
  end;
end;

{ ---- shared LSP client ---- }

var
  GLspClient: TDragLintLspClient              = nil             ;
  { v1.7 B3: the ghost-text completion endpoint KAI calls. nil whenever the
    setting is off, which is the default -- see StartGhostTextServer. }
  GGhostText: TGhostTextServer                = nil             ;
  GMenuItems: TObjectList<TMenuItem>          = nil         ;
  GWrappers : TObjectList<TMenuActionWrapper> = nil;
  { v0.42: the View > Tool Windows entry lives under the IDE's menu (its Owner
    is the IDE's Tool Windows item, not our GMenuItems), so our normal teardown
    can't free it. Track it explicitly and free it in UnregisterDragLintMenu. }
  GDockToolWinItem: TMenuItem = nil;
  { v0.43: the dedicated Graph dockable window's View > Tool Windows entry --
    same IDE-owned-menu caveat, tracked + freed the same way. }
  GGraphToolWinItem: TMenuItem = nil;
  GCallViewToolWinItem: TMenuItem = nil;
  { Session 27: the plugin's root menu item, retained so its caption can carry a
    live health indicator. TMenuItem.Caption is writable at runtime, costs
    nothing, and is visible without opening anything -- which a modal that fires
    once and is dismissed is not. }
  GRootMenuItem: TMenuItem = nil;
  { When the LSP is down, the earliest wall-clock time at which a reconnect may
    be attempted. Retry is LAZY -- driven by the next call that wants the client,
    not by a timer. A timer here would be a second uninvited source of process
    spawns, and this plugin has already shipped one of those (the refresh-findings
    storm fixed in db7bbe1). }
  GLspRetryAfter: TDateTime = 0;

const
  { Long enough that a genuinely broken engine is not respawned in a loop, short
    enough that a transient failure heals without restarting the IDE. }
  LSP_RETRY_SECONDS = 30;
  { Ceiling for the async full-compile sweep child; a stuck child is terminated, not waited on. }
  SWEEP_MAX_WAIT_MS = 30 * 60 * 1000;

{ Reflects LSP health in the root menu caption: 'drag-lint' when healthy,
  'drag-lint (!)' when the server is down. Replaces the modal that used to be
  the only signal -- and which asserted "handshake failed" for a handshake that
  had actually succeeded. Safe to call at any time; no-op before the menu is
  registered. }
procedure UpdateLspStatusIndicator;
var
  Healthy: Boolean;
begin
  if GRootMenuItem = nil then Exit;
  Healthy:= (GLspClient = nil) or
            ((GLspClient.State in [dlsStarting, dlsConnected]) and GLspClient.IsAlive);
  try
    if Healthy then GRootMenuItem.Caption:= 'drag-lint'
    else GRootMenuItem.Caption:= 'drag-lint (!)';
  except
    { A caption update must never propagate; it is cosmetic. }
  end;
end;

function CurrentLspClient: TDragLintLspClient;
begin
  Result:= GLspClient;
end;

function EnsureLspClient: TDragLintLspClient;
var
  ExePath : string ;
  BplDir  : string ;
  LogPath : string ;
  HoldLeft: Integer;
begin
  { ENGINE HOLD -- let an external build have the binary back.
    ------------------------------------------------------------------------
    A running process holds an EXECUTE LOCK on its own image, and the client
    below spawns drag-lint.exe as a long-lived child. So an IDE that is merely
    OPEN blocks `build\build_draglint_win64.bat` from staging the engine it
    just compiled -- the compile succeeds and the deploy fails one line later,
    naming the file and not the holder.

    The build writes a sentinel (see DRagLint.Core.EngineHold, or run
    `drag-lint ide-release`) and then kills the child itself. THIS CHECK IS THE
    HALF THAT MAKES THE KILL STICK: without it the very next hover respawns the
    server within about a second and the build loses the race again. Measured
    that way against VS Code on 2026-08-27 -- it took a kill-loop running for
    the whole build to stage cleanly.

    NO TIMER, DELIBERATELY. The comment on GLspRetryAfter records why: a timer
    here would be a second uninvited source of process spawns, and this plugin
    has already shipped one of those. So the hold is observed LAZILY, exactly
    like the retry backoff -- on the next call that wants the client. That is
    also why stopping the running child is the BUILD'S job and not ours: with
    no timer we cannot promise to notice promptly, and a promise we cannot keep
    is worse than a clear division of labour.

    It expires on its own, so a build that crashes cannot leave the IDE mute. }
  if EngineIsHeld(HoldLeft) then
  begin
    if GLspClient <> nil then
    begin
      DebugLog('EnsureLspClient: engine hold active -- stopping the server for a rebuild');
      try GLspClient.Stop; except { a server being torn down must not raise } end;
      FreeAndNil(GLspClient);
      UpdateLspStatusIndicator;
    end;
    { The note is what stops a mute IDE being a mystery. Set here rather than on
      a timer means it appears exactly when the user next asks for something --
      which is precisely when they would otherwise wonder why nothing happened. }
    SetDragLintNote(EngineHoldNote(HoldLeft));
    Exit(nil);
  end;

  { Session 27: a failed start no longer leaves the client nil forever, and no
    longer raises a modal. It backs off for LSP_RETRY_SECONDS and retries on the
    next call that needs the server, so a transient failure heals on its own. }
  if (GLspClient = nil) and (GLspRetryAfter > 0) and (Now < GLspRetryAfter) then
    Exit(nil);

  { RECONNECT. Until 2026-08-24 the only question asked here was "is the
    client nil", so a client whose server had died was reused for the rest of
    the IDE session. The owner's plugin log for 2026-08-21 shows the result:
    every hover, completion and didChange for eighteen minutes written into a
    pipe nobody was reading, each failing with GetLastError=232, and no
    surface saying so. IsAlive now reports a dead PIPE as well as a dead
    process, which is what makes this check able to see it.

    Disposing and returning nil -- rather than restarting inline -- is
    deliberate. Session 27 already had to kill a spawn storm here; if the
    server dies on startup every time, restarting inline would spawn one per
    hover. Going through the SAME backoff the create path uses caps it at one
    attempt per LSP_RETRY_SECONDS. The hover that discovers the death is lost;
    the next one after the window gets a fresh server. }
  { WATCHDOG (2026-10-29). An engine that has kept requests unanswered and said
    NOTHING for StuckAfterMs (60 s) -- or stopped reading its stdin -- is
    restarted here, with no back-off: the 60 s of silence already is one, and
    an engine stuck in a 13-minute request will not come back on its own in
    any time a user waits for. The next call gets a fresh server. }
  if (GLspClient <> nil) and (GLspClient.State in [dlsStarting, dlsConnected]) and GLspClient.IsStuck then
  begin
    var Why: string:= if GLspClient.StallText = '' then '' else ' (' + GLspClient.StallText + ')';
    DebugLog(Format('EnsureLspClient: engine silent > %d ms with %d request(s) outstanding -- restarting it%s',
      [GLspClient.StuckAfterMs, GLspClient.OutstandingCount, Why]));
    try GLspClient.Stop; except { a stuck server must not raise on teardown } end;
    FreeAndNil(GLspClient);
    GLspRetryAfter:= 0;
    SetDragLintNote('drag-lint: engine was stuck -- restarted' + Why);
    UpdateLspStatusIndicator;
  end
  else if (GLspClient <> nil) and GLspClient.IsStarved then SetDragLintNote('drag-lint: ' + STARVED_NOTE);

  { ANOTHER PROJECT (1.70 row d). The --db list is fixed when the server starts; a server
    started for the project open before kept answering from that project's index. A project
    switch is rare, so a restart here costs one start, with no back-off. }
  if (GLspClient <> nil) and not GLspClient.ServesProject(GetActiveProjectFilePath) then
  begin
    DebugLog(Format('EnsureLspClient: active project is now "%s", the server was started for "%s" -- restarting it',
      [GetActiveProjectFilePath, GLspClient.ProjectFile]));
    try GLspClient.Stop; except { a server being replaced must not raise on teardown } end;
    FreeAndNil(GLspClient);
    GLspRetryAfter:= 0;
    UpdateLspStatusIndicator;
  end;

  if (GLspClient <> nil) and not GLspClient.IsAlive then
  begin
    DebugLog('EnsureLspClient: existing client is NOT alive -- disposing; retry in '
      + IntToStr(LSP_RETRY_SECONDS) + 's');
    { MSG312: a damaged installation is said where the user looks; the log alone left him with a plugin that answers nothing }
    if GLspClient.EngineFaultText <> '' then SetDragLintNote('drag-lint cannot work: ' + GLspClient.EngineFaultText);
    try GLspClient.Stop; except { a dead server must not raise on teardown } end;
    FreeAndNil(GLspClient);
    GLspRetryAfter:= Now + LSP_RETRY_SECONDS / SecsPerDay;
    UpdateLspStatusIndicator;
    Exit(nil);
  end;

  if GLspClient = nil then
  begin
    { A NEW server knows nothing about what the OLD one was asked. The
      first-seen set is a record of that conversation, so it has to be forgotten
      here or every file already open keeps an empty gutter for the rest of the
      session -- which is exactly what a live report showed after an engine
      rebuild replaced the server underneath open editors. }
    DragLint.Plugin.EditViewNotifier.DragLintForgetDiagnosticsAsked;
    GLspClient:= TDragLintLspClient.Create;
    GLspClient.OnNotification:= HandleNotification;

    BplDir:= ExtractFilePath(GetModuleName(HInstance));
    DebugLog('EnsureLspClient: BPL dir = ' + BplDir);
    DebugLog('EnsureLspClient: BPL fullpath = ' + GetModuleName(HInstance));

    { Prefer the Win64 exe in the sibling dll-win64\ folder -- a 32-bit BPL can
      spawn a 64-bit child via CreateProcess, and the Win64 build carries its own
      correct x64 tree-sitter DLLs. Fall back to an exe next to the BPL (for
      non-standard layouts); with neither, no server is spawned (ENGINE_NOT_FOUND_MSG). }
    var Win64Dir: string := ExtractFilePath(ExcludeTrailingPathDelimiter(BplDir)) + 'dll-win64\';
    { CLIFIX C4: the shared resolver FIRST -- the Settings ExePath override (set + exists), then
      ..\dll-win64\drag-lint.exe, the same answer every other spawn site gets. This site used to
      carry its own copy of the lookup and so ignored the override. The chain below stays only for
      the case the resolver answers ''. }
    ExePath:= EngineExeOrEmpty;
    if ExePath <> '' then
      DebugLog('EnsureLspClient: using resolver exe = ' + ExePath)
    else if FileExists(Win64Dir + 'drag-lint.exe') then
    begin
      ExePath:= Win64Dir + 'drag-lint.exe';
      DebugLog('EnsureLspClient: using Win64 exe = ' + ExePath);
    end
    else if FileExists(BplDir + 'drag-lint.exe') then
    begin
      ExePath:= BplDir + 'drag-lint.exe';
      DebugLog('EnsureLspClient: Win64 sibling not found, using local exe = ' + ExePath);
    end
    else
    begin
      { 148 XP3: fail closed like every other spawn site. The resolver already searched PATH and
        found nothing, so a bare 'drag-lint.exe' could only fail or start a stray build. }
      DebugLog('EnsureLspClient: no engine resolved -- not spawning the server');
      FreeAndNil(GLspClient);
      GLspRetryAfter:= Now + LSP_RETRY_SECONDS / SecsPerDay;
      ReportEngineMissing;
      UpdateLspStatusIndicator;
      Exit(nil);
    end;

    LogPath:= GetPluginLogPath;

    { v0.40.3: resolve all index DBs for the currently-active editor file
      and pass them as --db flags. Plugin Settings + auto-discovery + the
      exe-relative library DB are all merged inside ResolveActiveIndexDbs. }
    var DbList: TArray<string>;
    try
      DbList:= ResolveActiveIndexDbs(LoadSettings);
    except
      SetLength(DbList, 0);
    end;
    { the project this list belongs to: a later switch restarts the server (above) }
    GLspClient.ProjectFile:= GetActiveProjectFilePath;

    { Session 27: both failure paths below used to raise a MessageBox. They no
      longer do.

      The dismissed modal was the WORST available channel for this. It
      interrupted whatever the user was doing, it appeared exactly once so the
      information was gone the moment it was clicked away, and -- most damaging
      -- it stated a conclusion it had not established. "LSP initialize
      handshake failed" was printed for a handshake that succeeded 56 s after
      the client stopped waiting, and that sentence sent a day of debugging at
      the server when the real cause was this plugin's own spawn storm
      saturating the machine.

      What replaces it: the failure is logged, the root menu caption becomes
      "drag-lint (!)" and stays that way while the condition holds, a retry is
      scheduled, and the About window explains the detail on demand -- where
      LastError is shown verbatim instead of being paraphrased into a claim. }
    if not GLspClient.Start(ExePath, DbList) then
    begin
      DebugLog(Format('EnsureLspClient: START FAILED. exe=%s dbs=%d log=%s',
                      [ExePath, Length(DbList), LogPath]));
      FreeAndNil(GLspClient);
      GLspRetryAfter:= IncSecond(Now, LSP_RETRY_SECONDS);
      UpdateLspStatusIndicator;
      Exit(nil);
    end;

    { 2026-10-29: the handshake no longer holds the IDE. Initialize used to
      wait up to 45 s ON THE MAIN THREAD (a large DB migrates on first open);
      now the answer arrives as a callback. Until it does, this function
      returns nil -- callers skip the feature for that moment and the status
      strip says why -- so nothing is ever queued ahead of the handshake. }
    var Starting: TDragLintLspClient:= GLspClient;
    SetDragLintNote('drag-lint: engine starting...');
    Starting.InitializeAsync(
      procedure(AOk: Boolean)
      begin
        if GLspClient <> Starting then Exit;  { replaced meanwhile: not ours }
        if AOk then
        begin
          GLspRetryAfter:= 0;
          SetDragLintNote('');
        end
        else
        begin
          DebugLog(Format('EnsureLspClient: INITIALIZE did not answer in time. exe=%s log=%s',
                          [ExePath, LogPath]));
          GLspClient.Stop;
          FreeAndNil(GLspClient);
          GLspRetryAfter:= IncSecond(Now, LSP_RETRY_SECONDS);
          SetDragLintNote('drag-lint: engine did not start -- retrying later');
        end;
        UpdateLspStatusIndicator;
      end);
    UpdateLspStatusIndicator;
  end; // if
  { Only a client that has finished its handshake is handed out. }
  if GLspClient.State <> dlsConnected then Exit(nil);
  Result:= GLspClient;
end; // function

{ ---- OTAPI helpers ---- }

function GetActiveEditorInfo(out AUri: string; out ALine, ACol: Integer): Boolean;
var
  ESS     : IOTAEditorServices;
  EditView: IOTAEditView      ;
  FileName: string            ;
begin
  Result:= False;
  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then Exit;
  EditView:= ESS.TopView;
  if EditView = nil then Exit;

  FileName:= EditView.Buffer.FileName;
  if FileName = '' then Exit;

  { Convert Windows path to LSP file URI }
  AUri:= 'file:///' + StringReplace(FileName, '\', '/', [rfReplaceAll]);

  { IOTAEditView.Position is 1-based; LSP is 0-based }
  ALine:= EditView.Position.Row    - 1;
  ACol := EditView.Position.Column - 1;
  if ALine < 0 then ALine:= 0;
  if ACol  < 0 then ACol := 0;

  Result:= True;
end; // function

function MakeTextDocumentPositionParams(const AUri: string; ALine, ACol: Integer): TJSONObject;
var
  TextDoc: TJSONObject;
  Pos    : TJSONObject;
begin
  Result := TJSONObject.Create;
  TextDoc:= TJSONObject.Create;
  TextDoc.AddPair('uri'         , AUri   );
  Result .AddPair('textDocument', TextDoc);
  Pos:= TJSONObject.Create;
  Pos.AddPair('line'     , TJSONNumber.Create(ALine));
  Pos.AddPair('character', TJSONNumber.Create(ACol ));
  Result.AddPair('position', Pos);
end;

{ Forward: SyncLiveBufferToLsp below needs the buffer reader, whose own forward
  sits further down with the other late helpers. Declared here rather than moving
  that block so the existing ordering comment down there stays true. }
function ReadSourceEditorText(const ASrc: IOTASourceEditor): string; forward;

{ The platform the server was told last, and the server it was told to. }
var
  GToldPlatform: string            = '' ;
  GToldClient  : TDragLintLspClient = nil;

function GetActiveProjectPlatform: string; forward;

{ W4-1 (2026-12-26): a file outside every project has no platform of its own, and the server took Win64: with a Win32 project
  open the hover said `none -- Win64 [default]` and library answers were refused. It gets the platform of the active project;
  a file of a project gets none, so that its own project decides. Sent only when it changes. }
procedure TellPlatformToLsp(const pFile: string);
begin
  var Client: TDragLintLspClient:= EnsureLspClient;
  if Client = nil then Exit;
  var IsLoose: Boolean:= (FindOwningProject(pFile) = '') and (GetActiveProjectFilePath <> '');
  var Wanted: string:= if IsLoose then GetActiveProjectPlatform else '';
  if Client <> GToldClient then GToldPlatform:= '';
  GToldClient:= Client;
  if SameText(Wanted, GToldPlatform) then Exit;
  DLT('lsp', Format('platform for %s: "%s"', [ExtractFileName(pFile), Wanted]));
  GToldPlatform:= Wanted;
  var Params: TJSONObject:= TJSONObject.Create;
  try
    Params.AddPair('command', 'draglint.setContext');
    Params.AddPair('arguments', TJSONArray.Create(TJSONObject.Create(TJSONPair.Create('platform', Wanted))));
    Client.Notify('workspace/executeCommand', Params);
  finally
    Params.Free;
  end;
end;

function SyncLiveBufferToLsp(const AUri: string): Boolean;
{ Push the IDE's in-memory buffer to the LSP as textDocument/didChange, so a
  position request describes what the USER SEES rather than what was last saved.

  WHY (2026-08-18). Every position request the plugin makes -- hover,
  completion, signature help -- names a (line, character) in the EDITOR's
  coordinate space, but the server resolved it by reading the file from DISK.
  The two agree only until the first keystroke. Reported case: the user typed
  `AExceptionInfo.Assign`, hovered `Assign`, and got nothing at all, because on
  disk that line still ended one character after the dot. The server answered
  `null` truthfully and instantly; the popup then had only the line's lint
  finding left to show, which read as "drag-lint cannot explain Assign".

  The corresponding server-side change is TLiveDocuments. THIS half is the one
  that matters in the IDE: the server can only see a buffer that someone sends
  it, so without this call the overlay stays permanently empty and the whole
  fix is inert. That asymmetry is worth stating because it is invisible in
  testing -- the LSP guards drive the protocol directly and pass either way.

  Sends only when the buffer genuinely DIFFERS FROM DISK. A clean buffer equals
  disk, so a notification would be pure cost on a path that already runs from a
  200 ms dwell timer; and leaving the overlay unset keeps disk authoritative,
  which is the correct answer in that case.

  The dirty test is a BYTE DIFF, not an IOTAModule Modified flag -- that flag is
  not exposed on this OTA interface version. Same technique and same reason as
  UnsavedProjectUnits and CollectUnsavedOverlays further down this unit.

  Returns True when a buffer was sent. Never raises: called from a VCL timer
  inside the IDE, where an escaping exception surfaces as an IDE crash. }
var
  MS      : IOTAModuleServices;
  Modu    : IOTAModule        ;
  Src     : IOTASourceEditor  ;
  FE      : Integer           ;
  Client  : TDragLintLspClient;
  Params  : TJSONObject       ;
  TextDoc : TJSONObject       ;
  Changes : TJSONArray        ;
  ChangeOb: TJSONObject       ;
  FilePath: string            ;
  BufText : string            ;
  DiskBytes: TBytes           ;
begin
  Result:= False;
  try
    if AUri = '' then Exit;
    { The plugin builds URIs as 'file:///' + path with forward slashes; undo
      exactly that, rather than pulling in a general URI decoder for a string
      we produced ourselves eight lines up. }
    FilePath:= AUri;
    if Copy(FilePath, 1, 8) = 'file:///' then Delete(FilePath, 1, 8);
    FilePath:= StringReplace(FilePath, '/', '\', [rfReplaceAll]);
    if FilePath = '' then Exit;
    TellPlatformToLsp(FilePath);

    if not Supports(BorlandIDEServices, IOTAModuleServices, MS) then Exit;
    Modu:= MS.FindModule(FilePath);
    if Modu = nil then Exit;

    Src:= nil;
    for FE:= 0 to Modu.GetModuleFileCount - 1 do
      if Supports(Modu.GetModuleFileEditor(FE), IOTASourceEditor, Src) then Break;
    if Src = nil then Exit;

    BufText:= ReadSourceEditorText(Src);
    if BufText = '' then Exit;          { unreadable buffer -- treat as clean }

    { Nothing typed since the last save -> disk is already correct, so say
      nothing and let the server keep reading the file. }
    try DiskBytes:= TSourceFile.ReadAllBytes(FilePath); except SetLength(DiskBytes, 0); end;  // dl:ok bare-except@6953, nested-try-except@6953 -- REVIEWED 2026-12-25 LOCK27: without the bytes on disk the buffer counts as changed
    if TSourcePage.IsSaved(BufText, DiskBytes, FilePath) then Exit;

    Client:= EnsureLspClient;
    if Client = nil then Exit;

    Params := TJSONObject.Create;
    try
      TextDoc:= TJSONObject.Create;
      TextDoc.AddPair('uri'    , AUri                  );
      TextDoc.AddPair('version', TJSONNumber.Create(0) );
      Params .AddPair('textDocument', TextDoc);
      { Full sync: ONE change carrying the whole buffer and NO 'range'. The
        server rejects a ranged change outright rather than misapplying it. }
      ChangeOb:= TJSONObject.Create;
      ChangeOb.AddPair('text', BufText);
      Changes := TJSONArray.Create;
      Changes.AddElement(ChangeOb);
      Params .AddPair('contentChanges', Changes);
      { Coalesced per document (2026-10-29): a didChange not yet written is
        REPLACED by this one, so an engine that stopped reading collects one
        buffer per unit, not one per dwell. }
      Client.Notify('textDocument/didChange', Params, 'didChange|' + AUri);
      Result:= True;
    finally
      Params.Free;
    end;
  except
    Result:= False;
  end; // try
end; // function

{ ---- menu action procedures ---- }

const
  { Per-request budget for the async hover calls. Not a wait any more -- only
    how long until the callback is told hvsTimeout and $/cancelRequest goes out.
    The client's IsBusy (3 s) stops new hovers long before this. }
  HOVER_REQUEST_TIMEOUT_MS = 5000;
  { Same budget for the explicit commands (completion, signature help, go to
    definition); the silent '.'-trigger gets far less -- a list that pops
    seconds after the dot is worse than none. }
  LSP_COMMAND_TIMEOUT_MS       = 5000;
  COMPLETION_SILENT_TIMEOUT_MS = 1200;
  { callerCounts of a big library unit can take some seconds; a later answer is still taken }
  CALLER_COUNTS_TIMEOUT_MS     = 8000;
  CALLER_COUNTS_RETRY_MS       = 1000;
  { Async popups open this far below the pointer, like every other popup here (96 dpi). }
  POPUP_BELOW_CURSOR_PX        = 20;

{ v0.40.5: TDragLintLspClient answers with the FULL JSON-RPC envelope (jsonrpc,
  id, result, error); the markdown body is inside .result.contents.value. }
function ExtractHoverMarkdown(AResp: TJSONValue): string;
var
  ResultVal  : TJSONValue;
  ContentsVal: TJSONValue;
begin
  Result:= '';
  if AResp is not TJSONObject then Exit;
  if not (AResp as TJSONObject).TryGetValue<TJSONValue>('result', ResultVal) then Exit;
  if ResultVal is not TJSONObject then Exit;
  if not (ResultVal as TJSONObject).TryGetValue<TJSONValue>('contents', ContentsVal) then Exit;
  if ContentsVal is TJSONObject then (ContentsVal as TJSONObject).TryGetValue<string>('value', Result)
  else if ContentsVal is TJSONString then Result:= (ContentsVal as TJSONString).Value;
end;

function RequestHoverTextAsync(const AUri: string; ALine, ACol: Integer; const ADone: TDLHoverTextDone): Integer;
{ 2026-10-29: replaces the blocking QueryHoverText. Shared by the menu hover's
  fallback and the dwell tracker's, for an engine without hoverBundle. }
var
  Client: TDragLintLspClient;
  Params: TJSONObject       ;
begin
  Result:= 0;
  try
    Client:= EnsureLspClient;
    if Client = nil then Exit;
    SyncLiveBufferToLsp(AUri);
    Params:= MakeTextDocumentPositionParams(AUri, ALine, ACol);
    try
      Result:= Client.RequestAsync('textDocument/hover', Params, HOVER_REQUEST_TIMEOUT_MS,
        procedure(AId: Integer; AStatus: TDLLspReplyStatus; AReply: TJSONValue)
        var
          Md: string;
          St: TDLHoverStatus;
        begin
          case AStatus of
            lrsTimeout: St:= hvsTimeout;
            lrsError  : St:= hvsUnsupported;
          else
            begin
              Md:= ExtractHoverMarkdown(AReply);
              St:= if Md <> '' then hvsOk else hvsEmpty;
            end;
          end;
          if Assigned(ADone) then ADone(AId, St, Md);
        end);
    finally
      Params.Free;
    end;
  except
    { Silent -- fires from the dwell timer; an exception here would break the IDE }
    Result:= 0;
  end; // try
end; // function


{ v0.40.7: forward decls so FetchHoverCallers / InvokeHover compose can call
  helpers defined later in this unit. RunAndCaptureStdout is now declared in the
  interface (v0.88: exposed for the Structure form's AutoFix menu), so its
  implementation-section forward is no longer needed -- the interface decl serves
  as the forward for ordering. ResolvePrimaryIndexDb and DLLibraryDb are now also
  in the interface (v1.1.0: exposed for the About dialog). }
{ v0.64.1: forward so all heavy-command handlers above can call DLExe64
  before its implementation appears later in this unit. }
function DLExe64: string; forward;
{ False, and the status note, when no engine resolved. For the Editor sites that do not
  spawn through ProcRun (a detached CreateProcess, a generated .bat). }
function DLEngineFound(const pExe: string): Boolean;
begin
  Result:= pExe <> '';
  if not Result then ReportEngineMissing;
end;
{ Same reason: InvokeFormatProjectYadf opens its job report with DLOpenInEditor,
  and UnsavedProjectUnits reads editor buffers with ReadSourceEditorText; both
  implementations appear further down. }
procedure DLOpenInEditor(const AFilePath: string); forward;
{ ReadSourceEditorText's forward moved UP to just above SyncLiveBufferToLsp,
  which needs it earlier than this block. Delphi rejects a repeated forward, so
  it is declared once, there. }

function SliceJsonBracket(const AText: string; AOpen, AClose: Char): string;
// v0.94.1: extract the first balanced AOpen..AClose region from AText, ignoring
// anything before/after. RunAndCaptureStdout merges the CLI's stderr banners in
// with the JSON, and Delphi's TJSONObject.ParseJSONValue is a STRICT parser that
// returns nil on any trailing non-JSON. Walking the brackets (string-aware, so a
// bracket inside a "quoted string" is ignored) yields just the JSON to parse.
// Returns empty when no balanced region is found. Pass the object or array
// delimiters as AOpen/AClose.
var
  Start, Depth, i: Integer;
  InStr, Esc     : Boolean;
  Ch             : Char   ;
begin
  Result:= '';
  Start:= Pos(AOpen, AText);
  if Start = 0 then Exit;
  Depth:= 0;
  InStr:= False;
  Esc:= False;
  for i:= Start to Length(AText) do
  begin
    Ch:= AText[i];
    if Esc then
      Esc:= False
    else if InStr then
    begin
      if Ch = #92 then Esc:= True          { #92 = backslash: escapes the next char }
      else if Ch = '"' then InStr:= False;
    end
    else if Ch = '"' then InStr:= True
    else if Ch = AOpen then Inc(Depth)
    else if Ch = AClose then
    begin
      Dec(Depth);
      if Depth = 0 then Exit(Copy(AText, Start, i - Start + 1));
    end;
  end;
end;

function FetchHoverCallers(const AExe, AQName: string; const ADbList: TArray<string>): TArray<TDragLintCallerInfo>;
// v(hover-callers fix v2): show the real USE SITES of the SPECIFIC symbol, fast.
// The old `find-callers --name <bare>` had two problems: (1) it name-matched
// EVERY same-named routine (every `Create`) -> 200+ callers of UNRELATED symbols;
// (2) it scanned the huge library index by name -> ~20 s freeze on the main
// thread. The resolved call_edges (reverse-calltree) are too lossy here -- they
// miss qualified-constructor call sites and mis-resolve generic
// `TFoo<T>.Create` -- so we stay on the NAME index but:
//   * DROP the library DBs from the search (callers of project code live in the
//     project; this is what makes it fast -- ~0.5 s vs ~20 s);
//   * keep only rows whose source line is qualified by the target's OWN class
//     ("TGroup.Create"), which drops the other-class Creates AND the mis-resolved
//     TObjectList<TGroup>.Create;
//   * de-duplicate by (file,line) -- a call site emits 2 refs (call + member).
// Falls back to the unfiltered project rows when the class-qualified filter finds
// nothing (a free function, or instance-variable calls), so it never hides all.
var
  CmdLine  : string             ;
  Output   : string             ;
  DbArgs   : string             ;
  ExitCode : Integer            ;
  i        : Integer            ;
  JV       : TJSONValue         ;
  JArr     : TJSONArray         ;
  JItem    : TJSONObject        ;
  Info     : TDragLintCallerInfo;
  Ctx      : string             ;
  CtxLines : TArray<string>     ;
  L        : string             ;
  LineNumStr: string            ;
  Trimmed  : string             ;
  BareName : string             ;
  ClassQual: string             ;
  Head     : string             ;
  DotP     : Integer            ;
  ProjDbs  : TArray<string>     ;
  Raw      : TArray<TDragLintCallerInfo>;
  Filtered : TArray<TDragLintCallerInfo>;
  function AlreadyHave(const AArr: TArray<TDragLintCallerInfo>; const AItem: TDragLintCallerInfo): Boolean;
  begin
    Result:= False;
    for var Elem in AArr do
      if (Elem.Line = AItem.Line) and SameText(Elem.FilePath, AItem.FilePath) then Exit(True);
  end;
begin
  SetLength(Result, 0);
  if (AExe = '') or not FileExists(AExe) then Exit;
  if Trim(AQName) = '' then Exit;

  // bare last segment for --name; "Class.Method" (last two segments) for the
  // qualified-context filter.
  BareName:= AQName;
  DotP:= LastDelimiter('.', BareName);
  if DotP > 0 then BareName:= Copy(BareName, DotP + 1, MaxInt);
  ClassQual:= AQName;
  if DotP > 1 then
  begin
    Head:= Copy(AQName, 1, DotP - 1);
    var Dot2: Integer:= LastDelimiter('.', Head);
    if Dot2 > 0 then ClassQual:= Copy(AQName, Dot2 + 1, MaxInt);
  end;

  // project-only DB list (exclude library-*): the library scan is the freeze,
  // and project symbols are not called from the library. Keep the library DBs
  // only if there is nothing else (a pure-library hover).
  SetLength(ProjDbs, 0);
  for i:= 0 to High(ADbList) do
    if not LowerCase(ExtractFileName(ADbList[i])).Contains('library-') then
    begin
      SetLength(ProjDbs, Length(ProjDbs) + 1);
      ProjDbs[High(ProjDbs)]:= ADbList[i];
    end;
  if Length(ProjDbs) = 0 then ProjDbs:= ADbList;

  DbArgs:= '';
  for i:= 0 to High(ProjDbs) do DbArgs:= DbArgs + Format(' --db "%s"', [ProjDbs[i]]);

  CmdLine:= Format('"%s" query find-callers --name "%s"%s --json --context 1', [AExe, BareName, DbArgs]);

  ExitCode:= RunAndCaptureStdout(CmdLine, Output, 8000);
  if (ExitCode <> 0) or (Trim(Output) = '') then Exit;

  // Slice the balanced [...] array first (RunAndCaptureStdout appends stderr
  // banners after the JSON, which would break the strict parser).
  Output:= SliceJsonBracket(Output, '[', ']');
  if Output = '' then Exit;

  JV:= nil;
  try
    JV:= TJSONObject.ParseJSONValue(Output);
  except
    JV:= nil;
  end;
  if (JV = nil) or (JV is not TJSONArray) then
  begin
    JV.Free;
    Exit;
  end;

  try
    JArr:= JV as TJSONArray;
    SetLength(Raw, 0);
    for i:= 0 to JArr.Count - 1 do
    begin
      if (JArr[i] is not TJSONObject) then Continue;
      JItem:= JArr[i] as TJSONObject;
      Info.FilePath:= JItem.GetValue<string> ('file_path' , '');
      Info.Line    := JItem.GetValue<Integer>('start_line', 0 );
      Ctx:= JItem.GetValue<string>('context', '');
      Info.CodeText:= '';
      LineNumStr:= IntToStr(Info.Line) + ':';
      CtxLines:= Ctx.Split([#10]);
      for L in CtxLines do
      begin
        Trimmed:= Trim(L);
        if Trimmed.StartsWith(LineNumStr) then
        begin
          Info.CodeText:= Trim(Copy(Trimmed, Length(LineNumStr) + 1, MaxInt));
          Break;
        end;
      end;
      if Info.FilePath = '' then Continue;
      SetLength(Raw, Length(Raw) + 1);
      Raw[High(Raw)]:= Info;
    end; // for
  finally
    JV.Free;
  end; // try

  { v(hover-callers scope): ask for the RESOLVED edges too. `--resolved` keys
    each edge by target_qname -- an exact symbol identity rather than a name
    match -- which is the only way to tell "nothing calls TFoo.Create" apart
    from "the text filter could not see the call". The old code could not, and
    on an empty filter published every same-named row: hovering
    TEurekaExceptionInfo.Create listed 55 callers of TTimer, TStringList and
    friends. Policy and its rationale live in DragLint.Plugin.CallerFilter,
    which is pure and guarded by DLTester DLT.Ps2607b.HoverCallersScope. }
  var ResolvedRows: TDLCallerRows;
  SetLength(ResolvedRows, 0);
  var RCmd: string:= Format('"%s" query find-callers --name "%s"%s --resolved --json', [AExe, BareName, DbArgs]);
  var ROut: string:= '';
  if (RunAndCaptureStdout(RCmd, ROut, 8000) = 0) and (Trim(ROut) <> '') then
  begin
    ROut:= SliceJsonBracket(ROut, '[', ']');
    if ROut <> '' then
    begin
      var RJV: TJSONValue:= nil;
      try RJV:= TJSONObject.ParseJSONValue(ROut); except RJV:= nil; end;
      if (RJV <> nil) and (RJV is TJSONArray) then
      try
        var RArr: TJSONArray:= RJV as TJSONArray;
        for i:= 0 to RArr.Count - 1 do
          if RArr[i] is TJSONObject then
          begin
            var RO: TJSONObject:= RArr[i] as TJSONObject;
            var RRow: TDLCallerRow;
            { Q-RESOLVED-PATH (D1): path is the full path the editor can open; file is the bare name (older engines). }
            RRow.FilePath   := RO.GetValue<string> ('path'        , RO.GetValue<string>('file', ''));
            RRow.Line       := RO.GetValue<Integer>('line'        , 0 );
            RRow.CodeText   := '';
            RRow.TargetQName:= RO.GetValue<string> ('target_qname', '');
            if RRow.TargetQName <> '' then
            begin
              SetLength(ResolvedRows, Length(ResolvedRows) + 1);
              ResolvedRows[High(ResolvedRows)]:= RRow;
            end;
          end;
      finally
        RJV.Free;
      end
      else RJV.Free;
    end;
  end;

  { Hand both row sets to the pure policy. }
  var NameRows: TDLCallerRows;
  SetLength(NameRows, Length(Raw));
  for i:= 0 to High(Raw) do
  begin
    NameRows[i].FilePath   := Raw[i].FilePath;
    NameRows[i].Line       := Raw[i].Line    ;
    NameRows[i].CodeText   := Raw[i].CodeText;
    NameRows[i].TargetQName:= ''             ;
  end;

  var Src: TDLCallerSource;
  var Picked: TDLCallerRows:= SelectCallers(ResolvedRows, NameRows, AQName, ClassQual, Src);
  DLT('hover', Format('callers qname="%s" resolved=%d name=%d -> %d (source=%d)',
    [AQName, Length(ResolvedRows), Length(NameRows), Length(Picked), Ord(Src)]));

  SetLength(Filtered, 0);
  for var Item in Picked do
  begin
    Info.FilePath:= Item.FilePath;
    Info.Line    := Item.Line    ;
    Info.CodeText:= Item.CodeText;
    if not AlreadyHave(Filtered, Info) then
    begin
      SetLength(Filtered, Length(Filtered) + 1);
      Filtered[High(Filtered)]:= Info;
    end;
  end;
  Result:= Filtered;
end; // function

function ExtractHoverHeader(const AMarkdown: string): string;
{ Extract a single-line summary mirroring Delphi's own Code Insight popup:
    "<kind>   <name>   -   <unit>.pas (<line>)"
  Source: LSP hover markdown's first line "**name** `kind`" gives kind+name;
  the first subsequent "`<qname>` - line N" gives the unit and line. The
  unit is everything in the qname except the last 1-2 dotted segments
  (member, optionally class/record). Pas extension is appended. }
var
  Lines    : TArray<string>;
  L        : string        ;
  FirstLine: string        ;
  Name     : string        ;
  Kind     : string        ;
  Qname    : string        ;
  LineStr  : string        ;
  UnitName : string        ;
  P1       : Integer       ;
  P2       : Integer       ;
  P3       : Integer       ;
  DashAt   : Integer       ;
  i        : Integer       ;
  DotCount : Integer       ;
begin
  Result:= '';
  if Trim(AMarkdown) = '' then Exit;
  Lines:= AMarkdown.Split([#13, #10], TStringSplitOptions.ExcludeEmpty);
  if Length(Lines) = 0 then Exit;

  { Parse "**name** `kind`" header line. }
  FirstLine:= Trim(Lines[0]);
  if (Length(FirstLine) >= 4) and (Copy(FirstLine, 1, 2) = '**') then
  begin
    P1:= Pos('**', Copy(FirstLine, 3, MaxInt));
    if P1 > 0 then
    begin
      Name:= Copy(FirstLine, 3, P1 - 1);
      L:= Trim(Copy(FirstLine, P1 + 4, MaxInt));
      if (L <> '') and (L[1] = '`') then
      begin
        P2:= Pos('`', Copy(L, 2, MaxInt));
        if P2 > 0 then Kind:= Copy(L, 2, P2 - 1);
      end;
    end;
  end
  else
  begin
    Result:= FirstLine;
    Exit;
  end;

  { Walk subsequent lines for first "`qname` - line N" entry. }
  Qname  := '';
  LineStr:= '';
  for i:= 1 to High(Lines) do
  begin
    L:= Trim(Lines[i]);
    { Optional bullet "- " prefix. }
    if (Length(L) >= 2) and (Copy(L, 1, 2) = '- ') then L:= Trim(Copy(L, 3, MaxInt));
    if (L = '') or (L[1] <> '`') then Continue;
    P1:= Pos('`', Copy(L, 2, MaxInt));
    if P1 <= 0 then Continue;
    Qname:= Copy(L, 2, P1 - 1);
    L:= Trim(Copy(L, P1 + 2, MaxInt));
    DashAt:= Pos('line ', L);
    if DashAt > 0 then LineStr:= Trim(Copy(L, DashAt + 5, MaxInt));
    Break;
  end;

  { Derive unit name from qname: drop the last 1-2 dotted segments. If the
    last-but-one starts with T/I/E and has another segment after it, that's
    a class/interface so drop two. Otherwise drop one. }
  UnitName:= '';
  if Qname <> '' then
  begin
    DotCount:= 0;
    for i:= 1 to Length(Qname) do
      if Qname[i] = '.' then Inc(DotCount);
    UnitName:= Qname;
    if DotCount >= 2 then
    begin
      P2:= 0;
      for i:= Length(UnitName) downto 1 do
        if UnitName[i] = '.' then
        begin
          P2:= i;
          Break;
        end;
      { Check the segment immediately before P2 starts with T/I/E (class kind). }
      P3:= 0;
      for i:= P2 - 1 downto 1 do
        if UnitName[i] = '.' then
        begin
          P3:= i;
          Break;
        end;
      if (P3 > 0) and (P3 + 1 <= Length(UnitName)) and (CharInSet(UnitName[P3 + 1], ['T','I','E'])) then UnitName:= Copy(UnitName, 1, P3 - 1)
      else UnitName:= Copy(UnitName, 1, P2 - 1);
    end // if
    else if DotCount = 1 then
    begin
      P2:= Pos('.', UnitName);
      UnitName:= Copy(UnitName, 1, P2 - 1);
    end;
  end; // if

  { Compose the header. }
  Result:= '';
  if Kind <> '' then Result:= Kind + '   ';
  Result:= Result + Name;
  if UnitName <> '' then
  begin
    Result:= Result + '   --   ' + UnitName + '.pas';
    if LineStr <> '' then Result:= Result + ' (' + LineStr + ')';
  end;
end; // function

function StripFirstHeaderLine(const AMarkdown: string): string;
{ Drop the first "**name** `kind`" line so the body memo doesn't duplicate
  what's already on the header label. Keep the blank separator line so
  the definitions list reads naturally. }
var
  Lines   : TArray<string>;
  SB      : TStringBuilder;
  StartIdx: Integer       ;
  i       : Integer       ;
begin
  Result:= AMarkdown;
  if Trim(AMarkdown) = '' then Exit;
  Lines:= AMarkdown.Split([#10]);
  if (Length(Lines) = 0) then Exit;
  if Trim(Lines[0]).StartsWith('**') then StartIdx:= 1
  else Exit;
  SB:= TStringBuilder.Create;
  try
    for i:= StartIdx to High(Lines) do
    begin
      SB.Append(Lines[i]);
      if i < High(Lines) then SB.Append(#10);
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end; // function

function ExtractHoverQname(const AMarkdown: string): string;
{ v0.95 (Task 8): pull the FIRST fully-qualified name out of the LSP hover
  markdown -- the "`<qname>` - line N" body entry that ExtractHoverHeader also
  parses. This qname is exactly what the index stored, so it is the correct
  argument for `hover --qname` (whose CLI resolver matches qualified_name
  EXACTLY -- a bare IdentifierAtCursor name will NOT resolve). Returns '' when
  the markdown carries no such entry (e.g. a plain string hover), so the caller
  falls back to the legacy string popup.
  Task 9 (final-review fix): a DOCUMENTED symbol's markdown opens with a
  "# <QualifiedName>" H1 heading (RenderHoverMarkdown, no leading backtick)
  instead of the "**name** `kind`" header used for undocumented symbols. If
  present, that heading line already IS the full qname -- use it directly, so
  the backtick-line scan below (which would otherwise land on the first
  parameter bullet) is only reached as the undocumented-symbol fallback. }
var
  Lines: TArray<string>;
  L    : string        ;
  P1   : Integer       ;
begin
  Result:= '';
  if Trim(AMarkdown) = '' then Exit;
  Lines:= AMarkdown.Split([#13, #10], TStringSplitOptions.ExcludeEmpty);
  for var Item in Lines do
  begin
    L:= Trim(Item);
    if (Length(L) >= 2) and (Copy(L, 1, 2) = '# ') then
    begin
      Result:= Trim(Copy(L, 3, MaxInt));
      Exit;
    end;
  end;
  { The header line 0 is "**name** `kind`"; the qname lives on a later
    "`<qname>` - line N" line (optionally prefixed by a "- " bullet). }
  for var Item in Lines do
  begin
    L:= Trim(Item);
    if (Length(L) >= 2) and (Copy(L, 1, 2) = '- ') then L:= Trim(Copy(L, 3, MaxInt));
    if (L = '') or (L[1] <> '`') then Continue;
    P1:= Pos('`', Copy(L, 2, MaxInt));
    if P1 <= 0 then Continue;
    Result:= Copy(L, 2, P1 - 1);
    Exit;
  end;
end; // function

function BuildHoverSignature(const AModel: TDragLintHoverModel): string;
{ v0.95 (Task 8): the `hover --json` payload carries the parts (qname, params,
  return_type) and the form's RenderModel / EmitSignatureHeader render
  AModel.Signature, so a one-line display signature is reconstructed from them.

  v(property type, 2026-08-19): the COMPOSITION moved to
  DragLint.Plugin.HoverSignature, which is pure and therefore testable from a
  console harness -- this unit pulls in ToolsAPI and cannot be. That move is
  what let the reported defect ("properties don't report type") be pinned by
  run_hover_signature_guard.ps1 against both the new and old composers. This
  function is now only the adapter between the VCL model record and that unit. }
var
  Params: TDLSigParams;
  i     : Integer     ;
begin
  SetLength(Params, Length(AModel.Params));
  for i:= 0 to High(AModel.Params) do
  begin
    Params[i].Modifier:= AModel.Params[i].Modifier;
    Params[i].Name    := AModel.Params[i].Name    ;
    Params[i].TypeText:= AModel.Params[i].TypeText;
  end;
  Result:= ComposeHoverSignature(AModel.Kind, AModel.QualifiedName, Params,
                                 AModel.ReturnType, AModel.RawSignature);
end; // function

/// <summary>Runs `"&lt;exe&gt;" hover --qname "&lt;qname&gt;" &lt;--db ...&gt; --format json`,
/// captures stdout, and parses the structured Help-Insight model (qname, unit,
/// def_line, params[], return_type, returns[], returns_more) into AModel. Also
/// reconstructs AModel.Signature from the parts (the CLI json omits it) so the
/// form's RenderModel header is never blank.</summary>
/// <param name="AExe">Full path to drag-lint.exe; must exist.</param>
/// <param name="AQName">The FULLY-QUALIFIED name to look up (the CLI matches
/// qualified_name exactly -- a bare identifier will not resolve).</param>
/// <param name="ADbList">Index DBs to search, passed as repeated --db flags.</param>
/// <param name="AModel">Receives the parsed model on success.</param>
/// <returns>True when the model was fetched + parsed; False (AModel left
/// zeroed) on any failure -- missing exe, empty qname, non-zero exit, empty or
/// non-object output, or a JSON parse error -- so the caller falls back to the
/// legacy string hover path.</returns>
/// <remarks>Mirrors FetchHoverCallers' spawn+parse plumbing; guarded end to end
/// so a hover can never surface an exception. Main thread only (spawns a child
/// synchronously with a short timeout).</remarks>
function ParseHoverModelJson(const AObj: TJSONObject; out AModel: TDragLintHoverModel): Boolean;
/// <summary>Fills a hover model from the `hover --format json` object shape.</summary>
/// <param name="AObj">A parsed hover-json object; may be nil.</param>
/// <param name="AModel">Receives the model; zeroed when False is returned.</param>
/// <returns>True when AObj was non-nil and read.</returns>
/// <remarks>Extracted so the SPAWNED `hover --json` path and the LSP
/// `draglint/hoverBundle` path cannot parse the same shape differently. The
/// engine builds both from one assembly (DRagLint.Query.HoverModel); this is
/// the matching single reader on the plugin side.</remarks>
var
  i       : Integer            ;
  JParams : TJSONArray         ;
  JReturns: TJSONArray         ;
  JFacts  : TJSONArray         ;
  PItem   : TJSONObject        ;
  Param   : TDragLintHoverParam;
  RetStr  : string             ;
  JObj    : TJSONObject        ;
begin
  Result:= False;
  AModel:= Default(TDragLintHoverModel);
  if AObj = nil then Exit;
  JObj:= AObj;
  AModel.QualifiedName:= JObj.GetValue<string> ('qname'      , '');
  AModel.Kind         := JObj.GetValue<string> ('kind'       , '');   // FB #3
  AModel.RawSignature := JObj.GetValue<string> ('signature'  , '');   // enum-value ordinal etc.
  AModel.UnitFile     := JObj.GetValue<string> ('unit'       , '');
  AModel.DefLine      := JObj.GetValue<Integer>('def_line'   , 0 );
  AModel.ReturnType   := JObj.GetValue<string> ('return_type', '');
  AModel.ReturnsMore  := JObj.GetValue<Integer>('returns_more', 0);

  { params: array of param objects (modifier, name, type). }
  SetLength(AModel.Params, 0);
  if JObj.TryGetValue<TJSONArray>('params', JParams) then
  begin
    SetLength(AModel.Params, JParams.Count);
    for i:= 0 to JParams.Count - 1 do
    begin
      Param.Modifier:= '';
      Param.Name    := '';
      Param.TypeText:= '';
      if JParams[i] is TJSONObject then
      begin
        PItem:= JParams[i] as TJSONObject;
        Param.Modifier:= PItem.GetValue<string>('modifier', '');
        Param.Name    := PItem.GetValue<string>('name'    , '');
        Param.TypeText:= PItem.GetValue<string>('type'    , '');
      end;
      AModel.Params[i]:= Param;
    end;
  end;

  { returns: array of expression strings. }
  SetLength(AModel.Returns, 0);
  if JObj.TryGetValue<TJSONArray>('returns', JReturns) then
  begin
    SetLength(AModel.Returns, JReturns.Count);
    for i:= 0 to JReturns.Count - 1 do
    begin
      if JReturns[i] is TJSONString then RetStr:= (JReturns[i] as TJSONString).Value
      else RetStr:= JReturns[i].Value;
      AModel.Returns[i]:= RetStr;
    end;
  end;

  { FB3: returns_lines -- parallel array of absolute source lines (0 = unknown),
    so the popup can jump to each return value's line. Zipped by index with
    Returns; entries beyond its length default to 0. }
  SetLength(AModel.ReturnLines, Length(AModel.Returns));
  var JReturnLines: TJSONArray;
  if JObj.TryGetValue<TJSONArray>('returns_lines', JReturnLines) then
    for i:= 0 to High(AModel.Returns) do
      if i < JReturnLines.Count then
        AModel.ReturnLines[i]:= StrToIntDef(JReturnLines[i].Value, 0);

  { v(hover facts fix): the Phase-2 analysis fact lines (Complexity / Reads /
    Writes / SQL / Handles / Owns returned / Covered by) -- one string each,
    rendered as a FACTS section by RenderModel. Absent/empty on symbols with no
    facts (or an older exe whose json omits the key), which just hides the
    section. }
  SetLength(AModel.Facts, 0);
  if JObj.TryGetValue<TJSONArray>('facts', JFacts) then
  begin
    SetLength(AModel.Facts, JFacts.Count);
    for i:= 0 to JFacts.Count - 1 do
    begin
      if JFacts[i] is TJSONString then AModel.Facts[i]:= (JFacts[i] as TJSONString).Value
      else AModel.Facts[i]:= JFacts[i].Value;
    end;
  end;

  { 1.70 (HOVERCARD): doc_lines -- the doc comment lines CLI hover prints, drawn by
    RenderModel right after the signature title. Absent on an older engine or an
    undocumented symbol, which just hides the doc section. }
  SetLength(AModel.DocLines, 0);
  var JDocLines: TJSONArray;
  if JObj.TryGetValue<TJSONArray>('doc_lines', JDocLines) then
  begin
    SetLength(AModel.DocLines, JDocLines.Count);
    for i:= 0 to JDocLines.Count - 1 do
    begin
      AModel.DocLines[i]:= if JDocLines[i] is TJSONString then (JDocLines[i] as TJSONString).Value else JDocLines[i].Value;
    end;
  end;

  { The json omits a flat signature; RenderModel/EmitSignatureHeader render
    AModel.Signature, so build it from the parts (else the header is blank). }
  AModel.Signature:= BuildHoverSignature(AModel);
  Result:= True;
end; // function

function FetchHoverModel(const AExe, AQName: string; const ADbList: TArray<string>; out AModel: TDragLintHoverModel): Boolean;
var
  CmdLine : string     ;
  Output  : string     ;
  DbArgs  : string     ;
  ExitCode: Integer    ;
  JV      : TJSONValue ;
  JObj    : TJSONObject;
  Spawn0  : UInt64     ;
begin
  Result:= False;
  { Zero the out-param so a False return leaves a clean, empty model. }
  AModel:= Default(TDragLintHoverModel);
  if (AExe = '') or not FileExists(AExe) then Exit;
  if Trim(AQName) = '' then Exit;

  DbArgs:= '';
  for var Item in ADbList do DbArgs:= DbArgs + Format(' --db "%s"', [Item]);

  CmdLine:= Format('"%s" hover --qname "%s"%s --format json', [AExe, AQName, DbArgs]);

  { Item 5 (hover latency). HoverTracker's own comment already names this as the
    remaining cost -- "the `hover --json` PROCESS SPAWN ... an out-of-process CLI
    start plus an index open, which no dwell tuning can hide" -- and hoverBundle
    was built to avoid it. But the fallback is SILENT: when the engine answers
    -32601 the session latches to spawns and every hover pays this, with nothing
    in the log to distinguish that session from a fast one. Timing it here makes
    the two paths directly comparable in a single log (spawnMs vs reqMs), so the
    question "is this session on the slow path?" is answered by reading, not by
    inference. }
  Spawn0:= GetTickCount64;
  ExitCode:= RunAndCaptureStdout(CmdLine, Output, 5000);
  DLT('hover', Format('spawn hover --qname "%s" dbs=%d exit=%d spawnMs=%d',
    [AQName, Length(ADbList), ExitCode, GetTickCount64 - Spawn0]));
  { Guard: non-zero exit (e.g. "No symbol matched qname" -> exit 1) or empty
    output falls back to the string path. }
  if (ExitCode <> 0) or (Trim(Output) = '') then Exit;

  // v0.94.1 BUGFIX: RunAndCaptureStdout merges the CLI's stderr banners into
  // Output around the JSON; TJSONObject.ParseJSONValue is strict and returns nil
  // on trailing non-JSON, so the structured view fell back to the string popup
  // for EVERY symbol. Slice the balanced {...} object (shared helper) first.
  Output:= SliceJsonBracket(Output, '{', '}');
  if Output = '' then Exit;

  JV:= nil;
  try
    JV:= TJSONObject.ParseJSONValue(Output);
  except
    on E: Exception do JV:= nil;
  end;
  if (JV = nil) or (JV is not TJSONObject) then
  begin
    JV.Free;
    Exit;
  end;

  try
    { Field-by-field reading lives in ParseHoverModelJson, shared with the LSP
      bundle path -- two readers of one shape is a drift channel. }
    JObj:= JV as TJSONObject;
    if not ParseHoverModelJson(JObj, AModel) then Exit;
    Result:= True;
  finally
    JV.Free;
  end; // try
end; // function

{ ---- the ONE-REQUEST hover path -------------------------------------------

  WHY IT EXISTS. Composing a hover used to cost FOUR engine round trips: the
  LSP `textDocument/hover`, then THREE synchronous drag-lint.exe spawns --
  `hover --json`, `find-callers --context 1` and `find-callers --resolved`.
  Measured in the live IDE on 2026-08-19: ~480 ms for the LSP hover, 470 ms and
  780 ms for the two caller spawns, and the `hover --json` spawn on top of that,
  which was the only one handed the UNFILTERED database list and therefore
  cold-opened the ~1.4 GB library index every time a tooltip appeared.

  The LSP child is started with exactly those databases and holds them open.
  `draglint/hoverBundle` asks it for all of it at once.

  FALLBACK. An engine older than the method answers JSON-RPC -32601 IMMEDIATELY
  -- not silence, so there is no timeout to wait out. FBundleUnsupported latches
  that for the session so the wasted round trip is paid once rather than once
  per hover, and every caller falls back to the four-call path unchanged. }

var
  { Session latch: set when the running engine answered "method not found".
    Deliberately NOT cleared on LSP restart -- a restart respawns the SAME exe. }
  FBundleUnsupported: Boolean = False;

function HoverBundleUnsupported: Boolean;
begin
  Result:= FBundleUnsupported;
end;

/// <summary>Parses one draglint/hoverBundle answer envelope.</summary>
/// <remarks>The parsing half of the former FetchHoverBundle, unchanged in
/// substance; the waiting half is gone (RequestHoverBundleAsync). Row SELECTION
/// stays in DragLint.Plugin.CallerFilter -- the server returns both row sets
/// unfiltered and this applies the same pure, guarded policy the spawn path
/// applies. Never raises.</remarks>
function ParseHoverBundleReply(AResp: TJSONValue; out AMarkdown, AQName: string;
  out AModel: TDragLintHoverModel; out ACallers: TArray<TDragLintCallerInfo>): TDLHoverStatus;
var
  ResultVal: TJSONValue ;
  RObj     : TJSONObject;
  ErrVal   : TJSONValue ;
  ErrCode  : Integer    ;
  JArr     : TJSONArray ;
  i        : Integer    ;
const
  { JSON-RPC "method not found": the only error that means "this engine has no hoverBundle". }
  cMethodNotFound = -32601;
begin
  Result:= hvsEmpty;
  AMarkdown:= '';
  AQName   := '';
  AModel:= Default(TDragLintHoverModel);
  SetLength(ACallers, 0);
  try
    if AResp is not TJSONObject then Exit;

    { -32601 from an older engine: latch, and never ask again this session. Any other
      error (e.g. -32800 cancelled) answers this hover only -- never latch on it (1.52 ASYNC). }
    if (AResp as TJSONObject).TryGetValue<TJSONValue>('error', ErrVal) and (ErrVal <> nil) then
    begin
      if not ((ErrVal is TJSONObject) and (ErrVal as TJSONObject).TryGetValue<Integer>('code', ErrCode)
              and (ErrCode = cMethodNotFound)) then
      begin
        DLT('hover', 'hoverBundle error reply (not -32601) -- this hover only, bundle stays on');
        Exit(hvsEmpty);
      end;
      FBundleUnsupported:= True;
      DLT('hover', 'hoverBundle unsupported by this engine -- plain hover for the rest of the session');
      Exit(hvsUnsupported);
    end;

    if not (AResp as TJSONObject).TryGetValue<TJSONValue>('result', ResultVal) then Exit;
    if ResultVal is not TJSONObject then Exit;
    RObj:= ResultVal as TJSONObject;

    AMarkdown:= RObj.GetValue<string>('markdown', '');
    AQName   := RObj.GetValue<string>('qname'   , '');
    if AMarkdown = '' then Exit;

    { An intrinsic returns markdown with model:null -- a legitimate answer, not
      a failure, so succeed with an empty model and let the caller show the
      string popup. Read via GetValue + an `is` test rather than
      TryGetValue<TJSONObject>: whether the generic form returns False or RAISES
      on a JSON null is a detail of the RTL's cast. An `is` test cannot be wrong. }
    var MVal: TJSONValue:= RObj.GetValue('model');
    if (MVal <> nil) and (MVal is TJSONObject) then
      ParseHoverModelJson(MVal as TJSONObject, AModel);

    { Both row sets, handed to the SAME pure policy the spawn path uses. }
    var ResolvedRows: TDLCallerRows;
    var NameRows    : TDLCallerRows;
    SetLength(ResolvedRows, 0);
    SetLength(NameRows    , 0);

    if RObj.TryGetValue<TJSONArray>('resolvedCallers', JArr) then
      for i:= 0 to JArr.Count - 1 do
        if JArr[i] is TJSONObject then
        begin
          var RO: TJSONObject:= JArr[i] as TJSONObject;
          var RRow: TDLCallerRow;
          RRow.FilePath   := RO.GetValue<string> ('file'        , '');
          RRow.Line       := RO.GetValue<Integer>('line'        , 0 );
          { v(P7): the BUNDLE carries a resolved row's source line. }
          RRow.CodeText   := RO.GetValue<string> ('code'        , '');
          RRow.TargetQName:= RO.GetValue<string> ('target_qname', '');
          if RRow.TargetQName <> '' then
          begin
            SetLength(ResolvedRows, Length(ResolvedRows) + 1);
            ResolvedRows[High(ResolvedRows)]:= RRow;
          end;
        end;

    if RObj.TryGetValue<TJSONArray>('nameCallers', JArr) then
      for i:= 0 to JArr.Count - 1 do
        if JArr[i] is TJSONObject then
        begin
          var NObj: TJSONObject:= JArr[i] as TJSONObject;
          var NRow: TDLCallerRow;
          NRow.FilePath   := NObj.GetValue<string> ('file', '');
          NRow.Line       := NObj.GetValue<Integer>('line', 0 );
          NRow.CodeText   := NObj.GetValue<string> ('code', '');
          NRow.TargetQName:= '';
          if NRow.FilePath <> '' then
          begin
            SetLength(NameRows, Length(NameRows) + 1);
            NameRows[High(NameRows)]:= NRow;
          end;
        end;

    { ClassQual: the class segment of the resolved qname -- what the policy
      uses to drop same-named Creates belonging to other classes. }
    var ClassQual: string:= AQName;
    var DotP: Integer:= LastDelimiter('.', AQName);
    if DotP > 1 then
    begin
      var Head: string:= Copy(AQName, 1, DotP - 1);
      var Dot2: Integer:= LastDelimiter('.', Head);
      if Dot2 > 0 then ClassQual:= Copy(AQName, Dot2 + 1, MaxInt);
    end;

    var Src   : TDLCallerSource;
    var Picked: TDLCallerRows:= SelectCallers(ResolvedRows, NameRows, AQName, ClassQual, Src);
    DLT('hover', Format('bundle qname="%s" resolved=%d name=%d -> %d (source=%d)',
      [AQName, Length(ResolvedRows), Length(NameRows), Length(Picked), Ord(Src)]));

    { De-duplicate by (file,line): a call site emits two refs (call + member). }
    for var Elem in Picked do
    begin
      var Info: TDragLintCallerInfo;
      Info.FilePath:= Elem.FilePath;
      Info.Line    := Elem.Line    ;
      Info.CodeText:= Elem.CodeText;
      var Dup: Boolean:= False;
      for var Item in ACallers do
        if (Item.Line = Info.Line) and SameText(Item.FilePath, Info.FilePath) then
        begin
          Dup:= True;
          Break;
        end;
      if not Dup then
      begin
        SetLength(ACallers, Length(ACallers) + 1);
        ACallers[High(ACallers)]:= Info;
      end;
    end;

    Result:= hvsOk;
  except
    on E: Exception do
    begin
      DLT('hover', 'hoverBundle parse raised: ' + E.Message);
      Result:= hvsEmpty;
    end;
  end; // try
end; // function


function RequestHoverBundleAsync(const AUri: string; ALine, ACol: Integer; const ADone: TDLHoverBundleDone): Integer;
var
  Client: TDragLintLspClient;
  Params: TJSONObject       ;
  T0    : UInt64            ;
begin
  Result:= 0;
  if FBundleUnsupported then Exit;
  try
    Client:= EnsureLspClient;
    if Client = nil then Exit;
    { The position names a spot in the EDITOR's buffer, which diverges from disk
      on the first keystroke -- sync before asking. Queued and coalesced, so it
      costs a buffer read and a compare, not a round trip. }
    SyncLiveBufferToLsp(AUri);
    T0:= GetTickCount64;
    Params:= MakeTextDocumentPositionParams(AUri, ALine, ACol);
    try
      Result:= Client.RequestAsync('draglint/hoverBundle', Params, HOVER_REQUEST_TIMEOUT_MS,
        procedure(AId: Integer; AStatus: TDLLspReplyStatus; AReply: TJSONValue)
        var
          Md, QN : string;
          Model  : TDragLintHoverModel;
          Callers: TArray<TDragLintCallerInfo>;
          St     : TDLHoverStatus;
        begin
          if AStatus = lrsTimeout then
          begin
            DLT('hover', Format('hoverBundle id=%d late after %d ms -- still waiting for the answer', [AId, GetTickCount64 - T0]));
            St:= hvsTimeout;
            Model:= Default(TDragLintHoverModel);
            SetLength(Callers, 0);
          end
          else
          begin
            St:= ParseHoverBundleReply(AReply, Md, QN, Model, Callers);
            DLT('hover', Format('hoverBundle id=%d answered in %d ms status=%d', [AId, GetTickCount64 - T0, Ord(St)]));
          end;
          if Assigned(ADone) then ADone(AId, St, Md, QN, Model, Callers);
        end);
    finally
      Params.Free;
    end;
  except
    on E: Exception do
    begin
      DLT('hover', 'RequestHoverBundleAsync raised: ' + E.Message);
      Result:= 0;
    end;
  end; // try
end; // function



{ The menu hover's plain-markdown path, for an engine without hoverBundle. The
  compose below (header + callers + `hover --json` spawn) is the pre-bundle
  behaviour kept verbatim; it runs only after the async answer arrived, and only
  on such an old engine. }
procedure InvokeHoverPlain(const AUri: string; ALine, ACol: Integer);
begin
  if RequestHoverTextAsync(AUri, ALine, ACol,
    procedure(AId: Integer; AStatus: TDLHoverStatus; const AMarkdown: string)
    var
      HoverText  : string                     ;
      RawMarkdown: string                     ;
      QName      : string                     ;
      Model      : TDragLintHoverModel        ;
      P          : TPoint                     ;
      SymName    : string                     ;
      Header     : string                     ;
      Callers    : TArray<TDragLintCallerInfo>;
      ExePath    : string                     ;
      DbList     : TArray<string>             ;
    begin
      SetDragLintNote('');
      if AStatus = hvsTimeout then
      begin
        SetDragLintNote(DL_NOTE_HOVER_LATE); { the answer follows; shown then }
        Exit;
      end;
      HoverText:= AMarkdown;
      if HoverText = '' then HoverText:= '(no hover info at the cursor)';
      { v0.95 (Task 8): keep the RAW markdown (before StripFirstHeaderLine mutates
        HoverText below) so we can mine the fully-qualified name for hover --json. }
      RawMarkdown:= HoverText;
      { v0.40.5: copy the rendered text to the clipboard so users can paste it
        back when the popup is too transient to screenshot. }
      try
        Vcl.Clipbrd.Clipboard.AsText:= LspPaneText(HoverText);
      except
        on E: Exception do DLT('hover', 'clipboard update failed: ' + E.Message);
      end;
      Header   := ExtractHoverHeader  (HoverText);
      HoverText:= StripFirstHeaderLine(HoverText);
      SymName := IdentifierAtCursor;
      ExePath:= DLExe64;
      try
        DbList:= ResolveActiveIndexDbs(LoadSettings);
      except
        on E: Exception do
        begin
          DLT('hover', 'resolving index DBs raised: ' + E.Message);
          SetLength(DbList, 0);
        end;
      end;
      Callers:= FetchHoverCallers(ExePath, SymName, DbList);
      DLT('hover', Format('sym="%s" dbs=%d callers=%d hdr="%s" bodyLen=%d', [SymName, Length(DbList), Length(Callers), Header, Length(HoverText)]));
      CloseDragLintHover;
      P:= EditorPopupPoint(POPUP_BELOW_CURSOR_PX);
      QName:= ExtractHoverQname(RawMarkdown);
      if (QName <> '') and FetchHoverModel(ExePath, QName, DbList, Model) then
      begin
        DLT('hover', Format('structured qname="%s" params=%d returns=%d ret="%s"', [Model.QualifiedName, Length(Model.Params), Length(Model.Returns), Model.ReturnType]));
        ShowDragLintHover(Model, Callers, P.X, P.Y);
      end
      else
      begin
        DLT('hover', Format('string-fallback qname="%s"', [QName]));
        ShowDragLintHover(Header, HoverText, Callers, P.X, P.Y);
      end;
    end) = 0 then SetDragLintNote('drag-lint: hover not sent -- engine not ready');
end; // procedure

{ The token at the position the menu hover asks about: the SAME row and column
  as the request, so the note never names another place (lane 1.54.1 HOVERNOTE). }
function MenuHoverToken(ALine0, ACol0: Integer): TDLToken;
var
  ESS: IOTAEditorServices;
begin
  Result:= Default(TDLToken);
  if Supports(BorlandIDEServices, IOTAEditorServices, ESS) then
    Result:= DLCaretTokenInText(EditViewText(ESS.TopView), ALine0, ACol0);
end;

procedure InvokeHover(Sender: TObject);
{ 2026-10-29: ASYNC. The request goes out and this returns; the popup appears
  when the answer arrives, at the mouse position of that moment (the user asked
  explicitly, so no show-gate). Nothing here waits on the engine. }
var
  Uri : string ;
  Line: Integer;
  Col : Integer;
  Tok : TDLToken;
begin
  if not GetActiveEditorInfo(Uri, Line, Col) then
  begin
    IdeShowMessage('drag-lint: No active editor view.');
    Exit;
  end;
  if EnsureLspClient = nil then
  begin
    SetDragLintNote('drag-lint: hover -- engine not ready');
    Exit;
  end;

  { Tell the user we started BEFORE the request goes out. }
  Tok:= MenuHoverToken(Line, Col);
  SetDragLintNote(DLHoverAnnounceNote(Tok));
  DLT('hover', Format('menu hover src=caret %s|%d|%d tok=%s "%s"', [Uri, Line, Col, DLTokenKindName(Tok.Kind), Tok.Text]));

  if RequestHoverBundleAsync(Uri, Line, Col,
    procedure(AId: Integer; AStatus: TDLHoverStatus; const AMarkdown, AQName: string;
      const AModel: TDragLintHoverModel; const ACallers: TArray<TDragLintCallerInfo>)
    var
      P: TPoint;
    begin
      case AStatus of
        hvsUnsupported:
          begin
            InvokeHoverPlain(Uri, Line, Col);
            Exit;
          end;
        hvsTimeout:
          begin
            SetDragLintNote(DL_NOTE_HOVER_LATE); { the answer follows; shown then }
            Exit;
          end;
        hvsEmpty:
          begin
            SetDragLintNote(DLEmptyAnswerNote(Tok));
            Exit;
          end;
      end;
      CloseDragLintHover;
      P:= EditorPopupPoint(POPUP_BELOW_CURSOR_PX);
      { The clipboard copy is part of the contract: a popup too transient to
        screenshot can still be pasted back into a bug report. }
      try
        Vcl.Clipbrd.Clipboard.AsText:= LspPaneText(AMarkdown);
      except
        on E: Exception do DLT('hover', 'clipboard update failed: ' + E.Message);
      end;
      SetDragLintNote('');   { the popup is the answer; the note has done its job }
      if AModel.QualifiedName <> '' then
      begin
        DLT('hover', Format('bundle structured qname="%s" params=%d returns=%d callers=%d',
          [AModel.QualifiedName, Length(AModel.Params), Length(AModel.Returns), Length(ACallers)]));
        ShowDragLintHover(AModel, ACallers, P.X, P.Y);
      end
      else
      begin
        { An intrinsic: markdown but no indexed symbol. }
        DLT('hover', Format('bundle string-fallback qname="%s"', [AQName]));
        ShowDragLintHover(ExtractHoverHeader(AMarkdown), StripFirstHeaderLine(AMarkdown), ACallers, P.X, P.Y);
      end;
    end) <> 0 then Exit;

  { Bundle known unsupported (or refused): the plain path. }
  InvokeHoverPlain(Uri, Line, Col);
end; // procedure


{ Insert a chosen completion item at the caret, replacing the identifier prefix
  already typed.

  WHY THIS IS A NAMED PROCEDURE AND NOT THE ONE-LINE LAMBDA IT REPLACED.
  The previous callback was:

      EW := EV.Buffer.CreateUndoableWriter;
      EW.Insert(PAnsiChar(AnsiString(ATxt)));

  An IOTAEditWriter starts at buffer offset ZERO, and nothing here moved it, so
  every accepted completion was written to the TOP OF THE FILE. It raised no
  error: the list closed, nothing appeared at the cursor, and the unit silently
  grew a run of concatenated member names in front of the `unit` keyword. It
  went unnoticed because completion returned an empty list for every variable
  (see the resolver fix), so this callback had never once executed in a real
  edit. Confirmed on 2026-08-18 against a live file whose line 1 had become
  'FLogBuilderFLogBuilder...FInfounit EExtraExceptionInfo;'.

  IOTAEditPosition is caret-relative, so there are no absolute offsets to get
  wrong -- BackspaceDelete removes what was typed, InsertText puts the choice in
  its place and advances the caret. Deleting the prefix is what stops 'Thing' +
  'ThingMethod' from becoming 'ThingThingMethod'; after a bare '.' the prefix is
  empty and the delete is skipped, so one path serves both cases. }
procedure InsertCompletionAtCursor(const AText: string);
var
  ESS      : IOTAEditorServices;
  EV       : IOTAEditView      ;
  EP       : IOTAEditPosition  ;
  Col      : Integer           ;
  Before   : string            ;
  PrefixLen: Integer           ;
begin
  if AText = '' then Exit;
  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then Exit;
  EV:= ESS.TopView;
  if EV = nil then Exit;
  EP:= EV.Position;
  if EP = nil then Exit;

  Col:= EP.Column;

  { Read the line up to the caret to measure what has already been typed.
    Save/Restore because Read ADVANCES the position. }
  Before:= '';
  if Col > 1 then
  begin
    EP.Save;
    try
      EP.MoveBOL;
      Before:= EP.Read(Col - 1);
    finally
      EP.Restore;
    end;
  end;

  PrefixLen:= 0;
  while (PrefixLen < Length(Before)) and
        CharInSet(Before[Length(Before) - PrefixLen], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
    Inc(PrefixLen);

  if PrefixLen > 0 then EP.BackspaceDelete(PrefixLen);
  EP.InsertText(AText);
  EV.Paint;
  DLT('completion', Format('inserted "%s" (replaced %d typed char(s))', [AText, PrefixLen]));
end; // procedure

{ v0.46: ASilent = auto-trigger (typed '.') -- suppress every dialog and only
  pop the list when there are items, with a short timeout so a slow/stuck engine
  never blocks typing. ASilent = False = manual invoke (menu/shortcut), keeps the
  informative dialogs. }
{ True while the active editor's caret is still where a request was asked.
  An async answer for a caret that has since moved (the user kept typing) is
  stale: completion would insert at the wrong place, a signature would describe
  the wrong call. }
function CaretStillAt(const AUri: string; ALine, ACol: Integer): Boolean;
var
  U   : string ;
  L, C: Integer;
begin
  Result:= GetActiveEditorInfo(U, L, C) and SameText(U, AUri) and (L = ALine) and (C = ACol);
end;

procedure DoCompletion(ASilent: Boolean); // dl:ok too-many-exit-points@42bd -- guard clauses of an async reply handler: timeout, moved caret, no items, silent empty list
{ 2026-10-29: ASYNC -- the list pops when the answer arrives, if the caret has
  not moved. The silent '.'-trigger is not even sent while the engine is busy:
  it would only queue behind the request the engine is stuck on. }
var
  Client: TDragLintLspClient;
  Uri   : string            ;
  Line  : Integer           ;
  Col   : Integer           ;
  Params: TJSONObject       ;
begin
  if not GetActiveEditorInfo(Uri, Line, Col) then
  begin
    if not ASilent then IdeShowMessage('drag-lint: No active editor view.');
    Exit;
  end;
  Client:= EnsureLspClient;
  if Client = nil then Exit;
  if Client.IsBusy then
  begin
    SetDragLintNote('drag-lint: engine busy');
    Exit;
  end;

  { v(live-buffer): completion is the path that needs this MOST -- the dot that
    triggers it has by definition just been typed, so on the disk copy it does
    not exist yet and the request comes back empty. }
  SyncLiveBufferToLsp(Uri);
  Params:= MakeTextDocumentPositionParams(Uri, Line, Col);
  try
    Client.RequestAsync('textDocument/completion', Params, (if ASilent then COMPLETION_SILENT_TIMEOUT_MS else LSP_COMMAND_TIMEOUT_MS),
      procedure(AId: Integer; AStatus: TDLLspReplyStatus; AReply: TJSONValue)
      var
        RespObj: TJSONObject;
        Items  : TJSONArray ;
        ResultV: TJSONValue ;
        P      : TPoint     ;
      begin
        if AReply = nil then
        begin
          { late: this runs again with the answer, shown if the caret has not moved }
          if not ASilent then SetDragLintNote('drag-lint: completion' + DL_NOTE_LATE_SUFFIX);
          Exit;
        end;
        if not CaretStillAt(Uri, Line, Col) then
        begin
          DLT('completion', 'answer arrived after the caret moved -- dropped');
          Exit;
        end;
        Items:= nil;
        // Shape 1: top-level array
        // Shape 2: { items:[...] } or { result:{ items:[...] } }
        if AReply is TJSONArray then Items:= AReply as TJSONArray
        else if AReply is TJSONObject then
        begin
          RespObj:= AReply as TJSONObject;
          if not RespObj.TryGetValue<TJSONArray>('items', Items) then
          begin
            if RespObj.TryGetValue<TJSONValue>('result', ResultV) then
            begin
              if ResultV is TJSONArray then Items:= ResultV as TJSONArray
              else if ResultV is TJSONObject then (ResultV as TJSONObject).TryGetValue<TJSONArray>('items', Items);
            end;
          end;
        end;

        if Items = nil then
        begin
          DLT('completion', Format('silent=%s -> NO items array', [BoolToStr(ASilent, True)]));
          if not ASilent then
          begin
            var Answer: string:= AReply.Format(2);
            RunInMessageLoop(procedure begin IdeShowMessage('drag-lint completion:'#13#10 + Answer); end);
          end;
          Exit;
        end;
        DLT('completion', Format('silent=%s -> %d item(s)', [BoolToStr(ASilent, True), Items.Count]));
        { auto-trigger: never pop an empty list. }
        if ASilent and (Items.Count = 0) then Exit;

        P:= EditorPopupPoint(POPUP_BELOW_CURSOR_PX);
        ShowDragLintCompletion(
          Items, P.X, P.Y,
          procedure(const ATxt: string)
          begin
            InsertCompletionAtCursor(ATxt);
          end
        );
      end);
  finally
    Params.Free;
  end;
end; // procedure


procedure InvokeCompletion(Sender: TObject);
begin
  DoCompletion(False);
end;

procedure InvokeCompletionAuto;
begin
  DoCompletion(True);
end;

procedure InvokeSignatureHelp(Sender: TObject);
{ 2026-10-29: ASYNC; shown when the answer arrives, if the caret has not moved. }
var
  Client: TDragLintLspClient;
  Uri   : string            ;
  Line  : Integer           ;
  Col   : Integer           ;
  Params: TJSONObject       ;
begin
  if not GetActiveEditorInfo(Uri, Line, Col) then
  begin
    IdeShowMessage('drag-lint: No active editor view.');
    Exit;
  end;
  Client:= EnsureLspClient;
  if Client = nil then Exit;

  Params:= MakeTextDocumentPositionParams(Uri, Line, Col);
  try
    Client.RequestAsync('textDocument/signatureHelp', Params, LSP_COMMAND_TIMEOUT_MS,
      procedure(AId: Integer; AStatus: TDLLspReplyStatus; AReply: TJSONValue)
      var
        RespObj    : TJSONObject;
        SigsArr    : TJSONArray ;
        ActiveSig  : Integer    ;
        ActiveParam: Integer    ;
        SigObj     : TJSONObject;
        SigLabel   : string     ;
        P          : TPoint     ;
      begin
        if AReply = nil then
        begin
          SetDragLintNote('drag-lint: signature help' + DL_NOTE_LATE_SUFFIX); { answer follows }
          Exit;
        end;
        if not CaretStillAt(Uri, Line, Col) then Exit;
        SigLabel   := '';
        ActiveParam:= 0;

        if AReply is TJSONObject then
        begin
          RespObj:= AReply as TJSONObject;
          ActiveSig:= 0;
          RespObj.TryGetValue<Integer>('activeSignature', ActiveSig  );
          RespObj.TryGetValue<Integer>('activeParameter', ActiveParam);

          if RespObj.TryGetValue<TJSONArray>('signatures', SigsArr) and (SigsArr.Count > 0) then
          begin
            if ActiveSig >= SigsArr.Count then ActiveSig:= 0;
            if SigsArr[ActiveSig] is TJSONObject then
            begin
              SigObj:= SigsArr[ActiveSig] as TJSONObject;
              SigObj.TryGetValue<string>('label', SigLabel);
              { Per-signature activeParameter overrides the top-level one }
              SigObj.TryGetValue<Integer>('activeParameter', ActiveParam);
            end;
          end;
        end;

        if SigLabel = '' then
        begin
          RunInMessageLoop(
            procedure begin IdeShowMessage('drag-lint: no parameters to show -- put the caret between the parentheses of a call.'); end);
          Exit;
        end;

        P:= EditorPopupPoint(POPUP_BELOW_CURSOR_PX);
        ShowDragLintSignature(SigLabel, ActiveParam, P.X, P.Y);
      end);
  finally
    Params.Free;
  end;
end; // procedure


/// <summary>Shows the drag-lint About / status window: versions, connection
/// health, process footprint, which indexes are actually in use, and the
/// actions moved off the Diagnostics submenu.</summary>
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// Menu entry point. Safe to call with no project open.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DragLint.Plugin.AboutForm.ShowAboutDialog, ShowMessage</para>
/// <para>Catches: Exception (dialog: ShowMessage)</para>
/// <seealso cref="DragLint.Plugin.AboutForm.ShowAboutDialog"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeAbout(Sender: TObject);
begin
  { Item 3 of session 27 plugin plan: show the About / status window --
    Versions, Connections, Indexes in use, Configuration and Process, plus the
    diagnostic actions moved off the main menu as buttons.

    MODELESS on purpose: several of those buttons act on the IDE (compile the
    buffer, recover files, import a build log), and a modal window would block
    the very thing the user is trying to inspect while it runs. The window is a
    singleton and rebuilds its content on each show. }
  try
    DragLint.Plugin.AboutForm.ShowAboutDialog;
  except
    on E: Exception do
      IdeShowMessage('drag-lint About: ' + E.Message);
  end;
end; // procedure

procedure InvokeDiagnostics(Sender: TObject);
var
  Client : TDragLintLspClient;
  Uri    : string            ;
  Line   : Integer           ;
  Col    : Integer           ;
  Params : TJSONObject       ;
  TextDoc: TJSONObject       ;
begin
  if not GetActiveEditorInfo(Uri, Line, Col) then
  begin
    IdeShowMessage('drag-lint: No active editor view.');
    Exit;
  end;
  Client:= EnsureLspClient;
  if Client = nil then Exit;

  { textDocument/didSave triggers publishDiagnostics notification }
  Params := TJSONObject.Create;
  TextDoc:= TJSONObject.Create;
  TextDoc.AddPair('uri'         , Uri    );
  Params .AddPair('textDocument', TextDoc);
  try
    Client.Notify('textDocument/didSave', Params);
  finally
    Params.Free;
  end;

  IdeShowMessage( 'drag-lint: diagnostics requested for'#13#10 + Uri + #13#10 + 'Results will appear in the Messages pane.');
end; // procedure

function TriggerDiagnosticsOnSave(const AFile: string): Boolean;
{ v0.42: hook installed into SaveNotifier.GAfterSaveDiagHook. Republishes
  diagnostics for a just-saved .pas by sending textDocument/didSave to the
  RUNNING LSP (the server replies with publishDiagnostics -> HandleNotification
  -> cache -> markers). We never force-start the LSP here -- if it isn't up yet
  we silently skip, so the save path is never blocked by a slow LSP init. }
var
  Params : TJSONObject;
  TextDoc: TJSONObject;
  Uri    : string     ;
begin
  { v1.7: the RESULT is what lets the on-open caller retry. At IDE startup the
    first editor view is activated before the LSP child has finished starting,
    so this returned silently and the file was never asked about again -- which
    is precisely why the gutter stayed empty in a session with no saves. The
    save path ignores the result, exactly as before. }
  Result:= False;
  if GLspClient = nil then Exit;
  if (AFile = '') or not SameText(ExtractFileExt(AFile), '.pas') then Exit;
  { PERF3.1: a read-only library unit (DSDesign.pas, the RTL) gets no request.
    True = "handled", so the first-view caller records it and does not retry. }
  if not IsAnalysableFile(AFile) then Exit(True);
  Uri:= 'file:///' + StringReplace(AFile, '\', '/', [rfReplaceAll]);
  Params := TJSONObject.Create;
  TextDoc:= TJSONObject.Create;
  TextDoc.AddPair('uri'         , Uri    );
  Params .AddPair('textDocument', TextDoc);
  try
    GLspClient.Notify('textDocument/didSave', Params);
    Result:= True;
  finally
    Params.Free;
  end;
end;

const
  CHECK_UNIT_STALL_MS = 90000;
  FORMAT_STALL_MS = 60000;
  IMPORT_LOG_STALL_MS = 60000;
  AST_CHECK_STALL_MS = 30000;
  COPY_DIAG_STALL_MS = 20000;
  EXPORT_STALL_MS = 180000;

var
  { The editor command whose dialog waits on the engine (rename, quick fix, go to
    definition): a newer one supersedes it. Main thread only; lives for the unit. }
  GEditorCommandRun: TCliRunSlot = nil;
{ ---- v0.26: synchronous process helper ---- }

// Spawns ACmdLine with merged stdout+stderr capture (a JSON command: stdout only, see RunCaptureStdout). Returns the process exit
// code, -1 on spawn failure, PROCRUN_TIMED_OUT_EXIT_CODE when ATimeoutMs
// elapsed (the child tree is killed). ATimeoutMs = 0 means no deadline.
// B-19: this was a second copy of ProcRun's read-to-EOF-then-wait loop, so its
// timeout never fired either; it now IS RunCaptureStdout.
function RunAndCaptureStdout(const ACmdLine: string; out AOutput: string; ATimeoutMs: Integer = 60000): Integer;
begin
  Result:= RunCaptureStdout(ACmdLine, AOutput, ATimeoutMs);
end; // function

{ ---- helpers to resolve project db path and active project file ---- }

// Returns the active project file path (.dproj), or '' if not available.
function GetActiveProjectFile: string;
var
  MS        : IOTAModuleServices;
  ProjGroup : IOTAProjectGroup  ;
  ActiveProj: IOTAProject       ;
begin
  Result:= '';
  if not Supports(BorlandIDEServices, IOTAModuleServices, MS) then Exit;
  if MS = nil then Exit;
  ProjGroup:= MS.MainProjectGroup;
  if ProjGroup = nil then Exit;
  ActiveProj:= ProjGroup.ActiveProject;
  if ActiveProj = nil then Exit;
  Result:= ActiveProj.FileName;
end;

// Returns the database path for the active project: same dir as .dproj with
// name <ProjectName>.sqlite.  Falls back to '' when no project is open.
function GetActiveProjectDb: string;
var
  ProjFile: string;
begin
  ProjFile:= GetActiveProjectFile;
  { PLUGINFIX24 (EXPLIDE-A A3): the documented place, DbPathTemplate (<projdir>\_D-RAG\<projname>.sqlite, what resolve-dbs
    names) -- not <projdir>\<projname>.sqlite. Readers still find an old <projname>.sqlite (PickProjectDb). }
  if ProjFile = '' then Result:= ''
  else Result:= PrimaryDbForProject(ProjFile, LoadSettings);
end;

{ v0.47: the active project's platform (Win32/Win64). ghost-check needs it to
  locate the unit's .dcu to delete (to force a recompile). Defaults to Win64. }
function GetActiveProjectPlatform: string;
var
  MS        : IOTAModuleServices;
  ProjGroup : IOTAProjectGroup  ;
  ActiveProj: IOTAProject       ;
begin
  Result:= 'Win64';
  try
    if not Supports(BorlandIDEServices, IOTAModuleServices, MS) then Exit;
    if MS = nil then Exit;
    ProjGroup:= MS.MainProjectGroup;
    if ProjGroup = nil then Exit;
    ActiveProj:= ProjGroup.ActiveProject;
    if ActiveProj = nil then Exit;
    var P: string:= ActiveProj.CurrentPlatform;
    if P <> '' then Result:= P;
  except
  end;
end;

procedure ReindexAfterRefactor(const pWhat: string);
begin
  if EnqueueReindexThenRelint('Reindex after ' + pWhat) then Exit;
  { a project no manifest section names keeps its index in its own folder; any other place may belong to another project }
  var Proj: string:= GetActiveProjectFile;
  var Db: string:= ResolvePrimaryIndexDb;
  if (Proj = '') or not Db.StartsWith(ExtractFilePath(Proj), {IgnoreCase=}True) then Exit;
  var Job: TDragLintJob:= BuildProjectIndexJob(EngineExeOrEmpty, Proj, Db, GetActiveProjectPlatform);
  Job.Title:= 'Reindex after ' + pWhat;
  JobQueue.Enqueue(Job);
end;

{ The rename dialog (modal), then every open file its Apply changed is reloaded -- the dialog never did (1.69.1).
  Its Apply refuses while a file of the dry run has unsaved editor text (1.70). }
procedure RenameDialog(const pQName, pDb, pExe, pBare, pFile, pLibraryDb: string; const pNotice: string);
begin
  var Before: TDiskStamps:= OpenFileStamps([pFile]);
  ShowRefactorDialog(pQName, pDb, pExe, pBare, pFile, pLibraryDb, pNotice, BufferIsModified);
  if ReloadAfterRun(Before).Any then ReindexAfterRefactor('Rename');
end;

/// <summary>Rename Symbol: opens the preview dialog with the symbol under the caret already filled in.</summary>
/// <remarks>The rename verb needs a QUALIFIED name, so the Symbol field gets the
/// `rename_target` from `typeat "file:row:col" --format json` (one bounded
/// spawn). typeat reads the file ON DISK, so an unsaved buffer can answer for
/// another identifier or not at all; then, and whenever the target is not certain,
/// the Symbol field gets the bare IdentifierAtCursor and the dialog says why
/// (DLRenamePrefill). The New name field is pre-filled with the bare identifier.
/// The platform library goes along: Apply refuses without it. Main thread only.</remarks>
procedure RenameAtCaret;
const
  TYPEAT_TIMEOUT_MS = 10000;
var
  Uri      : string ;
  Line     : Integer;
  Col      : Integer;
  ProjDb   : string ;
  LibraryDb: string ;
  ExePath  : string ;
  Bare     : string ;
  FileName : string ;
  ESS      : IOTAEditorServices;
begin
  if not GetActiveEditorInfo(Uri, Line, Col) then
  begin
    IdeShowMessage('drag-lint: no active editor view');
    Exit;
  end;

  { Resolve project DB, library DB and exe path }
  ProjDb:= ResolvePrimaryIndexDb;
  LibraryDb:= DLLibraryDb;
  if not FileExists(LibraryDb) then LibraryDb:= '';
  ExePath:= DLExe64;

  Bare:= IdentifierAtCursor;
  FileName:= '';
  if Supports(BorlandIDEServices, IOTAEditorServices, ESS) and (ESS.TopView <> nil) and (ESS.TopView.Buffer <> nil) then
    FileName:= ESS.TopView.Buffer.FileName;
  if (ProjDb = '') or (FileName = '') then
  begin
    RenameDialog(Bare, ProjDb, ExePath, Bare, FileName, LibraryDb, '');
    Exit;
  end;

  { Ask which symbol is under the caret (typeat, 1-based row/col as
    InvokeTypeAtCursor passes them). typeat exits 1 when hover has no answer
    either; its JSON still says why, so the exit code is not asked.
    IDE-MAINTHREAD-CLI: off the main thread; the dialog opens when typeat answers. }
  GEditorCommandRun.Start(Format('"%s" %s', [ExePath, TypeAtCmdTail(FileName, Line + 1, Col + 1, ProjDb, LibraryDb, 'json')]), TYPEAT_TIMEOUT_MS,
    procedure(AExitCode: Integer; const AOutput: string)
    var
      QName : string;
      Notice: string;
    begin
      QName:= DLRenamePrefill(AOutput, Bare, Notice);
      RenameDialog(QName, ProjDb, ExePath, Bare, FileName, LibraryDb, Notice);
    end);
end; // procedure

/// <summary>Menu handler for Rename Symbol: RenameAtCaret, once no index job is open (IDECLOSE29: a second rename a few
/// seconds after an Apply met the index of before that Apply).</summary>
/// <param name="Sender">Menu item (unused).</param>
procedure InvokeRename(Sender: TObject);
begin
  WhenIndexReady('Rename Symbol',
    function: Boolean
    begin
      Result:= JobQueue.IndexJobOpen;
    end,
    procedure(pNote: string)
    begin
      SetDragLintNote(pNote);
    end,
    procedure
    begin
      RenameAtCaret;
    end);
end;

procedure InvokeFormatYadf(Sender: TObject);
var
  ESS     : IOTAEditorServices;
  EditView: IOTAEditView      ;
  FilePath: string            ;
  ExePath : string            ;
  CmdLine : string            ;
begin
  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then
  begin
    IdeShowMessage('drag-lint: no editor services available');
    Exit;
  end;
  EditView:= ESS.TopView;
  if EditView = nil then
  begin
    IdeShowMessage('drag-lint: no active editor view');
    Exit;
  end;
  FilePath:= EditView.Buffer.FileName;
  if FilePath = '' then
  begin
    IdeShowMessage('drag-lint: active buffer has no file name');
    Exit;
  end;
  if not IsPascalSource(FilePath) then { a form shown as text, a project file: YADF would join its lines }
  begin
    IdeShowMessage('drag-lint: ' + ExtractFileName(FilePath) + ' is no Pascal source. Open the unit in the editor to format it.');
    Exit;
  end;

  { Resolve drag-lint.exe }
  ExePath:= DLExe64;

  { No auto-save: YADF rewrites the file on disk, so unsaved changes would be lost or would overwrite its result. }
  if BufferIsModified(FilePath) then
  begin
    IdeShowMessage('drag-lint: ' + ExtractFileName(FilePath) + ' has unsaved changes -- save it first.');
    Exit;
  end;
  var Before: TDiskStamps:= OpenFileStamps([FilePath]);
  CmdLine:= Format('"%s" format "%s"', [ExePath, FilePath]);
  { IDE-MAINTHREAD-CLI: formatting a large unit took seconds with the IDE frozen. }
  RunCliAsync(CmdLine,
    procedure(ExitCode: Integer; const Output: string)
    begin
      ReloadAfterRun(Before);
      if ExitCode = -1 then
      begin
        IdeShowMessage( 'drag-lint: failed to spawn format command.'#13#10 + 'Ensure drag-lint.exe is on PATH or next to the BPL.');
        Exit;
      end;
      if ExitCode = 2 then
      begin
        IdeShowMessage( 'drag-lint: the format command rejected its arguments (usage error, exit 2).'#13#10 + Trim(Output));
        Exit;
      end;

      IdeShowMessage( Format('drag-lint Format with YADF:'#13#10 + '%s', [Trim(Output)]));
    end, FORMAT_STALL_MS);
end; // procedure

/// <summary>The active project's `.pas` members that exist on disk.</summary>
/// <param name="AUnits">Absolute paths, project-member order; [] when False.</param>
/// <returns>False when there is no active project or it has no .pas member.</returns>
/// <remarks>Project MEMBERS, not the project folder: a loose unit sitting beside
/// the .dproj is deliberately not reformatted, because nothing in the project
/// compiles it and the user may be keeping it as scratch.</remarks>
function ActiveProjectUnits(out AUnits: TArray<string>): Boolean;
var
  MS  : IOTAModuleServices;
  PG  : IOTAProjectGroup  ;
  Proj: IOTAProject       ;
  i   : Integer           ;
  FN  : string            ;
  L   : TList<string>     ;
begin
  Result:= False;
  SetLength(AUnits, 0);
  if not Supports(BorlandIDEServices, IOTAModuleServices, MS) then Exit;
  if MS = nil then Exit;
  PG:= MS.MainProjectGroup;
  if PG = nil then Exit;
  Proj:= PG.ActiveProject;
  if Proj = nil then Exit;

  L:= TList<string>.Create;
  try
    for i:= 0 to Proj.GetModuleCount - 1 do
    begin
      FN:= Proj.GetModule(i).FileName;
      if FN = '' then Continue;
      if not SameText(ExtractFileExt(FN), '.pas') then Continue;
      { Absolute form: UnsavedProjectUnits matches these against IOTASourceEditor
        FileNames by string, so a member returned relative would silently fail to
        match its own open editor -- and a dirty unit would be reported clean,
        which is the one failure this guard must not have. }
      try FN:= TPath.GetFullPath(FN); except Continue; end;
      if not FileExists(FN) then Continue;   // a member that was deleted on disk
      L.Add(FN);
    end;
    AUnits:= L.ToArray;
    Result:= Length(AUnits) > 0;
  finally
    L.Free;
  end;
end; // function

/// <summary>Which of AUnits have an open editor buffer that differs from
/// disk -- i.e. unsaved edits YADF would silently overwrite.</summary>
/// <param name="AUnits">Candidate paths (the project's members).</param>
/// <returns>The subset with unsaved changes, in AUnits order. [] when all clean.</returns>
/// <remarks>The test is a BYTE DIFF against the file on disk, not an IOTAModule
/// Modified flag -- that flag is not exposed on this OTA interface version. The
/// same technique, and the same reason, as CollectUnsavedOverlays above.</remarks>
/// <remarks>A member with no open editor cannot be dirty, so it is clean by
/// construction and never appears here.</remarks>
function UnsavedProjectUnits(const AUnits: TArray<string>): TArray<string>;
var
  MS       : IOTAModuleServices     ;
  M, FE    : Integer                ;
  Modu     : IOTAModule             ;
  Src      : IOTASourceEditor       ;
  Path     : string                 ;
  BufText  : string                 ;
  DiskBytes: TBytes                 ;
  Members  : TDictionary<string, Boolean>;
  Dirty    : TList<string>          ;
  U        : string                 ;
begin
  SetLength(Result, 0);
  if Length(AUnits) = 0 then Exit;
  if not Supports(BorlandIDEServices, IOTAModuleServices, MS) then Exit;
  if MS = nil then Exit;

  Members:= TDictionary<string, Boolean>.Create;
  Dirty  := TList<string>.Create;
  try
    for U in AUnits do Members.AddOrSetValue(LowerCase(U), False);

    for M:= 0 to MS.ModuleCount - 1 do
    begin
      Modu:= MS.Modules[M];
      if Modu = nil then Continue;
      for FE:= 0 to Modu.GetModuleFileCount - 1 do
      begin
        if not Supports(Modu.GetModuleFileEditor(FE), IOTASourceEditor, Src) then Continue;
        Path:= Src.FileName;
        if Path = '' then Continue;
        try Path:= TPath.GetFullPath(Path); except Continue; end;  // match ActiveProjectUnits' form
        if not Members.ContainsKey(LowerCase(Path)) then Continue;
        BufText:= ReadSourceEditorText(Src);
        if BufText = '' then Continue;          // unreadable buffer -- assume clean
        try DiskBytes:= TSourceFile.ReadAllBytes(Path); except SetLength(DiskBytes, 0); end;  // dl:ok bare-except@d2ce -- REVIEWED 2026-12-25 LOCK27: without the bytes on disk the buffer counts as changed
        if TSourcePage.IsSaved(BufText, DiskBytes, Path) then Continue;
        Members[LowerCase(Path)]:= True;
      end;
    end;

    { Report in AUnits order, so the message reads in project order rather than
      in whatever order the IDE happens to hold its open modules. }
    for U in AUnits do
      if Members[LowerCase(U)] then Dirty.Add(U);
    Result:= Dirty.ToArray;
  finally
    Dirty.Free;
    Members.Free;
  end;
end; // function

{ Format EVERY .pas member of the active project with YADF.

  WHY THIS REFUSES TO RUN ON UNSAVED WORK, rather than saving for the user:
  `drag-lint format` rewrites the file ON DISK, and the IDE then reloads it. An
  editor buffer holding unsaved edits would be silently discarded on that reload
  -- so a SaveAll here would quietly commit edits the user never chose to commit,
  and NOT saving would destroy them. Neither is ours to decide across a whole
  project, so the command stops and names the units. (The single-file
  InvokeFormatYadf has the same hazard and merely documents it; whole-project
  scope makes the same silent loss far larger, hence the hard stop.)

  Formatting shifts every line number in the project, so the index is stale the
  moment this finishes -- the batch therefore re-indexes at the end, for the same
  reason InvokeAutoDocumentProject's third step does, and into the DB the LSP
  actually reads. }
procedure InvokeFormatProjectYadf(Sender: TObject);
var
  Proj   : string          ;
  Db     : string          ;
  Units  : TArray<string>  ;
  Unsaved: TArray<string>  ;
  Bat    : string          ;
  BatPath: string          ;
  OutPath: string          ;
  Msg    : string          ;
  i      : Integer         ;
  Shown  : Integer         ;
const
  MAX_LISTED = 15;   // a 300-unit project must not produce an unreadable dialog
begin
  Proj:= GetActiveProjectFile;
  if Proj = '' then
  begin
    IdeShowMessage('drag-lint: no active project.');
    Exit;
  end;

  if not ActiveProjectUnits(Units) then
  begin
    IdeShowMessage('drag-lint: the active project has no .pas members to format.');
    Exit;
  end;

  Unsaved:= UnsavedProjectUnits(Units);
  if Length(Unsaved) > 0 then
  begin
    Shown:= Length(Unsaved);
    if Shown > MAX_LISTED then Shown:= MAX_LISTED;
    Msg:= Format('drag-lint: %d project unit(s) have unsaved changes.'#13#10#13#10 +
                 'YADF rewrites files on disk, so those edits would be lost when ' +
                 'the IDE reloads them.'#13#10#13#10 +
                 'Save these first, then run this command again:'#13#10#13#10,
                 [Length(Unsaved)]);
    for i:= 0 to Shown - 1 do
      Msg:= Msg + '    ' + ExtractFileName(Unsaved[i]) + #13#10;
    if Length(Unsaved) > Shown then
      Msg:= Msg + Format('    ... and %d more'#13#10, [Length(Unsaved) - Shown]);
    IdeShowMessage(Msg);
    Exit;
  end;

  if IdeMessageDlg(Format('Format all %d unit(s) of %s with YADF?'#13#10#13#10 +
                       'Every file is rewritten in place. The project index is ' +
                       'refreshed afterwards.',
                       [Length(Units), ExtractFileName(Proj)]),
                mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;

  Db:= ResolvePrimaryIndexDb;
  { One `format` per unit: the verb takes a single <file> (verified -- handing it
    a directory answers 'File not found', exit 2). Deliberately NO '|| exit /b 1'
    between the format lines: one unit YADF cannot parse must not abandon the
    remaining units half-formatted. The trailing reindex is separate and always
    runs, so the index matches whatever ended up on disk. }
  if not DLEngineFound(DLExe64) then Exit;
  Bat:= '@echo off'#13#10;
  for var Item in Units do
    Bat:= Bat + Format('"%s" format "%s"'#13#10, [DLExe64, Item]);
  if Db <> '' then
    Bat:= Bat + BuildProjectIndexCmdLine(DLExe64, Proj, Db, GetActiveProjectPlatform) + sLineBreak;

  BatPath:= TPath.Combine(TPath.GetTempPath, 'drag-lint-yadf-project.bat');
  try TFile.WriteAllText(BatPath, Bat, TEncoding.ANSI); except end;
  OutPath:= TPath.Combine(TPath.GetTempPath, 'drag-lint-yadf-project.txt');

  DLT('menu', Format('enqueue(yadf-project): %d unit(s) -> %s', [Length(Units), BatPath]));

  var FJob: TDragLintJob:= TDragLintJob.Create;
  FJob.Kind       := jkReindex;   { same queue slot as reindex -- it ends in one }
  FJob.Title      := Format('YADF %s (%d units)', [ChangeFileExt(ExtractFileName(Proj), ''), Length(Units)]);
  FJob.CoalesceKey:= 'yadfproject:' + LowerCase(Proj);
  FJob.CmdLine    := Format('cmd.exe /c "%s"', [BatPath]);
  FJob.TimeoutMs  := 600000;
  var Before: TDiskStamps:= OpenFileStamps;
  FJob.OnPreRun   :=
    procedure
    begin
      { The trailing index needs the exclusive WAL lock; a live LSP connection
        blocks it. Same precondition as InvokeReindexProject. }
      if GLspClient <> nil then
      begin
        GLspClient.Stop;
        FreeAndNil(GLspClient);
      end;
    end;
  FJob.OnDone     :=
    procedure(AExit: Integer; AOut: string)
    var S: string;
    begin
      ReloadAfterRun(Before);
      S:= AOut;
      if Trim(S) = '' then S:= '(no output)';
      try TFile.WriteAllText(OutPath, S); except end;
      DLOpenInEditor(OutPath);
    end;
  JobQueue.Enqueue(FJob);
end; // procedure

// Broadcasts textDocument/didSave for every .pas file mentioned in AOutput
// (lines of the form  "path.pas(N,...)" -- same format as dcc64/msbuild output).
// This makes the LSP server re-publish diagnostics for the affected files.
procedure BroadcastDidSaveForAffectedFiles(const AOutput: string);
var
  Client  : TDragLintLspClient;
  Lines   : TStringList       ;
  Line    : string            ;
  FilePath: string            ;
  Uri     : string            ;
  P       : Integer           ;
  Params  : TJSONObject       ;
  TextDoc : TJSONObject       ;
begin
  Client:= EnsureLspClient;
  if Client = nil then Exit;

  Lines:= TStringList.Create;
  try
    Lines.Text:= AOutput;
    for Line in Lines do
    begin
      // Lines look like:  C:\path\File.pas(N) Warning: ...
      P:= Pos('.pas(', LowerCase(Line));
      if P <= 0 then P:= Pos('.dpr(', LowerCase(Line));
      if P <= 0 then Continue;
      FilePath:= Copy(Line, 1, P + 3); // up to and including '.pas' or '.dpr'
      if not FileExists(FilePath) then Continue;
      Uri:= 'file:///' + StringReplace(FilePath, '\', '/', [rfReplaceAll]);
      Params := TJSONObject.Create;
      TextDoc:= TJSONObject.Create;
      TextDoc.AddPair('uri'         , Uri    );
      Params .AddPair('textDocument', TextDoc);
      try
        Client.Notify('textDocument/didSave', Params);
      finally
        Params.Free;
      end;
    end; // for
  finally
    Lines.Free;
  end; // try
end; // procedure

{ ---- v0.26 menu actions ---- }

{ Read an int field that may arrive as a JSON number or a quoted string. }
function JsonIntField(AObj: TJSONObject; const AName: string): Integer;
var
  S: string;
begin
  if AObj.TryGetValue<Integer>(AName, Result) then Exit;
  if AObj.TryGetValue<string>(AName, S) then Exit(StrToIntDef(S, 0));
  Result:= 0;
end;

{ Force the active edit view to repaint so gutter diagnostic marks appear now;
  the dock's Diagnostics tab auto-refreshes on its own watch timer. }
procedure RepaintActiveView;
begin
  { v0.47: robust gutter repaint (via the edit-window form handle + RDW_ALLCHILDREN)
    lives in EditViewNotifier.ForceGutterRepaint. }
  ForceGutterRepaint;
end;

{ Parse compile-check --format json output and REPLACE the compiler overlay.
  Thread-safe (the DiagnosticCache has its own lock) -- safe to call from a
  background thread. Returns False if the output held no parseable JSON array. }
{ APushOverlay: when True, the parsed compiler findings are pushed into the
  DiagnosticCache compiler overlay (FCompilerByFile). Pass True ONLY for the
  ghost-check / UNSAVED-buffer path, which has no LSP publishDiagnostics for the
  in-memory content -- the overlay is its only way onto the gutter. Pass False
  for SAVED-file compiles (compile-on-save, Compile & Diagnose): the LSP already
  merges compiler_findings from the DB into its publishDiagnostics for saved
  files (refresh-findings keeps that DB fresh), so also pushing the overlay
  DOUBLE-COUNTS the same findings -- GetForFile concatenates FByFile + the
  overlay without dedup, so the count briefly balloons (e.g. 197) then settles
  as the overlay clears: the visible flicker. Counting still returns via
  nErr/nWarn/nHint regardless of APushOverlay. }
function ParseAndPushCompileOutput(const AOutput: string; out nErr, nWarn, nHint: Integer; APushOverlay: Boolean = True): Boolean;
var
  JSON    : string                                         ;
  FilePath: string                                         ;
  Sev     : string                                         ;
  P1      : Integer                                        ;
  P2      : Integer                                        ;
  K       : Integer                                        ;
  LineNo  : Integer                                        ;
  ColNo   : Integer                                        ;
  JV      : TJSONValue                                     ;
  JArr    : TJSONArray                                     ;
  JItem   : TJSONObject                                    ;
  ByFile  : TDictionary<string, TList<TDragLintDiagnostic>>;
  Pair    : TPair<string, TList<TDragLintDiagnostic>>      ;
  L       : TList<TDragLintDiagnostic>                     ;
  D       : TDragLintDiagnostic                            ;
begin
  nErr:= 0;
  nWarn:= 0;
  nHint:= 0;
  Result:= False;
  P1:= Pos('[', AOutput);
  P2:= 0;
  for K:= Length(AOutput) downto 1 do
    if AOutput[K] = ']' then
    begin
      P2:= K;
      Break;
    end;
  if (P1 = 0) or (P2 < P1) then Exit;
  JSON:= Copy(AOutput, P1, P2 - P1 + 1);

  ByFile:= TDictionary<string, TList<TDragLintDiagnostic>>.Create;
  try
    JV:= TJSONObject.ParseJSONValue(JSON);
    try
      if JV is TJSONArray then
      begin
        JArr:= JV as TJSONArray;
        for K:= 0 to JArr.Count - 1 do
        begin
          if (JArr[K] is not TJSONObject) then Continue;
          JItem:= JArr[K] as TJSONObject;

          FilePath:= '';
          JItem.TryGetValue<string>('file', FilePath);
          if FilePath = '' then Continue;

          LineNo:= JsonIntField(JItem, 'line');
          ColNo := JsonIntField(JItem, 'col' );
          Sev:= '';
          JItem.TryGetValue<string>('severity', Sev);

          D:= Default(TDragLintDiagnostic);
          D.Line    := LineNo - 1;
          if D.Line     < 0 then D.Line    := 0;
          D.StartCol:= ColNo  - 1;
          if D.StartCol < 0 then D.StartCol:= 0;
          D.EndCol:= D.StartCol + 1;
          D.Source:= 'compiler';
          JItem.TryGetValue<string>('code'   , D.Code   );
          JItem.TryGetValue<string>('message', D.Message);

          if SameText(Sev, 'Error') or SameText(Sev, 'Fatal') then
          begin
            D.Severity:= dlsError;
            Inc(nErr);
          end
          else if SameText(Sev, 'Warning') then
          begin
            D.Severity:= dlsWarning;
            Inc(nWarn);
          end
          else if SameText(Sev, 'Hint') then
          begin
            D.Severity:= dlsHint;
            Inc(nHint);
          end
          else D.Severity:= dlsInfo;

          if not ByFile.TryGetValue(FilePath, L) then
          begin
            L:= TList<TDragLintDiagnostic>.Create;
            ByFile.Add(FilePath, L);
          end;
          L.Add(D);
        end; // for
      end; // if
    finally
      JV.Free;
    end; // try

    { Per-file replace ONLY the files THIS compile reported on -- NOT a global
      wipe. The old ClearAllCompilerFindings cleared every file's overlay, so an
      INCREMENTAL compile (which recompiles only changed units and emits nothing
      for clean/untouched units) erased the findings of units it never looked at
      -- e.g. a full-sweep-populated H2219 on a clean uMain vanished on the next
      unrelated save. refresh-findings owns the persistent per-unit DB (clear +
      insert scoped to stale units); here we only refresh the overlay for the
      units actually in this compile's output, leaving every other unit's overlay
      intact. SetCompilerFindings replaces per file (empty -> remove), so a file
      that recompiled clean and reported nothing is not in ByFile and keeps its
      prior overlay until the DB-backed LSP path or the next sweep refreshes it. }
    if APushOverlay then
    begin
      { A build that reported ZERO errors proves no unit has a compile error --
        the one fact the per-file loop below cannot deliver, because
        SetCompilerFindings is only called for files that PRODUCED findings. A
        file that was broken, then fixed, then recompiled clean is simply absent
        from ByFile and would keep its stale error for the rest of the session.
        Reported 2026-08-19: a mistyped uses entry left "Unit
        'System.Actitimerons' not found. [F2613]" in the list long after the name
        was corrected back to System.Actions.

        Errors only. An incremental build says nothing about units it skipped as
        up to date, so dropping their warnings would erase findings that nothing
        has disproved -- which is what the per-file comment below protects. }
      if nErr = 0 then Cache.DropCompilerErrors;
      for Pair in ByFile do Cache.SetCompilerFindings(Pair.Key, Pair.Value.ToArray);
    end;
    Result:= True;
  finally
    for L in ByFile.Values do L.Free;
    ByFile.Free;
  end; // try
end; // function

var { v0.47: ONE guard shared by Compile&Diagnose, compile-on-save AND ghost-check.
    They all compile the SAME project, so they are mutually exclusive. ghost-check
    compiles the unsaved buffers from a shadow folder; the plugin never passes
    --in-place, so the real .pas is not written. }
  GProjectBuildBusy: Integer = 0;

  { Task 6 auto-refresh: single-flight guard for the Full Compile Sweep. Separate
    from GProjectBuildBusy -- the sweep spawns `drag-lint refresh-findings`, which
    runs its OWN out-of-process msbuild (not the plugin's compile-check), so the
    two guards protect different resources and a sweep may legitimately run while
    a compile-check has already released GProjectBuildBusy. Prevents two full
    sweeps from stomping the same project DB at once. }
  GSweepBusy: Integer = 0;

  /// <summary>Compiles AProjFile OUT-OF-PROCESS on a background thread (the real
  /// msbuild incremental compile) and pushes compiler findings -- including
  /// semantic errors like E2003 that the tree-sitter lint cannot see -- into the
  /// Diagnostics pane's compiler overlay. Never blocks the IDE (cannot freeze it
  /// like in-process Error Insight). When AInteractive, shows a completion dialog;
  /// the on-save trigger runs silently. Single-flight: a second call while one is
  /// running is ignored.</summary>
procedure RunCompileDiagnoseAsync(const AProjFile: string; AInteractive: Boolean);
var
  ExePath: string;
begin
  if AProjFile = '' then
  begin
    if AInteractive then IdeShowMessage('drag-lint Compile & Diagnose: no active project found.');
    Exit;
  end;
  if AtomicCmpExchange(GProjectBuildBusy, 1, 0) <> 0 then
  begin
    if AInteractive then IdeShowMessage('drag-lint: a compile is already running -- please wait.');
    Exit;
  end;
  ExePath:= DLExe64;

  CreateOwnedAnonymousThread(
    procedure var CmdLine, Output: string; ExitCode, NErr, NWarn,
    NHint: Integer; Parsed: Boolean; begin NErr:= 0; NWarn:= 0; nHint:= 0; Parsed:= False; try CmdLine:= Format('"%s" compile-check "%s" --format json', [ExePath,  // dl:ok multiple-statements-per-line@a0e7 -- legacy dense one-liner; only touched by the local-var-casing rename, reformatting it is outside this lint cleanup
            AProjFile]); DebugLog('CompileDiagnose(async): START '
      + CmdLine); ExitCode:= RunAndCaptureStdout(CmdLine, Output, 600000); DebugLog(Format('CompileDiagnose(async): exit=%d outLen=%d', [ExitCode,
              Length(Output)])); if ExitCode <> 2 then Parsed:= ParseAndPushCompileOutput(Output, NErr, NWarn, NHint, {APushOverlay=}False); DebugLog(Format('CompileDiagnose(async): parsed=%s E=%d W=%d H=%d', [BoolToStr(Parsed,  // dl:ok multiple-statements-per-line@3053 -- legacy dense one-liner; only touched by the local-var-casing rename, reformatting it is outside this lint cleanup
                True), NErr, NWarn, NHint])); except on E: Exception do DebugLog('CompileDiagnose(async): EXC '
      + E.Message); end; RunInMessageLoopFromThread(procedure begin try RepaintActiveView; except end; { v0.48: tell the dock watch timer to jump to the Diagnostics section. } if Parsed then DragLint.Plugin.StructureForm.GScrollStructureToDiagPending:= True; if AInteractive then begin if Parsed then IdeShowMessage(Format( 'drag-lint Compile & Diagnose complete.'#13#10  // dl:ok empty-except@436c, multiple-statements-per-line@436c -- REVIEWED 2026-12-23 IDETHEME25: only ShowMessage became IdeShowMessage; legacy collapsed line (pre-1.63); a queued repaint / temp delete must never raise into the IDE main-thread queue; SHUT2 only renamed Queue to QueueOwned
      + '%d error(s), %d warning(s), %d hint(s).'#13#10 + 'See the drag-lint Diagnostics pane.', [NErr, NWarn,
                  NHint])) else IdeShowMessage('drag-lint Compile & Diagnose: no parseable compiler '
      + 'output (build-configuration or msbuild error).'); end; end); AtomicExchange(GProjectBuildBusy, 0); end
  ).Start;
end; // procedure

/// <summary><!-- drag-lint:auto sum -->v0.26: compiler diagnostics</summary>
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DragLint.Plugin.Editor.GetActiveProjectFile, DragLint.Plugin.Editor.RunCompileDiagnoseAsync</para>
/// <seealso cref="DragLint.Plugin.Editor.GetActiveProjectFile"/>
/// <seealso cref="DragLint.Plugin.Editor.RunCompileDiagnoseAsync"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeCompileDiagnose(Sender: TObject);
begin
  RunCompileDiagnoseAsync(GetActiveProjectFile, True);
end;

{ v0.48: silent plain compile of a SPECIFIC project (used by the project-open
  notifier for the startup compile -- at startup nothing is unsaved, so a plain
  compile of the saved project surfaces the initial compiler errors). }
procedure TriggerProjectCompile(const AProjFile: string);
begin
  RunCompileDiagnoseAsync(AProjFile, False);
end;

{ Task 6 fix: the DB a wizard command WRITES must be the same PRIMARY DB the LSP
  READS -- otherwise the command refreshes a DB the IDE never displays from. The
  LSP resolves its active DBs via ResolveActiveIndexDbs (manifest-first: an
  ORM3-root manifest DB shadows a stale per-project <projname>.sqlite), and its
  Result[0] is the primary writable DB. So resolve the write target the identical
  way; fall back to GetActiveProjectDb only if the resolver yields nothing (no
  manifest, no indexed DB). Using GetActiveProjectDb directly (the old behaviour)
  wrote <projdir>\<projname>.sqlite, which for a manifest-covered file is exactly
  the DB the LSP deliberately ignores -- so the work never appeared.

  RENAMED from ResolveRefreshFindingsDb on 2026-08-03. It was never specific to
  refresh-findings, and the misleading name is why InvokeReindexProject kept
  calling GetActiveProjectDb instead: on C:\Projects\DataCopy the Reindex Project
  menu item spent over an hour building DataCopy.sqlite while the LSP and the
  graph viewer were both querying DataCopy\drag-lint.sqlite, so the reindex could
  not have changed a single answer the IDE gave. Same defect as Task 6, different
  call site. Anything that writes an index from the wizard must call THIS. }
function ResolvePrimaryIndexDb: string;
var
  DbList: string;
  Dir   : string;
begin
  Result:= '';
  { B2 -- THE WRITE TARGET MAY NOT EXIST YET. That is the entire point of a
    reindex, and it is why asking ResolveActiveIndexDbs was not enough.

    That function gates its manifest branch on TFile.Exists(ManifestDb), which is
    correct for a READER -- a consumer must not be pointed at a DB that is not
    there -- but self-defeating for the WRITER. A manifest section whose DB has
    never been built fails the existence test, so the resolver falls through to
    the per-.dproj convention and the reindex creates <projdir>\drag-lint.sqlite
    instead. The manifest DB then still does not exist, so the next reindex makes
    the same choice: the section can sit in drag-lint.json indefinitely and
    nothing ever builds it. Measured on DataCopy -- its section had been in the
    manifest since 6e66279 and C:\Projects\.drag-lint\DataCopy.sqlite did not
    exist at all, while the IDE happily maintained a project-local DB holding 17
    files that were gone from disk. One `index --all --only DataCopy` built the
    real one in 4.1s, so nothing about the section was ever malformed.

    So the writer asks the MANIFEST directly and accepts a path that is not there
    yet. ManifestDbForFile does no existence check of its own -- it answers "which
    section covers this file", which is exactly the question a writer wants. Only
    when no section covers the file does this fall back to the reader's answer and
    then to the per-project convention, so a project outside the manifest behaves
    exactly as before.

    The manifest's outDir may be missing too, on a first ever build. Create it
    here rather than letting the engine fail on a path it was told to write. }
  try
    { v(project-scoped): ACTIVE PROJECT first. This function's whole contract is
      "the DB a wizard command WRITES is the DB the LSP READS", and the read side
      (DbResolver.ResolveActiveIndexDbs) now prefers the active project's section.
      Asking editor-file-first here would break that invariant for exactly the
      folders that motivated the change -- a .pas in ORM3\PACKAGE folder-matches
      ORM3-Interfaces whichever project is active, so auto-document and lint-all
      would write to one index while hover read from another.

      Falls back to the file/folder route unchanged when no project is active or
      none owns it unambiguously. }
    var WDb: string:= '';
    var WClaimants: TArray<string>:= nil;
    if ManifestDbForProject(GetActiveProjectFile, WDb, WClaimants) = pdmUnique then Result:= WDb
    else
    begin
      Result:= ManifestDbForFile(GetActiveEditorFilePath);
      if Result = '' then Result:= ManifestDbForFile(GetActiveProjectFile);
    end;
  except
    Result:= '';
  end;
  if Result <> '' then
  begin
    Dir:= ExtractFilePath(Result);
    if (Dir <> '') and (not DirectoryExists(Dir)) then ForceDirectories(Dir);
    Exit;
  end;

  { No manifest section covers this file -- resolve exactly as the readers do, so
    a wizard command still writes the DB the LSP displays from. }
  try
    for DbList in ResolveActiveIndexDbs(LoadSettings) do
    begin
      Result:= DbList;
      Break;
    end;
  except
    Result:= '';
  end;
  if Result = '' then Result:= GetActiveProjectDb;
end;

{ Task 6 (fresh compiler findings): fire-and-forget spawn of the
  refresh-findings CLI verb, which recompiles STALE units (or ALL units when
  AFull) and refreshes the persistent compiler_findings table in the project
  DB (freshness-tracked via files.last_compiled_unix). This is a SEPARATE,
  non-blocking spawn ADDED ALONGSIDE the existing compile-check path above --
  it does not replace it. compile-check publishes findings to the live
  Diagnostics pane for the CURRENT save; refresh-findings keeps the on-disk
  DB fresh (including clean units) for any tool/query that reads
  compiler_findings later. Uses the same detached CreateProcessW pattern as
  InvokeLintBuffer (no wait, no captured output -- unlike RunAndCaptureStdout,
  which blocks). Silently no-ops if no project/db is resolvable. }
{ v(SESSION 74): ENQUEUED, not spawned -- and the RENAME is deliberate, because
  the old name is what made the defect hard to see. Every sibling heavy path
  (yadfproject:, autodoc:, reindex:, lint-all:) already went through the R2 job
  queue; this one alone called CreateProcessW inline, so it had no job, hence no
  CoalesceKey, hence nothing that COULD coalesce. A reader auditing "do we
  coalesce refresh sweeps?" would look for a bad key and find no key at all.

  WHAT THE BYPASS COST, measured from a live session and recorded at the
  idle-tick call site below: 32 detached spawns, ~20 of them inside 9 seconds.
  refresh-findings RECOMPILES UNITS, so each one is real CPU, not a cheap probe.
  The LSP happened to start into that load and its `initialize` took 101 s
  against a 45 s client timeout -- surfacing to the user as "LSP initialize
  handshake failed", a message about a handshake that had in fact SUCCEEDED.

  Gating that call site on the ghost-check latch (2026-08-17) reduced the rate
  but could not fix the shape: nothing stopped two refreshes overlapping on the
  same DB, and nothing stopped one colliding with a reindex or lint-all holding
  the WAL lock. Going through the queue fixes both at once -- the queue
  serialises against those siblings, and CoalesceKey collapses a burst of saves
  into ONE pending sweep per database.

  Call from the MAIN thread (TDragLintJobQueue.Enqueue requires it). Both call
  sites qualify: the SaveNotifier compile hook and the IDE idle tick. }
procedure EnqueueRefreshFindings(const AProj, ADb: string; AFull: Boolean);
var
  CmdLine: string;
  DbName : string;
  Job    : TDragLintJob;
begin
  if (AProj = '') or (ADb = '') then
  begin
    DebugLog(Format('EnqueueRefreshFindings: SKIP (proj="%s" db="%s")', [AProj, ADb]));
    Exit;
  end;
  CmdLine:= Format('"%s" refresh-findings --project "%s" --db "%s"%s',
    [DLExe64, AProj, ADb, IfThen(AFull, ' --full', '')]);
  { Task 6 fix: log it so it is VISIBLE in the plugin log which DB the sweep
    targets (previously invisible -- a wrong-DB sweep looked like no sweep). }
  DebugLog('EnqueueRefreshFindings: ' + CmdLine);
  DbName:= ExtractFileName(ADb);
  { Into the TELEMETRY log as well, not only the plugin log, so it lands on the
    SAME timeline as the cache writes. The wording is part of the fix: this line
    used to read "SPAWN (detached, not awaited)", which was true and was exactly
    the behaviour being removed. A log that still said SPAWN would hide the
    change from the next person reading these two timelines together. }
  DLT('refresh', Format('ENQUEUE (queued, coalesced) full=%s db=%s proj=%s',
    [BoolToStr(AFull, True), DbName, ExtractFileName(AProj)]));

  Job:= TDragLintJob.Create;
  Job.Kind       := jkGeneric;
  Job.Title      := 'Refresh Findings ' + ChangeFileExt(ExtractFileName(AProj), '');
  { THE COALESCE KEY IS PER-DATABASE, not per-project and not per-file. The
    collision this exists to prevent is two sweeps writing compiler_findings in
    the same DB; two projects that resolve to one DB must therefore share a key,
    and the same project reached by different paths must not produce two. }
  Job.CoalesceKey:= 'refresh-findings:' + LowerCase(ADb);
  Job.CmdLine    := CmdLine;
  Job.TimeoutMs  := 300000;  { recompiles the closure; advisory for a non-streaming job }
  Job.OnDone     :=
    procedure(AExit: Integer; AOut: string)
    begin
      { Closing the other half of the visibility gap: the spawn was not only
        uncoalesced, it was unobserved -- nothing ever recorded that a sweep had
        FINISHED, so a refresh that failed and one that never ran looked alike. }
      DLT('refresh', Format('DONE exit=%d db=%s', [AExit, DbName]));
    end;
  JobQueue.Enqueue(Job);
end; // procedure

{ v0.47: assigned to the SaveNotifier's compile hook. After a .pas is saved and
  AutoCompileOnSave is on, run a SILENT async compile of the active project so
  compiler errors (E2003 etc.) appear in the pane a few seconds later -- without
  blocking the IDE and without the user running the menu by hand. }
procedure TriggerCompileOnSave(const AFile: string);
begin
  if not SameText(ExtractFileExt(AFile), '.pas') then Exit;
  RunCompileDiagnoseAsync(GetActiveProjectFile, False);
  { Task 6: ADD-alongside sweep -- keeps the persistent compiler_findings DB
    fresh on every save, independent of (and in addition to) the pane-publish
    compile-check above. v(SESSION 74): QUEUED rather than fire-and-forget, so
    holding Ctrl+S down no longer starts a recompile per keystroke -- the
    CoalesceKey collapses the burst to one pending sweep. Still does not block
    the save: Enqueue returns immediately, the queue's worker thread runs it. }
  EnqueueRefreshFindings(GetActiveProjectFile, ResolvePrimaryIndexDb, False);
end;

function DLActivePas(out APath: string): Boolean; forward;

{ Task 6 auto-refresh: run the Full Compile Sweep on a background thread, WAIT
  for the refresh-findings child to exit, then re-publish diagnostics for the
  currently-open .pas so the freshly-swept findings appear WITHOUT the user
  re-opening or re-saving the file.

  Why a dedicated waiter instead of EnqueueRefreshFindings: auto-refresh needs
  to know WHEN the sweep is done, and needs to act on the UI thread afterwards.
  EnqueueRefreshFindings returns as soon as the job is queued (correct for the
  per-save sweep -- the save itself already re-reads the DB), and its own
  completion may be superseded by coalescing, which is exactly the property this
  path must not have. The sweep touches every unit, so nothing re-reads the DB
  afterwards on its own; we must wait, then poke the LSP.

  The poke is TriggerDiagnosticsOnSave(activePas): it sends textDocument/didSave
  to the running LSP, which re-queries compiler_findings from the just-swept DB
  and republishes -> HandleNotification -> cache -> gutter. This is the SAME
  DB-reread path a real save uses, so the display ends up identical to what the
  user would see after a manual save -- only now it is automatic.

  Never blocks the IDE: the spawn+wait live on an anonymous thread; only the
  final poke + repaint are queued to the main thread. Single-flight via
  GSweepBusy so a second menu click while a sweep runs is a no-op. }
procedure RunFullCompileSweepAsync(const AProjFile, ADb: string);
var
  ExePath: string;
begin
  if AtomicCmpExchange(GSweepBusy, 1, 0) <> 0 then
  begin
    IdeShowMessage('drag-lint: a Full Compile Sweep is already running -- please wait.');
    Exit;
  end;
  ExePath:= DLExe64;
  if not DLEngineFound(ExePath) then Exit;

  CreateOwnedAnonymousThread(
    procedure
    var
      CmdLine : string             ;
      CmdLineW: array of WideChar  ;
      SI      : TStartupInfoW      ;
      PI      : TProcessInformation;
      ActPas  : string             ;
    begin
      try
        CmdLine:= Format('"%s" refresh-findings --project "%s" --db "%s" --full',
          [ExePath, AProjFile, ADb]);
        DebugLog('FullCompileSweep(async): START ' + CmdLine);
        FillChar(SI, SizeOf(SI), 0);
        SI.cb:= SizeOf(SI);
        FillChar(PI, SizeOf(PI), 0);
        SetLength(CmdLineW, Length(CmdLine) + 1);
        Move(PChar(CmdLine)^, CmdLineW[0], (Length(CmdLine) + 1) * SizeOf(WideChar));
        if CreateProcessW(nil, @CmdLineW[0], nil, nil, False,
             CREATE_NO_WINDOW or DETACHED_PROCESS, nil, nil, SI, PI) then
        begin
          { Wait for the sweep to finish (a full rebuild can take minutes on a
            large project) -- bounded: on expiry the child is terminated. }
          if WaitForSingleObject(PI.hProcess, SWEEP_MAX_WAIT_MS) = WAIT_TIMEOUT then
          begin
            TerminateProcess(PI.hProcess, 1);
            DebugLog('FullCompileSweep(async): TIMEOUT -- child terminated');
          end;
          CloseHandle(PI.hProcess);
          CloseHandle(PI.hThread );
          DebugLog('FullCompileSweep(async): DONE -- refreshing IDE display');
          { Grab the active .pas on the worker thread (read-only OTA query is
            fine), then poke the LSP + repaint on the MAIN thread. }
          QueueOwned(
            procedure
            begin
              try
                if DLActivePas(ActPas) then
                begin
                  { re-read the just-swept DB into the pane for the open file }
                  TriggerDiagnosticsOnSave(ActPas);
                  DebugLog('FullCompileSweep(async): re-published diagnostics for ' + ActPas);
                end;
                RepaintActiveView;
              except
                on E: Exception do
                  DebugLog('FullCompileSweep(async): refresh EXC ' + E.Message);
              end;
            end);
        end
        else
          DebugLog('FullCompileSweep(async): CreateProcessW FAILED');
      except
        on E: Exception do
          DebugLog('FullCompileSweep(async): EXC ' + E.Message);
      end;
      AtomicExchange(GSweepBusy, 0);
    end
  ).Start;
end; // procedure

{ Task 6: menu handler for "Full Compile Sweep" -- forces a full rebuild of
  ALL units (not just stale ones) so compiler_findings is refreshed even for
  units nothing has touched. Mirrors InvokeCompileDiagnose's no-project guard.
  Task 6 auto-refresh: delegates to RunFullCompileSweepAsync, which waits for
  the sweep and then repaints the open file -- no manual re-save needed. }
procedure InvokeFullCompileSweep(Sender: TObject);
var
  ProjFile: string;
  ProjDb  : string;
begin
  ProjFile:= GetActiveProjectFile;
  ProjDb  := ResolvePrimaryIndexDb; { the DB the LSP displays from -- not <projname>.sqlite }
  if (ProjFile = '') or (ProjDb = '') then
  begin
    IdeShowMessage('drag-lint Full Compile Sweep: no active project found.');
    Exit;
  end;
  RunFullCompileSweepAsync(ProjFile, ProjDb);
  IdeShowMessage('drag-lint: Full Compile Sweep started in the background -- '
    + 'the open file will refresh automatically once it completes.');
end;

{ v0.48: read one source editor's full in-memory buffer via its reader (to EOF). }
function ReadSourceEditorText(const ASrc: IOTASourceEditor): string;
var
  Reader: IOTAEditReader            ;
  Pos   : Integer                   ;
  Got   : Integer                   ;
  Chunk : array[0..8191] of AnsiChar;
begin
  Result:= '';
  if ASrc = nil then Exit;
  Reader:= ASrc.CreateReader;
  if Reader = nil then Exit;
  var Buffer: TBytesStream:= TBytesStream.Create; { decoded as a whole: a letter can stand on the edge of two parts }
  try
    Pos:= 0;
    repeat
      Got:= Reader.GetText(Pos, @Chunk[0], SizeOf(Chunk));
      if Got <= 0 then Break;
      Buffer.WriteBuffer(Chunk[0], Got);
      Inc(Pos, Got);
    until False;
    Result:= TSourcePage.EditorText(Copy(Buffer.Bytes, 0, Buffer.Size));
  finally
    Buffer.Free;
  end;
end; // function

{ v0.48: enumerate EVERY open, MODIFIED module's .pas whose in-memory buffer
  actually differs from disk, stage each to a temp .pas (strict ANSI), and build a
  ghost-check overlay manifest ('realpath'<TAB>'temppath' per line). So when you
  edit several units and switch between them, the compile sees ALL the unsaved
  content at once -- not just the active tab. Returns the overlay count;
  AManifestPath = '' when none. ATempFiles lists every temp (incl. the manifest)
  to delete afterwards. MUST be called on the main thread (OTAPI access).
  GHOST-1 (2.2): with DRAGLINT_GHOST_DFM=1 a module whose form designer is
  MODIFIED (IOTAEditor.Modified on its IOTAFormEditor) also adds its .dfm text
  plus its owning .pas; the rules live in DragLint.Plugin.GhostDfm. Any failure
  on a form degrades to the .pas-only overlay. }
function CollectUnsavedOverlays(out AManifestPath: string; out ATempFiles: TArray<string>): Integer;
var
  MS       : IOTAModuleServices   ;
  M        : Integer              ;
  LFileIdx : Integer              ;
  Modu     : IOTAModule           ;
  Src      : IOTASourceEditor     ;
  FormEd   : IOTAFormEditor       ;
  Path     : string               ;
  PasPath  : string               ;
  BufText  : string               ;
  DiskBytes: TBytes               ;
  Overlays : TGhostOverlayManifest;
  WithDfm  : Boolean              ;
begin
  Result:= 0;
  AManifestPath:= '';
  SetLength(ATempFiles, 0);
  if not Supports(BorlandIDEServices, IOTAModuleServices, MS) then Exit;
  WithDfm:= GhostDfmEnabled;
  Overlays:= TGhostOverlayManifest.Create;
  try
    for M:= 0 to MS.ModuleCount - 1 do
    begin
      Modu:= MS.Modules[M];
      if Modu = nil then Continue;
      PasPath:= '';
      FormEd:= nil;
      { the byte-diff below is the real 'is this unsaved?' test for a .pas -- no
        IOTAModule Modified flag needed (and it isn't exposed on this interface version). }
      for LFileIdx:= 0 to Modu.GetModuleFileCount - 1 do
      begin
        { a form editor is not a source editor: keep it and go on }
        if WithDfm and (FormEd = nil) and Supports(Modu.GetModuleFileEditor(LFileIdx), IOTAFormEditor, FormEd) then Continue;
        if not Supports(Modu.GetModuleFileEditor(LFileIdx), IOTASourceEditor, Src) then Continue;
        Path:= Src.FileName;
        if (not SameText(ExtractFileExt(Path), '.pas')) or (not FileExists(Path)) then Continue;
        PasPath:= Path;
        BufText:= ReadSourceEditorText(Src);
        if BufText = '' then Continue;
        { skip if this .pas buffer equals disk (e.g. only the form/.dfm changed) }
        try DiskBytes:= TSourceFile.ReadAllBytes(Path); except SetLength(DiskBytes, 0); end;  // dl:ok bare-except@d2ce -- REVIEWED 2026-12-25 LOCK27: without the bytes on disk the buffer counts as changed
        if TSourcePage.IsSaved(BufText, DiskBytes, Path) then Continue;
        Overlays.AddPas(Path, TSourcePage.ForAnotherProgram(BufText));
      end; // for
      if WithDfm and (FormEd <> nil) and (PasPath <> '') then
        Overlays.AddForm(TOtaGhostFormSource.Create(FormEd, PasPath));
    end; // for
    Result:= Overlays.Stage(TPath.GetTempPath, IntToStr(GetTickCount), AManifestPath, ATempFiles);
    if WithDfm then
      DebugLog(Format('GhostDfm: %d overlay(s), %d form(s) modified, %d form read failure(s)',
        [Result, Overlays.DfmCount, Overlays.FormFailures]));
  finally
    Overlays.Free;
  end; // try
end; // function

/// <summary>Compiles the project in its CURRENT state and pushes compiler errors
/// into the Diagnostics overlay: if any units are unsaved it compiles ALL of their
/// buffers from a shadow folder (engine 'ghost-check') so errors in unsaved
/// code across every edited unit appear without saving; if nothing is unsaved it
/// runs a plain compile of the saved project (so the startup / tab-switch triggers
/// still surface errors). Out-of-process, async, single-flight; no source file is
/// written.</summary>
/// <returns>True if a compile started; False only if one was already running -- so
/// the idle / switch auto-triggers can retry.</returns>
function RunGhostCheckAsync(AInteractive: Boolean): Boolean;
var
  ProjFile : string        ;
  ExePath  : string        ;
  Plat     : string        ;
  Manifest : string        ;
  Temps    : TArray<string>;
  NOverlays: Integer       ;
begin
  Result  := True; { 'consumed' on no-op; only 'busy' returns False to retry }
  ProjFile:= GetActiveProjectFile;
  if ProjFile = '' then
  begin
    if AInteractive then IdeShowMessage('drag-lint: no active project.');
    Exit;
  end;

  { snapshot every unsaved unit (main thread, OTAPI) BEFORE taking the guard;
    0 overlays -> a plain compile of the saved project below. }
  NOverlays:= CollectUnsavedOverlays(Manifest, Temps);

  if AtomicCmpExchange(GProjectBuildBusy, 1, 0) <> 0 then
  begin
    for var T in Temps do try TFile.Delete(T); except end; { drop staged temps }
    if AInteractive then IdeShowMessage('drag-lint: a compile is already running -- please wait.');
    Exit(False); { retry later }
  end;

  ExePath:= DLExe64;
  Plat:= GetActiveProjectPlatform;

  CreateOwnedAnonymousThread(
    procedure var CmdLine, Output: string; ExitCode, NErr, NWarn,
    NHint: Integer; Parsed: Boolean; begin NErr:= 0; NWarn:= 0; nHint:= 0; Parsed:= False; try if NOverlays > 0 then CmdLine:= Format('"%s" ghost-check "%s" --overlays "%s" --platform %s --format json',  // dl:ok multiple-statements-per-line@68c6 -- legacy dense one-liner; only touched by the local-var-casing rename, reformatting it is outside this lint cleanup
          [ExePath, ProjFile, Manifest, Plat]) else { nothing unsaved -> a plain compile of the saved project (same errors,
            no overlay) so startup / tab-switch triggers still show diagnostics. } CmdLine:= Format('"%s" compile-check "%s" --format json', [ExePath,
            ProjFile]); DebugLog(Format('Compile(state): %d overlay(s) START %s', [NOverlays,
              CmdLine])); ExitCode:= RunAndCaptureStdout(CmdLine, Output, 600000); DebugLog(Format('Compile(state): exit=%d outLen=%d', [ExitCode, Length(Output)])); if ExitCode <> 2 then Parsed:= ParseAndPushCompileOutput(Output, NErr, NWarn, NHint, {APushOverlay=}True); except on E: Exception do DebugLog('Compile(state): EXC '  // dl:ok large-magic-number@ee5a, multiple-statements-per-line@ee5a, magic-literal@ee5a -- legacy dense one-liner (600000 ms capture timeout); only touched by the local-var-casing rename; legacy dense one-liner; only touched by the local-var-casing rename, reformatting it is outside this lint cleanup
      + E.Message); end; for var T in Temps do try TFile.Delete(T); except end; RunInMessageLoopFromThread(procedure begin try RepaintActiveView; except end; { v0.48: tell the dock watch timer to jump to the Diagnostics section. } if Parsed then DragLint.Plugin.StructureForm.GScrollStructureToDiagPending:= True; if AInteractive then begin if Parsed then begin if NOverlays > 0 then IdeShowMessage(Format('drag-lint compile (%d unsaved unit(s)):'#13#10  // dl:ok empty-except@b30f, multiple-statements-per-line@b30f, inline-declaration-explicit-type@b30f -- REVIEWED 2026-12-23 IDETHEME25: only ShowMessage became IdeShowMessage; legacy collapsed line (pre-1.63); a queued repaint / temp delete must never raise into the IDE main-thread queue; SHUT2 only renamed Queue to QueueOwned
      + '%d error(s), %d warning(s), %d hint(s).'#13#10 + 'Your files on disk were not changed.', [NOverlays, NErr, NWarn,
                    NHint])) else IdeShowMessage(Format('drag-lint compile (saved project):'#13#10 + '%d error(s), %d warning(s), %d hint(s).', [NErr, NWarn,
                    NHint])); end else IdeShowMessage('drag-lint compile: no parseable compiler output.'); end; end); AtomicExchange(GProjectBuildBusy, 0); end
  ).Start;
end; // function

/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DragLint.Plugin.Editor.RunGhostCheckAsync</para>
/// <seealso cref="DragLint.Plugin.Editor.RunGhostCheckAsync"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeGhostCheck(Sender: TObject);
begin
  RunGhostCheckAsync(True);
end;

{ v0.47: restore any file left overlaid by an interrupted `ghost-check --in-place`.
  The plugin itself never passes --in-place (since 2026-09-08 a check compiles from
  a shadow folder and writes no journal), so this is for a run from a command line
  and for journals of an older version. Async; when AInteractive shows a dialog,
  otherwise (startup auto-run) it only posts to the IDE Messages pane -- no prompt.
  The engine restores the saved original and keeps the crash-time content in
  _D-RAG\<unit>.crash-buffer. 2.20: what it must leave alone is told once for each
  state (GhostRecoverLines) and stays in _D-RAG\ghost-recover.txt. }
procedure RunGhostRecoverFor(const AProjFile: string; AInteractive: Boolean);
const
  GHOST_RECOVER_RAN = 'file(s) restored'; { the verb's last line: it ran, so a non-zero exit code is its verdict and not a missing engine }
  { exit code <> 0 (2.6: also for a file that could not be restored) }
  GHOST_RECOVER_FAILED = 'drag-lint: ghost-recover FAILED: a file left by an interrupted ghost-check --in-place was not restored. '
    + 'The next lines say why and where the saved text is. They stand in ghost-recover.txt of the project _D-RAG folder too; '
    + 'About > Recover Buffer-Compile Files tries again and shows them again.';
  GHOST_RECOVERED = 'drag-lint: recovered file(s) left by an interrupted ghost-check --in-place -- originals restored; crash-time '
    + 'content kept in the project _D-RAG folder.';
  GHOST_RECOVERED_BOX = 'drag-lint: recovered file(s) from an interrupted ghost-check --in-place.'#13#10
    + '(Originals restored; crash-time content saved in _D-RAG.)';
  GHOST_NOTHING = 'drag-lint: nothing to recover.';
var
  ProjFile: string;
  ExePath : string;
begin
  ProjFile:= AProjFile;
  if ProjFile = '' then
  begin
    if AInteractive then IdeShowMessage('drag-lint: no active project.');
    Exit;
  end;
  ExePath:= DLExe64;
  CreateOwnedAnonymousThread(
    procedure
    var
      CmdLine   : string;
      Output    : string;
      ExitCode  : Integer;
      DidRecover: Boolean;
      DidFail   : Boolean;
      Kept      : TArray<string>; { 2.20: what was left alone, and why }
    begin
      Kept:= nil;
      DidRecover:= False;
      DidFail:= False;
      try
        CmdLine:= Format('"%s" ghost-recover "%s"', [ExePath, ProjFile]);
        ExitCode:= RunAndCaptureStdout(CmdLine, Output);
        DidRecover:= Output.Contains('Recovered ');
        Kept:= GhostRecoverLines(Output, TPath.Combine(ExtractFilePath(ProjFile), '_D-RAG'), AInteractive);
        { at the start of the IDE each state is told once }
        DidFail:= (ExitCode <> 0) and Output.Contains(GHOST_RECOVER_RAN) and (AInteractive or (Kept <> nil));
        for var Line: string in Kept do DebugLog(Line);
        DebugLog(Format('GhostRecover: exit=%d recovered=%s', [ExitCode, BoolToStr(DidRecover, True)]));
      except
        on E: Exception do DebugLog('GhostRecover: EXC ' + E.Message);
      end;
      if DidRecover or DidFail or AInteractive then
        RunInMessageLoopFromThread(
          procedure
          var
            MS: IOTAMessageServices;
          begin
            if DidFail and Supports(BorlandIDEServices, IOTAMessageServices, MS) then
            begin
              MS.AddTitleMessage(GHOST_RECOVER_FAILED);
              for var Line: string in Kept do MS.AddTitleMessage(Line);
            end;
            if DidRecover and Supports(BorlandIDEServices, IOTAMessageServices, MS) then MS.AddTitleMessage(GHOST_RECOVERED);
            if AInteractive then
            begin
              if DidFail then IdeShowMessage(GHOST_RECOVER_FAILED + sLineBreak + sLineBreak + string.Join(sLineBreak + sLineBreak, Kept))
              else if DidRecover then IdeShowMessage(GHOST_RECOVERED_BOX)
              else IdeShowMessage(GHOST_NOTHING);
            end;
          end);
    end
  ).Start;
end;

{ menu/interactive path: recover the currently-active project }
procedure RunGhostRecover(AInteractive: Boolean);
begin
  RunGhostRecoverFor(GetActiveProjectFile, AInteractive);
end;

{ v0.47: recover a SPECIFIC project (called from the project-open notifier, which
  fires AFTER the project is loaded -- the BPL-load startup pass runs too early,
  before any project exists, so on its own it would miss the just-crashed one). }
procedure RunGhostRecoverForProject(const AProjFile: string);
begin
  RunGhostRecoverFor(AProjFile, False);
end;

procedure InvokeGhostRecover(Sender: TObject);
begin
  RunGhostRecover(True);
end;

procedure InvokeImportLog(Sender: TObject);
var
  Dlg      : TOpenDialog;
  LogFile  : string     ;
  DbPath   : string     ;
  ExePath  : string     ;
  CmdLine  : string     ;
begin
  DbPath:= ResolvePrimaryIndexDb;

  Dlg:= TOpenDialog.Create(nil);
  try
    Dlg.Title := 'drag-lint: Import Build Log';
    Dlg.Filter:= 'Log files (*.log;*.txt)|*.log;*.txt|All files (*.*)|*.*';
    Dlg.Options:= [ofFileMustExist, ofPathMustExist];
    if not Dlg.Execute then Exit;
    LogFile:= Dlg.FileName;
  finally
    Dlg.Free;
  end;

  ExePath:= DLExe64;

  if DbPath <> '' then CmdLine:= Format('"%s" import-log "%s" --db "%s"', [ExePath, LogFile, DbPath])
  else CmdLine:= Format('"%s" import-log "%s"', [ExePath, LogFile]);

  { IDE-MAINTHREAD-CLI: importing a build log took seconds with the IDE frozen. }
  RunCliAsync(CmdLine,
    procedure(ExitCode: Integer; const Output: string)
    var
      ErrCount : Integer    ;
      WarnCount: Integer    ;
      HintCount: Integer    ;
      Lines    : TStringList;
      Line     : string     ;
      LLine    : string     ;
    begin

      if ExitCode = 2 then
      begin
        IdeShowMessage('drag-lint: failed to spawn import-log.'#13#10 + 'Ensure drag-lint.exe is on PATH or next to the BPL.');
        Exit;
      end;

      // Count imported findings from output.
      ErrCount := 0;
      WarnCount:= 0;
      HintCount:= 0;
      Lines:= TStringList.Create;
      try
        Lines.Text:= Output;
        for Line in Lines do
        begin
          LLine:= LowerCase(Line);
          if LLine.Contains(') error:') or LLine.Contains(') fatal:') then Inc(ErrCount)
          else if LLine.Contains(') warning:') then Inc(WarnCount)
          else if LLine.Contains(') hint:') or LLine.Contains(') information:') then Inc(HintCount);
        end;
      finally
        Lines.Free;
      end; // try

      // Trigger LSP refresh for affected files.
      if DbPath <> '' then BroadcastDidSaveForAffectedFiles(Output);

      IdeShowMessage(Format(
          'drag-lint Import Build Log complete.'#13#10 + 'Imported: %d error(s), %d warning(s), %d hint(s).'#13#10 + 'Check the Messages pane for details.',
          [ErrCount, WarnCount, HintCount]));
    end, IMPORT_LOG_STALL_MS);
end; // procedure

/// <summary>Opens the IDE Tools->Options dialog (drag-lint pages live under
/// Third Party > drag-lint). Replaces the retired hand-coded settings modal.</summary>
procedure InvokeOptionsDialog(Sender: TObject);
begin
  if not OpenOptionsPage(BorlandIDEServices, OPTIONS_PAGE_GENERAL) then
    IdeShowMessage('drag-lint settings are under Tools > Options > Third Party > drag-lint.');
end;

{ v0.30: show structure form }
/// <summary><!-- drag-lint:auto sum -->v0.30: structure form</summary>
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DragLint.Plugin.StructureForm.ShowDragLintStructure</para>
/// <seealso cref="DragLint.Plugin.StructureForm.ShowDragLintStructure"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeShowStructure(Sender: TObject);
begin
  ShowDragLintStructure;
end;

{ v0.31: Run AST Checks on the active file (no compiler required) }
procedure InvokeRunAstChecks(Sender: TObject);
var
  ESS     : IOTAEditorServices;
  EditView: IOTAEditView      ;
  FilePath: string            ;
  ExePath : string            ;
  DbPath  : string            ;
  CmdLine : string            ;
  Client  : TDragLintLspClient;
  Params  : TJSONObject       ;
  TextDoc : TJSONObject       ;
  Uri     : string            ;
begin
  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then
  begin
    IdeShowMessage('drag-lint: no editor services available');
    Exit;
  end;
  EditView:= ESS.TopView;
  if EditView = nil then
  begin
    IdeShowMessage('drag-lint: no active editor view');
    Exit;
  end;
  FilePath:= EditView.Buffer.FileName;
  if FilePath = '' then
  begin
    IdeShowMessage('drag-lint: active buffer has no file name');
    Exit;
  end;

  ExePath:= DLExe64;

  DbPath:= ResolvePrimaryIndexDb;

  if DbPath <> '' then CmdLine:= Format('"%s" check-ast "%s" --db "%s"', [ExePath, FilePath, DbPath])
  else CmdLine:= Format('"%s" check-ast "%s"', [ExePath, FilePath]);

  { IDE-MAINTHREAD-CLI: check-ast parses the whole unit, with the IDE frozen until it answered. }
  RunCliAsync(CmdLine,
    procedure(ExitCode: Integer; const Output: string)
    begin

      if ExitCode = 2 then
      begin
        IdeShowMessage('drag-lint: failed to spawn check-ast.'#13#10 + 'Ensure drag-lint.exe is on PATH or next to the BPL.');
        Exit;
      end;

      Uri:= 'file:///' + StringReplace(FilePath, '\', '/', [rfReplaceAll]);
      Client:= EnsureLspClient;
      if Client <> nil then
      begin
        Params := TJSONObject.Create;
        TextDoc:= TJSONObject.Create;
        TextDoc.AddPair('uri'         , Uri    );
        Params .AddPair('textDocument', TextDoc);
        try
          Client.Notify('textDocument/didSave', Params);
        finally
          Params.Free;
        end;
      end;

      IdeShowMessage(Format('drag-lint AST Checks:'#13#10'%s', [Trim(Output)]));
    end, AST_CHECK_STALL_MS);
end; // procedure

{ v0.33: Find Usages }
function IdentifierAtCursor: string;
{ v0.40.3: read the active editor's caret line and return the identifier
  spanning the cursor column. Identifier = run of [A-Za-z0-9_] containing
  the cursor position. Empty string if no identifier under cursor. }
var
  ESS         : IOTAEditorServices        ;
  EV          : IOTAEditView              ;
  Reader      : IOTAEditReader            ;
  CaretRow    : Integer                   ;
  CaretCol    : Integer                   ;
  LineStartPos: Integer                   ;
  Buf         : array[0..1023] of AnsiChar;
  Read        : Integer                   ;
  LineText    : string                    ;
  Lo          : Integer                   ;
  Hi          : Integer                   ;

  function IsIdentChar(C: Char): Boolean;
  begin
    Result:= CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_']);
  end;

begin
  Result:= '';
  try
    if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then Exit;
    EV:= ESS.TopView;
    if (EV = nil) or (EV.Buffer = nil) then Exit;
    Reader:= EV.Buffer.CreateReader;
    if Reader = nil then Exit;
    CaretRow:= EV.Position.Row;
    CaretCol:= EV.Position.Column;
    if (CaretRow <= 0) or (CaretCol <= 0) then Exit;

    { Buffer is character-addressed; we don't have a direct line offset,
      so walk the file scanning for newlines until we hit (CaretRow - 1).
      Lines are typically <1KB so this is cheap even for long files. }
    LineStartPos:= 0;
    var CurRow:= 1;
    var Pos   := 0;
    while CurRow < CaretRow do
    begin
      Read:= Reader.GetText(Pos, Buf, SizeOf(Buf));
      if Read <= 0 then Exit;
      for var i:= 0 to Read - 1 do
      begin
        if Buf[i] = #10 then
        begin
          Inc(CurRow);
          if CurRow = CaretRow then
          begin
            LineStartPos:= Pos + i + 1;
            Break;
          end;
        end;
      end;
      if CurRow >= CaretRow then Break;
      Inc(Pos, Read);
    end; // while

    Read:= Reader.GetText(LineStartPos, Buf, SizeOf(Buf));
    if Read <= 0 then Exit;
    var EolIdx:= 0;
    while (EolIdx < Read) and (Buf[EolIdx] not in [#10, #13]) do Inc(EolIdx);
    SetString(LineText, PAnsiChar(@Buf[0]), EolIdx);

    if CaretCol > Length(LineText) then Exit;
    if (CaretCol > 0) and (CaretCol <= Length(LineText)) and not IsIdentChar(LineText[CaretCol]) then
    begin
      { Try one column to the left -- caret can sit just past an identifier. }
      if (CaretCol > 1) and IsIdentChar(LineText[CaretCol - 1]) then Dec(CaretCol)
      else Exit;
    end;
    if (CaretCol < 1) or (CaretCol > Length(LineText)) then Exit;
    if not IsIdentChar(LineText[CaretCol]) then Exit;

    Lo:= CaretCol;
    while (Lo > 1) and IsIdentChar(LineText[Lo - 1]) do Dec(Lo);
    Hi:= CaretCol;
    while (Hi < Length(LineText)) and IsIdentChar(LineText[Hi + 1]) do Inc(Hi);
    Result:= Copy(LineText, Lo, Hi - Lo + 1);
  except
    Result:= '';
  end; // try
end; // begin

procedure InvokeFindUsages(Sender: TObject);
var
  ExePath : string           ;
  DbList  : TArray<string>   ;
  SymName : string           ;
  Settings: TDragLintSettings;
begin
  Settings:= LoadSettings;
  ExePath:= DLExe64;

  { v0.40.3: resolve every relevant DB (project + sibling subprojects +
    explicit list + library) instead of the broken single-project lookup. }
  try
    DbList:= ResolveActiveIndexDbs(Settings);
  except
    SetLength(DbList, 0);
  end;

  { v0.40.5: if the cursor is on an identifier, use it directly with no
    prompt -- one keystroke / one menu pick to run the query. Only fall
    back to the InputBox when there is nothing under the cursor (e.g. the
    menu was invoked from the Project Manager or some other non-editor
    focus where IdentifierAtCursor returns ''). The Shift modifier on
    the menu pick still forces the InputBox so users can override the
    auto-pick when they want to search for something else. }
  SymName:= IdentifierAtCursor;
  if (SymName = '') or ((GetKeyState(VK_SHIFT) and $8000) <> 0) then
  begin
    SymName:= IdeInputBox( 'drag-lint Find Usages', 'Symbol name (Shift+menu forces this prompt; otherwise auto-picked from cursor):', SymName);
  end;
  if Trim(SymName) = '' then Exit;

  if Length(DbList) > 0 then ShowFindUsages(SymName, ExePath, DbList)
  else { No DBs resolved -- fall back to legacy single-arg path so the form
      still surfaces a meaningful error. }
    ShowFindUsages(SymName, ExePath, '');
end; // procedure

{ 2.1 N49: Find Command. The popup (VCL only, DragLint.Plugin.CommandSearchForm) picks a row; this runner acts on it
  after the popup closed. A menu row clicks the menu item by its path (False = the item is not in this build); a verb
  row opens dl-console.exe beside the engine (the console has no --command switch yet). }
type
  TFindCommandRunner = class
  public
    procedure Run(const pCommand: TDLCatalogCommand);
  end;

procedure TFindCommandRunner.Run(const pCommand: TDLCatalogCommand);
var
  LExe    : string;
  LConsole: string;
  LMenu   : TMainMenu;
begin
  if pCommand.Kind = ckMenu then
  begin
    LMenu:= (BorlandIDEServices as INTAServices).MainMenu;
    if (LMenu = nil) or (not RunMenuPath(LMenu.Items, pCommand.Path)) then
      IdeShowMessage('"' + pCommand.Caption + '" is not in this build.');
    Exit;
  end;
  LExe:= DLExe64;
  LConsole:= ExtractFilePath(LExe) + 'dl-console.exe';
  if FileExists(LConsole) then
    ShellExecute(0, 'open', PChar(LConsole), PChar('--engine "' + LExe + '"' + ThemeLaunchArgs), nil, SW_SHOWNORMAL)  // dl:ok unsafe-shellexecute@ae09 -- REVIEWED 2026-12-23 IDETHEME25: + ThemeLaunchArgs (built from IDE settings, no user text); parameters are the engine path from DLExe64 (the plugin's own config / IDE install path) and a console beside it; no user-typed text reaches the command line
  else
    IdeShowMessage('dl-console.exe not found beside the engine (' + LConsole + ').');
end;

procedure InvokeFindCommand(Sender: TObject);
var
  LExe    : string;
  LCatalog: string;
  LCmds   : TArray<TDLCatalogCommand>;
  LRunner : TFindCommandRunner;
begin
  LExe:= DLExe64;
  if not DLEngineFound(LExe) then Exit;
  LCatalog:= ExtractFilePath(LExe) + 'console-commands.json';
  LCmds:= LoadCatalog(LCatalog);
  if Length(LCmds) = 0 then
  begin
    IdeShowMessage('Find Command: no command catalogue at ' + LCatalog);
    Exit;
  end;
  LRunner:= TFindCommandRunner.Create;
  try
    ShowCommandSearch(LCmds, LRunner.Run);
  finally
    LRunner.Free;
  end;
end;

{ v0.33: Symbol Search }
procedure InvokeSymbolSearch(Sender: TObject);
var
  ExePath : string            ;
  ProjDb  : string            ;
  Selected: string            ;
  ColonPos: Integer           ;
  FilePath: string            ;
  LineNum : Integer           ;
  ESS     : IOTAEditorServices;
  AS_     : IOTAActionServices;
  EV      : IOTAEditView      ;
  Pos     : IOTAEditPosition  ;
begin
  ExePath:= DLExe64;

  ProjDb:= ResolvePrimaryIndexDb;
  Selected:= ShowSymbolSearch(ExePath, ProjDb);
  if Selected = '' then Exit;

  { Parse "file:line" from the returned location }
  ColonPos:= 0;
  var K: Integer;
  for K:= Length(Selected) downto 1 do
    if Selected[K] = ':' then
    begin
      ColonPos:= K;
      Break;
    end;

  if ColonPos > 0 then
  begin
    FilePath:= Copy(Selected, 1, ColonPos - 1);
    LineNum:= StrToIntDef(Copy(Selected, ColonPos + 1, MaxInt), 0);
  end
  else
  begin
    FilePath:= Selected;
    LineNum := 0;
  end;

  if FilePath = '' then Exit;

  if Supports(BorlandIDEServices, IOTAActionServices, AS_) then AS_.OpenFile(FilePath);

  if (LineNum > 0) and Supports(BorlandIDEServices, IOTAEditorServices, ESS) then
  begin
    EV:= ESS.TopView;
    if EV <> nil then
    begin
      Pos:= EV.Position;
      if Pos <> nil then
      begin
        Pos.GotoLine(LineNum);
        EV.Paint;
      end;
    end;
  end;
end; // procedure

{ ---- forms-csv IDE menu action ---- }

/// <summary>Warns (log + message box) when the just-generated forms CSV's
/// provenance footer reports a "forms-csv algorithm v&lt;N&gt;" that differs from
/// the version this plugin build expects, i.e. the deployed drag-lint.exe is
/// stale relative to the plugin. Best-effort: any parse failure or missing
/// footer is silently ignored and this never blocks opening the file.</summary>
/// <param name="ACsvPath">Path to the forms CSV just written by drag-lint.exe.</param>
/// <remarks>The footer line is emitted by DRagLint.FormsMap (FORMS_CSV_ALGORITHM)
/// as `# forms-csv algorithm v&lt;N> | db: &lt;path> | schema v&lt;n> | &lt;timestamp>` in
/// the 7th (Notes) CSV column of the last row -- there is no KEY=VALUE pair,
/// so the version is parsed as the digit run right after the literal
/// "algorithm v". Reads the file as ANSI to match the engine's output encoding.</remarks>
const
  EXPECTED_FORMS_CSV_ALGO = '12'; // keep in lockstep with FormsMap.FORMS_CSV_ALGORITHM (v12: STORE-REQ climbs procedure-variable hooks; v11: FORMS-REACH-2 proves settled dispatch / class-literal hand-over launches; a stale value shows the stale-exe box on every run)
procedure WarnIfStaleFormsCsv(const ACsvPath: string);
var
  Lines   : TArray<string>;
  L       : string       ;
  FoundVer: string       ;
  Marker  : string       ;
  P, I    : Integer      ;
begin
  FoundVer:= '';
  try
    if not TFile.Exists(ACsvPath) then Exit;
    Lines:= TFile.ReadAllLines(ACsvPath, TEncoding.ANSI);
    Marker:= 'forms-csv algorithm v';
    for L in Lines do
    begin
      P:= Pos(Marker, L);
      if P > 0 then
      begin
        I:= P + Length(Marker);
        while (I <= Length(L)) and (L[I] >= '0') and (L[I] <= '9') do
        begin
          FoundVer:= FoundVer + L[I];
          Inc(I);
        end;
        Break;
      end;
    end;
  except
    Exit; // best-effort only; never let a parse failure block opening the CSV
  end;
  if (FoundVer <> '') and (FoundVer <> EXPECTED_FORMS_CSV_ALGO) then
  begin
    DLT('menu', Format('forms-csv: STALE EXE? csv algo=v%s expected=v%s', [FoundVer, EXPECTED_FORMS_CSV_ALGO]));
    IdeShowMessage(Format('drag-lint: the forms CSV was produced by a drag-lint.exe whose format (v%s) differs from this plugin''s expected v%s. The deployed exe may be stale.', [FoundVer, EXPECTED_FORMS_CSV_ALGO]));
  end;
end; // procedure

procedure InvokeGenerateFormsCsv(Sender: TObject);
{ Saves all modified modules, resolves the active project .dproj + drag-lint
  index, prompts for a CSV output path, runs forms-csv, then opens the
  resulting file in the IDE editor. }
var
  ProjFile: string            ;
  ProjDb  : string            ;
  ExePath : string            ;
  OutPath : string            ;
  CmdLine : string            ;
  Dlg     : TSaveDialog       ;
  MS      : IOTAModuleServices;
begin
  { Save all so on-disk DFMs match the editor; the engine reads saved files. }
  if Supports(BorlandIDEServices, IOTAModuleServices, MS) then MS.SaveAll;

  ProjFile:= GetActiveProjectFile;
  ProjDb  := ResolvePrimaryIndexDb;
  if (ProjFile = '') or (ProjDb = '') then
  begin
    IdeShowMessage('drag-lint: no active project or index found.');
    Exit;
  end;

  { Resolve drag-lint.exe -- prefer Win64 build for heavy jobs. }
  ExePath:= DLExe64;

  { Prompt for the output CSV path. }
  Dlg:= TSaveDialog.Create(nil);
  try
    Dlg.Filter    := 'CSV files (*.csv)|*.csv';
    Dlg.DefaultExt:= 'csv';
    Dlg.FileName:= ChangeFileExt(ExtractFileName(ProjFile), '') + '-forms.csv';
    Dlg.InitialDir:= ExtractFilePath(ProjFile);
    if not Dlg.Execute then Exit;
    OutPath:= Dlg.FileName;
  finally
    Dlg.Free;
  end;

  { Multi-DB: project DB is FIRST (authoritative for form enumeration); any
    other active-scope DBs (e.g. a shared/library index) widen the caller-
    search scope so cross-DB launch chains are not misreported as dead. }
  var DbList: TArray<string>;
  try
    DbList:= ResolveActiveIndexDbs(LoadSettings);
  except
    SetLength(DbList, 0);
  end;
  var DbArgs: string:= '';
  if ProjDb <> '' then DbArgs:= Format(' --db "%s"', [ProjDb]);
  for var D in DbList do
    if not SameText(D, ProjDb) then DbArgs:= DbArgs + Format(' --db "%s"', [D]);

  CmdLine:= Format('"%s" forms-csv --project "%s"%s --out "%s"', [ExePath, ProjFile, DbArgs, OutPath]);
  { v0.65.1: enqueue on the R2 job queue instead of RunAndCaptureStdout on the UI
    thread (which froze the IDE for up to 2 minutes). Serialized with reindex /
    lint-all so they cannot collide on the project DB. }
  DLT('menu', 'enqueue(forms-csv): ' + CmdLine);
  var FJob: TDragLintJob:= TDragLintJob.Create;
  FJob.Kind     := jkFormsCsv;
  FJob.Title    := 'Forms CSV ' + ChangeFileExt(ExtractFileName(ProjFile), '');
  FJob.CmdLine  := CmdLine; { no coalesce: each run targets a distinct output path }
  FJob.TimeoutMs:= 120000;
  FJob.OnDone   :=
    procedure(AExit: Integer; AOut: string)
    begin
      if AExit <> 0 then
      begin
        IdeShowMessage('drag-lint: forms-csv failed. See plugin log.');
        Exit;
      end;
      WarnIfStaleFormsCsv(OutPath);
      DLOpenInEditor(OutPath);
    end;
  JobQueue.Enqueue(FJob);
end; // procedure

{ ---- menu registration ---- }

function AddWrappedItem(AParent: TMenuItem; const ACaption: string; AProc: TMenuProc): TMenuItem;
var
  W: TMenuActionWrapper;
begin
  Result:= TMenuItem.Create(AParent);
  Result.Caption:= ACaption;
  W:= TMenuActionWrapper.Create(AProc);
  GWrappers.Add(W);
  Result.OnClick:= W.HandleClick;
  AParent.Add(Result);
end;

{ As AddWrappedItem, but the click hands AProc the index bound here, so the
  handler never depends on the click's Sender or the item's Tag. }
function AddIndexedItem(AParent: TMenuItem; const ACaption: string; AProc: TMenuIndexProc;
  AIndex: Integer): TMenuItem;
var
  W: TMenuActionWrapper;
begin
  Result:= TMenuItem.Create(AParent);
  Result.Caption:= ACaption;
  W:= TMenuActionWrapper.CreateIndexed(AProc, AIndex);
  GWrappers.Add(W);
  Result.OnClick:= W.HandleClick;
  AParent.Add(Result);
end;

{ v0.42: menu separator line. }
function AddSeparator(AParent: TMenuItem): TMenuItem;
begin
  Result:= TMenuItem.Create(AParent);
  Result.Caption:= '-';
  AParent.Add(Result);
end;

{ v0.42: a non-clickable section header (disabled caption) used to label the
  diagnostics/test block at the bottom of the menu. }
function AddSectionHeader(AParent: TMenuItem; const ACaption: string): TMenuItem;
begin
  Result:= TMenuItem.Create(AParent);
  Result.Caption:= ACaption;
  Result.Enabled:= False;
  AParent.Add(Result);
end;

{ v0.42: recursively find a menu item by Name anywhere under AParent. Used to
  remove a stale dock entry left by a prior install/reinstall before we add a
  fresh one, so View > Tool Windows never accumulates duplicates. }
function FindMenuItemByName(AParent: TMenuItem; const AName: string): TMenuItem;
var
  i: Integer;
begin
  Result:= nil;
  if AParent = nil then Exit;
  for i:= 0 to AParent.Count - 1 do
  begin
    if SameText(AParent[i].Name, AName) then Exit(AParent[i]);
    Result:= FindMenuItemByName(AParent[i], AName);
    if Result <> nil then Exit;
  end;
end;

{ v0.42: free every direct child of AParent whose (ampersand-stripped) caption
  equals ACaption. Used to purge any stale 'drag-lint' dock entries left under
  View > Tool Windows by a prior install that didn't (or couldn't) clean up,
  regardless of whether they had a Name set. }
procedure RemoveChildrenByCaption(AParent: TMenuItem; const ACaption: string);
var
  i: Integer;
  C: string ;
begin
  if AParent = nil then Exit;
  for i:= AParent.Count - 1 downto 0 do
  begin
    C:= StringReplace(AParent[i].Caption, '&', '', [rfReplaceAll]);
    if SameText(Trim(C), ACaption) then AParent[i].Free;
  end;
end;

{ v0.42: find a direct child menu item by its (ampersand-stripped) caption. }
function FindMenuChildByCaption(AParent: TMenuItem; const ACaption: string): TMenuItem;
var
  i: Integer;
  C: string ;
begin
  Result:= nil;
  if AParent = nil then Exit;
  for i:= 0 to AParent.Count - 1 do
  begin
    C:= StringReplace(AParent[i].Caption, '&', '', [rfReplaceAll]);
    if SameText(Trim(C), ACaption) then Exit(AParent[i]);
  end;
end;

{ v0.42: locate the IDE's "View > Tool Windows" submenu so we can register the
  dock panel there, alongside Structure / Project Manager / Messages -- the
  conventional home for dockable tool windows. Falls back to the View menu
  itself, then nil (caller keeps the top-level drag-lint entry). }
function FindViewToolWindowsMenu(const Services: INTAServices): TMenuItem;
var
  MainMenu: TMainMenu;
  ViewItem: TMenuItem;
begin
  Result:= nil;
  if Services = nil then Exit;
  MainMenu:= Services.MainMenu;
  if MainMenu = nil then Exit;
  ViewItem:= FindMenuChildByCaption(MainMenu.Items, 'View');
  if ViewItem = nil then Exit;
  Result:= FindMenuChildByCaption(ViewItem, 'Tool Windows');
  if Result = nil then Result:= ViewItem; { fall back to View itself }
end;

{ ---- v0.40.3: lint unsaved buffer -------------------------------------- }

function ReadActiveBufferText(out AFileName: string): string;
{ Snapshot the in-memory text of the active editor view via IOTAEditReader.
  Returns '' if no active view or buffer. Output is UTF-8 friendly because
  the IDE buffer is already AnsiString in the source charset; we read raw
  bytes and let drag-lint's parser handle encoding the same way it does
  for on-disk files. }
var
  ESS   : IOTAEditorServices         ;
  EV    : IOTAEditView               ;
  Reader: IOTAEditReader             ;
  Buf   : TBytes                     ;
  Pos   : Integer                    ;
  N     : Integer                    ;
  Tmp   : array[0..16383] of AnsiChar;
const
  Chunk = SizeOf(Tmp);
begin
  Result   := '';
  AFileName:= '';
  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then Exit;
  EV:= ESS.TopView;
  if EV        = nil then Exit;
  if EV.Buffer = nil then Exit;
  AFileName:= EV.Buffer.FileName;
  Reader   := EV.Buffer.CreateReader;
  if Reader = nil then Exit;

  SetLength(Buf, 0);
  Pos:= 0;
  { v0.46: read to true EOF -- GetText can short-read mid-buffer, so the old
    `until N < CHUNK` truncated the snapshot (see LiveDiagnostics.ActiveBufferText). }
  repeat
    N:= Reader.GetText(Pos, Tmp, Chunk);
    if N <= 0 then Break;
    SetLength(Buf, Length(Buf) + N);
    Move(Tmp[0], Buf[Length(Buf) - N], N);
    Inc(Pos, N);
  until False;

  if Length(Buf) > 0 then Result:= TSourcePage.EditorText(Buf);
end; // function

procedure InvokeLintBuffer(Sender: TObject);
var
  FilePath : string             ;
  BufText  : string             ;
  Ext      : string             ;
  TmpPath  : string             ;
  ExePath  : string             ;
  CmdLine  : string             ;
  TmpStream: TFileStream        ;
  Bytes    : TBytes             ;
  SI       : TStartupInfoW      ;
  PI       : TProcessInformation;
  CmdLineW : array of WideChar  ;
begin
  BufText:= ReadActiveBufferText(FilePath);
  if BufText = '' then
  begin
    IdeShowMessage(PluginBuildTag + #13#10#13#10 + 'drag-lint: no active editor buffer to lint.');
    Exit;
  end;

  Ext:= ExtractFileExt(FilePath);
  if Ext = '' then Ext:= '.pas';
  TmpPath:= TPath.Combine(TPath.GetTempPath, Format('drag-lint-buffer-%d%s', [GetTickCount, Ext]));

  Bytes:= TEncoding.UTF8.GetBytes(BufText);
  try
    TmpStream:= TFileStream.Create(TmpPath, fmCreate);
    try
      if Length(Bytes) > 0 then TmpStream.WriteBuffer(Bytes[0], Length(Bytes));
    finally
      TmpStream.Free;
    end;
  except
    on E: Exception do
    begin
      IdeShowMessage('drag-lint: could not write buffer snapshot: ' + E.Message);
      Exit;
    end;
  end;

  ExePath:= DLExe64;
  if not DLEngineFound(ExePath) then Exit;

  { Spawn detached: drag-lint lint <tmp> --json. We don't capture stdout
    in v0.40.3a -- the diagnostic-publish path will be wired in v0.40.4
    after we add a one-shot --output <jsonfile> flag to drag-lint. Today
    the user sees results in the Messages pane via the spawn fall-through. }
  FillChar(SI, SizeOf(SI), 0);
  SI.cb:= SizeOf(SI);
  FillChar(PI, SizeOf(PI), 0);
  CmdLine:= Format('"%s" lint "%s"', [ExePath, TmpPath]);
  SetLength(CmdLineW, Length(CmdLine) + 1);
  Move(PChar(CmdLine)^, CmdLineW[0], (Length(CmdLine) + 1) * SizeOf(WideChar));
  if CreateProcessW(nil, @CmdLineW[0], nil, nil, False, CREATE_NO_WINDOW or DETACHED_PROCESS, nil, nil, SI, PI) then
  begin
    CloseHandle(PI.hProcess);
    CloseHandle(PI.hThread );
  end;

  QueueOwned(
    procedure var MS: IOTAMessageServices; begin if Supports(BorlandIDEServices, IOTAMessageServices,
        MS) then MS.AddTitleMessage(Format( 'drag-lint: linted buffer snapshot of %s (-> %s)', [ExtractFileName(FilePath), ExtractFileName(TmpPath)])); end
  );
end; // procedure

type
  { A single parsed finding, retained so the clipboard text can be sorted by
    source position -- the raw `drag-lint lint` output is grouped by RULE, not by
    line, so pasting it verbatim did not match the line-ordered Diagnostics pane. }
  TCopyDiagRow = record
    LineNo: Integer;
    ColNo : Integer;
    Text  : string ; { the pre-formatted "file(l,c): tag rule: msg" clipboard line }
  end;

procedure InvokeCopyDiagnostics(Sender: TObject);
{ v0.46: lint the active SAVED file ON DEMAND (off the main thread), copy the findings to
  the clipboard (for pasting to an AI) AND publish them to the cache + repaint so
  the gutter/inline markers light up. This is independent of the background
  live-diagnostics runner -- it always reflects the file on disk right now.
  Clipboard rows are SORTED by (line, column) so the pasted list reads top-to-
  bottom like the file / the Diagnostics pane (the engine emits them grouped by
  rule). The gutter cache is keyed by range, so it needs no ordering. }
var
  ES      : IOTAEditorServices ;
  EV      : IOTAEditView       ;
  FilePath: string             ;
  Exe     : string             ;
  CmdLine : string             ;
begin
  FilePath:= '';
  if Supports(BorlandIDEServices, IOTAEditorServices, ES) and (ES <> nil) then
  begin
    EV:= ES.TopView;
    if (EV <> nil) and (EV.Buffer <> nil) then FilePath:= EV.Buffer.FileName;
  end;
  if (FilePath = '') or not FileExists(FilePath) then
  begin
    IdeShowMessage('drag-lint: no active SAVED file to lint. Save the file (Ctrl+S) first.');
    Exit;
  end;

  { Prefer the Win64 engine (avoids 32-bit OOM on large indexes). }
  Exe:= DLExe64;

  CmdLine:= Format('"%s" lint "%s"', [Exe, FilePath]);
  { IDE-MAINTHREAD-CLI: a lint of a large unit froze the IDE until it answered. }
  RunCliAsync(CmdLine,
    procedure(ExitCode: Integer; const Output: string)
    const
      { DiagnosticSeverity, LSP numbering: what the paint cache stores }
      LSP_SEV_ERROR = 1;
      LSP_SEV_WARNING = 2;
      LSP_SEV_INFO = 3;
      LSP_SEV_HINT = 4;
    var
      Line    : string             ;
      Loc     : string             ;
      Loc2    : string             ;
      ColStr  : string             ;
      LineStr : string             ;
      Tag     : string             ;
      Rest    : string             ;
      Rule    : string             ;
      Msg     : string             ;
      ClipText: string             ;
      Lines   : TStringList        ;
      SB      : TStringBuilder     ;
      Rows    : TList<TCopyDiagRow>;
      Row     : TCopyDiagRow       ;
      i       : Integer            ;
      LBracket: Integer            ;
      RBracket: Integer            ;
      ColonLine: Integer            ;
      ColonCol: Integer            ;
      P       : Integer            ;
      LineNo  : Integer            ;
      ColNo   : Integer            ;
      Count   : Integer            ;
      SevInt  : Integer            ;
      Params  : TJSONObject        ;
      DObj    : TJSONObject        ;
      RangeObj: TJSONObject        ;
      StartObj: TJSONObject        ;
      EndObj  : TJSONObject        ;
      Arr     : TJSONArray         ;
    begin

      Lines := TStringList        .Create;
      SB    := TStringBuilder     .Create;
      Rows  := TList<TCopyDiagRow>.Create;
      Params:= TJSONObject        .Create;
      Arr   := TJSONArray         .Create;
      try
        Lines.Text:= Output;
        Count:= 0;
        for i:= 0 to Lines.Count - 1 do
        begin
          Line:= Lines[i];
          LBracket:= Pos('[', Line);
          RBracket:= Pos(']', Line);
          if (LBracket = 0) or (RBracket = 0) or (RBracket < LBracket) then Continue; { not a finding line }
          Loc:= Trim(Copy(Line, 1, LBracket - 1));
          ColonCol:= LastDelimiter(':', Loc);
          if ColonCol <= 1 then Continue;
          ColStr:= Copy(Loc, ColonCol + 1, MaxInt);
          Loc2:= Copy(Loc, 1, ColonCol - 1);
          ColonLine:= LastDelimiter(':', Loc2);
          if ColonLine <= 1 then Continue;
          LineStr:= Copy(Loc2, ColonLine + 1, MaxInt);
          Tag:= LowerCase(Copy(Line, LBracket + 1, RBracket - LBracket - 1));
          Rest:= Trim(Copy(Line, RBracket + 1, MaxInt));
          P:= Pos(':', Rest);
          if P > 0 then
          begin
            Rule:= Trim(Copy(Rest, 1, P - 1));
            Msg:= Trim(Copy(Rest, P + 1, MaxInt));
          end
          else
          begin
            Rule:= '';
            Msg:= Rest;
          end;
          LineNo:= StrToIntDef(Trim(LineStr), 1);
          ColNo := StrToIntDef(Trim(ColStr ), 1);

          { Collect the clipboard row; sorted by (line, col) after the loop so the
            pasted list is in file order, not the engine's rule-grouped order. }
          Row.LineNo:= LineNo;
          Row.ColNo := ColNo ;
          Row.Text  := Format('%s(%d,%d): %s %s: %s', [FilePath, LineNo, ColNo, Tag, Rule, Msg]);
          Rows.Add(Row);
          Inc(Count);

          { cache entry (LSP-style, 0-based) so EditViewNotifier paints it }
          SevInt:= if Tag.Contains('error') then LSP_SEV_ERROR
            else if Tag.Contains('warn') then LSP_SEV_WARNING
            else if Tag.Contains('hint') then LSP_SEV_HINT
            else LSP_SEV_INFO;
          StartObj:= TJSONObject.Create;
          StartObj.AddPair('line'     , TJSONNumber.Create(LineNo - 1));
          StartObj.AddPair('character', TJSONNumber.Create(ColNo  - 1));
          EndObj:= TJSONObject.Create;
          EndObj.AddPair('line', TJSONNumber.Create(LineNo - 1));
          EndObj.AddPair('character', TJSONNumber.Create(ColNo + 1));
          RangeObj:= TJSONObject.Create;
          RangeObj.AddPair('start', StartObj);
          RangeObj.AddPair('end'  , EndObj  );
          DObj:= TJSONObject.Create;
          DObj.AddPair('range', RangeObj);
          DObj.AddPair('severity', TJSONNumber.Create(SevInt));
          DObj.AddPair('source' , 'lint');
          DObj.AddPair('code'   , Rule  );
          DObj.AddPair('message', Msg   );
          Arr.AddElement(DObj);
        end; // for

        { Sort the clipboard rows by (line, column) -- stable enough for the pane to
          match -- then emit them in file order. }
        Rows.Sort(TComparer<TCopyDiagRow>.Construct(
          function(const L, R: TCopyDiagRow): Integer
          begin
            Result:= L.LineNo - R.LineNo;
            if Result = 0 then Result:= L.ColNo - R.ColNo;
          end));
        for var Item in Rows do
          SB.AppendLine(Item.Text);

        Params.AddPair('diagnostics', Arr   ); { Arr ownership -> Params }
        Cache .Update (FilePath     , Params);
        if (ES <> nil) and (ES.TopView <> nil) then
        try ES.TopView.Paint; except on E: Exception do DLT('diag', 'repaint failed: ' + E.Message); end;

        if Count = 0 then IdeShowMessage(Format('drag-lint: no diagnostics for %s.', [ExtractFileName(FilePath)]))
        else
        begin
          ClipText:= Format('drag-lint diagnostics for %s (%d):'#13#10'%s', [ExtractFileName(FilePath), Count, SB.ToString]);
          Vcl.Clipbrd.Clipboard.AsText:= ClipText;
          IdeShowMessage(Format( 'drag-lint: %d diagnostic(s) copied to the clipboard and shown in the gutter.', [Count]));
        end;
      finally
        SB.Free;
        Rows.Free;
        Lines.Free;
        Params.Free; { frees Arr + child objects }
      end; // try
    end, COPY_DIAG_STALL_MS);
end; // procedure

procedure InvokeOpenLog(Sender: TObject);
var
  LogPath: string;
begin
  LogPath:= GetPluginLogPath;
  if not FileExists(LogPath) then
  begin
    IdeShowMessage(PluginBuildTag + #13#10#13#10 + 'No log yet at:'#13#10 + LogPath + #13#10#13#10 + 'The log is created on first plugin LSP invocation.');
    Exit;
  end;
  ShellExecute(0, 'open', PChar(LogPath), nil, nil, SW_SHOWNORMAL);
end;

{ AutoPullStagedExe WAS HERE, and is deliberately gone (2026-08-26).

  It copied C:\TEMP1\bpl_staging\drag-lint.exe over <bpl-dir>\drag-lint.exe on
  every RegisterDragLintMenu. The staged file was drag-lint 0.41.0-alpha of
  2026-06-10 -- ten weeks stale against a current engine, and nothing said so.

  TWO THINGS MADE IT HARMFUL RATHER THAN MERELY STALE.

  Its skip test -- staged is not newer than deployed -- only applies when the
  deployed file EXISTS. Removing the stale engine therefore caused an
  UNCONDITIONAL re-copy: the cleanup re-armed the trap it was cleaning up, and
  did it 13 seconds before the next resolution read the result.

  And it deployed into the BPL directory, which is where LoadSettings used to
  look when expanding a bare exe name, so whatever it planted BECAME the engine
  every heavy command spawned.

  Together that is how Rebuild Index for This Project came to fail with
  Unknown argument: --platform against an engine that had never heard of the
  flag, while the command line was correct all along.

  Owner ruling 2026-08-26 stands: there is no 32-bit engine, so nothing should
  be planting one beside a 32-bit BPL. Staging a BPL is deploy-staged.bat's
  job, and it stays manual and visible. }

procedure InvokeDockPanel(Sender: TObject);
begin
  ShowDragLintDock;
end;

procedure InvokeGraphWindow(Sender: TObject);
begin
  ShowDragLintGraph;
end;

procedure InvokeCallView(Sender: TObject);
begin
  ShowDragLintCallView;
end;

{ ============================================================================
  v0.46: surface the analysis/refactor/export CLI commands on the menu.
  Shared helpers keep each handler tiny: resolve the engine, run a command,
  open its text/CSV output in the IDE editor.
  ============================================================================ }

{ The engine of the plugin: the Win64 build (..\dll-win64\drag-lint.exe) for heavy,
  long-running jobs (lint-all). The 32-bit IDE design package spawns drag-lint
  as a SEPARATE child process over a pipe, so the child's bitness is independent
  of the IDE; the Win64 exe is faster and does not OOM on large indexes, and it
  carries its own correct x64 tree-sitter DLLs. v0.86: delegates to the shared
  resolver (single Win64-first policy for every spawn site); kept as a distinct
  function name so callers don't churn. }


function DLExe64: string;
begin
  Result:= EngineExeOrEmpty;
end;

procedure OpenInEditorNow(const AFilePath: string);
var
  AS_: IOTAActionServices;
begin
  if (AFilePath <> '') and FileExists(AFilePath) and Supports(BorlandIDEServices, IOTAActionServices, AS_) then
  begin
    AS_.OpenFile(AFilePath);
    { 1.70 STALE-REPORT-TAB: OpenFile only brings an open tab to the front, with its old text;
      a report written again is reloaded (never a source file, never a modified tab) }
    if IsReportOutputFile(AFilePath, TPath.GetTempPath) then ReloadOpenFile(AFilePath);
  end;
end;

procedure DLOpenInEditor(const AFilePath: string);
begin
  var FileName: string:= AFilePath;
  RunInMessageLoop(procedure begin OpenInEditorNow(FileName); end);
end;

const
  { A menu report's default limit; a caller with a longer job passes its own. }
  REPORT_TIMEOUT_MS = 180000;

{ Run "exe <tail>", capture stdout, write to %TEMP%\<base>, open it in the IDE.
  ATimeoutMs: the engine's limit (E18 T15: cycles --fix passes CYCLE_FIX_TIMEOUT_MS). AThenOpen: a file the command writes, opened too. }
procedure DLRunReport(const ACmdTail, ABaseName: string; ATimeoutMs: Integer = REPORT_TIMEOUT_MS; const AThenOpen: string = '');
var
  Cmd    : string;
  OutPath: string;
begin
  { v0.46 review (M): run the engine OFF the main thread so a slow/hung command
    (cap ATimeoutMs) does not freeze the IDE. The worker only runs the subprocess +
    writes a temp file (both thread-safe, no OTAPI); the editor open (OTAPI) is
    marshalled back to the main thread via TThread.Queue -- same pattern as
    LiveDiagnostics.TLiveRunner. Cmd/OutPath are locals captured (heap-promoted)
    by the closure, so they outlive this procedure's return. }
  Cmd:= Format('"%s" %s', [DLExe64, ACmdTail]);
  OutPath:= TPath.Combine(TPath.GetTempPath, ABaseName);
  DLT('menu', 'run(async): ' + Cmd);
  { find-unit, safe-delete, allow, document-all ... with --apply write source files }
  var Before: TDiskStamps:= nil;
  if ACmdTail.Contains(' --apply') then Before:= OpenFileStamps;
  CreateOwnedAnonymousThread(
    procedure
    var Output: string;
    begin
      Output:= '';
      try
        RunAndCaptureStdout(Cmd, Output, ATimeoutMs);
      except
        on E: Exception do Output:= 'drag-lint: command failed: ' + E.ClassName + ': ' + E.Message;
      end;
      if Trim(Output) = '' then Output:= '(no output -- the command produced nothing)';
      try TFile.WriteAllText(OutPath, Output); except end;
      QueueOwned(
        procedure
        begin
          ReloadAfterRun(Before);
          DLOpenInEditor(OutPath);
          DLOpenInEditor(AThenOpen);
        end);
    end).Start;
end; // procedure

function DLActivePas(out APath: string): Boolean;
var
  ESS: IOTAEditorServices;
  EV : IOTAEditView      ;
begin
  Result:= False;
  APath:= '';
  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then Exit;
  EV:= ESS.TopView;
  if (EV = nil) or (EV.Buffer = nil) then Exit;
  APath:= EV.Buffer.FileName;
  Result:= (APath <> '') and SameText(ExtractFileExt(APath), '.pas');
end;

{ Prompt for a qualified name, pre-filled with the identifier at the cursor. }
function DLAskQNameFrom(const ADefault: string; out AQ: string): Boolean;
begin
  AQ:= ADefault;
  Result:= IdeInputQuery('drag-lint', 'Qualified name (Unit.Type.Member):', AQ) and (Trim(AQ) <> '');
  { v0.46 review (security/robustness): a double-quote would break the
    "%s"-quoted engine argument. Reject it rather than mis-parse the command. }
  if Result and (AQ.Contains('"')) then
  begin
    IdeShowMessage('drag-lint: the name must not contain a double-quote (").');
    Result:= False;
  end;
end;

function DLAskQName(out AQ: string): Boolean;
begin
  Result:= DLAskQNameFrom(IdentifierAtCursor, AQ);
end;

function DLUriToPath(const AUri: string): string;
begin
  Result:= AUri;
  if Result.StartsWith('file:///') then Result:= Copy(Result, 9, MaxInt)
  else if Result.StartsWith('file://') then Result:= Copy(Result, 8, MaxInt);
  Result:= StringReplace(Result, '/'  , '\', [rfReplaceAll]);
  Result:= StringReplace(Result, '%20', ' ', [rfReplaceAll]);
end;

{ Open the SOURCE (code) view of AFile and jump to ALine (mirrors the
  Find-Usages nav fix so a form unit lands on the .pas, not the designer). }
procedure NavigateToSourceNow(const AFile: string; ALine: Integer);
var
  MS  : IOTAModuleServices;
  Mod_: IOTAModule        ;
  Ed  : IOTAEditor        ;
  Src : IOTASourceEditor  ;
  ESS : IOTAEditorServices;
  EV  : IOTAEditView      ;
  i   : Integer           ;
begin
  if (AFile = '') or not FileExists(AFile) then Exit;
  if Supports(BorlandIDEServices, IOTAModuleServices, MS) then
  begin
    Mod_:= MS.OpenModule(AFile);
    if Mod_ <> nil then
      for i:= 0 to Mod_.GetModuleFileCount - 1 do
      begin
        Ed:= Mod_.GetModuleFileEditor(i);
        if Supports(Ed, IOTASourceEditor, Src) then
        begin
          Src.Show;
          Break;
        end;
      end;
  end;
  if Supports(BorlandIDEServices, IOTAEditorServices, ESS) then
  begin
    EV:= ESS.TopView;
    if (EV <> nil) and (ALine > 0) then
    begin
      EV.Position.GotoLine(ALine);
      EV.Paint;
    end;
  end;
end; // procedure

procedure DLNavigateToSource(const AFile: string; ALine: Integer);
begin
  var FileName: string:= AFile;
  RunInMessageLoop(procedure begin NavigateToSourceNow(FileName, ALine); end);
end;

{ v8: resolve a qualified name to its absolute source path via the index -- the
  query JSON now carries "file". '' if not found in ADb. Used by the hover
  def-row click so it navigates for project AND library defs while the popup
  display stays clean (the path is resolved on click, never shown). }
{ The `file` of the first row of a `query --qname --json` answer; '' when none. }
function DLParseQnameFile(const AOutput: string): string;
var
  V  : TJSONValue ;
  Arr: TJSONArray ;
  Obj: TJSONObject;
  P  : Integer    ;
begin
  Result:= '';
  P:= JsonDocStart(AOutput); { skip the stderr notes / "(loaded defaults...)" banner before the document }
  if P <= 0 then Exit;
  V:= nil;
  try V:= TJSONObject.ParseJSONValue(Copy(AOutput, P, MaxInt)); except on E: Exception do DLT('hover', 'qname answer unreadable: ' + E.Message); end;
  try
    if (V is TJSONArray) then
    begin
      Arr:= V as TJSONArray;
      if Arr.Count > 0 then
      begin
        Obj:= Arr[0] as TJSONObject;
        Obj.TryGetValue<string>('file', Result);
      end;
    end;
  finally
    V.Free;
  end;
end; // function

{ Looks AQName up in ADbs[AIndex..], in order, off the main thread (IDE-MAINTHREAD-CLI),
  and hands ANext the first file that exists; '' when no index has it. }
procedure DLResolveQnameFileThen(const AQName: string; const ADbs: TArray<string>; AIndex: Integer; const ANext: TProc<string>);
const
  QNAME_QUERY_STALL_MS = 15000;
begin
  if AIndex > High(ADbs) then
  begin
    ANext('');
    Exit;
  end;
  if (AQName = '') or (ADbs[AIndex] = '') or not FileExists(ADbs[AIndex]) then
  begin
    DLResolveQnameFileThen(AQName, ADbs, AIndex + 1, ANext);
    Exit;
  end;
  var QName: string:= AQName;
  var Dbs: TArray<string>:= ADbs;
  var Next: TProc<string>:= ANext;
  GEditorCommandRun.Start(Format('"%s" query --qname "%s" --db "%s" --json', [DLExe64, AQName, ADbs[AIndex]]), QNAME_QUERY_STALL_MS,
    procedure(AExitCode: Integer; const AOutput: string)
    var
      Found: string;
    begin
      Found:= DLParseQnameFile(AOutput);
      if (Found <> '') and FileExists(Found) then Next(Found)
      else DLResolveQnameFileThen(QName, Dbs, AIndex + 1, Next);
    end);
end; // procedure

{ ---- Uses & Dependencies ---- }

procedure InvokeCircularUses(Sender: TObject);
var
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no active project index (DB) found.');
    Exit;
  end;
  DLRunReport(Format('cycles --db "%s" --plan --edges --causes --format text', [Db]), 'drag-lint-circular-uses.txt');
end;

{ E18 Task 15: the mechanical fix, as a DRY RUN only (no --cycle: the engine
  picks the SCC) -- the same rule as InvokeUsesFix below: no --apply from a menu click. The reviewed,
  one-SCC apply is the Uses & Deps tab's "Circular uses" section. Save first:
  the engine plans and compiles from the files on disk. }
procedure InvokeCircularUsesFix(Sender: TObject);
var
  Db, Proj: string; MS: IOTAModuleServices;
begin
  if Supports(BorlandIDEServices, IOTAModuleServices, MS) then MS.SaveAll;
  Db  := ResolvePrimaryIndexDb;
  Proj:= GetActiveProjectFile;
  if (Db = '') or (Proj = '') then
  begin
    IdeShowMessage('drag-lint: no project/index found.');
    Exit;
  end;
  DLRunReport(CycleFixMenuArgs(Proj, Db, GetActivePlatformForLibrary), 'drag-lint-circular-uses-fix.txt', CYCLE_FIX_TIMEOUT_MS);
end;

procedure InvokeUsesAudit(Sender: TObject);
var
  Pas, Db: string; MS: IOTAModuleServices;
begin
  if not DLActivePas(Pas) then
  begin
    IdeShowMessage('drag-lint: open a .pas unit first.');
    Exit;
  end;
  if Supports(BorlandIDEServices, IOTAModuleServices, MS) then MS.SaveAll;
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index (DB).');
    Exit;
  end;
  DLRunReport(Format('uses-audit "%s" --db "%s" --format text', [Pas, Db]), 'drag-lint-uses-audit.txt');
end;

procedure InvokeUsesFix(Sender: TObject);
var
  Pas, Db, Proj: string; MS: IOTAModuleServices;
begin
  if not DLActivePas(Pas) then
  begin
    IdeShowMessage('drag-lint: open a .pas unit first.');
    Exit;
  end;
  if Supports(BorlandIDEServices, IOTAModuleServices, MS) then MS.SaveAll;
  Db:= ResolvePrimaryIndexDb;
  Proj:= GetActiveProjectFile;
  if (Db = '') or (Proj = '') then
  begin
    IdeShowMessage('drag-lint: no project/index found.');
    Exit;
  end;
  { report-only preview (no --apply): compiler-verified moves + removals. }
  DLRunReport(Format('uses-fix "%s" --project "%s" --db "%s"', [Pas, Proj, Db]), 'drag-lint-uses-fix-preview.txt');
end;

{ THE REVIEWED-FIX SURFACE. The two verbs with an --apply path (uses-fix,
  reconcile-project) are exposed here as a per-item checklist rather than as
  more report items, because an all-or-nothing rewrite of a uses clause or of
  two project files is not something to put behind a menu click. The tab
  passes the ticked names as --only; the ENGINE still owns the edit. }
procedure InvokeUsesDepsTab(Sender: TObject);
begin
  ShowDragLintDockUsesDeps;
end;

{ deps-report SHIPPED WITH NO MENU ITEM AT ALL, on a submenu called "Uses &&
  Dependencies" -- found while mapping every item to its verb (2026-09-07).
  Project-scoped, so it sits in the project group. }
procedure InvokeDepsReport(Sender: TObject);
var
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  DLRunReport(Format('deps-report --db "%s" --depth 3 --format text', [Db]), 'drag-lint-deps-report.txt');
end;

procedure InvokeReconcileProject(Sender: TObject);
var
  Proj: string; MS: IOTAModuleServices;
begin
  if Supports(BorlandIDEServices, IOTAModuleServices, MS) then MS.SaveAll;
  Proj:= GetActiveProjectFile;
  if Proj = '' then
  begin
    IdeShowMessage('drag-lint: no active project.');
    Exit;
  end;
  DLRunReport(Format('reconcile-project "%s"', [Proj]), 'drag-lint-reconcile.txt');
end;

procedure InvokeUsesReportCsv(Sender: TObject);
var
  Db    : string;
  OutCsv: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  OutCsv:= TPath.Combine(TPath.GetTempPath, 'drag-lint-uses-report.csv');
  DLRunReport(Format('uses-report --output "%s" --db "%s"', [OutCsv, Db]), 'drag-lint-uses-report-log.txt', REPORT_TIMEOUT_MS, OutCsv);
end;

procedure InvokeImpact(Sender: TObject);
var
  Q : string;
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  if not DLAskQName(Q) then Exit;
  DLRunReport(Format('impact --qname "%s" --db "%s" --depth 3 --format text', [Q, Db]), 'drag-lint-impact.txt');
end;

{ v8: Spring4D DI + DFM event wiring for the symbol under the cursor. For an
  interface name: implementations (+lifetime) + resolve-sites. For a form/class:
  its methods bound to component events. Put the caret on the interface or form
  name before invoking. }
procedure InvokeWiring(Sender: TObject);
var
  Q    : string;
  Db   : string;
  DbArg: string;
begin
  if not DLAskQName(Q) then Exit;
  { Pass --db only when the conventional <Project>.sqlite exists; otherwise omit
    it and let the engine resolve the index from the manifest (like hover/find-
    usages), which handles projects whose index lives elsewhere (e.g. ORM3 ->
    ...\ORM3\drag-lint.sqlite, not ...\CLIENT\Micronite2027.sqlite). }
  Db:= ResolvePrimaryIndexDb;
  if (Db <> '') and FileExists(Db) then DbArg:= Format(' --db "%s"', [Db])
  else DbArg:= '';
  DLRunReport(Format('wiring --qname "%s"%s --format text', [Q, DbArg]), 'drag-lint-wiring.txt');
end;

{ Forward: the text renderer is implementation-only and is declared just
  below, but the chooser has to sit beside it to read as one feature.
  (The Messages renderer needs no forward -- it is in the interface.) }
procedure InvokeReverseCallTree(Sender: TObject); forward;

{ ONE MENU ITEM, TWO RENDERERS. `Reverse Call Tree (who calls this, N-deep)`
  and `Reverse Call Tree (clickable, Messages window)` were two menu entries
  for ONE report, differing only in where the output lands. That is a
  destination, not a different question, and asking the user to pick a
  renderer before they have seen the answer is the same organised-by-how-it-
  is-computed confusion this menu split exists to remove.

  Both renderers are KEPT and still separately callable -- the Messages one
  has its own keystroke binding -- so nothing is lost; only the menu
  collapses. Cancel means cancel: falling through to a default destination
  would make the dialog decoration. }
procedure InvokeReverseCallTreeChoose(Sender: TObject);
begin
  case IdeMessageDlg('Reverse call tree -- where should it go?' + sLineBreak + sLineBreak +
                  'Yes = IDE Messages window (clickable; double-click jumps to the call site)' + sLineBreak +
                  'No  = text report in an editor buffer',
                  mtConfirmation, [mbYes, mbNo, mbCancel], 0) of
    mrYes: InvokeReverseCallTreeMessages(Sender);
    mrNo : InvokeReverseCallTree        (Sender);
  end;
end;

/// <summary>Reverse call tree for the symbol under the cursor: who calls X, and who
/// calls them, N-deep, with call sites and cycle markers. Text into an editor buffer
/// (graphical in-dock rendering is a filed TODO).</summary>
procedure InvokeReverseCallTree(Sender: TObject);
var
  Q : string;
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  if not DLAskQName(Q) then Exit;
  DLRunReport(Format('reverse-calltree --qname "%s" --db "%s" --depth 3 --format text', [Q, Db]), 'drag-lint-reverse-calltree.txt');
end;

/// <summary>Reverse call tree for the symbol under the cursor, emitted to the IDE
/// Messages window: each node is a clickable AddToolMessage (double-click jumps to
/// the call site). Runs reverse-calltree --format json off-thread (mirrors
/// DLRunReport's async discipline: background CreateProcess + capture, then
/// TThread.Queue marshals the OTA IOTAMessageServices calls back onto the main
/// thread, since OTA is not thread-safe), then posts the tree on the main thread.
/// Complements InvokeReverseCallTree (which writes text to an editor buffer).
/// Text convention: each row reads "&lt;node.qname> calls &lt;parent.qname>" (a node in
/// "callers" is a caller of its parent), indented 2 spaces per tree depth; the
/// clickable target (file/line) is the NODE's own call site -- where its call into
/// the parent lives. Robust to a missing/empty file (still posts the row, just
/// non-navigable), a nil parse (posts a friendly title message), and an empty
/// callers list (root has no callers -- posts "no callers found").</summary>
procedure InvokeReverseCallTreeMessages(Sender: TObject);
var
  Q : string;
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  if not DLAskQName(Q) then Exit;

  var Cmd: string:= Format('"%s" reverse-calltree --qname "%s" --db "%s" --depth 3 --format json', [DLExe64, Q, Db]);
  DLT('menu', 'run(async): ' + Cmd);
  CreateOwnedAnonymousThread(
    procedure
    var
      Output: string;
    begin
      Output:= '';
      try
        RunAndCaptureStdout(Cmd, Output, 180000);
      except
        on E: Exception do Output:= '';
      end;

      var Slice: string:= SliceJsonBracket(Output, '{', '}');
      var V: TJSONValue:= nil;
      if Slice <> '' then
        try V:= TJSONObject.ParseJSONValue(Slice); except V:= nil; end;

      { v.b: capture the parsed value (or nil) and marshal the OTA Messages calls
        onto the main thread. V is freed inside the queued procedure -- it must
        stay alive until then (anonymous-method closure keeps the reference). }
      QueueOwned(
        procedure
        var
          MS: IOTAMessageServices;

          { Recursively walk a "callers" array, posting one clickable row per
            node. AParentQName is the caller's callee (the node it calls into);
            ADepth drives the 2-space indent. }
          procedure WalkCallers(const AArr: TJSONArray; const AParentQName: string; ADepth: Integer; var APosted: Integer);
          var
            i        : Integer;
            NodeObj  : TJSONObject;
            NodeQName: string;
            NodeFile : string;
            NodeLine : Integer;
            NodeCycle: Boolean;
            Indent   : string;
            Text     : string;
            Kids     : TJSONArray;
          begin
            if AArr = nil then Exit;
            Indent:= StringOfChar(' ', ADepth * 2);
            for i:= 0 to AArr.Count - 1 do
            begin
              if (AArr[i] is not TJSONObject) then Continue;
              NodeObj:= AArr[i] as TJSONObject;
              NodeQName:= NodeObj.GetValue<string> ('qname', '');
              NodeFile := NodeObj.GetValue<string> ('file' , '');
              NodeLine := NodeObj.GetValue<Integer>('line' , 0 );
              NodeCycle:= False;
              NodeObj.TryGetValue<Boolean>('cycle', NodeCycle);
              Text:= Format('%s%s calls %s', [Indent, NodeQName, AParentQName]);
              if NodeCycle then Text:= Text + ' (cycle)';
              { Guard: an empty/missing file still gets a row (non-navigable)
                rather than being silently dropped -- the tree stays complete. }
              MS.AddToolMessage(NodeFile, Text, 'drag-lint', NodeLine, 0);
              Inc(APosted);
              if NodeCycle then Continue; // cycle marker only -- already expanded elsewhere
              if NodeObj.TryGetValue<TJSONArray>('callers', Kids) then
                WalkCallers(Kids, NodeQName, ADepth + 1, APosted);
            end;
          end;

        begin
          try
            if not Supports(BorlandIDEServices, IOTAMessageServices, MS) then Exit;
            try
              if V = nil then
              begin
                MS.AddTitleMessage(Format('drag-lint: reverse call tree for %s -- no result (symbol not found or command failed).', [Q]));
                Exit;
              end;
              if (V is not TJSONObject) then
              begin
                MS.AddTitleMessage(Format('drag-lint: reverse call tree for %s -- unexpected response.', [Q]));
                Exit;
              end;
              var Root: TJSONObject;
              if not (V as TJSONObject).TryGetValue<TJSONObject>('root', Root) then
              begin
                MS.AddTitleMessage(Format('drag-lint: reverse call tree for %s -- no result.', [Q]));
                Exit;
              end;
              var RootQName: string:= Root.GetValue<string>('qname', Q);
              MS.AddTitleMessage(Format('drag-lint: reverse call tree for %s -- double-click a row to jump to the call site.', [RootQName]));
              var Posted: Integer:= 0;
              var Callers: TJSONArray;
              if Root.TryGetValue<TJSONArray>('callers', Callers) then
                WalkCallers(Callers, RootQName, 1, Posted);
              if Posted = 0 then
                MS.AddTitleMessage(Format('drag-lint: no callers found for %s.', [RootQName]));
            except
              on E: Exception do MS.AddTitleMessage('drag-lint: reverse call tree failed: ' + E.ClassName + ': ' + E.Message);
            end;
          finally
            V.Free;
          end;
        end);
    end).Start;
end;

/// <summary>Runs ONE engine command under the progress window (marquee, elapsed seconds,
/// Cancel) of the Reports questions; the DB is held on the job queue so no reindex starts
/// under it.</summary>
/// <param name="ATitle">What is computed, shown in the window.</param>
/// <param name="ACmd">Full command line.</param>
/// <param name="ADb">The index the command reads; '' holds nothing.</param>
/// <param name="ADone">Called once on the main thread with the exit code and stdout;
/// never after Cancel or after closing the window.</param>
/// <remarks>Main thread only. Cancel kills this command's child tree and nothing else. ACaption replaces the window caption of the call
/// graph.</remarks>
procedure RunGraphStage(const ATitle, ACmd, ADb: string; const ADone: TCliRunDone; const ACaption: string = '');
const
  GRAPH_STALL_MS = 180000;
var
  Form: TDragLintReportProgressForm;
begin
  if ADb <> '' then JobQueue.HoldDb(ADb);
  Form:= TDragLintReportProgressForm.CreateRun(Application, ATitle, ACmd, GRAPH_STALL_MS,
    procedure(AExit: Integer; const AOut: string)
    begin
      if ADb <> '' then JobQueue.ReleaseDb(ADb);
      ADone(AExit, AOut);
    end,
    procedure
    begin
      if ADb <> '' then JobQueue.ReleaseDb(ADb);
    end);
  Form.Caption:= 'drag-lint Call Graph';
  if ACaption <> '' then Form.Caption:= ACaption;
  ApplyIdeTheme(Form, TDragLintReportProgressForm);
  Form.Show;
end;

{ ---- 1.69 SHOW-GRAPH: "Show as Graph" ----------------------------------------
  Owner 2026-12-11: the graph-shaped reports (Call Graph (Butterfly), Reverse Call Tree, Call Tree, Interface
  Implementors, Export Graph, Circular Uses) can be SEEN as a graph. The engine draws (`<verb> --render <folder>`:
  the shared DOT writer -- merged "xN" edges, Class.Method + unit labels, unit colours, highlighted root -- laid out
  by Graphviz); the plugin only shows the bundle: the drag-lint Chart window (drag-lint-view.exe / WebView2), else
  the PNG in the default viewer, else (no Graphviz) the .dot in the editor with the reason. }

const
  /// <summary>The depth of a Show as Graph menu click (the Call Graph tab passes its own 1/2/3).</summary>
  SHOW_GRAPH_MENU_DEPTH = 2;
  /// <summary>RenderGraphBundle's exit code when Graphviz could not draw.</summary>
  SHOW_GRAPH_NO_GRAPHVIZ = 3;

/// <summary>Runs `drag-lint &lt;AVerbTail&gt; --render &lt;new temp folder&gt;` under the progress window and shows
/// the bundle.</summary>
/// <param name="ATitle">The progress caption and the chart tab title.</param>
/// <param name="AVerbTail">The verb and its flags without the exe and without --render.</param>
/// <param name="ADb">The index the verb reads (held for the run).</param>
/// <param name="AStage">What the engine is doing, appended to the progress caption only ('' = none); e.g.
/// 'building cycle plan...' for Circular Uses, whose fix planner runs first (64 s on the DL index).</param>
/// <remarks>Main thread only. The run is asynchronous (the IDE stays responsive; the progress window has
/// Cancel). Exit 0: the Chart window when ChartPanelAvailable, else graph.png via the shell.
/// Exit 3 (no Graphviz): graph.dot opens in the editor and a message says how to install Graphviz. Anything
/// else: a message with the engine's output.</remarks>
procedure DLShowAsGraph(const ATitle, AVerbTail, ADb: string; const AStage: string = '');
var
  Dir, Cmd: string;
begin
  Dir:= TPath.Combine(TPath.Combine(TPath.GetTempPath, 'drag-lint-show-graph'), FormatDateTime('yyyymmdd-hhnnss-zzz', Now));
  Cmd:= Format('"%s" %s --render "%s"', [DLExe64, AVerbTail, Dir]);
  DLT('menu', 'show-as-graph: ' + Cmd);
  RunGraphStage(if AStage = '' then ATitle else ATitle + ' -- ' + AStage, Cmd, ADb,
    procedure(AExit: Integer; const AOut: string)
    begin
      if AExit = 0 then
      begin
        if ChartPanelAvailable then ShowChartBundle(Dir, ATitle, ctmNew, '')
        else ShellExecute(0, 'open', PChar(TPath.Combine(Dir, 'graph.png')), nil, nil, SW_SHOWNORMAL);
      end
      else if (AExit = SHOW_GRAPH_NO_GRAPHVIZ) and FileExists(TPath.Combine(Dir, 'graph.dot')) then
      begin
        DLOpenInEditor(TPath.Combine(Dir, 'graph.dot'));
        IdeShowMessage('drag-lint: Graphviz (dot.exe) was not found, so the graph opened as DOT text.' + sLineBreak +
          'Install Graphviz, or name dot.exe in the environment variable DRAGLINT_DOT or as "dot" in drag-lint''s settings.json.');
      end
      else IdeShowMessage('drag-lint: Show as Graph failed (exit ' + IntToStr(AExit) + '):' + sLineBreak + AOut);
    end);
end;

/// <summary>The Call Graph tab's hook (DockForm.GShowAsGraphHook): the butterfly of AQName as a graph.</summary>
/// <param name="AQName">The routine (the tab's root, or the right-clicked node).</param>
/// <param name="ADepth">1..3, from the tab's depth box.</param>
procedure DLShowButterflyAsGraph(const AQName: string; ADepth: Integer);
var
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  DLShowAsGraph('Call Graph ' + AQName,
    Format('butterfly --qname "%s" --depth %d --db "%s"', [AQName, ADepth, Db]), Db);
end;

/// <summary>Uses &amp; Dependencies &gt; Show as Graph &gt; Call Graph (Butterfly)...</summary>
procedure InvokeButterflyAsGraph(Sender: TObject);
var
  Q: string;
begin
  if not DLAskQName(Q) then Exit;
  DLShowButterflyAsGraph(Q, SHOW_GRAPH_MENU_DEPTH);
end;

/// <summary>Uses &amp; Dependencies &gt; Show as Graph &gt; Call Tree (callers or callees)...: reverse-calltree
/// --direction callers|callees.</summary>
procedure InvokeCallTreeAsGraph(Sender: TObject);
var
  Q, Db, Dir: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  if not DLAskQName(Q) then Exit;
  case IdeMessageDlg('Call tree direction?' + sLineBreak + sLineBreak + 'Yes = callers (who calls it)' + sLineBreak +
                  'No  = callees (what it calls)', mtConfirmation, [mbYes, mbNo, mbCancel], 0) of
    mrYes: Dir:= 'callers';
    mrNo : Dir:= 'callees';
  else
    Exit;
  end;
  DLShowAsGraph('Call Tree (' + Dir + ') ' + Q,
    Format('reverse-calltree --qname "%s" --direction %s --depth %d --db "%s"', [Q, Dir, SHOW_GRAPH_MENU_DEPTH, Db]), Db);
end;

/// <summary>Uses &amp; Dependencies &gt; Show as Graph &gt; Interface Implementors...</summary>
procedure InvokeImplementorsAsGraph(Sender: TObject);
var
  Q, Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  if not DLAskQName(Q) then Exit;
  DLShowAsGraph('Interface Implementors ' + Q, Format('implementors --target "%s" --db "%s"', [Q, Db]), Db);
end;

/// <summary>Uses &amp; Dependencies &gt; Show as Graph &gt; Circular Uses (cycles + the edge to break)...</summary>
procedure InvokeCircularUsesAsGraph(Sender: TObject);
var
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no active project index (DB) found.');
    Exit;
  end;
  DLShowAsGraph('Circular Uses', Format('cycles --db "%s"', [Db]), Db, 'building cycle plan...');
end;

/// <summary>Generate &amp; Export &gt; Show Graph (unit dependencies)...: graph --render.</summary>
procedure InvokeExportGraphAsGraph(Sender: TObject);
var
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  DLShowAsGraph('Unit Graph', Format('graph --db "%s"', [Db]), Db);
end;

{ ---- 2.0 Project Explorer ---- }

const
  EXPLORER_TITLE = 'Project Explorer';

/// <summary>Shows a written page: the drag-lint Chart window, else the default browser.</summary>
procedure ShowExplorerPage(const APage: string);
const
  SHELL_ERROR_MAX = 32; { ShellExecute: a result up to 32 is an error }
begin
  if ChartPanelAvailable then ShowChartBundle(APage, EXPLORER_TITLE, ctmNew, '')
  else if ShellExecute(0, 'open', PChar(APage), nil, nil, SW_SHOWNORMAL) <= SHELL_ERROR_MAX then
    IdeShowMessage('drag-lint: the browser did not open. The page is ' + APage);
end;

/// <summary>Shows the page of ADb; the engine writes it first when the index or the engine is newer.</summary>
/// <remarks>Written under a temporary name: a cancelled run must not leave half a page that looks current.</remarks>
procedure OpenExplorerPage(const ADb: string);
begin
  var Page: string:= ExplorerPagePath(ADb);
  if IsExplorerPageCurrent(Page, ADb, DLExe64) then
  begin
    ShowExplorerPage(Page);
    Exit;
  end;
  var Part: string:= Page + '.tmp';
  var Cmd: string:= ExplorerCmdLine(DLExe64, ADb, Part);
  DLT('menu', 'project explorer: ' + Cmd);
  RunGraphStage(EXPLORER_TITLE + ' -- writing the page', Cmd, ADb,
    procedure(AExit: Integer; const AOut: string)
    begin
      if AExit <> 0 then IdeShowMessage('drag-lint: no Project Explorer page was written.' + sLineBreak + ExplorerFailureMessage(AExit, AOut))
      else if MoveFileEx(PChar(Part), PChar(Page), MOVEFILE_REPLACE_EXISTING) then ShowExplorerPage(Page)
      else IdeShowMessage('drag-lint: the page could not be written to ' + Page + sLineBreak + SysErrorMessage(GetLastError));
    end, 'drag-lint ' + EXPLORER_TITLE);
end;

/// <summary>The index the Project Explorer shows for AProj: the manifest's, an existing project DB, else the project's
/// DbPathTemplate path -- never the platform library (ExplorerProjectDb has the contract).</summary>
/// <remarks>PLUGINFIX24 (EXPLIDE-LIB-NOINDEX): ResolvePrimaryIndexDb fell back to the library, so a project without an index
/// got the library's page instead of the "has no index yet" question.</remarks>
function ExplorerDbFor(const AProj: string): string;
var
  Settings  : TDragLintSettings;
  ManifestDb: string;
  Claimants : TArray<string>;  // dl:ok local-only-out-arg@8b8d -- REVIEWED 2026-12-23 PLUGINFIX24: ManifestDbForProject's out parameter; the Explorer needs only the unique answer, not who else claims the project
  Readers   : TArray<string>;
begin
  Settings:= LoadSettings;
  ManifestDb:= '';
  Readers:= nil;
  try
    if ManifestDbForProject(AProj, ManifestDb, Claimants) <> pdmUnique then ManifestDb:= '';
    Readers:= ResolveActiveIndexDbs(Settings);
  except
    on E: Exception do
    begin
      DLT('menu', 'project explorer: resolve failed: ' + E.Message);
      ManifestDb:= '';
      Readers:= nil;
    end;
  end;
  Result:= ExplorerProjectDb(ManifestDb, Readers, [GetPlatformAwareLibraryDbPath(Settings), DLLibraryDb] + Settings.IndexDbs,
    PrimaryDbForProject(AProj, Settings));
end;

/// <summary>Asks whether to index the project now; Yes queues the run in the background.</summary>
/// <returns>The button: mrYes after the run was queued, else mrNo or mrCancel.</returns>
function OfferExplorerIndex(const AText, AProj, ADb: string; AButtons: TMsgDlgButtons): Integer;
begin
  Result:= IdeMessageDlg('drag-lint: ' + AText, mtConfirmation, AButtons, 0);
  if Result = mrYes then JobQueue.Enqueue(BuildProjectIndexJob(DLExe64, AProj, ADb, ''));
end;

/// <summary>Generate &amp; Export &gt; Project Explorer...: the map of the active project as one page.</summary>
/// <remarks>Main thread only; the engine runs in the background. A missing index is offered to be built; for an old one the user
/// chooses between updating it and the page as the index is now.</remarks>
procedure InvokeProjectExplorer(Sender: TObject);
const
  AGAIN = 'Choose Project Explorer again when it has finished.';
var
  Proj, Db: string;
begin
  Proj:= GetActiveProjectFile;
  if Proj = '' then
  begin
    IdeShowMessage('drag-lint: Project Explorer shows the active project. Open a project first.');
    Exit;
  end;
  Db:= ExplorerDbFor(Proj);
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no index location was found for ' + Proj + '.');
    Exit;
  end;
  if not FileExists(DLExe64) then
  begin
    IdeShowMessage('drag-lint: drag-lint.exe was not found.');
    Exit;
  end;
  if not FileExists(Db) then
  begin
    OfferExplorerIndex(ExtractFileName(Proj) + ' has no index yet, so there is nothing to show.' + sLineBreak + sLineBreak +
      'Build it now, in the background? This can take some minutes. ' + AGAIN, Proj, Db, [mbYes, mbNo]);
    Exit;
  end;
  RunCliAsync(ExplorerFreshnessCmdLine(DLExe64, Db),
    procedure(AExit: Integer; const AOut: string)
    begin
      var Changed: Integer:= ExplorerChangedFiles(AOut);
      if (Changed = 0) or (OfferExplorerIndex(Format('the index of %s is old. Source files changed after it was built: %d.',
        [ExtractFileName(Proj), Changed]) + sLineBreak + sLineBreak + 'Yes = update the index now, in the background. ' + AGAIN +
        sLineBreak + 'No = open the page with the old state.', Proj, Db, [mbYes, mbNo, mbCancel]) = mrNo) then
        OpenExplorerPage(Db);
    end);
end;

{ ---- 2.2 Interactive Graph and Communities ---- }

const
  INTERACTIVE_GRAPH_TITLE = 'Interactive Graph';
  COMMUNITIES_TITLE = 'Communities';

/// <summary>Shows a written graph page in the drag-lint Chart window (a WebView2 tab); without the Chart window it opens in the default browser.</summary>
/// <param name="APage">Full path of the HTML page.</param>
/// <param name="ATitle">The tab title.</param>
/// <remarks>Main thread only. The Chart window is the embedded host the Project Explorer uses; its absence (no host exe, no WebView2) is not an error.</remarks>
procedure ShowGraphPage(const APage, ATitle: string);
const
  SHELL_ERROR_MAX = 32; { ShellExecute: a result up to 32 is an error }
begin
  if ChartPanelAvailable then ShowChartBundle(APage, ATitle, ctmNew, '')
  else if ShellExecute(0, 'open', PChar(APage), nil, nil, SW_SHOWNORMAL) <= SHELL_ERROR_MAX then
    IdeShowMessage('drag-lint: the browser did not open. The page is ' + APage);
end;

/// <summary>Checks project, index and engine for the 2.2 graph items.</summary>
/// <returns>True when all three exist; else a message was shown (or the build of the index was offered) and False is returned.</returns>
function ResolveGraphTarget(const AItem: string; out AProj, ADb: string): Boolean;
begin
  Result:= False;
  AProj:= GetActiveProjectFile;
  if AProj = '' then
  begin
    IdeShowMessage('drag-lint: ' + AItem + ' shows the active project. Open a project first.');
    Exit;
  end;
  ADb:= ResolvePrimaryIndexDb;
  if ADb = '' then
  begin
    IdeShowMessage('drag-lint: no index location was found for ' + AProj + '.');
    Exit;
  end;
  if not FileExists(DLExe64) then
  begin
    IdeShowMessage('drag-lint: drag-lint.exe was not found.');
    Exit;
  end;
  if not FileExists(ADb) then
  begin
    OfferExplorerIndex(ExtractFileName(AProj) + ' has no index yet, so there is nothing to show.' + sLineBreak + sLineBreak +
      'Build it now, in the background? This can take some minutes. Choose ' + AItem + ' again when it has finished.', AProj, ADb, [mbYes, mbNo]);
    Exit;
  end;
  Result:= True;
end;

/// <summary>Generate &amp; Export &gt; Interactive Graph...: the project's units as one clickable page in the Chart window (the default browser without it).</summary>
/// <remarks>Main thread only; the engine runs in the background. The page stands beside the index and is written again when the
/// index or the engine is newer. Written under a temporary name so a cancelled run leaves no half page.</remarks>
procedure InvokeInteractiveGraph(Sender: TObject);
var
  Proj, Db: string;
begin
  if not ResolveGraphTarget(INTERACTIVE_GRAPH_TITLE, Proj, Db) then Exit;
  var Page: string:= InteractiveGraphPagePath(Db);
  if IsExplorerPageCurrent(Page, Db, DLExe64) then
  begin
    ShowGraphPage(Page, INTERACTIVE_GRAPH_TITLE);
    Exit;
  end;
  var Part: string:= Page + '.tmp';
  var Cmd: string:= InteractiveGraphCmdLine(DLExe64, Db, Part);
  DLT('menu', 'interactive graph: ' + Cmd);
  RunGraphStage(INTERACTIVE_GRAPH_TITLE + ' -- writing the page', Cmd, Db,
    procedure(AExit: Integer; const AOut: string)
    begin
      if AExit <> 0 then IdeShowMessage('drag-lint: no Interactive Graph page was written.' + sLineBreak + GraphFailureMessage('graph', AExit, AOut))
      else if MoveFileEx(PChar(Part), PChar(Page), MOVEFILE_REPLACE_EXISTING) then ShowGraphPage(Page, INTERACTIVE_GRAPH_TITLE)
      else IdeShowMessage('drag-lint: the page could not be written to ' + Page + sLineBreak + SysErrorMessage(GetLastError));
    end, 'drag-lint ' + INTERACTIVE_GRAPH_TITLE);
end;

/// <summary>Uses &amp; Dependencies &gt; Communities...: the groups of units that use each other, as a page in the Chart window (the default browser without it).</summary>
/// <remarks>Main thread only; runs the communities verb on the active project's index and wraps its text in a page beside the index.</remarks>
procedure InvokeCommunities(Sender: TObject);
var
  Proj, Db: string;
begin
  if not ResolveGraphTarget(COMMUNITIES_TITLE, Proj, Db) then Exit;
  var Cmd: string:= CommunitiesCmdLine(DLExe64, Db);
  DLT('menu', 'communities: ' + Cmd);
  RunGraphStage(COMMUNITIES_TITLE + ' -- finding the groups', Cmd, Db,
    procedure(AExit: Integer; const AOut: string)
    begin
      if AExit <> 0 then
      begin
        IdeShowMessage('drag-lint: no Communities page was written.' + sLineBreak + GraphFailureMessage('communities', AExit, AOut));
        Exit;
      end;
      var Page: string:= CommunitiesPagePath(Db);
      try
        TFile.WriteAllText(Page, CommunitiesPageHtml(AOut, ChangeFileExt(ExtractFileName(Proj), '')), TEncoding.ASCII);
      except
        on E: Exception do
        begin
          IdeShowMessage('drag-lint: the page could not be written to ' + Page + sLineBreak + E.Message);
          Exit;
        end;
      end;
      ShowGraphPage(Page, COMMUNITIES_TITLE);
    end, 'drag-lint ' + COMMUNITIES_TITLE);
end;

/// <summary>Builds the butterfly call graph for AQName against ADb: reverse-calltree
/// --format json twice (callers, then --direction callees), each under the progress
/// window with Cancel (1.52 B39), then shows both slices in the dock's Call Graph tab via
/// ShowDragLintDockButterfly. Factored out of InvokeButterfly so other entry points (e.g.
/// the Structure form's context menu) can jump straight to the butterfly view without
/// re-prompting for a qname.</summary>
/// <remarks>Main thread only. Cancel at either stage shows nothing. A failed or empty
/// command shows "(0)" roots rather than an error, as before.</remarks>
procedure ShowButterflyForQName(const AQName, ADb: string);
var
  CmdC, CmdF: string;
begin
  CmdC:= Format('"%s" reverse-calltree --qname "%s" --db "%s" --depth 3 --format json', [DLExe64, AQName, ADb]);
  CmdF:= Format('"%s" reverse-calltree --qname "%s" --db "%s" --depth 3 --format json --direction callees', [DLExe64, AQName, ADb]);
  DLT('menu', 'butterfly(progress): ' + CmdC + ' | ' + CmdF);
  RunGraphStage(Format('Call graph %s -- callers', [AQName]), CmdC, ADb,
    procedure(AExitC: Integer; const AOutC: string)
    begin
      RunGraphStage(Format('Call graph %s -- callees', [AQName]), CmdF, ADb,
        procedure(AExitF: Integer; const AOutF: string)
        begin
          { ShowDragLintDockButterfly is the interface-exported wrapper that shows the dock
            and calls GDockFrame.PopulateButterfly (TDragLintDockFrame lives in DockForm.pas's
            implementation section). }
          ShowDragLintDockButterfly(AQName, SliceJsonBracket(AOutC, '{', '}'), SliceJsonBracket(AOutF, '{', '}'));
        end);
    end);
end;
/// <summary>Builds the butterfly call graph (callers + callees) for the symbol
/// under the caret (prompts for a qname) and shows it in the dock's Call Graph
/// tab. Shells drag-lint reverse-calltree --format json twice (callers, then
/// --direction callees) on a background thread, then marshals both JSON docs to
/// the dock via TThread.Queue. Bound to Ctrl+Alt+B and a Uses &amp; Dependencies
/// menu item.</summary>
procedure InvokeButterfly(Sender: TObject);
var
  Q : string;
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  if not DLAskQName(Q) then Exit;
  ShowButterflyForQName(Q, Db);
end;

{ Resolve the library index (where RTL/VCL/DevExpress units are indexed) --
  needed to map an undeclared identifier to the unit that defines it.

  2026-08-17: this WAS a hand-rolled probe beside the BPL -- library-Win32, then
  library-Win64, then drag-lint-library. On the current layout the per-platform
  indexes live under the manifest's outDir, NOT beside the BPL, so all three
  rungs missed the live files and every caller landed on a 1.5 GB leftover from
  before 2026-08-11 and answered from it silently.

  That was a SECOND resolver: DbResolver.GetPlatformAwareLibraryDbPath already
  reads the manifest outDir and picks the ACTIVE PROJECT's platform, and the
  hover / Find Usages / LSP paths were already using it. Two resolvers for one
  question is exactly the drift DbResolver's own header was written to end back
  in v0.40.3, so this delegates rather than repeating the probe. The BPL-relative
  candidates survive as GetLibraryDbPathEx's fallback, which is where they
  belong. }
function DLLibraryDb: string;
begin
  try
    Result:= GetPlatformAwareLibraryDbPath(LoadSettings);
  except
    Result:= '';
  end;
end;

function DLExistingLibraryDb: string;
begin
  Result:= DLLibraryDb;
  if (Result <> '') and not FileExists(Result) then Result:= '';
end;

{ Pull the unit name out of a diagnostic message like
  "...Undeclared identifier 'Foo' -- add unit Bar to the uses clause". }
function DLExtractAddUnit(const AMsg: string): string;
var
  P   : Integer;
  Q   : Integer;
  Tail: string ;
const
  MARK = 'add unit ';
begin
  Result:= '';
  P:= Pos(MARK, LowerCase(AMsg));
  if P = 0 then Exit;
  Tail:= Copy(AMsg, P + Length(MARK), MaxInt);
  Q:= 1;
  while (Q <= Length(Tail)) and CharInSet(Tail[Q], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) do Inc(Q);
  Result:= Copy(Tail, 1, Q - 1);
end;

{ Shared: insert AUnits into the IMPLEMENTATION uses clause (append to an
  existing one before its ';', else create "uses ...;" after 'implementation').
  Returns the inserted, comma-joined list in AInserted. Undoable. }
function DLAddUnitsToImplUses(const AUnits: array of string; out AInserted: string): Boolean;
var
  Src     : string            ;
  FileName: string            ;
  T       : string            ;
  Combined: string            ;
  Lines   : TArray<string>    ;
  ImplIdx : Integer           ;
  UsesIdx : Integer           ;
  SemiIdx : Integer           ;
  ColN    : Integer           ;
  i       : Integer           ;
  ESS     : IOTAEditorServices;
  EV      : IOTAEditView      ;
  EPos    : IOTAEditPosition  ;

  function CleanLine(const ALn: string): string;
  begin
    Result:= StringReplace(ALn, #13, '', [rfReplaceAll]);
  end;

{ v0.46 review (L): replace the content of line comments, brace comments, and
    paren-star comments with spaces (same length, so column positions are
    preserved), so a semicolon inside a comment is not mistaken for the
    uses-clause terminator. Single-line scope, which covers the realistic cases. }
  function BlankComments(const ALn: string): string;
  var
    K: Integer;
    N: Integer;
  begin
    Result:= ALn;
    N:= Length(Result);
    K:= 1;
    while K <= N do
    begin
      if (K < N) and (Result[K] = '/') and (Result[K + 1] = '/') then
      begin
        while K <= N do
        begin
          Result[K]:= ' ';
          Inc(K);
        end;
      end
      else if Result[K] = '{' then
      begin
        while (K <= N) and (Result[K] <> '}') do
        begin
          Result[K]:= ' ';
          Inc(K);
        end;
        if K <= N then
        begin
          Result[K]:= ' ';
          Inc(K);
        end;
      end
      else if (K < N) and (Result[K] = '(') and (Result[K + 1] = '*') then
      begin
        Result[K]:= ' ';
        Result[K + 1]:= ' ';
        Inc(K, 2);
        while K <= N do
        begin
          if (K < N) and (Result[K] = '*') and (Result[K + 1] = ')') then
          begin
            Result[K]:= ' ';
            Result[K + 1]:= ' ';
            Inc(K, 2);
            Break;
          end;
          Result[K]:= ' ';
          Inc(K);
        end;
      end
      else Inc(K);
    end; // while
  end; // function

begin
  Result:= False;
  AInserted:= '';
  Combined:= '';
  for i:= 0 to High(AUnits) do
    if Trim(AUnits[i]) <> '' then
    begin
      if Combined <> '' then Combined:= Combined + ', ';
      Combined:= Combined + Trim(AUnits[i]);
    end;
  if Combined = '' then Exit;

  Src:= ReadActiveBufferText(FileName);
  Lines:= Src.Split([#10]);
  ImplIdx:= -1;
  for i:= 0 to High(Lines) do
    if SameText(Trim(CleanLine(Lines[i])), 'implementation') then
    begin
      ImplIdx:= i;
      Break;
    end;
  if ImplIdx < 0 then Exit;

  UsesIdx:= -1;
  for i:= ImplIdx + 1 to High(Lines) do
  begin
    T:= LowerCase(Trim(CleanLine(Lines[i])));
    if T = '' then Continue;
    if (T = 'uses') or (Copy(T, 1, 5) = 'uses ') or (Copy(T, 1, 5) = 'uses,') then UsesIdx:= i;
    Break;
  end;

  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then Exit;
  EV:= ESS.TopView;
  if EV = nil then Exit;
  EPos:= EV.Position;

  if UsesIdx >= 0 then
  begin
    SemiIdx:= -1;
    for i:= UsesIdx to High(Lines) do
      if System.Pos(';', BlankComments(CleanLine(Lines[i]))) > 0 then
      begin
        SemiIdx:= i;
        Break;
      end;
    if SemiIdx < 0 then Exit;
    ColN:= System.Pos(';', BlankComments(CleanLine(Lines[SemiIdx])));
    EPos.Move(SemiIdx + 1, ColN);
    EPos.InsertText(', ' + Combined);
  end
  else
  begin
    EPos.Move(ImplIdx + 2, 1);
    EPos.InsertText('uses ' + Combined + ';' + sLineBreak);
  end;
  AInserted:= Combined;
  Result   := True;
end; // begin

{ v0.46: resolve & (optionally) insert the units that fix undeclared-identifier
  errors. Runs check-unit --resolve-uses against the LIBRARY index, collects the
  suggested units, and on confirmation inserts them into the implementation uses
  clause via an undoable editor write. }
procedure InvokeSuggestUses(Sender: TObject);
var
  Pas     : string            ;
  Proj    : string            ;
  LibDb   : string            ;
  Cmd     : string            ;
  MS      : IOTAModuleServices;
begin
  if not DLActivePas(Pas) then
  begin
    IdeShowMessage('drag-lint: open a .pas unit first.');
    Exit;
  end;
  if Supports(BorlandIDEServices, IOTAModuleServices, MS) then MS.SaveAll;
  Proj := GetActiveProjectFile;
  LibDb:= DLLibraryDb;
  if not FileExists(LibDb) then
  begin
    IdeShowMessage('drag-lint: library index not found beside the plugin '#13#10 + '(needed to resolve which unit defines a symbol).');
    Exit;
  end;

  Cmd:= Format('"%s" check-unit "%s" --resolve-uses --db "%s" --format json', [DLExe64, Pas, LibDb]);
  if Proj <> '' then Cmd:= Cmd + Format(' --project "%s"', [Proj]);
  DLT('uses', 'suggest-missing: ' + Cmd);
  { IDE-MAINTHREAD-CLI: check-unit compiles the unit, up to 90 s with the IDE frozen. }
  GEditorCommandRun.Start(Cmd, CHECK_UNIT_STALL_MS,
    procedure(ExitCode: Integer; const Output: string)
    var
      V       : TJSONValue ;
      Arr     : TJSONArray ;
      Obj     : TJSONObject;
      i       : Integer    ;
      U       : string     ;
      Combined: string     ;
      MsgList : string     ;
      Stopped : string     ;
      Units   : TStringList;
    begin

      Units:= TStringList.Create;
      try
        Units.Sorted    := True;
        Units.Duplicates:= dupIgnore;
        V:= nil;
        try V:= TJSONObject.ParseJSONValue(Output); except on E: Exception do DLT('uses', 'check-unit answer unreadable: ' + E.Message); end;
        try
          Stopped:= CompileStoppedElsewhere(V, Pas);
          if V is TJSONArray then
          begin
            Arr:= V as TJSONArray;
            for i:= 0 to Arr.Count - 1 do
              if Arr[i] is TJSONObject then
              begin
                Obj:= Arr[i] as TJSONObject;
                U:= '';
                if Obj.TryGetValue<string>('addUnit', U) and (Trim(U) <> '') then Units.Add(Trim(U));
              end;
          end;
        finally
          V.Free;
        end; // try

        DLT('uses', Format('suggest-missing: %d unit(s) [%s]', [Units.Count, Units.CommaText]));
        if (Units.Count = 0) and (Stopped <> '') then
        begin
          IdeShowMessage('drag-lint: missing units not searched to the end.'#13#10#13#10 + Stopped);
          Exit;
        end;
        if Units.Count = 0 then
        begin
          IdeShowMessage('drag-lint: no missing units to add.'#13#10 + '(No undeclared-identifier errors, or the symbols could not be resolved '#13#10 +
            'from the library index. Tip: build the project first so dependencies '#13#10 + 'resolve from DCUs.)');
          Exit;
        end;

        MsgList:= Units.CommaText;
        if IdeMessageDlg(
          Format('drag-lint resolved %d missing unit(s):'#13#10#13#10'%s'#13#10#13#10 + 'Add them to the IMPLEMENTATION uses clause?', [Units.Count, MsgList]), mtConfirmation,
          [mbYes, mbNo], 0) <> mrYes then Exit;

        if DLAddUnitsToImplUses(Units.ToStringArray, Combined) then
        begin
          DLT('uses', 'inserted: ' + Combined);
          IdeShowMessage('drag-lint: added to the implementation uses clause:'#13#10 + Combined);
        end
        else IdeShowMessage('drag-lint: could not locate the implementation uses clause.'#13#10 + 'Add manually: ' + MsgList);
      finally
        Units.Free;
      end; // try
    end);
end; // procedure

{ Find the unit that fixes the undeclared identifier on the caret line: first
  from a cached diagnostic message ("add unit X"), else by running check-unit
  --resolve-uses and matching the caret line, off the main thread (IDE-MAINTHREAD-CLI):
  it compiles the unit, up to CHECK_UNIT_STALL_MS. ANext gets the unit, or '' for no
  suggestion; it runs at once on the fast path, when the engine answers otherwise. }
procedure DLCursorUndeclaredUnitThen(const ANext: TProc<string>);
var
  ESS      : IOTAEditorServices         ;
  EV       : IOTAEditView               ;
  FileName : string                     ;
  Proj     : string                     ;
  LibDb    : string                     ;
  Cmd      : string                     ;
  U        : string                     ;
  CaretRow0: Integer                    ;
  Diags    : TArray<TDragLintDiagnostic>;
  D        : TDragLintDiagnostic        ;
  MS       : IOTAModuleServices         ;
  Next     : TProc<string>              ;
begin
  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then
  begin
    ANext('');
    Exit;
  end;
  EV:= ESS.TopView;
  if (EV = nil) or (EV.Buffer = nil) then
  begin
    ANext('');
    Exit;
  end;
  FileName:= EV.Buffer.FileName;
  CaretRow0:= EV.Position.Row - 1; { cache is 0-based }
  if CaretRow0 < 0 then CaretRow0:= 0;

  { 1) fast path: a cached diagnostic on the caret line already carries the
       "add unit X" suggestion (the live semantic check produced it). }
  Diags:= Cache.GetForLine(FileName, CaretRow0);
  for D in Diags do
  begin
    U:= DLExtractAddUnit(D.Message);
    if U <> '' then
    begin
      DLT('uses', 'quickfix: cache -> ' + U);
      ANext(U);
      Exit;
    end;
  end;

  { 2) fallback: run check-unit --resolve-uses and match the caret line. }
  if not SameText(ExtractFileExt(FileName), '.pas') then
  begin
    ANext('');
    Exit;
  end;
  if Supports(BorlandIDEServices, IOTAModuleServices, MS) then MS.SaveAll;
  Proj:= GetActiveProjectFile;
  LibDb:= DLLibraryDb;
  if not FileExists(LibDb) then
  begin
    ANext('');
    Exit;
  end;
  Cmd:= Format('"%s" check-unit "%s" --resolve-uses --db "%s" --format json', [DLExe64, FileName, LibDb]);
  if Proj <> '' then Cmd:= Cmd + Format(' --project "%s"', [Proj]);
  Next:= ANext;
  GEditorCommandRun.Start(Cmd, CHECK_UNIT_STALL_MS,
    procedure(AExitCode: Integer; const AOutput: string)
    var
      V      : TJSONValue ;
      Arr    : TJSONArray ;
      Obj    : TJSONObject;
      i      : Integer    ;
      AnsLine: Integer    ;
      Found  : string     ;
      AddUnit: string     ;
      Stopped: string     ;
    begin
      Found:= '';
      V:= nil;
      try V:= TJSONObject.ParseJSONValue(AOutput); except on E: Exception do DLT('uses', 'check-unit answer unreadable: ' + E.Message); end;
      try
        Stopped:= CompileStoppedElsewhere(V, FileName);
        if V is TJSONArray then
        begin
          Arr:= V as TJSONArray;
          { prefer the finding on the caret line }
          for i:= 0 to Arr.Count - 1 do
            if Arr[i] is TJSONObject then
            begin
              Obj:= Arr[i] as TJSONObject;
              AddUnit:= '';
              AnsLine:= -1;
              Obj.TryGetValue<string>('addUnit', AddUnit);
              Obj.TryGetValue<Integer>('line', AnsLine);
              if (Trim(AddUnit) <> '') and (AnsLine = CaretRow0 + 1) then
              begin
                Found:= Trim(AddUnit);
                DLT('uses', 'quickfix: engine(line) -> ' + Found);
                Break;
              end;
            end;
          { v0.46 review (M): NO "first resolvable in the unit" fallback for the
            CURSOR quick-fix -- it could insert a unit unrelated to the symbol under
            the caret (especially when an uncompiled project yields many spurious
            undeclared ids). If nothing matches the caret line, report no suggestion
            and let InvokeQuickFixUses tell the user to put the caret on the offending
            line. The whole-unit InvokeSuggestUses keeps its own broader behaviour. }
        end;
      finally
        V.Free;
      end; // try
      { "put the caret on the line" would mislead: the compile never got to this unit's lines }
      if (Found = '') and (Stopped <> '') then IdeShowMessage('drag-lint: no suggestion for the line at the cursor.'#13#10#13#10 + Stopped)
      else Next(Found);
    end);
end; // procedure

{ Quick-fix: add the unit for the undeclared identifier on the caret line. }
procedure InvokeQuickFixUses(Sender: TObject);
var
  U  : string;
  Ins: string;
  Sec: TUsesSection;
begin
  { unit-missing-from-uses: the engine already chose the clause (and checked the cycle) }
  if DLCursorMissingUses(U, Sec) then
  begin
    if DLAddUnitToUsesSection(U, Sec, Ins) then IdeShowMessage('drag-lint: added unit to the ' + TUsesText.SectionWord(Sec) + ' uses clause: ' + Ins)
    else IdeShowMessage('drag-lint: ' + U + ' is already listed, or no ' + TUsesText.SectionWord(Sec) + ' section was found. Add manually: ' + U);
    Exit;
  end;
  DLCursorUndeclaredUnitThen(
    procedure(AUnit: string)
    var
      Added: string;
    begin
      if AUnit = '' then
      begin
        IdeShowMessage('drag-lint: no missing-unit suggestion for the line at the cursor.'#13#10 +
          '(Put the caret on the line with the undeclared identifier; build the project first so deps resolve.)');
        Exit;
      end;
      if DLAddUnitsToImplUses([AUnit], Added) then IdeShowMessage('drag-lint: added unit to the implementation uses clause: ' + Added)
      else IdeShowMessage('drag-lint: could not locate the implementation uses clause. Add manually: ' + AUnit);
    end);
end;

{ Pull the unit name out of a compiler H2443 message like
  "Inline function 'MessageDlg' has not been expanded because unit 'System.UITypes'
  is not specified in USES list" -- the unit is the SECOND single-quoted token. }
function DLExtractInlineHintUnit(const AMsg: string): string;
var
  Q1a, Q1b, Q2a, Q2b: Integer;
begin
  Result:= '';
  { only act on the H2443 shape to avoid mis-parsing unrelated quoted messages }
  if (not AMsg.Contains('H2443')) and (not LowerCase(AMsg).Contains('not been expanded')) then Exit;
  Q1a:= Pos('''', AMsg);                       if Q1a = 0 then Exit;  // dl:ok multiple-statements-per-line@300c -- legacy dense one-liner; only touched by the local-var-casing rename, reformatting it is outside this lint cleanup
  Q1b:= PosEx('''', AMsg, Q1a + 1);            if Q1b = 0 then Exit;  // dl:ok multiple-statements-per-line@3e3c -- legacy dense one-liner; only touched by the local-var-casing rename, reformatting it is outside this lint cleanup
  Q2a:= PosEx('''', AMsg, Q1b + 1);            if Q2a = 0 then Exit;  // dl:ok multiple-statements-per-line@63b2 -- legacy dense one-liner; only touched by the local-var-casing rename, reformatting it is outside this lint cleanup
  Q2b:= PosEx('''', AMsg, Q2a + 1);            if Q2b = 0 then Exit;  // dl:ok multiple-statements-per-line@d371 -- legacy dense one-liner; only touched by the local-var-casing rename, reformatting it is outside this lint cleanup
  Result:= Trim(Copy(AMsg, Q2a + 1, Q2b - Q2a - 1));
end;

{ Quick-fix for compiler hint H2443 ("inline function not expanded because unit U
  not in USES"): find the H2443 diagnostic on the caret line, pull the unit U out
  of its message, and add U to the implementation uses clause -- reusing the same
  undoable insertion as the undeclared-identifier quick-fix. Requires the caret to
  be on the flagged line and the H2443 finding to be cached (compile-check must
  have run -- e.g. after a save or Compile & Diagnose). }
/// <summary><!-- drag-lint:auto sum -->Quick-fix for compiler hint H2443 ("inline
/// function not expanded because unit U not in USES"): find the H2443 diagnostic on the
/// caret line, pull the unit U out of its message, and add U to the implementation uses
/// clause -- reusing the same undoable insertion as the undeclared-identifier quick-fix.
/// Requires the caret to be on the flagged line and the H2443 finding to be cached
/// (compile-check must have run -- e.g. after a save or Compile &amp; Diagnose).</summary>
/// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DragLint.Plugin.DiagnosticCache.Cache, DragLint.Plugin.DiagnosticCache.TDragLintDiagnosticCache.GetForLine, DragLint.Plugin.Editor.DLAddUnitsToImplUses, DragLint.Plugin.Editor.DLExtractInlineHintUnit, DragLint.Plugin.Telemetry.DLT, ShowMessage, Supports</para>
/// <seealso cref="DragLint.Plugin.DiagnosticCache.Cache"/>
/// <seealso cref="DragLint.Plugin.DiagnosticCache.TDragLintDiagnosticCache.GetForLine"/>
/// <seealso cref="DragLint.Plugin.Editor.DLAddUnitsToImplUses"/>
/// <seealso cref="DragLint.Plugin.Editor.DLExtractInlineHintUnit"/>
/// <seealso cref="DragLint.Plugin.Telemetry.DLT"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeQuickFixInlineHintUses(Sender: TObject);
var
  ESS      : IOTAEditorServices         ;
  EV       : IOTAEditView               ;
  FileName : string                     ;
  CaretRow0: Integer                    ;
  Diags    : TArray<TDragLintDiagnostic>;
  D        : TDragLintDiagnostic        ;
  U        : string                     ;
  Ins      : string                     ;
begin
  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then Exit;
  EV:= ESS.TopView;
  if (EV = nil) or (EV.Buffer = nil) then
  begin
    IdeShowMessage('drag-lint: no active editor view.');
    Exit;
  end;
  FileName := EV.Buffer.FileName;
  CaretRow0:= EV.Position.Row - 1; { cache is 0-based }
  if CaretRow0 < 0 then CaretRow0:= 0;

  U:= '';
  Diags:= Cache.GetForLine(FileName, CaretRow0);
  for D in Diags do
  begin
    U:= DLExtractInlineHintUnit(D.Message);
    if U <> '' then Break;
  end;

  if U = '' then
  begin
    IdeShowMessage('drag-lint: no H2443 inline-hint on the line at the cursor.'#13#10 +
      '(Put the caret on the flagged line; compile the unit first so the H2443 hint is cached.)');
    Exit;
  end;
  DLT('uses', 'quickfix-H2443: ' + U);
  if DLAddUnitsToImplUses([U], Ins) then IdeShowMessage('drag-lint: added inline-hint unit to the implementation uses clause: ' + Ins)
  else IdeShowMessage('drag-lint: could not locate the implementation uses clause. Add manually: ' + U);
end;

{ Parse a single-field declaration line "  Name: TType;" into its parts. Returns
  False for anything that is not exactly one field (e.g. "A, B: T" multi-name
  lists, records with '=', or lines with trailing directives) -- those are left
  for the user so we never mangle a declaration we do not fully understand. }
function DLParseSingleFieldLine(const ALine: string; out AIndent, AName, AType: string): Boolean;
var
  S      : string ;
  ColonP : Integer;
  SemiP  : Integer;
  i      : Integer;
begin
  Result:= False;
  AIndent:= '';
  AName:= '';
  AType:= '';
  S:= ALine;
  { capture leading whitespace verbatim so the rewrite keeps the indentation }
  i:= 1;
  while (i <= Length(S)) and CharInSet(S[i], [' ', #9]) do Inc(i);
  AIndent:= Copy(S, 1, i - 1);
  S:= Copy(S, i, MaxInt);
  { reject comment lines and non-field shapes early }
  if (S = '') or S.StartsWith('//') or S.StartsWith('{') then Exit;
  ColonP:= Pos(':', S);
  if ColonP = 0 then Exit;
  AName:= Trim(Copy(S, 1, ColonP - 1));
  { a multi-name list, an '=' const/typed-const, or a non-identifier name -> bail }
  if (AName = '') or (AName.Contains(',')) or (S.Contains('=')) then Exit;
  for i:= 1 to Length(AName) do
    if not CharInSet(AName[i], ['A'..'Z', 'a'..'z', '0'..'9', '_']) then Exit;
  S:= Copy(S, ColonP + 1, MaxInt);
  SemiP:= Pos(';', S);
  if SemiP = 0 then Exit;
  AType:= Trim(Copy(S, 1, SemiP - 1));
  { reject array/record/anonymous inline types (would need a backing decl we
    cannot safely synthesise) and anything after the ';' }
  if (AType = '') or (AType.Contains(' ')) then Exit;
  Result:= True;
end;

/// <summary>Quick-fix for the 'public-field' lint: convert the single public data
/// field on the caret line into a read/write property backed by a new private
/// field. "Name: TType;" becomes "FName: TType;" + "property Name: TType read
/// FName write FName;". Same-named property means NO call sites need editing --
/// existing reads/writes transparently route through it. Undoable (single editor
/// write, shown first as a one-hunk preview in the shared refactor dialog; Cancel leaves the buffer untouched).
/// Conservative: only a lone "Name: TType;" is converted; multi-name
/// lists, inline array/record types, or already-property lines are refused with a
/// message. The backing FName stays in the current section -- move it to a
/// 'private'/'strict private' block if you want the field hidden too.</summary>
procedure InvokeConvertFieldToProperty(Sender: TObject);
var
  ESS   : IOTAEditorServices;
  EV    : IOTAEditView      ;
  Src   : string            ;
  FileName: string          ;
  Lines : TArray<string>    ;
  Row0  : Integer           ;
  RawLn : string            ;
  Indent, Name, Typ: string ;
  NewText: string           ;
begin
  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then Exit;
  EV:= ESS.TopView;
  if (EV = nil) or (EV.Buffer = nil) then
  begin
    IdeShowMessage('drag-lint: no active editor view.');
    Exit;
  end;
  FileName:= EV.Buffer.FileName;
  Row0:= EV.Position.Row - 1;
  if Row0 < 0 then Row0:= 0;

  Src:= ReadActiveBufferText(FileName);
  Lines:= Src.Replace(#13, '').Split([#10]);
  if (Row0 < 0) or (Row0 > High(Lines)) then
  begin
    IdeShowMessage('drag-lint: caret line out of range.');
    Exit;
  end;
  RawLn:= Lines[Row0];

  if not DLParseSingleFieldLine(RawLn, Indent, Name, Typ) then
  begin
    IdeShowMessage('drag-lint: the caret line is not a simple "Name: TType;" field.'#13#10 +
      '(Put the caret on the public field line. Multi-name lists and inline '#13#10 +
      'array/record types are not auto-converted.)');
    Exit;
  end;
  NewText:= FieldToPropertyText(Indent, Name, Typ);

  { Preview first (owner Q4: IDE-only, preview only in the shared dialog). The runner answers the preview from the
    model and, for the apply sentinel, writes the buffer: Cancel/Close never touches it. The dialog's Apply is what
    makes the single undoable editor write below. }
  var PreviewJson: string:= FieldToPropertyPreviewJson(FileName, Row0 + 1, RawLn, NewText);
  var Spec: TRefactorDialogSpec:= Default(TRefactorDialogSpec);
  Spec.Title:= 'drag-lint: Convert Field to Property';
  Spec.What:= 'Convert Field to Property';
  Spec.Verb:= 'field-to-property';
  var Row: Integer:= Row0;
  var View: IOTAEditView:= EV;
  ShowSharedRefactorDialog(Spec,
    procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone)
    begin
      if pCmdLine <> FIELD_TO_PROPERTY_APPLY_CMD then
      begin
        pDone(0, PreviewJson);
        Exit;
      end;
      var EPos: IOTAEditPosition:= View.Position;
      { replace the whole caret line: go to col 1, select to end of line, overwrite }
      EPos.Move(Row + 1, 1);
      EPos.MoveEOL;
      { column count of the original line (may include trailing spaces) }
      var EndCol: Integer:= EPos.Column;
      EPos.Move(Row + 1, 1);
      EPos.Delete(EndCol - 1);          { remove the old field text, keep the line }
      EPos.InsertText(NewText);
      DLT('field2prop', Format('%s: %s -> property (F%s)', [Name, Typ, Name]));
      pDone(0, 'converted "' + Name + '" to a property backed by F' + Name +
        '. Move F' + Name + ' into a private/strict-private section to fully hide it.');
    end,
    nil, nil, nil);
end;

{ Navigate to one LSP Location (uri + range/start) from the definition array. }
procedure DLGotoLocation(const ALoc: TJSONObject);
var
  Rng    : TJSONObject;
  St     : TJSONObject;
  DefPath: string     ;
  DefLine: Integer    ;
begin
  DefPath:= '';
  DefLine:= 1;
  ALoc.TryGetValue<string>('uri', DefPath);
  DefPath:= DLUriToPath(DefPath);
  if ALoc.TryGetValue<TJSONObject>('range', Rng) and Rng.TryGetValue<TJSONObject>('start', St) then DefLine:= St.GetValue<Integer>('line') + 1;
  DLNavigateToSource(DefPath, DefLine);
end;

procedure InvokeGoToDefinition(Sender: TObject);
{ 2026-10-29: ASYNC; the jump (or the pick list) happens when the answer arrives. }
var
  Uri   : string; Line, Col: Integer;
  Client: TDragLintLspClient        ;
  Params: TJSONObject               ;
  Late  : Boolean                   ; { set by the lrsTimeout notice; captured by the callback }
begin
  if not GetActiveEditorInfo(Uri, Line, Col) then
  begin
    IdeShowMessage('drag-lint: no active editor view.');
    Exit;
  end;
  Client:= EnsureLspClient;
  if Client = nil then Exit;
  Late:= False;
  Params:= MakeTextDocumentPositionParams(Uri, Line, Col);
  try
    Client.RequestAsync('textDocument/definition', Params, LSP_COMMAND_TIMEOUT_MS,
      procedure(AId: Integer; AStatus: TDLLspReplyStatus; AReply: TJSONValue)
      var
        ResVal : TJSONValue    ;
        Arr    : TJSONArray    ;
        Loc    : TJSONObject   ;
        Rng    : TJSONObject   ;
        St     : TJSONObject   ;
        i      : Integer       ;
        DefPath: string        ;
        DefLn  : Integer       ;
        Labels : TArray<string>;
      begin
        if AReply = nil then
        begin
          Late:= True;
          SetDragLintNote('drag-lint: definition lookup' + DL_NOTE_LATE_SUFFIX);
          Exit;
        end;
        { a late jump only while the caret is still where it was asked: one that
          moved on has superseded it }
        if Late and not CaretStillAt(Uri, Line, Col) then Exit;
        Arr:= nil;
        if AReply is TJSONArray then Arr:= AReply as TJSONArray
        else if (AReply is TJSONObject) and (AReply as TJSONObject).TryGetValue<TJSONValue>('result', ResVal) and (ResVal is TJSONArray) then Arr:= ResVal as TJSONArray;
        if (Arr = nil) or (Arr.Count = 0) then
        begin
          RunInMessageLoop(procedure begin IdeShowMessage('drag-lint: definition not found.'); end);
          Exit;
        end;

        { One definition -> jump straight there. More than one (e.g. ToUpper:
          TStringHelper + TCharHelper + ...) -> let the user pick which. }
        if Arr.Count = 1 then
        begin
          DLGotoLocation(Arr[0] as TJSONObject);
          Exit;
        end;

        SetLength(Labels, Arr.Count);
        for i:= 0 to Arr.Count - 1 do
        begin
          Loc:= Arr[i] as TJSONObject;
          DefPath:= '';
          DefLn  := 1;
          Loc.TryGetValue<string>('uri', DefPath);
          DefPath:= DLUriToPath(DefPath);
          if Loc.TryGetValue<TJSONObject>('range', Rng) and Rng.TryGetValue<TJSONObject>('start', St) then DefLn:= St.GetValue<Integer>('line') + 1;
          Labels[i]:= Format('%s  (line %d)', [ExtractFileName(DefPath), DefLn]);
        end;

        var Found: TJSONArray:= Arr.Clone as TJSONArray; { the reply is freed when this returns }
        RunInMessageLoop(
          procedure
          begin
            try
              var Chosen: Integer:= IdePickFromList('drag-lint: Go To Definition',
                Format('%d definitions found -- choose one:', [Found.Count]), Labels);
              if Chosen >= 0 then DLGotoLocation(Found[Chosen] as TJSONObject);
            finally
              Found.Free;
            end;
          end);
      end);
  finally
    Params.Free;
  end;
end; // procedure


{ ---- Inspect / Quality / Generate / Export ---- }

procedure InvokeClassSurface(Sender: TObject);
var
  Q : string;
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  if not DLAskQName(Q) then Exit;
  DLRunReport(Format('surface --qname "%s" --db "%s" --format text', [Q, Db]), 'drag-lint-surface.txt');
end;

procedure InvokeSymbolSlice(Sender: TObject);
var
  Q : string;
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  if not DLAskQName(Q) then Exit;
  DLRunReport(Format('slice --qname "%s" --db "%s" --format text', [Q, Db]), 'drag-lint-slice.txt');
end;

procedure InvokeTypeAtCursor(Sender: TObject);
var
  ESS: IOTAEditorServices; EV: IOTAEditView; Db, Pas: string; Row, ColN: Integer;
begin
  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then Exit;
  EV:= ESS.TopView;
  if (EV = nil) or (EV.Buffer = nil) then
  begin
    IdeShowMessage('drag-lint: no active editor.');
    Exit;
  end;
  Pas:= EV.Buffer.FileName;
  Row:= EV.Position.Row;
  ColN:= EV.Position.Column;
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  DLRunReport(TypeAtCmdTail(Pas, Row, ColN, Db, DLExistingLibraryDb, 'text'), 'drag-lint-typeat.txt');
end;

procedure InvokeFindDeadCode(Sender: TObject);
var
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  DLRunReport(Format('find-deadcode --db "%s"', [Db]), 'drag-lint-deadcode.txt');
end;

procedure InvokeScanTodos(Sender: TObject);
var
  Proj: string;
  Dir : string;
begin
  Proj:= GetActiveProjectFile;
  if Proj <> '' then Dir:= ExtractFilePath(Proj) else Dir:= '';
  if Dir = '' then
  begin
    IdeShowMessage('drag-lint: no active project.');
    Exit;
  end;
  DLRunReport(Format('todos "%s"', [ExcludeTrailingPathDelimiter(Dir)]), 'drag-lint-todos.txt');
end;

procedure InvokeCompilerHints(Sender: TObject);
var
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  DLRunReport(Format('query hints --db "%s"', [Db]), 'drag-lint-hints.txt');
end;

procedure InvokeGenerateDocs(Sender: TObject);
var
  Q : string;
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  if not DLAskQName(Q) then Exit;
  DLRunReport(Format('generate-docs --qname "%s" --format xmldoc --db "%s"', [Q, Db]), 'drag-lint-docstub.txt');
end;

{ v1.2: whole-project auto-document -- writes managed DocInsight into every
  public decl of the active project's compile closure (facts-only, --apply with a
  .bak per modified file). No preview/confirm dialog: apply-directly-with-backup is
  the deliberate design (git + .bak are the safety net).
  SELF-FRESHENING + LSP-SAFE: runs THROUGH THE JOB QUEUE (LSP stopped in OnPreRun so
  the reindex can take the DB's WAL lock -- a live LSP connection would silently
  corrupt it) a 3-step batch: (1) index the project INCREMENTALLY -- index is
  mtime/sha-based, so it auto-detects stale/absent files, re-parses only those, and
  CREATES the DB if missing (no prompts) -> document then applies on CURRENT line
  numbers; (2) document --apply, which writes the comments and SHIFTS lines; (3)
  index AGAIN -- the apply modified the files, so the index is now stale, and
  re-freshening it keeps hover / lint / LSP correct afterward. A temp .bat sequences
  the three (avoids inline cmd-quoting hazards); '|| exit /b 1' stops on failure. }
procedure InvokeAutoDocumentProject(Sender: TObject);
var
  Proj, Db, BatPath, OutPath: string;
  MS: IOTAModuleServices;
begin
  Proj:= GetActiveProjectFile;
  if Proj = '' then
  begin
    IdeShowMessage('drag-lint: no active project.');
    Exit;
  end;
  { ResolvePrimaryIndexDb, NOT GetActiveProjectDb -- same defect as
    InvokeReindexProject, and as Task 6's refresh-findings before it. This
    batch's THIRD step re-indexes precisely so hover/lint/LSP stay correct after
    --apply shifts line numbers; aimed at <projname>.sqlite that re-freshening
    lands in a DB no consumer reads, leaving the LSP stale on exactly the files
    just rewritten -- the one outcome the third step exists to prevent. }
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  if not DLEngineFound(DLExe64) then Exit;
  if IdeMessageDlg('Write documentation comments into the units of ' + ExtractFileName(Proj) + '?' + sLineBreak + sLineBreak +
                'Every open file is saved first. The changed files stay open, so the change can be read and undone.',
                mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
  if Supports(BorlandIDEServices, IOTAModuleServices, MS) then MS.SaveAll;

  BatPath:= TPath.Combine(TPath.GetTempPath, 'drag-lint-autodocument.bat');
  TFile.WriteAllText(BatPath, AutoDocumentBatch(DLExe64, Proj, Db, GetActiveProjectPlatform), TEncoding.ANSI);
  OutPath:= TPath.Combine(TPath.GetTempPath, 'drag-lint-autodocument.txt');

  DLT('menu', 'enqueue(autodoc: reindex->document->reindex): ' + BatPath);
  var Job: TDragLintJob:= TDragLintJob.Create;
  Job.Kind       := jkReindex;
  var Before: TDiskStamps:= OpenFileStamps;
  Job.Title      := 'Auto-Document ' + ChangeFileExt(ExtractFileName(Proj), '');
  Job.CoalesceKey:= 'autodoc:' + LowerCase(Db);
  Job.CmdLine    := Format('cmd.exe /c "%s"', [BatPath]);
  Job.TimeoutMs  := 600000;
  Job.OnPreRun   :=
    procedure
    begin
      if GLspClient <> nil then
      begin
        GLspClient.Stop;
        FreeAndNil(GLspClient);
      end;
    end;
  Job.OnDone     :=
    procedure(AExit: Integer; AOut: string)
    var S: string;
    begin
      ReloadAfterRun(Before);
      S:= AOut;
      if Trim(S) = '' then S:= '(no output)';
      if AExit <> 0 then S:= Format('[auto-document exited %d]'#13#10, [AExit]) + S;
      try TFile.WriteAllText(OutPath, S); except end;
      DLOpenInEditor(OutPath);
    end;
  JobQueue.Enqueue(Job);
end;

procedure InvokeGenerateTest(Sender: TObject);
var
  Q : string;
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  if not DLAskQName(Q) then Exit;
  DLRunReport(Format('generate-test --qname "%s" --framework dunitx --db "%s"', [Q, Db]), 'drag-lint-teststub.txt');
end;

procedure InvokeExportEnums(Sender: TObject);
var
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  DLRunReport(Format('export enums --db "%s" --format delphi-const', [Db]), 'drag-lint-enums.txt');
end;

procedure InvokeTopSymbols(Sender: TObject);
var
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  DLRunReport(Format('top --db "%s" --by fanin --limit 50', [Db]), 'drag-lint-top.txt');
end;

procedure InvokeFindUndocumented(Sender: TObject);
var
  Db: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  DLRunReport(Format('query find --no-docs --public --db "%s"', [Db]), 'drag-lint-undocumented.txt');
end;

procedure InvokeExportGraphDot(Sender: TObject);
var
  Db  : string;
  Outp: string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  Outp:= TPath.Combine(TPath.GetTempPath, 'drag-lint-graph.dot');
  DLRunReport(Format('graph --db "%s" --format dot --output "%s"', [Db, Outp]), 'drag-lint-graph-log.txt', REPORT_TIMEOUT_MS, Outp);
end;

procedure InvokeExportObsidian(Sender: TObject);
var
  Db    : string;
  Dir   : string;
  Cmd   : string;
begin
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index.');
    Exit;
  end;
  Dir:= TPath.Combine(TPath.GetTempPath, 'drag-lint-obsidian');
  try TDirectory.CreateDirectory(Dir); except end;
  Cmd:= Format('"%s" export obsidian --db "%s" --output-dir "%s"', [DLExe64, Db, Dir]);
  DLT('menu', 'run: ' + Cmd);
  { IDE-MAINTHREAD-CLI: an export walks the whole index, up to three minutes with the IDE frozen. }
  RunCliAsync(Cmd,
    procedure(ExitCode: Integer; const Output: string)
    begin
      ShellExecute(0, 'open', PChar(Dir), nil, nil, SW_SHOWNORMAL);
      IdeShowMessage('drag-lint: exported Obsidian notes to'#13#10 + Dir);
    end, EXPORT_STALL_MS);
end;


{ v(2026-08-24): calls the engine's `register-project --apply` so a brand-new
  project can be given its own index section without a hand edit of
  drag-lint.json.

  The WRITE lives in the engine, not here, on purpose. The engine already owns
  every rule about what a section looks like and which manifest copies exist
  (there are two -- one beside the engine, one beside this BPL -- and writing
  only one would leave the IDE and the CLI disagreeing about which projects
  exist). Duplicating that here would be a second definition of the same
  decision, which is the mistake this codebase has already paid for in the hover
  and completion describers.

  Returns True only when the engine reports success; the caller re-asks the
  resolver rather than trusting that. }
{ v(2026-08-24): the code-lens cache's caller counts, over the warm LSP.

  Installed as a HOOK because DragLint.Plugin.CodeLensCache cannot use this unit
  -- this one already uses DragLint.Plugin.EditViewNotifier, which uses the
  cache, so a direct call would close a cycle.

  What it replaces: one `query find-callers` PROCESS PER METHOD, plus a
  `surface` spawn to list them. 136 routines in DataCopy's uMainZeissCopy.pas at
  ~165 ms each is over twenty seconds of serial process starts to label one
  file. This path starts nothing.

  Returns False on ANY doubt -- no client, server down, malformed reply -- and
  the cache then does exactly what it did before. Never raises: it runs off the
  view-activation path, and a code lens is not worth an exception dialog. }
var
  { The one callerCounts request in flight, and the client it went to. A
    request to a client that has since been replaced will never answer (Stop
    drops its callback), so "in flight" is only believed for the SAME client. }
  GCallerCountsId    : Integer            = 0;
  GCallerCountsClient: TDragLintLspClient = nil;
  GCallerCountsFile  : string             = '';
  GCallerCountsRetry : Boolean            = False;

{ The engine was busy: the notes of the unit on top are asked for again a little later. }
procedure RetryCallerCounts;
begin
  if GCallerCountsRetry then Exit;
  GCallerCountsRetry:= True;
  ForceQueueOwned(
    procedure
    begin
      GCallerCountsRetry:= False;
      PopulateTopNotes;
    end, CALLER_COUNTS_RETRY_MS);
end;

procedure CancelCallerCounts(const AFilePath: string);
begin
  if (GCallerCountsId = 0) or not SameText(GCallerCountsFile, AFilePath) then Exit;
  if GCallerCountsClient = CurrentLspClient then GCallerCountsClient.CancelRequest(GCallerCountsId);
  GCallerCountsId:= 0;
  GCallerCountsClient:= nil;
end;

function LspCallerCounts(const AFilePath: string; const ADone: TCallerCountsDone): Boolean;
{ 2026-10-29: ASYNC, one at a time, and never while the engine is busy. The
  synchronous version waited 8 s on the main thread at every view activation;
  on a big library unit the engine then spent 13 minutes on it while every
  hover queued behind (docs\INBOX-ide-hang-on-slow-engine.md section 2).
  Returns True when the request was SENT or deliberately DECLINED (one already
  in flight, engine busy or still starting -- RetryCallerCounts asks again);
  False only when no LSP client can exist, and the cache then falls back. }
var
  Cli   : TDragLintLspClient;
  Params: TJSONObject       ;
  Id    : Integer           ;
begin
  try
    Cli:= EnsureLspClient;
    if Cli = nil then
    begin
      Result:= CurrentLspClient <> nil;   { starting: decline, do not spawn }
      if Result then RetryCallerCounts;
      Exit;
    end;
    Result:= True;
    if (GCallerCountsId <> 0) and (GCallerCountsClient = Cli) then
    begin
      if not SameText(GCallerCountsFile, AFilePath) then RetryCallerCounts;
      Exit;
    end;
    { IsBusy ignores BACKGROUND requests (so a slow count never starves a
      hover); a background pass itself still waits until the engine owes
      nothing -- including a timed-out earlier count -- so counts never pile
      up behind each other. }
    if Cli.IsBusy or (Cli.OutstandingCount > 0) then
    begin
      RetryCallerCounts;
      Exit;
    end;

    Params:= TJSONObject.Create;
    try
      var Td: TJSONObject:= TJSONObject.Create;
      { Same shape the rest of this unit sends: 'file:///' plus the path with
        forward slashes. }
      Td.AddPair('uri', 'file:///' + StringReplace(AFilePath, '\', '/', [rfReplaceAll]));
      Params.AddPair('textDocument', Td);
      Id:= Cli.RequestAsync('draglint/callerCounts', Params, CALLER_COUNTS_TIMEOUT_MS,
        procedure(AId: Integer; AStatus: TDLLspReplyStatus; AReply: TJSONValue)
        var
          Lines  : TArray<Integer>;
          Counts : TArray<Integer>;
          Impls  : TArray<Integer>;
          Excs   : TArray<string> ;
          Ok     : Boolean;
        begin
          if AStatus = lrsTimeout then
          begin
            DLT('codelens', Format('callerCounts late for %s -- slot kept, counts merged when they arrive', [ExtractFileName(AFilePath)]));
            Exit;
          end;
          if AId = GCallerCountsId then
          begin
            GCallerCountsId    := 0;
            GCallerCountsClient:= nil;
          end;
          { counts / implementors (1.40) / exceptions (wave 149) -- the parse lives
            in CodeLensCache.ParseCallerCountsReply so a console test pins it. }
          try
            Ok:= ParseCallerCountsReply(AReply, Lines, Counts, Impls, Excs);
          except
            on E: Exception do
            begin
              DLT('codelens', 'callerCounts parse raised: ' + E.Message);
              Ok:= False;
              SetLength(Lines , 0);
              SetLength(Counts, 0);
              SetLength(Impls , 0);
              SetLength(Excs  , 0);
            end;
          end;
          ADone(Ok, Lines, Counts, Impls, Excs);
          ForceGutterRepaint;
        end);
    finally
      Params.Free;
    end;
    if Id <> 0 then
    begin
      GCallerCountsId    := Id;
      GCallerCountsClient:= Cli;
      GCallerCountsFile  := AFilePath;
    end;
  except
    { A code lens must never surface an exception. }
    Result:= False;
  end;
end;


function RegisterProjectInManifest(const AProjectFile: string): Boolean;
var
  Cmd : string ;
  Out_: string ;
  Code: Integer;
begin
  Result:= False;
  Cmd:= Format('"%s" register-project "%s" --apply', [DLExe64, AProjectFile]);
  DLT('menu', 'register-project: ' + Cmd);
  Code:= RunAndCaptureStdout(Cmd, Out_, 60000);
  if Code <> 0 then
  begin
    IdeShowMessage('drag-lint could not register this project:'#13#10#13#10 + Trim(Out_));
    Exit;
  end;
  Result:= True;
end;

procedure RebuildActiveProjectIndex(const pWhy: string);
var
  Cmd    : string;
  OutPath: string;
  Db, Proj: string; MS: IOTAModuleServices;
begin
  { The write target is resolved from the ACTIVE PROJECT FILE, exactly -- NOT via
    ResolvePrimaryIndexDb, and NOT via GetActiveProjectDb.

    GetActiveProjectDb (ChangeFileExt(proj, '.sqlite')) was the original defect:
    on C:\Projects\DataCopy this item built DataCopy.sqlite while every consumer
    queried DataCopy\drag-lint.sqlite -- an hour of indexing that could not change
    one answer the IDE gave.

    ResolvePrimaryIndexDb fixed that but resolves by FOLDER prefix, which cannot
    tell sibling projects apart. Since the manifest was converted to per-project
    closure sections, several folders hold more than one (ORM3\PACKAGE:
    Interfaces + TestMicroniteObjects; DataCopy: DataCopy + SortTest; also
    TableTools, YADF, DragLintGraph\src\pkg). All of them fold to one identical
    key and the first section silently wins. Harmless while indexing was additive
    -- DATA LOSS now that this command passes --rebuild, which clears the whole
    DB: the wrong index is emptied and refilled with another project's closure,
    and the right one is never written.

    So: exact match, and REFUSE on anything less than one unambiguous owner. A
    wrong DB under --rebuild destroys an index; refusing costs a click. }
  Proj:= GetActiveProjectFile;
  if Proj = '' then
  begin
    IdeShowMessage('drag-lint: no active project.');
    Exit;
  end;

  Db:= '';
  var Claimants: TArray<string>:= nil;
  var Unread: string:= '';
  var Match: TProjectDbMatch:= ManifestDbForProject(Proj, Db, Claimants, Unread);
  if Unread <> '' then
  begin
    IdeShowMessage('drag-lint: nothing was rebuilt.'#13#10#13#10 + Unread + #13#10#13#10'Try again when the file can be read.');
    Exit;
  end;
  case Match of
    pdmUnique: ; { fall through to the rebuild }
    pdmAmbiguous:
      begin
        var Names: string:= '';
        for var C: string in Claimants do Names:= Names + #13#10 + '    ' + C;
        IdeShowMessage(Format(
          'drag-lint: %d index sections claim this project, so there is no single'#13#10 +
          'index to rebuild:'#13#10 + '%s'#13#10#13#10 +
          'Project: %s'#13#10#13#10 +
          'Nothing was changed. Rebuilding would have cleared one of these indexes'#13#10 +
          'and refilled it with the wrong project. Edit drag-lint.json so exactly'#13#10 +
          'one section includes this project file, then run this again.',
          [Length(Claimants), Names, Proj]));
        Exit;
      end;
    else
      begin
        { v(2026-08-24): this used to END here, telling the user to go and edit
          drag-lint.json by hand -- which was the only option, because the
          engine had no manifest writer at all. Reported by the owner on a
          brand-new project: "we need a way to create a new index for a new
          project".

          The REFUSAL above is unchanged and still right; what changed is that
          the dialog is no longer a dead end. Registering is offered, not done
          silently: it edits config the whole machine reads, so it stays an
          explicit yes. }
        if IdeMessageDlg(RegisterProjectQuestion(pWhy, Proj, ManifestPathBesideEngine), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;

        if not RegisterProjectInManifest(Proj) then Exit;

        { Ask the SAME resolver again rather than assuming the write landed --
          it is the resolver's answer, not the exit code, that decides whether
          there is now exactly one unambiguous write target. }
        if ManifestDbForProject(Proj, Db, Claimants) <> pdmUnique then
        begin
          IdeShowMessage('drag-lint: the project was registered, but no single index'#13#10 +
                      'owns it yet. Nothing was rebuilt. Check drag-lint.json.');
          Exit;
        end;
      end;
  end; // case

  if Supports(BorlandIDEServices, IOTAModuleServices, MS) then MS.SaveAll;
  { ONE pass, both axes stated explicitly: SCOPE = the active project's .dproj
    COMPILE CLOSURE (--project), MODE = full REBUILD (--rebuild: the engine calls
    ClearAllFiles, so every indexed file is dropped before the walk, and
    --force-reparse is implied).

    This REPLACES the old two-pass folder+closure .bat, and the replacement is not
    optional: --rebuild clears the WHOLE DB, so a second --rebuild pass would
    discard the first pass's work, and a folder pass followed by a closure pass
    would leave the DB holding strictly more than the section it belongs to.
    Producing exactly what `index --all --only <section>` produces is the point --
    the manifest section for a .dproj include is a CLOSURE section, so a menu
    reindex that also swept the project FOLDER made the IDE-built DB diverge from
    the manifest-built one for the same section.

    The cost is deliberate and worth naming: loose Demo/Test units that sit in the
    project folder but are NOT in the compile closure are no longer indexed by this
    action (the old '(a) project FOLDER' pass covered them). That is what
    project-scoped means; a folder walk is still available as `index <dir>`.

    --rebuild is also the ONLY mechanism that drops rows for source that has left
    the SCOPE (a unit removed from the .dproj). --prune only knows about source
    that has left the DISK -- which is why the incremental 'refresh' sibling of
    this item is deliberately NOT offered until out-of-scope eviction lands. }
  var Plat: string:= GetActiveProjectPlatform;
  Cmd:= Format('"%s" index --project "%s" --db "%s" --platform %s --rebuild',
               [DLExe64, Proj, Db, Plat]);
  OutPath:= TPath.Combine(TPath.GetTempPath, 'drag-lint-reindex.txt');
  DLT('menu', 'enqueue(rebuild+lsp-restart): ' + Cmd);
  { v0.65.1: run through the R2 job queue so a reindex never collides with a
    concurrent lint-all / forms-csv on the project DB. The LSP must be stopped on
    the UI thread BEFORE the indexer takes the exclusive WAL lock to drop the FTS5
    sync triggers (a live LSP connection blocks that lock -> DROP TRIGGER fails
    silently and later string_literal inserts crash) -- so it is the job's
    OnPreRun (the queue runs it via TThread.Synchronize). LSP restarts lazily on
    the next hover/completion query. }
  var RJob: TDragLintJob:= TDragLintJob.Create;
  RJob.Kind       := jkReindex;
  RJob.Title      := 'Rebuild Index ' + ChangeFileExt(ExtractFileName(Proj), '');
  RJob.CoalesceKey:= 'reindex:' + LowerCase(Db);
  RJob.CmdLine    := Cmd;
  RJob.TimeoutMs  := 600000;   { --rebuild force-reparses the whole closure, so EVERY
                                 run costs what only the first run used to. NOTE: for
                                 a non-streaming job this value is advisory -- ProcRun
                                 .RunCaptureStdout drains the pipe to EOF (which blocks
                                 until the child exits) BEFORE it waits, and never
                                 terminates the child. }
  RJob.OnPreRun   :=
    procedure
    begin
      if GLspClient <> nil then
      begin
        GLspClient.Stop;
        FreeAndNil(GLspClient);
      end;
    end;
  RJob.OnDone     :=
    procedure(AExit: Integer; AOut: string)
    var S: string;
    begin
      S:= AOut;
      if Trim(S) = '' then S:= '(no output)';
      try TFile.WriteAllText(OutPath, S); except end;
      DLOpenInEditor(OutPath);
    end;
  JobQueue.Enqueue(RJob);
end;

procedure InvokeReindexProject(Sender: TObject);
begin
  RebuildActiveProjectIndex;
end;

{ 2.8: asks first, then queues the re-parse of the library index of the active project's platform. }
procedure InvokeRebuildLibraryIndex(Sender: TObject);
begin
  var Plat: string:= GetActiveProjectPlatform;
  var Args: string:= LibraryRebuildArgs(Plat);
  var Exe: string;
  if Args = '' then
  begin
    IdeMessageDlg('drag-lint: there is no library index for the platform ' + Plat + ' (only Win32 and Win64 have one).', mtInformation, [mbOK], 0);
    Exit;
  end;
  if not RequireEngine(Exe) then
  begin
    IdeMessageDlg('drag-lint: ' + ENGINE_NOT_FOUND_MSG, mtError, [mbOK], 0);
    Exit;
  end;
  var Job: TDragLintJob:= NewLibraryRebuildJob(Exe, Plat,
    function(pQuestion: string): Boolean
    begin
      Result:= IdeMessageDlg(pQuestion, mtConfirmation, [mbYes, mbNo], 0) = mrYes;
    end);
  if Job = nil then Exit;

  var OutPath: string:= TPath.Combine(TPath.GetTempPath, 'drag-lint-library-reindex.txt');
  { as for a project: the LSP must let go of the index before the indexer writes it }
  Job.OnPreRun   :=
    procedure
    begin
      if GLspClient = nil then Exit;
      GLspClient.Stop;
      FreeAndNil(GLspClient);
    end;
  Job.OnDone     :=
    procedure(AExit: Integer; AOut: string)
    begin
      try TFile.WriteAllText(OutPath, if Trim(AOut) = '' then '(no output)' else AOut); except on E: Exception do DLT('menu', 'library rebuild log: ' + E.Message); end;
      DLOpenInEditor(OutPath);
    end;
  DLT('menu', 'enqueue(library rebuild): ' + Job.CmdLine);
  JobQueue.Enqueue(Job);
end;

procedure InvokeResolveDbs(Sender: TObject);
begin
  DLRunReport('resolve-dbs --platform win64', 'drag-lint-resolve-dbs.txt');
end;

procedure InvokeLibraryDrift(Sender: TObject);
begin
  DLRunReport('library-drift', 'drag-lint-library-drift.txt');
end;

{ ---- Menu access for verbs that had none (owner ruling 2026-10-21) ----
  Registry verdicts: docs\registry-review-2026-10-21\ENGINE-menu-access.tsv.
  Every handler here only BUILDS an engine command line and hands it to
  DLRunReport (async, report opens in an editor buffer) or to the job queue
  (maintenance, which needs the LSP's DB handle released). None computes
  anything itself. }

const
  { Longest a DB-mutating maintenance job or whole-index documenting run may take. }
  DL_LONG_JOB_MS = 600000;
  { Hop limit passed to call-path. }
  DL_CALLPATH_MAX_DEPTH = 8;

/// <summary>Prompts for one free-text argument and rejects a double quote,
/// which would break the quoted engine argument.</summary>
/// <param name="pPrompt">Prompt shown in the input box.</param>
/// <param name="pDefault">Initial value (for example the identifier at the caret).</param>
/// <param name="pValue">Receives the trimmed text when the result is True.</param>
/// <returns>True when the user confirmed a non-empty, quote-free value.</returns>
function DLAskText(const pPrompt, pDefault: string; out pValue: string): Boolean;
begin
  pValue:= pDefault;
  Result:= IdeInputQuery('drag-lint', pPrompt, pValue) and (Trim(pValue) <> '');
  if Result then pValue:= Trim(pValue);
  if Result and (pValue.Contains('"')) then
  begin
    IdeShowMessage('drag-lint: the value must not contain a double-quote (").');
    Result:= False;
  end;
end;

/// <summary>Asks whether a source-changing command should be applied or only
/// previewed. Cancel means do nothing.</summary>
/// <param name="pWhat">One-line description of what the command changes.</param>
/// <param name="pApply">True for apply, False for a dry-run preview.</param>
/// <returns>False when the user cancelled (nothing must run).</returns>
function DLAskApply(const pWhat: string; out pApply: Boolean): Boolean;
begin
  pApply:= False;
  Result:= True;
  case IdeMessageDlg(pWhat + sLineBreak + sLineBreak +
                  'Yes = apply now (the engine keeps backup copies)' + sLineBreak +
                  'No  = preview only (dry run, nothing is changed)',
                  mtConfirmation, [mbYes, mbNo, mbCancel], 0) of
    mrYes: pApply:= True;
    mrNo : pApply:= False;
  else
    Result:= False;
  end;
end;

/// <summary>Command-line suffix for an apply decision.</summary>
/// <param name="pApply">True to emit the apply flag.</param>
/// <returns>' --apply' or an empty string.</returns>
function DLApplyArg(pApply: Boolean): string;
begin
  Result:= '';
  if pApply then Result:= ' --apply';
end;

/// <summary>Saves all modified modules before an apply, because the engine
/// edits files on disk. Does nothing for a preview.</summary>
/// <param name="pApply">True when the command will change files.</param>
procedure DLSaveAllIfApply(pApply: Boolean);
var
  MS: IOTAModuleServices;
begin
  if pApply and Supports(BorlandIDEServices, IOTAModuleServices, MS) then MS.SaveAll;
end;

/// <summary>Resolves the project index or tells the user there is none.</summary>
/// <param name="pDb">Receives the index path.</param>
/// <returns>True when an index database was found.</returns>
function DLNeedDb(out pDb: string): Boolean;
begin
  pDb:= ResolvePrimaryIndexDb;
  Result:= pDb <> '';
  if not Result then IdeShowMessage('drag-lint: no project index.');
end;

{ Runs a DB-mutating maintenance command through the job queue with the LSP
  stopped first (a live LSP connection holds the DB's WAL lock). Same shape as
  InvokeAutoDocumentProject; the report lands in an editor buffer. }
procedure DLRunMaintenanceJob(const pTitle, pCmdTail, pOutBase, pKey: string);
var
  OutPath: string;
  Job    : TDragLintJob;
begin
  OutPath:= TPath.Combine(TPath.GetTempPath, pOutBase);
  DLT('menu', 'enqueue(maintenance): ' + pCmdTail);
  Job:= TDragLintJob.Create;
  Job.Kind       := jkReindex;
  Job.Title      := pTitle;
  Job.CoalesceKey:= pKey;
  Job.CmdLine    := Format('"%s" %s', [DLExe64, pCmdTail]);
  Job.TimeoutMs  := DL_LONG_JOB_MS;
  Job.OnPreRun   :=
    procedure
    begin
      if GLspClient <> nil then
      begin
        GLspClient.Stop;
        FreeAndNil(GLspClient);
      end;
    end;
  Job.OnDone     :=
    procedure(AExit: Integer; AOut: string)
    var S: string;
    begin
      S:= AOut;
      if Trim(S) = '' then S:= '(no output)';
      if AExit <> 0 then S:= Format('[%s exited %d]'#13#10, [pTitle, AExit]) + S;
      try TFile.WriteAllText(OutPath, S);
      except on E: Exception do DLT('menu', 'maintenance report write failed: ' + E.Message); end;
      DLOpenInEditor(OutPath);
    end;
  JobQueue.Enqueue(Job);
end;

/// <summary>Lists the resolved outgoing calls of the routine named in the prompt
/// (find-callees), the counterpart of Find Callers for the other direction.</summary>
procedure InvokeFindCallees(Sender: TObject);
var
  Q, Db: string;
begin
  if not DLNeedDb(Db) then Exit;
  if not DLAskQName(Q) then Exit;
  DLRunReport(Format('find-callees --qname "%s" --db "%s"', [Q, Db]), 'drag-lint-find-callees.txt');
end;

/// <summary>N-deep resolved call tree of a routine, callers or callees
/// (callgraph, cycle-guarded, depth 3).</summary>
procedure InvokeCallGraphTree(Sender: TObject);
var
  Q, Db, Dir: string;
begin
  if not DLNeedDb(Db) then Exit;
  if not DLAskQName(Q) then Exit;
  case IdeMessageDlg('Call tree direction?' + sLineBreak + sLineBreak +
                  'Yes = callers (who calls it)' + sLineBreak +
                  'No  = callees (what it calls)',
                  mtConfirmation, [mbYes, mbNo, mbCancel], 0) of
    mrYes: Dir:= 'callers';
    mrNo : Dir:= 'callees';
  else
    Exit;
  end;
  DLRunReport(Format('callgraph --qname "%s" --direction %s --depth 3 --db "%s"', [Q, Dir, Db]),
    'drag-lint-callgraph.txt');
end;

/// <summary>Shortest resolved call path from one routine to another
/// (call-path); the "from" box is pre-filled with the identifier at the caret.</summary>
procedure InvokeCallPath(Sender: TObject);
var
  A, B, Db: string;
begin
  if not DLNeedDb(Db) then Exit;
  if not DLAskText('Call path FROM (qualified name):', IdentifierAtCursor, A) then Exit;
  if not DLAskText('Call path TO (qualified name):', '', B) then Exit;
  DLRunReport(Format('call-path --from "%s" --to "%s" --max-depth %d --db "%s"', [A, B, DL_CALLPATH_MAX_DEPTH, Db]),
    'drag-lint-call-path.txt');
end;

/// <summary>Finds the unit that declares a symbol and, on request, adds it to
/// the active unit's uses clause (find-unit). Saves all modules first because
/// the engine edits the file on disk.</summary>
procedure InvokeFindUnit(Sender: TObject);
var
  Sym, Pas, Db: string;
  Apply       : Boolean;
begin
  if not DLActivePas(Pas) then
  begin
    IdeShowMessage('drag-lint: open a .pas unit first.');
    Exit;
  end;
  if not DLNeedDb(Db) then Exit;
  if not DLAskText('Symbol to find the declaring unit of:', IdentifierAtCursor, Sym) then Exit;
  if not DLAskApply('Add the declaring unit of "' + Sym + '" to the uses clause of ' +
                    ExtractFileName(Pas) + '?', Apply) then Exit;
  DLSaveAllIfApply(Apply);
  DLRunReport(FindUnitCmdTail(Sym, Pas, DLApplyArg(Apply), Db, DLExistingLibraryDb),
    'drag-lint-find-unit.txt');
end;

/// <summary>Opens the Extract Method dialog for the current selection. The
/// implementation lives in DragLint.Plugin.Keyboard (it needs the key-binding
/// reload path); Keyboard registers it in DLExtractMethodHandler on load.</summary>
procedure InvokeExtractMethodMenu(Sender: TObject);
begin
  if Assigned(DLExtractMethodHandler) then DLExtractMethodHandler
  else IdeShowMessage('drag-lint: Extract Method is not available (keystroke module not loaded).');
end;

/// <summary>Lists the record/class helpers that target a type (helpers-of).</summary>
procedure InvokeHelpersOf(Sender: TObject);
var
  T, Db: string;
begin
  if not DLNeedDb(Db) then Exit;
  if not DLAskText('Type name (helpers that target it):', IdentifierAtCursor, T) then Exit;
  DLRunReport(HelpersOfCmdTail(T, Db, DLExistingLibraryDb), 'drag-lint-helpers-of.txt');
end;

/// <summary>Records a dl:ok review of one finding on the caret's line (allow): the other
/// way to `Allow this message` on the Structure form, with no Structure tree needed.</summary>
/// <remarks>The rule box is pre-filled when the diagnostics hold a rule for that line;
/// No in the question previews, Yes writes the marker. The engine builds the marker text.</remarks>
procedure InvokeAllowFinding(Sender: TObject);
const
  ALLOW_LINT_STALL_MS = 30000;
var
  ESS           : IOTAEditorServices;
  EV            : IOTAEditView      ;
  FileName, Rule: string            ;
  Line          : Integer           ;
  Diags         : TArray<TDragLintDiagnostic>;
begin
  EV:= nil;
  if Supports(BorlandIDEServices, IOTAEditorServices, ESS) then EV:= ESS.TopView;
  if (EV = nil) or (EV.Buffer = nil) then
  begin
    IdeShowMessage('drag-lint: put the caret on the finding''s line in an editor first.');
    Exit;
  end;
  FileName:= EV.Buffer.FileName;
  Line:= EV.Position.Row - 1; { the cache is 0-based }
  Rule:= '';
  Diags:= Cache.GetForLine(FileName, Line);
  for var D in Diags do
    if D.Code <> '' then
    begin
      Rule:= D.Code;
      Break;
    end;
  { 1.70 ALLOW-PREFILL: the editor cache is empty until a lint ran for this buffer, which left the box blank on a line
    with a finding. Then ask the engine for this file's findings (off the main thread) and take the one on the line. }
  var LFile: string:= FileName;
  var LLine: Integer:= Line;
  var Finish: TProc<string>:=
    procedure(ARule: string)
    var
      LRule   : string;
      LDefault: string;
      LApply  : Boolean;
    begin
      LDefault:= ARule; { an out argument is cleared on entry: never pass the same variable as the default }
      if not DLAskText(Format('Rule to allow on line %d:', [LLine + 1]), LDefault, LRule) then Exit;
      if not DLAskApply(Format('Record a dl:ok review of %s on line %d?', [LRule, LLine + 1]), LApply) then Exit;
      DLSaveAllIfApply(LApply);
      DLRunReport(Format('allow "%s" --fix-line %d --fix-rule "%s"%s', [LFile, LLine + 1, LRule, DLApplyArg(LApply)]),
        'drag-lint-allow.txt');
    end;
  var LDb: string:= ResolvePrimaryIndexDb;
  if (Rule <> '') or (LDb = '') or not FileExists(LFile) then
  begin
    Finish(Rule);
    Exit;
  end;
  GEditorCommandRun.Start(Format('"%s" lint "%s" --json --db "%s"%s', [DLExe64, LFile, LDb, REINDEX_LIMIT_ARG]), ALLOW_LINT_STALL_MS,
    procedure(AExitCode: Integer; const AOutput: string)
    begin
      Finish(RuleAtLineFromLintJson(AOutput, LLine + 1));
    end);
end;

/// <summary>Lists the full transitive ancestor chain of a class or interface
/// (query ancestors); the name box is pre-filled with the identifier at the caret.</summary>
procedure InvokeQueryAncestors(Sender: TObject);
var
  T, Db: string;
begin
  if not DLNeedDb(Db) then Exit;
  if not DLAskText('Type name (list everything it descends from):', IdentifierAtCursor, T) then Exit;
  DLRunReport(AncestorsCmdTail(T, Db, DLExistingLibraryDb), 'drag-lint-ancestors.txt');
end;

/// <summary>Lists every class that descends from the named ancestor
/// (query descendants; derived interfaces are left out by the engine).</summary>
procedure InvokeQueryDescendants(Sender: TObject);
var
  T, Db: string;
begin
  if not DLNeedDb(Db) then Exit;
  if not DLAskText('Ancestor class (list every class derived from it):', IdentifierAtCursor, T) then Exit;
  DLRunReport(DescendantsCmdTail(T, Db, DLExistingLibraryDb), 'drag-lint-descendants.txt');
end;

/// <summary>Runs the project-scoped structural rules (god-class, unused public
/// symbol, layering and the rest) over the project index (lint-project, text).
/// Complements Run Lint All, which reports per-file findings.</summary>
procedure InvokeLintProject(Sender: TObject);
var
  Db: string;
begin
  if not DLNeedDb(Db) then Exit;
  DLRunReport(Format('lint-project --db "%s"', [Db]), 'drag-lint-lint-project.txt', DL_LONG_JOB_MS);
end;

/// <summary>Reruns a saved report, forms CSV, chart (.dot) or bundle folder
/// against the current index and shows before / delta / after (compare). Yes
/// picks a file, No picks a bundle folder, Cancel does nothing.</summary>
procedure InvokeCompareReport(Sender: TObject);
var
  Old: string;
  Dlg: TFileOpenDialog;
  Fil: TOpenDialog;
begin
  Old:= '';
  case IdeMessageDlg('Compare a saved report with the current code.' + sLineBreak + sLineBreak +
                  'Yes = pick a report (.txt), forms CSV or chart (.dot) file' + sLineBreak +
                  'No  = pick a chart bundle folder',
                  mtConfirmation, [mbYes, mbNo, mbCancel], 0) of
    mrYes:
      begin
        Fil:= TOpenDialog.Create(nil);
        try
          Fil.Title  := 'drag-lint: report to compare';
          Fil.Filter := 'Reports (*.txt;*.csv;*.dot)|*.txt;*.csv;*.dot|All files (*.*)|*.*';
          Fil.Options:= [ofFileMustExist, ofPathMustExist];
          if Fil.Execute then Old:= Fil.FileName;
        finally
          Fil.Free;
        end;
      end;
    mrNo:
      begin
        Dlg:= TFileOpenDialog.Create(nil);
        try
          Dlg.Title  := 'drag-lint: chart bundle folder to compare';
          Dlg.Options:= [fdoPickFolders, fdoPathMustExist];
          if Dlg.Execute then Old:= Dlg.FileName;
        finally
          Dlg.Free;
        end;
      end;
  end;
  if Old = '' then Exit;
  DLRunReport(Format('compare --old "%s" --format text', [Old]), 'drag-lint-compare.txt', DL_LONG_JOB_MS);
end;

/// <summary>Documents every public declaration of every unit in the project
/// index (document-all, no project scope). Unlike Auto-Document Whole Project
/// it is not limited to the compile closure's own units, so apply asks first.</summary>
procedure InvokeDocumentAll(Sender: TObject);
var
  Db   : string;
  Apply: Boolean;
begin
  if not DLNeedDb(Db) then Exit;
  if not DLAskApply('Document EVERY public declaration of EVERY unit in this index (' +
                    ExtractFileName(Db) + ')?', Apply) then Exit;
  DLSaveAllIfApply(Apply);
  DLRunReport(Format('document-all%s --db "%s"', [DLApplyArg(Apply), Db]),
    'drag-lint-document-all.txt', DL_LONG_JOB_MS);
end;

{ The active project's folder, or '' (with a message) when none is open. }
function DLNeedProjectDir(out pDir: string): Boolean;
var
  Proj: string;
begin
  Proj:= GetActiveProjectFile;
  pDir:= '';
  if Proj <> '' then pDir:= ExcludeTrailingPathDelimiter(ExtractFilePath(Proj));
  Result:= pDir <> '';
  if not Result then IdeShowMessage('drag-lint: no active project.');
end;

/// <summary>Lists the project tags carried by the documentation facts under the
/// active project's folder (doc-forget --list-tags, read-only).</summary>
procedure InvokeDocTagsList(Sender: TObject);
var
  Dir: string;
begin
  if not DLNeedProjectDir(Dir) then Exit;
  DLRunReport(Format('doc-forget --scope "%s" --list-tags', [Dir]), 'drag-lint-doc-tags.txt');
end;

/// <summary>Reaps one project tag from the inbound documentation facts under the
/// active project's folder (doc-forget --project), preview by default.</summary>
procedure InvokeDocForget(Sender: TObject);
var
  Dir, Tag: string;
  Apply   : Boolean;
begin
  if not DLNeedProjectDir(Dir) then Exit;
  if not DLAskText('Project tag to forget (see "List Documentation Project Tags"):', '', Tag) then Exit;
  if not DLAskApply('Reap tag "' + Tag + '" from the documentation facts under ' + Dir + '?', Apply) then Exit;
  DLRunReport(Format('doc-forget --scope "%s" --project "%s"%s', [Dir, Tag, DLApplyArg(Apply)]),
    'drag-lint-doc-forget.txt');
end;

/// <summary>Drops local-variable and parameter symbols from the project index and
/// vacuums it (purge-locals). A size escape hatch: the call graph is unchanged
/// and the next index run re-creates the rows. Runs through the job queue with
/// the LSP stopped.</summary>
procedure InvokePurgeLocals(Sender: TObject);
var
  Db: string;
begin
  if not DLNeedDb(Db) then Exit;
  if IdeMessageDlg('Shrink ' + ExtractFileName(Db) + '?' + sLineBreak + sLineBreak +
                'This drops local-variable and parameter symbols and vacuums the file. ' +
                'The call graph is unchanged; the next index run restores the rows.',
                mtConfirmation, [mbOK, mbCancel], 0) <> mrOk then Exit;
  DLRunMaintenanceJob('Purge locals', Format('purge-locals --db "%s"', [Db]),
    'drag-lint-purge-locals.txt', 'purge-locals:' + LowerCase(Db));
end;

/// <summary>Moves project index databases into each project's own _D-RAG folder
/// (migrate-dbs); preview by default, apply through the job queue.</summary>
procedure InvokeMigrateDbs(Sender: TObject);
var
  Apply: Boolean;
begin
  if not DLAskApply('Move project index databases into each project''s _D-RAG folder?', Apply) then Exit;
  if Apply then
    DLRunMaintenanceJob('Migrate DBs', 'migrate-dbs --apply', 'drag-lint-migrate-dbs.txt', 'migrate-dbs')
  else
    DLRunReport('migrate-dbs', 'drag-lint-migrate-dbs.txt');
end;

/// <summary>Opens the IDE Menu Reference help page (registry id
/// ide-menu-reference) at the configured help root.</summary>
procedure InvokeHelpMenuReference(Sender: TObject);
begin
  DLOpenHelp('ide-menu-reference');
end;

/// <summary>Opens the Effect Summary Legend help page (what the purity tokens
/// in a routine's effect summary mean; registry id effect-summary-legend).</summary>
procedure InvokeHelpEffectLegend(Sender: TObject);
begin
  DLOpenHelp('effect-summary-legend');
end;

/// <summary>Shows the drag-lint dock with the caret in its help line.</summary>
procedure InvokeHelpOnFeature(Sender: TObject);
begin
  ShowDragLintDockHelpLine;
end;

/// <summary>Opens the complete feature list at the configured help root.</summary>
procedure InvokeHelpAllFeatures(Sender: TObject);
begin
  DLOpenAllFeatures;
end;

const
  LINTALL_MSG_CAP = 2000; { max clickable findings posted per run (avoid flooding the pane) }
  LINTALL_GROUP_NAME = 'drag-lint lint-all';

{ v0.65.1: parse the lint-all report and post each finding to the IDE Messages
  view as a CLICKABLE tool message -- double-click jumps to file:line. Capped so a
  huge run (ORM3 saw 30k findings) cannot flood/freeze the pane; the full list
  stays in the opened report. Report line format (CLI DoLintAll):
    <fullpath>:<line>:<col>  [<severity>] <rule-id>: <message>
  Parsed right-to-left by ':' so the drive-letter colon in 'C:\...' is safe. }
{ Fetch-or-create the lint-all tab. NOT CACHED, and that is a decision rather
  than an oversight: FanOut holds an IOTAMessageGroup across background repaints
  and therefore needs an IOTAMessageNotifier to learn when the user closes the
  tab, because a stale reference is an access violation in someone else's stack.
  This path posts ONCE, synchronously, on the UI thread, from a user-initiated
  run -- the tab cannot be closed mid-loop -- so acquiring the group per run
  removes that hazard instead of guarding it. }
function EnsureLintAllGroup(const AMsgSvc: IOTAMessageServices): IOTAMessageGroup;
begin
  Result:= nil;
  if AMsgSvc = nil then Exit;
  try
    Result:= AMsgSvc.GetGroup(LINTALL_GROUP_NAME);
    if Result = nil then Result:= AMsgSvc.AddMessageGroup(LINTALL_GROUP_NAME);
  except
    on E: Exception do
    begin
      DLT('menu', 'lint-all: could not open the message group: ' + E.Message);
      Result:= nil;
    end;
  end;
end;

procedure PostLintReportToMessages(const AReportPath, AProjectPath: string);
var
  MS   : IOTAMessageServices;
  Grp  : IOTAMessageGroup   ;
  Lines: TArray<string>;
  RunTitle: string;
  Posted, Total, RulesShown: Integer;
  ParentRef, LineRef: Pointer;
  Chosen: TArray<TPaneRow>;
begin
  if not Supports(BorlandIDEServices, IOTAMessageServices, MS) then Exit;
  if not FileExists(AReportPath) then Exit;
  try Lines:= TFile.ReadAllLines(AReportPath); except Exit; end;
  Posted:= 0;
  Total := 0;

  { One parent row per run, so a run is a single collapsible branch and the
    PREVIOUS run stays beside it to compare against after a fix. The tab is
    deliberately NOT cleared (owner's ruling); LINTALL_MSG_CAP is what keeps
    the accumulation bounded. }
  Grp      := EnsureLintAllGroup(MS);
  ParentRef:= nil;
  if Grp <> nil then
  begin
    RunTitle:= Format('%s-lint-all-%s',
      [ChangeFileExt(ExtractFileName(AProjectPath), ''),
       FormatDateTime('yyyy-mm-dd-hh-nn-ss', Now)]);
    try
      MS.AddToolMessage('', RunTitle, 'drag-lint', 0, 0, nil, ParentRef, Grp);
    except
      on E: Exception do
      begin
        DLT('menu', 'lint-all: parent row failed: ' + E.Message);
        ParentRef:= nil;
      end;
    end;
  end
  else
    { Degrade LOUDLY. Falling back to the flat Build tab silently would look
      exactly like the feature never shipped. }
    MS.AddTitleMessage('drag-lint: could not open the "' + LINTALL_GROUP_NAME +
                       '" tab -- findings are in the Build tab, ungrouped.');
  { WHY THE CAP NEEDED AN ALLOCATION RULE, not just a number (2026-09-13).

    The pane posted the report's FIRST 2000 lines. The report is ordered by
    file, and ~83% of a real ORM3 run is [info], so the 2000 slots filled with
    naming hints from the earliest files. The owner's report of it was
    "Messages window doesn't have the circular dependency report at all", and
    that was exactly right: circular-uses sat at report line 29457 of 49242 and
    never got a slot -- two architectural warnings lost to thirteen thousand
    hints.

    The rule is now COVERAGE FIRST: every rule that fired gets one row before
    any rule gets a second, then the remainder fills worst-severity-first.

    It lives in DragLint.Plugin.LintOutputParse rather than here because that
    unit is ToolsAPI-free and has a console harness, and this one can never
    have either. An allocation rule nobody can test is precisely how the
    fan-out defect survived three sessions. }
  Chosen:= SelectPaneRows(Lines, LINTALL_MSG_CAP, Total, RulesShown);
  for var R: TPaneRow in Chosen do
  begin
    if Grp <> nil then
    begin
      LineRef:= nil;
      MS.AddToolMessage(R.FileName, R.Text, 'drag-lint', R.Line, R.Col, ParentRef, LineRef, Grp);
    end
    else
      MS.AddToolMessage(R.FileName, R.Text, 'drag-lint', R.Line, R.Col);
    Inc(Posted);
  end;

  { SAY WHAT WAS LEFT OUT AND ON WHAT PRINCIPLE. A bare "capped" invites exactly
    the conclusion the owner drew -- that a finding is missing because it does
    not exist. }
  if Total > Posted then
    MS.AddTitleMessage(Format('drag-lint: %d of %d findings posted (cap %d). All %d rule(s) that fired are represented, worst severity first -- full list in %s',
                              [Posted, Total, LINTALL_MSG_CAP, RulesShown, AReportPath]))
  else if Posted > 0 then
    MS.AddTitleMessage(Format('drag-lint: %d clickable finding(s) -- double-click a line to jump to source.', [Posted]))
  else
    MS.AddTitleMessage('drag-lint: no findings.');
end;

{ v0.63: run lint-all on the active project in the background, then open the
  generated report and post a one-line summary to the Messages view. Mirrors
  InvokeReindexProject (async thread + capture + TThread.Queue marshal-back).
  lint-all exit codes: 0 = no findings, 1 = findings (both success), 2 = error, or an incomplete report (it says so). }
procedure InvokeLintAll(Sender: TObject);
var
  Proj, Db, LibDb, OutPath, Cmd: string;
  MS: IOTAModuleServices;
begin
  Proj:= GetActiveProjectFile;
  if Proj = '' then
  begin
    IdeShowMessage('drag-lint: no active project.');
    Exit;
  end;
  { Resolve the index DB the manifest-aware way -- the index lives in the
    project's own <projdir>\_D-RAG\<projname>.sqlite (a Library or SQL
    manifest section instead resolves to a shared outDir, e.g.
    ...\DB\ORM3\CLIENT\Micronite2027.sqlite), so the simple <dproj>.sqlite
    path misses either case (false "no index"). }
  Db:= '';
  try
    for var Dbc in ResolveActiveIndexDbs(LoadSettings) do
      if FileExists(Dbc) then
      begin
        Db:= Dbc;
        Break;
      end;
  except
    Db:= '';
  end;
  if (Db = '') or not FileExists(Db) then Db:= ManifestDbForFile(Proj);
  if (Db = '') or not FileExists(Db) then Db:= GetActiveProjectDb;
  if (Db = '') or not FileExists(Db) then
  begin
    IdeShowMessage('drag-lint: no index found for this project. ' +
      'Run drag-lint > Index && Maintenance > Rebuild Index for This Project first.');
    Exit;
  end;
  if Supports(BorlandIDEServices, IOTAModuleServices, MS) then MS.SaveAll;
  OutPath:= TPath.Combine(ExtractFilePath(Proj), 'lint-report-' + FormatDateTime('yyyymmdd-hhnnss', Now) + '.txt');
  { lint-all takes the FIRST existing --db as the project index and the SECOND as
    the platform library index. Passing only the project DB left the library
    source empty, so used-unit-not-resolvable flagged every third-party and RTL
    unit the project legitimately uses -- 420 of 1871 findings on DataCopy, 333 of
    them pure noise. Append library-<active platform>.sqlite so the rule can tell
    "unit the compiler resolves from the library path" from "unit that resolves
    nowhere". Omitted silently when the library DB has not been built. }
  LibDb:= '';
  try LibDb:= GetPlatformAwareLibraryDbPath(LoadSettings); except LibDb:= ''; end;
  if (LibDb <> '') and FileExists(LibDb) then
    Cmd:= Format('"%s" lint-all --db "%s" --db "%s" --project "%s" --out "%s"', [DLExe64, Db, LibDb, Proj, OutPath])
  else
    Cmd:= Format('"%s" lint-all --db "%s" --project "%s" --out "%s"', [DLExe64, Db, Proj, OutPath]);
  Cmd:= Cmd + REINDEX_LIMIT_ARG;
  DLT('menu', 'enqueue(lint-all): ' + Cmd);
  { v0.65.1: enqueue on the R2 job queue (serialized with reindex / forms-csv);
    the drag-lint dock status bar shows live % while it runs. The queue parses
    the "lint-all: [i/N] NN% file" progress lines internally to drive the bar, so
    the per-percent Messages spam is gone -- only the start line + final summary
    are posted (still useful when the dock is closed). }
  var MsgStart: IOTAMessageServices;
  if Supports(BorlandIDEServices, IOTAMessageServices, MsgStart) then
    MsgStart.AddTitleMessage('drag-lint: lint-all queued -- live progress in the drag-lint dock status bar; the report opens here when done.');
  var LJob: TDragLintJob:= TDragLintJob.Create;
  LJob.Kind       := jkLintAll;
  LJob.Title      := 'Lint All ' + ChangeFileExt(ExtractFileName(Proj), '');
  LJob.CoalesceKey:= 'lint-all:' + LowerCase(Db);
  LJob.CmdLine    := Cmd;
  LJob.Streaming  := True;
  { 1.31.6: a streaming job's deadline is now ENFORCED (it had none), so it is
    set here rather than inherited from the 180 s default: one hour bounds a hung
    engine without killing a slow lint-all on a large closure. }
  LJob.TimeoutMs  := MinsPerHour * SecsPerMin * MSecsPerSec;
  LJob.OnDone     :=
    procedure(AExit: Integer; AOut: string)
    var
      MsgSvc : IOTAMessageServices;
      Summary: string;
    begin
      { exit 2 with the summary line = the report is there, but incomplete: a file was not read or a rule not finished }
      if (AExit = 2) and not AOut.Contains(' file(s) scanned') then
      begin
        IdeShowMessage('drag-lint: lint-all failed (no index?). See plugin log.');
        Exit;
      end;
      if FileExists(OutPath) then
      begin
        PostLintReportToMessages(OutPath, Proj); { post each finding as a clickable Messages entry }
        DLOpenInEditor(OutPath);           { + open the full report }
      end;
      Summary:= Trim(AOut);
      if Summary <> '' then Summary:= Trim(Copy(Summary, LastDelimiter(#10, Summary) + 1, MaxInt));
      if Supports(BorlandIDEServices, IOTAMessageServices, MsgSvc) then
      begin
        var Unread: string:= NotReindexedNotice(AOut);
        if Unread <> '' then MsgSvc.AddTitleMessage('drag-lint: ' + Unread);
        MsgSvc.AddTitleMessage('drag-lint ' + Summary);
      end;
    end;
  JobQueue.Enqueue(LJob);
end;

{ v1.7 B3: bring up the ghost-text endpoint KAI is already configured to call.

  The IDE has been logging `os error 10061` against
  http://127.0.0.1:8765/api/generate on every keystroke KAI tries to complete:
  the settings for this existed, and nothing ever listened. This is the
  listener.

  WHAT IT ANSWERS, AND WHY THAT IS DELIBERATELY LITTLE. drag-lint has no
  language model. The provider below returns an EMPTY completion for every
  request, which is a well-formed answer that silences the error without
  inventing code. Serving plausible-looking invented text would be far worse
  than serving nothing: the client cannot tell it from a real suggestion.

  WHAT IS NOT WIRED YET, and why not. An index-derived completion needs the
  file and cursor the request is about, and llm-ls sends NEITHER -- only the
  OTA knows. Reaching the OTA from the server's accept thread means marshalling
  to the main thread, and then a blocking engine round-trip would sit on the
  IDE's main thread on every keystroke. That is a design that has to be
  measured in a running IDE before it is inflicted on one, so it is left to the
  session that has the IDE. Until then the honest answer is the empty one.

  Failure here is never fatal: StartWhen returns nil if the port is taken, and
  a completion provider that cannot start must not take the IDE down with it. }
procedure StartGhostTextServer;
var
  S: TDragLintSettings;
begin
  if GGhostText <> nil then Exit;

  { Route the server's own teardown trace into the plugin log. The unit has no
    log of its own on purpose -- it is core code shared with the CLI -- so
    without this the most informative lines about a stuck shutdown would be
    written nowhere. Assigned before Start so nothing can happen untraced. }
  GGhostTextTrace :=
    procedure(const AMsg: string)
    begin
      DLT('ghosttext', AMsg);
    end;

  S:= LoadSettings;
  GGhostText:= TGhostTextServer.StartWhen(
    S.EnableGhostText, S.GhostTextPort,
    function(const APrompt, ASuffix: string): string
    begin
      { The default, and for now the only, answer. See the note above. }
      Result:= '';
    end);
  if GGhostText <> nil then
    DLT('ghosttext', Format('listening on 127.0.0.1:%d', [GGhostText.Port]))
  else if S.EnableGhostText then
    DLT('ghosttext', Format('ENABLED but could not bind 127.0.0.1:%d -- is something else on it?', [S.GhostTextPort]));
end;

procedure RegisterDragLintMenu;
var
  Services: INTAServices;
  RootMenu: TMenuItem   ;
begin
  LogPluginModuleRange; { v1.62 SHUTDOWN-AV: once, at registration }
  if not Supports(BorlandIDEServices, INTAServices, Services) then Exit;

  StartGhostTextServer;

  GMenuItems:= TObjectList<TMenuItem         >.Create(True);
  GWrappers := TObjectList<TMenuActionWrapper>.Create(True);

  RootMenu:= TMenuItem.Create(nil);
  RootMenu.Caption:= 'drag-lint';
  { Top-level IDE menu (like TableTools): insert directly into the main menu bar
    instead of nesting under Tools.  RootMenu has NO component owner (Create(nil))
    and is added only as a menu CHILD here; GMenuItems is its sole owner and frees
    it on unload, at which point TMenuItem.Destroy removes it from the menu bar --
    so teardown stays single-owner (no double-free).  Falls back to the Tools
    submenu if the IDE main menu is unavailable. }
  if Services.MainMenu <> nil then Services.MainMenu.Items.Add(RootMenu)
  else Services.AddActionMenu('ToolsMenu', nil, RootMenu, True, True);
  GMenuItems.Add(RootMenu);
  { Session 27: retained (NOT owned -- GMenuItems is still the sole owner) so
    UpdateLspStatusIndicator can flag LSP trouble in the caption. Cleared in
    UnregisterDragLintMenu before GMenuItems frees it, so the indicator can
    never write through a dangling pointer during teardown. }
  GRootMenuItem:= RootMenu;

  { Full Compile Sweep pinned at the very top -- the most-used action (recompile
    all units + refresh compiler_findings, then auto-refresh the open file). }
  AddWrappedItem(RootMenu, 'Full Compile Sweep'         , InvokeFullCompileSweep);
  AddSeparator(RootMenu);
  { v0.42: daily-use actions on top; diagnostics & test harness bunched below
    a separator so the everyday items aren't lost among them. }
  AddWrappedItem(RootMenu, 'drag-lint Panel (dockable)', InvokeDockPanel  );
  AddWrappedItem(RootMenu, 'drag-lint Graph (dockable)', InvokeGraphWindow);
  AddWrappedItem(RootMenu, 'drag-lint Callers (dockable)', InvokeCallView);
  AddSeparator(RootMenu);
  AddWrappedItem(RootMenu, 'Hover at Cursor'            , InvokeHover           );
  AddWrappedItem(RootMenu, 'Go to Definition'           , InvokeGoToDefinition  );
  AddWrappedItem(RootMenu, 'Show Completion'            , InvokeCompletion      );
  AddWrappedItem(RootMenu, 'Show Signature Help'        , InvokeSignatureHelp   );
  AddWrappedItem(RootMenu, 'Find Usages...'             , InvokeFindUsages      );
  AddWrappedItem(RootMenu, 'Symbol Search...'           , InvokeSymbolSearch    );
  AddWrappedItem(RootMenu, 'Find Command...'           , InvokeFindCommand     );
  AddWrappedItem(RootMenu, 'Show Structure'             , InvokeShowStructure   );
  { 1.69 Refactor submenu (CLIIDE-3, owner 2026-12-15): the four refactorings that stood directly on the root menu,
    plus Enum Record Helper (was Generate && Export), Helpers of Type (was Inspect Symbol) and Allow a Finding (was
    Code Quality). Captions, shortcuts and handlers are unchanged. Extract Method has Ctrl+Alt+M; Safe Delete
    previews first and applies only on an explicit Yes. }
  var SubRefactor: TMenuItem:= TMenuItem.Create(RootMenu);
  SubRefactor.Caption:= 'Refactor';
  RootMenu.Add(SubRefactor);
  AddWrappedItem(SubRefactor, 'Rename Symbol...'        , InvokeRename          );
  AddWrappedItem(SubRefactor, 'Extract Method (selection)... (Ctrl+Alt+M)', InvokeExtractMethodMenu);
  AddWrappedItem(SubRefactor, 'Convert Public Field to Property at Cursor', InvokeConvertFieldToProperty);
  AddWrappedItem(SubRefactor, 'Helpers of Type...'      , InvokeHelpersOf       );
  AddWrappedItem(SubRefactor, 'Allow a Finding on This Line...', InvokeAllowFinding);
  AddWrappedItem(RootMenu, 'Format with YADF'           , InvokeFormatYadf      );
  AddWrappedItem(RootMenu, 'Format Whole Project with YADF...', InvokeFormatProjectYadf);
  AddWrappedItem(RootMenu, 'drag-lint Options...'       , InvokeOptionsDialog   );

  { v0.46: Uses & Dependencies submenu }
  AddSeparator(RootMenu);
  var SubUses: TMenuItem:= TMenuItem.Create(RootMenu);
  SubUses.Caption:= 'Uses && Dependencies';
  RootMenu.Add(SubUses);
  { THE SPLIT (2026-09-07). Fourteen items sat here in ONE flat list ordered
    by how each answer is computed, with nothing on screen saying which were
    reports and which were actions, nor whether an item touched the current
    unit or the whole project. They are grouped now by SCOPE -- the only
    distinction available to a user BEFORE clicking -- using disabled section
    headers rather than nested submenus, which would have cost an extra click
    on every item to fix a labelling problem.

    The fix surface goes FIRST and alone: it is the only entry here that
    changes anything, and everything below it reports.

    Two items LEFT. 'Convert Public Field to Property' is a refactor with no
    connection to uses -- filed here only because it was built as a
    'Quick-Fix' -- and now sits beside Rename Symbol on Refactor. The
    second Reverse Call Tree entry merged into the first; see
    InvokeReverseCallTreeChoose. }
  AddWrappedItem(SubUses, 'Uses && Deps Tab -- review && apply fixes...'               , InvokeUsesDepsTab     );
  AddWrappedItem(SubUses, 'Communities...'                                              , InvokeCommunities     );
  AddSeparator(SubUses);
  AddSectionHeader(SubUses, 'This unit / at the cursor');
  AddWrappedItem(SubUses, 'Uses Audit -- interface->impl moves + unused...'            , InvokeUsesAudit       );
  AddWrappedItem(SubUses, 'Uses Cleanup Preview (compiler-verified)...'                , InvokeUsesFix         );
  AddWrappedItem(SubUses, 'Add Missing Units to uses (whole unit)...'                  , InvokeSuggestUses     );
  AddWrappedItem(SubUses, 'Quick-Fix: Add Unit for Undeclared at Cursor (Ctrl+Alt+U)'  , InvokeQuickFixUses    );
  AddWrappedItem(SubUses, 'Quick-Fix: Add Unit for Inline Hint (H2443) at Cursor'      , InvokeQuickFixInlineHintUses);
  AddWrappedItem(SubUses, 'Find Unit for Symbol (add to uses)...'                      , InvokeFindUnit        );
  AddWrappedItem(SubUses, 'Impact / Blast Radius (symbol)...'                          , InvokeImpact          );
  AddWrappedItem(SubUses, 'Show Wiring (Spring4D DI + DFM events)...'                  , InvokeWiring          );
  AddWrappedItem(SubUses, 'Reverse Call Tree (who calls this, N-deep)...'              , InvokeReverseCallTreeChoose);
  AddWrappedItem(SubUses, 'Call Graph (Butterfly)...'                                  , InvokeButterfly       );
  AddWrappedItem(SubUses, 'Call Tree (callers or callees, N-deep)...'                  , InvokeCallGraphTree   );
  AddWrappedItem(SubUses, 'What This Routine Calls (callees)...'                       , InvokeFindCallees     );
  AddWrappedItem(SubUses, 'Call Path Between Two Routines...'                          , InvokeCallPath        );
  { 1.69 SHOW-GRAPH: the graph-shaped reports drawn as a graph (the Call Graph tab has the same as a button) }
  var SubShowGraph: TMenuItem:= TMenuItem.Create(SubUses);
  SubShowGraph.Caption:= 'Show as Graph';
  SubUses.Add(SubShowGraph);
  AddWrappedItem(SubShowGraph, 'Call Graph (Butterfly)...'                           , InvokeButterflyAsGraph   );
  AddWrappedItem(SubShowGraph, 'Call Tree (callers or callees)...'                   , InvokeCallTreeAsGraph    );
  AddWrappedItem(SubShowGraph, 'Interface Implementors...'                           , InvokeImplementorsAsGraph);
  AddWrappedItem(SubShowGraph, 'Circular Uses (cycles, edge to break in red)...'      , InvokeCircularUsesAsGraph);
  AddSeparator(SubUses);
  AddSectionHeader(SubUses, 'This project');
  AddWrappedItem(SubUses, 'Circular Uses Report (cycles + fix plan)...'                , InvokeCircularUses    );
  AddWrappedItem(SubUses, 'Fix Circular Uses Mechanically (dry run)...'                , InvokeCircularUsesFix );
  AddWrappedItem(SubUses, 'Reconcile Project Members (.dpr/.dproj)...'                 , InvokeReconcileProject);
  AddWrappedItem(SubUses, 'Uses Report (CSV)...'                                       , InvokeUsesReportCsv   );
  AddWrappedItem(SubUses, 'Dependency Report (third-party rollup)...'                  , InvokeDepsReport      );

  { Reports submenu (2026-10-05): every `ask` question, grouped by
    what the user selects. DragLint.Plugin.Reports owns the catalog and the
    runner; the items are still created HERE, through AddWrappedItem /
    AddSeparator / AddSectionHeader, so GMenuItems and GWrappers stay the one
    owner and the one teardown path for every drag-lint menu item. }
  var SubReports: TMenuItem:= TMenuItem.Create(RootMenu);
  SubReports.Caption:= 'Reports';
  RootMenu.Add(SubReports);
  BuildReportsMenu(SubReports,
    function(AParent: TMenuItem; const ACaption: string; AIndex: Integer): TMenuItem
    begin
      Result:= AddIndexedItem(AParent, ACaption, InvokeReportQuestionAt, AIndex);
    end,
    procedure(AParent: TMenuItem)
    begin
      AddSeparator(AParent);
    end,
    procedure(AParent: TMenuItem; const ACaption: string)
    begin
      AddSectionHeader(AParent, ACaption);
    end);
  { MOVED here from the root menu (2026-10-05, forms-csv v6): the tester CSV is
    a report, so it sits last on Reports instead of as a stand-alone item. }
  AddSeparator(SubReports);
  AddSectionHeader(SubReports, 'The forms');
  AddWrappedItem(SubReports, 'Fonts of the project', InvokeProjectFonts);
  AddWrappedItem(SubReports, 'Components of the project', InvokeProjectComponents);
  AddSectionHeader(SubReports, 'The program');
  AddWrappedItem(SubReports, 'Program start', InvokeProgramStart);
  AddWrappedItem(SubReports, 'Program end', InvokeProgramEnd);
  AddSectionHeader(SubReports, 'For testers');
  AddWrappedItem(SubReports, 'Forms for testers (CSV)...', InvokeGenerateFormsCsv);
  AddSectionHeader(SubReports, 'Kept by you');
  AddWrappedItem(SubReports, 'Maps of the project', InvokeProjectMaps);
  AddSectionHeader(SubReports, 'Is a saved report still true?');
  AddWrappedItem(SubReports, 'Compare a Saved Report or Chart with Current Code...', InvokeCompareReport);

  { 2.10 FORM-V16: Form Check submenu }
  var SubFormCheck: TMenuItem:= TMenuItem.Create(RootMenu);
  SubFormCheck.Caption:= 'Form Check';
  RootMenu.Add(SubFormCheck);
  AddWrappedItem(SubFormCheck, 'This form'               , InvokeFormCheckThis);
  AddWrappedItem(SubFormCheck, 'All forms of the project', InvokeFormCheckAll );
  AddWrappedItem(SubFormCheck, 'Realign preview'         , InvokeFormRealign  );

  { v0.46: Inspect Symbol submenu }
  var SubInspect: TMenuItem:= TMenuItem.Create(RootMenu);
  SubInspect.Caption:= 'Inspect Symbol';
  RootMenu.Add(SubInspect);
  AddWrappedItem(SubInspect, 'Class Surface...', InvokeClassSurface);
  AddWrappedItem(SubInspect, 'Symbol Slice...' , InvokeSymbolSlice );
  AddWrappedItem(SubInspect, 'Type at Cursor'  , InvokeTypeAtCursor);
  AddWrappedItem(SubInspect, 'Ancestors of Type (full chain)...', InvokeQueryAncestors  );
  AddWrappedItem(SubInspect, 'Descendants of Class...', InvokeQueryDescendants);

  { v0.46: Code Quality submenu }
  var SubQuality: TMenuItem:= TMenuItem.Create(RootMenu);
  SubQuality.Caption:= 'Code Quality';
  RootMenu.Add(SubQuality);
  AddWrappedItem(SubQuality, 'Run Lint All (Full Report)...', InvokeLintAll         );
  AddWrappedItem(SubQuality, 'Find Dead Code...'            , InvokeFindDeadCode    );
  AddWrappedItem(SubQuality, 'Find Undocumented (public)...', InvokeFindUndocumented);
  AddWrappedItem(SubQuality, 'Scan TODOs / FIXMEs...'       , InvokeScanTodos       );
  AddWrappedItem(SubQuality, 'Compiler Hints...'            , InvokeCompilerHints   );
  AddWrappedItem(SubQuality, 'Top Symbols (fan-in)...'      , InvokeTopSymbols      );
  AddWrappedItem(SubQuality, 'Project Structure Rules (god-class, layering...)...', InvokeLintProject);

  { v0.46: Generate / Export submenu }
  var SubGen: TMenuItem:= TMenuItem.Create(RootMenu);
  SubGen.Caption:= 'Generate && Export';
  RootMenu.Add(SubGen);
  AddWrappedItem(SubGen, 'Doc Comment Stub (symbol)...'  , InvokeGenerateDocs  );
  AddWrappedItem(SubGen, 'Auto-Document Whole Project...', InvokeAutoDocumentProject);
  AddWrappedItem(SubGen, 'Auto-Document Every Indexed Unit...', InvokeDocumentAll);
  AddWrappedItem(SubGen, 'List Documentation Project Tags', InvokeDocTagsList);
  AddWrappedItem(SubGen, 'Forget Documentation Project Tag...', InvokeDocForget);
  AddWrappedItem(SubGen, 'Unit Test Stub (symbol)...'    , InvokeGenerateTest  );
  AddWrappedItem(SubGen, 'Export Enums (Delphi const)...', InvokeExportEnums   );
  AddWrappedItem(SubGen, 'Export Graph (DOT)...'         , InvokeExportGraphDot);
  AddWrappedItem(SubGen, 'Show Graph (unit dependencies)...', InvokeExportGraphAsGraph); { 1.69 SHOW-GRAPH }
  AddWrappedItem(SubGen, 'Project Explorer...'           , InvokeProjectExplorer);
  AddWrappedItem(SubGen, 'Interactive Graph...'          , InvokeInteractiveGraph);
  AddWrappedItem(SubGen, 'Export to Obsidian...'         , InvokeExportObsidian);

  { C12 plugin half: hands the designer's selection to ConvRulesEditor. No existing item
    moved; the contract is docs\superpowers\specs\2026-10-06-c12-ide-convert-menu-design.md. }
  var SubConvert: TMenuItem:= TMenuItem.Create(RootMenu);
  SubConvert.Caption:= 'Convert Components';
  RootMenu.Add(SubConvert);
  var ConvertWrap: TMenuActionWrapper:= TMenuActionWrapper.Create(UpdateConvertComponentsMenu);
  GWrappers.Add(ConvertWrap);
  SubConvert.OnClick:= ConvertWrap.HandleClick;
  AddWrappedItem(SubConvert, 'Convert Selected Component(s)...', InvokeConvertSelectedComponents).Tag:= CONVERT_TAG_SELECTION;
  AddWrappedItem(SubConvert, 'Convert All of This Type on the Form...', InvokeConvertAllOfTypeOnForm).Tag:= CONVERT_TAG_SELECTION;
  AddSeparator(SubConvert);
  AddWrappedItem(SubConvert, 'Open Conversion Editor...', InvokeOpenConversionEditor).Tag:= CONVERT_TAG_OPEN;

  { E-BOOKMARKS IDE half: the // dl:bk comment anchors of the current unit. Strip and
    Restore dry-run first and write only after a Yes (nothing strips on its own). }
  var SubBookmarks: TMenuItem:= TMenuItem.Create(RootMenu);
  SubBookmarks.Caption:= 'Bookmarks';
  RootMenu.Add(SubBookmarks);
  AddWrappedItem(SubBookmarks, 'List Bookmarks in This Unit...', InvokeBookmarksList);
  AddWrappedItem(SubBookmarks, 'Go to Bookmark...', InvokeBookmarksGoto);
  AddSeparator(SubBookmarks);
  AddWrappedItem(SubBookmarks, 'Strip Bookmarks from This Unit...', InvokeBookmarksStrip);
  AddWrappedItem(SubBookmarks, 'Restore Bookmarks...', InvokeBookmarksRestore);

  { v0.46: Index && Maintenance submenu }
  var SubMaint: TMenuItem:= TMenuItem.Create(RootMenu);
  SubMaint.Caption:= 'Index && Maintenance';
  RootMenu.Add(SubMaint);
  { Named "Rebuild Index", not "Reindex": the action CLEARS the project's index
    and re-parses its whole compile closure. A "Refresh Index" (incremental
    recompile) item is expected to join it once out-of-scope eviction lands, so
    the two need names a user can tell apart BEFORE clicking the destructive one. }
  AddWrappedItem(SubMaint, 'Rebuild Index for This Project', InvokeReindexProject);
  AddWrappedItem(SubMaint, 'Rebuild Library Index'         , InvokeRebuildLibraryIndex);
  AddWrappedItem(SubMaint, 'Show Resolved DBs (debug)...', InvokeResolveDbs    );
  AddWrappedItem(SubMaint, 'Library Drift Check...'      , InvokeLibraryDrift  );
  AddWrappedItem(SubMaint, 'Shrink Index (purge locals)...', InvokePurgeLocals );
  AddWrappedItem(SubMaint, 'Migrate Index DBs to _D-RAG...', InvokeMigrateDbs  );

  { 1.52 command table (lane PLUGFRAME): each 1.52 command lives in its own
    DragLint.Plugin.Cmd.<X> unit and is placed here, HIDDEN until its lane
    enables it. Items go through AddWrappedItem, so GMenuItems / GWrappers
    stay the one owner and teardown path. Do not add 1.52 items above. }
  BuildCmd152Menu(RootMenu, Cmd152Table,
    function(AParent: TMenuItem; const ACaption: string; AClick: TCmd152Click): TMenuItem
    begin
      Result:= AddWrappedItem(AParent, ACaption, AClick);
    end);

  { ---- Compile & Analysis (daily use) ---- }
  AddSeparator(RootMenu);
  AddSectionHeader(RootMenu, 'Compile && Analysis');
  AddWrappedItem(RootMenu, 'Compile && Diagnose'            , InvokeCompileDiagnose);
  AddWrappedItem(RootMenu, 'Compile Buffer (unsaved)'       , InvokeGhostCheck     );
  { PLAN-lint-tree P5. Tier 3 normally waits for a quiet period; this is the
    manual path, for when you want the answer NOW rather than in fifteen
    seconds. It is also the only way to reach tier 3 while the automatic
    trigger is backing off. }
  AddWrappedItem(RootMenu, 'Compile Dependents'              , InvokeCompileDependents);

  { ---- About & Help ---- }
  AddSeparator(RootMenu);
  var SubHelp: TMenuItem:= TMenuItem.Create(RootMenu);
  SubHelp.Caption:= 'Help';
  RootMenu.Add(SubHelp);
  AddWrappedItem(SubHelp, 'Help on a feature...', InvokeHelpOnFeature);
  AddWrappedItem(SubHelp, 'All features (web)', InvokeHelpAllFeatures);
  AddWrappedItem(SubHelp, 'IDE Menu Reference', InvokeHelpMenuReference);
  AddWrappedItem(SubHelp, 'Effect Summary Legend', InvokeHelpEffectLegend);
  AddWrappedItem(RootMenu, 'About'                          , InvokeAbout          );

  { v0.42: also surface the dockable panel under View > Tool Windows. This item
    can NOT go through AddWrappedItem/GMenuItems: its Owner ends up being the
    IDE's Tool Windows menu item, so our GMenuItems teardown never frees it and
    it lingers after uninstall (-> duplicate + a stale entry that calls into the
    unloaded BPL). Instead: purge ANY pre-existing 'drag-lint' child first
    (catches stale entries from earlier installs, named or not), create one
    tracked item in GDockToolWinItem, and free it explicitly on teardown. }
  var ToolWin: TMenuItem:= FindViewToolWindowsMenu(Services);
  if ToolWin <> nil then
  begin
    RemoveChildrenByCaption(ToolWin, 'drag-lint'      );
    RemoveChildrenByCaption(ToolWin, 'drag-lint Graph');
    RemoveChildrenByCaption(ToolWin, 'drag-lint Callers');
    GDockToolWinItem:= TMenuItem.Create(ToolWin);
    GDockToolWinItem.Caption:= 'drag-lint';
    var DockWrap: TMenuActionWrapper:= TMenuActionWrapper.Create(InvokeDockPanel);
    GWrappers.Add(DockWrap);
    GDockToolWinItem.OnClick:= DockWrap.HandleClick;
    ToolWin.Add(GDockToolWinItem);

    { v0.43: second entry for the dedicated Graph window. }
    GGraphToolWinItem:= TMenuItem.Create(ToolWin);
    GGraphToolWinItem.Caption:= 'drag-lint Graph';
    var GraphWrap: TMenuActionWrapper:= TMenuActionWrapper.Create(InvokeGraphWindow);
    GWrappers.Add(GraphWrap);
    GGraphToolWinItem.OnClick:= GraphWrap.HandleClick;
    ToolWin.Add(GGraphToolWinItem);

    GCallViewToolWinItem:= TMenuItem.Create(ToolWin);
    GCallViewToolWinItem.Caption:= 'drag-lint Callers';
    var CallViewWrap: TMenuActionWrapper:= TMenuActionWrapper.Create(InvokeCallView);
    GWrappers.Add(CallViewWrap);
    GCallViewToolWinItem.OnClick:= CallViewWrap.HandleClick;
    ToolWin.Add(GCallViewToolWinItem);
  end; // if

  RegisterProjectNotifier;
  RegisterDragLintKeystrokes;
  RegisterDragLintEditViewNotifier;
  { 1.52 (lane PLUGCTX): the editor right-click submenu, from the Cmd152 table. }
  RegisterDragLintEditorLocalMenu;
  { v0.40.7: dwell tracker re-enabled with the 1600 ms threshold (was 600 ms)
    and the singleton guard, so it fires only on deliberate dwells and never
    competes with an already-visible popup. Menu InvokeHover does the richer
    three-section show with callers; dwell does the short LSP-only summary. }
  StartHoverTracker;

  { v0.42: auto-publish diagnostics on save (syntax errors + lint -> markers +
    the Structure 'Diagnostics' node). The hook is no-op until the LSP is up. }
  DragLint.Plugin.SaveNotifier.GAfterSaveDiagHook:= TriggerDiagnosticsOnSave;
  { v1.7: same request, different trigger -- the first time a .pas is activated.
    Without it a file that is only read never gets gutter marks at all, because
    diagnostics were published on save and on nothing else. }
  DragLint.Plugin.EditViewNotifier.GOnFileFirstSeenHook:= TriggerDiagnosticsOnSave;
  { v0.47: out-of-process compile-on-save -> surfaces compiler errors in the pane. }
  DragLint.Plugin.SaveNotifier.GAfterSaveCompileHook:= TriggerCompileOnSave;
  { PLAN-lint-tree P3/P5: the interface-change fan-out. StartFanOut installs the
    message-group notifier BEFORE the group exists, creates the tier-3 timer and
    assigns LiveDiagnostics.GFanOutHook -- which is nil until this runs, so a
    plugin without it simply never fans out rather than half-working. }
  DragLint.Plugin.FanOut.StartFanOut;
  { A save resets the discard back-off and FORCES a pending dependent compile.
    It deliberately does NOT end the edit episode: the question the fan-out
    answers -- does anything still point at what I removed -- spans saves. }
  DragLint.Plugin.SaveNotifier.GAfterSaveFanOutHook:= NotifyFanOutSave;
  { Batch E Task 3: butterfly Call Graph tab double-click nav -- DockForm cannot
    uses-import Editor (Editor already uses DockForm) and DLNavigateToSource is
    implementation-private here, so wire it through the same hook pattern as
    the SaveNotifier hooks above. }
  DragLint.Plugin.DockForm.GButterflyNav:= DLNavigateToSource;
  DragLint.Plugin.DockForm.GShowAsGraphHook:= DLShowButterflyAsGraph; { 1.69 SHOW-GRAPH: the Call Graph tab's Show as Graph }
  { E-BOOKMARKS IDE half: same hook pattern -- Bookmarks.pas does not use Editor. }
  DragLint.Plugin.Bookmarks.GBookmarkNavigate:=
    procedure(AFile: string; ALine: Integer)
    begin
      DLNavigateToSource(AFile, ALine);
    end;
  DragLint.Plugin.Bookmarks.GBookmarkPick:=
    function(ACaption, APrompt: string; AItems: TArray<string>): Integer
    begin
      Result:= IdePickFromList(ACaption, APrompt, AItems);
    end;
  { Session 78: the job queue now DEFERS heavy jobs while `ide-release` holds
    the engine, and says so once per deferral episode. It reports through a
    hook rather than calling DebugLog directly because JobQueue.pas must stay
    free of ToolsAPI -- its headless harness compiles it into a console
    program with no IDE at all. }
  DragLint.Plugin.JobQueue.GJobQueueDoneRunner:= procedure(pWork: TProc) begin RunInMessageLoop(pWork); end;
  DragLint.Plugin.JobQueue.GJobQueueDeferredHook:=
    procedure (AText: string)
    begin
      DebugLog(AText);
    end;
  GUsagesLspClient:= CurrentLspClient;
  { O-PLUGIN-EMPTY-EXE: any spawn refused for want of an engine says so on the status
    bar; a note, not a dialog, because background spawns (outline, live lint) refuse too. }
  DragLint.Plugin.ProcRun.GEngineMissingHook:=
    procedure
    begin
      DLT('exe', ENGINE_NOT_FOUND_MSG);
      QueueOwned(
        procedure
        begin
          SetDragLintNote('drag-lint: ' + ENGINE_NOT_FOUND_MSG);
        end);
    end;
  { PLUGINFIX24: the stderr notes of a JSON run (kept out of the parsed output) go to the plugin log }
  DragLint.Plugin.ProcRun.GEngineStderrHook:=
    procedure(pLine: string)
    begin
      DLT('engine', 'stderr: ' + pLine);
    end;
  { LOCK28: a source file the engine could not read is a line in the Messages pane, once per project, never a finding }
  DragLint.Plugin.ProcRun.GUnreadFileHook:=
    procedure(pPath, pReason: string)
    begin
      ShowServerText(LSP_METHOD_SHOW_MESSAGE, LSP_MESSAGE_TYPE_WARNING, 'drag-lint: ' + pReason);
    end;
  { v0.47: auto-compile the UNSAVED buffer when editing goes idle (AutoCompileBuffer),
    so compiler errors on unsaved code appear without saving or the menu. The runner
    calls this on the main thread; RunGhostCheckAsync is single-flight + restores. }
  DragLint.Plugin.LiveDiagnostics.GIdleGhostCheckHook:=
  function: Boolean
    begin
      Result:= False;
      try Result:= RunGhostCheckAsync(False); except end;
      { Task 6: ADD-alongside sweep on the SAME idle trigger -- keeps
        compiler_findings fresh as the user edits, not just on save. Queued, so
        it cannot slow down or block the ghost-check above. '' guards inside
        EnqueueRefreshFindings make this a silent no-op when no project is open.

        2026-08-17 -- GATED ON Result, WHICH IT WAS NOT. RunGhostCheckAsync is
        single-flight: when a check is already in flight it returns False and
        does nothing. This spawn sat OUTSIDE that latch, so every idle tick
        started a refresh-findings process even while the ghost check itself was
        being skipped -- and refresh-findings RECOMPILES UNITS, so each one is
        real CPU, not a cheap probe.

        Measured from a live session: 32 spawns, ~20 of them inside 9 seconds
        (roughly one per 250 ms, the tick interval). The LSP happened to start
        into that load and its `initialize` took 101 s against a 45 s client
        timeout, which surfaced to the user as "LSP initialize handshake
        failed" -- a message about a handshake that had in fact succeeded.
        The comment above used to claim this was "debounced by GHOST_IDLE_MS";
        the debounce gates the TICK, not this call, so it never applied here.

        Gating on Result means exactly one refresh per ghost check that
        actually ran, which was the original intent.

        v(SESSION 74) -- AND THE GATE WAS ONLY HALF THE FIX, which is worth
        stating because the 2026-08-17 note above reads as if it closed this.
        Gating reduced the RATE; it could not stop two refreshes overlapping on
        one database, nor one colliding with a reindex holding the WAL lock.
        Enqueueing does both: the queue serialises against those siblings, and
        the per-DB CoalesceKey means a burst of idle ticks leaves ONE pending
        sweep instead of N running ones. }
      if Result then
        try EnqueueRefreshFindings(GetActiveProjectFile, ResolvePrimaryIndexDb, False); except end;
    end;
    { v0.47: best-effort crash recovery on startup -- if a project is already open,
    restore any file left overlaid by an interrupted ghost-check --in-place (no prompt;
    only posts to the Messages pane if there is something to tell). The "Recover
    Buffer-Compile Files" menu is the reliable manual fallback. }
    try RunGhostRecover(False); except end;

    { v0.42: live edit-time diagnostics (debounced buffer lint via the provider
    registry). }
    StartLiveDiagnostics;

    { v0.46: automatic completion trigger (pops on a typed '.'; debounced). }
    StartAutoComplete;

    { v0.46 lightbulb: clicking "... add unit X to the uses clause" in a diagnostic
    hover popup inserts the unit. }
    DragLint.Plugin.HoverForm.GOnAddUnit:=
    procedure(U: string)
      var Ins: string;
      begin
        if DLAddUnitsToImplUses([U], Ins) then IdeShowMessage('drag-lint: added unit to the implementation uses clause: ' + Ins)
        else IdeShowMessage('drag-lint: could not add ' + U + '. Open the .pas and place the caret in it, then retry.');
      end;

      { v8: clicking a definition row in the hover popup navigates to the def's .pas.
    The popup knows only the qname + line; resolve it to an absolute path via the
    index ("file" in query JSON) -- project DB first, then the library DB so
    RTL/VCL/DevExpress defs resolve too -- then open the SOURCE (code) view. The
    popup display stays clean; the path is resolved here, on click. }
      DragLint.Plugin.HoverForm.GOnNavigateToQname:=
      procedure(AQName: string; ALine: Integer)
        begin
          DLResolveQnameFileThen(AQName, [ResolvePrimaryIndexDb, DLLibraryDb], 0,
            procedure(AFile: string)
            begin
              { a unit outside the index: the card was made from the open file itself, so that file is the place }
              var Place: string:= if AFile <> '' then AFile else OpenFileOfQname(AQName, OpenSourceFiles(False));
              if Place <> '' then DLNavigateToSource(Place, ALine)
              else IdeShowMessage('drag-lint: could not locate ' + AQName + ' in the project or library index; open it manually.');
            end);
        end;

        { TEMP debug telemetry: fresh log per session + record the resolved engine. }
        DLTReset;
        DLT('startup', 'plugin registered; BPL=' + GetModuleName(HInstance));
        DLT(
          'startup',
          'engine beside BPL=' + ExtractFilePath(GetModuleName(HInstance)) + 'drag-lint.exe' + ' (exists=' + BoolToStr(FileExists(ExtractFilePath(GetModuleName(HInstance))
            + 'drag-lint.exe'), True) + ')');
      end; // procedure

      procedure UnregisterDragLintMenu;
      begin
        { TEARDOWN TRACE (2026-08-26). bds.exe has twice failed to exit after the IDE
          window closed. Captured live the second time: no main window, 0.00s CPU over
          3s, ten minutes silent -- yet 127.0.0.1:8765 was STILL LISTENING and the LSP
          child was still alive. Both are torn down near the END of this procedure, so
          it blocked partway and nothing recorded where.
        
          Six of the steps below have NO try/except, so an exception aborts teardown
          just as silently as a hang does -- and either way the BPL is left half torn
          down with live threads in its code segment.
        
          Each step logs BEFORE it runs. DLT appends per call, so the line reaches disk
          before the step is entered, and the LAST teardown line in
          drag-lint-telemetry.log therefore NAMES the step that did not return.
          Reaching COMPLETE means this procedure is not the culprit. }
        TDStep('ENTER UnregisterDragLintMenu (called from finalization)');
        { v0.40.8d: close hover popup before tearing down notifiers, otherwise
    its 150 ms watch timer can fire after the BPL's HoverForm DCU has
    been unloaded -- observed as an IDE crash on Uninstall. }
        TDStep('-> FreeDragLintHovers');
        try FreeDragLintHovers; except end;  // dl:ok empty-except@ac1b -- teardown: the next step must run whatever this one raises
        TDStep('-> StopAutoComplete');
        CancelIndexWait;
        try StopAutoComplete; except end;
        TDStep('-> StopLiveDiagnostics');
        try StopLiveDiagnostics; except end;
        { v0.43: tear down the dedicated Graph window first so its frame dtor
    terminates the embedded drag_lint_graph.exe before the BPL unloads. }
        TDStep('-> UnregisterDragLintGraph');
        try UnregisterDragLintGraph; except end;
        TDStep('-> UnregisterDragLintCallView');
        UnregisterDragLintCallView;
        TDStep('-> UnregisterDragLintChart');
        try UnregisterDragLintChart; except end;  // dl:ok empty-except@88df -- teardown mirrors UnregisterDragLintGraph: a failing dockable unregistration must not stop the plugin shutdown
        TDStep('-> StopHoverTracker (NO try/except)');
        StopHoverTracker;
        TDStep('-> UnregisterDragLintEditViewNotifier (NO try/except)');
        UnregisterDragLintEditViewNotifier;
        TDStep('-> UnregisterDragLintEditorLocalMenu');
        UnregisterDragLintEditorLocalMenu;
        TDStep('-> UnregisterDragLintKeystrokes (NO try/except)');
        UnregisterDragLintKeystrokes;
        TDStep('-> UnregisterProjectNotifier (NO try/except)');
        UnregisterProjectNotifier;

        { Close the structure form and usages form if still open }
        TDStep('-> HideDragLintStructure (NO try/except)');
        HideDragLintStructure;
        TDStep('-> HideFindUsages (NO try/except)');
        HideFindUsages;

        { Session 27: drop the status-indicator reference BEFORE anything can
          free the menu item it points at. GMenuItems owns it; this is only a
          borrowed pointer, and a stale one would let UpdateLspStatusIndicator
          write a caption through freed memory during teardown. }
        GRootMenuItem := nil;
        GLspRetryAfter:= 0;

        { Close the About window -- it holds no OTA references, but leaving a
          form alive across a BPL unload is how the other teardown bugs here
          started. }
        TDStep('-> CloseAboutDialog');
        try CloseAboutDialog; except end;

        { v1.7 B3: close the ghost-text socket BEFORE anything else is torn
          down. It owns a thread blocked in accept, and a BPL unloaded with a
          live thread in its code segment is a crash, not a leak. }
        TDStep('-> GGhostText.Stop (closes listening socket, joins accept thread)');
        if GGhostText <> nil then
        begin
          try GGhostText.Stop; except end;
          FreeAndNil(GGhostText);
        end;

        { Stop LSP client first }
        TDStep('-> GLspClient.Stop (TerminateProcess; whole stop bounded to 2 s)');
        if GLspClient <> nil then
        begin
          GLspClient.Stop;
          FreeAndNil(GLspClient);
        end;
        { v0.42: free the View > Tool Windows entry explicitly (its Owner is the IDE
    menu, so GMenuItems won't reach it). Freeing removes it from the IDE menu --
    this is what stops a duplicate/stale entry surviving an uninstall. Do it
    before GWrappers so its OnClick wrapper isn't dangling. }
        TDStep('-> FreeAndNil tool-window items and menus');
        ShutdownConvertLaunch;
        FreeAndNil(GDockToolWinItem );
        FreeAndNil(GGraphToolWinItem);
        FreeAndNil(GCallViewToolWinItem);
        { Wrappers hold the OnClick method pointers; free them before the menu items }
        FreeAndNil(GWrappers );
        FreeAndNil(GMenuItems);
        TDStep('COMPLETE -- teardown returned normally');
      end; // procedure

const
  { v1.66 IDE-AV: one budget for joining every owned anonymous worker at unload;
    a worker that misses it is abandoned with the BPL pinned, so the IDE never waits longer. }
  OWNED_THREADS_JOIN_MS = 500;

    initialization

{ Install the LSP-backed caller-count source. Done HERE and not in the cache
  unit because the cache cannot see this one -- see LspCallerCounts. The hook
  is only ever consulted; if the server is down it answers False and the cache
  falls back to spawning, so installing it early costs nothing. }
SetCallerCountsHook(LspCallerCounts);
GEditorCommandRun:= TCliRunSlot.Create;
{ v1.62 SHUTDOWN-AV: every abandoned join (ghost text, job queue, LSP, pipe
  server, stand-down) names itself in the teardown log, and the plugin's own
  image range is logged so a shutdown AV's "read of <address>" can be matched
  against it after the fact (logged from RegisterDragLintMenu: no file I/O in initialization). }
GThreadJoinTrace:=
  procedure(const AMsg: string)
  begin
    DLT('teardown', 'JoinOrPin ' + AMsg);
  end;
{ v1.63 SHUT2: finalization BEGIN/END lines of units that also compile headless (JobQueue, ProcRun, OpenSourceServer). }
{ IDECLOSE29: DoneApplication frees the IDE's windows with our closures still queued; see GHostIsClosing. }
GHostIsClosing:=
  function: Boolean
  begin
    Result:= Application.Terminated or (csDestroying in Application.ComponentState);
  end;
GTeardownTrace:=
  procedure(const AMsg: string)
  begin
    DLT('teardown', AMsg);
  end;

finalization
{ TEARDOWN BRACKETING. An access violation while the IDE closes leaves NOTHING
  in the log -- the process is going away and the handler that would have said
  so is part of what is being torn down. Bracketing every finalization that
  holds an IDE notifier or interface turns that into a NAMED unit: the last
  'begin' with no matching 'end' is where it died. Cheap, and it is the only
  thing that makes a shutdown AV diagnosable after the fact. }
  TDStep('Editor: finalization BEGIN');
UnregisterDragLintMenu;

  FreeAndNil(GEditorCommandRun);
  { v1.66 IDE-AV: anonymous workers (CreateOwnedAnonymousThread) still running
    here are joined inside one budget or abandoned with the BPL pinned -- after
    the unload they would wake in the unmapped image. BEFORE the queue stop: a
    worker that ends now may queue a last closure, which the stop withdraws. }
  TDStep('Editor: owned threads abandoned=' + IntToStr(StopOwnedThreads(OWNED_THREADS_JOIN_MS)));
  { v1.63 SHUT2 (H2): closures the plugin queued for the main thread and that
    have not run yet are withdrawn here -- after the unload the IDE's message
    loop would call into the unmapped BPL (rtl370 AV). DRagLint.Core.ThreadJoin's
    own finalization repeats it for anything queued later. }
  TDStep('Editor: owned queue stopped; withdrawn=' + IntToStr(StopOwnedQueue));
  TDStep('Editor: finalization END; ' + ThreadJoinSummary);

end.
