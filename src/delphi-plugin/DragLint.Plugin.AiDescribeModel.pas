unit DragLint.Plugin.AiDescribeModel;

{ The IDE-free half of the AI chart description surface (AIDESC4, spec section 8): the Tools > Options > drag-lint >
  AI description page and the Describe (AI)... button of the Reports result window.

  No ToolsAPI, no VCL, no HTTP and no Credential Manager call: the plugin only reads and writes the `aiDescribe`
  section of %APPDATA%\drag-lint\settings.json and builds command lines for the ENGINE (`describe`, `ai-credential`).
  The engine owns the model call and the key; a secret is never a field of anything in this unit. }

interface

const
  /// <summary>The endpoint a fresh settings file points at: a local Ollama, nothing leaves the machine.</summary>
  AI_PAGE_DEFAULT_ENDPOINT = 'http://localhost:11434/v1';
  /// <summary>The environment variable of the organisation kill switch (value 0 disables the layer).</summary>
  AI_PAGE_KILL_SWITCH_ENV = 'DRAGLINT_AI_DESCRIBE';
  /// <summary>The member of settings.json that holds the settings of the page.</summary>
  AI_SETTINGS_KEY = 'aiDescribe';
  /// <summary>The one-line privacy statement the page shows beside the switch.</summary>
  AI_PAGE_PRIVACY_SENTENCE = 'Only qualified names, unit names, relative file paths, line numbers and counts of the chart '
    + 'are sent -- never source text, comments, SQL, DFM values, absolute paths or the index. Off by default; the text '
    + 'is always labelled AI-written.';
  /// <summary>Shown when the page is switched off by DRAGLINT_AI_DESCRIBE=0.</summary>
  AI_PAGE_POLICY_TEXT = 'disabled by policy (DRAGLINT_AI_DESCRIBE=0)';
  /// <summary>Caption of the result-window button.</summary>
  AI_DESCRIBE_BUTTON_CAPTION = 'Describe (AI)...';

type
  /// <summary>The fields of the AI description page (spec section 8). The API key is NOT here: it lives in Windows
  /// Credential Manager and is written by the engine's `ai-credential` verb.</summary>
  TAiPageSettings = record
    /// <summary>False by default: nothing is sent until the user turns it on.</summary>
    Enabled    : Boolean;
    /// <summary>The OpenAI-compatible base URL.</summary>
    Endpoint   : string;
    /// <summary>The model name the endpoint expects.</summary>
    Model      : string;
    /// <summary>A non-loopback endpoint is refused by the engine unless this is True.</summary>
    AllowRemote: Boolean;
    /// <summary>relative (default), basename or none.</summary>
    SendPaths  : string;
    /// <summary>max_tokens of the request.</summary>
    MaxTokens  : Integer;
    /// <summary>Connect / response timeout in seconds.</summary>
    TimeoutSec : Integer;
  end;

/// <summary>The settings of a fresh install: off, local, relative paths.</summary>
/// <returns>The default settings record.</returns>
function DefaultAiPageSettings: TAiPageSettings;  // dl:ok unused-public-symbol@6571 -- REVIEWED 2026-12-21 AIDESC4: public as the seam the DLTester v220aidesc4 area calls

/// <summary>The full path of settings.json under the user's roaming profile.</summary>
/// <param name="pAppData">The roaming profile folder (the caller passes %APPDATA%).</param>
/// <returns>The settings.json path.</returns>
function AiSettingsFilePath(const pAppData: string): string;

/// <summary>Reads the `aiDescribe` section; a missing file, section or key keeps the default.</summary>
/// <param name="pPath">settings.json.</param>
/// <returns>The settings read from the file, with defaults for anything missing or invalid.</returns>
function LoadAiPageSettings(const pPath: string): TAiPageSettings;

/// <summary>Writes the page fields into the `aiDescribe` section by read-modify-write: every other key of the
/// file and every unknown key of the section (apiKeyEnv, provider) is kept.</summary>
/// <param name="pPath">settings.json; created with its folder when missing.</param>
/// <param name="pSettings">The page values.</param>
/// <remarks>The RTL raises EInOutError when the file cannot be written.</remarks>
procedure SaveAiPageSettings(const pPath: string; const pSettings: TAiPageSettings);

