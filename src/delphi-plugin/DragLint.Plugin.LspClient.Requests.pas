unit DragLint.Plugin.LspClient.Requests;

/// <summary>Requests and answers of the plugin's language server client: ids, waiting and asynchronous requests, late
/// answers, cancelling, notifications, and what "busy" and "stuck" mean.</summary>

interface

uses
  System.JSON
  , System.Generics.Collections
  , System.SyncObjs
  , DragLint.Plugin.LspClient.Transport
  ;

type
  /// <param name="AMethod"><!-- drag-lint:auto type -->const string</param>
  /// <param name="AParams"><!-- drag-lint:auto type -->TJSONValue</param>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.LspClient.pas), declaration (DragLint.Plugin.LspClient.Requests.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLspNotificationHandler = reference to procedure(const AMethod: string; AParams: TJSONValue);

  /// <summary>How an asynchronous request ended.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DragLint.Plugin.CallViewLsp.TCallViewLspEngine.Send (DragLint.Plugin.CallViewLsp.pas), DragLint.Plugin.Editor.DoCompletion (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeSignatureHelp (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.RequestHoverBundleAsync (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.RequestHoverTextAsync (DragLint.Plugin.Editor.pas) (+9 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDLLspReplyStatus = (
    lrsResult , { the engine answered with a 'result' member     }
    lrsError  , { the engine answered with an 'error' member     }
    lrsTimeout  { NOT FINAL: the request's budget passed and the  }
                { engine is still working; the answer follows    }
  );

  /// <summary>Receives the answer to RequestAsync, on the MAIN thread.</summary>
  /// <param name="AId">The id RequestAsync returned.</param>
  /// <param name="AStatus">How the request ended.</param>
  /// <param name="AReply">The FULL JSON-RPC envelope (jsonrpc, id, result |
  /// error) for lrsResult / lrsError; nil otherwise. Owned by the client and
  /// freed when the callback returns -- clone anything kept.</param>
  /// <remarks>
  /// Late results (owner ruling 2026-11-01): when the budget passes the
  /// callback runs ONCE with lrsTimeout -- a notice that the answer is late, so
  /// the caller can show it as pending -- and AGAIN with lrsResult / lrsError
  /// when the answer arrives. A caller that no longer wants it (superseded by a
  /// newer request) calls CancelRequest; nothing else drops a late answer.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.LspClient.pas), declaration (DragLint.Plugin.LspClient.Requests.pas), DragLint.Plugin.LspClient.Requests.DeliverReply (DragLint.Plugin.LspClient.Requests.pas), DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.RequestAsync (DragLint.Plugin.LspClient.Requests.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLspReplyProc = reference to procedure(AId: Integer; AStatus: TDLLspReplyStatus; AReply: TJSONValue);

  /// <summary>One request sent and not yet answered.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.LspClient.Requests.pas), DragLint.Plugin.LspClient.Requests.OutstandingNow (DragLint.Plugin.LspClient.Requests.pas), DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Create (DragLint.Plugin.LspClient.Requests.pas), DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.IsBusy (DragLint.Plugin.LspClient.Requests.pas), DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.IsStuck (DragLint.Plugin.LspClient.Requests.pas)</para>
  /// <para>Used in units: DragLint.Plugin.LspClient.Requests</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDLOutstanding = record
    /// <summary>GetTickCount64 when it was sent.</summary>
    Sent      : UInt64 ;
    /// <summary>True for a background method (caller counts, code lens): IsBusy ignores it.</summary>
    Background: Boolean;
  end;

  /// <summary>The requests of one client over its engine process.</summary>
  /// <remarks>
  /// RequestAsync, CancelRequest and Notify never wait on the engine; Request does.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.LspClient.pas)</para>
  /// <para>Used in units: DragLint.Plugin.LspClient</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDragLintLspRequests = class(TDragLintLspTransport)
    strict private
      FPendingRequests: TDictionary<Integer, TEvent>    ;
      FResponses      : TDictionary<Integer, TJSONValue>;
      FNextId         : Integer                         ;
      FOnNotification : TLspNotificationHandler         ;
      { Asynchronous requests still waiting for an answer, by id. }
      FAsync          : TDictionary<Integer, TObject>   ;
      { Cancel flags of async requests, kept past dispatch so a request
        cancelled while its answer is already queued is still dropped. }
      FFlags          : TDictionary<Integer, TObject>   ;
      { Every request sent and not yet answered (sync and async), with the tick
        it was sent at. A TIMED-OUT request stays here: the serial engine is
        still working on it, which is exactly what "busy" has to see. }
      FOutstanding    : TDictionary<Integer, TDLOutstanding>;
      FBusyAfterMs    : Cardinal                        ;
      FStuckAfterMs   : Cardinal                        ;
      /// <param name="AId"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="AMethod"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AParams"><!-- drag-lint:auto type -->TJSONValue</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (FWriter &lt;&gt; nil) and
      /// FWriter.Enqueue(TEncoding.UTF8.GetBytes(Format('Content-Length: %d'#13#10#13#10,
      /// [Length(Body)])) + Body).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Request (DragLint.Plugin.LspClient.Requests.pas), DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.RequestAsync (DragLint.Plugin.LspClient.Requests.pas)</para>
      /// <para>Calls: BoolToStr, DragLint.Plugin.LspClient.Transport.DebugLog, DragLint.Plugin.LspWriteQueue.TDLLspWriteQueue.Enqueue, Format</para>
      /// <para>Reads: FWriter</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.DebugLog"/>
      /// <seealso cref="DragLint.Plugin.LspWriteQueue.TDLLspWriteQueue.Enqueue"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelAllAsync"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelRequest"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function SendRequestFrame(AId: Integer; const AMethod: string; AParams: TJSONValue): Boolean;
      /// <summary><!-- drag-lint:auto sum -->After Stop NO callback runs -- not for
      /// requests still waiting, and not for answers already queued to the main thread
      /// (their flags are still in FFlags, which is pruned only once a delivery has run).
      /// A callback may capture the client or state the caller is about to free with it,
      /// so "told lrsFailed later" would be a use-after-free; callers watching for an
      /// answer notice the client was replaced instead.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.DropAllRequests (DragLint.Plugin.LspClient.Requests.pas)</para>
      /// <para>Calls: DragLint.Plugin.LspClient.Requests.IDLReplyFlag.SetCancelled, TDLFlagHolder</para>
      /// <para>Reads: FFlags, FAsync, FLock</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.IDLReplyFlag.SetCancelled"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelRequest"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Destroy"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.DispatchMessage"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure CancelAllAsync;
    strict protected
      /// <summary>Cancels every asynchronous request and forgets what the engine still owes.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelAllAsync</para>
      /// <para>Overrides: DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DropAllRequests</para>
      /// <para>Reads: FOutstanding, FLock</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelAllAsync"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelRequest"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Destroy"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.DispatchMessage"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DropAllRequests; override;
    protected
      /// <param name="AMsg"><!-- drag-lint:auto type -->TJSONValue</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DragLint.Plugin.LspClient.Requests.DeliverReply, FOnNotification, TDLAsyncEntry</para>
      /// <para>Overrides: DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DispatchMessage</para>
      /// <para>Reads: FOutstanding, FPendingRequests, FResponses, FAsync, FOnNotification, FLock   Writes: FLastRxTick</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.DeliverReply"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelAllAsync"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelRequest"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DispatchMessage(AMsg: TJSONValue); override;
      /// <summary><!-- drag-lint:auto sum -->Called by the ticker thread. An async
      /// request past its budget gets ONE lrsTimeout notice and STAYS in FAsync and
      /// FOutstanding (owner ruling 2026-11-01, fix/late-results): the engine is still
      /// working on it, its answer is delivered when it arrives, and the engine is not
      /// told to stop. A hung engine is the watchdog's business (IsStuck), not a
      /// per-request clock.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DragLint.Plugin.LspClient.Requests.DeliverReply, DragLint.Plugin.LspClient.Transport.DebugLog, DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.SampleEngineBeat, DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.SampleEngineCpu, Format, TDLAsyncEntry</para>
      /// <para>Overrides: DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.ExpireTimedOut</para>
      /// <para>Reads: FAsync, FLock</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.DeliverReply"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.DebugLog"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.SampleEngineBeat"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.SampleEngineCpu"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelAllAsync"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ExpireTimedOut; override;
    public
      /// <summary><!-- drag-lint:auto sum -->TDragLintLspRequests</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.Editor.EnsureLspClient (DragLint.Plugin.Editor.pas)</para>
      /// <para>Calls: DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create</para>
      /// <para>Overrides: DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create</para>
      /// <para>constructor</para>
      /// <para>Writes: FPendingRequests, FResponses, FAsync, FFlags, FOutstanding, FNextId, FBusyAfterMs, FStuckAfterMs</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelAllAsync"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelRequest"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Destroy"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.DispatchMessage"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Destroy, DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Stop</para>
      /// <para>Overrides: DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Destroy</para>
      /// <para>Reads: FPendingRequests, FResponses, FAsync, FFlags, FOutstanding</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Destroy"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Stop"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelAllAsync"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelRequest"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      destructor Destroy; override;
      /// <summary>Synchronous request: sends and WAITS up to ATimeoutMs.</summary>
      /// <param name="AMethod">JSON-RPC method.</param>
      /// <param name="AParams">Parameters; cloned. nil sends {}.</param>
      /// <param name="ATimeoutMs">How long to wait for the answer.</param>
      /// <returns>The full JSON-RPC envelope (caller frees), or nil on timeout.</returns>
      /// <remarks>
      /// BLOCKS the calling thread -- never call it from the IDE main
      /// thread (owner rule 2026-10-29); use RequestAsync there. The send itself
      /// never blocks.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.LspClient.TDragLintLspClient.Initialize (DragLint.Plugin.LspClient.pas)</para>
      /// <para>Calls: DragLint.Plugin.LspClient.Requests.OutstandingNow, DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.SendRequestFrame</para>
      /// <para>Returns: nil</para>
      /// <para>Reads: FNextId, FPendingRequests, FOutstanding, FResponses, FLock   Writes: FNextId</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.OutstandingNow"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.SendRequestFrame"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelAllAsync"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelRequest"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Request(const AMethod: string; AParams: TJSONValue; ATimeoutMs: Integer = 5000): TJSONValue;

      /// <summary>Sends a request and returns at once; the answer is delivered
      /// to AOnReply on the MAIN thread (TThread.ForceQueue).</summary>
      /// <param name="AMethod">JSON-RPC method.</param>
      /// <param name="AParams">Parameters; cloned, the caller keeps ownership. nil
      /// sends {}.</param>
      /// <param name="ATimeoutMs">After this, AOnReply gets an lrsTimeout NOTICE
      /// (the answer is late) and the request stays live: no $/cancelRequest is
      /// sent and the answer is still delivered when it arrives.</param>
      /// <param name="AOnReply">Callback; called once with the answer
      /// (lrsResult / lrsError), preceded by one lrsTimeout notice when the answer
      /// is late; never again after CancelRequest or Stop.</param>
      /// <returns>The request id (&gt; 0), or 0 when nothing was sent (queue full,
      /// pipe failed, not attached) -- AOnReply is then never called.</returns>
      /// <remarks>
      /// Never blocks and never waits on the engine.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.CallViewLsp.TCallViewLspEngine.Send (DragLint.Plugin.CallViewLsp.pas), DragLint.Plugin.Editor.DoCompletion (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeGoToDefinition (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeSignatureHelp (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.LspCallerCounts (DragLint.Plugin.Editor.pas) (+4 more)</para>
      /// <para>Calls: DragLint.Plugin.LspClient.Requests.IDLReplyFlag.GetDone, DragLint.Plugin.LspClient.Requests.OutstandingNow, DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.SendRequestFrame, TDLFlagHolder, UInt64</para>
      /// <para>Returns: 0; Id</para>
      /// <para>Reads: FNextId, FFlags, FAsync, FOutstanding, FWriter, FLock   Writes: FNextId</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.IDLReplyFlag.GetDone"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.OutstandingNow"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.SendRequestFrame"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelAllAsync"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelRequest"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function RequestAsync(const AMethod: string; AParams: TJSONValue; ATimeoutMs: Integer; const AOnReply: TLspReplyProc): Integer;

      /// <summary>Drops an asynchronous request: its callback will not run, even
      /// when the answer is already on its way, and $/cancelRequest is sent.</summary>
      /// <param name="AId">An id from RequestAsync; 0 and unknown ids are ignored.</param>
      /// <remarks>
      /// Main thread. Never blocks.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.CallViewLsp.TCallViewLspEngine.Cancel (DragLint.Plugin.CallViewLsp.pas), DragLint.Plugin.HoverTracker.TDragLintHoverHelper.CancelInflight (DragLint.Plugin.HoverTracker.pas), DragLint.Plugin.UsagesForm.TDragLintUsagesForm.CancelLspQuery (DragLint.Plugin.UsagesForm.pas)</para>
      /// <para>Calls: DragLint.Plugin.LspClient.Requests.IDLReplyFlag.SetCancelled, DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Notify, TDLFlagHolder</para>
      /// <para>Reads: FFlags, FAsync, FLock</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.IDLReplyFlag.SetCancelled"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Notify"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelAllAsync"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure CancelRequest(AId: Integer);

      /// <summary>Queues a notification; never blocks.</summary>
      /// <param name="AMethod">JSON-RPC method.</param>
      /// <param name="AParams">Parameters; cloned. nil sends {}.</param>
      /// <param name="ACoalesceKey">When not empty, replaces a not-yet-written
      /// notification with the same key (didChange per document).</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.Editor.BroadcastDidSaveForAffectedFiles (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeDiagnostics (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeRunAstChecks (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.SyncLiveBufferToLsp (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.TriggerDiagnosticsOnSave (DragLint.Plugin.Editor.pas) (+2 more)</para>
      /// <para>Calls: DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.WriteFramedMessage</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.WriteFramedMessage"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelAllAsync"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelRequest"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure Notify(const AMethod: string; AParams: TJSONValue; const ACoalesceKey: string = '');

      /// <summary>True when the engine has kept a request unanswered, or its
      /// stdin unread, for longer than BusyAfterMs.</summary>
      /// <returns>True while the oldest outstanding FOREGROUND request, or the
      /// current stdin write, is older than BusyAfterMs. Background requests
      /// (draglint/callerCounts, textDocument/codeLens) never count; a request whose frame could
      /// not be sent is never outstanding.</returns>
      /// <remarks>
      /// Callers use it to stop queueing more work (hover, code lens)
      /// behind a request the serial engine is still chewing on.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.Editor.DoCompletion (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.LspCallerCounts (DragLint.Plugin.Editor.pas), DragLint.Plugin.HoverTracker.TDragLintHoverHelper.OnTick (DragLint.Plugin.HoverTracker.pas)</para>
      /// <para>Calls: DragLint.Plugin.LspWriteQueue.TDLLspWriteQueue.WriteStalledMs</para>
      /// <para>Reads: FOutstanding, FBusyAfterMs, FLock, FWriter</para>
      /// <seealso cref="DragLint.Plugin.LspWriteQueue.TDLLspWriteQueue.WriteStalledMs"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelAllAsync"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelRequest"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function IsBusy: Boolean;

      /// <summary>True when requests are outstanding and the engine has made NO
      /// PROGRESS for longer than StuckAfterMs -- the watchdog's restart signal for
      /// a HUNG engine. Progress = a message received, or (1.40) its heartbeat
      /// status CHANGING; for an engine without a heartbeat, CPU burnt.</summary>
      /// <returns>True when the time since max(last message, last progress mark,
      /// oldest outstanding request) exceeds StuckAfterMs, or the stdin write has
      /// been blocked that long. The progress mark is the last heartbeat seq change
      /// once a beat was seen (CPU is then ignored: an engine spinning with a frozen
      /// status IS stuck), else the last CPU progress.</returns>
      /// <remarks>
      /// fix/late-results (owner ruling 2026-11-01): a slow engine that is
      /// working must never be restarted -- that loses every late result. The
      /// ticker asks the engine's heartbeat pipe (DRagLint.Core.ControlChannel
      /// RequestEngineBeat) every few seconds and samples CPU from the process
      /// handle; a client attached to bare pipes (tests) has neither unless
      /// NoteEngineBeat is called, and falls back to silence alone.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.Editor.EnsureLspClient (DragLint.Plugin.Editor.pas), DragLint.Plugin.HoverTracker.TDragLintHoverHelper.OnTick (DragLint.Plugin.HoverTracker.pas)</para>
      /// <para>Calls: DragLint.Plugin.LspWriteQueue.TDLLspWriteQueue.WriteStalledMs</para>
      /// <para>Returns: False; GetTickCount64 - Since &gt; FStuckAfterMs; FWriter.WriteStalledMs &gt; FStuckAfterMs</para>
      /// <para>Reads: FOutstanding, FStuckAfterMs, FLock, FLastRxTick, FBeatSeen, FLastBeatTick, FLastCpuTick, FWriter</para>
      /// <seealso cref="DragLint.Plugin.LspWriteQueue.TDLLspWriteQueue.WriteStalledMs"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelAllAsync"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelRequest"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function IsStuck: Boolean;

      /// <summary>Requests sent and not yet answered (timed-out ones included).</summary>
      /// <returns>The count; 0 when idle.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.Editor.EnsureLspClient (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.LspCallerCounts (DragLint.Plugin.Editor.pas)</para>
      /// <para>Returns: FOutstanding.Count</para>
      /// <para>Reads: FOutstanding, FLock</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelAllAsync"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.CancelRequest"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Destroy"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.DispatchMessage"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function OutstandingCount: Integer;

      property OnNotification: TLspNotificationHandler read FOnNotification write FOnNotification;
      /// <summary>Age in ms of an unanswered request that makes IsBusy True
      /// (default 3000).</summary>
      property BusyAfterMs : Cardinal read FBusyAfterMs  write FBusyAfterMs ;
      /// <summary>Time in ms without progress (no message, no CPU), with requests
      /// outstanding, that makes IsStuck True (default 180000).</summary>
      property StuckAfterMs: Cardinal read FStuckAfterMs write FStuckAfterMs;
  end;

