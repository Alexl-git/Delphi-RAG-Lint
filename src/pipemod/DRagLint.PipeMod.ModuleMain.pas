unit DRagLint.PipeMod.ModuleMain;

{ drag-lint 1.67 lane PIPEMOD-CORE (SPEC-PIPEMOD sections 3, 6): the skeleton every dl-data-<kind>.exe is built on.
  RunModule(factory) with no arguments runs the protocol loop `dl-data 1` on stdin / stdout (stderr = UTF-8 log
  lines); with arguments it is the standalone CLI (R2: --version / --help / --caps, list, describe, export, import).
  The skeleton owns framing, batching, the chain, acks, cancel, the stdin reader thread, scrubbing and the CLI; the
  driver (DRagLint.PipeMod.Driver.IPipeModDriver) is rows in / rows out.

  Conventions this unit fixes (pinned by tests\pipemod\PipeModTests.dpr):
  * rows / batches in ack, write-end, write-done and read-end count THIS read / write session (since read /
    write-begin); a resumed table's totals are the host's (journal) business. The chain continues from "chain".
  * A module exits after E_PROTOCOL / E_PROTOCOL_VERSION (the stream cannot be trusted); every other error leaves it
    alive for the host's next message (close, truncate, another table).
  * The `cancel` reply is `cancelled` with at_batch = the last COMMITTED batch of a write / the last SENT batch of a
    read, -1 when none; the interrupted read additionally gets error E_CANCELLED with its own id.
  * Everything the skeleton emits (log lines, warnings, error msg / native, opened.server) is scrubbed of the
    connection's passwords. }

interface

uses
  System.Classes,
  System.JSON,
  DRagLint.PipeMod.Driver;

const
  /// <summary>Exit code: done.</summary>
  PM_EXIT_OK = 0;
  /// <summary>Exit code: done with warnings (nothing lost).</summary>
  PM_EXIT_WARNINGS = 1;
  /// <summary>Exit code: refused / failed.</summary>
  PM_EXIT_FAILED = 2;
  /// <summary>Exit code: the module died (input ended without close, or a die fault).</summary>
  PM_EXIT_DIED = 3;
  /// <summary>Format name of export.json.</summary>
  PM_EXPORT_FORMAT = 'dl-data export 1';
  /// <summary>File name of the export descriptor.</summary>
  PM_EXPORT_JSON = 'export.json';

type
  /// <summary>Receives one text line (stderr log, CLI output).</summary>
  TPipeModLineProc = reference to procedure(const pLine: string);

  /// <summary>What a fault hook asks the skeleton to do (test modules only).</summary>
  TPipeModFaultAction = (
    /// <summary>Nothing.</summary>
    pfNone,
    /// <summary>Raise E_INTERNAL here.</summary>
    pfFail,
    /// <summary>Exit at once without another frame (exit code 3).</summary>
    pfDie,
    /// <summary>Stop answering until the input ends, then exit 3.</summary>
    pfStall,
    /// <summary>Write bytes that are not a frame to stdout, then go on.</summary>
    pfGarbage,
    /// <summary>Write-ack point only: the batch is committed, the ack is never sent, the module dies.</summary>
    pfLoseAck);

  /// <summary>Test-only hooks a FAKE driver implements (real drivers never do); found with Supports.</summary>
  /// <remarks>
  /// Points: 'hello' (batch -1, before the hello reply), 'read-batch' (before an R frame is sent),
  /// 'write-commit' (before CommitBatch), 'write-ack' (after CommitBatch, before the ack).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.PipeMod.ModuleMain.pas) ?, DRagLint.PipeMod.ModuleMain.TPmSession.Run (DRagLint.PipeMod.ModuleMain.pas)</para>
  /// <para>Used in units: DRagLint.PipeMod.ModuleMain</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IPipeModFaultHooks = interface
    ['{B4E81C27-5D3F-4A96-8E0B-1F7C2A6D9E35}']
    /// <summary>May change the hello reply (protocol range, module_version) before it is sent.</summary>
    /// <param name="pHello">The reply; owned by the skeleton.</param>
    procedure AdjustHello(const pHello: TJSONObject);
    /// <summary>Asks for a fault at a point.</summary>
    /// <param name="pPoint">'hello', 'read-batch', 'write-commit' or 'write-ack'.</param>
    /// <param name="pBatch">Batch number (-1 at hello).</param>
    /// <returns>The action.</returns>
    function Fault(const pPoint: string; pBatch: Int64): TPipeModFaultAction;
  end;

/// <summary>Runs a module exe: no arguments = the protocol loop on stdio; otherwise the standalone CLI.</summary>
/// <param name="pFactory">Makes the driver.</param>
/// <returns>The process exit code (PM_EXIT_...).</returns>
function RunModule(const pFactory: TPipeModDriverFactory): Integer;

/// <summary>The protocol loop over two streams (stdio in a module; memory or pipe streams in a test).</summary>
/// <param name="pFactory">Makes the driver.</param>
/// <param name="pInput">Host -> module frames (read on its own thread).</param>
/// <param name="pOutput">Module -> host frames.</param>
/// <param name="pLog">Receives the stderr log lines (scrubbed); nil = dropped.</param>
/// <returns>PM_EXIT_OK after close; PM_EXIT_FAILED after a protocol error; PM_EXIT_DIED when the input ended
/// without close or a die fault fired.</returns>
function RunProtocol(const pFactory: TPipeModDriverFactory; const pInput, pOutput: TStream;
  const pLog: TPipeModLineProc): Integer;

/// <summary>The standalone CLI (R2), identical for every kind.</summary>
/// <param name="pFactory">Makes the driver.</param>
/// <param name="pArgs">The arguments (without the exe name).</param>
/// <param name="pOut">Receives stdout lines.</param>
/// <param name="pErr">Receives stderr lines.</param>
/// <param name="pStdin">Stdin, for --password-stdin (nil = none).</param>
/// <returns>PM_EXIT_OK, PM_EXIT_WARNINGS or PM_EXIT_FAILED.</returns>
function RunCli(const pFactory: TPipeModDriverFactory; const pArgs: TArray<string>; const pOut,
  pErr: TPipeModLineProc; const pStdin: TStream = nil): Integer;

/// <summary>The hello reply of a driver (also what --caps --json prints).</summary>
/// <param name="pDriver">The driver.</param>
/// <param name="pId">Request id (-1 = none, for the CLI).</param>
/// <param name="pMaxFrame">Negotiated max_frame.</param>
/// <returns>A new object; the caller owns it.</returns>
function PmHelloReply(const pDriver: IPipeModDriver; pId: Int64; pMaxFrame: Cardinal): TJSONObject;

/// <summary>The password values of a connection object (every string value whose key contains 'password').</summary>
/// <param name="pConn">The connection object (nil = none).</param>
/// <returns>The secrets to scrub.</returns>
function PmConnSecrets(const pConn: TJSONObject): TArray<string>;

implementation

uses
  System.SysUtils,
  DRagLint.Core.Encoding,
  DRagLint.Core.DirWalk,
  DRagLint.Core.ThreadEnd,
  Winapi.Windows,
  System.IOUtils,
  System.Math,
  DRagLint.PipeMod.Protocol,
  System.SyncObjs,
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.PipeMod.Wire,
  DRagLint.PipeMod.CsvText;

const
  QUEUE_DEPTH = 4;
  PROGRESS_MS = 1000;
  STALL_SLICE_MS = 100;
  JOIN_MS = 2000;
  JOIN_STEP_MS = 50;
  GARBAGE: array[0..7] of Byte = ($47, $41, $52, $42, $41, $47, $45, $0A); { 'GARBAGE'#10 }
  POINT_HELLO = 'hello';
  POINT_READ = 'read-batch';
  POINT_COMMIT = 'write-commit';
  POINT_ACK = 'write-ack';
  KEY_PASSWORD = 'password';
  BITS_PER_BYTE = 8;
  LF_BYTE = 10;
  CR_BYTE = 13;
  USAGE: array[0..9] of string = (
    'usage: dl-data-%s.exe                          (no arguments: protocol dl-data 1 on stdin / stdout)',
    '       dl-data-%s.exe --version | --help | --caps [--json]',
    '       dl-data-%s.exe list     --conn-file <f> [--json]',
    '       dl-data-%s.exe describe --conn-file <f> --table T [--json]',
    '       dl-data-%s.exe export   --conn-file <f> [--table T ...] --out <new dir> [--batch-rows N]',
    '       dl-data-%s.exe import   --conn-file <f> --from <csv dir> --new   (kinds with write-new only)',
    'connection: --conn-file <utf-8 json> | --conn-env NAME | --conn <json without a password>;',
    '            --password-stdin adds "password" from the first stdin line. A password on the command line is',
    '            refused.',
    'exit codes: 0 done, 1 done with warnings, 2 refused / failed');

type
  { the module died on purpose (a die fault) or the input ended: no further frame }
  EPmDie = class(Exception);

  TPmQueued = record
    Frame: TPipeModFrame;
    Eof: Boolean;
    Error: string;
  end;

  TPmSession = class;

  TPmContext = class(TInterfacedObject, IPipeModContext)
  private
    FSession: TPmSession;
  public
    procedure Warning(const pCode, pMsg, pTable, pColumn: string);
    procedure Log(const pMsg: string);
    function Cancelled: Boolean;
  end;

  TPmReaderThread = class(TThread)
  private
    FSession: TPmSession;
  protected
    procedure Execute; override;
  end;

  TPmSession = class  // dl:ok god-class@47fd, high-response@47fd -- REVIEWED 2026-12-05 v167 PIPEMOD-CORE: the session IS the protocol state machine (one handler per message, one state set); splitting it scatters the message-order rules of SPEC-PIPEMOD 3.3-3.8; REVIEWED 2026-12-05 v167 PIPEMOD-CORE: same as god-class: one dispatcher over every protocol message by design
  private
    FFactory: TPipeModDriverFactory;
    FDriver: IPipeModDriver;
    FHooks: IPipeModFaultHooks;
    FContext: TPmContext;
    FContextRef: IPipeModContext;
    FOutput: TStream;
    FReader: TPipeModFrameReader;
    FWriter: TPipeModFrameWriter;
    FQueue: TThreadedQueue<TPmQueued>;
    FThread: TPmReaderThread;
    FThreadLeft: Boolean; { it did not end in time: the session, the queue and the reader stay }
    FLog: TPipeModLineProc;
    FCancel: Integer;
    FInputEnded: Integer;
    FSecrets: TArray<string>;
    FCaps: TArray<string>;
    FFieldMeta: IPipeModFieldMeta;
    FFinisher: IPipeModFinisher;
    FHello: Boolean;
    FOpen: Boolean;
    FWriteMode: Boolean;
    FClosed: Boolean;
    FLastBatch: Int64;
    { write session }
    FWriting: Boolean;
    FDiscarding: Boolean;
    FWriteFailed: string;
    FWrite: TPipeModWrite;
    FWriteChain: TPipeModChain;
    FBatchReader: TPipeModBatchReader;
    FNextBatch: Cardinal;
    FWriteRows: Int64;
    FWriteBatches: Int64;
    FWarnings: Integer;
    function Scrub(const pText: string): string;
    procedure SendAndFree(const pMsg: TJSONObject);
    procedure SendError(pId: Int64; const pError: Exception);
    procedure Fault(const pPoint: string; pBatch: Int64);
    procedure DispatchMessage(const pMsg: TJSONObject);
    procedure HandleHello(const pMsg: TJSONObject);
    procedure HandleOpen(const pMsg: TJSONObject);
    procedure HandleRead(const pMsg: TJSONObject; pSend: Boolean);
    procedure HandleWriteBegin(const pMsg: TJSONObject);
    procedure HandleWriteEnd(const pMsg: TJSONObject);
    procedure HandleRows(const pPayload: TBytes);
    procedure HandleBlob(const pPayload: TBytes);
    procedure HandleCancel(const pMsg: TJSONObject);
    procedure ApplyBatch;
    procedure EndWriteSession(pRollback: Boolean);
    procedure RequireOpen(const pName: string);
    procedure RequireWrite(const pName, pCap: string);
  public
    constructor Create(const pFactory: TPipeModDriverFactory; const pInput, pOutput: TStream;
      const pLog: TPipeModLineProc);
    destructor Destroy; override;
    procedure FreeInstance; override;
    function Run: Integer;
    procedure Log(const pMsg: string);
    procedure Warning(const pCode, pMsg, pTable, pColumn: string);
    function Cancelled: Boolean;
  end;

{ ---- helpers ---- }

function PmConnSecrets(const pConn: TJSONObject): TArray<string>;
begin
  Result := nil;
  if pConn = nil then
    Exit;
  for var VPair in pConn do
    if LowerCase(VPair.JsonString.Value).Contains(KEY_PASSWORD) and (VPair.JsonValue is TJSONString) and
      (VPair.JsonValue.Value <> '') then
      Result := Result + [VPair.JsonValue.Value];
end;

function PmHelloReply(const pDriver: IPipeModDriver; pId: Int64; pMaxFrame: Cardinal): TJSONObject;
var
  VDriver: TJSONObject;
  VInfo: TPipeModDriverInfo;
begin
  VInfo := pDriver.Info;
  Result := PmMessage(PM_T_HELLO, pId);
  Result.AddPair('protocol', TJSONNumber.Create(PM_PROTOCOL));
  Result.AddPair('protocol_min', TJSONNumber.Create(PM_PROTOCOL_MIN));
  Result.AddPair('protocol_rev', TJSONNumber.Create(PM_PROTOCOL_REV));
  Result.AddPair('kind', pDriver.Kind);
  Result.AddPair('module_version', DRAGLINT_VERSION);
  Result.AddPair('bitness', TJSONNumber.Create(SizeOf(Pointer) * BITS_PER_BYTE));
  Result.AddPair('max_frame', TJSONNumber.Create(pMaxFrame));
  Result.AddPair('caps', PmStrArrayJson(pDriver.Caps));
  if VInfo.Dialect <> '' then
    Result.AddPair('dialect', VInfo.Dialect);
  VDriver := TJSONObject.Create;
  VDriver.AddPair('name', VInfo.Name);
  VDriver.AddPair('version', VInfo.Version);
  Result.AddPair('driver', VDriver);
end;

{ ---- TPmContext ---- }

procedure TPmContext.Warning(const pCode, pMsg, pTable, pColumn: string);
begin
  if FSession <> nil then
    FSession.Warning(pCode, pMsg, pTable, pColumn);
end;

procedure TPmContext.Log(const pMsg: string);
begin
  if FSession <> nil then
    FSession.Log(pMsg);
end;

function TPmContext.Cancelled: Boolean;
begin
  Result := (FSession <> nil) and FSession.Cancelled;
end;

{ ---- reader thread ---- }

procedure TPmReaderThread.Execute;
var
  VItem: TPmQueued;
  VValue: TJSONValue;
begin
  try
    while not Terminated do
    begin
      VItem := Default(TPmQueued);
      if not FSession.FReader.ReadFrame(VItem.Frame) then
      begin
        VItem.Eof := True;
        TInterlocked.Exchange(FSession.FInputEnded, 1);
        FSession.FQueue.PushItem(VItem);
        Exit;
      end;
      if VItem.Frame.Kind = PM_FRAME_CONTROL then
      begin
        { a cancel must be seen while the main thread is busy (3.7): set the flag before queueing. A payload that is
          not JSON parses to nil here; the main thread parses it again and answers E_PROTOCOL. }
        VValue := TJSONObject.ParseJSONValue(VItem.Frame.Payload, 0, Length(VItem.Frame.Payload));
        try
          if (VValue is TJSONObject) and (PmStr(TJSONObject(VValue), 't') = PM_T_CANCEL) then
            TInterlocked.Exchange(FSession.FCancel, 1);
        finally
          VValue.Free;
        end;
      end;
      FSession.FQueue.PushItem(VItem);
    end;
  except
    on E: Exception do
    begin
      VItem := Default(TPmQueued);
      VItem.Eof := True;
      VItem.Error := E.Message;
      TInterlocked.Exchange(FSession.FInputEnded, 1);
      FSession.FQueue.PushItem(VItem);
    end;
  end;
end;

{ ---- TPmSession ---- }

constructor TPmSession.Create(const pFactory: TPipeModDriverFactory; const pInput, pOutput: TStream;
  const pLog: TPipeModLineProc);
begin
  inherited Create;
  FFactory := pFactory;
  FOutput := pOutput;
  FLog := pLog;
  FLastBatch := -1;
  FReader := TPipeModFrameReader.Create(pInput);
  FWriter := TPipeModFrameWriter.Create(pOutput);
  FQueue := TThreadedQueue<TPmQueued>.Create(QUEUE_DEPTH, INFINITE, INFINITE);
  FContext := TPmContext.Create;
  FContext.FSession := Self;
  FContextRef := FContext;
end;

destructor TPmSession.Destroy;
var
  VJoined: Boolean;
begin
  if FContext <> nil then
    FContext.FSession := nil;
  FHooks := nil;
  FDriver := nil;
  FContextRef := nil;
  FBatchReader.Free;
  FWriteChain.Free;
  VJoined := True;
  if FThread <> nil then
  begin
    FThread.Terminate;
    { unblock a ReadFile on a pipe, and drain so a blocked PushItem returns }
    var VStart: UInt64 := GetTickCount64;
    repeat
      while (FQueue <> nil) and (FQueue.QueueSize > 0) do
        FQueue.PopItem;
      VJoined := CallOffAndWait(FThread.Handle, 0, JOIN_STEP_MS);
    until VJoined or (GetTickCount64 - VStart >= JOIN_MS);
    if VJoined then
      FThread.Free
    else
    begin
      FThreadLeft := True;
      ThreadLeftBehind;
    end;
  end;
  if VJoined then
  begin
    FQueue.Free;
    FReader.Free;
  end; { else: the thread still blocks on the input and reads the session when it goes on }
  FWriter.Free;
  inherited;
end;

procedure TPmSession.FreeInstance;
begin
  if not FThreadLeft then
    inherited FreeInstance;
end;

function TPmSession.Scrub(const pText: string): string;
begin
  Result := PmScrub(pText, FSecrets);
end;

procedure TPmSession.Log(const pMsg: string);
begin
  if Assigned(FLog) then
    FLog(Scrub(pMsg));
end;

procedure TPmSession.Warning(const pCode, pMsg, pTable, pColumn: string);
var
  VMsg: TJSONObject;
begin
  Inc(FWarnings);
  VMsg := PmMessage(PM_T_WARNING);
  try
    VMsg.AddPair('code', pCode);
    VMsg.AddPair('msg', Scrub(pMsg));
    if pTable <> '' then
      VMsg.AddPair('table', pTable);
    if pColumn <> '' then
      VMsg.AddPair('column', pColumn);
    FWriter.WriteControl(VMsg);
  finally
    VMsg.Free;
  end;
end;

function TPmSession.Cancelled: Boolean;
begin
  Result := TInterlocked.CompareExchange(FCancel, 0, 0) <> 0;
end;

procedure TPmSession.SendAndFree(const pMsg: TJSONObject);
begin
  try
    FWriter.WriteControl(pMsg);
  finally
    pMsg.Free;
  end;
end;

procedure TPmSession.SendError(pId: Int64; const pError: Exception);
var
  VInternal: EPipeModError;
begin
  if pError is EPipeModError then
    SendAndFree(PmErrorMessage(pId, EPipeModError(pError), FSecrets))
  else
  begin
    VInternal := EPipeModError.CreateCode(E_INTERNAL, pError.ClassName + ': ' + pError.Message);
    try
      SendAndFree(PmErrorMessage(pId, VInternal, FSecrets));
    finally
      VInternal.Free;
    end;
  end;
  Log('error: ' + pError.Message);
end;

procedure TPmSession.Fault(const pPoint: string; pBatch: Int64);
begin
  if FHooks = nil then
    Exit;
  case FHooks.Fault(pPoint, pBatch) of
    pfFail:
      raise EPipeModError.CreateCode(E_INTERNAL, Format('fault injected at %s %d', [pPoint, pBatch]));
    pfDie, pfLoseAck:
      raise EPmDie.Create(pPoint);
    pfStall:
      begin
        while TInterlocked.CompareExchange(FInputEnded, 0, 0) = 0 do
          Sleep(STALL_SLICE_MS);
        raise EPmDie.Create(pPoint);
      end;
    pfGarbage:
      FOutput.WriteBuffer(GARBAGE[0], Length(GARBAGE));
  end;
end;

procedure TPmSession.RequireOpen(const pName: string);
begin
  if not FOpen then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('%s before open', [pName]));
  if FWriting then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('%s inside a write (write-end first)', [pName]));