/// <summary>Do two records hold the same values?</summary>
/// <param name="pLeft">One record.</param>
/// <param name="pRight">The other.</param>
/// <returns>True when every field is equal; texts are compared with case.</returns>
function SameAiPageSettings(const pLeft, pRight: TAiPageSettings): Boolean;

/// <summary>True when settings JSON text carries a field that looks like a secret (apiKey, secret, token, password,
/// bearer) at any depth; apiKeyEnv (an env var NAME) is allowed.</summary>
/// <param name="pJson">The text of settings.json.</param>
/// <returns>True when a secret-looking field name exists.</returns>
function SettingsJsonHasSecret(const pJson: string): Boolean;

/// <summary>True when the organisation kill switch is set.</summary>
/// <param name="pKillSwitchValue">The value of DRAGLINT_AI_DESCRIBE ('' when unset).</param>
/// <returns>True when the kill switch value is 0.</returns>
function AiDescribePolicyOff(const pKillSwitchValue: string): Boolean;

/// <summary>Whether the Reports window shows the Describe (AI)... button: only with the feature on, not disabled
/// by policy, and a bundle to describe.</summary>
/// <param name="pSettings">The page values.</param>
/// <param name="pPolicyOff">Result of AiDescribePolicyOff.</param>
/// <param name="pBundleDir">The bundle folder of the answer ('' for a text-only answer).</param>
/// <returns>True when the button is shown.</returns>
function AiDescribeButtonVisible(const pSettings: TAiPageSettings; pPolicyOff: Boolean; const pBundleDir: string): Boolean;

/// <summary>The command line of `describe` for one bundle.</summary>
/// <param name="pExe">drag-lint.exe.</param>
/// <param name="pBundleDir">The chart bundle folder.</param>
/// <param name="pDryRun">True = `--dry-run`: print the exact request, send nothing.</param>
/// <returns>The quoted command line; it holds no secret.</returns>
function BuildDescribeCmdLine(const pExe, pBundleDir: string; pDryRun: Boolean): string;

/// <summary>The command line of `ai-credential`. The secret is never part of it (the engine reads it from stdin).</summary>
/// <param name="pExe">drag-lint.exe.</param>
/// <param name="pAction">set, clear or status.</param>
/// <param name="pEndpoint">The endpoint the credential belongs to.</param>
/// <returns>The quoted command line; it holds no secret.</returns>
function BuildCredentialCmdLine(const pExe, pAction, pEndpoint: string): string;

/// <summary>True when an endpoint text is safe to put on a command line: an http(s) URL without quotes, spaces or control characters.</summary>
/// <param name="pEndpoint">The endpoint typed on the page.</param>
/// <returns>True when the text may be placed on a command line.</returns>
function IsSafeEndpoint(const pEndpoint: string): Boolean;

/// <summary>The status line of the key row for an `ai-credential status` exit code.</summary>
/// <param name="pExit">0 = a credential exists, 1 = none, anything else = unknown.</param>
/// <returns>The text the key row shows.</returns>
function CredentialStatusText(pExit: Integer): string;

implementation

uses
  DRagLint.Core.Encoding,
  DRagLint.Core.JsonFile,
  System.SysUtils, System.IOUtils, System.JSON, System.StrUtils, DragLint.Plugin.CmdQuote;

const
  SECTION_KEY = AI_SETTINGS_KEY;
  EXIT_KEY_STORED = 0;
  EXIT_NO_KEY = 1;
  DEFAULT_MAX_TOKENS = 400;
  DEFAULT_TIMEOUT_SEC = 120;
  SEND_RELATIVE = 'relative';
  SEND_BASENAME = 'basename';
  SEND_NONE = 'none';
  SECRET_WORDS: array[0..4] of string = ('apikey', 'secret', 'token', 'password', 'bearer');
  UNSAFE_ARG_CHARS = '"^&|%';
  SETTINGS_FOLDER = 'drag-lint';
  SETTINGS_FILE = 'settings.json';

