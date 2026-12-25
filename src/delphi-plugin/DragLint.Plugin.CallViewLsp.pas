unit DragLint.Plugin.CallViewLsp;

/// <summary>Lets the callers view ask a `drag-lint lsp` process.</summary>

interface

uses
  System.JSON,
  System.SysUtils,
  DragLint.Plugin.CallView,
  DragLint.Plugin.LspClient;

type
  /// <summary>Answers the client to use now, started when need be; nil while it starts or is held.</summary>
  TCallViewClientFunc = reference to function: TDragLintLspClient;

  /// <summary>The engine of the callers view over a language server client that the host owns.</summary>
  /// <remarks>Main thread only. The client may be replaced at any time: the host's function is asked before every use.</remarks>
  TCallViewLspEngine = class(TInterfacedObject, ICallViewEngine)
  strict private
    FClient: TCallViewClientFunc;
    FWhyNot: TFunc<string>;
    FSeenStart: TDateTime;
    FSerial: Integer;
    function Current: TDragLintLspClient;
  public
    /// <summary>Wraps the host's client.</summary>
    /// <param name="pClient">Returns the client, or nil.</param>
    /// <param name="pWhyNot">Says why there is none.</param>
    constructor Create(const pClient: TCallViewClientFunc; const pWhyNot: TFunc<string>);
    /// <summary>See ICallViewEngine.</summary>
    function Ready: Boolean;
    /// <summary>See ICallViewEngine.</summary>
    function WhyNot: string;
    /// <summary>See ICallViewEngine.</summary>
    function Serial: Integer;
    /// <summary>See ICallViewEngine.</summary>
    /// <param name="pMethod">The request.</param>
    /// <param name="pParams">Its parameters.</param>
    /// <param name="pOnAnswer">Receives the result.</param>
    function Send(const pMethod: string; pParams: TJSONObject; const pOnAnswer: TProc<TJSONValue>): Integer;
    /// <summary>See ICallViewEngine.</summary>
    /// <param name="pId">The number Send returned.</param>
    procedure Cancel(pId: Integer);
  end;

implementation

const
  LATE_MS = 20000; { only a notice: the answer is still delivered when it comes }

constructor TCallViewLspEngine.Create(const pClient: TCallViewClientFunc; const pWhyNot: TFunc<string>);
begin
  inherited Create;
  FClient:= pClient;
  FWhyNot:= pWhyNot;
end;

function TCallViewLspEngine.Current: TDragLintLspClient;
begin
  Result:= FClient();
  if Assigned(Result) and (Result.State <> dlsConnected) then
    Result:= nil;
  if Assigned(Result) and (Result.StartedAt <> FSeenStart) then  // dl:ok float-equality-comparison@a436 -- REVIEWED 2026-12-25 CALLVIEW28: a stamp that is copied, never calculated: any difference means another start
  begin
    FSeenStart:= Result.StartedAt;
    Inc(FSerial);
  end;
end;

function TCallViewLspEngine.Ready: Boolean;
begin
  var Client:= Current;
  Result:= Assigned(Client);
end;

function TCallViewLspEngine.WhyNot: string;
begin
  Result:= FWhyNot();
end;

function TCallViewLspEngine.Serial: Integer;
begin
  Result:= FSerial;
end;

function TCallViewLspEngine.Send(const pMethod: string; pParams: TJSONObject; const pOnAnswer: TProc<TJSONValue>): Integer;
begin
  var Client:= Current;
  if not Assigned(Client) then
    Exit(0);
  var OnAnswer:= pOnAnswer;
  Result:= Client.RequestAsync(pMethod, pParams, LATE_MS, procedure(pId: Integer; pStatus: TDLLspReplyStatus; pReply: TJSONValue)
    begin
      case pStatus of
        lrsResult: OnAnswer(pReply.FindValue('result'));
        lrsError: OnAnswer(nil);
        lrsTimeout: ; { only late: the answer still comes }
      end;
    end);
end;

procedure TCallViewLspEngine.Cancel(pId: Integer);
begin
  var Client:= Current;
  if Assigned(Client) then
    Client.CancelRequest(pId);
end;

end.