end;

procedure TPmSession.RequireWrite(const pName, pCap: string);
begin
  RequireOpen(pName);
  if not PmHasCap(FCaps, PM_CAP_WRITE_NEW) then
    raise EPipeModError.CreateCode(E_READ_ONLY, Format('%s: kind %s is read-only', [pName, FDriver.Kind]));
  if not FWriteMode then
    raise EPipeModError.CreateCode(E_READ_ONLY, Format('%s on a read connection', [pName]));
  if (pCap <> '') and not PmHasCap(FCaps, pCap) then
    raise EPipeModError.CreateCode(E_UNSUPPORTED, Format('%s needs the %s capability', [pName, pCap]));
end;

procedure TPmSession.HandleHello(const pMsg: TJSONObject);
var
  VReply: TJSONObject;
  VMax: Cardinal;
begin
  if FHello then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'a second hello');
  if PmInt(pMsg, 'protocol', -1) < PM_PROTOCOL_MIN then
    raise EPipeModError.CreateCode(E_PROTOCOL_VERSION, Format('host speaks protocol %d, this module %d..%d',
      [PmInt(pMsg, 'protocol', -1), PM_PROTOCOL_MIN, PM_PROTOCOL]));
  VMax := Cardinal(EnsureRange(PmInt(pMsg, 'max_frame', PM_DEFAULT_MAX_FRAME), PM_MIN_MAX_FRAME, PM_DEFAULT_MAX_FRAME));
  { revision 2: a cap the driver lists must be backed by its optional interface }
  if PmHasCap(FCaps, PM_CAP_FIELD_META) and (FFieldMeta = nil) then
    raise EPipeModError.CreateCode(E_INTERNAL, Format('kind %s lists %s but does not implement IPipeModFieldMeta',
      [FDriver.Kind, PM_CAP_FIELD_META]));
  if PmHasCap(FCaps, PM_CAP_FINISH) and (FFinisher = nil) then
    raise EPipeModError.CreateCode(E_INTERNAL, Format('kind %s lists %s but does not implement IPipeModFinisher',
      [FDriver.Kind, PM_CAP_FINISH]));

  Fault(POINT_HELLO, -1);
  VReply := PmHelloReply(FDriver, PmMessageId(pMsg), VMax);
  if FHooks <> nil then
    FHooks.AdjustHello(VReply);
  SendAndFree(VReply);
  FReader.MaxFrame := VMax;
  FWriter.MaxFrame := VMax;
  FHello := True;
