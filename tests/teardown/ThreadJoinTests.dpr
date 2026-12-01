program ThreadJoinTests;

{ v1.62 SHUTDOWN-AV: contract of DRagLint.Core.ThreadJoin.JoinOrPin.
  Prints PASS/FAIL lines and 'RESULT pass=N fail=M'; exit code = fail count. }

{$APPTYPE CONSOLE}

uses
    Winapi.Windows
  , System.Classes
  , System.SysUtils
  , DRagLint.Core.ThreadJoin in '..\..\src\core\DRagLint.Core.ThreadJoin.pas'
  ;

const
  SHORT_JOIN_MS = 50;
  LONG_JOIN_MS  = 5000;
  GATE_WAIT_MS  = 10000;

type
  TGateThread = class(TThread)
    private
      FGate: THandle;
    protected
      procedure Execute; override;
    public
      constructor Create(AGate: THandle);
  end;

var
  Passed: Integer = 0;
  Failed: Integer = 0;

constructor TGateThread.Create(AGate: THandle);
begin
  FGate:= AGate;
  inherited Create(False);
end;

procedure TGateThread.Execute; // dl:ok exception-escapes-thread@70f9 -- test fixture thread: its body is one WaitForSingleObject, nothing to raise
begin
  WaitForSingleObject(FGate, GATE_WAIT_MS);
end;

procedure Check(const AName: string; AOk: Boolean; const ADetail: string = '');
begin
  if AOk then
  begin
    Inc(Passed);
    Writeln('PASS ', AName);
  end
  else
  begin
    Inc(Failed);
    Writeln('FAIL ', AName, ' ', ADetail);
  end;
end;

var
  Gate  : THandle;
  T     : TGateThread;
  Lines : TStringList;
  Joined: Boolean;
begin
  Lines:= TStringList.Create;
  try
    GThreadJoinTrace:= procedure(const AMsg: string) begin Lines.Add(AMsg); end;

    Check('nil thread joins', JoinOrPin(nil, SHORT_JOIN_MS, 'nil'));
    Check('fresh summary', ThreadJoinSummary = 'abandoned threads=0, module pinned=N', ThreadJoinSummary);

    { a thread that finishes inside the budget: joined, nothing counted }
    Gate:= CreateEvent(nil, True, True, nil);
    T:= TGateThread.Create(Gate);
    Joined:= JoinOrPin(T, LONG_JOIN_MS, 'quick');
    Check('finished thread joins', Joined);
    if Joined then T.Free;
    Check('join counts nothing', AbandonedThreadCount = 0);
    Check('join traces nothing', Lines.Count = 0, Lines.Text);
    CloseHandle(Gate);

    { a thread that outlives the budget: abandoned, counted, pinned, traced }
    Gate:= CreateEvent(nil, True, False, nil);
    T:= TGateThread.Create(Gate);
    Check('blocked thread is abandoned', not JoinOrPin(T, SHORT_JOIN_MS, 'stuck'));
    Check('abandon is counted', AbandonedThreadCount = 1, IntToStr(AbandonedThreadCount));
    Check('module is pinned', ModulePinned);
    Check('summary after abandon', ThreadJoinSummary = 'abandoned threads=1, module pinned=Y', ThreadJoinSummary);
    Check('abandon is traced once', (Lines.Count = 1) and Lines[0].StartsWith('stuck: thread TGateThread did not exit within 50 ms'),
      Lines.Text);
    Check('trace names the pin', (Lines.Count = 1) and Lines[0].Contains('module pinned=True'), Lines.Text);
    Check('PinModuleOf(code) succeeds', PinModuleOf(@Check));
    Check('PinModuleOf(nil) fails', not PinModuleOf(nil));
    SetEvent(Gate); { let the abandoned worker end before the process does } // dl:ok ignored-must-use-result@ef53 -- test harness: a failed console write / close at exit changes no assertion
    Sleep(SHORT_JOIN_MS);
    CloseHandle(Gate);
  finally
    GThreadJoinTrace:= nil;
    Lines.Free;
  end;
  Writeln(Format('RESULT pass=%d fail=%d', [Passed, Failed]));
  ExitCode:= Failed;
end.
