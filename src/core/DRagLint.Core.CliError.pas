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
  /// <summary>Reason: a file the command must write is write-protected or held by another program (exit 2). Key: file.</summary>
  CLI_ERR_WRITE_PROTECTED = 'write-protected';
  /// <summary>Reason: a write failed after the change had begun (exit 2: every file has its old text again; 3: a file has not, the
  /// message names it). Key: file.</summary>
  CLI_ERR_WRITE_FAILED = 'write-failed';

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
/// <para>Called from: DRagLint.CLI.Compare.CompareEmit (DRagLint.CLI.Compare.pas), DRagLint.CLI.Repo.RefusedOrmFlag (DRagLint.CLI.Repo.pas), DRagLint.CLI.RunCommand (DRagLint.CLI.pas), DRagLint.CLI.Unreadable.RefusedForUnreadable (DRagLint.CLI.Unreadable.pas), DRagLint.CLI.Workspace.DoMenuDrift (DRagLint.CLI.Workspace.pas) (+2 more)</para>
/// <para>Calls: DRagLint.Core.CliError.CliErrorLine, Writeln</para>
/// <seealso cref="DRagLint.Core.CliError.CliErrorLine"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure WriteCliError(const pReason, pMessage: string; pAsJson: Boolean; const pKey, pValue: string);

type
  /// <summary>The options a verb takes.</summary>
  /// <param name="pVerb">The first word of the command line, e.g. font-report.</param>
  /// <returns>--db, --json, ...; empty for a name that is no verb.</returns>
  TVerbOptions = function(const pVerb: string): TArray<string>;

/// <summary>Says where WriteUnknownOption finds the options of a verb.</summary>
/// <param name="pOptions">The generated list of the registry (DRagLint.CLI.HelpText.VerbOptions).</param>
procedure SetVerbOptions(pOptions: TVerbOptions);

/// <summary>The sentence about an option the verb does not take.</summary>
/// <param name="pFlag">The option as typed; a remark in brackets may follow it.</param>
/// <param name="pVerb">The verb.</param>
/// <returns>`unknown option --db for font-report`; `option --db of query needs a value` for an option the verb takes that stands without its value; never for one that comes with a remark</returns>
function UnknownOptionText(const pFlag, pVerb: string): string;

/// <summary>Writes the line with the options of a verb to stderr.</summary>
/// <param name="pVerb">The verb; nothing is written when no list is known for it.</param>
procedure WriteOptionsOf(const pVerb: string);

/// <summary>Reports an option the verb of this command line does not take.</summary>
/// <param name="pFlag">The option as typed; a remark in brackets may follow it.</param>
/// <remarks>stderr: `error[unknown-flag]: unknown option --db for font-report` and a line with the options of the verb; with --json one object with error,
/// message, flag and options. The caller exits 3 (owner ruling A14).</remarks>
procedure WriteUnknownOption(const pFlag: string);

/// <summary>Reports the first option of this command line whose value is empty ("").</summary>
/// <param name="pTakeValue">The options that take a value; an empty argument behind another option is ignored, as before.</param>
/// <returns>True when one was reported: nothing may be done, the next argument would be read as the value.</returns>
/// <remarks>An empty value of --enable and --disable means "none" and is good when an option or nothing follows. The report is that of
/// WriteUnknownOption.</remarks>
function EmptyValueRefused(const pTakeValue: TArray<string>): Boolean;

/// <summary>True when --json appears among the raw command-line tokens (ParseArgs may not have finished).</summary>
/// <returns>True if any ParamStr is exactly --json.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Metrics.RunMetricsVerb (DRagLint.CLI.Metrics.pas), DRagLint.CLI.Repo.RefusedOrmFlag (DRagLint.CLI.Repo.pas), DRagLint.CLI.RunCommand (DRagLint.CLI.pas), DRagLint.CLI.Unreadable.BeginReadWatch (DRagLint.CLI.Unreadable.pas), DRagLint.CLI.Unreadable.RefusedForUnreadable (DRagLint.CLI.Unreadable.pas) (+3 more)</para>
/// <para>Calls: ParamCount, ParamStr</para>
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
  System.SysUtils, System.JSON, System.StrUtils, System.Generics.Collections, DRagLint.Core.CmdArgs;

