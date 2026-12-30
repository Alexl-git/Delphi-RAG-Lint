unit DRagLint.Console.Show;

/// <summary>What "show this" may run and where its answer belongs: the judgement behind <c>dl-console --show "command"</c>.</summary>
/// <remarks>Pure functions, no VCL. A command handed over by another program (an editor, an AI client, a script) runs without a
/// click, so the check is a list of what is ALLOWED: verbs that only read, and flags that only choose what is read. Anything
/// not on the lists is refused by name, also a verb or flag of a newer engine. The command is taken apart the way Windows does
/// it and built again from the parts, so what was checked is what runs. DRagLint.Console.Writes stays the judge of a command
/// the user types and starts himself.</remarks>

interface

type
  /// <summary>Where an answer is shown.</summary>
  TDLShowView = (
    /// <summary>The text box of the Commands tab.</summary>
    svText,
    /// <summary>The list of the Commands tab: one row per finding or symbol.</summary>
    svList,
    /// <summary>The Charts tab.</summary>
    svChart,
    /// <summary>The Current file tab: the structure of a unit and everything around it.</summary>
    svFile,
    /// <summary>A project page of the Charts tab; the console chooses where it is written.</summary>
    svPage,
    /// <summary>The Own rules tab, where a rule is written; nothing runs.</summary>
    svRule);

  /// <summary>The verdict on one command.</summary>
  TDLShowPlan = record
    /// <summary>The arguments to run, without 'drag-lint'; '' when refused.</summary>
    Args: string;
    /// <summary>Where the answer goes.</summary>
    View: TDLShowView;
    /// <summary>Why it does not run; '' when it does.</summary>
    Refusal: string;
  end;

/// <summary>Judges a command and completes it.</summary>
/// <param name="pCommand">The command, with or without the leading drag-lint.</param>
/// <param name="pProject">The open project; '' = none.</param>
/// <param name="pDb">The database of the open project; '' = none.</param>
/// <returns>The plan. Completed: the open project's --db (and --project for ask) when the command names no index, --json
/// for a verb the console shows as a list, --plain for ask.</returns>
/// <remarks>Refused: an empty command, a verb or a flag that is not on the read lists (so --apply, --output, --open,
/// --describe and the like), and a value that holds a double quote.</remarks>
function PlanShow(const pCommand, pProject, pDb: string): TDLShowPlan;

/// <summary>Splits an argument string the way Windows does.</summary>
/// <param name="pArgs">The arguments without a program name.</param>
/// <returns>The arguments, quotes removed; nil for a blank text.</returns>
function SplitArgs(const pArgs: string): TArray<string>;

/// <summary>The reverse of SplitArgs.</summary>
/// <param name="pParts">The arguments.</param>
/// <returns>One line, quoted where needed.</returns>
function JoinArgs(const pParts: TArray<string>): string;

/// <summary>The value that follows a flag.</summary>
/// <param name="pArgs">The arguments.</param>
/// <param name="pFlag">The flag, e.g. --target.</param>
/// <returns>The next argument, or the part after '=' of <c>--flag=value</c>; '' when the flag is absent or last.</returns>
function FlagValue(const pArgs, pFlag: string): string;

/// <summary>Sets a flag.</summary>
/// <param name="pArgs">The arguments.</param>
/// <param name="pFlag">The flag.</param>
/// <param name="pValue">The new value.</param>
/// <returns>The arguments with the first occurrence replaced, or the flag added at the end.</returns>
function WithFlag(const pArgs, pFlag, pValue: string): string;

/// <summary>The question id of an ask command.</summary>
/// <param name="pArgs">The arguments, starting with ask.</param>
/// <returns>The first plain word after ask, or the value of --question; '' for another command.</returns>
function AskQuestionOf(const pArgs: string): string;

/// <summary>The file that a repair command wrote.</summary>
/// <param name="pCommand">A command, with or without the leading drag-lint.</param>
/// <returns>The file of <c>lint --fix --apply</c>, given with --in or as the first word; '' for every other command.</returns>
function RepairedFile(const pCommand: string): string;

/// <summary>The command line this program was started with, split by the rules every shell quotes for.</summary>
/// <returns>Element 0 is the program, as with ParamStr.</returns>
/// <remarks>ParamStr does not know a quote escaped with a backslash, so a command in --show that quotes a path with a blank was cut
/// there. What an IDE's Tools menu made of its macros is repaired, see ParamsOf.</remarks>
function StartParams: TArray<string>;

