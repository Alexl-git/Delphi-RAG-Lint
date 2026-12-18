unit DRagLint.Console.Model;

/// <summary>The command model of the DL Console: what commands the engine has and which fields each one takes.
/// It is DATA read from the engine's own <c>--help</c>, never code: an engine with a new verb gets its form with
/// no change to the console.</summary>
/// <remarks>Pure functions over text: no VCL, no spawn, thread-safe. The planned console-commands.json (slice S2)
/// fills the same records, so the renderer does not change with the source.</remarks>

interface

type
  /// <summary>What kind of editor one parameter gets.</summary>
  TDLParamKind = (pkSwitch, pkText, pkEnum, pkInt, pkFile, pkFolder, pkDb);

  /// <summary>One flag or positional argument of a command.</summary>
  TDLParam = record
    /// <summary>The flag with its dashes ('--db'); '' for a positional argument.</summary>
    Flag: string;
    /// <summary>The argument as the usage line writes it ('&lt;file.sqlite&gt;'); '' for a switch.</summary>
    Arg: string;
    /// <summary>Which editor the form shows.</summary>
    Kind: TDLParamKind;
    /// <summary>The values of a pkEnum parameter, in usage order; nil otherwise.</summary>
    Choices: TArray<string>;
    /// <summary>True inside [...]: the command runs without it.</summary>
    Optional: Boolean;
    /// <summary>True inside (a | b): one of several alternatives.</summary>
    Alternative: Boolean;
    /// <summary>True when it may be given more than once; the value is then a ';' separated list.</summary>
    Repeatable: Boolean;
    /// <summary>True when giving this parameter is what makes the command write (console-commands.json only).</summary>
    Writes: Boolean;
    /// <summary>What the flag does (console-commands.json "help"); '' when no text exists. Only a parameter with text
    /// gets a "?" button.</summary>
    Help: string;
    /// <summary>The label of the field.</summary>
    /// <returns>The flag, or the argument text of a positional; followed by ' *' when the command needs it.</returns>
    function Caption: string;
  end;

  /// <summary>Parameters of which only one alternative can be given (console-commands.json: exclusive).</summary>
  TDLExclusive = record
    /// <summary>True for (a | b): one of them is needed; False for [a | b].</summary>
    Required: Boolean;
    /// <summary>Parameter names per alternative: the flag, or the argument text of a positional. The first name of an
    /// alternative identifies it; the others are fields that belong to it.</summary>
    Alternatives: TArray<TArray<string>>;
  end;

  /// <summary>One usage line of the engine: a verb (with its sub-verb) and its parameters.</summary>
  TDLCommandForm = record
    /// <summary>The fixed words, e.g. 'query find-callers'.</summary>
    Words: string;
    /// <summary>The parameters in usage order.</summary>
    Params: TArray<TDLParam>;
    /// <summary>The usage line as the engine printed it, without 'drag-lint'.</summary>
    Usage: string;
    /// <summary>The explanation: the prose after the usage and the indented lines below it.</summary>
    Help: string;
    /// <summary>The group of the verb tree; '' = let the catalog derive it from the first word.</summary>
    Group: string;
    /// <summary>Position of the group in the tree (the json's groups[].order); 0 = unknown, the group keeps the order
    /// of its first appearance.</summary>
    GroupOrder: Integer;
    /// <summary>True when the form came from console-commands.json, so Writes is a statement of the registry and not a guess.</summary>
    FromJson: Boolean;
    /// <summary>True when a plain run changes files, a database, settings or other engines (json only).</summary>
    Writes: Boolean;
    /// <summary>The registry entry's one-line summary (json only); '' when unknown.</summary>
    About: string;
    /// <summary>The wiki page that explains the command (json only); '' when unknown.</summary>
    WikiPage: string;
    /// <summary>Alternatives that exclude each other (json only).</summary>
    Exclusive: TArray<TDLExclusive>;
    /// <summary>The line of the command list.</summary>
    /// <returns>The usage with runs of blanks collapsed; it tells two forms of one verb apart.</returns>
    function Title: string;
    /// <summary>Finds a parameter by its flag.</summary>
    /// <param name="pFlag">The flag with its dashes.</param>
    /// <returns>The index into Params, or -1.</returns>
    function IndexOf(const pFlag: string): Integer;
  end;

