unit DRagLint.Ai.Verbs;

(* The two command-line verbs of the AI description layer (spec section 8 / 7a):

    drag-lint describe --bundle <folder> [--dry-run]
    drag-lint ai-credential set|clear|status --integration describe --endpoint <url>

  Both parse their own arguments (CLI.pas lists them as self-parsing). `describe` writes a labelled description beside an
  existing chart bundle from its facts.json; `ai-credential` manages the ONE shared AI credential in Windows Credential
  Manager. The secret of `set` is read from a prompt (no echo) or from stdin, NEVER from argv, which shows in process
  lists. Exit codes: 0 done, 1 the model path failed / nothing stored, 2 usage or refused before any connection. *)

interface

uses
  System.SysUtils, DRagLint.Ai.Credentials;

const
  /// <summary>The flags of the describe verb (docs-sync guard, check 9).</summary>
  DESCRIBE_FLAG_NAMES: array[0..3] of string = ('--bundle', '--dry-run', '--help', '-h');
  /// <summary>The flags of the ai-credential verb (docs-sync guard, check 9).</summary>
  AI_CREDENTIAL_FLAG_NAMES: array[0..1] of string = ('--integration', '--endpoint');

/// <summary>Runs `ai-credential` against a store.</summary>
/// <param name="pArgv">The tokens after the verb: set|clear|status, --integration, --endpoint.</param>
/// <param name="pStore">The store (tests pass a memory store).</param>
/// <param name="pReadSecret">Reads the secret for `set`.</param>
/// <param name="pOut">Receives stdout lines.</param>
/// <param name="pErr">Receives stderr lines.</param>
/// <returns>0 done (status: a credential exists, in the store or the environment); 1 status finds none; 2 usage.</returns>
/// <remarks>No line ever contains the secret.</remarks>
function RunAiCredential(const pArgv: TArray<string>; const pStore: IAiCredentialStore; const pReadSecret: TFunc<string>;
  const pOut, pErr: TProc<string>): Integer;

/// <summary>Runs `describe` from the process command line.</summary>
/// <returns>The exit code (DRagLint.Ai.Describe AI_EXIT_*).</returns>
function RunDescribeVerbFromCommandLine: Integer;

/// <summary>Runs `ai-credential` from the process command line (real Credential Manager, secret from prompt or stdin).</summary>
/// <returns>The exit code.</returns>
function RunAiCredentialVerbFromCommandLine: Integer;

implementation

uses
  DRagLint.Core.CliError,
  Winapi.Windows, System.StrUtils, DRagLint.Ai.Describe, DRagLint.Charts.Tools;

const
  ENDPOINT_FLAG = '--endpoint';
  INTEGRATION_FLAG = '--integration';
  KNOWN_INTEGRATIONS: array[0..0] of string = (AI_INTEGRATION_DESCRIBE);

function EnvOfIntegration(const pIntegration: string): string;
begin
  Result:= if pIntegration = AI_INTEGRATION_DESCRIBE then AI_ENV_DESCRIBE else '';
end;

function CredentialUsage: TArray<string>;
begin
  Result:= ['Usage: drag-lint ai-credential set|clear|status --integration describe [--endpoint <url>]',
    '  The key lives in Windows Credential Manager (target drag-lint/ai/<integration>/<endpoint host>); `set` reads it from a',
    '  prompt or stdin, never from the command line. ' + AI_ENV_DESCRIBE + ' is only the headless fallback (less secure).'];
end;

function RunAiCredential(const pArgv: TArray<string>; const pStore: IAiCredentialStore; const pReadSecret: TFunc<string>;
  const pOut, pErr: TProc<string>): Integer;
var
  Action, Integration, Endpoint: string;