/// <summary>Splits a raw command line of this program and repairs what an old IDE made of its macros.</summary>
/// <param name="pLine">The line with the program name.</param>
/// <returns>The words. When --file names no existing file as it stands, everything up to the next switch is the file, without
/// quotes; --word, --line and --column without a value are left out.</returns>
function ParamsOf(const pLine: string): TArray<string>;

const
  /// <summary>The switches of this program that a value follows.</summary>
  CONSOLE_VALUE_SWITCHES: TArray<string> = ['--engine', '--project', '--state', '--save-to', '--commands', '--url-log', '--open-log',
    '--open-with', '--show', '--view-host', '--error-log-dir', '--file', '--line', '--word', '--column'];
  /// <summary>The switches without a value.</summary>
  CONSOLE_FLAG_SWITCHES: TArray<string> = ['--test-names', '--test-raise', '--new-window', '--format-method'];

implementation

uses
  System.StrUtils,
  System.SysUtils,
  Winapi.ShellAPI,
  Winapi.Windows,
  DRagLint.Console.Engine,
  DRagLint.Console.Model,
  DRagLint.Console.Results,
  DRagLint.Core.EditorArgs;

const
  SWITCH_FILE = '--file';
  { macros for the IDE itself (save the file, all files): some of them arrive as text }
  IDE_ORDERS: array[0..1] of string = ('$SAVE', '$SAVEALL');
  PLACE_SWITCHES: array[0..2] of string = ('--word', '--line', '--column');
  VERB_ASK = 'ask';
  VERB_OUTLINE = 'outline';
  VERB_RULE_CHECK = 'rule-check';
  VERB_SITE = 'site';
  VERB_FONT_REPORT = 'font-report';
  VERB_COMPONENT_REPORT = 'component-report';
  VERB_RUN_ORDER = 'run-order';
  FLAG_ROOT = '--root';
  FLAG_DB = '--db';
  FLAG_PROJECT = '--project';
  FLAG_IN = '--in';
  FLAG_JSON = '--json';
  FLAG_FORMAT = '--format';
  FLAG_PLAIN = '--plain';
  FLAG_QUESTION = '--question';
  QUOTE = '"';
  { verbs that only read; a verb of two words is judged by its first word unless it is listed with both }
  READ_VERBS: array[0..47] of string = ('run-order', 'flow', 'font-report', 'component-report', 'site', 'ask', 'query', 'usages', 'outline', 'lint', 'lint-all', 'lint-project', 'impact',
    'implementors', 'wiring', 'surface', 'slice', 'context', 'typeat', 'hover', 'callgraph', 'reverse-calltree', 'butterfly',
    'find-callees', 'call-path', 'cycles', 'uses-audit', 'deps-report', 'communities', 'report', 'metrics', 'top', 'todos',
    'find-deadcode', 'find-unit', 'explain', 'info', 'schema', 'sql', 'helpers-of', 'doc-drift', 'check-init',
    'happens-before', 'exception-facts', 'ambiguous-calls', 'resolve-dbs', 'coverage', 'overview');
  { flags that choose what is read or how it is printed }
  READ_FLAGS: array[0..77] of string = ('--own', '--config', '--define', '--class', '--by-library', '--by-unit', '--units', '--fit', '--min-confidence', '--only-project', '--places', '--root', '--only', '--max-pages', '--full',
    '--name', '--qname', '--db', '--project', '--in', '--line', '--col', '--json',
    '--format', '--text', '--any-order', '--substring', '--source', '--kind', '--limit', '--depth', '--direction',
    '--calls-only', '--resolved', '--exact', '--target', '--to', '--question', '--mode', '--cap', '--surface-cap',
    '--max-rows', '--control', '--server-db', '--sql-db', '--counterpart-db', '--library-db', '--coverage-db', '--since',
    '--min-support', '--allow-stale', '--plain', '--of', '--scope', '--width', '--group', '--rw', '--rule', '--enable',
    '--disable', '--severity', '--no-locals', '--from', '--dl-only', '--plan', '--query', '--task', '--full-surface',
    '--unit', '--lang', '--limit-files', '--platform', '--help', '--fuzzy', '--like', '--timeout-ms', '--no-create',
    '--callers');

