unit DRagLint.Ai.Credentials;

(* The ONE credential layer of every drag-lint AI integration (spec docs\superpowers\specs\2026-12-21-ai-chart-description-design.md
  section 7a, owner 2026-12-20): Windows Credential Manager is THE store; an environment variable is only the headless / CI
  fallback. Designed once, so a later AI feature names its integration and reuses all of it.

  A secret is never written to settings.json, a log, meta.json, a bundle, dry-run output or an exception message: this unit
  hands a secret only to the caller that asked for it, and every message it builds names the TARGET, never the secret.

  Lookup order (ResolveAiSecret): Credential Manager entry, then the integration's environment variable, then none. *)

interface

uses
  System.SysUtils, System.Generics.Collections;

type
  /// <summary>Where ResolveAiSecret found a secret.</summary>
  TAiSecretSource = (assNone, assStore, assEnv);

  /// <summary>A store of AI secrets, keyed by target name.</summary>
  /// <remarks>Implementations: TAiMemoryCredentialStore (tests) and TAiWinCredentialStore (Windows Credential Manager).
  /// A secret is returned only by Get; Exists never returns it.</remarks>
  IAiCredentialStore = interface
    ['{6D1C2E54-8B0A-4F3E-9A71-5B2C0E8D4A19}']
    /// <summary>Reads one secret.</summary>
    /// <param name="pTarget">The target name (AiCredentialTarget).</param>
    /// <returns>The secret, or '' when none is stored.</returns>
    function Get(const pTarget: string): string;
    /// <summary>Stores (or replaces) one secret.</summary>
    /// <param name="pTarget">The target name.</param>
    /// <param name="pSecret">The secret; must not be empty.</param>
    /// <exception cref="EAiCredential">The store refused the write; the message names the target, never the secret.</exception>
    procedure Put(const pTarget, pSecret: string);
    /// <summary>Removes one secret.</summary>
    /// <param name="pTarget">The target name.</param>
    /// <returns>True when an entry was removed, False when there was none.</returns>
    function Delete(const pTarget: string): Boolean;
    /// <summary>Whether a secret is stored under the target.</summary>
    /// <param name="pTarget">The target name.</param>
    /// <returns>True when Get would return a secret.</returns>
    function Exists(const pTarget: string): Boolean;
  end;

  /// <summary>The credential layer could not do what was asked.</summary>
  EAiCredential = class(Exception);

  /// <summary>An in-memory store: tests, and any caller that must not touch the machine.</summary>
  TAiMemoryCredentialStore = class(TInterfacedObject, IAiCredentialStore)
  strict private
    FItems: TDictionary<string, string>;
  public
    /// <summary>Constructor: creates an empty store.</summary>
    constructor Create;
    /// <summary>Frees the entries.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Get(const pTarget: string): string;
    /// <inheritdoc/>
    procedure Put(const pTarget, pSecret: string);
    /// <inheritdoc/>
    function Delete(const pTarget: string): Boolean;
    /// <inheritdoc/>
    function Exists(const pTarget: string): Boolean;
  end;

  /// <summary>The Windows Credential Manager backend: a generic credential, per user and per machine, never roaming.</summary>
  /// <remarks>CredReadW / CredWriteW / CredDeleteW of advapi32; persistence CRED_PERSIST_LOCAL_MACHINE (kept on this machine,
  /// not roamed to others). The secret is stored as UTF-16 text in the credential blob.</remarks>
  TAiWinCredentialStore = class(TInterfacedObject, IAiCredentialStore)
  public
    /// <inheritdoc/>
    function Get(const pTarget: string): string;
    /// <inheritdoc/>
    procedure Put(const pTarget, pSecret: string);
    /// <inheritdoc/>
    function Delete(const pTarget: string): Boolean;
    /// <inheritdoc/>
    function Exists(const pTarget: string): Boolean;
  end;

const
  /// <summary>The integration name of the AI chart description layer.</summary>
  AI_INTEGRATION_DESCRIBE = 'describe';
  /// <summary>The environment variable the description layer falls back on (CI, headless).</summary>
  AI_ENV_DESCRIBE = 'DRAGLINT_AI_KEY';

/// <summary>The target name of one integration's credential at one endpoint.</summary>
/// <param name="pIntegration">The integration name, e.g. 'describe'.</param>
/// <param name="pEndpoint">The endpoint URL; only its host (lower case, no port) enters the name.</param>
/// <returns>drag-lint/ai/&lt;integration&gt;/&lt;host&gt;, e.g. drag-lint/ai/describe/localhost.</returns>
function AiCredentialTarget(const pIntegration, pEndpoint: string): string;

/// <summary>The host of a URL, lower case, without scheme, port, path or user info.</summary>
/// <param name="pUrl">A URL such as http://localhost:11434/v1; a bare host is accepted.</param>
/// <returns>The host; '' when the text names none.</returns>
function AiUrlHost(const pUrl: string): string;

/// <summary>Finds a secret: the store first, then the environment variable, then none.</summary>
/// <param name="pStore">The credential store; nil skips it.</param>
/// <param name="pTarget">The target name (AiCredentialTarget).</param>
/// <param name="pEnvName">The fallback environment variable; '' skips it.</param>
/// <param name="pSource">Where the secret came from.</param>
/// <returns>The secret, or '' when neither holds one.</returns>
function ResolveAiSecret(const pStore: IAiCredentialStore; const pTarget, pEnvName: string; out pSource: TAiSecretSource): string;

implementation

uses
  Winapi.Windows;

function AiUrlHost(const pUrl: string): string;
begin
  var S:= Trim(pUrl);
  var P:= Pos('://', S);
  if P > 0 then
    S:= Copy(S, P + Length('://'), MaxInt);
  var Cut:= S.IndexOfAny(['/', '?', '#']);
  if Cut >= 0 then
    S:= Copy(S, 1, Cut);
  var At:= S.LastIndexOf('@');
  if At >= 0 then
    S:= Copy(S, At + 2, MaxInt);
  if S.StartsWith('[') then
  begin
    var Close:= S.IndexOf(']');
    if Close > 0 then
      Exit(LowerCase(Copy(S, 2, Close - 1)));
  end;
  var Colon:= S.IndexOf(':');
  if Colon >= 0 then
    S:= Copy(S, 1, Colon);
  Result:= LowerCase(S);
end;

function AiCredentialTarget(const pIntegration, pEndpoint: string): string;
begin
  Result:= 'drag-lint/ai/' + LowerCase(Trim(pIntegration)) + '/' + AiUrlHost(pEndpoint);
end;

function ResolveAiSecret(const pStore: IAiCredentialStore; const pTarget, pEnvName: string; out pSource: TAiSecretSource): string;
begin
  pSource:= assNone;
  Result:= '';
  if pStore <> nil then
    Result:= pStore.Get(pTarget);
  if Result <> '' then
  begin
    pSource:= assStore;
    Exit;
  end;
  if pEnvName <> '' then
    Result:= GetEnvironmentVariable(pEnvName);
  if Result <> '' then
    pSource:= assEnv;
end;

{ TAiMemoryCredentialStore }

constructor TAiMemoryCredentialStore.Create;
begin
  inherited Create;
  FItems:= TDictionary<string, string>.Create;
end;

destructor TAiMemoryCredentialStore.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TAiMemoryCredentialStore.Get(const pTarget: string): string;
begin
  if not FItems.TryGetValue(pTarget, Result) then
    Result:= '';
end;

procedure TAiMemoryCredentialStore.Put(const pTarget, pSecret: string);
begin
  if pSecret = '' then
    raise EAiCredential.CreateFmt('no secret given for %s', [pTarget]);
  FItems.AddOrSetValue(pTarget, pSecret);
end;

function TAiMemoryCredentialStore.Delete(const pTarget: string): Boolean;
begin
  Result:= FItems.ContainsKey(pTarget);
  FItems.Remove(pTarget);
end;

function TAiMemoryCredentialStore.Exists(const pTarget: string): Boolean;
begin
  Result:= FItems.ContainsKey(pTarget);
end;

{ TAiWinCredentialStore }

type
  PCredentialW = ^TCredentialW;
  TCredentialW = record
    Flags: DWORD;
    CredType: DWORD;
    TargetName: PWideChar;
    Comment: PWideChar;
    LastWritten: TFileTime;
    CredentialBlobSize: DWORD;
    CredentialBlob: PByte;
    Persist: DWORD;
    AttributeCount: DWORD;
    Attributes: Pointer;
    TargetAlias: PWideChar;
    UserName: PWideChar;
  end;

const
  CRED_TYPE_GENERIC = 1;
  CRED_PERSIST_LOCAL_MACHINE = 2;
  ERROR_NOT_FOUND_CRED = 1168;

function CredReadW(pTargetName: PWideChar; pType, pFlags: DWORD; out pCredential: PCredentialW): BOOL; stdcall;
  external advapi32 name 'CredReadW';
function CredWriteW(var pCredential: TCredentialW; pFlags: DWORD): BOOL; stdcall; external advapi32 name 'CredWriteW';
function CredDeleteW(pTargetName: PWideChar; pType, pFlags: DWORD): BOOL; stdcall; external advapi32 name 'CredDeleteW';
procedure CredFree(pBuffer: Pointer); stdcall; external advapi32 name 'CredFree';

function TAiWinCredentialStore.Get(const pTarget: string): string;
var
  Cred: PCredentialW;
begin
  Result:= '';
  if not CredReadW(PWideChar(pTarget), CRED_TYPE_GENERIC, 0, Cred) then
    Exit;
  try
    if Cred.CredentialBlobSize > 0 then
      SetString(Result, PWideChar(Cred.CredentialBlob), Cred.CredentialBlobSize div SizeOf(WideChar));
  finally
    CredFree(Cred);
  end;
end;

procedure TAiWinCredentialStore.Put(const pTarget, pSecret: string);
var
  Cred: TCredentialW;
begin
  if pSecret = '' then
    raise EAiCredential.CreateFmt('no secret given for %s', [pTarget]);
  Cred:= Default(TCredentialW);
  Cred.CredType:= CRED_TYPE_GENERIC;
  Cred.TargetName:= PWideChar(pTarget);
  Cred.CredentialBlobSize:= Length(pSecret) * SizeOf(WideChar);
  Cred.CredentialBlob:= PByte(PWideChar(pSecret));
  Cred.Persist:= CRED_PERSIST_LOCAL_MACHINE;
  Cred.UserName:= 'drag-lint';
  if not CredWriteW(Cred, 0) then
    raise EAiCredential.CreateFmt('Windows Credential Manager refused the entry %s (error %d)', [pTarget, GetLastError]);
end;

function TAiWinCredentialStore.Delete(const pTarget: string): Boolean;
begin
  Result:= CredDeleteW(PWideChar(pTarget), CRED_TYPE_GENERIC, 0);
  if not Result and (GetLastError <> ERROR_NOT_FOUND_CRED) then
    raise EAiCredential.CreateFmt('Windows Credential Manager could not remove the entry %s (error %d)', [pTarget, GetLastError]);
end;

function TAiWinCredentialStore.Exists(const pTarget: string): Boolean;
var
  Cred: PCredentialW;
begin
  Result:= CredReadW(PWideChar(pTarget), CRED_TYPE_GENERIC, 0, Cred);
  if Result then
    CredFree(Cred);
end;

end.