function DefaultAiPageSettings: TAiPageSettings;
begin
  Result:= Default(TAiPageSettings);
  Result.Endpoint:= AI_PAGE_DEFAULT_ENDPOINT;
  Result.SendPaths:= SEND_RELATIVE;
  Result.MaxTokens:= DEFAULT_MAX_TOKENS;
  Result.TimeoutSec:= DEFAULT_TIMEOUT_SEC;
end;

function AiSettingsFilePath(const pAppData: string): string;
begin
  Result:= TPath.Combine(TPath.Combine(pAppData, SETTINGS_FOLDER), SETTINGS_FILE);
end;

{ nil without a file or with a malformed one; ESettingsUnreadable when it cannot be read }
function ReadRoot(const pPath: string): TJSONObject;
begin
  Result:= nil;
  var Text: string;
  if not ReadSettled(pPath, TSourceFile.ReadSettings, Text) then { 2.7 LOCK27: outside the try -- a file that cannot be read is told }
    Exit;
  var V: TJSONValue:= nil;
  try
    V:= TJSONObject.ParseJSONValue(Text);
  except
    on Exception do V:= nil;
  end;
  if V is TJSONObject then
    Result:= TJSONObject(V)
  else
    V.Free;
end;

function NormalSendPaths(const pValue: string): string;
begin
  if SameText(pValue, SEND_BASENAME) then Result:= SEND_BASENAME
  else if SameText(pValue, SEND_NONE) then Result:= SEND_NONE
  else Result:= SEND_RELATIVE;
end;

function LoadAiPageSettings(const pPath: string): TAiPageSettings;
begin
  Result:= DefaultAiPageSettings;
  var Root: TJSONObject:= nil;
  try
    Root:= ReadRoot(pPath);
  except  // dl:ok try-except-swallowed@7571 -- REVIEWED 2026-12-25 LOCK27: the page opens with the defaults; saving reads again and raises
    on ESettingsUnreadable do Exit; { the page opens with the defaults, as for a malformed file }
  end;
  try
    var Sec: TJSONObject:= nil;
    if (Root = nil) or not Root.TryGetValue<TJSONObject>(SECTION_KEY, Sec) then
      Exit;
    var S: string;
    var B: Boolean;
    var N: Integer;
    if Sec.TryGetValue<Boolean>('enabled', B) then Result.Enabled:= B;
    if Sec.TryGetValue<string>('endpoint', S) and (S <> '') then Result.Endpoint:= S;
    if Sec.TryGetValue<string>('model', S) then Result.Model:= S;
    if Sec.TryGetValue<Boolean>('allowRemote', B) then Result.AllowRemote:= B;
    if Sec.TryGetValue<string>('sendPaths', S) then Result.SendPaths:= NormalSendPaths(S);
    if Sec.TryGetValue<Integer>('maxTokens', N) and (N > 0) then Result.MaxTokens:= N;
    if Sec.TryGetValue<Integer>('timeoutSec', N) and (N > 0) then Result.TimeoutSec:= N;
  finally
    Root.Free;
  end;
end;

function SameAiPageSettings(const pLeft, pRight: TAiPageSettings): Boolean;
begin
  Result:= (pLeft.Enabled = pRight.Enabled)
    and (pLeft.Endpoint = pRight.Endpoint) and (pLeft.Model = pRight.Model)
    and (pLeft.AllowRemote = pRight.AllowRemote) and (pLeft.SendPaths = pRight.SendPaths)
    and (pLeft.MaxTokens = pRight.MaxTokens) and (pLeft.TimeoutSec = pRight.TimeoutSec);
end;

procedure SetPair(pObj: TJSONObject; const pName: string; pValue: TJSONValue);
begin
  var Old:= pObj.RemovePair(pName);
  Old.Free;
  pObj.AddPair(pName, pValue);
end;