end;

procedure TPmSession.HandleOpen(const pMsg: TJSONObject);
var
  VConn: TJSONValue;
  VMode: string;
  VInfo: TPipeModOpenInfo;
  VReply: TJSONObject;
begin
  if FOpen then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'a second open');
  VConn := pMsg.GetValue('conn');
  if (VConn is not TJSONObject) then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'open without a "conn" object');
  FSecrets := PmConnSecrets(TJSONObject(VConn));
  VMode := PmStr(pMsg, 'mode', 'read');
  if VMode = PM_CAP_WRITE_NEW then
  begin
    if not PmHasCap(FCaps, PM_CAP_WRITE_NEW) then
      raise EPipeModError.CreateCode(E_READ_ONLY, Format('kind %s is read-only', [FDriver.Kind]));
    FWriteMode := True;
  end
  else if VMode <> 'read' then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('open mode "%s"', [PmAscii(VMode)]));
  VInfo := FDriver.Open(TJSONObject(VConn), FWriteMode, PmJobFromJson(pMsg));
  FOpen := True;
  VReply := PmMessage(PM_T_OPENED, PmMessageId(pMsg));
  VReply.AddPair('read_only', TJSONBool.Create(VInfo.ReadOnly or not FWriteMode));
  VReply.AddPair('server', Scrub(VInfo.Server));
  VReply.AddPair('charset', VInfo.Charset);
  SendAndFree(VReply);
end;

