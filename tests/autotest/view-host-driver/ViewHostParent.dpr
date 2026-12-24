program ViewHostParent;

{ v160 VIEWHOST test driver: plays the IDE side of drag-lint-view.exe. A Win64 VCL form whose client panel
  stands in for the plugin's chart frame; it launches the host with --parent-hwnd <panel> --parent-pid <own
  pid> --bundle <path>, logs every bridge message the host sends to the panel (WM_COPYDATA, see
  src\tools\view-host\DRagLint.ViewHost.Bridge.pas) and runs a step file.

  Usage: ViewHostParent.exe <steps.txt> <log.txt> [timeout-ms]
  Steps, one per line ('#' = comment):
    launch <host.exe> <bundle> [nopid]   start the host docked into the panel (nopid = no --parent-pid)
    expect <ms> <text>       wait up to <ms> for a bridge message, received after the last match, holding <text>
    send <json>              WM_COPYDATA <json> to the host window (the wParam of its first message)
    sendforeign <json>       the same, but from the FORM window (wParam = not the --parent-hwnd window)
    onattach <json>          arm: send <json> from inside the handler of the host's FIRST message (its
                             "attached", sent from its constructor), i.e. before the WebView2 exists
    embed                    log GetParent(host window) and the host / panel client sizes
    resize <w> <h>           set the form's client size (the panel is alClient, so the panel follows)
    wait <ms>                pause
    die                      ExitProcess(0) at once, telling the host nothing (the IDE crashing / closing)
    quit                     finish normally
  Log lines: <ms><TAB><KIND><TAB><text>, KIND in START HOSTPID MSG EXPECT EMBED STEP FINISH.
  EXPECT text = 'ok <message>' or 'timeout <text>'. EMBED text = 'parent=<0|1> host=<w>x<h> panel=<w>x<h>'.
  Exit code: 0 = ran to quit, 2 = timeout, 3 = bad arguments, 4 = launch failed. }

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Diagnostics,
  Vcl.Forms, Vcl.Controls, Vcl.ExtCtrls;

const
  EXIT_OK = 0;
  EXIT_TIMEOUT = 2;
  EXIT_BAD_ARGS = 3;
  EXIT_LAUNCH_FAILED = 4;
  TICK_MS = 20;
  DEFAULT_TIMEOUT_MS = 60000;
  START_WIDTH = 1000;
  START_HEIGHT = 700;
  START_LEFT = 60;
  START_TOP = 60;
  ARG_STEPS = 1;
  ARG_LOG = 2;
  ARG_TIMEOUT = 3;
  TAB = #9;
  VIEW_COPYDATA_ID = $31564C44;
  SEND_TIMEOUT_MS = 5000;

type
  TDockPanel = class(TPanel)
  public
    OnBridge: TProc<HWND, string>;
    procedure WMCopyData(var pMsg: TWMCopyData); message WM_COPYDATA;
  end;

  TParentForm = class(TForm)
  strict private
    FPanel: TDockPanel;
    FTimer: TTimer;
    FSw: TStopwatch;
    FSteps, FMsgs: TStringList;
    { open for the whole run and readable by the test, which polls it: a file rewritten per line made one of the two fail now and then }
    FLog: TFileStream;
    FStep, FCursor: Integer;
    FWaitUntil, FExpectUntil, FTimeoutMs: Int64;
    FExpectText: string;
    FHost: HWND;
    FOnAttach: string;
    procedure Log(const pKind, pText: string);
    procedure Finish(pCode: Integer; const pWhy: string);
    procedure Bridge(pFrom: HWND; pJson: string);
    procedure Tick(Sender: TObject);
    procedure RunStep(const pLine: string);
    function TryExpect: Boolean;
    procedure Launch(const pRest: string);
    procedure SendJson(const pJson: string; pFrom: HWND = 0);
    procedure LogEmbed;
  public
    constructor CreateParent(const pSteps, pLog: string; pTimeoutMs: Int64);
    destructor Destroy; override;
  end;

var
  GExit: Integer = EXIT_OK;

procedure TDockPanel.WMCopyData(var pMsg: TWMCopyData);
var
  B: TBytes;
begin
  if (pMsg.CopyDataStruct = nil) or (pMsg.CopyDataStruct^.dwData <> VIEW_COPYDATA_ID) then
  begin
    inherited;
    Exit;
  end;
  SetLength(B, pMsg.CopyDataStruct^.cbData);
  if Length(B) > 0 then
    Move(pMsg.CopyDataStruct^.lpData^, B[0], Length(B));
  if Assigned(OnBridge) then
    OnBridge(HWND(pMsg.From), TEncoding.UTF8.GetString(B));
  pMsg.Result := 1;
