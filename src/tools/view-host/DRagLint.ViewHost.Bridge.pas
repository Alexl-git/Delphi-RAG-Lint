unit DRagLint.ViewHost.Bridge;

(* drag-lint 1.60 -- the channel between drag-lint-view.exe and the window it is docked into (the IDE plugin's
  chart frame, lane CHARTFRAME). Proposed as CONTRACTS v160 section 2.1 (REQUESTS.md, VIEWHOST -> FRAME).

  Transport: WM_COPYDATA, both ways, dwData = VIEW_COPYDATA_ID, lpData = UTF-8 JSON (no terminator), one
  object per message, every object carries "v":1 and "kind". Chosen over the named pipe the contract allowed:
  it needs no thread on either side, crosses the process boundary with no handshake, and the parent window
  handle the host already has is the address.

  Host -> parent (sent to the --parent-hwnd window, wParam = the host window):
    every page message verbatim (bridge v1: ready, open, recentre, tab, close, ...);
    {"v":1,"kind":"link","uri":"draglint://..."}          a draglint: navigation the host cancelled (old bundles);
    {"v":1,"kind":"host","event":"attached","hwnd":N,"pid":N}  the host window exists and is docked;
    {"v":1,"kind":"host","event":"loaded","url":"file:///..."} a navigation finished;
    {"v":1,"kind":"host","event":"navfail","url":"...","status":N}  a navigation failed (not a cancelled one);
    {"v":1,"kind":"host","event":"error","text":"..."}     a parent command was refused, or the
                                                           WebView did not start (exit 4 follows).
  Parent -> host (sent to the host window):
    {"v":1,"kind":"navigate","bundle":"<file.html | folder>"}  open another bundle (recentre); history grows;
    {"v":1,"kind":"back"} / {"v":1,"kind":"forward"}         WebView2 history;
    {"v":1,"kind":"post","message":{...}}                    PostWebMessageAsJson to the page (tabs, ...);
    {"v":1,"kind":"close"}                                   the host exits 0.
  The host obeys a parent -> host message only from the --parent-hwnd window, or (when --parent-pid was given)
  from any window of that process (1.61: any other sender is refused; BridgeSenderAllowed). This is a SANITY filter,
  not authentication: the sender handle is WM_COPYDATA's wParam, which the sending process chooses, so a process on
  the same desktop that names the parent's window passes. It stops a stray or careless sender, never a hostile one.
  No per-launch nonce (v163 REV-MISC ruling on REV-161 note): UIPI already refuses WM_COPYDATA from a LOWER-integrity
  process (nothing here calls ChangeWindowMessageFilter), and a same-integrity process can read a nonce off the host's
  command line or inject into either process, so a nonce would raise no bar a real attacker meets. *)

interface

uses
  Winapi.Windows;

const
  /// <summary>COPYDATASTRUCT.dwData of every bridge message, both directions ('DLV1' little-endian).</summary>
  VIEW_COPYDATA_ID = $31564C44;
  /// <summary>How long the host waits for the parent to take one message before dropping it.</summary>
  VIEW_SEND_TIMEOUT_MS = 2000;

/// <summary>Sends one bridge message to a window with WM_COPYDATA.</summary>
/// <param name="pTarget">The receiving window; 0 or a dead window = nothing is sent.</param>
/// <param name="pFrom">The sending window (WM_COPYDATA wParam).</param>
/// <param name="pJson">The JSON object text; sent as UTF-8.</param>
/// <returns>True when the receiver returned non-zero within VIEW_SEND_TIMEOUT_MS.</returns>
/// <remarks>Uses SendMessageTimeout with SMTO_ABORTIFHUNG, so a hung IDE never hangs the host.</remarks>
function SendBridgeJson(pTarget, pFrom: HWND; const pJson: string): Boolean;

/// <summary>Reads the JSON text of a received WM_COPYDATA bridge message.</summary>
/// <param name="pData">The COPYDATASTRUCT of the message; nil = not a bridge message.</param>
/// <param name="pJson">The decoded text; '' when the result is False.</param>
/// <returns>True when dwData is VIEW_COPYDATA_ID.</returns>
function ReadBridgeJson(pData: PCopyDataStruct; out pJson: string): Boolean;

/// <summary>Whether a parent -> host message may be obeyed: the sender (WM_COPYDATA wParam) is the window the host
/// docked into, or a window of the process the host watches.</summary>
/// <param name="pFrom">The sending window the message names.</param>
/// <param name="pParent">The --parent-hwnd window; 0 in the top-level (debug) mode.</param>
/// <param name="pParentPid">The --parent-pid process; 0 when none was given.</param>
/// <returns>False for a 0 or dead sender, and for any window of another process.</returns>
/// <remarks>Not authentication: pFrom is the wParam the SENDER wrote, so a process that names the parent's window
/// passes. A filter against stray senders only (REVFIX-161 wording).</remarks>
function BridgeSenderAllowed(pFrom, pParent: HWND; pParentPid: Cardinal): Boolean;