procedure TPmSession.HandleRead(const pMsg: TJSONObject; pSend: Boolean);
var
  VRequest, VDriverRequest: TPipeModRead;
  VColumns: TArray<TPipeModColumn>;
  VRow: TPipeModRow;
  VBatch: TPipeModBatchWriter;
  VChain: TPipeModChain;
  VDiscard, VRows, VBatches: Int64;
  VHave, VCancelled: Boolean;
  VReply: TJSONObject;
  VTick: UInt64;
  VId: Int64;

  procedure Flush;
  begin
    if pSend then
      Fault(POINT_READ, VBatch.Batch);
    PmSendBatch(if pSend then FWriter else nil, VBatch, VChain);
    if pSend then
      FLastBatch := VBatch.Batch;
    Inc(VBatches);
    VBatch.Start(VBatch.Batch + 1);
  end;

begin
  VId := PmMessageId(pMsg);
  RequireOpen(PmMessageName(pMsg));
  if not PmHasCap(FCaps, PM_CAP_READ) then
    raise EPipeModError.CreateCode(E_UNSUPPORTED, Format('kind %s cannot read', [FDriver.Kind]));
  VRequest := PmReadFromJson(pMsg);
  if (VRequest.OrderBy <> nil) and not PmHasCap(FCaps, PM_CAP_ORDER_BY) then
    raise EPipeModError.CreateCode(E_UNSUPPORTED, Format('kind %s cannot order rows (no order-by capability)',
      [FDriver.Kind])).At(VRequest.Table, '', -1, -1);
  for var VColumn in VRequest.Columns do
    if not PmIsPlainExpr(VColumn.Name, VColumn.Expr) and not PmHasCap(FCaps, PM_CAP_EXPR_SQL) then
      raise EPipeModError.CreateCode(E_EXPR_UNSUPPORTED, Format('%s.%s: the %s source cannot evaluate ''%s''',
        [PmAscii(VRequest.Table), PmAscii(VColumn.Name), FDriver.Kind, PmAscii(VColumn.Expr)])).At(VRequest.Table,
        VColumn.Name, -1, -1);
  VDriverRequest := VRequest;
  VDiscard := 0;
  if not PmHasCap(FCaps, PM_CAP_SKIP_ROWS) then
  begin
    VDriverRequest.SkipRows := 0;
    VDiscard := VRequest.SkipRows;
  end;
  if FCancel <> 0 then
    raise EPipeModError.CreateCode(E_CANCELLED, 'cancelled before the read started').At(VRequest.Table, '', -1, -1);
  FDriver.BeginRead(VDriverRequest, VColumns);
  VChain := nil;
  VBatch := nil;
  try
    for var VColumn in VColumns do
      if VColumn.Wire = pwUnsupported then
        raise EPipeModError.CreateCode(E_TYPE_UNSUPPORTED, Format('%s.%s: type %s has no wire type',
          [PmAscii(VRequest.Table), PmAscii(VColumn.Name), PmAscii(VColumn.Native)])).At(VRequest.Table,
          VColumn.Name, -1, -1);
    if pSend then
    begin
      VReply := PmMessage(PM_T_READ_BEGIN, VId);
      VReply.AddPair('columns', PmColumnsToJson(VColumns));
      VReply.AddPair('rows', TJSONNumber.Create(-1));
      SendAndFree(VReply);
    end;
    VChain := if VRequest.Chain <> '' then TPipeModChain.FromHex(VRequest.Chain) else TPipeModChain.Create(VRequest.Table);
    VBatch := TPipeModBatchWriter.Create(VColumns, VRequest.InlineBlob);
    VBatch.Start(VRequest.FirstBatch);
    VRows := 0;
    VBatches := 0;
    VCancelled := False;
    VTick := TThread.GetTickCount64;
    VHave := FDriver.ReadRow(VRow);
    while VHave and (VDiscard > 0) do
    begin
      Dec(VDiscard);
      VHave := FDriver.ReadRow(VRow);
    end;
    while VHave do
    begin
      if Cancelled then
      begin
        VCancelled := True;
        Break;
      end;
      if not VBatch.AddRow(VRow, FWriter.MaxFrame) then
      begin
        Flush;
        Continue; { the same row again, into the fresh batch }
      end;
      Inc(VRows);
      if (Integer(VBatch.RowCount) >= VRequest.BatchRows) or (VBatch.Size >= VRequest.MaxBatchBytes) or
        VBatch.LastRowHadBlobRef then
        Flush;
      if pSend and (TThread.GetTickCount64 - VTick >= PROGRESS_MS) then
      begin
        VTick := TThread.GetTickCount64;
        VReply := PmMessage(PM_T_PROGRESS);
        VReply.AddPair('table', VRequest.Table);
        VReply.AddPair('rows', TJSONNumber.Create(VRows));
        SendAndFree(VReply);
      end;
      VHave := FDriver.ReadRow(VRow);
    end;
    if VCancelled then
      raise EPipeModError.CreateCode(E_CANCELLED, Format('read of %s cancelled after %d row(s)',
        [PmAscii(VRequest.Table), VRows])).At(VRequest.Table, '', FLastBatch, -1);
    if VBatch.RowCount > 0 then
      Flush;
    VReply := PmMessage(if pSend then PM_T_READ_END else PM_T_CHECKSUMMED, VId);
    VReply.AddPair('rows', TJSONNumber.Create(VRows));
    VReply.AddPair('batches', TJSONNumber.Create(VBatches));
    VReply.AddPair('chain', VChain.Hex);
    SendAndFree(VReply);
  finally
    VBatch.Free;
    VChain.Free;
    FDriver.EndRead;
  end;
end;

procedure TPmSession.HandleWriteBegin(const pMsg: TJSONObject);
begin
  RequireWrite(PM_T_WRITE_BEGIN, '');
  FWrite := PmWriteFromJson(pMsg);
  FDriver.BeginWrite(FWrite);
  FreeAndNil(FWriteChain);
  FreeAndNil(FBatchReader);
  FWriteChain := if FWrite.Chain <> '' then TPipeModChain.FromHex(FWrite.Chain) else TPipeModChain.Create(FWrite.Table);
  FBatchReader := TPipeModBatchReader.Create(FWrite.Columns);
  FNextBatch := FWrite.FirstBatch;
  FWriteRows := 0;
  FWriteBatches := 0;
  FWriting := True;
  FDiscarding := False;
  SendAndFree(PmMessage(PM_T_WRITE_READY, PmMessageId(pMsg)));
end;

procedure TPmSession.EndWriteSession(pRollback: Boolean);
begin
  FWriting := False;
  try
    if pRollback then
      FDriver.RollbackBatch;
  finally
    FDriver.EndWrite;
  end;
end;

procedure TPmSession.HandleRows(const pPayload: TBytes);
begin
  if FDiscarding or (FWriteFailed <> '') then
    Exit; { queued before the cancel / the failure that ended this write }
  if not FWriting then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'row batch outside a write');
  if Cancelled then
  begin
    { 3.7: roll back what is uncommitted, drop the frames queued before the cancel }
    FDiscarding := True;
    EndWriteSession(True);
    Exit;
  end;
  FBatchReader.Decode(pPayload);
  if FBatchReader.Batch <> FNextBatch then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('row batch %d, expected %d', [FBatchReader.Batch,
      FNextBatch])).At(FWrite.Table, '', FBatchReader.Batch, -1);
  FWriteChain.AddRows(pPayload);
  if not FBatchReader.NeedsBlobs then
    ApplyBatch;
end;

procedure TPmSession.HandleBlob(const pPayload: TBytes);
begin
  if FDiscarding or (FWriteFailed <> '') then
    Exit;
  if not FWriting then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'blob chunk outside a write');
  FBatchReader.AddChunk(pPayload);
  FWriteChain.AddBlob(pPayload);
  if not FBatchReader.NeedsBlobs then
    ApplyBatch;
end;

procedure TPmSession.ApplyBatch;
var
  VRows: TArray<TPipeModRow>;
  VReply: TJSONObject;
  VBatch: Cardinal;
