unit DragLint.Plugin.LspClient;

/// <summary>The plugin's language server client: one engine process that answers requests.</summary>
/// <remarks>The parts are in LspClient.Transport (process, pipes, threads, debug log) and LspClient.Requests (requests and
/// answers). This unit adds the handshake and names their types again, so that a unit of the plugin uses only this one.</remarks>

interface

uses
  System.SysUtils
  , DragLint.Plugin.LspClient.Transport
  , DragLint.Plugin.LspClient.Requests
  ;

/// <summary>Appends a line to the plugin log (GetPluginLogPath).</summary>
/// <param name="AMsg">The line without a time stamp.</param>
/// <remarks>
/// The routine of LspClient.Transport. Thread-safe; never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.ChartFrame.ShowChartBundle (DragLint.Plugin.ChartFrame.pas), DragLint.Plugin.ChartFrame.TDragLintChartFrame.Create (DragLint.Plugin.ChartFrame.pas), DragLint.Plugin.ChartFrame.TDragLintChartFrame.OpenSource (DragLint.Plugin.ChartFrame.pas), DragLint.Plugin.Diagnose.DiagConnections (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.Diagnose.DiagIndexes (DragLint.Plugin.Diagnose.pas) (+30 more)</para>
/// <para>Calls: DragLint.Plugin.LspClient.Transport.DebugLog</para>
/// <seealso cref="DragLint.Plugin.LspClient.Transport.DebugLog"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure DebugLog(const AMsg: string);
/// <summary>The file DebugLog writes to.</summary>
/// <returns>The full path, or '' without a local application data folder.</returns>
/// <remarks>
/// The routine of LspClient.Transport.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.About.FormatErrorBlock (DragLint.Plugin.About.pas), DragLint.Plugin.About.FormatLiveBlock (DragLint.Plugin.About.pas), DragLint.Plugin.Diagnose.BuildDiagnoseReport (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.Diagnose.TailOfPluginLog (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.Editor.EnsureLspClient (DragLint.Plugin.Editor.pas) (+1 more)</para>
/// <para>Calls: DragLint.Plugin.LspClient.Transport.GetPluginLogPath</para>
/// <para>Returns: DragLint.Plugin.LspClient.Transport.GetPluginLogPath</para>
/// <seealso cref="DragLint.Plugin.LspClient.Transport.GetPluginLogPath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GetPluginLogPath: string;

type
  /// <summary>See LspClient.Requests.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.LspClient.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLspNotificationHandler = DragLint.Plugin.LspClient.Requests.TLspNotificationHandler;
  /// <summary>See LspClient.Requests.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.LspClient.pas), DragLint.Plugin.CallViewLsp.TCallViewLspEngine.Send (DragLint.Plugin.CallViewLsp.pas) ?, DragLint.Plugin.Editor.DoCompletion (DragLint.Plugin.Editor.pas) ?, DragLint.Plugin.Editor.RequestHoverBundleAsync (DragLint.Plugin.Editor.pas) ?, DragLint.Plugin.Editor.RequestHoverTextAsync (DragLint.Plugin.Editor.pas) ? (+6 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDLLspReplyStatus = DragLint.Plugin.LspClient.Requests.TDLLspReplyStatus;
  /// <summary>See LspClient.Requests.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.LspClient.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLspReplyProc = DragLint.Plugin.LspClient.Requests.TLspReplyProc;
  /// <summary>See LspClient.Transport.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.LspClient.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDragLintLspState = DragLint.Plugin.LspClient.Transport.TDragLintLspState;

const
  { An alias of an enumeration does not bring its values along. }
  lrsResult    = TDLLspReplyStatus.lrsResult;
  lrsError     = TDLLspReplyStatus.lrsError;
  lrsTimeout   = TDLLspReplyStatus.lrsTimeout;
  dlsDown      = TDragLintLspState.dlsDown;
  dlsStarting  = TDragLintLspState.dlsStarting;
  dlsConnected = TDragLintLspState.dlsConnected;
  dlsFailed    = TDragLintLspState.dlsFailed;