function OneOf(const pText: string; const pList: array of string): Boolean;
var
  Item: string;
begin
  Result := False;
  for Item in pList do
    if SameText(Item, pText) then
      Exit(True);
end;

function SplitArgs(const pArgs: string): TArray<string>;
type
  TWideArgs = array[0..MaxInt div SizeOf(PWideChar) - 1] of PWideChar;
  PWideArgs = ^TWideArgs;
var
  Count, I: Integer;
  List: PWideArgs;
begin
  Result := nil;
  if Trim(pArgs) = '' then
    Exit;
  { the first word follows other rules (it is a program name), so a dummy takes that place }
  List := PWideArgs(CommandLineToArgvW(PChar('x ' + pArgs), Count));
  if List = nil then
    RaiseLastOSError;
  try
    for I := 1 to Count - 1 do
      Result := Result + [string(List[I])];
  finally
    LocalFree(HLOCAL(List));
  end;
end;

{ An empty macro without quotes leaves the switch alone: the next word is a switch, or there is none }
function WithoutEmptyPlaces(const pParams: TArray<string>): TArray<string>;
begin
  Result := nil;
  for var I: Integer := 0 to High(pParams) do
    if not MatchText(pParams[I], IDE_ORDERS) and (not MatchText(pParams[I], PLACE_SWITCHES) or ((I < High(pParams)) and not pParams[I + 1].StartsWith('--'))) then
      Result := Result + [pParams[I]];
end;

function ParamsOf(const pLine: string): TArray<string>;
var
  Before, FileName, After: string;
begin
  Result := SplitArgs(pLine);
  var At: Integer := IndexText(SWITCH_FILE, Result);
  var Readable: Boolean := (At >= 0) and (At < High(Result)) and FileExists(Result[At + 1]);
  if not Readable and CutFileOut(pLine, SWITCH_FILE, CONSOLE_VALUE_SWITCHES + CONSOLE_FLAG_SWITCHES, Before, FileName, After) then
    Result := SplitArgs(Before) + [SWITCH_FILE, FileName] + SplitArgs(After);
  Result := WithoutEmptyPlaces(Result);
end;

function StartParams: TArray<string>;
begin
  Result := ParamsOf(string(GetCommandLine));
end;

function JoinArgs(const pParts: TArray<string>): string;
var
  Part: string;
begin
  Result := '';
  for Part in pParts do
    Result := Result + (if Result = '' then '' else ' ') + QuoteArg(Part);  // dl:ok concat-in-loop@a251 -- REVIEWED 2026-12-25 CONSOLE27: the few words of one command line
end;

function FlagName(const pPart: string): string;
begin
  Result := if pPart.StartsWith('-') then pPart.Split(['='])[0] else '';
end;

function HasFlag(const pParts: TArray<string>; const pFlag: string): Boolean;
var
  Part: string;
begin
  Result := False;
  for Part in pParts do
    if SameText(FlagName(Part), pFlag) then
      Exit(True);
end;

function FlagValue(const pArgs, pFlag: string): string;
var
  Parts: TArray<string>;
  I: Integer;
begin
  Result := '';
  Parts := SplitArgs(pArgs);
  for I := 0 to High(Parts) do
    if SameText(Parts[I], pFlag) then
      Exit(if I < High(Parts) then Parts[I + 1] else '')
    else if SameText(FlagName(Parts[I]), pFlag) then  // dl:ok else-after-exit@a378 -- REVIEWED 2026-12-25 CONSOLE27: one statement per part; without the else the loop needs a block
      Exit(Parts[I].Substring(Length(pFlag) + 1));
end;

function RepairedFile(const pCommand: string): string;
begin
  Result := '';
  var Args: string := ArgsFromCommandText(pCommand);
  var Parts: TArray<string> := SplitArgs(Args);
  if (Length(Parts) < 2) or not SameText(Parts[0], 'lint') or not HasFlag(Parts, '--fix') or not HasFlag(Parts, '--apply') then
    Exit;
  Result := FlagValue(Args, FLAG_IN);
  if (Result = '') and (FlagName(Parts[1]) = '') then
    Result := Parts[1];
end;

function WithFlag(const pArgs, pFlag, pValue: string): string;
var
  Parts: TArray<string>;
  I: Integer;