procedure SaveAiPageSettings(const pPath: string; const pSettings: TAiPageSettings);
begin
  var Held: IInterface:= LockForUpdate(pPath);  // dl:ok write-only-local@20f8 -- REVIEWED 2026-12-26 W5-7: scope guard -- releasing it at the end of the routine is its use
  var Text: string;
  var Root: TJSONObject:= if ReadSettled(pPath, TSourceFile.ReadSettings, Text) then ParseForUpdate(pPath, Text) else TJSONObject.Create;
  try
    var Sec: TJSONObject:= nil;
    if not Root.TryGetValue<TJSONObject>(SECTION_KEY, Sec) then
    begin
      Sec:= TJSONObject.Create;
      Root.AddPair(SECTION_KEY, Sec);
    end;
    SetPair(Sec, 'enabled', TJSONBool.Create(pSettings.Enabled));
    SetPair(Sec, 'endpoint', TJSONString.Create(pSettings.Endpoint));
    SetPair(Sec, 'model', TJSONString.Create(pSettings.Model));
    SetPair(Sec, 'allowRemote', TJSONBool.Create(pSettings.AllowRemote));
    SetPair(Sec, 'sendPaths', TJSONString.Create(NormalSendPaths(pSettings.SendPaths)));
    SetPair(Sec, 'maxTokens', TJSONNumber.Create(pSettings.MaxTokens));
    SetPair(Sec, 'timeoutSec', TJSONNumber.Create(pSettings.TimeoutSec));
    TDirectory.CreateDirectory(TPath.GetDirectoryName(pPath));
    WriteFileAtomic(pPath, TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(Root.Format(2)));
  finally
    Root.Free;
  end;
end;

function HasSecretName(pValue: TJSONValue): Boolean;
begin
  Result:= False;
  if pValue is TJSONObject then
  begin
    for var P in TJSONObject(pValue) do
    begin
      var Name:= StringReplace(LowerCase(P.JsonString.Value), 'maxtokens', '', []);
      for var W in SECRET_WORDS do
        if Name.Contains(W) and (Name <> 'apikeyenv') then
          Exit(True);
      if HasSecretName(P.JsonValue) then
        Exit(True);
    end;
  end
  else if pValue is TJSONArray then
    for var E in TJSONArray(pValue) do
      if HasSecretName(E) then
        Exit(True);
end;

function SettingsJsonHasSecret(const pJson: string): Boolean;
begin
  var V:= TJSONObject.ParseJSONValue(pJson);
  try
    Result:= (V <> nil) and HasSecretName(V);
  finally
    V.Free;
  end;
end;

function AiDescribePolicyOff(const pKillSwitchValue: string): Boolean;
begin
  Result:= Trim(pKillSwitchValue) = '0';
end;

function AiDescribeButtonVisible(const pSettings: TAiPageSettings; pPolicyOff: Boolean; const pBundleDir: string): Boolean;
begin
  Result:= pSettings.Enabled and not pPolicyOff and (pBundleDir <> '');
end;

function QuoteArg(const pValue: string): string;
begin
  Result:= QuoteCmdArgAlways(pValue);
end;

function BuildDescribeCmdLine(const pExe, pBundleDir: string; pDryRun: Boolean): string;
begin
  Result:= QuoteArg(pExe) + ' describe --bundle ' + QuoteArg(ExcludeTrailingPathDelimiter(pBundleDir))
    + IfThen(pDryRun, ' --dry-run', '');
end;

function BuildCredentialCmdLine(const pExe, pAction, pEndpoint: string): string;
begin
  Result:= QuoteArg(pExe) + ' ai-credential ' + pAction + ' --integration describe --endpoint ' + QuoteArg(pEndpoint);
end;

function IsSafeEndpoint(const pEndpoint: string): Boolean;
begin
  Result:= (StartsText('http://', pEndpoint) or StartsText('https://', pEndpoint));
  for var C in pEndpoint do
    if (C <= ' ') or (C > '~') or UNSAFE_ARG_CHARS.Contains(C) then
      Exit(False);
end;

function CredentialStatusText(pExit: Integer): string;
begin
  if pExit = EXIT_KEY_STORED then Result:= 'a key is stored in Windows Credential Manager (or set in the environment)'
  else if pExit = EXIT_NO_KEY then Result:= 'no key stored (a local endpoint such as Ollama needs none)'
  else Result:= 'key status unknown';
end;

end.
