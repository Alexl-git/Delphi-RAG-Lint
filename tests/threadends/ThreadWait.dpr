program ThreadWait;

{ 2.16 THREADS316: WaitForThread of DRagLint.Core.ThreadEnd on the main thread. One line per case, "name=ok" or what was wrong.
  Run by DLT.V316threads.Ends (category v316threads). }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  DRagLint.Core.ThreadEnd in '..\..\src\core\DRagLint.Core.ThreadEnd.pas';

const
  LONG_MS  = 10000;
  SHORT_MS = 300;
  ANSWER   = 42;
  STEPS    = 50;

var
  GRan   : Integer;
  GWindow: HWND;

procedure Say(const AName: string; AOk: Boolean; const AWhy: string);
begin
  Writeln(AName + '=' + (if AOk then 'ok' else AWhy));
end;

{ A thread that does AWork, started; it does not free itself. }
function Begun(const AWork: TProc): TThread;
begin
  Result:= TThread.CreateAnonymousThread(AWork);
  Result.FreeOnTerminate:= False;
  Result.Start;
end;

procedure RunCase(const AName: string; ALimitMs: Cardinal; AEnds: Boolean; ARuns: Integer; const AWork: TProc);
begin
  GRan:= 0;
  var T: TThread:= Begun(AWork);
  var Start: UInt64:= GetTickCount64;
  var Ended: Boolean:= WaitForThread(T.Handle, ALimitMs);
  var Ms: UInt64:= GetTickCount64 - Start;
  Say(AName, (Ended = AEnds) and (GRan = ARuns) and (AEnds or (Ms < LONG_MS)), Format('ended %s, ran %d, %d ms', [BoolToStr(Ended, True), GRan, Ms]));
  T.Free;
end;

function WindowProc(AWnd: HWND; AMsg: UINT; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;
begin
  if AMsg = WM_USER then
  begin
    Inc(GRan);
    Exit(ANSWER);
  end;
  Result:= DefWindowProc(AWnd, AMsg, AWParam, ALParam);
end;

begin
  GWindow:= CreateWindow('STATIC', 'wait', 0, 0, 0, 0, 0, 0, 0, HInstance, nil);
  SetWindowLongPtr(GWindow, GWLP_WNDPROC, NativeInt(@WindowProc));
  RunCase('plain', LONG_MS, True, 0, procedure begin Sleep(SHORT_MS); end);
  RunCase('synchronize', LONG_MS, True, STEPS,
    procedure
    begin
      for var I: Integer:= 1 to STEPS do TThread.Synchronize(nil, procedure begin Inc(GRan); end);
    end);
  RunCase('sendmessage', LONG_MS, True, STEPS,
    procedure
    begin
      for var I: Integer:= 1 to STEPS do
        if SendMessage(GWindow, WM_USER, 0, 0) <> ANSWER then Exit;
    end);
  { the limit holds although work keeps coming }
  var Stop: Boolean:= False;
  var Busy: TThread:= Begun(procedure begin while not Stop do TThread.Synchronize(nil, procedure begin Sleep(1); end); end);
  var Start: UInt64:= GetTickCount64;
  var Ended: Boolean:= WaitForThread(Busy.Handle, SHORT_MS);
  var Ms: UInt64:= GetTickCount64 - Start;
  Say('limit', not Ended and (Ms >= SHORT_MS) and (Ms < LONG_MS), Format('ended %s, %d ms', [BoolToStr(Ended, True), Ms]));
  Stop:= True;
  Busy.Free;
  Say('left', not AnyThreadLeft, 'a wait alone says that a thread was left');
  DestroyWindow(GWindow);
end.
