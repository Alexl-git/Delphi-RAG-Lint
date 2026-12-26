unit DRagLint.Ai.Describe;

(* The opt-in AI description layer of a chart (spec docs\superpowers\specs\2026-12-21-ai-chart-description-design.md, 2.2 slice 2).

  THE RULE. The analysis never uses a model. This unit is the ONLY place the engine may talk to one, and only when the user
  turned `aiDescribe.enabled` on, named an endpoint, and asked for a description (`ask --describe`, `describe`). The model
  sees the chart's facts packet (facts.json: names, relative files, lines, counts) and a fixed prompt -- never source text.
  Its answer is validated (every cited id exists, every factual sentence is cited, 120 words at most), labelled AI-written
  in every place it appears, and stored BESIDE the chart (description.ai.md, a box in index.html, meta.json
  "aiDescription"); never inside the facts, never in a source file.

  ONE transport: an OpenAI-compatible endpoint (default http://localhost:11434/v1, Ollama), behind IAiTransport so tests
  replace it. Credentials come only through DRagLint.Ai.Credentials (Windows Credential Manager, env var fallback).
  Pure and deterministic except THttpAiTransport (the network) and the date in the label. *)

interface

uses
  System.SysUtils, DRagLint.Ai.Credentials;

const
  /// <summary>The fixed prompt's version, recorded in every label and in meta.json.</summary>
  AI_PROMPT_VERSION = 'dl-describe-prompt/1';
  /// <summary>The bundle file holding the labelled description.</summary>
  AI_DESCRIPTION_MD = 'description.ai.md';
  /// <summary>The default endpoint: a local Ollama; nothing leaves the machine.</summary>
  AI_DEFAULT_ENDPOINT = 'http://localhost:11434/v1';
  /// <summary>An organisation kill switch: DRAGLINT_AI_DESCRIBE=0 disables the layer whatever the settings say.</summary>
  AI_KILL_SWITCH_ENV = 'DRAGLINT_AI_DESCRIBE';
  /// <summary>Most words a description may have.</summary>
  AI_MAX_WORDS = 120;
  /// <summary>Exit code: described, or dry run printed.</summary>
  AI_EXIT_OK = 0;
  /// <summary>Exit code: the model path failed or its answer was rejected; nothing was written.</summary>
  AI_EXIT_FAILED = 1;
  /// <summary>Exit code: refused before any connection (off, kill switch, remote not allowed, no credential, usage).</summary>
  AI_EXIT_SETUP = 2;

type
  /// <summary>How much of a node's location the packet sends.</summary>
  TAiSendPaths = (aspRelative, aspBasename, aspNone);

  /// <summary>The `aiDescribe` section of settings.json.</summary>
  TAiDescribeSettings = record
    /// <summary>False by default: nothing is sent until the user turns it on.</summary>
    Enabled    : Boolean;
    /// <summary>The only provider in 2.2: 'openai' (any OpenAI-compatible endpoint).</summary>
    Provider   : string;
    /// <summary>The endpoint base URL; /chat/completions is appended.</summary>
    Endpoint   : string;
    /// <summary>The model name the endpoint expects; required.</summary>
    Model      : string;
    /// <summary>The fallback environment variable that holds the key.</summary>
    ApiKeyEnv  : string;
    /// <summary>A non-loopback endpoint is refused unless this is True.</summary>
    AllowRemote: Boolean;
    /// <summary>relative (default), basename or none (lines dropped too).</summary>
    SendPaths  : TAiSendPaths;
    /// <summary>max_tokens of the request.</summary>
    MaxTokens  : Integer;
    /// <summary>Connect / response timeout in seconds.</summary>
    TimeoutSec : Integer;
    /// <summary>Byte cap of the facts packet ask builds (aiDescribe.maxFactsBytes); default 131072 (128 KiB).</summary>
    MaxFactsBytes: Integer;
  end;

  /// <summary>One HTTP request of the transport.</summary>
  TAiRequest = record
    /// <summary>The full URL (endpoint + /chat/completions).</summary>
    Url       : string;
    /// <summary>The JSON body.</summary>
    Body      : string;
    /// <summary>The bearer key; '' sends no Authorization header.</summary>
    ApiKey    : string;
    /// <summary>Timeout in seconds.</summary>
    TimeoutSec: Integer;
  end;

  /// <summary>What the transport got back.</summary>
  TAiResponse = record
    /// <summary>The HTTP status; 0 when no response arrived.</summary>
    Status: Integer;
    /// <summary>The response body.</summary>
    Body  : string;
    /// <summary>Why no response arrived (timeout, refused, DNS); '' otherwise. Never holds the key.</summary>
    Error : string;
  end;

  /// <summary>The seam between the engine and a model: tests replace it.</summary>
  IAiTransport = interface
    ['{0B8E6B6F-35A0-4A5E-8C0E-7A1F2D6B9C31}']
    /// <summary>Sends one request.</summary>
    /// <param name="pRequest">The request.</param>
    /// <returns>The response; Error is set when none arrived.</returns>
    function Post(const pRequest: TAiRequest): TAiResponse;
  end;

  /// <summary>The OpenAI-compatible transport over System.Net.HttpClient: system proxy, TLS from Windows, one request,
  /// one retry on HTTP 429 / 503 after Retry-After.</summary>
  TAiHttpTransport = class(TInterfacedObject, IAiTransport)
  public
    /// <inheritdoc/>
    function Post(const pRequest: TAiRequest): TAiResponse;
  end;

  /// <summary>The verdict on a model's answer.</summary>
  TAiValidation = record
    /// <summary>True when the answer may be stored.</summary>
    Ok    : Boolean;
    /// <summary>Why it was rejected; '' when Ok.</summary>
    Reason: string;
    /// <summary>The answer folded to ASCII and trimmed.</summary>
    Text  : string;
    /// <summary>Its word count.</summary>
    Words : Integer;
  end;

  /// <summary>Everything one description run needs besides the bundle.</summary>
  TAiDescribeContext = record
    /// <summary>The settings.</summary>
    Settings : TAiDescribeSettings;
    /// <summary>The transport; nil = the real HTTP one.</summary>
    Transport: IAiTransport;
    /// <summary>The credential store; nil = Windows Credential Manager.</summary>
    Store    : IAiCredentialStore;
  end;

/// <summary>The settings of a fresh install: everything off, the local endpoint, relative paths.</summary>
/// <returns>The defaults of the design (section 8).</returns>
function DefaultAiDescribeSettings: TAiDescribeSettings;

/// <summary>Reads the `aiDescribe` section of settings.json.</summary>
/// <param name="pPath">The settings file; '' or a missing file gives the defaults.</param>
/// <param name="pError">'' on success; otherwise what is wrong with the file (the defaults are returned).</param>
/// <returns>The settings, each missing key at its default.</returns>
function LoadAiDescribeSettings(const pPath: string; out pError: string): TAiDescribeSettings;

/// <summary>LoadAiDescribeSettings, parsed at most ONCE per process per path (every ask reads the cap, --describe reads the rest).</summary>
/// <param name="pPath">The settings file.</param>
/// <param name="pError">'' on success; otherwise what is wrong with the file (the defaults are returned). The error is cached with the settings.</param>
/// <returns>The settings, each missing key at its default.</returns>
/// <remarks>Not thread-safe; the verbs run on the main thread. A file edited mid-process is not re-read: use AiSettingsCacheReset.</remarks>
function LoadAiDescribeSettingsCached(const pPath: string; out pError: string): TAiDescribeSettings;

/// <summary>How many times LoadAiDescribeSettingsCached really parsed a file since the last reset (the counter the tests read).</summary>
/// <returns>Parses done.</returns>
function AiSettingsParseCount: Integer;

/// <summary>Empties the per-process settings cache and zeroes the parse counter.</summary>
procedure AiSettingsCacheReset;

/// <summary>The one-line warning for a malformed settings.json, for verbs that do not otherwise need the aiDescribe section.</summary>
/// <param name="pError">The error LoadAiDescribeSettings returned.</param>
/// <returns>'' for an empty error; else 'warning: settings.json is malformed, the aiDescribe settings are ignored (defaults used): ' + the error.</returns>
function AiSettingsWarning(const pError: string): string;

/// <summary>Whether the organisation kill switch (DRAGLINT_AI_DESCRIBE=0) is set.</summary>
/// <returns>True when the description layer is disabled by policy.</returns>
function AiDescribeDisabledByPolicy: Boolean;

/// <summary>Whether an endpoint host is this machine.</summary>
/// <param name="pHost">A host from AiUrlHost.</param>
/// <returns>True for localhost, 127.x.x.x and ::1.</returns>
function IsLoopbackHost(const pHost: string): Boolean;

/// <summary>Why the layer may not run, before anything is read or sent.</summary>
/// <param name="pSettings">The settings.</param>
/// <returns>'' when allowed; else a one-line reason naming the setting (exit 2).</returns>
function AiDescribeRefusal(const pSettings: TAiDescribeSettings): string;

/// <summary>Builds the chat request of one packet.</summary>
/// <param name="pSettings">The settings (endpoint, model, max tokens, paths mode).</param>
/// <param name="pFactsJson">The facts.json text.</param>
/// <returns>URL and body (temperature 0, stream false); ApiKey is empty.</returns>
function BuildDescribeRequest(const pSettings: TAiDescribeSettings; const pFactsJson: string): TAiRequest;

/// <summary>What would leave the machine that must never: absolute paths, user, machine or domain names.</summary>
/// <param name="pBody">The request body about to be sent.</param>
/// <returns>One line per leak found; empty when clean.</returns>
function PrivacyLeaks(const pBody: string): TArray<string>;

/// <summary>Validates a model's answer against its packet.</summary>
/// <param name="pAnswer">The model's text.</param>
/// <param name="pFactsJson">The packet it was written from.</param>
/// <returns>Ok with the ASCII-folded text, or the reason it was rejected (empty, too long, no citation, unknown id,
/// an uncited sentence that carries a number, a node name or an event name, an event that a packet with an event list does not
/// hold, or a packet that is not schema dl-chart-facts/2).</returns>
function ValidateDescription(const pAnswer, pFactsJson: string): TAiValidation;

/// <summary>Reads the answer out of an OpenAI-compatible chat response.</summary>
/// <param name="pBody">The response body.</param>
/// <param name="pText">choices[0].message.content.</param>
/// <param name="pModel">The response's model field ('' when absent).</param>
/// <returns>False when the body is not a chat completion.</returns>
function ParseChatResponse(const pBody: string; out pText, pModel: string): Boolean;

/// <summary>The label line every place carries.</summary>
/// <param name="pModel">The model the endpoint reported.</param>
/// <param name="pHost">The endpoint host.</param>
/// <param name="pDate">yyyy-mm-dd.</param>
/// <param name="pFactsSha">The 12 first hex digits of the facts.json SHA-256.</param>
/// <returns>'AI-written description -- ...  Not verified by drag-lint; the chart is the fact.'</returns>
function AiLabelLine(const pModel, pHost, pDate, pFactsSha: string): string;

/// <summary>Describes one chart bundle: request, answer, validation, files.</summary>
/// <param name="pBundleDir">A bundle folder holding facts.json.</param>
/// <param name="pCtx">Settings, transport and credential store.</param>
/// <param name="pDryRun">True: print what would be sent, send nothing, write nothing.</param>
/// <param name="pOut">Receives stdout lines.</param>
/// <param name="pErr">Receives stderr lines.</param>
/// <returns>AI_EXIT_OK, AI_EXIT_FAILED (nothing written) or AI_EXIT_SETUP (refused before any connection).</returns>
/// <remarks>Writes description.ai.md, the box in index.html and "aiDescription" in meta.json only on a valid answer.
/// A secret never reaches pOut, pErr or a file. Not thread-safe.</remarks>
function DescribeBundle(const pBundleDir: string; const pCtx: TAiDescribeContext; pDryRun: Boolean;
  const pOut, pErr: TProc<string>): Integer;

implementation

uses
  DRagLint.Core.Encoding,
  System.Classes, System.IOUtils, System.JSON, System.Math, System.Net.HttpClient, System.Net.URLClient, System.RegularExpressions,
  System.StrUtils, System.Generics.Collections, DRagLint.Charts.Facts;

const
  CRLF = #13#10;
  CHAT_PATH = '/chat/completions';
  SETTINGS_KEY = 'aiDescribe';
  HTTP_TOO_MANY = 429;
  HTTP_UNAVAILABLE = 503;
  HTTP_OK_FIRST = 200;
  HTTP_OK_LAST = 299;
  RETRY_AFTER_CAP_SEC = 10;
  MS_PER_SEC = 1000;
  SHA_SHORT = 12;
  DEFAULT_MAX_TOKENS = 400;
  DEFAULT_TIMEOUT_SEC = 120;
  MIN_NAME_LEN = 3;
  ASCII_LIMIT = 127;
  BOX_BEGIN = '<!-- dl:ai-description BEGIN -->';
  BOX_END = '<!-- dl:ai-description END -->';
  META_KEY = ',' + CRLF + '  "aiDescription"';
  SYSTEM_PROMPT =
    'You describe one drag-lint chart for a Delphi developer. Use ONLY the JSON facts given. Every sentence that states ' +
    'a fact ends with the ids it rests on, like [n3] or [n3,n7]. Do not guess why code exists, do not judge quality, do ' +
    'not name anything absent from the facts. If counts show hidden rows, say so. At most 120 words, plain text, no ' +
    'lists, no markdown.';

function DefaultAiDescribeSettings: TAiDescribeSettings;
begin
  Result:= Default(TAiDescribeSettings);
  Result.Provider:= 'openai';
  Result.Endpoint:= AI_DEFAULT_ENDPOINT;
  Result.ApiKeyEnv:= AI_ENV_DESCRIBE;
  Result.SendPaths:= aspRelative;
  Result.MaxTokens:= DEFAULT_MAX_TOKENS;
  Result.TimeoutSec:= DEFAULT_TIMEOUT_SEC;
  Result.MaxFactsBytes:= FACTS_MAX_BYTES;
end;

function LoadAiDescribeSettings(const pPath: string; out pError: string): TAiDescribeSettings;
begin
  Result:= DefaultAiDescribeSettings;
  pError:= '';
  if (pPath = '') or not TFile.Exists(pPath) then
    Exit;
  var Root: TJSONValue:= nil;
  try
    Root:= TJSONObject.ParseJSONValue(TSourceFile.ReadSettings(pPath));
  except
    on E: Exception do
    begin
      pError:= 'settings.json cannot be read: ' + E.Message;
      Exit;
    end;
  end;
  if Root is not TJSONObject then
  begin
    Root.Free;
    pError:= 'settings.json is not a JSON object: ' + pPath;
    Exit;
  end;
  try
    var Sec: TJSONObject:= nil;
    if (Root is TJSONObject) and (Root as TJSONObject).TryGetValue<TJSONObject>(SETTINGS_KEY, Sec) then
    begin
      var S: string;
      var B: Boolean;
      var N: Integer;
      if Sec.TryGetValue<Boolean>('enabled', B) then Result.Enabled:= B;
      if Sec.TryGetValue<string>('provider', S) then Result.Provider:= S;
      if Sec.TryGetValue<string>('endpoint', S) and (S <> '') then Result.Endpoint:= S;
      if Sec.TryGetValue<string>('model', S) then Result.Model:= S;
      if Sec.TryGetValue<string>('apiKeyEnv', S) then Result.ApiKeyEnv:= S;
      if Sec.TryGetValue<Boolean>('allowRemote', B) then Result.AllowRemote:= B;
      if Sec.TryGetValue<string>('sendPaths', S) then
        Result.SendPaths:= if SameText(S, 'basename') then aspBasename else if SameText(S, 'none') then aspNone else aspRelative;
      if Sec.TryGetValue<Integer>('maxTokens', N) and (N > 0) then Result.MaxTokens:= N;
      if Sec.TryGetValue<Integer>('timeoutSec', N) and (N > 0) then Result.TimeoutSec:= N;
      if Sec.TryGetValue<Integer>('maxFactsBytes', N) and (N > 0) then Result.MaxFactsBytes:= N;
    end;
  finally
    Root.Free;
  end;
end;

type
  TCachedSettings = record
    Settings: TAiDescribeSettings;
    Error   : string;
  end;

var
  GSettingsCache: TDictionary<string, TCachedSettings>;
  GParseCount   : Integer;

function LoadAiDescribeSettingsCached(const pPath: string; out pError: string): TAiDescribeSettings;
begin
  if GSettingsCache = nil then
    GSettingsCache:= TDictionary<string, TCachedSettings>.Create;
  var Key:= if pPath = '' then '' else ExpandFileName(pPath);
  var Hit: TCachedSettings;
  if not GSettingsCache.TryGetValue(Key, Hit) then
  begin
    Hit.Settings:= LoadAiDescribeSettings(pPath, Hit.Error);
    GSettingsCache.Add(Key, Hit);
    Inc(GParseCount);
  end;
  pError:= Hit.Error;
  Result:= Hit.Settings;
end;

function AiSettingsParseCount: Integer;
begin
  Result:= GParseCount;
end;

procedure AiSettingsCacheReset;
begin
  if GSettingsCache <> nil then
    GSettingsCache.Clear;
  GParseCount:= 0;
end;

function AiSettingsWarning(const pError: string): string;
begin
  Result:= if pError = '' then '' else
    'warning: settings.json is malformed, the aiDescribe settings are ignored (defaults used): ' + pError;
end;

function AiDescribeDisabledByPolicy: Boolean;
begin
  Result:= Trim(GetEnvironmentVariable(AI_KILL_SWITCH_ENV)) = '0';
end;

function IsLoopbackHost(const pHost: string): Boolean;
begin
  Result:= (pHost = 'localhost') or (pHost = '::1') or (pHost = '127.0.0.1') or pHost.StartsWith('127.');
end;

function AiDescribeRefusal(const pSettings: TAiDescribeSettings): string;
begin
  Result:= '';
  if AiDescribeDisabledByPolicy then
    Result:= 'the AI description layer is disabled by policy (' + AI_KILL_SWITCH_ENV + '=0)'
  else if not pSettings.Enabled then
    Result:= 'the AI description layer is off: set "aiDescribe": {"enabled": true, ...} in %APPDATA%\drag-lint\settings.json'
  else if not SameText(pSettings.Provider, 'openai') then
    Result:= 'aiDescribe.provider "' + pSettings.Provider + '" is not supported; the only provider is "openai" (an OpenAI-compatible endpoint)'
  else if AiUrlHost(pSettings.Endpoint) = '' then
    Result:= 'aiDescribe.endpoint names no host'
  else if not IsLoopbackHost(AiUrlHost(pSettings.Endpoint)) and not pSettings.AllowRemote then
    Result:= 'aiDescribe.endpoint ' + AiUrlHost(pSettings.Endpoint) + ' is not this machine: set aiDescribe.allowRemote to true to send the facts there'
  else if Trim(pSettings.Model) = '' then
    Result:= 'aiDescribe.model is empty: name the model the endpoint serves';
end;

{ ---- the packet as sent ---- }

{ the packet with each node's location cut to what sendPaths allows; relative = the text as written }
function PacketForSending(const pFactsJson: string; pMode: TAiSendPaths): string;
begin
  Result:= pFactsJson;
  if pMode = aspRelative then
    Exit;
  var Root:= TJSONObject.ParseJSONValue(pFactsJson);
  try
    var Nodes: TJSONArray:= nil;
    if (Root is TJSONObject) and (Root as TJSONObject).TryGetValue<TJSONArray>('nodes', Nodes) then
      for var Item in Nodes do
        if Item is TJSONObject then
        begin
          var Node:= Item as TJSONObject;
          var F: string;
          if (pMode = aspBasename) and Node.TryGetValue<string>('file', F) then
          begin
            Node.RemovePair('file').Free;
            Node.AddPair('file', TPath.GetFileName(F.Replace('/', '\')));
          end
          else if pMode = aspNone then
          begin
            Node.RemovePair('file').Free;
            Node.RemovePair('line').Free;
          end;
        end;
    Result:= Root.ToJSON;
  finally
    Root.Free;
  end;
end;

function QuestionOf(const pFactsJson: string): string;
begin
  Result:= '';
  var Root:= TJSONObject.ParseJSONValue(pFactsJson);
  try
    if Root is TJSONObject then
      (Root as TJSONObject).TryGetValue<string>('question', Result);
  finally
    Root.Free;
  end;
end;

function BuildDescribeRequest(const pSettings: TAiDescribeSettings; const pFactsJson: string): TAiRequest;
begin
  Result:= Default(TAiRequest);
  Result.Url:= pSettings.Endpoint.TrimRight(['/']) + CHAT_PATH;
  Result.TimeoutSec:= pSettings.TimeoutSec;
  var Body:= TJSONObject.Create;
  try
    Body.AddPair('model', pSettings.Model);
    var Msgs:= TJSONArray.Create;
    var Sys:= TJSONObject.Create;
    Sys.AddPair('role', 'system').AddPair('content', SYSTEM_PROMPT);
    Msgs.AddElement(Sys);
    var Usr:= TJSONObject.Create;
    Usr.AddPair('role', 'user').AddPair('content', 'Question: ' + QuestionOf(pFactsJson) + #10 + 'Prompt: ' + AI_PROMPT_VERSION +
      #10#10 + 'Facts:'#10 + PacketForSending(pFactsJson, pSettings.SendPaths));
    Msgs.AddElement(Usr);
    Body.AddPair('messages', Msgs);
    Body.AddPair('max_tokens', TJSONNumber.Create(pSettings.MaxTokens));
    Body.AddPair('temperature', TJSONNumber.Create(0));
    Body.AddPair('stream', TJSONBool.Create(False));
    Result.Body:= Body.ToJSON;
  finally
    Body.Free;
  end;
end;

function PrivacyLeaks(const pBody: string): TArray<string>;
begin
  Result:= [];
  { a drive path inside JSON text is C:\\Users (escaped backslashes) or C:/Users; a bare "x:\n" is just an escaped newline }
  if TRegEx.IsMatch(pBody, '(?<![A-Za-z])[A-Za-z]:(\\\\|/[^/])') then
    Result:= Result + ['an absolute drive path'];
  if pBody.Contains('\\\\') then
    Result:= Result + ['a network (UNC) path'];
  if TRegEx.IsMatch(pBody, '(?i)[\\/]Users[\\/]') then
    Result:= Result + ['a user-profile path'];
  for var Name in ['USERNAME', 'COMPUTERNAME', 'USERDOMAIN'] do
  begin
    var Value:= Trim(GetEnvironmentVariable(Name));
    if (Length(Value) >= MIN_NAME_LEN) and TRegEx.IsMatch(pBody, '(?i)(?<![A-Za-z0-9])' + TRegEx.Escape(Value) + '(?![A-Za-z0-9])') then
      Result:= Result + ['the ' + LowerCase(Name) + ' of this machine'];
  end;
end;

{ ---- validation ---- }

function FoldAscii(const pText: string): string;
begin
  var SB:= TStringBuilder.Create;
  try
    for var C in pText do
      case C of
        #$2018, #$2019: SB.Append('''');
        #$201C, #$201D: SB.Append('"');
        #$2013, #$2014: SB.Append('-');
        #$2026: SB.Append('...');
        #$00A0: SB.Append(' ');
      else
        if Ord(C) > ASCII_LIMIT then SB.Append('?') else SB.Append(C);
      end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ The names in the `events` of a packet; False when it has no such list. }
function EventNames(pPacket: TJSONValue; out pNames: TArray<string>): Boolean;
begin
  pNames:= [];
  var Events: TJSONArray:= nil;
  Result:= (pPacket is TJSONObject) and TJSONObject(pPacket).TryGetValue<TJSONArray>('events', Events);
  if Result then
    for var Item in Events do
      pNames:= pNames + [Item.GetValue<string>('event')];
end;

{ The first word of an answer that looks like an event (OnExit, BeforeDelete) and is nowhere in the packet; '' = none. }
function UnknownEvent(const pText, pFactsJson: string): string;
begin
  Result:= '';
  for var M in TRegEx.Matches(pText, '\b(On|Before|After)[A-Z]\w*') do
    if not TRegEx.IsMatch(pFactsJson, '(?i)\b' + M.Value + '\b') then
      Exit(M.Value);
end;

function ValidateDescription(const pAnswer, pFactsJson: string): TAiValidation;
const
  RE_CITE = '\[(n\d+(?:\s*,\s*n\d+)*)\]';
begin
  Result:= Default(TAiValidation);
  Result.Text:= Trim(FoldAscii(pAnswer));
  if Result.Text = '' then
  begin
    Result.Reason:= 'the model answered with nothing';
    Exit;
  end;
  Result.Words:= Length(TRegEx.Split(Result.Text, '\s+'));
  if Result.Words > AI_MAX_WORDS then
  begin
    Result.Reason:= Format('too long: %d words, the cap is %d', [Result.Words, AI_MAX_WORDS]);
    Exit;
  end;
  var Ids:= TDictionary<string, Boolean>.Create;
  var Names: TArray<string>:= [];
  var Events: TArray<string>;
  var HasEvents: Boolean;
  try
    var Root:= TJSONObject.ParseJSONValue(pFactsJson);
    try
      var Nodes: TJSONArray:= nil;
      var Schema: string:= '';
      if Root is TJSONObject then
        (Root as TJSONObject).TryGetValue<string>('schema', Schema);
      if Schema <> FACTS_SCHEMA then
      begin
        Result.Reason:= 'the facts packet is schema ''' + Schema + ''', not ' + FACTS_SCHEMA;
        Exit;
      end;
      if (Root is TJSONObject) and (Root as TJSONObject).TryGetValue<TJSONArray>('nodes', Nodes) then
        for var Item in Nodes do
          if Item is TJSONObject then
          begin
            var Id, QName: string;
            if (Item as TJSONObject).TryGetValue<string>('id', Id) then
              Ids.AddOrSetValue(Id, True);
            if (Item as TJSONObject).TryGetValue<string>('qname', QName) then
            begin
              Names:= Names + [QName];
              var Dot:= QName.LastIndexOf('.');
              if (Dot >= 0) and (Length(QName) - Dot - 1 >= MIN_NAME_LEN) then
                Names:= Names + [Copy(QName, Dot + 2, MaxInt)];
            end;
          end;
      HasEvents:= EventNames(Root, Events);
      Names:= Names + Events;
    finally
      Root.Free;
    end;
    var All:= TRegEx.Matches(Result.Text, RE_CITE);
    if All.Count = 0 then
    begin
      Result.Reason:= 'the answer cites no fact id';
      Exit;
    end;
    for var M in All do
      for var Id in M.Groups[1].Value.Split([',']) do
        if not Ids.ContainsKey(Trim(Id)) then
        begin
          Result.Reason:= 'the answer cites ' + Trim(Id) + ', which is not in the facts';
          Exit;
        end;
    var Unknown:= if HasEvents then UnknownEvent(Result.Text, pFactsJson) else '';
    if Unknown <> '' then
    begin
      Result.Reason:= 'the answer names the event ' + Unknown + ', which is not in the facts';
      Exit;
    end;
    { a trailing citation after the full stop belongs to the sentence before it }
    var Flowed:= TRegEx.Replace(Result.Text, '([.!?])\s+(' + RE_CITE + ')', '$2$1');
    for var Sentence in TRegEx.Split(Flowed, '(?<=[.!?])\s+') do
    begin
      if TRegEx.IsMatch(Sentence, RE_CITE) then
        Continue;
      var Hit:= TRegEx.IsMatch(Sentence, '\d');
      for var N in Names do
        if ContainsText(Sentence, N) then
          Hit:= True;
      if Hit then
      begin
        Result.Reason:= 'an uncited sentence carries a number or a name: ' + Copy(Sentence, 1, 60);
        Exit;
      end;
    end;
    Result.Ok:= True;
  finally
    Ids.Free;
  end;
end;

function ParseChatResponse(const pBody: string; out pText, pModel: string): Boolean;
begin
  Result:= False;
  pText:= '';
  pModel:= '';
  var Root: TJSONValue:= nil;
  try
    Root:= TJSONObject.ParseJSONValue(pBody);
  except
    on Exception do
      Root:= nil;
  end;
  try
    if Root is not TJSONObject then
      Exit;
    (Root as TJSONObject).TryGetValue<string>('model', pModel);
    var Choices: TJSONArray:= nil;
    if (Root as TJSONObject).TryGetValue<TJSONArray>('choices', Choices) and (Choices.Count > 0) and (Choices.Items[0] is TJSONObject) then
    begin
      var Msg: TJSONObject:= nil;
      if (Choices.Items[0] as TJSONObject).TryGetValue<TJSONObject>('message', Msg) then
        Result:= Msg.TryGetValue<string>('content', pText);
    end;
  finally
    Root.Free;
  end;
end;

function AiLabelLine(const pModel, pHost, pDate, pFactsSha: string): string;
begin
  Result:= Format('AI-written description -- %s via %s, %s, facts %s, prompt %s. Not verified by drag-lint; the chart is the fact.',
    [pModel, pHost, pDate, pFactsSha, AI_PROMPT_VERSION]);
end;

{ ---- the real transport ---- }

function TAiHttpTransport.Post(const pRequest: TAiRequest): TAiResponse;
begin
  Result:= Default(TAiResponse);
  for var Attempt:= 1 to 2 do
  begin
    var Client:= THTTPClient.Create;
    var Src:= TStringStream.Create(pRequest.Body, TEncoding.UTF8);
    try
      try
        Client.ConnectionTimeout:= pRequest.TimeoutSec * MS_PER_SEC;
        Client.ResponseTimeout:= pRequest.TimeoutSec * MS_PER_SEC;
        var Headers: TNetHeaders:= [TNetHeader.Create('Content-Type', 'application/json')];
        if pRequest.ApiKey <> '' then
          Headers:= Headers + [TNetHeader.Create('Authorization', 'Bearer ' + pRequest.ApiKey)];
        var R:= Client.Post(pRequest.Url, Src, nil, Headers);
        Result.Status:= R.StatusCode;
        Result.Body:= R.ContentAsString(TEncoding.UTF8);
        Result.Error:= '';
        if (Attempt = 1) and ((Result.Status = HTTP_TOO_MANY) or (Result.Status = HTTP_UNAVAILABLE)) then
        begin
          var Wait: Integer;
          if not TryStrToInt(R.HeaderValue['Retry-After'], Wait) then
            Wait:= 1;
          Sleep(Min(Wait, RETRY_AFTER_CAP_SEC) * MS_PER_SEC);
          Continue;
        end;
        Exit;
      except
        on E: Exception do
        begin
          Result.Status:= 0;
          Result.Error:= E.Message;
          Exit;
        end;
      end;
    finally
      Src.Free;
      Client.Free;
    end;
  end;
end;

{ ---- the bundle ---- }

function HtmlEscape(const pText: string): string;
begin
  Result:= pText.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;');
end;

type
  { Renders the [nN] citations of one answer as File.pas:line, a link to the chart's own open-in-IDE anchor when it has one;
    TRegEx.Replace takes a method of object, not a closure. }
  TCiteRenderer = class
  strict private
    FWhere: TDictionary<string, string>;
    FLinks: TMatchCollection;
  public
    constructor Create(const pFactsJson, pPageHtml: string);
    destructor Destroy; override;
    function Evaluate(const pMatch: TMatch): string;
  end;

constructor TCiteRenderer.Create(const pFactsJson, pPageHtml: string);
begin
  inherited Create;
  FWhere:= TDictionary<string, string>.Create;
  var Root:= TJSONObject.ParseJSONValue(pFactsJson);
  try
    var Nodes: TJSONArray:= nil;
    if (Root is TJSONObject) and (Root as TJSONObject).TryGetValue<TJSONArray>('nodes', Nodes) then
      for var Item in Nodes do
      begin
        var Id, F: string;
        var L: Integer:= 0;
        var O:= Item as TJSONObject;
        if O.TryGetValue<string>('id', Id) then
        begin
          O.TryGetValue<string>('file', F);
          O.TryGetValue<Integer>('line', L);
          FWhere.AddOrSetValue(Id, if F = '' then Id else TPath.GetFileName(F.Replace('/', '\')) + ':' + IntToStr(L));
        end;
      end;
  finally
    Root.Free;
  end;
  FLinks:= TRegEx.Matches(pPageHtml, 'HREF="(draglint://open\?file=[^"]*?line=(\d+))"');
end;

destructor TCiteRenderer.Destroy;
begin
  FWhere.Free;
  inherited Destroy;
end;

function TCiteRenderer.Evaluate(const pMatch: TMatch): string;
begin
  Result:= '';
  for var Id in pMatch.Groups[1].Value.Split([',']) do
  begin
    var Spot:= '';
    if not FWhere.TryGetValue(Trim(Id), Spot) then
      Spot:= Trim(Id);
    var Href:= '';
    var Line:= Copy(Spot, Spot.LastIndexOf(':') + 2, MaxInt);
    for var Link in FLinks do
      if (Link.Groups[2].Value = Line) and ContainsText(Link.Groups[1].Value.Replace('\', '/'), Copy(Spot, 1, Spot.LastIndexOf(':'))) then
        Href:= Link.Groups[1].Value;
    Result:= Result + (if Href <> '' then ' <a class="dl-cite" href="' + Href + '">' + HtmlEscape(Spot) + '</a>'
      else ' <span class="dl-cite">' + HtmlEscape(Spot) + '</span>');
  end;
end;

function CitedHtml(const pText, pFactsJson, pPageHtml: string): string;
begin
  var Renderer:= TCiteRenderer.Create(pFactsJson, pPageHtml);
  try
    Result:= TRegEx.Replace(HtmlEscape(pText), '\[(n\d+(?:\s*,\s*n\d+)*)\]', Renderer.Evaluate);
  finally
    Renderer.Free;
  end;
end;

procedure WriteBox(const pBundleDir, pLabel, pText, pFactsJson: string);
begin
  var Page:= TPath.Combine(pBundleDir, 'index.html');
  if not TFile.Exists(Page) then
    Exit;
  var Html:= TFile.ReadAllText(Page, TEncoding.UTF8);
  var Box:= BOX_BEGIN + CRLF + '<div class="dl-ai-description" style="background:#eeeeee;border:1px solid #bbbbbb;padding:8px 12px;margin:10px 0">' +
    '<span style="background:#555555;color:#ffffff;padding:1px 6px;border-radius:3px;font-size:85%">AI-written</span> ' +
    '<em style="font-size:85%">' + HtmlEscape(pLabel) + '</em><p>' + CitedHtml(pText, pFactsJson, Html) + '</p></div>' + CRLF + BOX_END;
  var B:= Html.IndexOf(BOX_BEGIN);
  var E:= Html.IndexOf(BOX_END);
  if (B >= 0) and (E > B) then
    Html:= Copy(Html, 1, B) + Box + Copy(Html, E + Length(BOX_END) + 1, MaxInt)
  else
  begin
    var Body:= Html.LastIndexOf('</body>');
    Html:= if Body >= 0 then Copy(Html, 1, Body) + Box + CRLF + Copy(Html, Body + 1, MaxInt) else Html + CRLF + Box + CRLF;
  end;
  TFile.WriteAllText(Page, Html, TEncoding.UTF8);
end;

procedure WriteMeta(const pBundleDir, pModel, pHost, pFactsSha: string; pWords: Integer);
begin
  var Path:= TPath.Combine(pBundleDir, 'meta.json');
  if not TFile.Exists(Path) then
    Exit;
  var Text:= TFile.ReadAllText(Path, TEncoding.ASCII);
  var Cut:= Pos(META_KEY, Text);
  if Cut > 0 then
    Text:= Copy(Text, 1, Cut - 1) + CRLF + '}' + CRLF
  else
    Text:= Text.TrimRight([#13, #10]) + CRLF;
  var Close:= Text.LastIndexOf('}');
  if Close < 0 then
    Exit;
  var Head:= Text.Substring(0, Close).TrimRight([#13, #10, ' ']);
  var Obj:= '{"provider": "openai", "model": ' + TJSONString.Create(pModel).ToJSON + ', "endpointHost": ' + TJSONString.Create(pHost).ToJSON +
    ', "promptVersion": "' + AI_PROMPT_VERSION + '", "factsSha256": "' + pFactsSha + '", "validated": true, "words": ' + IntToStr(pWords) + '}';
  TFile.WriteAllText(Path, Head + META_KEY + ': ' + Obj + CRLF + '}' + CRLF, TEncoding.ASCII);
end;

function DescribeBundle(const pBundleDir: string; const pCtx: TAiDescribeContext; pDryRun: Boolean;
  const pOut, pErr: TProc<string>): Integer;
begin
  var Refusal:= AiDescribeRefusal(pCtx.Settings);
  if (Refusal <> '') and not (pDryRun and not pCtx.Settings.Enabled and not AiDescribeDisabledByPolicy) then
  begin
    pErr('describe: ' + Refusal);
    Exit(AI_EXIT_SETUP);
  end;
  var FactsPath:= TPath.Combine(pBundleDir, FACTS_JSON);
  if not TFile.Exists(FactsPath) then
  begin
    pErr('describe: ' + FactsPath + ' not found: run `drag-lint ask` first (every bundle holds facts.json)');
    Exit(AI_EXIT_SETUP);
  end;
  var Facts:= TFile.ReadAllText(FactsPath, TEncoding.ASCII);
  if not Facts.Contains('"refusal": null') then
  begin
    pErr('describe: this chart was refused; a refused question is never described');
    Exit(AI_EXIT_FAILED);
  end;
  var Req:= BuildDescribeRequest(pCtx.Settings, Facts);
  var Host:= AiUrlHost(pCtx.Settings.Endpoint);
  var Store:= pCtx.Store;
  if Store = nil then
    Store:= TAiWinCredentialStore.Create;
  var Source: TAiSecretSource;
  var Key:= ResolveAiSecret(Store, AiCredentialTarget(AI_INTEGRATION_DESCRIBE, pCtx.Settings.Endpoint), pCtx.Settings.ApiKeyEnv, Source);
  var Leaks:= PrivacyLeaks(Req.Body);
  if pDryRun then
  begin
    if Refusal <> '' then
      pOut('NOTE a real run would be refused: ' + Refusal);
    pOut('DESTINATION POST ' + Req.Url);
    pOut('Content-Type: application/json');
    pOut(if Key <> '' then 'Authorization: Bearer ***' else 'Authorization: (none: no credential stored for ' + Host + ')');
    pOut('SENT: the fixed prompt ' + AI_PROMPT_VERSION + ', the question name, and the facts packet below (qualified names, units, files, lines, counts; for field-journey also the events of a field with their sides and callees).');
    pOut('NEVER SENT: source text, comments, SQL, DFM values, string constants, absolute paths, the index, user or machine names.');
    if Length(Leaks) > 0 then
      pOut('PRIVACY GUARD FAILED: the request carries ' + string.Join(', ', Leaks) + '; a real run would be refused');
    pOut('BODY ' + Req.Body);
    Exit(if Length(Leaks) > 0 then AI_EXIT_FAILED else AI_EXIT_OK);
  end;
  if Length(Leaks) > 0 then
  begin
    pErr('describe: refused before sending: the request carries ' + string.Join(', ', Leaks));
    Exit(AI_EXIT_FAILED);
  end;
  if (Key = '') and not IsLoopbackHost(Host) then
  begin
    pErr('describe: no credential for ' + Host + ': run `drag-lint ai-credential set --integration ' + AI_INTEGRATION_DESCRIBE +
      ' --endpoint ' + pCtx.Settings.Endpoint + '` (or set ' + pCtx.Settings.ApiKeyEnv + ' for a headless run)');
    Exit(AI_EXIT_SETUP);
  end;
  Req.ApiKey:= Key;
  var Transport:= pCtx.Transport;
  if Transport = nil then
    Transport:= TAiHttpTransport.Create;
  var Resp:= Transport.Post(Req);
  if Resp.Error <> '' then
  begin
    pErr('describe: ' + Host + ' did not answer: ' + Resp.Error);
    Exit(AI_EXIT_FAILED);
  end;
  if (Resp.Status < HTTP_OK_FIRST) or (Resp.Status > HTTP_OK_LAST) then
  begin
    pErr(Format('describe: %s answered HTTP %d', [Host, Resp.Status]));
    Exit(AI_EXIT_FAILED);
  end;
  var Answer, Model: string;
  if not ParseChatResponse(Resp.Body, Answer, Model) then
  begin
    pErr('describe: ' + Host + ' did not return an OpenAI-style chat completion');
    Exit(AI_EXIT_FAILED);
  end;
  var V:= ValidateDescription(Answer, Facts);
  if not V.Ok then
  begin
    pErr('describe: the answer was rejected, nothing was written: ' + V.Reason);
    Exit(AI_EXIT_FAILED);
  end;
  if Model = '' then
    Model:= pCtx.Settings.Model;
  var Sha:= Copy(FactsSha256(Facts), 1, SHA_SHORT);
  var LabelLine:= AiLabelLine(Model, Host, FormatDateTime('yyyy-mm-dd', Now), Sha);
  TFile.WriteAllText(TPath.Combine(pBundleDir, AI_DESCRIPTION_MD), LabelLine + CRLF + CRLF + V.Text + CRLF, TEncoding.ASCII);
  WriteBox(pBundleDir, LabelLine, V.Text, Facts);
  WriteMeta(pBundleDir, Model, Host, FactsSha256(Facts), V.Words);
  pOut(LabelLine);
  pOut(V.Text);
  Result:= AI_EXIT_OK;
end;

initialization
  GParseCount:= 0;

finalization
  FreeAndNil(GSettingsCache);

end.