implementation

uses
  System.SysUtils
  , Winapi.Windows
  , DRagLint.Core.ThreadJoin
  ;

const
  DEFAULT_BUSY_MS      = 3000;
  DEFAULT_STUCK_MS     = 180000;

type
  { Main-thread-only cancel mark shared by the client and the queued delivery
    closure. Reference-counted so the closure stays safe after the client is
    gone. }
  IDLReplyFlag = interface
    ['{6E0C4D8B-3F1A-4B9E-9C55-0B7E2A6F4D11}']
    function GetCancelled: Boolean;
    procedure SetCancelled(AValue: Boolean);
    function GetDone: Boolean;
    procedure SetDone(AValue: Boolean);
    property Cancelled: Boolean read GetCancelled write SetCancelled;
    property Done     : Boolean read GetDone      write SetDone     ;
  end;

  TDLReplyFlag = class(TInterfacedObject, IDLReplyFlag)
    strict private
      FCancelled: Boolean;
      FDone     : Boolean;
    public
      function GetCancelled: Boolean;
      procedure SetCancelled(AValue: Boolean);
      function GetDone: Boolean;
      procedure SetDone(AValue: Boolean);
  end;

  { Holder object so the dictionaries can carry an interface + closure. }
  TDLAsyncEntry = class
    public
      Callback: TLspReplyProc;
      Deadline: UInt64       ;
      Late    : Boolean      ;
      Flag    : IDLReplyFlag ;
  end;

  TDLFlagHolder = class
    public
      Flag: IDLReplyFlag;
  end;

