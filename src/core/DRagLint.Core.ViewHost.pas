unit DRagLint.Core.ViewHost;

{ G-78 (plan S2, 1.59): the contract between the IDE plugin's "drag-lint Chart" panel and the
  chart viewer host drag-lint-view.exe (Win64, WebView2), and every IDE-free decision either side
  makes. No VCL, no WebView2, no ToolsAPI: both projects and tests\viewhost use it.

  WIRE CONTRACT.
    * Launch : drag-lint-view.exe --parent-hwnd <h> --parent-pid <pid> [--bundle <dir>] [--title <t>]
               [--engine <drag-lint.exe>] [--db <file.sqlite>]... [--udf <dir>] [--open-pipe <name>]
               [--log <file>] [--steps <file>]
    * Plugin -> host: WM_COPYDATA, dwData = CD_VIEW_OPEN_BUNDLE, payload = EncodeTabPayload (UTF-16,
      no NUL): one more tab (or the tab already showing that bundle is activated).
    * Host -> IDE: the existing open-source pipe (DragLint.Plugin.OpenSourceServer): one
      OpenSourceFrame per connection.
    * Recentre: the host runs <engine> RecentreArgs and opens the bundle it wrote in the same tab
      (a navigation, so back / forward are the WebView2 history of that tab). }

interface

const
  /// <summary>File name of the viewer host beside the plugin BPL or the engine.</summary>
  VIEW_HOST_EXE = 'drag-lint-view.exe';
  /// <summary>WM_COPYDATA dwData of "open this bundle as a tab" (plugin -> host).</summary>
  CD_VIEW_OPEN_BUNDLE = $DA61C159;
  /// <summary>Environment switch: any non-empty value but '0' forces the no-WebView2 fallback.</summary>
  ENV_VIEW_NO_WEBVIEW2 = 'DRAGLINT_VIEW_NO_WEBVIEW2';
  /// <summary>Environment switch (tests): the fallback logs the page it would open and opens no browser.</summary>
  ENV_VIEW_NO_SHELL = 'DRAGLINT_VIEW_NO_SHELL';
  /// <summary>The plugin's open-source pipe (must match DragLint.Plugin.OpenSourceServer).</summary>
  OPEN_SOURCE_PIPE = '\\.\pipe\drag-lint-open-source';
  /// <summary>The Microsoft loader the host needs beside its exe (spec 3.3 rule 3).</summary>
  WEBVIEW2_LOADER_DLL = 'WebView2Loader.dll';
  /// <summary>Most tabs one host keeps; opening one more closes the oldest.</summary>
  MAX_VIEW_TABS = 12;

type
  /// <summary>The parsed command line of drag-lint-view.exe.</summary>
  TViewArgs = record
    /// <summary>Window to embed into (0 = a normal top-level window).</summary>
    ParentHwnd: NativeUInt;
    /// <summary>Process whose exit ends the host (0 = none).</summary>
    ParentPid: Cardinal;
    /// <summary>First bundle folder (or index.html) to open as a tab; '' = start empty.</summary>
    Bundle: string;
    /// <summary>Tab title of Bundle; '' = the folder name.</summary>
    Title: string;
    /// <summary>drag-lint.exe that answers a recentre; '' = recentre is refused with a note.</summary>
    Engine: string;
    /// <summary>The panel's index databases, passed to every recentre.</summary>
    Dbs: TArray<string>;
    /// <summary>WebView2 user data folder; '' = DefaultUserDataFolder.</summary>
    UserDataFolder: string;
    /// <summary>Pipe the open message goes to; '' = OPEN_SOURCE_PIPE.</summary>
    OpenPipe: string;
    /// <summary>Event log file (tests and diagnosis); '' = no log.</summary>
    Log: string;
    /// <summary>Step file run against the active tab (tests); '' = interactive.</summary>
    Steps: string;
    /// <summary>'' when the line parsed; else what was wrong (the host exits 3).</summary>
    Error: string;
  end;

/// <summary>Parses the host command line (the arguments after the exe name).</summary>
/// <param name="pArgs">The arguments, in order.</param>
/// <returns>The parsed arguments; Error is non-empty for an unknown flag, a flag missing its value
/// or a non-numeric --parent-hwnd / --parent-pid.</returns>
function ParseViewArgs(const pArgs: TArray<string>): TViewArgs;

