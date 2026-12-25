program StubViewHost;

{ A stand-in for drag-lint-view.exe (lane VIEWHOST) for the CHARTFRAME driver tests: it obeys the command line of
  CONTRACTS.md section 2 and the WM_COPYDATA messages of section 2.1, and draws nothing.

  * Flags --parent-hwnd, --parent-pid, --bundle (each once, any order); anything else exit 2; a missing bundle exit 2.
  * A bundle whose name contains "exit3" exits 3 at once (the "no WebView2 runtime" path).
  * A bundle whose name contains "exit4" docks, sends an "error" event and exits 4 (WebView2 installed, did not start).
  * Its window is created as a CHILD of --parent-hwnd.
  * Once its window exists it sends the host "attached" event to the parent. Every message is logged as
    "<kind> <json>"; each "navigate" is answered with one "open" event (file = that bundle, line = the navigate
    count) and one "recentre" event (butterfly, target Stub.Target<count>); "close" ends it with exit 0. Replies go
    with SendMessageTimeout, this window as wParam.
  * WM_SIZE is logged as "size W H"; the parent process is polled every second, exit 0 once it is gone.
  * Log: the file named by %DRAGLINT_STUB_VIEW_LOG%, one line per event, UTF-8. }

{$APPTYPE GUI}

uses
  Winapi.Windows
  , Winapi.Messages
  , System.SysUtils
  , System.IOUtils
  , System.JSON
  , System.Classes
  , DragLint.Plugin.ChartHost in '..\..\src\delphi-plugin\DragLint.Plugin.ChartHost.pas'
  , DragLint.Plugin.ThemeHook in '..\..\src\delphi-plugin\DragLint.Plugin.ThemeHook.pas'
  , DRagLint.Core.JobObject in '..\..\src\core\DRagLint.Core.JobObject.pas'
  ;

const
  CLASS_NAME = 'DragLintStubViewHost';
  WM_STUB_REPLY = WM_APP + 1;
  PARENT_POLL_TIMER = 1;
  PARENT_POLL_MS = 1000;
  SEND_TIMEOUT_MS = 2000;
  EXIT_USAGE = 2;
  EXIT_NO_WEBVIEW2 = 3;
  EXIT_WEBVIEW_FAILED = 4;
  LOG_TRIES = 40;
  STUB_W = 200;
  STUB_H = 100;
  LOG_RETRY_MS = 25;

var
  GLogPath: string;
  GParentWnd: HWND;
  GParentProc: THandle;
  GCount: Integer;
  GLastBundle: string;