type
  /// <summary>The client the plugin and DL Console hold.</summary>
  /// <remarks>
  /// Create, set OnNotification and ProjectFile, Start, InitializeAsync; Stop or Free ends the engine.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.CallViewLsp.pas) ?, DragLint.Plugin.CallViewLsp.TCallViewLspEngine.Current (DragLint.Plugin.CallViewLsp.pas) ?, DragLint.Plugin.CallViewWindow.TDragLintCallViewFrame.Create (DragLint.Plugin.CallViewWindow.pas) ?, DragLint.Plugin.Diagnose.DiagConnections (DragLint.Plugin.Diagnose.pas) ?, DragLint.Plugin.Editor.EnsureLspClient (DragLint.Plugin.Editor.pas) (+20 more)</para>
  /// <para>Used in units: DragLint.Plugin.CallViewLsp, DragLint.Plugin.CallViewWindow, DragLint.Plugin.Diagnose, DragLint.Plugin.Editor, DragLint.Plugin.HoverTracker, DragLint.Plugin.UsagesForm, DragLint.Plugin.Wizard</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDragLintLspClient = class(TDragLintLspRequests)
    strict private
      FProjectFile    : string                          ;
    public
      /// <summary>Synchronous initialize handshake (45 s budget).</summary>
      /// <returns>True when the engine answered; State is then dlsConnected.</returns>
      /// <remarks>
      /// BLOCKS the calling thread. Kept for console tests; the IDE uses
      /// InitializeAsync.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DragLint.Plugin.LspClient.DebugLog, DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Request</para>
      /// <para>Returns: Resp &lt;&gt; nil</para>
      /// <para>Writes: FState, FLastError</para>
      /// <seealso cref="DragLint.Plugin.LspClient.DebugLog"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Request"/>
      /// <seealso cref="DragLint.Plugin.LspClient.TDragLintLspClient.InitializeAsync"/>
      /// <seealso cref="DragLint.Plugin.LspClient.TDragLintLspClient.ServesProject"/>
      /// <seealso cref="DragLint.Plugin.LspClient.TDragLintLspClient.StateText"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Initialize: Boolean                                                                        ;

      /// <summary>Sends initialize without waiting; ADone(True) on the main
      /// thread once the engine answers, ADone(False) on timeout / failure.</summary>
      /// <param name="ADone">Completion callback; may be nil.</param>
      /// <remarks>
      /// State is dlsStarting until the answer, then dlsConnected or
      /// dlsFailed.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.Editor.EnsureLspClient (DragLint.Plugin.Editor.pas)</para>
      /// <para>Calls: ADone, DRagLint.Core.ThreadJoin.ForceQueueOwned, DragLint.Plugin.LspClient.DebugLog, DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.RequestAsync, Format</para>
      /// <para>Writes: FState, FLastError</para>
      /// <seealso cref="DRagLint.Core.ThreadJoin.ForceQueueOwned"/>
      /// <seealso cref="DragLint.Plugin.LspClient.DebugLog"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.RequestAsync"/>
      /// <seealso cref="DragLint.Plugin.LspClient.TDragLintLspClient.Initialize"/>
      /// <seealso cref="DragLint.Plugin.LspClient.TDragLintLspClient.ServesProject"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure InitializeAsync(const ADone: TProc<Boolean>);

      /// <summary>Human-readable one-word status for the About / status UI.</summary>
      /// <returns><!-- drag-lint:auto -->string -- Observed: 'starting'; 'connected';
      /// 'DIED (process exited after a successful handshake)'; 'DOWN'; 'not started'.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.IsAlive</para>
      /// <para>Reads: FState</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.IsAlive"/>
      /// <seealso cref="DragLint.Plugin.LspClient.TDragLintLspClient.Initialize"/>
      /// <seealso cref="DragLint.Plugin.LspClient.TDragLintLspClient.InitializeAsync"/>
      /// <seealso cref="DragLint.Plugin.LspClient.TDragLintLspClient.ServesProject"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function StateText: string;

      /// <summary>Does this server answer for a project?</summary>
      /// <param name="AActiveProject">The IDE's active project file; '' = none.</param>
      /// <returns>True when it is ProjectFile (any case); False for any other project.</returns>
      /// <remarks>
      /// Pure. 1.70 row (d): the --db list is fixed at Start, so a server started for one project kept
      /// answering from that project's index after another became active; EnsureLspClient restarts it on False.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.Editor.EnsureLspClient (DragLint.Plugin.Editor.pas)</para>
      /// <para>Calls: SameText</para>
      /// <para>Returns: SameText(FProjectFile, AActiveProject)</para>
      /// <para>Reads: FProjectFile</para>
      /// <seealso cref="DragLint.Plugin.LspClient.TDragLintLspClient.Initialize"/>
      /// <seealso cref="DragLint.Plugin.LspClient.TDragLintLspClient.InitializeAsync"/>
      /// <seealso cref="DragLint.Plugin.LspClient.TDragLintLspClient.StateText"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ServesProject(const AActiveProject: string): Boolean;

      /// <summary>The active project the --db list was resolved for ('' = none); set by the caller before Start.</summary>
      property ProjectFile: string          read FProjectFile write FProjectFile;
  end;