/// <summary>The WM_COPYDATA payload of one tab: bundle, TAB, title.</summary>
/// <param name="pBundle">Bundle folder or index.html; must not contain a TAB.</param>
/// <param name="pTitle">Tab title; TABs and line breaks become spaces.</param>
/// <returns>The payload; '' when pBundle is empty or holds a TAB.</returns>
function EncodeTabPayload(const pBundle, pTitle: string): string;

/// <summary>Reads a payload written by EncodeTabPayload.</summary>
/// <param name="pPayload">The received text.</param>
/// <param name="pBundle">The bundle; '' when the payload is unusable.</param>
/// <param name="pTitle">The title ('' when none was sent).</param>
/// <returns>True when a bundle was read.</returns>
function DecodeTabPayload(const pPayload: string; out pBundle, pTitle: string): Boolean;

/// <summary>One open-source pipe message: file, TAB, line, LF (OpenSourceServer wire contract).</summary>
/// <param name="pFile">Absolute source path; must not contain TAB or a line break.</param>
/// <param name="pLine">1-based line.</param>
/// <returns>The frame; '' when the file is empty, holds TAB / CR / LF, or the line is below 1.</returns>
function OpenSourceFrame(const pFile: string; pLine: Integer): string;

/// <summary>The chart page of a bundle.</summary>
/// <param name="pDirOrFile">An index.html, a bundle folder, or an --out-root folder holding one
/// bundle folder per question.</param>
/// <returns>The index.html path: the file itself, the folder's own index.html, else the newest
/// index.html one level down; '' when there is none.</returns>
function FindBundlePage(const pDirOrFile: string): string;

/// <summary>True for a question id a page may ask the host to run: lower-case letters, digits and '-'.</summary>
/// <param name="pQuestion">The id from the page's recentre message.</param>
/// <returns>True when the id is well formed (the engine still decides whether it exists).</returns>
function IsRecentreQuestion(const pQuestion: string): Boolean;

/// <summary>The engine arguments of a recentre: ask, question, --target, every --db, --plain, --out-root.</summary>
/// <param name="pQuestion">Question id; checked by IsRecentreQuestion.</param>
/// <param name="pTarget">Qualified name; must not be empty or hold a control character.</param>
/// <param name="pDbs">The panel's databases (each becomes --db).</param>
/// <param name="pOutRoot">Folder the new bundle is written under.</param>
/// <returns>The argument list; empty when the question or target is refused.</returns>
function RecentreArgs(const pQuestion, pTarget: string; const pDbs: TArray<string>;
  const pOutRoot: string): TArray<string>;

/// <summary>Quotes one argument for CreateProcess (MSVC argv rules: backslashes before a quote doubled).</summary>
/// <param name="pValue">The raw argument.</param>
/// <returns>The value unchanged when it needs no quotes, else the quoted form.</returns>
function QuoteViewArg(const pValue: string): string;

/// <summary>A full CreateProcess command line: the exe and every argument, each through QuoteViewArg.</summary>
/// <param name="pExe">The program.</param>
/// <param name="pArgs">Its arguments.</param>
/// <returns>The command line.</returns>
function JoinCmdLine(const pExe: string; const pArgs: TArray<string>): string;

/// <summary>The plugin's command line for the host docked into a panel.</summary>
/// <param name="pExe">drag-lint-view.exe.</param>
/// <param name="pParentHwnd">The panel frame's window.</param>
/// <param name="pParentPid">The IDE's process id.</param>
/// <param name="pEngine">drag-lint.exe for recentre ('' = none).</param>
/// <param name="pDbs">The active index databases.</param>
/// <returns>The command line.</returns>
function BuildHostCmdLine(const pExe: string; pParentHwnd: NativeUInt; pParentPid: Cardinal;
  const pEngine: string; const pDbs: TArray<string>): string;

/// <summary>Why the host must use the default browser instead of WebView2.</summary>
/// <param name="pEnvNoWebView2">Value of ENV_VIEW_NO_WEBVIEW2.</param>
/// <param name="pLoaderExists">Whether WebView2Loader.dll sits beside the host exe.</param>
/// <param name="pRuntimeVersion">The installed runtime version the loader reported ('' = none).</param>
/// <returns>'' = use WebView2; else the reason shown in the panel.</returns>
function FallbackReason(const pEnvNoWebView2: string; pLoaderExists: Boolean;
  const pRuntimeVersion: string): string;