/// <summary>Parses one usage line.</summary>
/// <param name="pUsage">The line without the leading 'drag-lint '.</param>
/// <returns>The form. A piece of the syntax the parser does not know adds no field; Usage keeps the whole line,
/// so the window can show what the form lacks.</returns>
function ParseUsage(const pUsage: string): TDLCommandForm;  // dl:ok unused-public-symbol@87c1 -- REVIEWED 2026-12-16 CONSOLE-S1: the unit of behaviour the DLTester area v170console tests; that project is not in this index

/// <summary>Reads every command of the engine's help.</summary>
/// <param name="pHelp">The complete output of <c>drag-lint --help</c>.</param>
/// <returns>One form per usage line of the 'Usage:' section, in help order; nil when there is no such section.</returns>
function ParseEngineHelp(const pHelp: string): TArray<TDLCommandForm>;

/// <summary>Quotes one argument for a Windows command line (CommandLineToArgvW rules).</summary>
/// <param name="pArg">The raw value.</param>
/// <returns>pArg itself when it has no blank or quote and is not empty; otherwise the quoted form.</returns>
function QuoteArg(const pArg: string): string;

/// <summary>Builds the argument string of a filled-in form.</summary>
/// <param name="pForm">The command.</param>
/// <param name="pValues">One value per parameter, same order; '' = not given. A switch is on when not ''. A
/// repeatable parameter is split at ';' and emitted once per part. Missing trailing values count as ''.</param>
/// <returns>The fixed words and the given parameters in usage order, quoted where needed; without 'drag-lint'.</returns>
function BuildArgs(const pForm: TDLCommandForm; const pValues: TArray<string>): string;

/// <summary>Says which alternative of an exclusive group is filled.</summary>
/// <param name="pForm">The command.</param>
/// <param name="pGroup">Index into pForm.Exclusive.</param>
/// <param name="pValues">One value per parameter, same order; '' = not given.</param>
/// <returns>Index of the one alternative that has a value; -1 when none has; -2 when two or more have.</returns>
function ExclusiveFilled(const pForm: TDLCommandForm; pGroup: Integer; const pValues: TArray<string>): Integer;

/// <summary>Names the first exclusive group that is filled twice.</summary>
/// <param name="pForm">The command.</param>
/// <param name="pValues">One value per parameter, same order.</param>
/// <returns>A sentence naming the alternatives that clash; '' when none does.</returns>
function ExclusiveClash(const pForm: TDLCommandForm; const pValues: TArray<string>): string;  // dl:ok unused-public-symbol@6ae7 -- REVIEWED 2026-12-18 CONSOLELINT: test-only API: the DLTester area v170console tests it; that project is not in this index

/// <summary>The value the project bar puts into a field.</summary>
/// <param name="pForm">The command.</param>
/// <param name="pIndex">Index of the parameter in pForm.Params.</param>
/// <param name="pProject">The chosen project file, or ''.</param>
/// <param name="pDb">The chosen index database, or ''.</param>
/// <returns>pDb for '--db', pProject for a '--project' the command needs, '' for everything else.</returns>
/// <remarks>An 'index' form that does not need '--project' gets NO database: <c>index &lt;folder&gt; --db
/// &lt;project database&gt;</c> widens a project index into a folder index, and only a rebuild undoes that.</remarks>
function DefaultValue(const pForm: TDLCommandForm; pIndex: Integer; const pProject, pDb: string): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  System.Math;

const
  EXCLUSIVE_CLASH = -2;  { ExclusiveFilled: two or more alternatives have a value }
  FLAG_DB = '--db';
  FLAG_PROJECT = '--project';
  ENGINE_WORD = 'drag-lint ';
  USAGE_HEAD = 'Usage:';
  USAGE_INDENT = '  ' + ENGINE_WORD;
  REPEAT_MARK = '...';
  LIST_SEPARATOR = ';';
  PROSE_GAP = 3;  // this many blanks outside brackets end the syntax: the help sets its explanations off so
  FLAG_CHARS = ['a'..'z', 'A'..'Z', '0'..'9', '-'];
  WORD_CHARS = ['a'..'z', '0'..'9', '-'];