begin
  VRows := FBatchReader.Rows;
  VBatch := FBatchReader.Batch;
  Fault(POINT_COMMIT, VBatch);
  for var i := 0 to High(VRows) do
    try
      FDriver.WriteRow(VRows[i]);
    except
      on E: Exception do
      begin
        EndWriteSession(True);
        if (E is EPipeModError) and (EPipeModError(E).Code <> E_ROW) then
          raise;
        Exception.RaiseOuterException(EPipeModError.CreateCode(E_ROW, Format('%s: batch %d row %d refused by the target',
          [PmAscii(FWrite.Table), VBatch, i])).At(FWrite.Table, '', VBatch, FWriteRows + i).WithNative(E.Message));
      end;
    end;
  FDriver.CommitBatch;
  FWriteChain.EndBatch;
  Inc(FWriteRows, Length(VRows));
  Inc(FWriteBatches);
  FLastBatch := VBatch;
  FNextBatch := VBatch + 1;
  Fault(POINT_ACK, VBatch);
  VReply := PmMessage(PM_T_ACK);
  VReply.AddPair('batch', TJSONNumber.Create(VBatch));
  VReply.AddPair('rows_total', TJSONNumber.Create(FWriteRows));
  SendAndFree(VReply);
end;

procedure TPmSession.HandleWriteEnd(const pMsg: TJSONObject);
var
  VRows, VBatches: Int64;
  VChain: string;
  VReply: TJSONObject;
  VFailed: string;
begin
  if FWriteFailed <> '' then
  begin
    VFailed := FWriteFailed;
    FWriteFailed := '';
    raise EPipeModError.CreateCode(VFailed, Format('the write of %s failed earlier (%s)', [PmAscii(FWrite.Table),
      VFailed])).At(FWrite.Table, '', -1, -1);
  end;
  if not FWriting then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'write-end outside a write');
  if FBatchReader.NeedsBlobs then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'write-end before the blob chunks of the last batch');
  VRows := PmInt(pMsg, 'rows', -1);
  VBatches := PmInt(pMsg, 'batches', -1);
  VChain := PmStr(pMsg, 'chain');
  EndWriteSession(False);
  if (VRows <> FWriteRows) or (VBatches <> FWriteBatches) or not SameText(VChain, FWriteChain.Hex) then
    raise EPipeModError.CreateCode(E_CHECKSUM, Format('%s: host sent %d row(s) / %d batch(es) / chain %s, module ' +
      'wrote %d / %d / %s', [PmAscii(FWrite.Table), VRows, VBatches, PmAscii(VChain), FWriteRows, FWriteBatches,
      FWriteChain.Hex])).At(FWrite.Table, '', -1, -1);
  VReply := PmMessage(PM_T_WRITE_DONE, PmMessageId(pMsg));
  VReply.AddPair('rows', TJSONNumber.Create(FWriteRows));
  SendAndFree(VReply);
end;

procedure TPmSession.HandleCancel(const pMsg: TJSONObject);
var
  VReply: TJSONObject;
begin
  if FWriting then
    EndWriteSession(True);
  FDiscarding := False;
  TInterlocked.Exchange(FCancel, 0);
  VReply := PmMessage(PM_T_CANCELLED, PmMessageId(pMsg));
  VReply.AddPair('at_batch', TJSONNumber.Create(FLastBatch));
  SendAndFree(VReply);
end;

procedure TPmSession.DispatchMessage(const pMsg: TJSONObject);
var
  VName: string;
  VReply: TJSONObject;
  VTable: string;
begin
  VName := PmMessageName(pMsg);
  if not FHello then
  begin
    if VName <> PM_T_HELLO then
      raise EPipeModError.CreateCode(E_PROTOCOL, Format('"%s" before hello', [PmAscii(VName)]));
    HandleHello(pMsg);
    Exit;
  end;
  if FDiscarding and (VName <> PM_T_CANCEL) and (VName <> PM_T_CLOSE) then
    Exit; { queued before the cancel that abandoned the write }
  if (FWriteFailed <> '') and (VName <> PM_T_WRITE_END) then
    FWriteFailed := ''; { the host moved on }
  VTable := PmStr(pMsg, 'table');
  if VName = PM_T_HELLO then
    HandleHello(pMsg)
  else if VName = PM_T_OPEN then
    HandleOpen(pMsg)
  else if VName = PM_T_LIST_TABLES then
  begin
    RequireOpen(VName);
    SendAndFree(PmTablesToJson(FDriver.ListTables, PmMessageId(pMsg)));
  end
  else if VName = PM_T_DESCRIBE then
  begin
    RequireOpen(VName);
    { revision 2: "meta": true is honoured only with cap field-meta; otherwise ignored like any unknown key }
    if PmBool(pMsg, 'meta', False) and (FFieldMeta <> nil) and PmHasCap(FCaps, PM_CAP_FIELD_META) then
      SendAndFree(PmTableMetaToJson(FFieldMeta.DescribeMeta(VTable), PmMessageId(pMsg)))
    else
      SendAndFree(PmTableInfoToJson(FDriver.Describe(VTable), PmMessageId(pMsg)));
  end
  else if VName = PM_T_FINISH then
  begin
    RequireOpen(VName);
    if not PmHasCap(FCaps, PM_CAP_FINISH) or (FFinisher = nil) then
      raise EPipeModError.CreateCode(E_UNSUPPORTED, Format('%s needs the %s capability', [VName, PM_CAP_FINISH]));
    SendAndFree(PmFinishedToJson(FFinisher.Finish, PmMessageId(pMsg)));
  end
  else if VName = PM_T_COUNT then
  begin
    RequireOpen(VName);
    VReply := PmMessage(PM_T_COUNTED, PmMessageId(pMsg));
    try
      VReply.AddPair('rows', TJSONNumber.Create(FDriver.Count(VTable)));
    except
      VReply.Free;
      raise;
    end;
    SendAndFree(VReply);
  end
  else if VName = PM_T_READ then
    HandleRead(pMsg, True)
  else if VName = PM_T_CHECKSUM then
    HandleRead(pMsg, False)
  else if VName = PM_T_WRITE_BEGIN then
    HandleWriteBegin(pMsg)
  else if VName = PM_T_WRITE_END then
    HandleWriteEnd(pMsg)
  else if VName = PM_T_TRUNCATE then
  begin
    RequireWrite(VName, PM_CAP_TRUNCATE);
    FDriver.Truncate(VTable);
    SendAndFree(PmMessage(PM_T_TRUNCATED, PmMessageId(pMsg)));
  end
  else if VName = PM_T_CANCEL then
    HandleCancel(pMsg)
  else if VName = PM_T_CLOSE then
  begin
    if FWriting then
      EndWriteSession(True);
    if FOpen then
      FDriver.Close;
    FOpen := False;
    SendAndFree(PmMessage(PM_T_CLOSED, PmMessageId(pMsg)));
    FClosed := True;
  end
  else
    raise EPipeModError.CreateCode(E_UNSUPPORTED, Format('unknown message "%s"', [PmAscii(VName)]));
end;

function TPmSession.Run: Integer;
var
  VItem: TPmQueued;
  VMsg: TJSONObject;
  VId: Int64;
  VWasWriting: Boolean;
  VProtocolError: EPipeModError;
begin
  Result := PM_EXIT_FAILED;
  try
    FDriver := FFactory(FContextRef);
    if not Supports(FDriver, IPipeModFaultHooks, FHooks) then
      FHooks := nil; { a real driver: no fault hooks }
    if not Supports(FDriver, IPipeModFieldMeta, FFieldMeta) then
      FFieldMeta := nil;
    if not Supports(FDriver, IPipeModFinisher, FFinisher) then
      FFinisher := nil;
    FCaps := FDriver.Caps;
  except
    on E: Exception do
    begin
      Log('driver failed to start: ' + E.Message);
      Exit;
    end;
  end;
  FThread := TPmReaderThread.Create(True);
  FThread.FSession := Self;
  FThread.Start;
  try
    while True do
    begin
      VItem := FQueue.PopItem;
      if VItem.Eof then
      begin
        if VItem.Error <> '' then
        begin
          VProtocolError := EPipeModError.CreateCode(E_PROTOCOL, VItem.Error);
          try
            try
              SendError(-1, VProtocolError);
            except
              on E: Exception do
                Log('could not report the protocol error: ' + E.Message); { the output may be gone too }
            end;
          finally
            VProtocolError.Free;
          end;
          Log('protocol error: ' + VItem.Error);
          Exit(PM_EXIT_FAILED);
        end;
        Log('input ended without close');
        Exit(PM_EXIT_DIED);
      end;
      VId := -1;
      VWasWriting := FWriting;
      try
        case VItem.Frame.Kind of
          PM_FRAME_CONTROL:
            begin
              VMsg := PmParseMessage(VItem.Frame.Payload);
              try
                VId := PmMessageId(VMsg);
                DispatchMessage(VMsg);
              finally
                VMsg.Free;
              end;
            end;
          PM_FRAME_ROWS:
            HandleRows(VItem.Frame.Payload);
          PM_FRAME_BLOB:
            HandleBlob(VItem.Frame.Payload);
        end;
      except
        on EPmDie do
          raise;
        on E: Exception do
        begin
          if FWriting then
            try
              EndWriteSession(True);
            except
              on EIgnored: Exception do
                Log('rollback after a failed write also failed: ' + EIgnored.Message);
            end;
          if VWasWriting then
            FWriteFailed := if E is EPipeModError then EPipeModError(E).Code else E_INTERNAL;
          SendError(VId, E);
          if (E is EPipeModError) and ((EPipeModError(E).Code = E_PROTOCOL) or
            (EPipeModError(E).Code = E_PROTOCOL_VERSION)) then
            Exit(PM_EXIT_FAILED);
        end;
      end;
      if FClosed then
        Exit(PM_EXIT_OK);
    end;
  except
    on EPmDie do
      Result := PM_EXIT_DIED;
  end;