/// <summary>The host's WebView2 user data folder (spec 3.3 rule 4: never beside the exe).</summary>
/// <param name="pLocalAppData">%LOCALAPPDATA%.</param>
/// <returns>LOCALAPPDATA\drag-lint\view-host\WebView2.</returns>
function DefaultUserDataFolder(const pLocalAppData: string): string;

/// <summary>A fresh folder for the bundles of one ask run from the plugin or one recentre.</summary>
/// <param name="pLocalAppData">%LOCALAPPDATA%.</param>
/// <param name="pStamp">The time of the run (makes the folder unique).</param>
/// <returns>LOCALAPPDATA\drag-lint\charts\yyyymmdd-hhnnss-zzz (not created).</returns>
function ChartOutRoot(const pLocalAppData: string; pStamp: TDateTime): string;

implementation

uses
  System.SysUtils, System.IOUtils, System.DateUtils;

const
  TAB = #9;
  LF = #10;
  CR = #13;
  PAGE_NAME = 'index.html';
  SPACE = ' ';

function HasControlChar(const pText: string): Boolean;
begin
  for var C in pText do
    if C < SPACE then Exit(True);
  Result:= False;
end;

function ParseViewArgs(const pArgs: TArray<string>): TViewArgs;
var
  I: Integer;
  N: Int64;

  function Value(out pValue: string): Boolean;
  begin
    Result:= I + 1 < Length(pArgs);
    if Result then
    begin
      Inc(I);
      pValue:= pArgs[I];
    end;
  end;

begin
  Result:= Default(TViewArgs);
  I:= 0;
  while (I < Length(pArgs)) and (Result.Error = '') do
  begin
    var Flag:= LowerCase(pArgs[I]);
    var V: string;
    if not Flag.StartsWith('--') then
      Result.Error:= 'unexpected argument: ' + pArgs[I]
    else if not Value(V) then
      Result.Error:= 'missing value after ' + pArgs[I]
    else if (Flag = '--parent-hwnd') or (Flag = '--parent-pid') then
    begin
      if not TryStrToInt64(V, N) or (N < 0) then
        Result.Error:= Flag + ' needs a non-negative number, not ' + V
      else if Flag = '--parent-hwnd' then
        Result.ParentHwnd:= NativeUInt(N)
      else
        Result.ParentPid:= Cardinal(N);
    end
    else if Flag = '--bundle' then Result.Bundle:= V
    else if Flag = '--title' then Result.Title:= V
    else if Flag = '--engine' then Result.Engine:= V
    else if Flag = '--db' then Result.Dbs:= Result.Dbs + [V]
    else if Flag = '--udf' then Result.UserDataFolder:= V
    else if Flag = '--open-pipe' then Result.OpenPipe:= V
    else if Flag = '--log' then Result.Log:= V
    else if Flag = '--steps' then Result.Steps:= V
    else
      Result.Error:= 'unknown flag: ' + pArgs[I - 1];
    Inc(I);
  end;
end;

function EncodeTabPayload(const pBundle, pTitle: string): string;
begin
  if (pBundle = '') or pBundle.Contains(TAB) then Exit('');
  Result:= pBundle + TAB + pTitle.Replace(TAB, SPACE).Replace(CR, SPACE).Replace(LF, SPACE);
end;

function DecodeTabPayload(const pPayload: string; out pBundle, pTitle: string): Boolean;
begin
  var P:= Pos(TAB, pPayload);
  if P = 0 then
  begin
    pBundle:= pPayload;
    pTitle:= '';
  end
  else
  begin
    pBundle:= Copy(pPayload, 1, P - 1);
    pTitle:= Copy(pPayload, P + 1, MaxInt);
  end;
  Result:= pBundle <> '';
end;

function OpenSourceFrame(const pFile: string; pLine: Integer): string;
begin
  if (pFile = '') or (pLine < 1) or HasControlChar(pFile) then Exit('');
  Result:= pFile + TAB + IntToStr(pLine) + LF;
end;

function FindBundlePage(const pDirOrFile: string): string;
var
  Best: TDateTime;