procedure Log(const pLine: string);
begin
  if GLogPath = '' then Exit;
  for var Try_: Integer:= 1 to LOG_TRIES do  { the test may be reading the file right now }
    try
      TFile.AppendAllText(GLogPath, pLine + #13#10, TEncoding.UTF8);
      Exit;
    except
      on EInOutError do Sleep(LOG_RETRY_MS);
      on EFileStreamError do Sleep(LOG_RETRY_MS);
    end;
end;

procedure SendEvent(pSelf: HWND; const pJson: string);
var
  Bytes: TBytes;
  Cds: TCopyDataStruct;
  Res: DWORD_PTR;
begin
  Bytes:= TEncoding.UTF8.GetBytes(pJson);
  Cds.dwData:= VIEW_COPYDATA_ID;
  Cds.cbData:= Length(Bytes);
  Cds.lpData:= Pointer(Bytes);
  SendMessageTimeout(GParentWnd, WM_COPYDATA, WPARAM(pSelf), LPARAM(@Cds), SMTO_ABORTIFHUNG or SMTO_NORMAL,
    SEND_TIMEOUT_MS, @Res);
end;

procedure Reply(pSelf: HWND);
var
  E: TChartEvent;
begin
  E:= Default(TChartEvent);
  E.Kind:= cekOpen;
  E.FileName:= GLastBundle;
  E.Line:= GCount;
  SendEvent(pSelf, EncodeChartEvent(E));
  E:= Default(TChartEvent);
  E.Kind:= cekRecentre;
  E.Question:= 'butterfly';
  E.Target:= 'Stub.Target' + IntToStr(GCount);
  SendEvent(pSelf, EncodeChartEvent(E));
end;

function StubWndProc(pWnd: HWND; pMsg: UINT; pW: WPARAM; pL: LPARAM): LRESULT; stdcall;
var
  Cds: PCopyDataStruct;
  Text, Kind: string;
  Raw: TBytes;
  V: TJSONValue;
begin
  Result:= 0;
  case pMsg of
    WM_COPYDATA:
      begin
        Cds:= PCopyDataStruct(pL);
        if Cds.dwData <> VIEW_COPYDATA_ID then Exit(0);
        SetLength(Raw, Cds.cbData);
        if Cds.cbData > 0 then Move(Cds.lpData^, Raw[0], Cds.cbData);
        Text:= TEncoding.UTF8.GetString(Raw);
        V:= TJSONObject.ParseJSONValue(Text);
        try
          Kind:= if V is TJSONObject then TJSONObject(V).GetValue<string>('kind', '') else '';
          Log(Kind + ' ' + Text);
          if Kind = 'navigate' then
          begin
            Inc(GCount);
            GLastBundle:= TJSONObject(V).GetValue<string>('bundle', '');
            PostMessage(pWnd, WM_STUB_REPLY, 0, 0);
          end
          else if Kind = 'close' then PostQuitMessage(0);
        finally
          V.Free;
        end;
        Result:= 1;
      end;
    WM_STUB_REPLY:
      Reply(pWnd);
    WM_SIZE:
      Log(Format('size %d %d', [LoWord(pL), HiWord(pL)]));
    WM_TIMER:
      if (GParentProc <> 0) and (WaitForSingleObject(GParentProc, 0) = WAIT_OBJECT_0) then
      begin
        Log('parent gone');
        PostQuitMessage(0);
      end;
    WM_DESTROY:
      PostQuitMessage(0);
  else
    Result:= DefWindowProc(pWnd, pMsg, pW, pL);
  end;
end;

function ParseArgs(out pParent: HWND; out pPid: Cardinal; out pBundle: string): Boolean;
var
  I: Integer;
  Flag, Value: string;
  SeenHwnd, SeenPid, SeenBundle: Boolean;
  N: UInt64;
begin
  Result:= False;
  pParent:= 0;
  pPid:= 0;
  pBundle:= '';
  SeenHwnd:= False;
  SeenPid:= False;
  SeenBundle:= False;
  I:= 1;
  while I <= ParamCount do
  begin
    Flag:= ParamStr(I);
    if I = ParamCount then Exit;
    Value:= ParamStr(I + 1);
    Inc(I, 2);
    if SameText(Flag, '--parent-hwnd') and not SeenHwnd then
    begin
      if not TryStrToUInt64(Value, N) then Exit;
      pParent:= HWND(N);
      SeenHwnd:= True;
    end
    else if SameText(Flag, '--parent-pid') and not SeenPid then
    begin
      if not TryStrToUInt64(Value, N) then Exit;
      pPid:= Cardinal(N);
      SeenPid:= True;
    end
    else if SameText(Flag, '--bundle') and not SeenBundle then
    begin
      pBundle:= Value;
      SeenBundle:= True;
    end
    else Exit;
  end;
  Result:= SeenBundle and (TFile.Exists(pBundle) or TDirectory.Exists(pBundle));
end;

var
  WC: TWndClass;
  Wnd: HWND;
  Msg: TMsg;
  Pid: Cardinal;
  Bundle: string;
  Style: DWORD;
  Att: TChartEvent;
begin
  GLogPath:= GetEnvironmentVariable('DRAGLINT_STUB_VIEW_LOG');
  if not ParseArgs(GParentWnd, Pid, Bundle) then
  begin
    Log('usage');
    Halt(EXIT_USAGE);
  end;
  Log('start bundle=' + Bundle + ' parent=' + IntToStr(NativeUInt(GParentWnd)) + ' pid=' + IntToStr(Pid));
  if LowerCase(ExtractFileName(ExcludeTrailingPathDelimiter(Bundle))).Contains('exit3') then
  begin
    Log('no webview2');
    Halt(EXIT_NO_WEBVIEW2);
  end;
  if Pid <> 0 then GParentProc:= OpenProcess(SYNCHRONIZE, False, Pid);

  FillChar(WC, SizeOf(WC), 0);
  WC.lpfnWndProc:= @StubWndProc;
  WC.hInstance:= HInstance;
  WC.lpszClassName:= CLASS_NAME;
  WC.hbrBackground:= GetStockObject(WHITE_BRUSH);
  Winapi.Windows.RegisterClass(WC);
  Style:= if GParentWnd <> 0 then WS_CHILD or WS_VISIBLE else WS_OVERLAPPEDWINDOW or WS_VISIBLE;
  Wnd:= CreateWindowEx(0, CLASS_NAME, 'stub view host', Style, 0, 0, STUB_W, STUB_H, GParentWnd, 0, HInstance, nil);
  if Wnd = 0 then
  begin
    Log('create failed ' + IntToStr(GetLastError));
    Halt(EXIT_USAGE);
  end;
  SetTimer(Wnd, PARENT_POLL_TIMER, PARENT_POLL_MS, nil);
  if GParentWnd <> 0 then
  begin
    Att:= Default(TChartEvent);
    Att.Kind:= cekAttached;
    Att.Hwnd:= NativeUInt(Wnd);
    Att.Pid:= GetCurrentProcessId;
    SendEvent(Wnd, EncodeChartEvent(Att));
  end;
  if LowerCase(ExtractFileName(ExcludeTrailingPathDelimiter(Bundle))).Contains('exit4') then
  begin
    SendEvent(Wnd, '{"v":1,"kind":"host","event":"error","text":"stub: WebView2 did not start"}');
    Halt(EXIT_WEBVIEW_FAILED);
  end;
  while GetMessage(Msg, 0, 0, 0) do
  begin
    TranslateMessage(Msg);
    DispatchMessage(Msg);
  end;
  Log('exit');
end.
