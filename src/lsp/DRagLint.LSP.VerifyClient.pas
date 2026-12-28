unit DRagLint.LSP.VerifyClient;

{ 1.53.0 LSP1-VERB: a minimal SYNCHRONOUS LSP client for batch verbs (verify-index).

  WHY NOT THE PROXY'S FRAMING. DRagLint.LSP.Proxy relays two live streams between an
  editor and DelphiLSP with pump threads; its framing helpers are implementation-only
  and shaped for that. A batch verb needs the opposite: send one request, wait for its
  response, answer whatever the server asks meanwhile, no threads. This unit knows
  nothing about the index. }

interface

uses
    System.SysUtils
  , System.JSON
  ;

type
  /// <summary>Raised when the child cannot be started.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.LSP.VerifyClient.TLspVerifyClient.ReplyToServer (DRagLint.LSP.VerifyClient.pas) ?, DRagLint.LSP.VerifyClient.TLspVerifyClient.Request (DRagLint.LSP.VerifyClient.pas) ?, DRagLint.LSP.VerifyClient.TLspVerifyClient.Send.WriteAll (DRagLint.LSP.VerifyClient.pas), DRagLint.LSP.VerifyClient.TLspVerifyClient.SendRequest (DRagLint.LSP.VerifyClient.pas) ?, DRagLint.LSP.VerifyClient.TLspVerifyClient.Start (DRagLint.LSP.VerifyClient.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.LSP.VerifyClient</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ELspClientError = class(Exception);

  /// <summary>Minimal synchronous LSP client over a child process's stdio, for batch verbs.
  /// Not thread-safe; one instance per run.</summary>
  /// <remarks>
  /// Requests are answered in order; while waiting for a response the client consumes
  /// notifications (dropped, traced) and answers server-to-client requests via OnServerRequest
  /// (default: result null). The child is assigned to the drag-lint job object, so it never
  /// outlives the verb.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.TypeFacts.pas) ?, DRagLint.CLI.TypeFacts.TTypeFactsRun.StartClient (DRagLint.CLI.TypeFacts.pas), DRagLint.CLI.VerifyIndex.AskDefinition (DRagLint.CLI.VerifyIndex.pas) ?, DRagLint.CLI.VerifyIndex.RunVerifyIndex (DRagLint.CLI.VerifyIndex.pas), DRagLint.LSP.EditCheck.TEditCheckSession.Create (DRagLint.LSP.EditCheck.pas) (+4 more)</para>
  /// <para>Used in units: DRagLint.CLI.TypeFacts, DRagLint.CLI.VerifyIndex, DRagLint.LSP.EditCheck</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLspVerifyClient = class
  strict private
    FExe     : string;
    FTrace   : string;
    FProc    : THandle;
    FIn      : THandle;
    FOut     : THandle;
    FNextId  : Integer;
    FAcc     : TBytes;
    FAccLen  : Integer;
    FLastError: string;
    FOnServerRequest: TFunc<string, TJSONValue, string>;
    FOnNotification: TProc<string, TJSONValue>;
    FLastResponseId: Integer;
    FExitCode: Cardinal;
    FCrashedAtShutdown: Boolean;
    FPipeLost: Boolean;   { a pipe of the server broke: it is gone, also while Windows still ends its process }
    /// <param name="pTag"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pBody"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.VerifyClient.TLspVerifyClient.ReadFrame (DRagLint.LSP.VerifyClient.pas), DRagLint.LSP.VerifyClient.TLspVerifyClient.Send (DRagLint.LSP.VerifyClient.pas)</para>
    /// <para>Calls: System.SysUtils.TEncoding.GetUTF8</para>
    /// <para>Reads: FTrace   Writes: FLastError</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Alive"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.AwaitAny"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.CloseHandles"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure TraceFrame(const pTag, pBody: string);
    /// <param name="pBody"><!-- drag-lint:auto type -->const string</param>
    /// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetBytes</exception>
    /// <exception cref="ELspClientError"><!-- drag-lint:auto exc -->write to server failed; via DRagLint.LSP.VerifyClient.TLspVerifyClient.Send.WriteAll: write to server failed</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.VerifyClient.TLspVerifyClient.Notify (DRagLint.LSP.VerifyClient.pas), DRagLint.LSP.VerifyClient.TLspVerifyClient.ReplyToServer (DRagLint.LSP.VerifyClient.pas), DRagLint.LSP.VerifyClient.TLspVerifyClient.Request (DRagLint.LSP.VerifyClient.pas), DRagLint.LSP.VerifyClient.TLspVerifyClient.SendRequest (DRagLint.LSP.VerifyClient.pas)</para>
    /// <para>Calls: DRagLint.LSP.VerifyClient.TLspVerifyClient.Send.WriteAll, DRagLint.LSP.VerifyClient.TLspVerifyClient.TraceFrame, DWORD, Integer, System.SysUtils.IntToStr/1, System.SysUtils.TEncoding.GetASCII, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TEncoding.GetUTF8, WriteFile</para>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Send.WriteAll"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.TraceFrame"/>
    /// <seealso cref="System.SysUtils.IntToStr"/>
    /// <seealso cref="System.SysUtils.TEncoding.GetASCII"/>
    /// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Send(const pBody: string);
    /// <param name="pBody"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.VerifyClient.TLspVerifyClient.ReadFrame (DRagLint.LSP.VerifyClient.pas)</para>
    /// <para>Calls: Copy, Move, System.SysUtils.StrToIntDef, System.SysUtils.TEncoding.GetASCII, System.SysUtils.TEncoding.GetString/3, System.SysUtils.TEncoding.GetUTF8, System.SysUtils.Trim, System.SysUtils.TStringHelper.Split/1, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.TStringHelper.ToLower/0</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 31 lines (full implementation)</para>
    /// <para>Reads: FAccLen, FAcc   Writes: FAccLen</para>
    /// <para>Mutates: pBody (out)</para>
    /// <seealso cref="System.SysUtils.StrToIntDef"/>
    /// <seealso cref="System.SysUtils.TEncoding.GetASCII"/>
    /// <seealso cref="System.SysUtils.TEncoding.GetString"/>
    /// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TakeFrame(out pBody: string): Boolean;
    /// <param name="pDeadline"><!-- drag-lint:auto type -->UInt64</param>
    /// <param name="pBody"><!-- drag-lint:auto type -->out string</param>
    /// <param name="pError"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.VerifyClient.TLspVerifyClient.AwaitAny (DRagLint.LSP.VerifyClient.pas), DRagLint.LSP.VerifyClient.TLspVerifyClient.Pump (DRagLint.LSP.VerifyClient.pas), DRagLint.LSP.VerifyClient.TLspVerifyClient.Request (DRagLint.LSP.VerifyClient.pas)</para>
    /// <para>Calls: DRagLint.LSP.VerifyClient.TLspVerifyClient.TakeFrame, DRagLint.LSP.VerifyClient.TLspVerifyClient.TraceFrame, GetTickCount64, Integer, PeekNamedPipe, ReadFile, Sleep</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 46 lines (full implementation)</para>
    /// <para>Reads: FOut, FAccLen, FAcc   Writes: FPipeLost, FAccLen</para>
    /// <para>Mutates: pError (out)</para>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.TakeFrame"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.TraceFrame"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Alive"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.AwaitAny"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.CloseHandles"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ReadFrame(pDeadline: UInt64; out pBody, pError: string): Boolean;
    /// <param name="pRequest"><!-- drag-lint:auto type -->TJSONObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.VerifyClient.TLspVerifyClient.ProcessFrame (DRagLint.LSP.VerifyClient.pas)</para>
    /// <para>Calls: DRagLint.LSP.VerifyClient.TLspVerifyClient.Send, FOnServerRequest, System.JSON.TJSONObject.GetValue, System.JSON.TJSONValue.TryGetValue/1</para>
    /// <para>Reads: FOnServerRequest   Writes: FLastError</para>
    /// <para>Catches: ELspClientError (swallowed)</para>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Send"/>
    /// <seealso cref="System.JSON.TJSONObject.GetValue"/>
    /// <seealso cref="System.JSON.TJSONValue.TryGetValue"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Alive"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.AwaitAny"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ReplyToServer(pRequest: TJSONObject);
    /// <summary><!-- drag-lint:auto sum -->KIND_RESPONSE: the awaited response (pResult
    /// set); KIND_FAILED: the awaited error response (pError set); KIND_OTHER: anything
    /// else, already handled.</summary>
    /// <param name="pBody"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pAwaitId"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pResult"><!-- drag-lint:auto type -->out TJSONValue</param>
    /// <param name="pError"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: KIND_OTHER; KIND_FAILED;
    /// KIND_RESPONSE.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.VerifyClient.TLspVerifyClient.AwaitAny (DRagLint.LSP.VerifyClient.pas), DRagLint.LSP.VerifyClient.TLspVerifyClient.Pump (DRagLint.LSP.VerifyClient.pas), DRagLint.LSP.VerifyClient.TLspVerifyClient.Request (DRagLint.LSP.VerifyClient.pas)</para>
    /// <para>Calls: DRagLint.LSP.VerifyClient.TLspVerifyClient.ReplyToServer, FOnNotification, System.JSON.TJSONAncestor.Clone, System.JSON.TJSONAncestor.Create, System.JSON.TJSONAncestor.ToJSON/0, System.JSON.TJSONNumber.GetAsInt, System.JSON.TJSONObject.GetValue, System.JSON.TJSONValue.GetValue/1, System.JSON.TJSONValue.ParseJSONValue/3, System.JSON.TJSONValue.TryGetValue/1, TJSONNumber, TJSONObject, TJSONValue</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 40 lines (full implementation)</para>
    /// <para>Reads: FOnNotification   Writes: FLastResponseId</para>
    /// <para>Mutates: pResult (out), pError (out)</para>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.ReplyToServer"/>
    /// <seealso cref="System.JSON.TJSONAncestor.Clone"/>
    /// <seealso cref="System.JSON.TJSONAncestor.Create"/>
    /// <seealso cref="System.JSON.TJSONAncestor.ToJSON"/>
    /// <seealso cref="System.JSON.TJSONNumber.GetAsInt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ProcessFrame(const pBody: string; pAwaitId: Integer; out pResult: TJSONValue;
      out pError: string): Integer;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.VerifyClient.TLspVerifyClient.Shutdown (DRagLint.LSP.VerifyClient.pas)</para>
    /// <para>Calls: CloseHandle</para>
    /// <para>Reads: FIn, FOut, FProc   Writes: FIn, FOut, FProc</para>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Alive"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.AwaitAny"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Create"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Destroy"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Handshake"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CloseHandles;
  public
    /// <summary>Creates an unstarted client.</summary>
    /// <param name="pExe">Full path of the server executable.</param>
    /// <param name="pTraceFile">'' = no trace; else every frame appended with C>S / S>C tags.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.TypeFacts.TTypeFactsRun.StartClient (DRagLint.CLI.TypeFacts.pas), DRagLint.CLI.VerifyIndex.RunVerifyIndex (DRagLint.CLI.VerifyIndex.pas), DRagLint.LSP.EditCheck.TEditCheckSession.Create (DRagLint.LSP.EditCheck.pas)</para>
    /// <para>constructor</para>
    /// <para>Writes: FExe, FTrace, FNextId, FExitCode</para>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Alive"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.AwaitAny"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.CloseHandles"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Destroy"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Handshake"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const pExe, pTraceFile: string);
    /// <summary>Runs Shutdown when the child still runs, then closes the handles.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.LSP.VerifyClient.TLspVerifyClient.Shutdown</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Shutdown"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Alive"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.AwaitAny"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.CloseHandles"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Spawns the child with redirected stdin/stdout; stderr is inherited. The child runs with error mode SEM_FAILCRITICALERRORS so a DelphiLSP crash shows no Windows crash dialog; this process's own mode is restored right after CreateProcess.</summary>
    /// <exception cref="ELspClientError">CreateProcess or CreatePipe failed.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?, DRagLint.LSP.VerifyClient.TLspVerifyClient.Handshake (DRagLint.LSP.VerifyClient.pas)</para>
    /// <para>Calls: CloseHandle, CreatePipe, DRagLint.Core.JobObject.AssignToDragLintJob, DRagLint.Core.JobObject.CreateProcessOwnHandles, GetLastError, GetStdHandle, PChar, SetErrorMode, SetHandleInformation, System.SysUtils.Exception.Create/1, System.SysUtils.Exception.CreateFmt, UniqueString, ZeroMemory</para>
    /// <para>Reads: FExe   Writes: FProc, FIn, FOut, FPipeLost</para>
    /// <seealso cref="DRagLint.Core.JobObject.AssignToDragLintJob"/>
    /// <seealso cref="DRagLint.Core.JobObject.CreateProcessOwnHandles"/>
    /// <seealso cref="System.SysUtils.Exception.Create"/>
    /// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Alive"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Start;
    /// <summary>Sends a request and waits for its response.</summary>
    /// <param name="pMethod">LSP method name.</param>
    /// <param name="pParams">Owned by the call (freed after sending); nil omits params.</param>
    /// <param name="pTimeoutMs">Wall-clock wait for the response.</param>
    /// <param name="pResult">On success the response's result (cloned; caller frees; may be TJSONNull); else nil.</param>
    /// <param name="pError">On failure: the error message, 'timeout' or 'server exited'.</param>
    /// <returns>True when a response with a result arrived in time.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.TypeFacts.TTypeFactsRun.AskFile (DRagLint.CLI.TypeFacts.pas), DRagLint.CLI.VerifyIndex.AskDefinition (DRagLint.CLI.VerifyIndex.pas), DRagLint.LSP.VerifyClient.TLspVerifyClient.Handshake (DRagLint.LSP.VerifyClient.pas), DRagLint.LSP.VerifyClient.TLspVerifyClient.Shutdown (DRagLint.LSP.VerifyClient.pas)</para>
    /// <para>Calls: DRagLint.LSP.VerifyClient.TLspVerifyClient.ProcessFrame, DRagLint.LSP.VerifyClient.TLspVerifyClient.ReadFrame, DRagLint.LSP.VerifyClient.TLspVerifyClient.Send, GetTickCount64, System.JSON.TJSONAncestor.ToJSON/0, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, UInt64</para>
    /// <para>Returns: False</para>
    /// <para>Reads: FNextId   Writes: FNextId</para>
    /// <para>Catches: ELspClientError (swallowed)</para>
    /// <para>Mutates: pResult (out), pError (out)</para>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.ProcessFrame"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.ReadFrame"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Send"/>
    /// <seealso cref="System.JSON.TJSONAncestor.ToJSON"/>
    /// <seealso cref="System.JSON.TJSONNumber.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Request(const pMethod: string; pParams: TJSONValue; pTimeoutMs: Integer;
      out pResult: TJSONValue; out pError: string): Boolean;
    /// <summary>2.2 LSPS01: sends a request without waiting, so several can be in flight (typefacts --in-flight).</summary>
    /// <param name="pMethod">LSP method name.</param>
    /// <param name="pParams">Owned by the call (freed after sending); nil omits params.</param>
    /// <param name="pId">The id the response will carry.</param>
    /// <param name="pError">On failure: why it could not be written.</param>
    /// <returns>True when the request was written.</returns>
    /// <remarks>Collect the answers with AwaitAny; Request must not be called while answers are outstanding (it drops
    /// responses with other ids).</remarks>
    function SendRequest(const pMethod: string; pParams: TJSONValue; out pId: Integer; out pError: string): Boolean;
    /// <summary>2.2 LSPS01: waits for the next response to ANY request sent with SendRequest.</summary>
    /// <param name="pTimeoutMs">Wall-clock wait.</param>
    /// <param name="pId">The id of the response that arrived; -1 when none.</param>
    /// <param name="pResult">Its result (cloned; caller frees; may be TJSONNull); nil for an error response.</param>
    /// <param name="pError">The error message of an error response, or 'timeout' / 'server exited'.</param>
    /// <returns>True when a response (result or error) arrived; pId names it.</returns>
    function AwaitAny(pTimeoutMs: Integer; out pId: Integer; out pResult: TJSONValue; out pError: string): Boolean;
    /// <summary>Sends a notification. pParams is owned by the call; nil omits params.</summary>
    /// <param name="pMethod">LSP method name.</param>
    /// <param name="pParams">Params object, owned by the call; nil omits params.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.TypeFacts.TTypeFactsRun.Closed (DRagLint.CLI.TypeFacts.pas), DRagLint.CLI.TypeFacts.TTypeFactsRun.Opened (DRagLint.CLI.TypeFacts.pas), DRagLint.CLI.VerifyIndex.OpenDocument (DRagLint.CLI.VerifyIndex.pas), DRagLint.LSP.EditCheck.TEditCheckSession.CloseAll (DRagLint.LSP.EditCheck.pas), DRagLint.LSP.EditCheck.TEditCheckSession.TellAgain (DRagLint.LSP.EditCheck.pas) (+3 more)</para>
    /// <para>Calls: DRagLint.LSP.VerifyClient.TLspVerifyClient.Send, System.JSON.TJSONAncestor.ToJSON/0, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
    /// <para>Writes: FLastError</para>
    /// <para>Catches: ELspClientError (swallowed)</para>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Send"/>
    /// <seealso cref="System.JSON.TJSONAncestor.ToJSON"/>
    /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
    /// <seealso cref="System.JSON.TJSONObject.Create"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Alive"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Notify(const pMethod: string; pParams: TJSONValue);
    /// <summary>Reads and handles incoming frames for pMs milliseconds (warm-up).</summary>
    /// <param name="pMs">Wall-clock milliseconds to keep reading.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.VerifyIndex.StartSession (DRagLint.CLI.VerifyIndex.pas), DRagLint.LSP.EditCheck.TEditCheckSession.Answers (DRagLint.LSP.EditCheck.pas)</para>
    /// <para>Calls: DRagLint.LSP.VerifyClient.TLspVerifyClient.ProcessFrame, DRagLint.LSP.VerifyClient.TLspVerifyClient.ReadFrame, GetTickCount64, System.SysUtils.FreeAndNil, UInt64</para>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.ProcessFrame"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.ReadFrame"/>
    /// <seealso cref="System.SysUtils.FreeAndNil"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Alive"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.AwaitAny"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Pump(pMs: Integer);
    /// <summary>Starts DelphiLSP and gives it a project: initialize, initialized, didChangeConfiguration.</summary>
    /// <param name="pSettings">The `settings` object of a .delphilsp.json as JSON text; it also answers every
    /// workspace/configuration request of the server.</param>
    /// <param name="pRoot">The workspace folder.</param>
    /// <param name="pTimeoutMs">Limit for the answer to initialize.</param>
    /// <returns>'' when the server is ready, else what went wrong.</returns>
    /// <remarks>
    /// Never raises. Replaces OnServerRequest.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.TypeFacts.TTypeFactsRun.StartClient (DRagLint.CLI.TypeFacts.pas), DRagLint.CLI.VerifyIndex.StartSession (DRagLint.CLI.VerifyIndex.pas), DRagLint.LSP.EditCheck.TEditCheckSession.Start (DRagLint.LSP.EditCheck.pas)</para>
    /// <para>Calls: DRagLint.LSP.VerifyClient.ConfigurationReply, DRagLint.LSP.VerifyClient.PathToUri, DRagLint.LSP.VerifyClient.TLspVerifyClient.Notify, DRagLint.LSP.VerifyClient.TLspVerifyClient.Request, DRagLint.LSP.VerifyClient.TLspVerifyClient.Start, GetCurrentProcessId, Integer, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.ExcludeTrailingPathDelimiter</para>
    /// <para>Returns: ''</para>
    /// <para>Writes: FOnServerRequest</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <seealso cref="DRagLint.LSP.VerifyClient.ConfigurationReply"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.PathToUri"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Notify"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Request"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Start"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Handshake(const pSettings, pRoot: string; pTimeoutMs: Integer): string;
    /// <summary>True while the child process runs and its pipes are whole.</summary>
    /// <returns>False before Start, after the child ended, and once a pipe to it broke (its process can outlive the pipes for a moment).</returns>
    function Alive: Boolean;
    /// <summary>shutdown (2 s) + exit, close stdin, wait 5 s, TerminateProcess when still alive.</summary>
    /// <remarks>
    /// Never raises; safe to call twice.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.TypeFacts.TTypeFactsRun.Destroy (DRagLint.CLI.TypeFacts.pas), DRagLint.CLI.TypeFacts.TTypeFactsRun.EndSession (DRagLint.CLI.TypeFacts.pas), DRagLint.CLI.TypeFacts.TTypeFactsRun.Recover (DRagLint.CLI.TypeFacts.pas), DRagLint.CLI.VerifyIndex.RunVerifyIndex (DRagLint.CLI.VerifyIndex.pas), DRagLint.LSP.VerifyClient.TLspVerifyClient.Destroy (DRagLint.LSP.VerifyClient.pas)</para>
    /// <para>Calls: CloseHandle, DRagLint.LSP.VerifyClient.TLspVerifyClient.CloseHandles, DRagLint.LSP.VerifyClient.TLspVerifyClient.Notify, DRagLint.LSP.VerifyClient.TLspVerifyClient.Request, GetExitCodeProcess, TerminateProcess, WaitForSingleObject</para>
    /// <para>Reads: FProc, FIn, FExitCode   Writes: FLastError, FIn, FExitCode, FCrashedAtShutdown</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.CloseHandles"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Notify"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Request"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.Alive"/>
    /// <seealso cref="DRagLint.LSP.VerifyClient.TLspVerifyClient.AwaitAny"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Shutdown;
    /// <summary>True when the server process ended on its own, with a non-zero exit code, during or before Shutdown.</summary>
    /// <remarks>Set by Shutdown (False before it). A process Shutdown had to TerminateProcess is not a crash. DelphiLSP 13.2
    /// access-violates (exit code and offset 1419C5) while shutting down; typefacts reads this to warn, not to fail.</remarks>
    property CrashedAtShutdown: Boolean read FCrashedAtShutdown;
    /// <summary>Exit code of the child captured by Shutdown (0 = clean, 0xC0000005 = DelphiLSP crashed, 1 = Shutdown had to
    /// terminate it); High(Cardinal) before any Shutdown. Read CrashedAtShutdown to tell a crash from a termination.</summary>
    property ExitCode: Cardinal read FExitCode;
    /// <summary>Process id of the running child.</summary>
    /// <returns>The id; 0 before Start and after Shutdown.</returns>
    function ProcessId: Cardinal;
    /// <summary>Message of the last write, trace or shutdown failure that was absorbed instead of raised; '' = none.</summary>
    property LastError: string read FLastError;
    /// <summary>Answer for a server-to-client request: (method, params) -> result JSON text.
    /// nil = reply null.</summary>
    property OnServerRequest: TFunc<string, TJSONValue, string> read FOnServerRequest write FOnServerRequest;
    /// <summary>1.69 LSPV-SPIKE: sees every server notification consumed while waiting (method, params) --
    /// textDocument/publishDiagnostics above all. nil = notifications are dropped, as before.</summary>
    /// <remarks>params is nil when the notification has none, and it is freed when the handler returns: copy
    /// (Clone) what must outlive the call.</remarks>
    property OnNotification: TProc<string, TJSONValue> read FOnNotification write FOnNotification;
  end;