function TDLReplyFlag.GetCancelled: Boolean;
begin
  Result:= FCancelled;
end;

procedure TDLReplyFlag.SetCancelled(AValue: Boolean);
begin
  FCancelled:= AValue;
end;

function TDLReplyFlag.GetDone: Boolean;
begin
  Result:= FDone;
end;

procedure TDLReplyFlag.SetDone(AValue: Boolean);
begin
  FDone:= AValue;
end;

{ Hands one answer to the main thread. The closure captures only the callback,
  the flag and the message -- never the client -- so it is safe to run after the
  client has been freed. The message is freed here whether or not it ran. }
procedure DeliverReply(const ACallback: TLspReplyProc; const AFlag: IDLReplyFlag;
  AId: Integer; AStatus: TDLLspReplyStatus; AMsg: TJSONValue; AFinal: Boolean = True);
begin
  ForceQueueOwned(
    procedure
    begin
      try
        if (not AFlag.Cancelled) and Assigned(ACallback) then
        try
          ACallback(AId, AStatus, AMsg);
        except
          on E: Exception do DebugLog(Format('LSP reply callback for id %d raised %s: %s', [AId, E.ClassName, E.Message]));
        end;
      finally
        { a late notice is not the end: the flag must stay cancellable }
        if AFinal then AFlag.Done:= True;
        AMsg.Free; // dl:ok free-of-parameter@66b8 -- ownership of AMsg is handed to this routine by contract (see its header)
      end;
    end);