/// <summary>The one line that says why the WebView did not start although the runtime is installed.</summary>
/// <param name="pVersion">The version of the WebView2 runtime.</param>
/// <param name="pResult">The HRESULT of the creation.</param>
/// <returns>For example <c>WebView2 159.0.4402.78 is installed but did not start: 0x800700AA The requested resource is in use.</c></returns>
function WebViewFailureText(const pVersion: string; pResult: HRESULT): string;

/// <summary>The JSON of a host event message ({"v":1,"kind":"host","event":...}).</summary>
/// <param name="pEvent">attached, loaded, navfail or error.</param>
/// <param name="pPairs">Further members as name, value pairs; a value that is a decimal number is written
/// as a JSON number, anything else as a JSON string.</param>
/// <returns>One JSON object, no line breaks.</returns>
function HostEventJson(const pEvent: string; const pPairs: array of string): string;

/// <summary>The JSON of an intercepted draglint: navigation ({"v":1,"kind":"link","uri":...}).</summary>
/// <param name="pUri">The cancelled navigation's URI.</param>
/// <returns>One JSON object, no line breaks.</returns>
function LinkJson(const pUri: string): string;

implementation

uses
  Winapi.Messages, System.SysUtils, System.JSON;

function BridgeSenderAllowed(pFrom, pParent: HWND; pParentPid: Cardinal): Boolean;
var
  Pid: DWORD;
begin
  if (pFrom = 0) or not IsWindow(pFrom) then
    Exit(False);
  if (pParent <> 0) and (pFrom = pParent) then
    Exit(True);
  Pid := 0;
  GetWindowThreadProcessId(pFrom, @Pid);
  Result := (pParentPid <> 0) and (Pid = pParentPid);
end;

function SendBridgeJson(pTarget, pFrom: HWND; const pJson: string): Boolean;
var
  Cds: TCopyDataStruct;
  Answer: DWORD_PTR;
begin
  if (pTarget = 0) or not IsWindow(pTarget) then
    Exit(False);
  var Bytes := TEncoding.UTF8.GetBytes(pJson);
  Cds.dwData := VIEW_COPYDATA_ID;
  Cds.cbData := Length(Bytes);
  Cds.lpData := Pointer(Bytes);
  Answer := 0;
  Result := (SendMessageTimeout(pTarget, WM_COPYDATA, WPARAM(pFrom), LPARAM(@Cds),
    SMTO_ABORTIFHUNG or SMTO_BLOCK, VIEW_SEND_TIMEOUT_MS, @Answer) <> 0) and (Answer <> 0);
end;

function ReadBridgeJson(pData: PCopyDataStruct; out pJson: string): Boolean;
var
  Bytes: TBytes;
begin
  pJson := '';
  Result := (pData <> nil) and (pData^.dwData = VIEW_COPYDATA_ID);
  if not Result then
    Exit;
  SetLength(Bytes, pData^.cbData);
  if pData^.cbData > 0 then
    Move(pData^.lpData^, Bytes[0], pData^.cbData);
  pJson := TEncoding.UTF8.GetString(Bytes);
end;

function NewMessage(const pKind: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('v', TJSONNumber.Create(1));
  Result.AddPair('kind', pKind);
end;

function WebViewFailureText(const pVersion: string; pResult: HRESULT): string;
begin
  Result := Format('WebView2 %s is installed but did not start: 0x%.8x %s', [pVersion, Cardinal(pResult),
    SysErrorMessage(Cardinal(pResult)).Trim.Replace(sLineBreak, ' ')]).TrimRight;
end;

function HostEventJson(const pEvent: string; const pPairs: array of string): string;
var
  N: Int64;
begin
  var O := NewMessage('host');
  try
    O.AddPair('event', pEvent);
    var I := 0;
    while I + 1 <= High(pPairs) do
    begin
      if TryStrToInt64(pPairs[I + 1], N) and (IntToStr(N) = pPairs[I + 1]) then
        O.AddPair(pPairs[I], TJSONNumber.Create(N))
      else
        O.AddPair(pPairs[I], pPairs[I + 1]);
      Inc(I, 2);
    end;
    Result := O.ToJSON;
  finally
    O.Free;
  end;
end;

function LinkJson(const pUri: string): string;
begin
  var O := NewMessage('link');
  try
    O.AddPair('uri', pUri);
    Result := O.ToJSON;
  finally
    O.Free;
  end;
end;

end.
