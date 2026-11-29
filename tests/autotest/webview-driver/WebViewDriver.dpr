program WebViewDriver;

{ G-77 S1 test driver (promoted from the 1.57 spike G77Spike.dpr): one WebView2 (TEdgeBrowser) in a plain
  Win64 form plays the viewer's HOST and runs a step file against a chart bundle, logging every bridge
  message, every intercepted draglint:// navigation and every finished navigation, with times.

  Usage: WebViewDriver.exe <steps.txt> <log.txt> <user-data-folder> [timeout-ms]
  Steps, one per line ('#' = comment):
    nav <url>          navigate; the next step waits for NavigationCompleted (a cancelled one is ignored)
    js <script>        ExecuteScript, fire-and-forget (spec 3.3 rule 1: never the callback overload)
    post <json>        PostWebMessageAsJson (host -> page)
    wait <ms>          pause
    size <w> <h>       set the form's client size (the WebView is alClient: resize with the host)
    quit               finish
  Log lines: <ms><TAB><KIND><TAB><text>, KIND in START CREATED NAVDONE NAVFAIL MSG INTERCEPT STEP FINISH.
  Exit code: 0 = the steps ran to quit, 1 = webview creation failed, 2 = timeout, 3 = bad arguments.
  WebView2Loader.dll (x64) must sit beside the exe (spec 3.3 rule 3); the battery runner copies it there. }

uses
  Winapi.Windows, Winapi.ActiveX, System.SysUtils, System.Classes, System.Diagnostics,
  Vcl.Forms, Vcl.Controls, Vcl.ExtCtrls, Vcl.Edge, Winapi.WebView2;

const
  EXIT_OK = 0;
  EXIT_CREATE_FAILED = 1;
  EXIT_TIMEOUT = 2;
  EXIT_BAD_ARGS = 3;
  TICK_MS = 20;
  DEFAULT_TIMEOUT_MS = 60000;
  START_WIDTH = 1200;
  START_HEIGHT = 800;
  START_LEFT = 40;
  START_TOP = 40;
  ARG_STEPS = 1;
  ARG_LOG = 2;
  ARG_UDF = 3;
  ARG_TIMEOUT = 4;
  TAB = #9;

type
  TDriver = class(TForm)
  strict private
    FWeb: TEdgeBrowser;
    FTimer: TTimer;
    FSw: TStopwatch;
    FLog: TStringList;
    FSteps: TStringList;
    FLogPath: string;
    FStep: Integer;
    FWaitUntil: Int64;
    FWaitNav: Boolean;
    FReady: Boolean;
    FTimeoutMs: Int64;
    procedure Log(const pKind, pText: string);
    procedure Finish(pCode: Integer; const pWhy: string);
    procedure Created(Sender: TCustomEdgeBrowser; AResult: HResult);
    procedure NavStart(Sender: TCustomEdgeBrowser; pArgs: TNavigationStartingEventArgs);
    procedure NavDone(Sender: TCustomEdgeBrowser; pIsSuccess: Boolean; pWebErrorStatus: COREWEBVIEW2_WEB_ERROR_STATUS);
    procedure Msg(Sender: TCustomEdgeBrowser; pArgs: TWebMessageReceivedEventArgs);
    procedure Tick(Sender: TObject);
    procedure RunStep(const pLine: string);
  public
    constructor CreateDriver(const pSteps, pLog, pUdf: string; pTimeoutMs: Int64);
    destructor Destroy; override;
  end;

var
  GExit: Integer = EXIT_OK;

constructor TDriver.CreateDriver(const pSteps, pLog, pUdf: string; pTimeoutMs: Int64);
begin
  CreateNew(nil);
  FSw:= TStopwatch.StartNew;
  FLog:= TStringList.Create;
  FSteps:= TStringList.Create;
  FSteps.LoadFromFile(pSteps, TEncoding.UTF8);
  FLogPath:= pLog;
  FTimeoutMs:= pTimeoutMs;
  Caption:= 'drag-lint WebViewDriver (G-77 S1 test host)';
  SetBounds(START_LEFT, START_TOP, START_WIDTH, START_HEIGHT);
  ClientWidth:= START_WIDTH;
  ClientHeight:= START_HEIGHT;
  FWeb:= TEdgeBrowser.Create(Self);
  FWeb.Parent:= Self;
  FWeb.Align:= alClient;
  FWeb.UserDataFolder:= pUdf;
  FWeb.OnCreateWebViewCompleted:= Created;
  FWeb.OnNavigationStarting:= NavStart;
  FWeb.OnNavigationCompleted:= NavDone;
  FWeb.OnWebMessageReceived:= Msg;
  FTimer:= TTimer.Create(Self);
  FTimer.Interval:= TICK_MS;
  FTimer.Enabled:= False;
  FTimer.OnTimer:= Tick;
  Log('START', 'pid=' + IntToStr(GetCurrentProcessId));
  Visible:= True;
  FWeb.CreateWebView;
end;