/// <summary>The file URI of a local path, percent-encoded.</summary>
/// <param name="pPath">A full path, e.g. C:\a\b.pas.</param>
/// <returns>file:///... with forward slashes.</returns>
function PathToUri(const pPath: string): string;

/// <summary>The local path of a file URI: file:///c%3A/x/y.pas gives c:\x\y.pas.</summary>
/// <param name="pUri">The URI; text without the file scheme is only decoded.</param>
/// <returns>The path with backslashes.</returns>
function UriToPath(const pUri: string): string;

implementation

uses
    Winapi.Windows
  , System.Classes
  , System.IOUtils
  , System.NetEncoding
  , System.StrUtils
  , DRagLint.Core.JobObject
  ;

const
  CRLF2            = #13#10#13#10;
  POLL_SLEEP_MS    = 5;
  SHUTDOWN_REQ_MS  = 2000;
  SHUTDOWN_WAIT_MS = 5000;
  TERMINATED_EXIT_CODE = 1;  { the exit code of a child Shutdown had to terminate }
  { Error mode the child inherits: no Windows crash dialog (WerFault window) on the owner's screen when DelphiLSP.exe
    crashes; the Application-log event 1000 is still written. See docs\support\2026-12-23-delphilsp-dcc32370-av. }
  CHILD_ERROR_MODE = SEM_FAILCRITICALERRORS;
  READ_CHUNK       = 65536;
  CR               = 13;
  LF               = 10;
  KIND_OTHER       = 0;
  AWAIT_ANY        = -1;   { ProcessFrame: accept the response of any id (AwaitAny) }
  KIND_RESPONSE    = 1;
  KIND_FAILED      = 2;
  FILE_URI         = 'file:///';