end;

function RunProtocol(const pFactory: TPipeModDriverFactory; const pInput, pOutput: TStream;
  const pLog: TPipeModLineProc): Integer;
var
  VSession: TPmSession;
begin
  VSession := TPmSession.Create(pFactory, pInput, pOutput, pLog);
  try
    Result := VSession.Run;
  finally
    VSession.Free;
  end;
end;

{ ---- CLI ---- }

type
  TPmCliContext = class(TInterfacedObject, IPipeModContext)
  private
    FErr: TPipeModLineProc;
    FSecrets: TArray<string>;
    FWarnings: Integer;
  public
    constructor Create(const pErr: TPipeModLineProc);
    procedure Warning(const pCode, pMsg, pTable, pColumn: string);
    procedure Log(const pMsg: string);
    function Cancelled: Boolean;
  end;

  ECliRefused = class(Exception);

constructor TPmCliContext.Create(const pErr: TPipeModLineProc);
begin
  inherited Create;
  FErr := pErr;
end;

procedure TPmCliContext.Warning(const pCode, pMsg, pTable, pColumn: string);
begin
  Inc(FWarnings);
  if Assigned(FErr) then
    FErr(PmScrub(Format('warning %s %s %s: %s', [pCode, pTable, pColumn, pMsg]), FSecrets));
end;

procedure TPmCliContext.Log(const pMsg: string);
begin
  if Assigned(FErr) then
    FErr(PmScrub(pMsg, FSecrets));
end;

function TPmCliContext.Cancelled: Boolean;
begin
  Result := False;
end;

function ArgValue(const pArgs: TArray<string>; const pName: string): string;
begin
  Result := '';
  for var i := 0 to High(pArgs) - 1 do
    if SameText(pArgs[i], pName) then
      Exit(pArgs[i + 1]);
end;

function ArgValues(const pArgs: TArray<string>; const pName: string): TArray<string>;
begin
  Result := nil;
  for var i := 0 to High(pArgs) - 1 do
    if SameText(pArgs[i], pName) then
      Result := Result + [pArgs[i + 1]];
end;

function HasArg(const pArgs: TArray<string>; const pName: string): Boolean;
begin
  Result := False;
  for var VArg in pArgs do
    if SameText(VArg, pName) then
      Exit(True);
end;

function ParseConn(const pText, pWhere: string): TJSONObject;
var
  VValue: TJSONValue;
begin
  VValue := TJSONObject.ParseJSONValue(pText);
  if (VValue is not TJSONObject) then
  begin
    VValue.Free;
    raise ECliRefused.CreateFmt('%s is not a JSON object', [pWhere]);
  end;
  Result := TJSONObject(VValue);
end;

function ReadStdinLine(const pStdin: TStream): string;
var
  VByte: Byte;
  VBytes: TBytes;
begin
  VBytes := nil;
  if pStdin <> nil then
    while (pStdin.Read(VByte, SizeOf(VByte)) = SizeOf(VByte)) and (VByte <> LF_BYTE) do
      if VByte <> CR_BYTE then
        VBytes := VBytes + [VByte];
  Result := TEncoding.UTF8.GetString(VBytes);
end;

{ S6: the connection comes from a file, an environment variable or a password-free --conn; never a password on the
  command line. }
function LoadConn(const pArgs: TArray<string>; const pStdin: TStream): TJSONObject;
var
  VFile, VEnv, VInline: string;
begin
  VFile := ArgValue(pArgs, '--conn-file');
  VEnv := ArgValue(pArgs, '--conn-env');
  VInline := ArgValue(pArgs, '--conn');
  if VInline <> '' then
  begin
    Result := ParseConn(VInline, '--conn');
    if PmConnSecrets(Result) <> nil then
    begin
      Result.Free;
      raise ECliRefused.Create('a password on the command line is refused (S6): use --conn-file, --conn-env or ' +
        '--password-stdin');
    end;
  end
  else if VFile <> '' then
  begin
    if not TFile.Exists(VFile) then
      raise ECliRefused.CreateFmt('--conn-file %s does not exist', [VFile]);
    Result := ParseConn(TSourceFile.ReadUserText(VFile), '--conn-file');
  end
  else if VEnv <> '' then
    Result := ParseConn(GetEnvironmentVariable(VEnv), '--conn-env ' + VEnv)
  else
    raise ECliRefused.Create('no connection: --conn-file, --conn-env or --conn');
  if HasArg(pArgs, '--password-stdin') then
  begin
    Result.RemovePair(KEY_PASSWORD).Free;
    Result.AddPair(KEY_PASSWORD, ReadStdinLine(pStdin));
  end;
end;

