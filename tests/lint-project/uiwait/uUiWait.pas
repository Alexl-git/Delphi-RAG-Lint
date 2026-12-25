unit uUiWait;

{ ui-handler-reaches-blocking-wait: a line marked HIT carries the finding, every other line none. }

interface

uses
  Winapi.Windows, System.Classes, Vcl.Forms;

const
  LONG_WAIT = 2000;
  SHORT_WAIT = 20;
  NEVER = False;

type
  TIdTCPServer = class
  end;

  TLookalike = class
    procedure Sleep(AMs: Integer);
  end;

  TfrmWait = class(TForm)
    btnCopy: TButton;
    btnTwo: TButton;
    btnThread: TButton;
    btnHandle: TButton;
    btnParam: TButton;
    btnConst: TButton;
    btnDirect: TButton;
    btnShort: TButton;
    btnShortParam: TButton;
    btnShortConst: TButton;
    btnPoll: TButton;
    btnBackground: TButton;
    btnPumped: TButton;
    btnAware: TButton;
    btnOther: TButton;
    btnDeep: TButton;
    btnSix: TButton;
    btnMutex: TButton;
    btnAgain: TButton;
    btnDeadCall: TButton;
    btnDeadWait: TButton;
    btnAfterExit: TButton;
    btnMaybe: TButton;
    btnElse: TButton;
    srvData: TIdTCPServer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure btnCopyClick(Sender: TObject);
    procedure btnTwoClick(Sender: TObject);
    procedure btnThreadClick(Sender: TObject);
    procedure btnHandleClick(Sender: TObject);
    procedure btnParamClick(Sender: TObject);
    procedure btnConstClick(Sender: TObject);
    procedure btnDirectClick(Sender: TObject);
    procedure btnShortClick(Sender: TObject);
    procedure btnShortParamClick(Sender: TObject);
    procedure btnShortConstClick(Sender: TObject);
    procedure btnPollClick(Sender: TObject);
    procedure btnBackgroundClick(Sender: TObject);
    procedure btnPumpedClick(Sender: TObject);
    procedure btnAwareClick(Sender: TObject);
    procedure btnOtherClick(Sender: TObject);
    procedure btnDeepClick(Sender: TObject);
    procedure btnSixClick(Sender: TObject);
    procedure btnMutexClick(Sender: TObject);
    procedure btnAgainClick(Sender: TObject);
    procedure srvDataConnect(Sender: TObject);
    procedure btnDeadCallClick(Sender: TObject);
    procedure btnDeadWaitClick(Sender: TObject);
    procedure btnAfterExitClick(Sender: TObject);
    procedure btnMaybeClick(Sender: TObject);
    procedure btnElseClick(Sender: TObject);
  private
    FRuntime: TButton;
    FWorker: TThread;
    FHandle: NativeUInt;
    FMutex: NativeUInt;
    FBusy: Boolean;
    procedure RuntimeClick(Sender: TObject);
    procedure StopWorker;
    procedure Enter;
    procedure UseMutex;
    procedure StopRuntime;
  end;

  TdmWait = class(TDataModule)
    btnModule: TButton;
    procedure btnModuleClick(Sender: TObject);
  end;

implementation

procedure Retry;
begin
  Sleep(2000);
end;

procedure Pause;
begin
  Sleep(2000);
end;

procedure RetryTwice;
begin
  Pause;
  Pause;
end;

procedure PauseLonger;
begin
  Sleep(3000);
end;

procedure WaitHandle(AHandle: NativeUInt);
begin
  WaitForSingleObject(AHandle, INFINITE);
end;

procedure PollHandle(AHandle: NativeUInt);
begin
  WaitForSingleObject(AHandle, 0);
end;

procedure Delay(AMs: Integer);
begin
  Sleep(AMs);
end;

procedure ShortNap;
begin
  Sleep(10);
end;

procedure LongConst;
begin
  Sleep(LONG_WAIT);
end;

procedure ShortConst;
begin
  Sleep(SHORT_WAIT);
end;

procedure PumpedWait(var ABusy: Boolean);
begin
  while ABusy do
  begin
    Application.ProcessMessages;
    Sleep(100);
  end;
end;

procedure WaitOffTheMainThread;
begin
  if GetCurrentThreadId <> MainThreadID then Sleep(2000);
end;

procedure DeadWait;
begin
  if NEVER then Sleep(4000);
end;

procedure WaitAfterExit;
begin
  Exit;
  Sleep(4000);
end;

procedure WaitIf(AWanted: Boolean);
begin
  if AWanted and not NEVER then Sleep(4000);
end;

procedure WaitElse;
begin
  if NEVER then Exit else Sleep(4500);