begin
  Parts := SplitArgs(pArgs);
  for I := 0 to High(Parts) do
    if SameText(Parts[I], pFlag) and (I < High(Parts)) then
    begin
      Parts[I + 1] := pValue;
      Exit(JoinArgs(Parts));
    end
    else if SameText(FlagName(Parts[I]), pFlag) then  // dl:ok else-after-exit@a378 -- REVIEWED 2026-12-25 CONSOLE27: one statement per part; without the else the loop needs a block
    begin
      Parts[I] := pFlag + '=' + pValue;
      Exit(JoinArgs(Parts));
    end;
  Result := JoinArgs(Parts + [pFlag, pValue]);
end;

function AskQuestionOf(const pArgs: string): string;
var
  Parts: TArray<string>;
begin
  Parts := SplitArgs(pArgs);
  if (Length(Parts) = 0) or not SameText(Parts[0], VERB_ASK) then
    Exit('');
  if (Length(Parts) > 1) and not Parts[1].StartsWith('-') then
    Exit(Parts[1]);
  Result := FlagValue(pArgs, FLAG_QUESTION);
end;

function RefusalOf(const pParts: TArray<string>): string;
var
  Part: string;
begin
  if Length(pParts) = 0 then
    Exit('no command given');
  if not OneOf(pParts[0], READ_VERBS) then
    Exit(Format('"%s" is not on the list of commands that only read', [pParts[0]]));
  for Part in pParts do
    if Part.Contains(QUOTE) then
      Exit('a value must not contain a double quote')
    else if (FlagName(Part) <> '') and not OneOf(FlagName(Part), READ_FLAGS) then  // dl:ok else-after-exit@d896 -- REVIEWED 2026-12-25 CONSOLE27: one statement per part; without the else the loop needs a block
      Exit(Format('the flag %s is not on the list of flags that only read', [FlagName(Part)]));
  Result := '';
end;

function PlanShow(const pCommand, pProject, pDb: string): TDLShowPlan;
var
  Parts: TArray<string>;
  IsAsk: Boolean;
begin
  Result := Default(TDLShowPlan);
  Parts := SplitArgs(ArgsFromCommandText(pCommand));
  { alone it asks for the page; with a rule file it would run a query nobody has seen, so it is refused below }
  if (Length(Parts) = 1) and SameText(Parts[0], VERB_RULE_CHECK) then
  begin
    Result.View := svRule;
    Result.Args := VERB_RULE_CHECK;
    Exit;
  end;
  Result.Refusal := RefusalOf(Parts);
  if Result.Refusal <> '' then
    Exit;
  IsAsk := SameText(Parts[0], VERB_ASK);
  { these two read the files of a project; component-report finds the index of the project itself }
  if MatchText(Parts[0], [VERB_FONT_REPORT, VERB_COMPONENT_REPORT, VERB_RUN_ORDER]) and not HasFlag(Parts, FLAG_DB) then
  begin
    if (pProject <> '') and not HasFlag(Parts, FLAG_PROJECT) and not HasFlag(Parts, FLAG_ROOT) then
      Parts := Parts + [FLAG_PROJECT, pProject];
  end
  else if (pDb <> '') and not HasFlag(Parts, FLAG_DB) and not HasFlag(Parts, FLAG_PROJECT) and not (IsAsk and HasFlag(Parts, FLAG_IN)) then
  begin
    Parts := Parts + [FLAG_DB, pDb];
    if IsAsk and (pProject <> '') then
      Parts := Parts + [FLAG_PROJECT, pProject];
  end;
  { site needs an output folder; the Charts tab chooses one of its own, so nothing is written into the project }
  if SameText(Parts[0], VERB_SITE) then
    Result.View := svPage
  else if IsAsk then
  begin
    Result.View := svChart;
    if not HasFlag(Parts, FLAG_PLAIN) then
      Parts := Parts + [FLAG_PLAIN];
  end
  else
  begin
    if not HasFlag(Parts, FLAG_JSON) and not HasFlag(Parts, FLAG_FORMAT) and IsListVerb(JoinArgs(Parts + [FLAG_JSON])) then
      Parts := Parts + [FLAG_JSON];
    Result.View := if SameText(Parts[0], VERB_OUTLINE) and HasFlag(Parts, FLAG_IN) then svFile
      else if IsListVerb(JoinArgs(Parts)) then svList else svText;
  end;
  Result.Args := JoinArgs(Parts);
end;

end.