function SafeFileName(const pTable: string): string;
begin
  Result := pTable;
  for var i := 1 to Length(Result) do
    if CharInSet(Result[i], ['\', '/', ':', '*', '?', '"', '<', '>', '|']) or (Result[i] < ' ') then
      Result[i] := '_';
  Result := Result + '.csv';
end;

procedure WriteJsonFile(const pPath: string; const pJson: TJSONObject);
begin
  TFile.WriteAllBytes(pPath, TEncoding.UTF8.GetBytes(pJson.Format(2)));
end;

{ Materialises blob streams (the CSV text and the chain both read the value). }
procedure HoldBlobs(var pRow: TPipeModRow);
begin
  for var i := 0 to High(pRow) do
    if pRow[i].Blob <> nil then
    begin
      pRow[i].AsBytes := PmBlobBytes(pRow[i].Blob);
      pRow[i].Blob := nil;
    end;
end;

{ A file in the export folder is a whole table: when anything fails, also the close of the read, the file is deleted. }
function ExportTable(const pDriver: IPipeModDriver; const pTable, pOutDir: string; pBatchRows: Integer;
  const pOut: TPipeModLineProc): TJSONObject;
var
  VInfo: TPipeModTableInfo;
  VRequest: TPipeModRead;
  VColumns: TArray<TPipeModColumn>;
  VRow: TPipeModRow;
  VFields: TArray<TPipeModCsvField>;
  VNames: TArray<string>;
  VCsv: TPipeModCsvWriter;
  VBatch: TPipeModBatchWriter;
  VChain: TPipeModChain;
  VRows, VBatches: Int64;
  VFile, VPath: string;

  procedure Flush;
  begin
    PmSendBatch(nil, VBatch, VChain);
    Inc(VBatches);
    VBatch.Start(VBatch.Batch + 1);
  end;

begin
  VInfo := pDriver.Describe(pTable);
  VRequest := PmDefaultRead(pTable);
  VRequest.BatchRows := pBatchRows;
  if PmHasCap(pDriver.Caps, PM_CAP_ORDER_BY) then
    VRequest.OrderBy := VInfo.Key;
  Result := nil;
  VPath := '';
  pDriver.BeginRead(VRequest, VColumns);
  VCsv := nil;
  VBatch := nil;
  VChain := nil;
  try
    try
      for var VColumn in VColumns do
        if VColumn.Wire = pwUnsupported then
          raise EPipeModError.CreateCode(E_TYPE_UNSUPPORTED, Format('%s.%s: type %s has no wire type',
            [PmAscii(pTable), PmAscii(VColumn.Name), PmAscii(VColumn.Native)])).At(pTable, VColumn.Name, -1, -1);
      VFile := SafeFileName(pTable);
      VPath := TPath.Combine(pOutDir, VFile);
      VCsv := TPipeModCsvWriter.Create(TFileStream.Create(VPath, fmCreate or fmShareDenyWrite), True);
      VNames := nil;
      for var VColumn in VColumns do
        VNames := VNames + [VColumn.Name];
      VCsv.WriteHeader(VNames);
      VChain := TPipeModChain.Create(pTable);
      VBatch := TPipeModBatchWriter.Create(VColumns);
      VRows := 0;
      VBatches := 0;
      SetLength(VFields, Length(VColumns));
      while pDriver.ReadRow(VRow) do
      begin
        HoldBlobs(VRow);
        if not VBatch.AddRow(VRow) then
        begin
          Flush;
          VBatch.AddRow(VRow);
        end;
        for var i := 0 to High(VColumns) do
          VFields[i] := PmCsvFieldOf(VColumns[i], VRow[i]);
        VCsv.WriteRecord(VFields);
        Inc(VRows);
        if (Integer(VBatch.RowCount) >= pBatchRows) or (VBatch.Size >= PM_DEFAULT_MAX_BATCH_BYTES) or
          VBatch.LastRowHadBlobRef then
          Flush;
      end;
      if VBatch.RowCount > 0 then
        Flush;
      Result := TJSONObject.Create;
      Result.AddPair('name', pTable);
      Result.AddPair('file', VFile);
      Result.AddPair('columns', PmColumnsToJson(VColumns));
      Result.AddPair('key', PmStrArrayJson(VInfo.Key));
      Result.AddPair('rows', TJSONNumber.Create(VRows));
      Result.AddPair('batches', TJSONNumber.Create(VBatches));
      Result.AddPair('chain', VChain.Hex);
      Result.AddPair('batch_rows', TJSONNumber.Create(pBatchRows));
      Result.AddPair('max_batch_bytes', TJSONNumber.Create(PM_DEFAULT_MAX_BATCH_BYTES));
      Result.AddPair('inline_blob', TJSONNumber.Create(PM_DEFAULT_INLINE_BLOB));
      pOut(Format('exported %s: %d row(s) -> %s', [pTable, VRows, VFile]));
    finally
      VChain.Free;
      VBatch.Free;
      VCsv.Free;
      pDriver.EndRead;
    end;
  except
    Result.Free;
    if VPath <> '' then
      System.SysUtils.DeleteFile(VPath);
    raise;
  end;
end;

function CliExport(const pDriver: IPipeModDriver; const pArgs: TArray<string>; const pConn: TJSONObject;
  const pOut, pErr: TPipeModLineProc): Integer;
var
  VOutDir: string;
  VTables: TArray<string>;
  VJob: TPipeModJob;
  VRoot, VEntry: TJSONObject;
  VList: TJSONArray;
  VBatchRows: Integer;
begin
  VOutDir := ArgValue(pArgs, '--out');
  if VOutDir = '' then
    raise ECliRefused.Create('export needs --out <new dir>');
  VOutDir := TPath.GetFullPath(VOutDir);
  if TDirectory.Exists(VOutDir) and not TDirectory.IsEmpty(VOutDir) then
    raise ECliRefused.CreateFmt('--out %s exists and is not empty: export writes a NEW folder only', [VOutDir]);
  VBatchRows := StrToIntDef(ArgValue(pArgs, '--batch-rows'), PM_DEFAULT_BATCH_ROWS);
  if VBatchRows < 1 then
    raise ECliRefused.Create('--batch-rows must be at least 1');
  VJob := Default(TPipeModJob);
  VJob.Id := 'export-' + TGUID.NewGuid.ToString;
  pDriver.Open(pConn, False, VJob);
  try
    VTables := ArgValues(pArgs, '--table');
    if VTables = nil then
      for var VTable in pDriver.ListTables do
        VTables := VTables + [VTable.Name];
    CreateFolderIfMissing(VOutDir);
    Result := PM_EXIT_OK;
    VRoot := TJSONObject.Create;
    try
      VRoot.AddPair('format', PM_EXPORT_FORMAT);
      VRoot.AddPair('kind', pDriver.Kind);
      VRoot.AddPair('module_version', DRAGLINT_VERSION);
      VList := TJSONArray.Create;
      VRoot.AddPair('tables', VList);
      for var VTable in VTables do
        try
          VEntry := ExportTable(pDriver, VTable, VOutDir, VBatchRows, pOut);
          VList.AddElement(VEntry);
        except
          on E: EPipeModError do
          begin
            pErr(Format('REFUSED %s %s %s: %s', [E.Code, pDriver.Kind, VTable, E.Message]));
            Result := PM_EXIT_FAILED;
          end;
        end;
      WriteJsonFile(TPath.Combine(VOutDir, PM_EXPORT_JSON), VRoot);
    finally
      VRoot.Free;
    end;
  finally
    pDriver.Close;
  end;
end;

function CliImport(const pDriver: IPipeModDriver; const pArgs: TArray<string>; const pConn: TJSONObject;
  const pOut: TPipeModLineProc): Integer;
var
  VFrom: string;
  VRoot: TJSONValue;
  VTables: TJSONValue;
  VJob: TPipeModJob;
  VWrite: TPipeModWrite;
  VReader: TPipeModCsvReader;
  VFields: TArray<TPipeModCsvField>;
  VRow: TPipeModRow;
  VChain: TPipeModChain;
  VBatch: TPipeModBatchWriter;
  VPending, VBatchRows: Integer;
  VRows: Int64;
  VEntry: TJSONObject;
  VFinisher: IPipeModFinisher;
  VFinished: TPipeModFinishInfo;

  procedure Flush;
  begin
    PmSendBatch(nil, VBatch, VChain);
    VBatch.Start(VBatch.Batch + 1);
  end;

begin
  if not PmHasCap(pDriver.Caps, PM_CAP_WRITE_NEW) then
    raise ECliRefused.CreateFmt('kind %s is read-only: no import', [pDriver.Kind]);
  if not HasArg(pArgs, '--new') then
    raise ECliRefused.Create('import writes only a target it creates in this run: --new is required (Q1)');
  VFrom := ArgValue(pArgs, '--from');
  if (VFrom = '') or not TFile.Exists(TPath.Combine(VFrom, PM_EXPORT_JSON)) then
    raise ECliRefused.CreateFmt('--from %s holds no %s', [VFrom, PM_EXPORT_JSON]);
  VRoot := TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(VFrom, PM_EXPORT_JSON), TEncoding.UTF8));
  try
    if (VRoot is not TJSONObject) or (PmStr(TJSONObject(VRoot), 'format') <> PM_EXPORT_FORMAT) then
      raise ECliRefused.CreateFmt('%s is not a "%s" descriptor', [PM_EXPORT_JSON, PM_EXPORT_FORMAT]);
    VTables := TJSONObject(VRoot).GetValue('tables');
    if (VTables is not TJSONArray) then
      raise ECliRefused.CreateFmt('%s has no tables', [PM_EXPORT_JSON]);
    VJob := Default(TPipeModJob);
    VJob.Id := 'import-' + TGUID.NewGuid.ToString;
    VJob.CreateNew := True;
    pDriver.Open(pConn, True, VJob);
    try
      for var VItem in TJSONArray(VTables) do
      begin
        VEntry := VItem as TJSONObject;
        VWrite := Default(TPipeModWrite);
        VWrite.Table := PmStr(VEntry, 'name');
        VWrite.Columns := PmColumnsFromJson(VEntry, 'columns');
        VBatchRows := PmInt32(VEntry, 'batch_rows', PM_DEFAULT_BATCH_ROWS);
        VReader := TPipeModCsvReader.Create(TFileStream.Create(TPath.Combine(VFrom, PmStr(VEntry, 'file')),
          fmOpenRead or fmShareDenyNone), True);
        VChain := TPipeModChain.Create(VWrite.Table);
        VBatch := TPipeModBatchWriter.Create(VWrite.Columns, PmInt32(VEntry, 'inline_blob', PM_DEFAULT_INLINE_BLOB));
        pDriver.BeginWrite(VWrite);
        try
          if Length(VReader.Header) <> Length(VWrite.Columns) then
            raise ECliRefused.CreateFmt('%s: the CSV header has %d column(s), export.json %d',
              [VWrite.Table, Length(VReader.Header), Length(VWrite.Columns)]);
          VPending := 0;
          VRows := 0;
          SetLength(VRow, Length(VWrite.Columns));
          while VReader.ReadRecord(VFields) do
          begin
            for var i := 0 to High(VFields) do
              VRow[i] := PmValueOfCsv(VWrite.Columns[i], VFields[i]);
            pDriver.WriteRow(VRow);
            Inc(VPending);
            Inc(VRows);
            if not VBatch.AddRow(VRow) then
            begin
              Flush;
              VBatch.AddRow(VRow);
            end;
            if (Integer(VBatch.RowCount) >= VBatchRows) or
              (VBatch.Size >= PmInt(VEntry, 'max_batch_bytes', PM_DEFAULT_MAX_BATCH_BYTES)) or
              VBatch.LastRowHadBlobRef then
              Flush;
            if VPending >= VBatchRows then
            begin
              pDriver.CommitBatch;
              VPending := 0;
            end;
          end;
          if VBatch.RowCount > 0 then
            Flush;
          pDriver.CommitBatch;
          if (VRows <> PmInt(VEntry, 'rows', -1)) or not SameText(VChain.Hex, PmStr(VEntry, 'chain')) then
            raise EPipeModError.CreateCode(E_CHECKSUM, Format('%s: imported %d row(s) chain %s, export.json says ' +
              '%d / %s', [VWrite.Table, VRows, VChain.Hex, PmInt(VEntry, 'rows', -1), PmStr(VEntry, 'chain')]));
          pOut(Format('imported %s: %d row(s)', [VWrite.Table, VRows]));
        finally
          pDriver.EndWrite; { after a failure it rolls back what is uncommitted }
          VBatch.Free;
          VChain.Free;
          VReader.Free;
        end;
      end;
      { a target that needs a finish (an Excel workbook) is only complete after it: without it no file exists }
      if PmHasCap(pDriver.Caps, PM_CAP_FINISH) and Supports(pDriver, IPipeModFinisher, VFinisher) then
      begin
        VFinished := VFinisher.Finish;
        pOut(Format('finished %s: %d byte(s) sha256 %s', [VFinished.FileName, VFinished.Bytes, VFinished.Sha256]));
      end;
    finally
      pDriver.Close;
    end;
  finally
    VRoot.Free;
  end;
  Result := PM_EXIT_OK;