end;

procedure Deep7;
begin
  Sleep(2000);
end;

procedure Deep6;
begin
  Deep7;
end;

procedure Deep5;
begin
  Deep6;
end;

procedure Deep4;
begin
  Deep5;
end;

procedure Deep3;
begin
  Deep4;
end;

procedure Deep2;
begin
  Deep3;
end;

procedure Deep1;
begin
  Deep2;
end;

procedure TLookalike.Sleep(AMs: Integer);
begin
end;

procedure Lookalike;
var
  L: TLookalike;
begin
  L:= TLookalike.Create;
  L.Sleep(5000);
  L.Free;
end;

procedure TfrmWait.StopWorker;
begin
  FWorker.WaitFor;
end;

procedure TfrmWait.Enter;
begin
  WaitForSingleObject(FHandle, INFINITE);
end;

procedure TfrmWait.UseMutex;
begin
  WaitForSingleObject(FMutex, 5000);
end;

procedure TfrmWait.StopRuntime;
begin
  FWorker.WaitFor;
end;

{ ---- reported ---- }

procedure TfrmWait.btnCopyClick(Sender: TObject);
begin
  Retry; // HIT
end;

procedure TfrmWait.btnTwoClick(Sender: TObject);
begin
  FBusy:= True;
  RetryTwice; // HIT
end;

procedure TfrmWait.btnThreadClick(Sender: TObject);
begin
  StopWorker; // HIT
end;

procedure TfrmWait.btnHandleClick(Sender: TObject);
begin
  WaitHandle(FHandle); // HIT
end;

procedure TfrmWait.btnParamClick(Sender: TObject);
begin
  Delay(10);
  Delay(500); // HIT
end;

procedure TfrmWait.btnConstClick(Sender: TObject);
begin
  LongConst; // HIT
end;

procedure TfrmWait.RuntimeClick(Sender: TObject);
begin
  PauseLonger; // HIT
end;

procedure TfrmWait.btnSixClick(Sender: TObject);
begin
  Deep2; // HIT
end;

procedure TfrmWait.btnMaybeClick(Sender: TObject);
begin
  WaitIf(FBusy); // HIT
end;

procedure TfrmWait.btnElseClick(Sender: TObject);
begin
  WaitElse; // HIT
end;

{ ---- silent ---- }

procedure TfrmWait.btnDeadCallClick(Sender: TObject);
begin
  if False then PauseLonger;
  if not NEVER then FBusy:= True else PauseLonger;
end;

procedure TfrmWait.btnDeadWaitClick(Sender: TObject);
begin
  DeadWait;
end;

procedure TfrmWait.btnAfterExitClick(Sender: TObject);
begin
  WaitAfterExit;
end;

procedure TfrmWait.FormCreate(Sender: TObject);
begin
  FRuntime:= TButton.Create;
  FRuntime.OnClick:= RuntimeClick;
end;

procedure TfrmWait.FormDestroy(Sender: TObject);
begin
  StopRuntime;
end;

procedure TfrmWait.btnDirectClick(Sender: TObject);
begin
  Sleep(2000);
end;

procedure TfrmWait.btnShortClick(Sender: TObject);
begin
  ShortNap;
end;

procedure TfrmWait.btnShortParamClick(Sender: TObject);
begin
  Delay(10);
end;

procedure TfrmWait.btnShortConstClick(Sender: TObject);
begin
  ShortConst;
end;

procedure TfrmWait.btnPollClick(Sender: TObject);
begin
  PollHandle(FHandle);
end;

procedure TfrmWait.btnBackgroundClick(Sender: TObject);
begin
  TThread.CreateAnonymousThread(
    procedure
    begin
      Retry;
    end).Start;
  TThread.CreateAnonymousThread(Retry).Start;
end;

procedure TfrmWait.btnPumpedClick(Sender: TObject);
begin
  PumpedWait(FBusy);
end;

procedure TfrmWait.btnAwareClick(Sender: TObject);
begin
  WaitOffTheMainThread;
end;

procedure TfrmWait.btnOtherClick(Sender: TObject);
begin
  Lookalike;
end;

procedure TfrmWait.btnDeepClick(Sender: TObject);
begin
  Deep1;
end;

procedure TfrmWait.btnMutexClick(Sender: TObject);
begin
  Enter;
  UseMutex;
end;

procedure TfrmWait.btnAgainClick(Sender: TObject);
begin
  btnCopyClick(Sender);
end;

procedure TfrmWait.srvDataConnect(Sender: TObject);
begin
  Retry;
end;

procedure TdmWait.btnModuleClick(Sender: TObject);
begin
  Retry;
end;

end.