begin
  Action:= '';
  Integration:= '';
  Endpoint:= AI_DEFAULT_ENDPOINT;
  var I:= 0;
  while I <= High(pArgv) do
  begin
    var A:= pArgv[I];
    if (A = INTEGRATION_FLAG) and (I < High(pArgv)) then
    begin
      Inc(I);
      Integration:= LowerCase(pArgv[I]);
    end
    else if (A = ENDPOINT_FLAG) and (I < High(pArgv)) then
    begin
      Inc(I);
      Endpoint:= pArgv[I];
    end
    else if (Action = '') and MatchStr(A, ['set', 'clear', 'status']) then
      Action:= A
    else
    begin
      pErr('ai-credential: ' + if A.StartsWith('-') then UnknownOptionText(A, 'ai-credential') else 'unexpected argument: ' + A);
      for var L in CredentialUsage do pErr(L);
      Exit(2);
    end;
    Inc(I);
  end;
  if (Action = '') or not MatchStr(Integration, KNOWN_INTEGRATIONS) then
  begin
    pErr('ai-credential: name the action (set|clear|status) and --integration ' + AI_INTEGRATION_DESCRIBE);
    for var L in CredentialUsage do pErr(L);
    Exit(2);
  end;
  var Target:= AiCredentialTarget(Integration, Endpoint);
  try
    if Action = 'set' then
    begin
      var Secret:= Trim(pReadSecret());
      if Secret = '' then
      begin
        pErr('ai-credential: no key given; nothing stored');
        Exit(2);
      end;
      pStore.Put(Target, Secret);
      pOut('stored in Windows Credential Manager as ' + Target);
      Exit(0);
    end;
    if Action = 'clear' then
    begin
      pOut(if pStore.Delete(Target) then 'removed ' + Target else 'nothing stored for ' + Target);
      Exit(0);
    end;
    var Source: TAiSecretSource;
    ResolveAiSecret(pStore, Target, EnvOfIntegration(Integration), Source);
    case Source of
      assStore: pOut('a key is stored in Windows Credential Manager (' + Target + ')');
      assEnv  : pOut('no stored key; the environment variable ' + EnvOfIntegration(Integration) + ' is set (less secure; headless fallback)');
    else
      pOut('no key for ' + Target + ' (a local endpoint needs none)');
    end;
    Result:= if Source = assNone then 1 else 0;
  except
    on E: EAiCredential do
    begin
      pErr('ai-credential: ' + E.Message);
      Result:= 1;
    end;
  end;
end;

function ReadSecretFromConsole: string;
var
  Mode: DWORD;
begin
  var Stdin:= GetStdHandle(STD_INPUT_HANDLE);
  if GetConsoleMode(Stdin, Mode) then
  begin
    Write('Key (not shown): ');
    SetConsoleMode(Stdin, Mode and not ENABLE_ECHO_INPUT);
    try
      ReadLn(Result);
    finally
      SetConsoleMode(Stdin, Mode);
      Writeln;
    end;
  end
  else
    ReadLn(Result);
end;

function RunAiCredentialVerbFromCommandLine: Integer;
begin
  var Argv: TArray<string>:= nil;
  for var I:= 2 to ParamCount do Argv:= Argv + [ParamStr(I)];
  var Store: IAiCredentialStore:= TAiWinCredentialStore.Create; { a variable: an object created in the argument of a const interface parameter is never freed }
  Result:= RunAiCredential(Argv, Store, ReadSecretFromConsole,
    procedure(pLine: string)
    begin
      Writeln(pLine);
    end,
    procedure(pLine: string)
    begin
      Writeln(ErrOutput, pLine);
    end);
end;

function RunDescribeVerbFromCommandLine: Integer;
begin
  var Bundle:= '';
  var DryRun:= False;
  var I:= 2;
  while I <= ParamCount do
  begin
    var A:= ParamStr(I);
    if (A = DESCRIBE_FLAG_NAMES[0]) and (I < ParamCount) then
    begin
      Inc(I);
      Bundle:= ParamStr(I);
    end
    else if A = DESCRIBE_FLAG_NAMES[1] then
      DryRun:= True
    else
    begin
      if (A <> DESCRIBE_FLAG_NAMES[2]) and (A <> DESCRIBE_FLAG_NAMES[3]) then
        Writeln(ErrOutput, 'describe: ' + if A.StartsWith('-') then UnknownOptionText(A, 'describe') else 'unexpected argument: ' + A);
      Writeln(ErrOutput, 'Usage: drag-lint describe --bundle <folder> [--dry-run]');
      Writeln(ErrOutput, '  Writes a labelled AI description (description.ai.md, a box in index.html, meta.json) beside a chart bundle,');
      Writeln(ErrOutput, '  from its facts.json. Off by default: needs aiDescribe.enabled in settings.json. --dry-run prints what would be sent.');
      Exit(if (A = DESCRIBE_FLAG_NAMES[2]) or (A = DESCRIBE_FLAG_NAMES[3]) then 0 else 2);
    end;
    Inc(I);
  end;
  if Bundle = '' then
  begin
    Writeln(ErrOutput, 'describe: name the bundle: drag-lint describe --bundle <folder>');
    Exit(2);
  end;
  var Ctx:= Default(TAiDescribeContext);
  var Err: string;
  Ctx.Settings:= LoadAiDescribeSettingsCached(DragLintSettingsPath, Err);
  if Err <> '' then
  begin
    Writeln(ErrOutput, 'describe: ' + Err);
    Exit(2);
  end;
  Result:= DescribeBundle(ExpandFileName(Bundle), Ctx, DryRun,
    procedure(pLine: string)
    begin
      Writeln(pLine);
    end,
    procedure(pLine: string)
    begin
      Writeln(ErrOutput, pLine);
    end);
end;

end.