type
  { A cursor over one usage line. }
  TUsageParser = record
  strict private
    FText: string;
    FPos: Integer;
    FForm: TDLCommandForm;
    FBrackets: Integer;
    FParens: Integer;
    function Peek(pAhead: Integer = 0): Char;
    function SkipBlanks: Integer;
    function AtFlag: Boolean;
    function ParenIsChoice: Boolean;
    function SkipRemark: Boolean;
    function IsProse(pGap: Integer): Boolean;
    function TakeWhile(const pSet: TSysCharSet): string;
    function TakeArg: string;
    procedure AddParam(const pFlag, pArg: string);
    procedure TakeFlag;
    procedure TakeSyntax;
  public
    function Parse(const pUsage: string): TDLCommandForm;
  end;

{ The parts of pText at each '|' outside <...> and quotes. }
function Alternatives(const pText: string): TArray<string>;
var
  I, Start, Angle: Integer;
  Quoted: Boolean;
begin
  Result := nil;
  Start := 1;
  Angle := 0;
  Quoted := False;
  for I := 1 to Length(pText) do
    case pText[I] of
      '<': Inc(Angle);
      '>': Dec(Angle);
      '"': Quoted := not Quoted;
      '|':
        if (Angle = 0) and not Quoted then
        begin
          Result := Result + [Copy(pText, Start, I - Start)];
          Start := I + 1;
        end;
    end;
  Result := Result + [Copy(pText, Start, MaxInt)];
end;

function IsPlainValue(const pText: string): Boolean;
begin
  Result := pText <> '';
  for var C: Char in pText do
    if not (C.IsLetterOrDigit or CharInSet(C, ['-', '_', '.'])) then
      Exit(False);
end;

function IsEnum(const pParts: TArray<string>): Boolean;
begin
  Result := Length(pParts) > 1;
  for var Part: string in pParts do
    Result := Result and IsPlainValue(Part);
end;

function ContainsAny(const pText: string; const pParts: TArray<string>): Boolean;
begin
  Result := False;
  for var Part: string in pParts do
    Result := Result or pText.Contains(Part);
end;

function KindOf(const pFlag, pArg: string; const pParts: TArray<string>): TDLParamKind;
var
  Name: string;
begin
  if MatchText(pFlag, [FLAG_DB, '--library-db', '--server-db']) then
    Exit(pkDb);
  if pArg = '' then
    Exit(pkSwitch);
  if IsEnum(pParts) then
    Exit(pkEnum);
  Name := pArg.Trim(['<', '>', '"', '[', ']']).ToLower;
  if Name.Contains('.sqlite') then
    Result := pkDb
  else if MatchStr(Name, ['n', 'min', 'minutes', 's', 'ms', 'l', 'c', 'line', 'col']) then
    Result := pkInt
  else if ContainsAny(Name, ['dir', 'folder']) then
    Result := pkFolder
  else if ContainsAny(Name, ['file', 'path', '.pas', '.dproj', '.dfm', '.json', '.txt', '.html']) then
    Result := pkFile
  else
    Result := pkText;
end;

{ TDLParam }

function TDLParam.Caption: string;
begin
  Result := if Flag <> '' then Flag else Arg;
  if not (Optional or Alternative) then
    Result := Result + ' *';
end;

{ TDLCommandForm }

function TDLCommandForm.Title: string;
begin
  Result := string.Join(' ', Usage.Split([' '], TStringSplitOptions.ExcludeEmpty));
end;

function TDLCommandForm.IndexOf(const pFlag: string): Integer;
begin
  for Result := 0 to High(Params) do
    if Params[Result].Flag = pFlag then
      Exit;
  Result := -1;
end;

{ The index of the parameter an exclusive name stands for: a flag, or the argument text of a positional. }
function ParamOfName(const pForm: TDLCommandForm; const pName: string): Integer;
begin
  for Result := 0 to High(pForm.Params) do
    if (pForm.Params[Result].Flag = pName) or ((pForm.Params[Result].Flag = '') and (pForm.Params[Result].Arg = pName)) then
      Exit;
  Result := -1;
