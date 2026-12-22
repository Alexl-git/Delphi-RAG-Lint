unit FeatureGen.ConsoleModel;

{ features\generated\console-commands.json: every command of `drag-lint --help` as data for the DL Console
  (src\tools\dl-console). The verb reference of --help is generated from the registry (FeatureGen.HelpText), so the
  commands are read from those same lines, and each one knows the entry -- and so the group -- it belongs to.

  The usage parser is the console's own (DRagLint.Console.Model): one usage line gives the same TDLCommandForm in the
  console and here. This unit adds what a usage line cannot say by itself: where the syntax ends and the prose starts,
  one command per `a|b` sub-verb, finer field kinds, which alternatives exclude each other, and what writes.

  JSON: the contract is the header of DRagLint.Console.Catalog, the console's loader.
    verbs[]     verb (all its words), group (the title shown in the tree), usage (syntax only), summary (all the prose)
    params[]    name (the flag; '' for a positional), arg, kind (value|switch|enum|int|path-file|path-dir|db), values[],
                required, alternative, repeatable
    params[]    help (the prose line that states the flag on a line of its own: see ParamHelpOf; else the summary of the flag in a flags[] item of a cli surface of the verb: see FlagSummaryOf), writes
  Keys beyond that contract, which the loader ignores today:
    groups[]    id, title, order
    verbs[]     groupId, entry, title, about (the entry's one-line summary), wikiPage, writes, exclusive[]
    menus[]     path (full ide-menu path), group, groupId, entry, title, about -- read by the command search (v210 N49)
    exclusive[] required, alternatives[][] -- parameter names (the flag, or the arg of a positional); the FIRST name of
                each alternative excludes the first names of the others, the rest are fields of that alternative.
  A false or empty member is left out, except name. }

interface

uses
  FeatureGen.Model
  , DRagLint.Console.Model
  ;

const
  /// <summary>Repo-relative path of the generated file.</summary>
  CONSOLE_COMMANDS_PATH = 'features\generated\console-commands.json';

type
  /// <summary>Parameters of which only one alternative can be given.</summary>
  TExclusiveGroup = record
    /// <summary>True for (a | b): the command needs one of them; False for [a | b].</summary>
    Required: Boolean;
    /// <summary>Parameter names per alternative. The first name identifies the alternative; the others belong to it.</summary>
    Alternatives: TArray<TArray<string>>;
  end;

  /// <summary>One command of the DL Console.</summary>
  TConsoleCommand = record
    /// <summary>The form. Usage holds the syntax only, Help all the prose.</summary>
    Form: TDLCommandForm;
    /// <summary>Index into Entries of the registry entry that owns the help line; -1 when unknown.</summary>
    EntryIndex: Integer;
    /// <summary>True when a plain run changes files, databases, the Windows registry or another running engine. A
    /// report the user names with an optional --output does not count.</summary>
    Writes: Boolean;
    /// <summary>One per Form.Params: True when giving this parameter is what makes the command write.</summary>
    ParamWrites: TArray<Boolean>;
    /// <summary>The alternatives that exclude each other.</summary>
    Exclusive: TArray<TExclusiveGroup>;
  end;

/// <summary>The commands of one usage line.</summary>
/// <param name="pUsage">The help line without the leading 'drag-lint '.</param>
/// <returns>One command, or one per sub-verb for `settings list|get|set`; nil when the line names no verb
/// (`drag-lint --version`). EntryIndex is -1.</returns>
function CommandsOfUsage(const pUsage: string): TArray<TConsoleCommand>;

/// <summary>The help the prose gives one flag: the line that explains it, as the --help prints it.</summary>
/// <param name="pProse">The prose of a command (Form.Help), lines separated by #10.</param>
/// <param name="pFlag">The flag with its dashes ('--library-db'); '' for a positional argument.</param>
/// <returns>The first line that begins with the flag and states it within a few words ("--flag [placeholder]: text"), joined
/// with the lines that wrap it up to the end of the sentence; '' when the prose has no such line. Never composed text.</returns>
/// <remarks>A line that merely begins with the flag in the middle of a sentence ("--json prints []), 2 = usage error") is not
/// help for it, and neither is --db-extra for --db.</remarks>
function ParamHelpOf(const pProse, pFlag: string): string;
/// <summary>Every command of the registry's verb reference, in --help order.</summary>
/// <param name="pReg">Loaded registry.</param>
/// <returns>One or more commands per usage line; the indented lines below a usage line go into its Help.</returns>
function ConsoleCommands(const pReg: TRegistry): TArray<TConsoleCommand>;

/// <summary>The text of console-commands.json.</summary>
/// <param name="pReg">Loaded registry.</param>
/// <returns>Canonical JSON, CRLF line ends.</returns>
/// <exception cref="EFeatureJson">A help line holds a character above 127.</exception>
function RenderConsoleCommands(const pReg: TRegistry): string;

/// <summary>What one usage line hides from the form.</summary>
/// <param name="pUsage">The help line without the leading 'drag-lint '.</param>
/// <returns>One message per [--flag] written inside the prose and per second command behind a '|'; nil when the form
/// is complete.</returns>
function HiddenSyntax(const pUsage: string): TArray<string>;

/// <summary>Everything in the registry's help that the console data cannot state.</summary>
/// <param name="pReg">Loaded registry.</param>
/// <returns>The HiddenSyntax messages, and one message per command nobody classified as reading or writing.</returns>
/// <remarks>A command with no writing flag must be named in READ_ONLY or WRITING of this unit: a new verb that writes
/// must never reach the console without its mark.</remarks>
function ConsoleProblems(const pReg: TRegistry): TArray<string>;

/// <summary>The guard: verbs of a live --help with no command in console-commands.json.</summary>
/// <param name="pHelp">The complete output of `drag-lint --help`.</param>
/// <param name="pJson">The text of console-commands.json.</param>
/// <returns>The words of every missing command ('repo backup purge'), each once; nil when all are there.</returns>
/// <exception cref="EFeatureJson">pJson is not a console-commands document.</exception>
function VerbsWithoutCommand(const pHelp, pJson: string): TArray<string>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Character
  , System.JSON
  , System.RegularExpressions
  , FeatureGen.Json
  , FeatureGen.HelpText
  ;

const
  SCHEMA_VERSION = 1;
  USAGE_PREFIX = '  drag-lint ';
  USAGE_HEAD = 'Usage:';
  DOTS = '...';
  PROSE_GAP = 3;  // as in the console's parser: this many blanks end the syntax
  KIND_NAMES: array[TDLParamKind] of string = ('switch', 'value', 'enum', 'int', 'path-file', 'path-dir', 'db');

  FLAG_APPLY = '--apply';
  FLAG_SELECT = '--select';

  { Flags that make a command write. }
  WRITE_FLAGS: TArray<string> = [FLAG_APPLY, '--replace', '--in-place', '--discard', '--save', '--update-doc'];

  { Commands whose plain run writes although their usage line does not show it (no --dry-run, no needed --output). }
  WRITING: TArray<string> = ['ai-credential clear', 'ai-credential set', 'compile-check', 'data discard', 'data export', 'data resume', 'fb-snapshot', 'ghost-recover', 'ide-release',
    'import-log', 'import-tests', 'index', 'link-orm', 'lsp', 'lsp-stats', 'project-context', 'proptree', 'purge-locals', 'refresh-findings', 'repo backup', 'repo import-fb',
    'repo init', 'repo restore', 'rules disable', 'rules enable', 'serve', 'settings set', 'settings unset', 'warm-rule-cache', 'workspace add',
    'workspace index'];

  { Commands that only read: they answer, or write the one report the user names with --output. }
  READ_ONLY: TArray<string> = ['ai-credential status', 'ambiguous-calls', 'arch-diagram', 'ask', 'ask round-trip', 'bench-context', 'bookmarks', 'butterfly', 'call-path',
    'callgraph', 'check-ast', 'check-init', 'check-unit', 'communities', 'compare', 'context', 'convert-scaffold', 'convert-validate', 'coverage', 'cycles', 'data list',
    'data modules', 'data probe', 'datamodule list', 'datamodule report', 'datamodule split', 'deps-report', 'diff', 'doc-drift', 'dump-call-edges', 'dump-refs',
    'exception-facts', 'explain', 'explorer', 'explorer', 'export enums', 'find-callees', 'find-deadcode', 'forms-csv', 'gain', 'generate-docs', 'generate-test',
    'graph', 'happens-before', 'helpers-of', 'hover', 'impact', 'implementors', 'info', 'library-drift', 'lint', 'lint-all', 'lint-project', 'lint-tree',
    'manifest where', 'map-report', 'menu-drift', 'menu-tree', 'metrics', 'outline', 'overview', 'pp-profile', 'preprocess-file', 'project-facts',
    'protocol status', 'query', 'query ancestors', 'query descendants', 'query find', 'query find-callers', 'query hints', 'query implementors',
    'query regions', 'query type-usage', 'query typecat', 'query unit-usage', 'repo backup list', 'repo check', 'repo check-const', 'repo describe',
    'repo enum-candidates', 'repo enum-gen', 'repo fib-readers', 'repo field-usage', 'repo gen-memtable', 'repo info', 'repo lookup-source',
    'repo paths', 'repo regen-verify', 'repo verify-preserve', 'report', 'resolve-dbs', 'reverse-calltree', 'rules', 'sbom', 'schema',
    'settings get', 'settings list', 'slice', 'sql', 'surface', 'syntax-count', 'tests', 'todos', 'top', 'typeat', 'usages', 'uses-audit', 'verify-edit', 'wiki', 'wiring',
    'workspace status'];

  { Modifiers the help writes into a '|' list although they combine with their neighbours ([--apply|--json|--no-backup]). }
  MODIFIERS: TArray<string> = ['--no-backup', '--include-accessors', '--reindex', '--document-third-party', '--migrate-pure', '--stubs'];
  FORMAT_FLAGS: TArray<string> = ['--json', '--format'];

  DB_FLAGS: TArray<string> = ['--shared-db', '--counterpart-db', '--server-db', '--sql-db', '--old-platform-db'];
  NUMBER_FLAGS: TArray<string> = ['--line', '--col', '--from-line', '--to-line', '--fix-line', '--wait', '--hops', '--build-timeout'];
  FILE_FLAGS: TArray<string> = ['--rsvars', '--output', '--engine', '--exe', '--handler', '--unproved', '--names-file', '--overlays', '--buffer',
    '--in', '--group', '--trace'];
  { Flags whose one-letter placeholder (<c>, C, N) is a name, not a number. }
  NAME_FLAGS: TArray<string> = ['--build-config', '--config', '--name'];
  { Lower-case words the help uses as placeholders, not as the one value a flag takes. }
  PLACEHOLDER_WORDS: TArray<string> = ['id', 'name', 'text', 'path', 'file', 'dir', 'rev', 'yyyy-mm-dd'];

type
  TFrame = record
    Opener: Char;  // '(', '[' or #0 for the line itself
    Bars: Integer;
    Alternatives: TArray<TArray<string>>;
  end;

  { Reads one syntax text and collects the groups of alternatives. }
  TGroupScanner = record
  strict private
    FText: string;
    FPos: Integer;
    FStack: TArray<TFrame>;
    FGroups: TArray<TExclusiveGroup>;
    function Peek(pAhead: Integer = 0): Char;
    function AtFlag: Boolean;
    function TakeArg: string;
    procedure Add(const pName: string);
    procedure Open(pOpener: Char);
    procedure Close;
    procedure Bar;
    procedure TakeFlag;
    procedure Finish(const pFrame: TFrame; pInOptional: Boolean);
    procedure TopLevelAlternative;
  public
    SecondCommand: string;
    function Scan(const pSyntax: string): TArray<TExclusiveGroup>;
  end;

{ The index of the parenthesis that closes the one at pOpen; 0 when the line ends first. }
function CloseOf(const pText: string; pOpen: Integer): Integer;
var
  lDepth: Integer;
begin
  lDepth := 0;
  for Result := pOpen to Length(pText) do
    case pText[Result] of
      '(': Inc(lDepth);
      ')':
        begin
          Dec(lDepth);
          if lDepth = 0 then
            Exit;
        end;
    end;
  Result := 0;
end;

{ (a | b) is syntax only when every word of it is a flag, an argument or the plain value behind a flag. }
function IsChoiceText(const pInner: string): Boolean;
const
  SYNTAX = '^(?>\s+|[\[\]()|;,=:]|\.\.\.|<[^<>]*>|"[^"]*"|--[A-Za-z][A-Za-z0-9-]*(?> +[A-Za-z0-9_.,|]+(?=[\s\])]|$))?)*+$';
begin
  Result := pInner.Contains('|') and TRegEx.IsMatch(pInner, SYNTAX);
end;

{ Splits a help line: the syntax without its remarks, and the prose. }
procedure SplitProse(const pLine: string; out pSyntax, pProse: string);
var
  lFrom, lOpen, lClose: Integer;
  lRest: string;
  lSyntax, lProse: TArray<string>;
begin
  lFrom := 1;  // the syntax not yet copied starts here
  lOpen := Pos('(', pLine);
  while lOpen > 0 do
  begin
    lClose := CloseOf(pLine, lOpen);
    if (lClose = 0) or not IsChoiceText(Copy(pLine, lOpen + 1, lClose - lOpen - 1)) then
    begin
      lSyntax := lSyntax + [Copy(pLine, lFrom, lOpen - lFrom)];
      lRest := (if lClose > 0 then Copy(pLine, lClose + 1, MaxInt).TrimLeft else '');
      if not (lRest.StartsWith('[--') or lRest.StartsWith('--')) then
      begin
        lProse := lProse + [Copy(pLine, lOpen, MaxInt)];
        lFrom := Length(pLine) + 1;
        Break;
      end;
      lProse := lProse + [Copy(pLine, lOpen, lClose - lOpen + 1)];
      lFrom := lClose + 1;
    end;
    lOpen := PosEx('(', pLine, lClose + 1);
  end;
  pSyntax := string.Join('', lSyntax) + Copy(pLine, lFrom, MaxInt);
  pProse := string.Join(' ', lProse).Trim;
end;

{ `settings list|get [<key>]` -> `settings list [<key>]`, `settings get [<key>]`. }
function ExpandSubVerbs(const pSyntax: string): TArray<string>;
var
  lM: TMatch;
begin
  lM := TRegEx.Match(pSyntax, '^((?:[a-z][a-z0-9-]*\s+)+)([a-z][a-z0-9-]*(?:\|[a-z][a-z0-9-]*)+)(?=\s|$)');
  Result := [pSyntax];
  if not lM.Success then
    Exit;
  Result := nil;
  for var lSub: string in lM.Groups[2].Value.Split(['|']) do
    Result := Result + [lM.Groups[1].Value + lSub + Copy(pSyntax, lM.Length + 1, MaxInt)];
end;

{ ---- TGroupScanner ---- }

function TGroupScanner.Peek(pAhead: Integer): Char;
begin
  Result := (if FPos + pAhead <= Length(FText) then FText[FPos + pAhead] else #0);
end;

function TGroupScanner.AtFlag: Boolean;
begin
  Result := (Peek = '-') and (Peek(1) = '-') and Peek(2).IsLetter;
end;

{ One argument, by the rules of the console's parser: a '|' belongs to it unless a flag follows. }
function TGroupScanner.TakeArg: string;
var
  lStart, lAngle, lOwn: Integer;
  lQuoted: Boolean;
  lChar: Char;
begin
  lStart := FPos;
  lAngle := 0;
  lOwn := 0;
  lQuoted := False;
  while Peek <> #0 do
  begin
    lChar := Peek;
    case lChar of
      '"': lQuoted := not lQuoted;
      '<': Inc(lAngle);
      '>': Dec(lAngle);
    else
      if (lAngle <= 0) and not lQuoted then
      begin
        if CharInSet(lChar, [' ', ')']) or ((lChar = '|') and (Peek(1) = '-')) then
          Break;
        if (lOwn = 0) and ((lChar = ']') or (Copy(FText, FPos, Length(DOTS)) = DOTS)) then
          Break;
        if lChar = '[' then
          Inc(lOwn);
        if lChar = ']' then
          Dec(lOwn);
      end;
    end;
    Inc(FPos);
  end;
  Result := Copy(FText, lStart, FPos - lStart);
end;

{ A parameter belongs to the current alternative of every open group. }
procedure TGroupScanner.Add(const pName: string);
var
  lF, lLast: Integer;
begin
  for lF := 0 to High(FStack) do
  begin
    lLast := High(FStack[lF].Alternatives);
    FStack[lF].Alternatives[lLast] := FStack[lF].Alternatives[lLast] + [pName];
  end;
end;

procedure TGroupScanner.Open(pOpener: Char);
var
  lFrame: TFrame;
begin
  lFrame.Opener := pOpener;
  lFrame.Bars := 0;
  lFrame.Alternatives := [nil];
  FStack := FStack + [lFrame];
  Inc(FPos);
end;

procedure TGroupScanner.Finish(const pFrame: TFrame; pInOptional: Boolean);
var
  lGroup: TExclusiveGroup;
  lAlt: TArray<string>;
  lOnlyFormats: Boolean;
  lLeads: string;
begin
  if pFrame.Bars = 0 then
    Exit;
  lGroup := Default(TExclusiveGroup);
  lGroup.Required := (pFrame.Opener <> '[') and not pInOptional;
  lOnlyFormats := True;
  for lAlt in pFrame.Alternatives do
    if (lAlt <> nil) and not MatchStr(lAlt[0], FORMAT_FLAGS) then
      lOnlyFormats := False;
  lLeads := '|';
  for lAlt in pFrame.Alternatives do
    if (lAlt <> nil) and not MatchStr(lAlt[0], MODIFIERS) and (lOnlyFormats or not MatchStr(lAlt[0], FORMAT_FLAGS))
      and not lLeads.Contains('|' + lAlt[0] + '|') then
    begin
      lLeads := lLeads + lAlt[0] + '|';
      lGroup.Alternatives := lGroup.Alternatives + [lAlt];
    end;
  if Length(lGroup.Alternatives) > 1 then
    FGroups := FGroups + [lGroup];
end;

procedure TGroupScanner.Close;
var
  lFrame: TFrame;
  lInOptional: Boolean;
begin
  Inc(FPos);
  if Length(FStack) < 2 then
    Exit;
  lFrame := FStack[High(FStack)];
  SetLength(FStack, High(FStack));
  lInOptional := False;
  for var lOuter: TFrame in FStack do
    lInOptional := lInOptional or (lOuter.Opener = '[');
  Finish(lFrame, lInOptional);
end;

{ At a '|' outside every bracket: `--term <x> | --list`. The left side is the one parameter beside the bar. }
procedure TGroupScanner.TopLevelAlternative;
var
  lFirst: TArray<string>;
begin
  if FStack[0].Bars = 0 then
  begin
    lFirst := FStack[0].Alternatives[0];
    if lFirst = nil then
      Exit;
    FStack[0].Alternatives := [[lFirst[High(lFirst)]]];
  end;
  Inc(FStack[0].Bars);
  FStack[0].Alternatives := FStack[0].Alternatives + [nil];
end;

procedure TGroupScanner.Bar;
begin
  Inc(FPos);
  if Length(FStack) > 1 then
  begin
    Inc(FStack[High(FStack)].Bars);
    FStack[High(FStack)].Alternatives := FStack[High(FStack)].Alternatives + [nil];
    Exit;
  end;
  TopLevelAlternative;
  while Peek = ' ' do
    Inc(FPos);
  if CharInSet(Peek, ['a'..'z']) and (FStack[0].Bars > 0) then
    SecondCommand := Copy(FText, FPos, MaxInt);
end;

procedure TGroupScanner.TakeFlag;
var
  lStart, lSave: Integer;
begin
  lStart := FPos;
  while CharInSet(Peek, ['a'..'z', 'A'..'Z', '0'..'9', '-']) do
    Inc(FPos);
  Add(Copy(FText, lStart, FPos - lStart));
  lSave := FPos;
  while Peek = ' ' do
    Inc(FPos);
  if (FPos - lSave in [1..PROSE_GAP - 1]) and (CharInSet(Peek, ['<', '"']) or Peek.IsLetterOrDigit) then
    TakeArg
  else
    FPos := lSave;
end;

function TGroupScanner.Scan(const pSyntax: string): TArray<TExclusiveGroup>;
var
  lAlt: TArray<string>;
  lTop: TFrame;
  lI: Integer;
begin
  FText := pSyntax;
  FGroups := nil;
  SecondCommand := '';
  FStack := nil;
  Open(#0);
  FPos := 1;
  while (Peek <> #0) and (SecondCommand = '') do
    case Peek of
      '[', '(': Open(Peek);
      ']', ')': Close;
      '|': Bar;
      '<', '"': Add(TakeArg);
    else
      if AtFlag then
        TakeFlag
      else
        Inc(FPos);
    end;
  { Everything behind the parameter at a top-level bar is common to both sides, but for the --line of an --in. }
  lTop := FStack[0];
  for lI := 1 to High(lTop.Alternatives) do
  begin
    lAlt := lTop.Alternatives[lI];
    if Length(lAlt) > 1 then
      lTop.Alternatives[lI] := Copy(lAlt, 0, (if (lAlt[0] = '--in') and (lAlt[1] = '--line') then 2 else 1));
  end;
  Finish(lTop, False);
  Result := FGroups;
end;

{ ---- kinds ---- }

function NameOf(const pParam: TDLParam): string;
begin
  Result := (if pParam.Flag <> '' then pParam.Flag else pParam.Arg);
end;

procedure SetChoices(var pParam: TDLParam; const pChoices: TArray<string>);
begin
  pParam.Kind := pkEnum;
  pParam.Choices := pChoices;
end;

{ A path argument that offers something else beside a path (<ids|all|file>) is text; <file.pas|dir> stays a file. }
procedure RefinePath(var pParam: TDLParam);
begin
  if pParam.Arg.Contains(':<') or pParam.Arg.Contains(' prefix') then
    pParam.Kind := pkText
  else if pParam.Arg.Contains('|') then
    pParam.Kind := (if TRegEx.IsMatch(pParam.Arg, '\.[a-z]') or (pParam.Arg = '<folder|file>') then pkFile else pkText);
end;

{ --project names a file except in doc-forget (<Tag>); --config C is a build configuration, --config <...> a file. }
function IsProjectOrConfig(const pParam: TDLParam): Boolean;
begin
  if pParam.Flag = '--config' then
    Exit(pParam.Arg.StartsWith('<'));
  Result := (pParam.Arg = '<dproj>') or ((pParam.Flag = '--project') and (pParam.Arg <> '<Tag>'));
end;

procedure RefineText(const pWords: string; var pParam: TDLParam);
begin
  if MatchStr(pParam.Arg, ['<full|quick>', '<report|csv|bundle>']) then
    SetChoices(pParam, pParam.Arg.Trim(['<', '>']).Split(['|']))
  else if (pParam.Flag = '--platform') and not MatchStr(pWords, ['index', 'library-drift']) then
    SetChoices(pParam, ['win32', 'win64'])
  else if MatchStr(pParam.Flag, FILE_FLAGS) or IsProjectOrConfig(pParam) then
    pParam.Kind := pkFile
  else if (pParam.Flag <> '') and TRegEx.IsMatch(pParam.Arg, '^[a-z][a-z0-9-]*$') and not MatchStr(pParam.Arg, PLACEHOLDER_WORDS) then
    SetChoices(pParam, [pParam.Arg]);
end;

{ What the console's parser cannot tell from the argument text alone. }
procedure RefineKind(const pWords: string; var pParam: TDLParam);
begin
  if pParam.Repeatable and (pParam.Arg.EndsWith(',') or pParam.Arg.EndsWith('|')) then
  begin
    { `--disable id,...` is ONE argument with commas, not a repeated flag. }
    pParam.Arg := pParam.Arg + DOTS;
    pParam.Repeatable := False;
    pParam.Kind := pkText;
  end
  else if MatchStr(pParam.Flag, DB_FLAGS) then
    pParam.Kind := pkDb
  else if MatchStr(pParam.Flag, NUMBER_FLAGS) then
    pParam.Kind := pkInt
  else if ((pParam.Kind = pkInt) and MatchStr(pParam.Flag, NAME_FLAGS)) or pParam.Arg.StartsWith('"<connection') then
    pParam.Kind := pkText
  else if pParam.Kind in [pkFile, pkFolder] then
    RefinePath(pParam)
  else if pParam.Kind = pkText then
    RefineText(pWords, pParam);
end;

{ ---- writes ---- }

function HasFlag(const pForm: TDLCommandForm; const pFlag: string): Boolean;
begin
  Result := pForm.IndexOf(pFlag) >= 0;
end;

{ --select writes the chosen ids only where it stands INSTEAD of --apply. }
function SelectApplies(const pGroups: TArray<TExclusiveGroup>): Boolean;
var
  lLeads: string;
begin
  Result := False;
  for var lGroup: TExclusiveGroup in pGroups do
  begin
    lLeads := '|';
    for var lAlt: TArray<string> in lGroup.Alternatives do
      lLeads := lLeads + lAlt[0] + '|';
    Result := Result or (lLeads.Contains('|' + FLAG_APPLY + '|') and lLeads.Contains('|' + FLAG_SELECT + '|'));
  end;
end;

function ParamWritesOf(const pCmd: TConsoleCommand; const pParam: TDLParam): Boolean;
begin
  if pParam.Flag = FLAG_SELECT then
    Result := SelectApplies(pCmd.Exclusive)
  else if pParam.Flag = '--db' then
    Result := pCmd.Form.Words = 'reconcile-project'  // it heals the index
  else if pParam.Flag = '--project' then
    Result := HasFlag(pCmd.Form, '--no-create')  // a query verb builds the project's missing index
  else
    Result := MatchStr(pParam.Flag, WRITE_FLAGS);
end;

{ True when the form cannot run without naming the file or folder it writes. }
function NeedsOutput(const pForm: TDLCommandForm): Boolean;
begin
  Result := False;
  for var lP: TDLParam in pForm.Params do
    if MatchStr(lP.Flag, ['--output', '--output-dir']) and not (lP.Optional or lP.Alternative) then
      Exit(True);
end;

function WritesAtOnce(const pCmd: TConsoleCommand): Boolean;
begin
  { A --dry-run without an --apply means: the plain run is the real one. }
  Result := not HasFlag(pCmd.Form, FLAG_APPLY)
    and (MatchStr(pCmd.Form.Words, WRITING) or NeedsOutput(pCmd.Form) or HasFlag(pCmd.Form, '--dry-run'));
end;

{ ---- commands ---- }

{ `--term <x> | --list` outside brackets: alternatives too, though no parenthesis says so. }
function IsAlternative(const pName: string; const pGroups: TArray<TExclusiveGroup>): Boolean;
begin
  Result := False;
  for var lGroup: TExclusiveGroup in pGroups do
    for var lAlt: TArray<string> in lGroup.Alternatives do
      Result := Result or (lGroup.Required and MatchStr(pName, lAlt));
end;

function CommandOf(const pSyntax, pProse: string): TConsoleCommand;
var
  lScanner: TGroupScanner;
  lI: Integer;
begin
  Result := Default(TConsoleCommand);
  Result.EntryIndex := -1;
  Result.Form := ParseUsage(pSyntax);
  if Result.Form.Help <> '' then
    Result.Form.Usage := Copy(Result.Form.Usage, 1, Length(Result.Form.Usage) - Length(Result.Form.Help));
  Result.Form.Usage := Result.Form.Title;
  Result.Form.Help := Trim(Result.Form.Help + ' ' + pProse);
  lScanner := Default(TGroupScanner);
  Result.Exclusive := lScanner.Scan(Result.Form.Usage);
  SetLength(Result.ParamWrites, Length(Result.Form.Params));
  for lI := 0 to High(Result.Form.Params) do
  begin
    if not Result.Form.Params[lI].Optional and IsAlternative(NameOf(Result.Form.Params[lI]), Result.Exclusive) then
      Result.Form.Params[lI].Alternative := True;
    RefineKind(Result.Form.Words, Result.Form.Params[lI]);
    Result.ParamWrites[lI] := ParamWritesOf(Result, Result.Form.Params[lI]);
  end;
  Result.Writes := WritesAtOnce(Result);
end;

{ A line that wraps the sentence before it: not blank, not the next flag. }
function ContinuesHelp(const pLine: string): Boolean;
begin
  Result := (pLine.Trim <> '') and not pLine.TrimLeft.StartsWith('--');
end;

function EndsSentence(const pText: string): Boolean;
begin
  Result := pText.EndsWith('.') or pText.EndsWith('?');
end;

function ParamHelpOf(const pProse, pFlag: string): string;
const
  MAX_WRAPPED = 3;  // lines after the first that may still belong to the sentence
var
  lLines: TArray<string>;
  lRx: string;
  lI, lJ: Integer;
begin
  Result := '';
  if not pFlag.StartsWith('--') then
    Exit;
  { the flag as a whole word, at most 40 characters of placeholder, no sentence end before the colon }
  lRx := '^' + TRegEx.Escape(pFlag) + '(?![A-Za-z0-9-])(?:(?!\.\s)[^:]){0,40}:\s+\S';
  lLines := pProse.Replace(#13, '').Split([#10]);
  for lI := 0 to High(lLines) do
    if TRegEx.IsMatch(lLines[lI].Trim, lRx) then
    begin
      Result := lLines[lI].Trim;
      lJ := lI + 1;
      while (lJ <= High(lLines)) and (lJ <= lI + MAX_WRAPPED) and not EndsSentence(Result) and ContinuesHelp(lLines[lJ]) do
      begin
        Result := Result + ' ' + lLines[lJ].Trim;
        Inc(lJ);
      end;
      Exit;
    end;
end;

{ The summary a flags[] item of a cli surface of the verb carries for the flag; '' when no surface of the verb has one. A hand-written
  registry text, never composed. The verb is matched on its first word; a surface that names the sub-verb (second word) is asked first,
  then a surface with no sub-verb (any surface when the command is the bare verb). }
function FlagSummaryOf(const pReg: TRegistry; const pWords, pFlag: string): string;
var
  lWords: TArray<string>;
  lE: TFeatureEntry;
  lS: TSurface;
  lF: TFlag;
  lPass: Integer;
begin
  Result := '';
  lWords := pWords.Split([' ']);
  if (Length(lWords) = 0) or not pFlag.StartsWith('--') then
    Exit;
  for lPass := 0 to 1 do
    for lE in pReg.Entries do
      for lS in lE.Surfaces do
        if SameText(lS.Kind, 'cli') and SameText(lS.Verb, lWords[0])
          and (if lPass = 0 then (Length(lWords) > 1) and SameText(lS.Sub, lWords[1]) else (lS.Sub = '') or (Length(lWords) = 1)) then
          for lF in lS.Flags do
            if SameText(lF.Name, pFlag) and (lF.Summary <> '') then
              Exit(lF.Summary);
end;
function CommandsOfUsage(const pUsage: string): TArray<TConsoleCommand>;

/// <summary>The help the prose gives one flag: the line that explains it, as the --help prints it.</summary>
/// <param name="pProse">The prose of a command (Form.Help), lines separated by #10.</param>
/// <param name="pFlag">The flag with its dashes ('--library-db'); '' for a positional argument.</param>
/// <returns>The first line that begins with the flag and states it within a few words ("--flag [placeholder]: text"), joined
/// with the lines that wrap it up to the end of the sentence; '' when the prose has no such line. Never composed text.</returns>
/// <remarks>A line that merely begins with the flag in the middle of a sentence ("--json prints []), 2 = usage error") is not
/// help for it, and neither is --db-extra for --db.</remarks>
function ParamHelpOf(const pProse, pFlag: string): string;
/// <summary>Every command of the registry's verb reference, in --help order.</summary>
/// <param name="pReg">Loaded registry.</param>
/// <returns>One or more commands per usage line; the indented lines below a usage line go into its Help.</returns>
function ConsoleCommands(const pReg: TRegistry): TArray<TConsoleCommand>;

/// <summary>The text of console-commands.json.</summary>
/// <param name="pReg">Loaded registry.</param>
/// <returns>Canonical JSON, CRLF line ends.</returns>
/// <exception cref="EFeatureJson">A help line holds a character above 127.</exception>
function RenderConsoleCommands(const pReg: TRegistry): string;

/// <summary>What one usage line hides from the form.</summary>
/// <param name="pUsage">The help line without the leading 'drag-lint '.</param>
/// <returns>One message per [--flag] written inside the prose and per second command behind a '|'; nil when the form
/// is complete.</returns>
function HiddenSyntax(const pUsage: string): TArray<string>;

/// <summary>Everything in the registry's help that the console data cannot state.</summary>
/// <param name="pReg">Loaded registry.</param>
/// <returns>The HiddenSyntax messages, and one message per command nobody classified as reading or writing.</returns>
/// <remarks>A command with no writing flag must be named in READ_ONLY or WRITING of this unit: a new verb that writes
/// must never reach the console without its mark.</remarks>
function ConsoleProblems(const pReg: TRegistry): TArray<string>;

/// <summary>The guard: verbs of a live --help with no command in console-commands.json.</summary>
/// <param name="pHelp">The complete output of `drag-lint --help`.</param>
/// <param name="pJson">The text of console-commands.json.</param>
/// <returns>The words of every missing command ('repo backup purge'), each once; nil when all are there.</returns>
/// <exception cref="EFeatureJson">pJson is not a console-commands document.</exception>
function VerbsWithoutCommand(const pHelp, pJson: string): TArray<string>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Character
  , System.JSON
  , System.RegularExpressions
  , FeatureGen.Json
  , FeatureGen.HelpText
  ;

const
  SCHEMA_VERSION = 1;
  USAGE_PREFIX = '  drag-lint ';
  USAGE_HEAD = 'Usage:';
  DOTS = '...';
  PROSE_GAP = 3;  // as in the console's parser: this many blanks end the syntax
  KIND_NAMES: array[TDLParamKind] of string = ('switch', 'value', 'enum', 'int', 'path-file', 'path-dir', 'db');

  FLAG_APPLY = '--apply';
  FLAG_SELECT = '--select';

  { Flags that make a command write. }
  WRITE_FLAGS: TArray<string> = [FLAG_APPLY, '--replace', '--in-place', '--discard', '--save', '--update-doc'];

  { Commands whose plain run writes although their usage line does not show it (no --dry-run, no needed --output). }
  WRITING: TArray<string> = ['ai-credential clear', 'ai-credential set', 'compile-check', 'data discard', 'data export', 'data resume', 'fb-snapshot', 'ghost-recover', 'ide-release',
    'import-log', 'import-tests', 'index', 'link-orm', 'lsp', 'lsp-stats', 'project-context', 'proptree', 'purge-locals', 'refresh-findings', 'repo backup', 'repo import-fb',
    'repo init', 'repo restore', 'rules disable', 'rules enable', 'serve', 'settings set', 'settings unset', 'warm-rule-cache', 'workspace add',
    'workspace index'];

  { Commands that only read: they answer, or write the one report the user names with --output. }
  READ_ONLY: TArray<string> = ['ai-credential status', 'ambiguous-calls', 'arch-diagram', 'ask', 'ask round-trip', 'bench-context', 'bookmarks', 'butterfly', 'call-path',
    'callgraph', 'check-ast', 'check-init', 'check-unit', 'communities', 'compare', 'context', 'convert-scaffold', 'convert-validate', 'coverage', 'cycles', 'data list',
    'data modules', 'data probe', 'datamodule list', 'datamodule report', 'datamodule split', 'deps-report', 'diff', 'doc-drift', 'dump-call-edges', 'dump-refs',
    'exception-facts', 'explain', 'explorer', 'explorer', 'export enums', 'find-callees', 'find-deadcode', 'forms-csv', 'gain', 'generate-docs', 'generate-test',
    'graph', 'happens-before', 'helpers-of', 'hover', 'impact', 'implementors', 'info', 'library-drift', 'lint', 'lint-all', 'lint-project', 'lint-tree',
    'manifest where', 'map-report', 'menu-drift', 'menu-tree', 'metrics', 'outline', 'overview', 'pp-profile', 'preprocess-file', 'project-facts',
    'protocol status', 'query', 'query ancestors', 'query descendants', 'query find', 'query find-callers', 'query hints', 'query implementors',
    'query regions', 'query type-usage', 'query typecat', 'query unit-usage', 'repo backup list', 'repo check', 'repo check-const', 'repo describe',
    'repo enum-candidates', 'repo enum-gen', 'repo fib-readers', 'repo field-usage', 'repo gen-memtable', 'repo info', 'repo lookup-source',
    'repo paths', 'repo regen-verify', 'repo verify-preserve', 'report', 'resolve-dbs', 'reverse-calltree', 'rules', 'sbom', 'schema',
    'settings get', 'settings list', 'slice', 'sql', 'surface', 'syntax-count', 'tests', 'todos', 'top', 'typeat', 'usages', 'uses-audit', 'verify-edit', 'wiki', 'wiring',
    'workspace status'];

  { Modifiers the help writes into a '|' list although they combine with their neighbours ([--apply|--json|--no-backup]). }
  MODIFIERS: TArray<string> = ['--no-backup', '--include-accessors', '--reindex', '--document-third-party', '--migrate-pure', '--stubs'];
  FORMAT_FLAGS: TArray<string> = ['--json', '--format'];

  DB_FLAGS: TArray<string> = ['--shared-db', '--counterpart-db', '--server-db', '--sql-db', '--old-platform-db'];
  NUMBER_FLAGS: TArray<string> = ['--line', '--col', '--from-line', '--to-line', '--fix-line', '--wait', '--hops', '--build-timeout'];
  FILE_FLAGS: TArray<string> = ['--rsvars', '--output', '--engine', '--exe', '--handler', '--unproved', '--names-file', '--overlays', '--buffer',
    '--in', '--group', '--trace'];
  { Flags whose one-letter placeholder (<c>, C, N) is a name, not a number. }
  NAME_FLAGS: TArray<string> = ['--build-config', '--config', '--name'];
  { Lower-case words the help uses as placeholders, not as the one value a flag takes. }
  PLACEHOLDER_WORDS: TArray<string> = ['id', 'name', 'text', 'path', 'file', 'dir', 'rev', 'yyyy-mm-dd'];

type
  TFrame = record
    Opener: Char;  // '(', '[' or #0 for the line itself
    Bars: Integer;
    Alternatives: TArray<TArray<string>>;
  end;

  { Reads one syntax text and collects the groups of alternatives. }
  TGroupScanner = record
  strict private
    FText: string;
    FPos: Integer;
    FStack: TArray<TFrame>;
    FGroups: TArray<TExclusiveGroup>;
    function Peek(pAhead: Integer = 0): Char;
    function AtFlag: Boolean;
    function TakeArg: string;
    procedure Add(const pName: string);
    procedure Open(pOpener: Char);
    procedure Close;
    procedure Bar;
    procedure TakeFlag;
    procedure Finish(const pFrame: TFrame; pInOptional: Boolean);
    procedure TopLevelAlternative;
  public
    SecondCommand: string;
    function Scan(const pSyntax: string): TArray<TExclusiveGroup>;
  end;

{ The index of the parenthesis that closes the one at pOpen; 0 when the line ends first. }
function CloseOf(const pText: string; pOpen: Integer): Integer;
var
  lDepth: Integer;
begin
  lDepth := 0;
  for Result := pOpen to Length(pText) do
    case pText[Result] of
      '(': Inc(lDepth);
      ')':
        begin
          Dec(lDepth);
          if lDepth = 0 then
            Exit;
        end;
    end;
  Result := 0;
end;

{ (a | b) is syntax only when every word of it is a flag, an argument or the plain value behind a flag. }
function IsChoiceText(const pInner: string): Boolean;
const
  SYNTAX = '^(?>\s+|[\[\]()|;,=:]|\.\.\.|<[^<>]*>|"[^"]*"|--[A-Za-z][A-Za-z0-9-]*(?> +[A-Za-z0-9_.,|]+(?=[\s\])]|$))?)*+$';
begin
  Result := pInner.Contains('|') and TRegEx.IsMatch(pInner, SYNTAX);
end;

{ Splits a help line: the syntax without its remarks, and the prose. }
procedure SplitProse(const pLine: string; out pSyntax, pProse: string);
var
  lFrom, lOpen, lClose: Integer;
  lRest: string;
  lSyntax, lProse: TArray<string>;
begin
  lFrom := 1;  // the syntax not yet copied starts here
  lOpen := Pos('(', pLine);
  while lOpen > 0 do
  begin
    lClose := CloseOf(pLine, lOpen);
    if (lClose = 0) or not IsChoiceText(Copy(pLine, lOpen + 1, lClose - lOpen - 1)) then
    begin
      lSyntax := lSyntax + [Copy(pLine, lFrom, lOpen - lFrom)];
      lRest := (if lClose > 0 then Copy(pLine, lClose + 1, MaxInt).TrimLeft else '');
      if not (lRest.StartsWith('[--') or lRest.StartsWith('--')) then
      begin
        lProse := lProse + [Copy(pLine, lOpen, MaxInt)];
        lFrom := Length(pLine) + 1;
        Break;
      end;
      lProse := lProse + [Copy(pLine, lOpen, lClose - lOpen + 1)];
      lFrom := lClose + 1;
    end;
    lOpen := PosEx('(', pLine, lClose + 1);
  end;
  pSyntax := string.Join('', lSyntax) + Copy(pLine, lFrom, MaxInt);
  pProse := string.Join(' ', lProse).Trim;
end;

{ `settings list|get [<key>]` -> `settings list [<key>]`, `settings get [<key>]`. }
function ExpandSubVerbs(const pSyntax: string): TArray<string>;
var
  lM: TMatch;
begin
  lM := TRegEx.Match(pSyntax, '^((?:[a-z][a-z0-9-]*\s+)+)([a-z][a-z0-9-]*(?:\|[a-z][a-z0-9-]*)+)(?=\s|$)');
  Result := [pSyntax];
  if not lM.Success then
    Exit;
  Result := nil;
  for var lSub: string in lM.Groups[2].Value.Split(['|']) do
    Result := Result + [lM.Groups[1].Value + lSub + Copy(pSyntax, lM.Length + 1, MaxInt)];
end;

{ ---- TGroupScanner ---- }

function TGroupScanner.Peek(pAhead: Integer): Char;
begin
  Result := (if FPos + pAhead <= Length(FText) then FText[FPos + pAhead] else #0);
end;

function TGroupScanner.AtFlag: Boolean;
begin
  Result := (Peek = '-') and (Peek(1) = '-') and Peek(2).IsLetter;
end;

{ One argument, by the rules of the console's parser: a '|' belongs to it unless a flag follows. }
function TGroupScanner.TakeArg: string;
var
  lStart, lAngle, lOwn: Integer;
  lQuoted: Boolean;
  lChar: Char;
begin
  lStart := FPos;
  lAngle := 0;
  lOwn := 0;
  lQuoted := False;
  while Peek <> #0 do
  begin
    lChar := Peek;
    case lChar of
      '"': lQuoted := not lQuoted;
      '<': Inc(lAngle);
      '>': Dec(lAngle);
    else
      if (lAngle <= 0) and not lQuoted then
      begin
        if CharInSet(lChar, [' ', ')']) or ((lChar = '|') and (Peek(1) = '-')) then
          Break;
        if (lOwn = 0) and ((lChar = ']') or (Copy(FText, FPos, Length(DOTS)) = DOTS)) then
          Break;
        if lChar = '[' then
          Inc(lOwn);
        if lChar = ']' then
          Dec(lOwn);
      end;
    end;
    Inc(FPos);
  end;
  Result := Copy(FText, lStart, FPos - lStart);
end;

{ A parameter belongs to the current alternative of every open group. }
procedure TGroupScanner.Add(const pName: string);
var
  lF, lLast: Integer;
begin
  for lF := 0 to High(FStack) do
  begin
    lLast := High(FStack[lF].Alternatives);
    FStack[lF].Alternatives[lLast] := FStack[lF].Alternatives[lLast] + [pName];
  end;
end;

procedure TGroupScanner.Open(pOpener: Char);
var
  lFrame: TFrame;
begin
  lFrame.Opener := pOpener;
  lFrame.Bars := 0;
  lFrame.Alternatives := [nil];
  FStack := FStack + [lFrame];
  Inc(FPos);
end;

procedure TGroupScanner.Finish(const pFrame: TFrame; pInOptional: Boolean);
var
  lGroup: TExclusiveGroup;
  lAlt: TArray<string>;
  lOnlyFormats: Boolean;
  lLeads: string;
begin
  if pFrame.Bars = 0 then
    Exit;
  lGroup := Default(TExclusiveGroup);
  lGroup.Required := (pFrame.Opener <> '[') and not pInOptional;
  lOnlyFormats := True;
  for lAlt in pFrame.Alternatives do
    if (lAlt <> nil) and not MatchStr(lAlt[0], FORMAT_FLAGS) then
      lOnlyFormats := False;
  lLeads := '|';
  for lAlt in pFrame.Alternatives do
    if (lAlt <> nil) and not MatchStr(lAlt[0], MODIFIERS) and (lOnlyFormats or not MatchStr(lAlt[0], FORMAT_FLAGS))
      and not lLeads.Contains('|' + lAlt[0] + '|') then
    begin
      lLeads := lLeads + lAlt[0] + '|';
      lGroup.Alternatives := lGroup.Alternatives + [lAlt];
    end;
  if Length(lGroup.Alternatives) > 1 then
    FGroups := FGroups + [lGroup];
end;

procedure TGroupScanner.Close;
var
  lFrame: TFrame;
  lInOptional: Boolean;
begin
  Inc(FPos);
  if Length(FStack) < 2 then
    Exit;
  lFrame := FStack[High(FStack)];
  SetLength(FStack, High(FStack));
  lInOptional := False;
  for var lOuter: TFrame in FStack do
    lInOptional := lInOptional or (lOuter.Opener = '[');
  Finish(lFrame, lInOptional);
end;

{ At a '|' outside every bracket: `--term <x> | --list`. The left side is the one parameter beside the bar. }
procedure TGroupScanner.TopLevelAlternative;
var
  lFirst: TArray<string>;
begin
  if FStack[0].Bars = 0 then
  begin
    lFirst := FStack[0].Alternatives[0];
    if lFirst = nil then
      Exit;
    FStack[0].Alternatives := [[lFirst[High(lFirst)]]];
  end;
  Inc(FStack[0].Bars);
  FStack[0].Alternatives := FStack[0].Alternatives + [nil];
end;

procedure TGroupScanner.Bar;
begin
  Inc(FPos);
  if Length(FStack) > 1 then
  begin
    Inc(FStack[High(FStack)].Bars);
    FStack[High(FStack)].Alternatives := FStack[High(FStack)].Alternatives + [nil];
    Exit;
  end;
  TopLevelAlternative;
  while Peek = ' ' do
    Inc(FPos);
  if CharInSet(Peek, ['a'..'z']) and (FStack[0].Bars > 0) then
    SecondCommand := Copy(FText, FPos, MaxInt);
end;

procedure TGroupScanner.TakeFlag;
var
  lStart, lSave: Integer;
begin
  lStart := FPos;
  while CharInSet(Peek, ['a'..'z', 'A'..'Z', '0'..'9', '-']) do
    Inc(FPos);
  Add(Copy(FText, lStart, FPos - lStart));
  lSave := FPos;
  while Peek = ' ' do
    Inc(FPos);
  if (FPos - lSave in [1..PROSE_GAP - 1]) and (CharInSet(Peek, ['<', '"']) or Peek.IsLetterOrDigit) then
    TakeArg
  else
    FPos := lSave;
end;

function TGroupScanner.Scan(const pSyntax: string): TArray<TExclusiveGroup>;
var
  lAlt: TArray<string>;
  lTop: TFrame;
  lI: Integer;
begin
  FText := pSyntax;
  FGroups := nil;
  SecondCommand := '';
  FStack := nil;
  Open(#0);
  FPos := 1;
  while (Peek <> #0) and (SecondCommand = '') do
    case Peek of
      '[', '(': Open(Peek);
      ']', ')': Close;
      '|': Bar;
      '<', '"': Add(TakeArg);
    else
      if AtFlag then
        TakeFlag
      else
        Inc(FPos);
    end;
  { Everything behind the parameter at a top-level bar is common to both sides, but for the --line of an --in. }
  lTop := FStack[0];
  for lI := 1 to High(lTop.Alternatives) do
  begin
    lAlt := lTop.Alternatives[lI];
    if Length(lAlt) > 1 then
      lTop.Alternatives[lI] := Copy(lAlt, 0, (if (lAlt[0] = '--in') and (lAlt[1] = '--line') then 2 else 1));
  end;
  Finish(lTop, False);
  Result := FGroups;
end;

{ ---- kinds ---- }

function NameOf(const pParam: TDLParam): string;
begin
  Result := (if pParam.Flag <> '' then pParam.Flag else pParam.Arg);
end;

procedure SetChoices(var pParam: TDLParam; const pChoices: TArray<string>);
begin
  pParam.Kind := pkEnum;
  pParam.Choices := pChoices;
end;

{ A path argument that offers something else beside a path (<ids|all|file>) is text; <file.pas|dir> stays a file. }
procedure RefinePath(var pParam: TDLParam);
begin
  if pParam.Arg.Contains(':<') or pParam.Arg.Contains(' prefix') then
    pParam.Kind := pkText
  else if pParam.Arg.Contains('|') then
    pParam.Kind := (if TRegEx.IsMatch(pParam.Arg, '\.[a-z]') or (pParam.Arg = '<folder|file>') then pkFile else pkText);
end;

{ --project names a file except in doc-forget (<Tag>); --config C is a build configuration, --config <...> a file. }
function IsProjectOrConfig(const pParam: TDLParam): Boolean;
begin
  if pParam.Flag = '--config' then
    Exit(pParam.Arg.StartsWith('<'));
  Result := (pParam.Arg = '<dproj>') or ((pParam.Flag = '--project') and (pParam.Arg <> '<Tag>'));
end;

procedure RefineText(const pWords: string; var pParam: TDLParam);
begin
  if MatchStr(pParam.Arg, ['<full|quick>', '<report|csv|bundle>']) then
    SetChoices(pParam, pParam.Arg.Trim(['<', '>']).Split(['|']))
  else if (pParam.Flag = '--platform') and not MatchStr(pWords, ['index', 'library-drift']) then
    SetChoices(pParam, ['win32', 'win64'])
  else if MatchStr(pParam.Flag, FILE_FLAGS) or IsProjectOrConfig(pParam) then
    pParam.Kind := pkFile
  else if (pParam.Flag <> '') and TRegEx.IsMatch(pParam.Arg, '^[a-z][a-z0-9-]*$') and not MatchStr(pParam.Arg, PLACEHOLDER_WORDS) then
    SetChoices(pParam, [pParam.Arg]);
end;

{ What the console's parser cannot tell from the argument text alone. }
procedure RefineKind(const pWords: string; var pParam: TDLParam);
begin
  if pParam.Repeatable and (pParam.Arg.EndsWith(',') or pParam.Arg.EndsWith('|')) then
  begin
    { `--disable id,...` is ONE argument with commas, not a repeated flag. }
    pParam.Arg := pParam.Arg + DOTS;
    pParam.Repeatable := False;
    pParam.Kind := pkText;
  end
  else if MatchStr(pParam.Flag, DB_FLAGS) then
    pParam.Kind := pkDb
  else if MatchStr(pParam.Flag, NUMBER_FLAGS) then
    pParam.Kind := pkInt
  else if ((pParam.Kind = pkInt) and MatchStr(pParam.Flag, NAME_FLAGS)) or pParam.Arg.StartsWith('"<connection') then
    pParam.Kind := pkText
  else if pParam.Kind in [pkFile, pkFolder] then
    RefinePath(pParam)
  else if pParam.Kind = pkText then
    RefineText(pWords, pParam);
end;

{ ---- writes ---- }

function HasFlag(const pForm: TDLCommandForm; const pFlag: string): Boolean;
begin
  Result := pForm.IndexOf(pFlag) >= 0;
end;

{ --select writes the chosen ids only where it stands INSTEAD of --apply. }
function SelectApplies(const pGroups: TArray<TExclusiveGroup>): Boolean;
var
  lLeads: string;
begin
  Result := False;
  for var lGroup: TExclusiveGroup in pGroups do
  begin
    lLeads := '|';
    for var lAlt: TArray<string> in lGroup.Alternatives do
      lLeads := lLeads + lAlt[0] + '|';
    Result := Result or (lLeads.Contains('|' + FLAG_APPLY + '|') and lLeads.Contains('|' + FLAG_SELECT + '|'));
  end;
end;

function ParamWritesOf(const pCmd: TConsoleCommand; const pParam: TDLParam): Boolean;
begin
  if pParam.Flag = FLAG_SELECT then
    Result := SelectApplies(pCmd.Exclusive)
  else if pParam.Flag = '--db' then
    Result := pCmd.Form.Words = 'reconcile-project'  // it heals the index
  else if pParam.Flag = '--project' then
    Result := HasFlag(pCmd.Form, '--no-create')  // a query verb builds the project's missing index
  else
    Result := MatchStr(pParam.Flag, WRITE_FLAGS);
end;

{ True when the form cannot run without naming the file or folder it writes. }
function NeedsOutput(const pForm: TDLCommandForm): Boolean;
begin
  Result := False;
  for var lP: TDLParam in pForm.Params do
    if MatchStr(lP.Flag, ['--output', '--output-dir']) and not (lP.Optional or lP.Alternative) then
      Exit(True);
end;

function WritesAtOnce(const pCmd: TConsoleCommand): Boolean;
begin
  { A --dry-run without an --apply means: the plain run is the real one. }
  Result := not HasFlag(pCmd.Form, FLAG_APPLY)
    and (MatchStr(pCmd.Form.Words, WRITING) or NeedsOutput(pCmd.Form) or HasFlag(pCmd.Form, '--dry-run'));
end;

{ ---- commands ---- }

{ `--term <x> | --list` outside brackets: alternatives too, though no parenthesis says so. }
function IsAlternative(const pName: string; const pGroups: TArray<TExclusiveGroup>): Boolean;
begin
  Result := False;
  for var lGroup: TExclusiveGroup in pGroups do
    for var lAlt: TArray<string> in lGroup.Alternatives do
      Result := Result or (lGroup.Required and MatchStr(pName, lAlt));
end;

function CommandOf(const pSyntax, pProse: string): TConsoleCommand;
var
  lScanner: TGroupScanner;
  lI: Integer;
begin
  Result := Default(TConsoleCommand);
  Result.EntryIndex := -1;
  Result.Form := ParseUsage(pSyntax);
  if Result.Form.Help <> '' then
    Result.Form.Usage := Copy(Result.Form.Usage, 1, Length(Result.Form.Usage) - Length(Result.Form.Help));
  Result.Form.Usage := Result.Form.Title;
  Result.Form.Help := Trim(Result.Form.Help + ' ' + pProse);
  lScanner := Default(TGroupScanner);
  Result.Exclusive := lScanner.Scan(Result.Form.Usage);
  SetLength(Result.ParamWrites, Length(Result.Form.Params));
  for lI := 0 to High(Result.Form.Params) do
  begin
    if not Result.Form.Params[lI].Optional and IsAlternative(NameOf(Result.Form.Params[lI]), Result.Exclusive) then
      Result.Form.Params[lI].Alternative := True;
    RefineKind(Result.Form.Words, Result.Form.Params[lI]);
    Result.ParamWrites[lI] := ParamWritesOf(Result, Result.Form.Params[lI]);
  end;
  Result.Writes := WritesAtOnce(Result);
end;

{ A line that wraps the sentence before it: not blank, not the next flag. }
function ContinuesHelp(const pLine: string): Boolean;
begin
  Result := (pLine.Trim <> '') and not pLine.TrimLeft.StartsWith('--');
end;

function EndsSentence(const pText: string): Boolean;
begin
  Result := pText.EndsWith('.') or pText.EndsWith('?');
end;

function ParamHelpOf(const pProse, pFlag: string): string;
const
  MAX_WRAPPED = 3;  // lines after the first that may still belong to the sentence
var
  lLines: TArray<string>;
  lRx: string;
  lI, lJ: Integer;
begin
  Result := '';
  if not pFlag.StartsWith('--') then
    Exit;
  { the flag as a whole word, at most 40 characters of placeholder, no sentence end before the colon }
  lRx := '^' + TRegEx.Escape(pFlag) + '(?![A-Za-z0-9-])(?:(?!\.\s)[^:]){0,40}:\s+\S';
  lLines := pProse.Replace(#13, '').Split([#10]);
  for lI := 0 to High(lLines) do
    if TRegEx.IsMatch(lLines[lI].Trim, lRx) then
    begin
      Result := lLines[lI].Trim;
      lJ := lI + 1;
      while (lJ <= High(lLines)) and (lJ <= lI + MAX_WRAPPED) and not EndsSentence(Result) and ContinuesHelp(lLines[lJ]) do
      begin
        Result := Result + ' ' + lLines[lJ].Trim;
        Inc(lJ);
      end;
      Exit;
    end;
end;

{ The summary a flags[] item of a cli surface of the verb carries for the flag; '' when no surface of the verb has one. A hand-written
  registry text, never composed. The verb is matched on its first word and, when the surface names a sub-verb, on its second. }
function FlagSummaryOf(const pReg: TRegistry; const pWords, pFlag: string): string;
var
  lWords: TArray<string>;
  lE: TFeatureEntry;
  lS: TSurface;
  lF: TFlag;
begin
  Result := '';
  lWords := pWords.Split([' ']);
  if (Length(lWords) = 0) or not pFlag.StartsWith('--') then
    Exit;
  for lE in pReg.Entries do
    for lS in lE.Surfaces do
      if SameText(lS.Kind, 'cli') and SameText(lS.Verb, lWords[0])
        and ((lS.Sub = '') or ((Length(lWords) > 1) and SameText(lS.Sub, lWords[1]))) then
        for lF in lS.Flags do
          if SameText(lF.Name, pFlag) and (lF.Summary <> '') then
            Exit(lF.Summary);
end;

function CommandsOfUsage(const pUsage: string): TArray<TConsoleCommand>;
var
  lSyntax, lProse: string;
  lCmd: TConsoleCommand;
begin
  Result := nil;
  SplitProse(pUsage, lSyntax, lProse);
  for var lOne: string in ExpandSubVerbs(lSyntax) do
  begin
    lCmd := CommandOf(lOne, lProse);
    if lCmd.Form.Words <> '' then
      Result := Result + [lCmd];
  end;
end;

function ConsoleCommands(const pReg: TRegistry): TArray<TConsoleCommand>;
var
  lNew: TArray<TConsoleCommand>;
  lI, lFirst: Integer;
begin
  Result := nil;
  lFirst := 0;  // the commands of the last usage line start here: the lines below it explain all of them
  for var lLine: THelpLine in VerbReferenceRows(pReg) do
    if lLine.Text.StartsWith(USAGE_PREFIX) then
    begin
      lNew := CommandsOfUsage(Copy(lLine.Text, Length(USAGE_PREFIX) + 1, MaxInt));
      for lI := 0 to High(lNew) do
        lNew[lI].EntryIndex := lLine.EntryIndex;
      lFirst := Length(Result);
      Result := Result + lNew;
    end
    else if lLine.Text.Trim <> '' then
      for lI := lFirst to High(Result) do
        Result[lI].Form.Help := Trim(Result[lI].Form.Help + #10 + lLine.Text.Trim);
  for lI := 0 to High(Result) do
    for var lP: Integer := 0 to High(Result[lI].Form.Params) do
      Result[lI].Form.Params[lP].Help := ParamHelpOf(Result[lI].Form.Help, Result[lI].Form.Params[lP].Flag);
      if Result[lI].Form.Params[lP].Help = '' then
        Result[lI].Form.Params[lP].Help := FlagSummaryOf(pReg, Result[lI].Form.Words, Result[lI].Form.Params[lP].Flag);
end;

{ ---- JSON ---- }

procedure PutText(pObj: TJSONObject; const pName, pValue: string);
begin
  if pValue <> '' then
    pObj.AddPair(pName, pValue);
end;

procedure PutTrue(pObj: TJSONObject; const pName: string; pValue: Boolean);
begin
  if pValue then
    pObj.AddPair(pName, TJSONBool.Create(True));
end;

function StringArray(const pItems: TArray<string>): TJSONArray;
begin
  Result := TJSONArray.Create;
  for var lItem: string in pItems do
    Result.Add(lItem);
end;

function ParamJson(const pParam: TDLParam; pWrites: Boolean): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', pParam.Flag);
  PutText(Result, 'arg', pParam.Arg);
  PutText(Result, 'help', pParam.Help);
  Result.AddPair('kind', KIND_NAMES[pParam.Kind]);
  if pParam.Choices <> nil then
    Result.AddPair('values', StringArray(pParam.Choices));
  PutTrue(Result, 'required', not pParam.Optional);
  PutTrue(Result, 'alternative', pParam.Alternative);
  PutTrue(Result, 'repeatable', pParam.Repeatable);
  PutTrue(Result, 'writes', pWrites);
end;

function ExclusiveJson(const pGroups: TArray<TExclusiveGroup>): TJSONArray;
var
  lObj: TJSONObject;
  lAlts: TJSONArray;
begin
  Result := TJSONArray.Create;
  for var lGroup: TExclusiveGroup in pGroups do
  begin
    lObj := TJSONObject.Create;
    Result.AddElement(lObj);
    PutTrue(lObj, 'required', lGroup.Required);
    lAlts := TJSONArray.Create;
    lObj.AddPair('alternatives', lAlts);
    for var lAlt: TArray<string> in lGroup.Alternatives do
      lAlts.AddElement(StringArray(lAlt));
  end;
end;

function CommandJson(const pReg: TRegistry; const pCmd: TConsoleCommand): TJSONObject;
var
  lParams: TJSONArray;
  lEntry: TFeatureEntry;
  lI: Integer;
begin
  lEntry := pReg.Entries[pCmd.EntryIndex];
  Result := TJSONObject.Create;
  Result.AddPair('verb', pCmd.Form.Words);
  PutText(Result, 'group', lEntry.GroupTitle);
  PutText(Result, 'groupId', lEntry.Group);
  PutText(Result, 'entry', lEntry.Id);
  PutText(Result, 'title', lEntry.Title);
  PutText(Result, 'about', lEntry.Summary);
  PutText(Result, 'wikiPage', lEntry.WikiPage);
  Result.AddPair('usage', pCmd.Form.Usage);
  { The loader shows 'summary' as the command's help: the prose, else the entry's one line. }
  PutText(Result, 'summary', (if pCmd.Form.Help <> '' then pCmd.Form.Help else lEntry.Summary));
  PutTrue(Result, 'writes', pCmd.Writes);
  lParams := TJSONArray.Create;
  Result.AddPair('params', lParams);
  for lI := 0 to High(pCmd.Form.Params) do
    lParams.AddElement(ParamJson(pCmd.Form.Params[lI], pCmd.ParamWrites[lI]));
  if pCmd.Exclusive <> nil then
    Result.AddPair('exclusive', ExclusiveJson(pCmd.Exclusive));
end;

function RenderConsoleCommands(const pReg: TRegistry): string;
var
  lRoot, lRow: TJSONObject;
  lGroups, lCommands: TJSONArray;
begin
  lRoot := TJSONObject.Create;
  try
    lRoot.AddPair('schema', TJSONNumber.Create(SCHEMA_VERSION));
    lRoot.AddPair('note', 'GENERATED by featuregen from features\entries -- do not edit; run featuregen build --all');
    lGroups := TJSONArray.Create;
    lRoot.AddPair('groups', lGroups);
    for var lGroup: TNamedRow in pReg.Groups do
    begin
      lRow := TJSONObject.Create;
      lGroups.AddElement(lRow);
      lRow.AddPair('id', lGroup.Id);
      lRow.AddPair('title', lGroup.Title);
      lRow.AddPair('order', TJSONNumber.Create(lGroup.Order));
    end;
    lCommands := TJSONArray.Create;
    lRoot.AddPair('verbs', lCommands);
    for var lCmd: TConsoleCommand in ConsoleCommands(pReg) do
      lCommands.AddElement(CommandJson(pReg, lCmd));
    { v210 N49: every IDE menu item, full path, for the command search (DragLint.Plugin.CommandSearch). }
    lCommands := TJSONArray.Create;
    lRoot.AddPair('menus', lCommands);
    for var lEntry: TFeatureEntry in pReg.Entries do
      for var lSurface: TSurface in lEntry.Surfaces do
        if (lSurface.Kind = 'ide-menu') and (lSurface.Path <> '') then
        begin
          lRow := TJSONObject.Create;
          lCommands.AddElement(lRow);
          lRow.AddPair('path', lSurface.Path);
          PutText(lRow, 'group', lEntry.GroupTitle);
          PutText(lRow, 'groupId', lEntry.Group);
          PutText(lRow, 'entry', lEntry.Id);
          PutText(lRow, 'title', lEntry.Title);
          PutText(lRow, 'about', lEntry.Summary);
        end;
    Result := CanonicalJson(lRoot, nil);
  finally
    lRoot.Free;
  end;
end;

{ ---- problems and the guard ---- }

function HiddenSyntax(const pUsage: string): TArray<string>;
var
  lSyntax, lProse: string;
  lScanner: TGroupScanner;
  lCmds: TArray<TConsoleCommand>;
begin
  Result := nil;
  lCmds := CommandsOfUsage(pUsage);
  if lCmds = nil then
    Exit;
  SplitProse(pUsage, lSyntax, lProse);
  lScanner := Default(TGroupScanner);
  lScanner.Scan(lSyntax);
  if lScanner.SecondCommand <> '' then
    Result := Result + [Format('%s: a second command on the same help line: ''%s'' -- give it a line of its own',
      [lCmds[0].Form.Words, lScanner.SecondCommand.Trim])];
  for var lM: TMatch in TRegEx.Matches(pUsage, '\[(--[a-z][A-Za-z0-9-]*)') do
    if not HasFlag(lCmds[0].Form, lM.Groups[1].Value) then
      Result := Result + [Format('%s: %s is written outside the usage of its help line -- move it into the usage', [lCmds[0].Form.Words,
        lM.Groups[1].Value])];
end;

function HasWriteMark(const pCmd: TConsoleCommand): Boolean;
begin
  Result := pCmd.Writes;
  for var lOne: Boolean in pCmd.ParamWrites do
    Result := Result or lOne;
end;

function ConsoleProblems(const pReg: TRegistry): TArray<string>;
begin
  Result := nil;
  for var lLine: THelpLine in VerbReferenceRows(pReg) do
    if lLine.Text.StartsWith(USAGE_PREFIX) then
      Result := Result + HiddenSyntax(Copy(lLine.Text, Length(USAGE_PREFIX) + 1, MaxInt));
  for var lCmd: TConsoleCommand in ConsoleCommands(pReg) do
    if not HasWriteMark(lCmd) and not MatchStr(lCmd.Form.Words, READ_ONLY) then
      Result := Result + [Format('%s: nothing says whether it writes -- name it in READ_ONLY or WRITING of FeatureGen.ConsoleModel.pas',
        [lCmd.Form.Words])];
end;

{ '|words|words|' of the document. }
function CommandWords(const pJson: string): string;
var
  lRoot, lList: TJSONValue;
begin
  lRoot := TJSONObject.ParseJSONValue(pJson);
  try
    lList := (if lRoot is TJSONObject then TJSONObject(lRoot).GetValue('verbs') else nil);
    if lList is not TJSONArray then
      raise EFeatureJson.Create(CONSOLE_COMMANDS_PATH + ': no verbs array');
    Result := '|';
    for var lCmd: TJSONValue in TJSONArray(lList) do
      Result := Result + Prop(lCmd, 'verb') + '|';
  finally
    lRoot.Free;
  end;
end;

function VerbsWithoutCommand(const pHelp, pJson: string): TArray<string>;
var
  lKnown: string;
  lInUsage: Boolean;
begin
  Result := nil;
  lKnown := CommandWords(pJson);
  lInUsage := False;
  for var lLine: string in pHelp.Replace(#13, '').Split([#10]) do
    if not lInUsage then
      lInUsage := lLine.StartsWith(USAGE_HEAD)
    else if (lLine <> '') and (lLine[1] <> ' ') then
      Break
    else if lLine.StartsWith(USAGE_PREFIX) then
      for var lCmd: TConsoleCommand in CommandsOfUsage(Copy(lLine, Length(USAGE_PREFIX) + 1, MaxInt)) do
        if not lKnown.Contains('|' + lCmd.Form.Words + '|') then
        begin
          lKnown := lKnown + lCmd.Form.Words + '|';
          Result := Result + [lCmd.Form.Words];
        end;
end;

end.