end;

constructor TParentForm.CreateParent(const pSteps, pLog: string; pTimeoutMs: Int64);
begin
  CreateNew(nil);
  FSw := TStopwatch.StartNew;
  FLog := TFileStream.Create(pLog, fmCreate or fmShareDenyWrite);
  FMsgs := TStringList.Create;
  FSteps := TStringList.Create;
  FSteps.LoadFromFile(pSteps, TEncoding.UTF8);
  FTimeoutMs := pTimeoutMs;
  Caption := 'drag-lint ViewHostParent (v160 IDE stand-in)';
  SetBounds(START_LEFT, START_TOP, START_WIDTH, START_HEIGHT);
  ClientWidth := START_WIDTH;
  ClientHeight := START_HEIGHT;
  FPanel := TDockPanel.Create(Self);
  FPanel.Parent := Self;
  FPanel.Align := alClient;
  FPanel.BevelOuter := bvNone;
  FPanel.OnBridge := Bridge;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := TICK_MS;
  FTimer.OnTimer := Tick;
  Log('START', 'pid=' + IntToStr(GetCurrentProcessId) + ' panel=' + UIntToStr(NativeUInt(FPanel.Handle)));
  Visible := True;
  FTimer.Enabled := True;
end;

destructor TParentForm.Destroy;
begin
  FLog.Free;
  FMsgs.Free;
  FSteps.Free;
  inherited Destroy;
end;

procedure TParentForm.Log(const pKind, pText: string);
begin
  var Line: TBytes := TEncoding.UTF8.GetBytes(IntToStr(FSw.ElapsedMilliseconds) + TAB + pKind + TAB + pText + sLineBreak);
  FLog.WriteBuffer(Line, Length(Line));
end;

procedure TParentForm.Finish(pCode: Integer; const pWhy: string);
begin
  FTimer.Enabled := False;
  GExit := pCode;
  Log('FINISH', pWhy);
  Application.Terminate;
end;

procedure TParentForm.Bridge(pFrom: HWND; pJson: string);
begin
  FMsgs.Add(pJson);
  Log('MSG', pJson);
  if FHost = 0 then
  begin
    FHost := pFrom;
    if FOnAttach <> '' then  { nested: the host is still blocked in its SendMessage }
      SendJson(FOnAttach);
  end;
end;

procedure TParentForm.Launch(const pRest: string);
var
  SI: TStartupInfo;
  PI: TProcessInformation;
begin
  var Parts := pRest.Split([' '], '"', '"');
  if Length(Parts) < 2 then
  begin
    Finish(EXIT_BAD_ARGS, 'launch needs <host.exe> <bundle>');
    Exit;
  end;
  var Exe := Parts[0].DeQuotedString('"');
  var Bundle := Parts[1].DeQuotedString('"');
  var Cmd := Format('"%s" --parent-hwnd %u --bundle "%s"', [Exe, NativeUInt(FPanel.Handle), Bundle]);
  if not ((Length(Parts) > 2) and SameText(Parts[2], 'nopid')) then
    Cmd := Cmd + ' --parent-pid ' + IntToStr(GetCurrentProcessId);
  UniqueString(Cmd);
  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  if not CreateProcess(nil, PChar(Cmd), nil, nil, False, 0, nil, nil, SI, PI) then
  begin
    Finish(EXIT_LAUNCH_FAILED, 'CreateProcess failed: ' + SysErrorMessage(GetLastError));
    Exit;
  end;
  CloseHandle(PI.hThread);
  CloseHandle(PI.hProcess);
  Log('HOSTPID', IntToStr(PI.dwProcessId));
end;

procedure TParentForm.SendJson(const pJson: string; pFrom: HWND);
var
  Cds: TCopyDataStruct;
  Answer: DWORD_PTR;
begin
  var Bytes := TEncoding.UTF8.GetBytes(pJson);
  Cds.dwData := VIEW_COPYDATA_ID;
  Cds.cbData := Length(Bytes);
  Cds.lpData := Pointer(Bytes);
  Answer := 0;
  if pFrom = 0 then
    pFrom := FPanel.Handle;
  if (FHost = 0) or (SendMessageTimeout(FHost, WM_COPYDATA, WPARAM(pFrom), LPARAM(@Cds),
    SMTO_ABORTIFHUNG, SEND_TIMEOUT_MS, @Answer) = 0) or (Answer = 0) then
    Log('STEP', 'send not taken: ' + pJson);