end;

function ExclusiveFilled(const pForm: TDLCommandForm; pGroup: Integer; const pValues: TArray<string>): Integer;
var
  A, P: Integer;
  Name: string;
  Filled: Boolean;
begin
  Result := -1;
  for A := 0 to High(pForm.Exclusive[pGroup].Alternatives) do
  begin
    Filled := False;
    for Name in pForm.Exclusive[pGroup].Alternatives[A] do
    begin
      P := ParamOfName(pForm, Name);
      if InRange(P, 0, High(pValues)) and (pValues[P] <> '') then
        Filled := True;
    end;
    if not Filled then
      Continue;
    if Result >= 0 then
      Exit(EXCLUSIVE_CLASH);
    Result := A;
  end;
end;

function ExclusiveClash(const pForm: TDLCommandForm; const pValues: TArray<string>): string;
var
  G: Integer;
  Names: TArray<string>;
  Alt: TArray<string>;
begin
  Result := '';
  for G := 0 to High(pForm.Exclusive) do
    if ExclusiveFilled(pForm, G, pValues) = EXCLUSIVE_CLASH then
    begin
      Names := nil;
      for Alt in pForm.Exclusive[G].Alternatives do
        Names := Names + [Alt[0]];
      Exit('Fill only one of: ' + string.Join(', ', Names));
    end;
end;

{ TUsageParser }

function TUsageParser.Peek(pAhead: Integer): Char;
begin
  Result := if FPos + pAhead <= Length(FText) then FText[FPos + pAhead] else #0;
end;

function TUsageParser.SkipBlanks: Integer;
begin
  Result := 0;
  while Peek = ' ' do
  begin
    Inc(FPos);
    Inc(Result);
  end;
end;

function TUsageParser.AtFlag: Boolean;
begin
  Result := (Peek = '-') and (Peek(1) = '-') and Peek(2).IsLetter;
end;

{ At '(': a choice holds a '|' and starts with a flag or an argument; anything else in parentheses is prose. }
function TUsageParser.ParenIsChoice: Boolean;
var
  I, Depth: Integer;
begin
  Result := False;
  I := 1;
  while Peek(I) = ' ' do
    Inc(I);
  if not CharInSet(Peek(I), ['-', '<']) then
    Exit;
  Depth := 0;
  for I := FPos to Length(FText) do
    case FText[I] of
      '(': Inc(Depth);
      ')':
        begin
          Dec(Depth);
          if Depth = 0 then
            Exit;
        end;
      '|':
        if Depth = 1 then
          Exit(True);
    end;
end;

{ At a '(' that is prose: steps over it when more syntax follows, as in lsp --db <x> (a remark) [--stdio]. }
function TUsageParser.SkipRemark: Boolean;
var
  Close: Integer;
  Rest: string;
begin
  Close := PosEx(')', FText, FPos);
  Rest := if Close > 0 then Copy(FText, Close + 1, MaxInt).TrimLeft else '';
  Result := Rest.StartsWith('[--') or Rest.StartsWith('--');
  if Result then
    FPos := Close + 1;
end;

function TUsageParser.IsProse(pGap: Integer): Boolean;
var
  Rest: string;