destructor TDriver.Destroy;
begin
  FLog.Free;
  FSteps.Free;
  inherited Destroy;
end;

procedure TDriver.Log(const pKind, pText: string);
begin
  FLog.Add(IntToStr(FSw.ElapsedMilliseconds) + TAB + pKind + TAB + pText);
  FLog.SaveToFile(FLogPath, TEncoding.UTF8);
end;

procedure TDriver.Finish(pCode: Integer; const pWhy: string);
begin
  FTimer.Enabled:= False;
  GExit:= pCode;
  Log('FINISH', pWhy);
  Application.Terminate;
end;

procedure TDriver.Created(Sender: TCustomEdgeBrowser; AResult: HResult);
begin
  Log('CREATED', Format('hr=0x%x', [AResult]));
  if AResult < 0 then
  begin
    Finish(EXIT_CREATE_FAILED, 'webview creation failed');
    Exit;
  end;
  FReady:= True;
  FTimer.Enabled:= True;
end;

{ the host safety net of spec 3.2: a draglint: navigation is cancelled and logged, so an OLD bundle shows it }
procedure TDriver.NavStart(Sender: TCustomEdgeBrowser; pArgs: TNavigationStartingEventArgs);
var
  P: PWideChar;
begin
  pArgs.ArgsInterface.Get_uri(P);
  var U: string:= P;
  CoTaskMemFree(P);
  if U.StartsWith('draglint:', True) then
  begin
    pArgs.ArgsInterface.Set_Cancel(1);
    Log('INTERCEPT', U);
  end;
end;

procedure TDriver.NavDone(Sender: TCustomEdgeBrowser; pIsSuccess: Boolean; pWebErrorStatus: COREWEBVIEW2_WEB_ERROR_STATUS);
begin
  { spec 3.3 rule 2: a cancelled navigation still completes, unsuccessfully: not the one a step waits for }
  if not pIsSuccess then
  begin
    Log('NAVFAIL', IntToStr(Ord(pWebErrorStatus)));
    Exit;
  end;
  Log('NAVDONE', FWeb.LocationURL);
  FWaitNav:= False;
end;

procedure TDriver.Msg(Sender: TCustomEdgeBrowser; pArgs: TWebMessageReceivedEventArgs);
var
  P: PWideChar;
begin
  pArgs.ArgsInterface.Get_webMessageAsJson(P);
  var J: string:= P;
  CoTaskMemFree(P);
  Log('MSG', J);
end;

procedure TDriver.RunStep(const pLine: string);
begin
  var Verb:= pLine;
  var Rest:= '';
  var Sp:= Pos(' ', pLine);
  if Sp > 0 then
  begin
    Verb:= Copy(pLine, 1, Sp - 1);
    Rest:= Copy(pLine, Sp + 1, MaxInt);
  end;
  Log('STEP', pLine);
  if SameText(Verb, 'nav') then
  begin
    FWaitNav:= True;
    FWeb.Navigate(Rest);
  end
  else if SameText(Verb, 'js') then
    FWeb.ExecuteScript(Rest)
  else if SameText(Verb, 'post') then
    FWeb.DefaultInterface.PostWebMessageAsJson(PWideChar(Rest))
  else if SameText(Verb, 'wait') then
    FWaitUntil:= FSw.ElapsedMilliseconds + StrToInt64Def(Rest, 0)
  else if SameText(Verb, 'size') then
  begin
    var Parts:= Rest.Split([' ']);
    ClientWidth:= StrToInt(Parts[0]);
    ClientHeight:= StrToInt(Parts[1]);
  end
  else if SameText(Verb, 'quit') then
    Finish(EXIT_OK, 'OK')
  else
    Log('STEP', 'unknown verb ignored: ' + Verb);
end;

procedure TDriver.Tick(Sender: TObject);
begin
  if FSw.ElapsedMilliseconds > FTimeoutMs then
  begin
    Finish(EXIT_TIMEOUT, 'TIMEOUT at step ' + IntToStr(FStep));
    Exit;
  end;
  if not FReady or FWaitNav or (FSw.ElapsedMilliseconds < FWaitUntil) then
    Exit;
  while FStep < FSteps.Count do
  begin
    var S:= FSteps[FStep].Trim;
    Inc(FStep);
    if (S = '') or S.StartsWith('#') then
      Continue;
    RunStep(S);
    Exit;
  end;
  Finish(EXIT_OK, 'steps ended without quit');
end;

begin
  if ParamCount < ARG_UDF then
    Halt(EXIT_BAD_ARGS);
  Application.Initialize;
  Application.ShowMainForm:= False;
  var D:= TDriver.CreateDriver(ParamStr(ARG_STEPS), ParamStr(ARG_LOG), ParamStr(ARG_UDF),
    StrToInt64Def(ParamStr(ARG_TIMEOUT), DEFAULT_TIMEOUT_MS));
  try
    while not Application.Terminated do
      Application.HandleMessage;
  finally
    D.Free;
  end;
  Halt(GExit);
end.