implementation

uses
  System.JSON
  , Winapi.Windows
  , DRagLint.Core.ThreadJoin
  ;

const
  INITIALIZE_TIMEOUT_MS = 45000;

procedure DebugLog(const AMsg: string);
begin
  DragLint.Plugin.LspClient.Transport.DebugLog(AMsg);
end;

function GetPluginLogPath: string;
begin
  Result:= DragLint.Plugin.LspClient.Transport.GetPluginLogPath;
end;

{ TDragLintLspClient }

function TDragLintLspClient.StateText: string;
begin
  case FState of
    dlsStarting : Result:= 'starting';
    dlsConnected: if IsAlive then Result:= 'connected'
                  else Result:= 'DIED (process exited after a successful handshake)';
    dlsFailed   : Result:= 'DOWN';
  else
    Result:= 'not started';
  end;
end;

function TDragLintLspClient.ServesProject(const AActiveProject: string): Boolean;
begin
  Result:= SameText(FProjectFile, AActiveProject);
end;

function TDragLintLspClient.Initialize: Boolean;
var
  Params: TJSONObject;
  Resp  : TJSONValue ;
begin
  DebugLog('Initialize: sending initialize request');
  Params:= TJSONObject.Create;
  Params.AddPair('processId', TJSONNumber.Create(GetCurrentProcessId));
  Params.AddPair('capabilities', TJSONObject.Create);
  try
    { v0.42: bumped 10s -> 45s. The server opens + migrates every resolved DB
      during initialize; a large DB (1.3 GB library) that predates the v0.42
      index additions builds them on first open. That one-time cost (plus
      several project DBs) can exceed 10s and fail the handshake. 45s covers it;
      subsequent opens are instant (CREATE INDEX IF NOT EXISTS no-ops). }
    Resp:= Request('initialize', Params, 45000);
    Result:= Resp <> nil;
    if Result then
    begin
      DebugLog('Initialize: response received OK');
      Resp.Free;
      FState    := dlsConnected;
      FLastError:= '';
    end
    else
    begin
      DebugLog('Initialize: TIMEOUT or no response within 45s');
      FState    := dlsFailed;
      { Deliberately NOT phrased as "handshake failed". On 2026-08-17 the server
        answered this exact request correctly at 101 s -- the client had simply
        stopped waiting at 45 s, and the dialog that said "failed" sent a day of
        debugging at the server. State the fact we actually have. }
      FLastError:= 'no initialize response within 45s (the server may still be starting -- check CPU load)';
    end;
  finally
    Params.Free;
  end;
end; // function

procedure TDragLintLspClient.InitializeAsync(const ADone: TProc<Boolean>);
var
  Params: TJSONObject;
  Id    : Integer    ;
begin
  DebugLog('InitializeAsync: sending initialize request');
  FState:= dlsStarting;
  Params:= TJSONObject.Create;
  try
    Params.AddPair('processId', TJSONNumber.Create(GetCurrentProcessId));
    Params.AddPair('capabilities', TJSONObject.Create);
    { Same 45 s budget as the blocking Initialize (see its v0.42 note), but the
      IDE no longer waits through it: the answer arrives on the main thread. }
    Id:= RequestAsync('initialize', Params, INITIALIZE_TIMEOUT_MS,
      procedure(AId: Integer; AStatus: TDLLspReplyStatus; AReply: TJSONValue)
      begin
        { LATE, not failed (fix/late-results): on 2026-08-17 the engine answered
          at 101 s. The handshake keeps waiting; ADone runs on the answer. A
          hung engine is the watchdog's (IsStuck covers dlsStarting). }
        if AStatus = lrsTimeout then
        begin
          DebugLog('InitializeAsync: no answer within 45 s -- late, still waiting');
          FLastError:= 'initialize is late (the server is still starting -- check CPU load); still waiting';
          Exit;
        end;
        if AStatus = lrsResult then
        begin
          DebugLog('InitializeAsync: response received OK');
          FState    := dlsConnected;
          FLastError:= '';
        end
        else
        begin
          DebugLog(Format('InitializeAsync: no usable answer (status %d)', [Ord(AStatus)]));
          FState    := dlsFailed;
          FLastError:= 'initialize answered with an error';
        end;
        if Assigned(ADone) then ADone(AStatus = lrsResult);
      end);
  finally
    Params.Free;
  end;
  if Id = 0 then
  begin
    FState    := dlsFailed;
    FLastError:= 'initialize could not be sent (pipe not writable)';
    if Assigned(ADone) then ForceQueueOwned(procedure begin ADone(False); end);
  end;
end;

end.