begin
  if FBrackets + FParens > 0 then
    Exit(False);
  if Peek = '(' then
    Exit(not ParenIsChoice and not SkipRemark);
  if AtFlag or CharInSet(Peek, ['[', ']', '<', '"', '|', '.', ')']) then
    Exit(False);
  { A bare word still belongs to the verb while no parameter was read. }
  if (FForm.Params <> nil) or not CharInSet(Peek, ['a'..'z']) then
    Exit(True);
  { Behind a wide gap: a sentence, unless flags follow (`repo backup         list [--json]). }
  Rest := Copy(FText, FPos, MaxInt).Trim;
  Result := (pGap >= PROSE_GAP) and (FForm.Words <> '') and Rest.Contains(' ') and not Rest.Contains('--');
end;

function TUsageParser.TakeWhile(const pSet: TSysCharSet): string;
var
  Start: Integer;
begin
  Start := FPos;
  while CharInSet(Peek, pSet) do
    Inc(FPos);
  Result := Copy(FText, Start, FPos - Start);
end;

{ One argument: up to a blank, ']' or ')' outside <...>, quotes and its own brackets; a '|--flag' ends it too. }
function TUsageParser.TakeArg: string;
var
  Start, Angle, Own: Integer;
  Quoted: Boolean;
  C: Char;
begin
  Start := FPos;
  Angle := 0;
  Own := 0;
  Quoted := False;
  while Peek <> #0 do
  begin
    C := Peek;
    if C = '"' then  // dl:ok string-if-chain@957b -- REVIEWED 2026-12-18 CONSOLE: each branch tests a different shape of the argument text, first match wins
      Quoted := not Quoted
    else if C = '<' then
      Inc(Angle)
    else if C = '>' then
      Dec(Angle)
    else if (Angle <= 0) and not Quoted then
    begin
      if (C = ' ') or (C = ')') or ((C = ']') and (Own = 0)) or ((C = '|') and (Peek(1) = '-')) then  // dl:ok boolean-expression-complexity@c4d5 -- REVIEWED 2026-12-18 CONSOLE: five characters that can only be syntax; one list reads best
        Break;
      if (C = '.') and (Own = 0) and (Copy(FText, FPos, Length(REPEAT_MARK)) = REPEAT_MARK) then
        Break;
      if C = '[' then
        Inc(Own);
      if C = ']' then
        Dec(Own);
    end;
    Inc(FPos);
  end;
  Result := Copy(FText, Start, FPos - Start);
end;

procedure TUsageParser.AddParam(const pFlag, pArg: string);
var
  P: TDLParam;
  Parts: TArray<string>;
begin
  if (pFlag <> '') and (FForm.IndexOf(pFlag) >= 0) then
    Exit;
  P := Default(TDLParam);
  Parts := Alternatives(pArg);
  P.Flag := pFlag;
  P.Arg := pArg;
  P.Kind := KindOf(pFlag, pArg, Parts);
  if P.Kind = pkEnum then
    P.Choices := Parts;
  P.Optional := FBrackets > 0;
  P.Alternative := FParens > 0;
  FForm.Params := FForm.Params + [P];
end;

procedure TUsageParser.TakeFlag;
var
  Flag, Arg: string;
  Save: Integer;
begin
  Flag := TakeWhile(FLAG_CHARS);
  Save := FPos;
  Arg := '';
  if (SkipBlanks in [1..PROSE_GAP - 1]) and (CharInSet(Peek, ['<', '"']) or Peek.IsLetterOrDigit) then
    Arg := TakeArg
  else
    FPos := Save;
  AddParam(Flag, Arg);
end;

procedure TUsageParser.TakeSyntax;
var
  Word: string;
begin
  case Peek of
    '[': Inc(FBrackets);
    ']': if FBrackets > 0 then Dec(FBrackets);
    '(': Inc(FParens);
    ')': if FParens > 0 then Dec(FParens);
    '.':
      if (Copy(FText, FPos, Length(REPEAT_MARK)) = REPEAT_MARK) and (FForm.Params <> nil) then
      begin
        FForm.Params[High(FForm.Params)].Repeatable := True;
        Inc(FPos, Length(REPEAT_MARK) - 1);
      end;
    '<', '"':
      begin
        AddParam('', TakeArg);
        Exit;
      end;
  else
    if AtFlag then
    begin
      TakeFlag;
      Exit;
    end;
    Word := TakeWhile(WORD_CHARS);
    if Word <> '' then
    begin
      if (FForm.Params = nil) and (FBrackets + FParens = 0) then
        FForm.Words := Trim(FForm.Words + ' ' + Word);
      Exit;
    end;
  end;
  Inc(FPos);
end;

function TUsageParser.Parse(const pUsage: string): TDLCommandForm;
var
  Gap: Integer;
begin
  FText := pUsage;
  FPos := 1;
  FBrackets := 0;
  FParens := 0;
  FForm := Default(TDLCommandForm);
  FForm.Usage := pUsage.Trim;
  repeat
    Gap := SkipBlanks;
    if (Peek = #0) or IsProse(Gap) then
      Break;
    TakeSyntax;
  until False;
  FForm.Help := Copy(FText, FPos, MaxInt).Trim;
  Result := FForm;
end;

{ free functions }

function ParseUsage(const pUsage: string): TDLCommandForm;
var
  Parser: TUsageParser;
begin
  Parser := Default(TUsageParser);
  Result := Parser.Parse(pUsage);
end;

function ParseEngineHelp(const pHelp: string): TArray<TDLCommandForm>;
var
  Line: string;
  Form: TDLCommandForm;
  InUsage: Boolean;
begin
  Result := nil;
  InUsage := False;
  for Line in pHelp.Split([#13#10, #10]) do
  begin
    if not InUsage then
      InUsage := Line.StartsWith(USAGE_HEAD)
    else if (Line <> '') and (Line[1] <> ' ') then
      Break
    else if Line.StartsWith(USAGE_INDENT) then
    begin
      Form := ParseUsage(Line.Substring(Length(USAGE_INDENT)));
      if Form.Words <> '' then
        Result := Result + [Form];
    end
    else if (Result <> nil) and (Line.Trim <> '') then
      Result[High(Result)].Help := Trim(Result[High(Result)].Help + sLineBreak + Line.Trim);
  end;
end;

function QuoteArg(const pArg: string): string;
var
  Slashes: Integer;
begin
  if (pArg <> '') and (pArg.IndexOfAny([' ', #9, #10, #13, '"']) < 0) then
    Exit(pArg);
  { Backslashes are literal unless a quote follows them. }
  Result := '"';
  Slashes := 0;
  for var C: Char in pArg do
  begin
    if C = '\' then
      Inc(Slashes)
    else
    begin
      if C = '"' then
        Result := Result + StringOfChar('\', Slashes + 1);  // dl:ok concat-in-loop@6faf -- REVIEWED 2026-12-18 CONSOLE: one command line, a handful of parts
      Slashes := 0;
    end;
    Result := Result + C;  // dl:ok concat-in-loop@79b1 -- REVIEWED 2026-12-18 CONSOLE: one command line, a handful of parts
  end;
  Result := Result + StringOfChar('\', Slashes) + '"';
end;

function BuildArgs(const pForm: TDLCommandForm; const pValues: TArray<string>): string;

  procedure Emit(const pParam: TDLParam; const pValue: string);
  begin
    if pParam.Flag <> '' then
      Result := Result + ' ' + pParam.Flag;
    if pParam.Kind <> pkSwitch then
      Result := Result + ' ' + QuoteArg(pValue);
  end;

var
  I: Integer;
  Part: string;
begin
  Result := pForm.Words;
  for I := 0 to High(pForm.Params) do
  begin
    if (I > High(pValues)) or (pValues[I].Trim = '') then
      Continue;
    if pForm.Params[I].Repeatable then
    begin
      for Part in pValues[I].Split([LIST_SEPARATOR], TStringSplitOptions.ExcludeEmpty) do
        Emit(pForm.Params[I], Part.Trim);
    end
    else
      Emit(pForm.Params[I], pValues[I].Trim);
  end;
end;

function DefaultValue(const pForm: TDLCommandForm; pIndex: Integer; const pProject, pDb: string): string;

  function NeedsProject: Boolean;
  var
    At: Integer;
  begin
    At := pForm.IndexOf(FLAG_PROJECT);
    Result := (At >= 0) and not pForm.Params[At].Optional;
  end;

var
  P: TDLParam;
begin
  Result := '';
  P := pForm.Params[pIndex];
  if P.Flag = FLAG_DB then
  begin
    if (pForm.Words <> 'index') or NeedsProject then
      Result := pDb;
  end
  else if (P.Flag = FLAG_PROJECT) and NeedsProject and not (P.Alternative and (pForm.IndexOf(FLAG_DB) >= 0)) then
    Result := pProject;
end;

end.