end;

procedure TParentForm.LogEmbed;
var
  RH, RP: TRect;
begin
  Winapi.Windows.GetClientRect(FPanel.Handle, RP);
  if FHost <> 0 then
    Winapi.Windows.GetWindowRect(FHost, RH)
  else
    RH := TRect.Empty;
  Log('EMBED', Format('parent=%d host=%dx%d panel=%dx%d',
    [Ord((FHost <> 0) and (Winapi.Windows.GetParent(FHost) = FPanel.Handle)), RH.Width, RH.Height,
     RP.Width, RP.Height]));
end;

function TParentForm.TryExpect: Boolean;
begin
  for var I := FCursor to FMsgs.Count - 1 do
    if FMsgs[I].Contains(FExpectText) then
    begin
      FCursor := I + 1;
      Log('EXPECT', 'ok ' + FMsgs[I]);
      Exit(True);
    end;
  Result := False;
end;

procedure TParentForm.RunStep(const pLine: string);
begin
  var Verb := pLine;
  var Rest := '';
  var Sp := Pos(' ', pLine);
  if Sp > 0 then
  begin
    Verb := Copy(pLine, 1, Sp - 1);
    Rest := Copy(pLine, Sp + 1, MaxInt);
  end;
  Log('STEP', pLine);
  if SameText(Verb, 'launch') then
    Launch(Rest)
  else if SameText(Verb, 'expect') then
  begin
    Sp := Pos(' ', Rest);
    FExpectUntil := FSw.ElapsedMilliseconds + StrToInt64Def(Copy(Rest, 1, Sp - 1), 0);
    FExpectText := Copy(Rest, Sp + 1, MaxInt);
  end
  else if SameText(Verb, 'send') then
    SendJson(Rest)
  else if SameText(Verb, 'sendforeign') then
    SendJson(Rest, Handle)
  else if SameText(Verb, 'onattach') then
    FOnAttach := Rest
  else if SameText(Verb, 'embed') then
    LogEmbed
  else if SameText(Verb, 'resize') then
  begin
    var Parts := Rest.Split([' ']);
    ClientWidth := StrToInt(Parts[0]);
    ClientHeight := StrToInt(Parts[1]);
  end
  else if SameText(Verb, 'wait') then
    FWaitUntil := FSw.ElapsedMilliseconds + StrToInt64Def(Rest, 0)
  else if SameText(Verb, 'die') then
  begin
    Log('FINISH', 'die');
    ExitProcess(EXIT_OK);
  end
  else if SameText(Verb, 'quit') then
    Finish(EXIT_OK, 'OK')
  else
    Log('STEP', 'unknown verb ignored: ' + Verb);
end;

procedure TParentForm.Tick(Sender: TObject);
begin
  if FSw.ElapsedMilliseconds > FTimeoutMs then
  begin
    Finish(EXIT_TIMEOUT, 'TIMEOUT at step ' + IntToStr(FStep));
    Exit;
  end;
  if FExpectText <> '' then
  begin
    if TryExpect then
      FExpectText := ''
    else if FSw.ElapsedMilliseconds > FExpectUntil then
    begin
      Log('EXPECT', 'timeout ' + FExpectText);
      FExpectText := '';
    end
    else
      Exit;
  end;
  if FSw.ElapsedMilliseconds < FWaitUntil then
    Exit;
  while FStep < FSteps.Count do
  begin
    var S := FSteps[FStep].Trim;
    Inc(FStep);
    if (S = '') or S.StartsWith('#') then
      Continue;
    RunStep(S);
    Exit;
  end;
  Finish(EXIT_OK, 'steps ended without quit');
end;

begin
  if ParamCount < ARG_LOG then
    Halt(EXIT_BAD_ARGS);
  Application.Initialize;
  Application.ShowMainForm := False;
  var F := TParentForm.CreateParent(ParamStr(ARG_STEPS), ParamStr(ARG_LOG),
    StrToInt64Def(ParamStr(ARG_TIMEOUT), DEFAULT_TIMEOUT_MS));
  try
    while not Application.Terminated do
      Application.HandleMessage;
  finally
    F.Free;
  end;
  Halt(GExit);
end.