end;

function RunCli(const pFactory: TPipeModDriverFactory; const pArgs: TArray<string>; const pOut,
  pErr: TPipeModLineProc; const pStdin: TStream): Integer;
var
  VContext: TPmCliContext;
  VContextRef: IPipeModContext;
  VDriver: IPipeModDriver;
  VVerb: string;
  VConn: TJSONObject;
  VJson: TJSONObject;
  VJob: TPipeModJob;
  VInfo: TPipeModTableInfo;
begin
  VContext := TPmCliContext.Create(pErr);
  VContextRef := VContext;
  VConn := nil;
  try
    try
      VDriver := pFactory(VContextRef);
      VVerb := if Length(pArgs) > 0 then LowerCase(pArgs[0]) else '--help';
      if VVerb = '--version' then
      begin
        pOut(Format('dl-data-%s %s (protocol %s)', [VDriver.Kind, DRAGLINT_VERSION, PM_PROTOCOL_NAME]));
        Exit(PM_EXIT_OK);
      end;
      if VVerb = '--help' then
      begin
        for var VLine in USAGE do
          pOut(StringReplace(VLine, '%s', VDriver.Kind, [rfReplaceAll]));
        Exit(PM_EXIT_OK);
      end;
      if VVerb = '--caps' then
      begin
        if HasArg(pArgs, '--json') then
        begin
          VJson := PmHelloReply(VDriver, -1, PM_DEFAULT_MAX_FRAME);
          try
            pOut(VJson.ToJSON);
          finally
            VJson.Free;
          end;
        end
        else
          pOut(string.Join(' ', VDriver.Caps));
        Exit(PM_EXIT_OK);
      end;
      if (VVerb <> 'list') and (VVerb <> 'describe') and (VVerb <> 'export') and (VVerb <> 'import') then
        raise ECliRefused.CreateFmt('unknown verb "%s" (--help lists them)', [VVerb]);
      VConn := LoadConn(pArgs, pStdin);
      VContext.FSecrets := PmConnSecrets(VConn);
      if VVerb = 'export' then
        Result := CliExport(VDriver, pArgs, VConn, pOut, pErr)
      else if VVerb = 'import' then
        Result := CliImport(VDriver, pArgs, VConn, pOut)
      else
      begin
        VJob := Default(TPipeModJob);
        VJob.Id := 'cli-' + TGUID.NewGuid.ToString;
        VDriver.Open(VConn, False, VJob);
        try
          if VVerb = 'list' then
          begin
            VJson := PmTablesToJson(VDriver.ListTables, -1);
            try
              if HasArg(pArgs, '--json') then
                pOut(VJson.ToJSON)
              else
                for var VTable in PmTablesFromJson(VJson) do
                  pOut(Format('%s'#9'%s'#9'%d', [VTable.Name, VTable.Kind, VTable.Rows]));
            finally
              VJson.Free;
            end;
          end
          else
          begin
            if ArgValue(pArgs, '--table') = '' then
              raise ECliRefused.Create('describe needs --table T');
            VInfo := VDriver.Describe(ArgValue(pArgs, '--table'));
            VJson := PmTableInfoToJson(VInfo, -1);
            try
              if HasArg(pArgs, '--json') then
                pOut(VJson.ToJSON)
              else
                for var VColumn in VInfo.Columns do
                  pOut(Format('%s'#9'%s'#9'%s', [VColumn.Name, PmWireName(VColumn.Wire), VColumn.Native]));
            finally
              VJson.Free;
            end;
          end;
        finally
          VDriver.Close;
        end;
        Result := PM_EXIT_OK;
      end;
      if (Result = PM_EXIT_OK) and (VContext.FWarnings > 0) then
        Result := PM_EXIT_WARNINGS;
    except
      on E: ECliRefused do
      begin
        pErr('REFUSED ' + PmScrub(E.Message, VContext.FSecrets));
        Result := PM_EXIT_FAILED;
      end;
      on E: EPipeModError do
      begin
        pErr(Format('REFUSED %s: %s', [E.Code, PmScrub(E.Message, VContext.FSecrets)]));
        Result := PM_EXIT_FAILED;
      end;
      on E: Exception do
      begin
        pErr(Format('FAILED %s: %s', [E.ClassName, PmScrub(E.Message, VContext.FSecrets)]));
        Result := PM_EXIT_FAILED;
      end;
    end;
  finally
    VConn.Free;
    VDriver := nil;
  end;
end;

{ ---- the process entry ---- }

procedure WriteHandleLine(pHandle: THandle; const pLine: string);
var
  VBytes: TBytes;
  VWritten: DWORD;
begin
  VBytes := TEncoding.UTF8.GetBytes(pLine + #13#10);
  WriteFile(pHandle, VBytes[0], Length(VBytes), VWritten, nil);  // dl:ok ignored-must-use-result@44fe -- REVIEWED 2026-12-05 v167 PIPEMOD-CORE: a log line to stderr; a failed write has no channel left to be reported on
end;

function RunModule(const pFactory: TPipeModDriverFactory): Integer;
var
  VIn, VOut: THandleStream;
  VArgs: TArray<string>;
  VErr, VStd: THandle;
begin
  VErr := GetStdHandle(STD_ERROR_HANDLE);
  VStd := GetStdHandle(STD_OUTPUT_HANDLE);
  VArgs := nil;
  for var i := 1 to ParamCount do
    VArgs := VArgs + [ParamStr(i)];
  VIn := THandleStream.Create(GetStdHandle(STD_INPUT_HANDLE));
  try
    if VArgs = nil then
    begin
      VOut := THandleStream.Create(VStd);
      try
        Result := RunProtocol(pFactory, VIn, VOut,
          procedure(const pLine: string)
          begin
            WriteHandleLine(VErr, pLine);
          end);
      finally
        VOut.Free;
      end;
    end
    else
      Result := RunCli(pFactory, VArgs,
        procedure(const pLine: string)
        begin
          WriteHandleLine(VStd, pLine);
        end,
        procedure(const pLine: string)
        begin
          WriteHandleLine(VErr, pLine);
        end, VIn);
  finally
    if not AnyThreadLeft then
      VIn.Free; { else the reader thread still reads from it }
  end;
end;

end.
