unit DRagLint.Core.CliError;

/// <summary>The machine-readable REASON behind a CLI exit that shares its exit code with another
/// cause (owner ruling 2026-10-25, walkthrough row A14).</summary>
/// <remarks>
/// <para>Exit codes are unchanged: an unknown verb exits 2, an unknown flag exits 3 (the code
/// menu-tree / menu-drift / ask use for a stale index). A consumer such as featuregen tells them
/// apart by the reason: with --json one JSON object on stderr,
/// {"error":"unknown-flag","message":"...","flag":"--x"}; without --json a stderr line whose first
/// token is error[unknown-flag]:. Reasons: unknown-verb, unknown-flag, stale-index.</para>
/// <para>`ask` and `compare` keep their own stale prose (ask-report: / ERROR:) and add the
/// stale-index line after it; compare --format json writes the JSON object form.</para>
/// <para>stdout is never touched, so a --json verb's stdout stays clean (run_json_error_stdout.ps1).</para>
/// </remarks>

interface

const
  /// <summary>Reason: the first positional token is not a verb (exit 2).</summary>
  CLI_ERR_UNKNOWN_VERB = 'unknown-verb';
  /// <summary>Reason: an argument no flag of the verb accepts (exit 3).</summary>
  CLI_ERR_UNKNOWN_FLAG = 'unknown-flag';
  /// <summary>Reason: an index a file of which changed since it was built (exit 3).</summary>
  CLI_ERR_STALE_INDEX = 'stale-index';
  /// <summary>Reason: a profile name, from --profile or a settings file, that does not exist (exit 2).</summary>
  CLI_ERR_UNKNOWN_PROFILE = 'unknown-profile';
  /// <summary>Reason: a file the command needs is there and could not be read, e.g. another program holds it (exit 2);
  /// also the note of a read-only command that left such a file out of its answer. Key: file.</summary>
  CLI_ERR_UNREADABLE_FILE = 'unreadable-file';
  /// <summary>Reason: a settings file of the run could not be read; nothing was done (exit 2). Key: file.</summary>
  CLI_ERR_UNREADABLE_SETTINGS = 'unreadable-settings';

/// <summary>Formats the reason line: one JSON object when pAsJson, else a line starting error[reason]:.</summary>
/// <param name="pReason">One of the CLI_ERR_ constants.</param>
/// <param name="pMessage">Human text, appended after the stable token (text) or as "message" (JSON).</param>
/// <param name="pAsJson">True for the JSON object form.</param>
/// <param name="pKey">Optional extra JSON member name (e.g. 'flag', 'verb'); '' for none.</param>
/// <param name="pValue">The extra member's value.</param>
/// <returns>The single line, without a line terminator.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.AskVerb.RunAsk (DRagLint.Charts.AskVerb.pas), DRagLint.Core.CliError.WriteCliError (DRagLint.Core.CliError.pas)</para>
/// <para>Calls: System.JSON.TJSONAncestor.ToJSON/0, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
/// <para>Returns: O.ToJSON</para>
/// <seealso cref="System.JSON.TJSONAncestor.ToJSON"/>
/// <seealso cref="System.JSON.TJSONObject.AddPair"/>
/// <seealso cref="System.JSON.TJSONObject.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CliErrorLine(const pReason, pMessage: string; pAsJson: Boolean; const pKey, pValue: string): string;

/// <summary>Writes CliErrorLine to stderr. Never writes stdout.</summary>
/// <param name="pReason">One of the CLI_ERR_ constants.</param>
/// <param name="pMessage">Human text.</param>
/// <param name="pAsJson">True for the JSON object form.</param>
/// <param name="pKey">Optional extra JSON member name; '' for none.</param>
/// <param name="pValue">The extra member's value.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Compare.CompareEmit (DRagLint.CLI.Compare.pas), DRagLint.CLI.Coverage.RunCoverageVerb (DRagLint.CLI.Coverage.pas), DRagLint.CLI.Data.RunDataVerb (DRagLint.CLI.Data.pas), DRagLint.CLI.DataModule.RunDataModuleVerb (DRagLint.CLI.DataModule.pas), DRagLint.CLI.Explorer.RunExplorerVerb (DRagLint.CLI.Explorer.pas) (+11 more)</para>
/// <para>Calls: DRagLint.Core.CliError.CliErrorLine, Writeln</para>
/// <seealso cref="DRagLint.Core.CliError.CliErrorLine"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure WriteCliError(const pReason, pMessage: string; pAsJson: Boolean; const pKey, pValue: string);

/// <summary>True when --json appears among the raw command-line tokens (ParseArgs may not have finished).</summary>
/// <returns>True if any ParamStr is exactly --json.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Coverage.RunCoverageVerb (DRagLint.CLI.Coverage.pas), DRagLint.CLI.Data.RunDataVerb (DRagLint.CLI.Data.pas), DRagLint.CLI.DataModule.RunDataModuleVerb (DRagLint.CLI.DataModule.pas), DRagLint.CLI.Explorer.RunExplorerVerb (DRagLint.CLI.Explorer.pas), DRagLint.CLI.HappensBefore.RunHappensBeforeVerb (DRagLint.CLI.HappensBefore.pas) (+8 more)</para>
/// <para>Calls: ParamStr</para>
/// <para>Returns: False</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CommandLineWantsJson: Boolean;

/// <summary>Forgets the reason of an earlier command's error.</summary>
procedure ClearLastCliError;

/// <summary>Keeps a line a verb wrote to stderr in place of its answer.</summary>
/// <param name="pMessage">The line, as written.</param>
procedure NoteCliMessage(const pMessage: string);

/// <summary>The reason of the last WriteCliError of this command.</summary>
/// <returns>A CLI_ERR_ value; '' when none was written.</returns>
function LastCliErrorReason: string;

/// <summary>The message of the last WriteCliError of this command.</summary>
/// <returns>The text; '' when none was written.</returns>
function LastCliErrorMessage: string;

implementation

uses
  System.SysUtils, System.JSON;

var
  GLastReason : string;
  GLastMessage: string;

procedure ClearLastCliError;
begin
  GLastReason := '';
  GLastMessage:= '';
end;

procedure NoteCliMessage(const pMessage: string);
begin
  GLastMessage:= pMessage;
end;

function LastCliErrorReason: string;
begin
  Result:= GLastReason;
end;

function LastCliErrorMessage: string;
begin
  Result:= GLastMessage;
end;

function CliErrorLine(const pReason, pMessage: string; pAsJson: Boolean; const pKey, pValue: string): string;
begin
  if not pAsJson then Exit('error[' + pReason + ']: ' + pMessage);
  var O:= TJSONObject.Create;
  try
    O.AddPair('error', pReason);
    O.AddPair('message', pMessage);
    if pKey <> '' then O.AddPair(pKey, pValue);
    Result:= O.ToJSON;
  finally
    O.Free;
  end;
end;

procedure WriteCliError(const pReason, pMessage: string; pAsJson: Boolean; const pKey, pValue: string);
begin
  GLastReason := pReason;
  GLastMessage:= pMessage;
  Writeln(ErrOutput, CliErrorLine(pReason, pMessage, pAsJson, pKey, pValue));
end;

function CommandLineWantsJson: Boolean;
begin
  for var I:= 1 to ParamCount do
    if ParamStr(I) = '--json' then Exit(True);
  Result:= False;
end;

end.