begin
  Result:= '';
  if pDirOrFile = '' then Exit;
  if TFile.Exists(pDirOrFile) then Exit(pDirOrFile);
  if not TDirectory.Exists(pDirOrFile) then Exit;
  var Own:= TPath.Combine(pDirOrFile, PAGE_NAME);
  if TFile.Exists(Own) then Exit(Own);
  Best:= 0;
  for var Sub in TDirectory.GetDirectories(pDirOrFile) do
  begin
    var Page:= TPath.Combine(Sub, PAGE_NAME);
    if TFile.Exists(Page) and ((Result = '') or (TFile.GetLastWriteTime(Page) > Best)) then
    begin
      Result:= Page;
      Best:= TFile.GetLastWriteTime(Page);
    end;
  end;
end;

function IsRecentreQuestion(const pQuestion: string): Boolean;
begin
  Result:= (pQuestion <> '') and CharInSet(pQuestion[1], ['a'..'z']);
  for var C in pQuestion do
    if not CharInSet(C, ['a'..'z', '0'..'9', '-']) then Exit(False);
end;

function RecentreArgs(const pQuestion, pTarget: string; const pDbs: TArray<string>;
  const pOutRoot: string): TArray<string>;
begin
  if not IsRecentreQuestion(pQuestion) or (Trim(pTarget) = '') or HasControlChar(pTarget) then Exit(nil);
  Result:= ['ask', pQuestion, '--target', pTarget];
  for var Db in pDbs do
    Result:= Result + ['--db', Db];
  Result:= Result + ['--plain', '--out-root', pOutRoot];
end;

function QuoteViewArg(const pValue: string): string;
const
  QUOTE: Char = '"';
  BACKSLASH: Char = '\';
var
  Slashes: Integer;
begin
  if pValue = '' then Exit(QUOTE + QUOTE);
  if (pValue.IndexOfAny([SPACE, TAB, QUOTE]) < 0) then Exit(pValue);
  var SB:= TStringBuilder.Create;
  try
    SB.Append(QUOTE);
    Slashes:= 0;
    for var C in pValue do
      if C = BACKSLASH then
        Inc(Slashes)
      else
      begin
        if C = QUOTE then SB.Append(BACKSLASH, Slashes * 2 + 1)
        else SB.Append(BACKSLASH, Slashes);
        Slashes:= 0;
        SB.Append(C);
      end;
    SB.Append(BACKSLASH, Slashes * 2);
    SB.Append(QUOTE);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function JoinCmdLine(const pExe: string; const pArgs: TArray<string>): string;
begin
  Result:= QuoteViewArg(pExe);
  for var A in pArgs do
    Result:= Result + SPACE + QuoteViewArg(A);
end;

function BuildHostCmdLine(const pExe: string; pParentHwnd: NativeUInt; pParentPid: Cardinal;
  const pEngine: string; const pDbs: TArray<string>): string;
begin
  var Args: TArray<string>:= ['--parent-hwnd', UIntToStr(pParentHwnd), '--parent-pid', UIntToStr(pParentPid)];
  if pEngine <> '' then Args:= Args + ['--engine', pEngine];
  for var Db in pDbs do
    if Db <> '' then Args:= Args + ['--db', Db];
  Result:= JoinCmdLine(pExe, Args);
end;

function FallbackReason(const pEnvNoWebView2: string; pLoaderExists: Boolean;
  const pRuntimeVersion: string): string;
begin
  if (pEnvNoWebView2 <> '') and (pEnvNoWebView2 <> '0') then
    Result:= ENV_VIEW_NO_WEBVIEW2 + ' is set, so the chart viewer does not use WebView2.'
  else if not pLoaderExists then
    Result:= WEBVIEW2_LOADER_DLL + ' is missing beside ' + VIEW_HOST_EXE + '.'
  else if pRuntimeVersion = '' then
    Result:= 'The Microsoft Edge WebView2 runtime is not installed on this machine.'
  else
    Result:= '';
end;

function DefaultUserDataFolder(const pLocalAppData: string): string;
begin
  Result:= TPath.Combine(pLocalAppData, 'drag-lint\view-host\WebView2');
end;

function ChartOutRoot(const pLocalAppData: string; pStamp: TDateTime): string;
begin
  Result:= TPath.Combine(pLocalAppData, 'drag-lint\charts\' + FormatDateTime('yyyymmdd"-"hhnnss"-"zzz', pStamp));
end;

end.