var
  GLastReason : string;
  GLastMessage: string;
  GVerbOptions: TVerbOptions = nil;

procedure SetVerbOptions(pOptions: TVerbOptions);
begin
  GVerbOptions:= pOptions;
end;

{ the option without the remark behind it }
function FlagOf(const pFlag: string): string;
begin
  var Blank:= pFlag.IndexOf(' ');
  Result:= if Blank < 0 then pFlag else pFlag.Substring(0, Blank);
end;

function OptionsOf(const pVerb: string): TArray<string>;
begin
  Result:= if Assigned(GVerbOptions) then GVerbOptions(pVerb) else nil;
end;

{ The option stands on the command line without a value: at the end, or before the next option. }
function StandsAlone(const pFlag: string): Boolean;
begin
  for var I:= 1 to ParamCount do
    if ParamStr(I) = pFlag then Exit((I = ParamCount) or ParamStr(I + 1).StartsWith('--'));
  Result:= False;
end;

function UnknownOptionText(const pFlag, pVerb: string): string;
begin
  var Flag:= FlagOf(pFlag);
  { a remark says which commands take the option: this one does not, with or without a value }
  if (Flag = pFlag) and (TArray.IndexOf<string>(OptionsOf(pVerb), Flag) >= 0) and StandsAlone(Flag) then Exit(Format('option %s of %s needs a value', [Flag, pVerb]));
  Result:= Format('unknown option %s for %s', [Flag, pVerb]) + pFlag.Substring(Length(Flag));
end;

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

procedure WriteOptionsOf(const pVerb: string);
begin
  var Options:= OptionsOf(pVerb);
  if Options <> nil then Writeln(ErrOutput, 'options of ', pVerb, ': ', string.Join(', ', Options));
end;

{ pFlag is the option in the JSON object }
procedure WriteOptionError(const pFlag, pText: string);
begin
  var Verb:= ParamStr(1);
  if not CommandLineWantsJson then
  begin
    WriteCliError(CLI_ERR_UNKNOWN_FLAG, pText, False, '', '');
    WriteOptionsOf(Verb);
    Exit;
  end;
  GLastReason := CLI_ERR_UNKNOWN_FLAG;
  GLastMessage:= pText;
  var O:= TJSONObject.Create;
  try
    O.AddPair('error', CLI_ERR_UNKNOWN_FLAG);
    O.AddPair('message', pText);
    O.AddPair('flag', pFlag);
    var List:= TJSONArray.Create;
    O.AddPair('options', List);
    for var Option in OptionsOf(Verb) do List.Add(Option);
    Writeln(ErrOutput, O.ToJSON);
  finally
    O.Free;
  end;
end;

procedure WriteUnknownOption(const pFlag: string);
begin
  WriteOptionError(FlagOf(pFlag), UnknownOptionText(pFlag, ParamStr(1)));
end;

function EmptyValueRefused(const pTakeValue: TArray<string>): Boolean;
begin
  var Words:= ArgumentsWithEmptyOnes;
  for var I:= 2 to High(Words) do
  begin
    if (Words[I] <> '') or not MatchStr(Words[I - 1], pTakeValue) then Continue;
    if MatchStr(Words[I - 1], ['--enable', '--disable']) and ((I = High(Words)) or Words[I + 1].StartsWith('--')) then Continue;
    WriteOptionError(Words[I - 1], Format('option %s of %s needs a value: the one given is empty', [Words[I - 1], ParamStr(1)]));
    Exit(True);
  end;
  Result:= False;
end;

function CommandLineWantsJson: Boolean;
begin
  for var I:= 1 to ParamCount do
    if ParamStr(I) = '--json' then Exit(True);
  Result:= False;
end;

end.
