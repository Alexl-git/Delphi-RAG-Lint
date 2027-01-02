unit uPump;

interface

uses
  Winapi.Windows, Winapi.Messages, System.Classes, Vcl.Forms, Vcl.ExtCtrls, uMsgs;

type
  { the window procedure names the messages itself }
  TPump = class
  private
    FWnd: HWND;
    procedure PumpProc(var Msg: TMessage);
    procedure Work;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Ask;
    procedure AskAlone;
  end;

  { the window procedure hands over to message methods }
  TRelay = class
  private
    FHandle: HWND;
    procedure RelayProc(var Msg: TMessage);
    procedure WMDone(var Msg: TMessage); message WM_DONE;
  public
    constructor Create;
    procedure Tell;
  end;

  { two windows in one field }
  TSwap = class
  private
    FWnd: HWND;
    procedure ProcA(var Msg: TMessage);
    procedure ProcB(var Msg: TMessage);
  public
    procedure Choose(AFirst: Boolean);
    procedure Tell;
  end;

  { the window comes from outside }
  TLost = class
  private
    FWnd: HWND;
  public
    constructor Create(AWnd: HWND);
    procedure Tell;
    procedure WMSize(var Msg: TMessage); message WM_SIZE;
    procedure WMAlone2(var Msg: TMessage); message WM_USER + 40;
  end;

procedure StartTick;
procedure StartTickNamed;

implementation

procedure RunWork;
begin
  Beep;
end;

procedure TickProc(AWnd: HWND; AMsg: UINT; AId: UINT_PTR; ATime: DWORD); stdcall;
begin
  RunWork;
end;

procedure StartTick;
begin
  SetTimer(0, 0, 250, @TickProc);
end;

procedure StartTickNamed;
begin
  SetTimer(0, 0, 250, TickProc);
end;

constructor TPump.Create;
begin
  inherited Create;
  FWnd:= AllocateHWnd(PumpProc);
end;

destructor TPump.Destroy;
begin
  DeallocateHWnd(FWnd);
  FWnd:= 0;
  inherited Destroy;
end;

procedure TPump.PumpProc(var Msg: TMessage);
begin
  if Msg.Msg = WM_TICK then Work
  else Msg.Result:= DefWindowProc(FWnd, Msg.Msg, Msg.WParam, Msg.LParam);
end;

procedure TPump.Work;
begin
  RunWork;
end;

procedure TPump.Ask;
begin
  PostMessage(FWnd, WM_TICK, 0, 0);
end;

procedure TPump.AskAlone;
begin
  PostMessage(FWnd, WM_ALONE, 0, 0);
end;

constructor TRelay.Create;
begin
  inherited Create;
  FHandle:= Classes.AllocateHWnd(RelayProc);
end;

procedure TRelay.RelayProc(var Msg: TMessage);
begin
  Dispatch(Msg);
end;

procedure TRelay.WMDone(var Msg: TMessage);
begin
  RunWork;
end;

procedure TRelay.Tell;
begin
  PostMessage(FHandle, WM_DONE, 0, 0);
end;

procedure TSwap.Choose(AFirst: Boolean);
begin
  if AFirst then FWnd:= AllocateHWnd(ProcA)
  else FWnd:= AllocateHWnd(ProcB);
end;

procedure TSwap.ProcA(var Msg: TMessage);
begin
  if Msg.Msg = WM_STOP then RunWork;
end;

procedure TSwap.ProcB(var Msg: TMessage);
begin
  if Msg.Msg = WM_STOP then Beep;
end;

procedure TSwap.Tell;
begin
  PostMessage(FWnd, WM_STOP, 0, 0);
end;

constructor TLost.Create(AWnd: HWND);
begin
  inherited Create;
  FWnd:= AWnd;
end;

procedure TLost.WMSize(var Msg: TMessage);
begin
end;

procedure TLost.WMAlone2(var Msg: TMessage);
begin
end;

procedure TLost.Tell;
begin
  PostMessage(FWnd, WM_DONE, 0, 0);
end;

end.