function UriToPath(const pUri: string): string;
begin
  Result:= pUri;
  if Result.StartsWith(FILE_URI) then Result:= Copy(Result, Length(FILE_URI) + 1, MaxInt);
  { a '+' in a URI path is a plus; URL.Decode would make it a blank }
  Result:= TNetEncoding.URL.Decode(Result.Replace('+', '%2B')).Replace('/', '\');
end;

function PathToUri(const pPath: string): string;
var
  Encoded: string;
begin
  Encoded:= TNetEncoding.URL.EncodePath(StringReplace(pPath, '\', '/', [rfReplaceAll]));
  if Encoded.StartsWith('/') then Encoded:= Copy(Encoded, 2, MaxInt);
  Result:= FILE_URI + Encoded;
end;

{ TLspVerifyClient }

constructor TLspVerifyClient.Create(const pExe, pTraceFile: string);
begin
  inherited Create;
  FExe:= pExe;
  FTrace:= pTraceFile;
  FNextId:= 1;
  FExitCode:= High(Cardinal);
end;

destructor TLspVerifyClient.Destroy;
begin
  Shutdown;
  inherited;
end;

procedure TLspVerifyClient.CloseHandles;
begin
  if FIn <> 0 then CloseHandle(FIn);
  if FOut <> 0 then CloseHandle(FOut);
  if FProc <> 0 then CloseHandle(FProc);
  FIn:= 0;
  FOut:= 0;
  FProc:= 0;
end;

procedure TLspVerifyClient.TraceFrame(const pTag, pBody: string);
begin
  if FTrace = '' then Exit;
  try
    TFile.AppendAllText(FTrace, pTag + ' ' + pBody + #13#10, TEncoding.UTF8);
  except
    on E: Exception do FLastError:= E.Message;   { a trace that cannot be written never fails the run }
  end;
end;

procedure TLspVerifyClient.Start;
var
  Sa     : TSecurityAttributes;
  InRd   : THandle;
  InWr   : THandle;
  OutRd  : THandle;
  OutWr  : THandle;
  SI     : TStartupInfo;
  PI     : TProcessInformation;
  Cmd    : string;
  Created: Boolean;
begin
  Sa.nLength:= SizeOf(Sa);
  Sa.bInheritHandle:= True;
  Sa.lpSecurityDescriptor:= nil;
  if not CreatePipe(InRd, InWr, @Sa, 0) then raise ELspClientError.Create('CreatePipe failed (stdin)');
  if not CreatePipe(OutRd, OutWr, @Sa, 0) then
  begin
    CloseHandle(InRd);
    CloseHandle(InWr);
    raise ELspClientError.Create('CreatePipe failed (stdout)');
  end;
  SetHandleInformation(InWr, HANDLE_FLAG_INHERIT, 0);
  SetHandleInformation(OutRd, HANDLE_FLAG_INHERIT, 0);
  ZeroMemory(@SI, SizeOf(SI));
  SI.cb:= SizeOf(SI);
  SI.dwFlags:= STARTF_USESTDHANDLES;
  SI.hStdInput:= InRd;
  SI.hStdOutput:= OutWr;
  SI.hStdError:= GetStdHandle(STD_ERROR_HANDLE);
  Cmd:= '"' + FExe + '"';
  UniqueString(Cmd);
  var OldMode: UINT:= SetErrorMode(CHILD_ERROR_MODE); { the child inherits it; this process gets its own mode back right below }
  Created:= CreateProcessOwnHandles(PChar(FExe), PChar(Cmd), CREATE_NO_WINDOW, SI, PI);
  var LCode: Cardinal:= GetLastError; { before CloseHandle, which can replace it }
  SetErrorMode(OldMode);
  CloseHandle(InRd);
  CloseHandle(OutWr);
  if not Created then
  begin
    CloseHandle(InWr);
    CloseHandle(OutRd);
    raise ELspClientError.CreateFmt('cannot start %s (error %d)', [FExe, LCode]);
  end;
  AssignToDragLintJob(PI.hProcess);
  CloseHandle(PI.hThread);
  FProc:= PI.hProcess;
  FIn:= InWr;
  FOut:= OutRd;
  FPipeLost:= False;
end;

procedure TLspVerifyClient.Send(const pBody: string);
var
  Body  : TBytes;
  Head  : TBytes;
  Sent  : DWORD;

  procedure WriteAll(const pBytes: TBytes);
  var
    Offset: Integer;
  begin
    Offset:= 0;
    while Offset < Length(pBytes) do
    begin
      Sent:= 0;
      if (not WriteFile(FIn, pBytes[Offset], DWORD(Length(pBytes) - Offset), Sent, nil)) or (Sent = 0) then
      begin
        FPipeLost:= True;
        raise ELspClientError.Create('write to server failed');
      end;
      Inc(Offset, Integer(Sent));
    end;
  end;

begin
  Body:= TEncoding.UTF8.GetBytes(pBody);
  Head:= TEncoding.ASCII.GetBytes('Content-Length: ' + IntToStr(Length(Body)) + CRLF2);
  TraceFrame('C>S', pBody);
  WriteAll(Head);
  WriteAll(Body);
end;

function TLspVerifyClient.TakeFrame(out pBody: string): Boolean;
var
  i      : Integer;
  HdrEnd : Integer;
  BodyLen: Integer;
  Line   : string;
  Head   : string;
  Total  : Integer;
begin
  Result:= False;
  pBody:= '';
  HdrEnd:= -1;
  for i:= 0 to FAccLen - Length(CRLF2) do
    if (FAcc[i] = CR) and (FAcc[i + 1] = LF) and (FAcc[i + 2] = CR) and (FAcc[i + 3] = LF) then
    begin
      HdrEnd:= i;
      Break;
    end;
  if HdrEnd < 0 then Exit;
  Head:= TEncoding.ASCII.GetString(FAcc, 0, HdrEnd);
  BodyLen:= -1;
  for Line in Head.Split([#13#10]) do
    if Line.ToLower.StartsWith('content-length:') then
      BodyLen:= StrToIntDef(Trim(Copy(Line, Length('content-length:') + 1, MaxInt)), -1);
  if BodyLen < 0 then BodyLen:= 0;   { unreadable header: drop it, keep going }
  Total:= HdrEnd + Length(CRLF2) + BodyLen;
  if FAccLen < Total then Exit;
  pBody:= TEncoding.UTF8.GetString(FAcc, HdrEnd + Length(CRLF2), BodyLen);
  Dec(FAccLen, Total);
  if (FAccLen > 0) and (Total < Length(FAcc)) then Move(FAcc[Total], FAcc[0], FAccLen);
  Result:= True;
end;

function TLspVerifyClient.ReadFrame(pDeadline: UInt64; out pBody, pError: string): Boolean;
var
  Avail: DWORD;
  Got  : DWORD;
  Want : DWORD;
begin
  Result:= False;
  pError:= '';
  while True do
  begin
    if TakeFrame(pBody) then
    begin
      TraceFrame('S>C', pBody);
      Exit(True);
    end;
    Avail:= 0;
    if not PeekNamedPipe(FOut, nil, 0, nil, @Avail, nil) then
    begin
      pError:= 'server exited';
      FPipeLost:= True;
      Exit;
    end;
    if Avail > 0 then
    begin
      Want:= Avail;
      if Want > READ_CHUNK then Want:= READ_CHUNK;
      if FAccLen + Integer(Want) > Length(FAcc) then SetLength(FAcc, (FAccLen + Integer(Want)) * 2);
      Got:= 0;
      if (not ReadFile(FOut, FAcc[FAccLen], Want, Got, nil)) or (Got = 0) then
      begin
        pError:= 'server exited';
        FPipeLost:= True;
        Exit;
      end;
      Inc(FAccLen, Integer(Got));
    end
    else
    begin
      if GetTickCount64 >= pDeadline then
      begin
        pError:= 'timeout';
        Exit;
      end;
      Sleep(POLL_SLEEP_MS);
    end;
  end;
end;

procedure TLspVerifyClient.ReplyToServer(pRequest: TJSONObject);
var
  Method : string;
  Params : TJSONValue;
  ResText: string;
begin
  if not pRequest.TryGetValue<string>('method', Method) then Method:= '';
  Params:= pRequest.GetValue('params');
  ResText:= 'null';
  if Assigned(FOnServerRequest) then
  begin
    ResText:= FOnServerRequest(Method, Params);
    if ResText = '' then ResText:= 'null';
  end;
  try
    Send('{"jsonrpc":"2.0","id":' + pRequest.GetValue('id').ToJSON + ',"result":' + ResText + '}');
  except
    on E: ELspClientError do FLastError:= E.Message;   { a dead pipe surfaces as 'server exited' on the next read }
  end;
end;

{ KIND_RESPONSE: the awaited response (pResult set); KIND_FAILED: the awaited error response
  (pError set); KIND_OTHER: anything else, already handled. }
function TLspVerifyClient.ProcessFrame(const pBody: string; pAwaitId: Integer; out pResult: TJSONValue;
  out pError: string): Integer;
var
  Json  : TJSONValue;
  Obj   : TJSONObject;
  IdVal : TJSONValue;
  ErrVal: TJSONValue;
  ResVal: TJSONValue;
  Msg   : string;
begin
  Result:= KIND_OTHER;
  pResult:= nil;
  pError:= '';
  Json:= TJSONObject.ParseJSONValue(pBody);
  if Json = nil then Exit;
  try
    if Json is not TJSONObject then Exit;
    Obj:= TJSONObject(Json);
    IdVal:= Obj.GetValue('id');
    if Obj.GetValue('method') <> nil then
    begin
      if IdVal <> nil then ReplyToServer(Obj)   { a server request }
      else if Assigned(FOnNotification) then FOnNotification(Obj.GetValue<string>('method'), Obj.GetValue('params'));
      Exit;
    end;
    if (IdVal = nil) or (IdVal is not TJSONNumber) or ((pAwaitId <> AWAIT_ANY) and (TJSONNumber(IdVal).AsInt <> pAwaitId)) then Exit;
    FLastResponseId:= TJSONNumber(IdVal).AsInt;
    ErrVal:= Obj.GetValue('error');
    if ErrVal <> nil then
    begin
      if (ErrVal is not TJSONObject) or (not TJSONObject(ErrVal).TryGetValue<string>('message', Msg)) then Msg:= ErrVal.ToJSON;
      pError:= Msg;
      Exit(KIND_FAILED);
    end;
    ResVal:= Obj.GetValue('result');
    pResult:= if ResVal = nil then TJSONValue(TJSONNull.Create) else TJSONValue(ResVal.Clone);
    Result:= KIND_RESPONSE;
  finally
    Json.Free;
  end;
end;

function TLspVerifyClient.Request(const pMethod: string; pParams: TJSONValue; pTimeoutMs: Integer;
  out pResult: TJSONValue; out pError: string): Boolean;
var
  Msg     : TJSONObject;
  Id      : Integer;
  Deadline: UInt64;
  Body    : string;
  Kind    : Integer;
begin
  Result:= False;
  pResult:= nil;
  pError:= '';
  Id:= FNextId;
  Inc(FNextId);
  Msg:= TJSONObject.Create;
  try
    Msg.AddPair('jsonrpc', '2.0');
    Msg.AddPair('id', TJSONNumber.Create(Id));
    Msg.AddPair('method', pMethod);
    if pParams <> nil then Msg.AddPair('params', pParams);
    try
      Send(Msg.ToJSON);
    except
      on E: ELspClientError do
      begin
        pError:= E.Message;
        Exit;
      end;
    end;
  finally
    Msg.Free;
  end;
  Deadline:= GetTickCount64 + UInt64(pTimeoutMs);
  while True do
  begin
    if not ReadFrame(Deadline, Body, pError) then Exit;
    Kind:= ProcessFrame(Body, Id, pResult, pError);
    if Kind = KIND_RESPONSE then Exit(True);
    if Kind = KIND_FAILED then Exit;
  end;
end;

function TLspVerifyClient.SendRequest(const pMethod: string; pParams: TJSONValue; out pId: Integer;
  out pError: string): Boolean;
var
  Msg: TJSONObject;
begin
  Result:= False;
  pError:= '';
  pId:= FNextId;
  Inc(FNextId);
  Msg:= TJSONObject.Create;
  try
    Msg.AddPair('jsonrpc', '2.0');
    Msg.AddPair('id', TJSONNumber.Create(pId));
    Msg.AddPair('method', pMethod);
    if pParams <> nil then Msg.AddPair('params', pParams);
    try
      Send(Msg.ToJSON);
      Result:= True;
    except
      on E: ELspClientError do pError:= E.Message;
    end;
  finally
    Msg.Free;
  end;
end;

function TLspVerifyClient.AwaitAny(pTimeoutMs: Integer; out pId: Integer; out pResult: TJSONValue;
  out pError: string): Boolean;
var
  Deadline: UInt64;
  Body    : string;
  Kind    : Integer;
begin
  pId:= -1;
  pResult:= nil;
  Deadline:= GetTickCount64 + UInt64(pTimeoutMs);
  while True do
  begin
    if not ReadFrame(Deadline, Body, pError) then Exit(False);
    FLastResponseId:= -1;
    Kind:= ProcessFrame(Body, AWAIT_ANY, pResult, pError);
    if Kind in [KIND_RESPONSE, KIND_FAILED] then
    begin
      pId:= FLastResponseId;
      Exit(True);
    end;
  end;
end;

procedure TLspVerifyClient.Notify(const pMethod: string; pParams: TJSONValue);
var
  Msg: TJSONObject;
begin
  Msg:= TJSONObject.Create;
  try
    Msg.AddPair('jsonrpc', '2.0');
    Msg.AddPair('method', pMethod);
    if pParams <> nil then Msg.AddPair('params', pParams);
    try
      Send(Msg.ToJSON);
    except
      on E: ELspClientError do FLastError:= E.Message;   { a dead pipe is reported by the next Request as 'server exited' }
    end;
  finally
    Msg.Free;
  end;
end;

procedure TLspVerifyClient.Pump(pMs: Integer);
var
  Deadline: UInt64;
  Body    : string;
  Err     : string;
  Res     : TJSONValue;
begin
  Deadline:= GetTickCount64 + UInt64(pMs);
  while GetTickCount64 < Deadline do
  begin
    if ReadFrame(Deadline, Body, Err) then
    begin
      ProcessFrame(Body, 0, Res, Err);
      FreeAndNil(Res);
    end
    else
      Exit;   { timeout = warm-up over; 'server exited' ends it early }
  end;
end;

{ The reply to a workspace/configuration request: the settings once per requested item (AC18);
  null for any other server request. }
function ConfigurationReply(const pSett, pMethod: string; pParams: TJSONValue): string;
var
  Items: TJSONValue;
  n    : Integer;
  k    : Integer;
begin
  Result:= 'null';
  if pMethod <> 'workspace/configuration' then Exit;
  n:= 1;
  if pParams is TJSONObject then
  begin
    Items:= TJSONObject(pParams).GetValue('items');
    if Items is TJSONArray then n:= TJSONArray(Items).Count;
  end;
  Result:= '[';
  for k:= 1 to n do Result:= Result + IfThen(k > 1, ',', '') + pSett;
  Result:= Result + ']';
end;

function TLspVerifyClient.Handshake(const pSettings, pRoot: string; pTimeoutMs: Integer): string;
var
  Res   : TJSONValue;
  Err   : string;
  Params: TJSONObject;
begin
  Result:= '';
  FOnServerRequest:=
    function(pMethod: string; pParams: TJSONValue): string
    begin
      Result:= ConfigurationReply(pSettings, pMethod, pParams);
    end;
  try
    Start;
  except
    on E: Exception do Exit('cannot start DelphiLSP: ' + E.Message);
  end;
  Params:= TJSONObject.Create;
  Params.AddPair('processId', TJSONNumber.Create(Integer(GetCurrentProcessId)));
  Params.AddPair('rootUri', PathToUri(ExcludeTrailingPathDelimiter(pRoot)));
  Params.AddPair('capabilities', TJSONObject.Create);
  Params.AddPair('initializationOptions', TJSONObject.ParseJSONValue(pSettings));
  if not Request('initialize', Params, pTimeoutMs, Res, Err) then Exit('DelphiLSP did not answer initialize: ' + Err);
  Res.Free;
  Notify('initialized', TJSONObject.Create);
  Params:= TJSONObject.Create;
  Params.AddPair('settings', TJSONObject.ParseJSONValue(pSettings));
  Notify('workspace/didChangeConfiguration', Params);
end;

function TLspVerifyClient.Alive: Boolean;
begin
  Result:= (FProc <> 0) and (not FPipeLost) and (WaitForSingleObject(FProc, 0) = WAIT_TIMEOUT);
end;

function TLspVerifyClient.ProcessId: Cardinal;
begin
  Result:= (if FProc = 0 then 0 else GetProcessId(FProc));
end;

procedure TLspVerifyClient.Shutdown;
var
  Res: TJSONValue;
  Err: string;
begin
  if FProc = 0 then Exit;
  Res:= nil;
  try
    if Request('shutdown', nil, SHUTDOWN_REQ_MS, Res, Err) then Notify('exit', nil);
    Res.Free;
  except
    on E: Exception do FLastError:= E.Message;   { best effort and never raises (the destructor calls it); the child is terminated below when it does not leave }
  end;
  if FIn <> 0 then CloseHandle(FIn);
  FIn:= 0;
  if WaitForSingleObject(FProc, SHUTDOWN_WAIT_MS) <> WAIT_OBJECT_0 then
  begin
    TerminateProcess(FProc, TERMINATED_EXIT_CODE);
    FExitCode:= TERMINATED_EXIT_CODE;
  end
  else if GetExitCodeProcess(FProc, FExitCode) and (FExitCode <> 0) then
    FCrashedAtShutdown:= True;
  CloseHandles;
end;

end.