end;

{ TDragLintLspRequests }

constructor TDragLintLspRequests.Create;
begin
  inherited Create;
  FPendingRequests:= TDictionary<Integer, TEvent    >.Create;
  FResponses      := TDictionary<Integer, TJSONValue>.Create;
  FAsync          := TObjectDictionary<Integer, TObject>.Create([doOwnsValues]);
  FFlags          := TObjectDictionary<Integer, TObject>.Create([doOwnsValues]);
  FOutstanding    := TDictionary<Integer, TDLOutstanding>.Create;
  FNextId       := 1;
  FBusyAfterMs := DEFAULT_BUSY_MS ;
  FStuckAfterMs:= DEFAULT_STUCK_MS;
end;

destructor TDragLintLspRequests.Destroy;
begin
  Stop;
  FPendingRequests.Free;
  FResponses.Free;
  FAsync.Free;
  FFlags.Free;
  FOutstanding.Free;
  inherited Destroy;
end;

{ Called by the ticker thread. An async request past its budget gets ONE
  lrsTimeout notice and STAYS in FAsync and FOutstanding (owner ruling
  2026-11-01, fix/late-results): the engine is still working on it, its answer
  is delivered when it arrives, and the engine is not told to stop. A hung
  engine is the watchdog's business (IsStuck), not a per-request clock. }
procedure TDragLintLspRequests.ExpireTimedOut;
var
  Now64  : UInt64              ;
  Expired: TList<Integer>      ;
  Id     : Integer             ;
  Entry  : TDLAsyncEntry       ;
  Pair   : TPair<Integer, TObject>;
begin
  Now64:= GetTickCount64;
  SampleEngineBeat(Now64);
  Expired:= TList<Integer>.Create;
  try
    FLock.Enter;
    try
      SampleEngineCpu(Now64);
      for Pair in FAsync do
        if (not TDLAsyncEntry(Pair.Value).Late) and (TDLAsyncEntry(Pair.Value).Deadline <= Now64) then Expired.Add(Pair.Key);
      for Id in Expired do
      begin
        Entry:= TDLAsyncEntry(FAsync[Id]);
        Entry.Late:= True;
        DeliverReply(Entry.Callback, Entry.Flag, Id, lrsTimeout, nil, False);
      end;
    finally
      FLock.Leave;
    end;
    for Id in Expired do DebugLog(Format('LSP request id %d past its budget -- late, still waiting for the answer', [Id]));
  finally
    Expired.Free;
  end;
end;

{ After Stop NO callback runs -- not for requests still waiting, and not for
  answers already queued to the main thread (their flags are still in FFlags,
  which is pruned only once a delivery has run). A callback may capture the
  client or state the caller is about to free with it, so "told lrsFailed
  later" would be a use-after-free; callers watching for an answer notice the
  client was replaced instead. }
procedure TDragLintLspRequests.CancelAllAsync;
var
  Holder: TObject;
begin
  FLock.Enter;
  try
    for Holder in FFlags.Values do TDLFlagHolder(Holder).Flag.Cancelled:= True;
    FAsync.Clear;
    FFlags.Clear;
  finally
    FLock.Leave;
  end;
end;

procedure TDragLintLspRequests.DropAllRequests;
begin
  CancelAllAsync;
  FLock.Enter;
  try
    FOutstanding.Clear;
  finally
    FLock.Leave;
  end;
end;

{ True for a request the IDE sends in the BACKGROUND (draglint/callerCounts,
  textDocument/codeLens). It still counts for OutstandingCount and IsStuck; only
  IsBusy -- the "do not ask a hover now" signal -- ignores it, so a slow
  caller-count pass never starves the hover the engine yields to. }
function DLIsBackgroundLspMethod(const AMethod: string): Boolean;
begin
  Result:= (AMethod = 'draglint/callerCounts') or (AMethod = 'textDocument/codeLens');
end;

function OutstandingNow(const AMethod: string): TDLOutstanding;
begin
  Result.Sent      := GetTickCount64;
  Result.Background:= DLIsBackgroundLspMethod(AMethod);
end;

function TDragLintLspRequests.SendRequestFrame(AId: Integer; const AMethod: string; AParams: TJSONValue): Boolean;
var
  Msg: TJSONObject;
begin
  Msg:= TJSONObject.Create;
  try
    Msg.AddPair('jsonrpc', '2.0');
    Msg.AddPair('id', TJSONNumber.Create(AId));
    Msg.AddPair('method', AMethod);
    if AParams <> nil then Msg.AddPair('params', AParams.Clone as TJSONValue)
    else Msg.AddPair('params', TJSONObject.Create);
    var Body: TBytes:= TEncoding.UTF8.GetBytes(Msg.ToString);
    Result:= (FWriter <> nil) and FWriter.Enqueue(TEncoding.UTF8.GetBytes(Format('Content-Length: %d'#13#10#13#10, [Length(Body)])) + Body);
    DebugLog(Format('Tx id=%d %s queued=%s', [AId, AMethod, BoolToStr(Result, True)]));
  finally
    Msg.Free;
  end;
end;

function TDragLintLspRequests.Request(const AMethod: string; AParams: TJSONValue; ATimeoutMs: Integer): TJSONValue;
var
  Id : Integer;
  Evt: TEvent ;
begin
  Result:= nil;
  Id    := 0;
  Evt:= TEvent.Create(nil, True, False, '');
  try
    FLock.Enter;
    try
      Id:= FNextId;
      Inc(FNextId);
      FPendingRequests.Add(Id, Evt);
      FOutstanding.AddOrSetValue(Id, OutstandingNow(AMethod));
    finally
      FLock.Leave;
    end;

    if not SendRequestFrame(Id, AMethod, AParams) then
    begin
      { Never sent: nothing for the engine to owe. Left in FOutstanding, it
        latched IsBusy / IsStuck and the watchdog restarted a healthy engine. }
      FLock.Enter;
      try
        FOutstanding.Remove(Id);
      finally
        FLock.Leave;
      end;
    end
    else if Evt.WaitFor(ATimeoutMs) = wrSignaled then
    begin
      FLock.Enter;
      try
        if FResponses.TryGetValue(Id, Result) then FResponses.Remove(Id);
      finally
        FLock.Leave;
      end;
    end;
  finally
    FLock.Enter;
    try
      FPendingRequests.Remove(Id);
      { A response that raced the timeout must not leak. }
      var Late: TJSONValue;
      if (Result = nil) and FResponses.TryGetValue(Id, Late) then
      begin
        FResponses.Remove(Id);
        Late.Free;
      end;
    finally
      FLock.Leave;
    end;
    Evt.Free;
  end;
end; // function

function TDragLintLspRequests.RequestAsync(const AMethod: string; AParams: TJSONValue; ATimeoutMs: Integer; const AOnReply: TLspReplyProc): Integer;
var
  Id    : Integer      ;
  Entry : TDLAsyncEntry;
  Holder: TDLFlagHolder;
begin
  Result:= 0;
  if FWriter = nil then Exit;
  Entry:= TDLAsyncEntry.Create;
  Entry.Callback:= AOnReply;
  Entry.Deadline:= GetTickCount64 + UInt64(if ATimeoutMs > 0 then ATimeoutMs else 0);
  Entry.Flag    := TDLReplyFlag.Create;
  Holder:= TDLFlagHolder.Create;
  Holder.Flag:= Entry.Flag;
  FLock.Enter;
  try
    Id:= FNextId;
    Inc(FNextId);
    { Prune flags whose delivery already ran -- they can no longer be cancelled. }
    var Gone: TList<Integer>:= TList<Integer>.Create;
    try
      for var Pair in FFlags do
        if TDLFlagHolder(Pair.Value).Flag.Done then Gone.Add(Pair.Key);
      for var G in Gone do FFlags.Remove(G);
    finally
      Gone.Free;
    end;
    FAsync.Add(Id, Entry);
    FFlags.Add(Id, Holder);
    FOutstanding.AddOrSetValue(Id, OutstandingNow(AMethod));
  finally
    FLock.Leave;
  end;

  if not SendRequestFrame(Id, AMethod, AParams) then
  begin
    FLock.Enter;
    try
      FAsync.Remove(Id);
      FFlags.Remove(Id);
      FOutstanding.Remove(Id);
    finally
      FLock.Leave;
    end;
    Exit;
  end;
  Result:= Id;
end;

procedure TDragLintLspRequests.CancelRequest(AId: Integer);
var
  Holder: TObject;
  WasLive: Boolean;
begin
  if AId <= 0 then Exit;
  FLock.Enter;
  try
    if FFlags.TryGetValue(AId, Holder) then TDLFlagHolder(Holder).Flag.Cancelled:= True;
    WasLive:= FAsync.ContainsKey(AId);
    FAsync.Remove(AId);
    FFlags.Remove(AId);
  finally
    FLock.Leave;
  end;
  if not WasLive then Exit;
  var P: TJSONObject:= TJSONObject.Create;
  try
    P.AddPair('id', TJSONNumber.Create(AId));
    Notify('$/cancelRequest', P);
  finally
    P.Free;
  end;
end;

procedure TDragLintLspRequests.Notify(const AMethod: string; AParams: TJSONValue; const ACoalesceKey: string);
var
  Msg: TJSONObject;
begin
  Msg:= TJSONObject.Create;
  try
    Msg.AddPair('jsonrpc', '2.0'  );
    Msg.AddPair('method' , AMethod);
    if AParams <> nil then Msg.AddPair('params', AParams.Clone as TJSONValue)
    else Msg.AddPair('params', TJSONObject.Create);
    WriteFramedMessage(Msg.ToString, ACoalesceKey);
  finally
    Msg.Free;
  end;
end;

function TDragLintLspRequests.IsBusy: Boolean;
var
  Now64 : UInt64;
  Oldest: UInt64;
  Sent  : TDLOutstanding;
begin
  Now64:= GetTickCount64;
  Oldest:= Now64;
  FLock.Enter;
  try
    { A BACKGROUND request (caller counts, code lens) never makes the client
      busy: the engine yields to a hover, so refusing one would starve it. }
    for Sent in FOutstanding.Values do
      if (not Sent.Background) and (Sent.Sent < Oldest) then Oldest:= Sent.Sent;
  finally
    FLock.Leave;
  end;
  Result:= (Now64 - Oldest > FBusyAfterMs) or
           ((FWriter <> nil) and (FWriter.WriteStalledMs > FBusyAfterMs));
end;

function TDragLintLspRequests.IsStuck: Boolean;
var
  Oldest: UInt64;
  Since : UInt64;
  Sent  : TDLOutstanding;
  Silent: UInt64;
begin
  { Silence is measured from the LATER of "last thing the engine said" and
    "oldest request still unanswered": an engine idle for ten minutes and then
    asked something is not stuck the moment it is asked. }
  Silent:= 0;
  FLock.Enter;
  try
    if FOutstanding.Count > 0 then
    begin
      Oldest:= High(UInt64);
      for Sent in FOutstanding.Values do
        if Sent.Sent < Oldest then Oldest:= Sent.Sent;
      Since:= if FLastRxTick > Oldest then FLastRxTick else Oldest;
      { 1.40: with a heartbeat the status change is the progress mark and CPU is ignored. }
      if FBeatSeen then
      begin
        if FLastBeatTick > Since then Since:= FLastBeatTick;
      end
      else if FLastCpuTick > Since then Since:= FLastCpuTick;
      Silent:= GetTickCount64 - Since;
    end;
  finally
    FLock.Leave;
  end;
  { An engine that stopped READING stdin is stuck whether or not anything was
    a request. }
  if (Silent <= FStuckAfterMs) and (FWriter <> nil) then Silent:= FWriter.WriteStalledMs;
  { MSG312: an engine that wants the processor and does not get it works again as soon as other programs leave it some; a restart would
    lose its answers and start from nothing on the same busy machine. }
  Result:= (Silent > FStuckAfterMs) and not HeldUpByOthers(Silent);
end;

function TDragLintLspRequests.OutstandingCount: Integer;
begin
  FLock.Enter;
  try
    Result:= FOutstanding.Count;
  finally
    FLock.Leave;
  end;
end;

procedure TDragLintLspRequests.DispatchMessage(AMsg: TJSONValue);
var
  IdVal    : TJSONValue;
  Id       : Integer   ;
  Evt      : TEvent    ;
  MethodVal: TJSONValue;
  ParamsVal: TJSONValue;
  MethodStr: string    ;
  Entry    : TObject   ;
  Status   : TDLLspReplyStatus;
begin
  FLock.Enter;
  try
    FLastRxTick:= GetTickCount64;
    MarkSignOfLife;
  finally
    FLock.Leave;
  end;

  IdVal:= (AMsg as TJSONObject).GetValue('id');
  if IdVal <> nil then
  begin
    { It's a response if it has 'result' or 'error' }
    if ((AMsg as TJSONObject).GetValue('result') <> nil) or ((AMsg as TJSONObject).GetValue('error') <> nil) then
    begin
      Id:= (IdVal as TJSONNumber).AsInt;
      Status:= if (AMsg as TJSONObject).GetValue('error') <> nil then lrsError else lrsResult;
      FLock.Enter;
      try
        FOutstanding.Remove(Id);
        if FPendingRequests.TryGetValue(Id, Evt) then
        begin
          FResponses.AddOrSetValue(Id, AMsg);
          Evt.SetEvent;
        end
        else if FAsync.TryGetValue(Id, Entry) then
        begin
          { Ownership of AMsg passes to the delivery closure. }
          DeliverReply(TDLAsyncEntry(Entry).Callback, TDLAsyncEntry(Entry).Flag, Id, Status, AMsg);
          FAsync.Remove(Id);
        end
        else AMsg.Free; // dl:ok free-of-parameter@2db8 -- the reader thread hands ownership of every parsed message to this routine
      finally
        FLock.Leave;
      end;
      Exit;
    end; // if
  end; // if

  { Notification or server-to-client request }
  MethodVal:= (AMsg as TJSONObject).GetValue('method');
  if (MethodVal <> nil) and Assigned(FOnNotification) then
  begin
    MethodStr:= MethodVal.Value;
    ParamsVal:= (AMsg as TJSONObject).GetValue('params');
    FOnNotification(MethodStr, ParamsVal);
  end;
  { We do NOT free AMsg here when it's a notification and we called the handler,
    because the caller may hold references. For safety, free it now since the
    handler is synchronous and done by the time we return. }
  AMsg.Free; // dl:ok free-of-parameter@66b8 -- the reader thread hands ownership of every parsed message to this routine
end; // procedure

end.
