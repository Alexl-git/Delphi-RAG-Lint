unit DRagLint.Console.Writes;

/// <summary>Which commands write, as DATA: the console asks before it runs one.</summary>
/// <remarks>Pure functions, no VCL. The rules are a table (WriteRules): a new writing verb or flag is one more row.
/// "Writes" means: changes source files, the repository, a configuration or the system. Filling the index of the
/// open project (<c>index</c>) is the console's everyday work and does not ask.</remarks>

interface

uses
  DRagLint.Console.Model;

type
  /// <summary>One row of the table.</summary>
  TDLWriteRule = record
    /// <summary>The verb words the command must start with ('repo import-fb'); '' = any command.</summary>
    Words: string;
    /// <summary>A flag that makes the command write; '' = the verb alone writes.</summary>
    Flag: string;
    /// <summary>Words or flags, separated by ';', of which one cancels the rule (a dry run, a status question); '' = none.</summary>
    Unless: string;
    /// <summary>What the command does, in words the confirmation shows.</summary>
    Reason: string;
  end;

  /// <summary>One exception of the registry's writes marks: a daily command that does not ask in its usual form.</summary>
  TDLQuietRule = record
    /// <summary>The verb words the rule covers ('index').</summary>
    Words: string;
    /// <summary>Flags, separated by ';', of which one makes the command ask after all (a rebuild).</summary>
    AskFlags: string;
    /// <summary>A flag the command needs to stay quiet ('--project': the chosen project); '' = none.</summary>
    NeedsFlag: string;
    /// <summary>The flag that names the database; when given, it must be the project's own, else the command asks. '' = none.</summary>
    DbFlag: string;
    /// <summary>Why the usual form is quiet.</summary>
    Why: string;
    /// <summary>What the confirmation says when the command asks after all.</summary>
    AskReason: string;
  end;

/// <summary>The exceptions to the registry's writes marks (owner ruling 2026-12-16).</summary>
/// <returns>Every exception row.</returns>
function QuietRules: TArray<TDLQuietRule>;  // dl:ok unused-public-symbol@396e -- REVIEWED 2026-12-18 CONSOLELINT: test-only API: the DLTester area v170console tests it; that project is not in this index

/// <summary>The table.</summary>
/// <returns>Every rule, in the order they are tried.</returns>
function WriteRules: TArray<TDLWriteRule>;  // dl:ok unused-public-symbol@f278 -- REVIEWED 2026-12-18 CONSOLELINT: test-only API: the DLTester area v170console tests it; that project is not in this index

/// <summary>Says whether a command writes.</summary>
/// <param name="pArgs">The arguments without 'drag-lint', as typed or built.</param>
/// <returns>The reason of the first rule that matches; '' when the command only reads.</returns>
/// <remarks>A quoted word is a value, never a flag: <c>query --text "--apply"</c> reads.</remarks>
function WriteReason(const pArgs: string): string;

/// <summary>Says whether a filled-in form writes.</summary>
/// <param name="pForm">The command.</param>
/// <param name="pValues">One value per parameter, same order; '' = not given.</param>
/// <param name="pArgs">The arguments as they will run (the form's own, or what the user typed).</param>
/// <param name="pOwnDb">The database of the chosen project; an index into any other database asks.</param>
/// <returns>A form that came from console-commands.json: the registry's marks decide (the verb writes, or a parameter that
/// makes it write is given; --dry-run says no). Any other form: the rule table, which is the stricter reading of a
/// usage line that carries no marks. A QuietRules row keeps a daily command (index of the chosen project) silent. '' when the command only reads.</returns>
function WriteReasonFor(const pForm: TDLCommandForm; const pValues: TArray<string>; const pArgs: string; const pOwnDb: string = ''): string;

implementation

uses
  System.SysUtils;

const
  QUIET: array[0..0] of TDLQuietRule = (
    (Words: 'index'; AskFlags: '--rebuild;--recompile;--fresh;--all'; NeedsFlag: '--project'; DbFlag: '--db';
     Why: 'index of the chosen project is the daily command: it refills its own index and can be repeated';
     AskReason: 'this index run rebuilds, covers every project, or writes a database that is not the chosen project''s own'));
  RULES: array[0..19] of TDLWriteRule = (
    (Words: ''; Flag: '--apply'; Unless: '--dry-run'; Reason: '--apply writes the source files or the data the command names'),
    (Words: ''; Flag: '--in-place'; Unless: '--dry-run'; Reason: '--in-place overwrites the real files'),
    (Words: 'format'; Flag: ''; Unless: '--dry-run;--diff'; Reason: 'format rewrites the file in place'),
    (Words: 'form-realign'; Flag: '--undo'; Unless: ''; Reason: 'form-realign --undo writes the old bytes of the form files'),
    (Words: 'form-colours'; Flag: '--undo'; Unless: ''; Reason: 'form-colours --undo writes the old bytes of the forms and units'),
    (Words: 'form-remove-container'; Flag: '--undo'; Unless: ''; Reason: 'form-remove-container --undo writes the old bytes of the form and its unit'),
    (Words: 'undo-change'; Flag: ''; Unless: ''; Reason: 'undo-change writes the old bytes of the files of the last change'),
    (Words: 'init'; Flag: ''; Unless: '--dry-run'; Reason: 'init writes the project configuration'),
    (Words: 'purge-locals'; Flag: ''; Unless: ''; Reason: 'purge-locals drops rows from the index database'),
    (Words: 'mcp-config'; Flag: ''; Unless: '--dry-run'; Reason: 'mcp-config writes the configuration file of an AI client'),
    (Words: 'protocol register'; Flag: ''; Unless: '--dry-run'; Reason: 'protocol register changes the registry of the current user'),
    (Words: 'protocol unregister'; Flag: ''; Unless: '--dry-run'; Reason: 'protocol unregister changes the registry of the current user'),
    (Words: 'rule-allow'; Flag: ''; Unless: '--dry-run'; Reason: 'rule-allow lets the rules that came with a project run on this machine'),
    (Words: 'stop-now'; Flag: ''; Unless: '--dry-run'; Reason: 'stop-now ends the running engines'),
    (Words: 'ide-release'; Flag: ''; Unless: '--status'; Reason: 'ide-release changes the hold that keeps the IDE plugin from starting engines'),
    (Words: 'rules disable'; Flag: ''; Unless: ''; Reason: 'rules disable writes the lint configuration'),
    (Words: 'rules enable'; Flag: ''; Unless: ''; Reason: 'rules enable writes the lint configuration'),
    (Words: 'repo import-fb'; Flag: ''; Unless: ''; Reason: 'repo import-fb copies the Firebird registry into the repository file'),
    (Words: 'repo backup'; Flag: ''; Unless: 'list;purge'; Reason: 'repo backup writes a backup file'),
    (Words: 'index'; Flag: '--rebuild'; Unless: '--dry-run'; Reason: 'index --rebuild drops the index and builds it again'));

type
  TToken = record
    Text: string;
    Quoted: Boolean;
  end;

{ Splits like a command line: a quote groups, and a word that had a quote is a value. }
function Tokens(const pArgs: string): TArray<TToken>;
var
  I: Integer;
  InQuote, Started: Boolean;
  Cur: TToken;
begin
  Result := nil;
  InQuote := False;
  Started := False;
  Cur := Default(TToken);
  for I := 1 to Length(pArgs) do
    if pArgs[I] = '"' then
    begin
      InQuote := not InQuote;
      Cur.Quoted := True;
      Started := True;
    end
    else if (pArgs[I] = ' ') and not InQuote then
    begin
      if Started then
        Result := Result + [Cur];
      Cur := Default(TToken);
      Started := False;
    end
    else
    begin
      Cur.Text := Cur.Text + pArgs[I];
      Started := True;
    end;
  if Started then
    Result := Result + [Cur];
end;

function HasWord(const pTokens: TArray<TToken>; const pWord: string): Boolean;
var
  T: TToken;
begin
  Result := False;
  for T in pTokens do
    if (not T.Quoted) and (SameText(T.Text, pWord) or SameText(T.Text.Split(['='])[0], pWord)) then
      Exit(True);
end;

function StartsWithWords(const pTokens: TArray<TToken>; const pWords: string): Boolean;
var
  Parts: TArray<string>;
  I: Integer;
begin
  Parts := pWords.Split([' ']);
  if Length(pTokens) < Length(Parts) then
    Exit(False);
  for I := 0 to High(Parts) do
    if pTokens[I].Quoted or not SameText(pTokens[I].Text, Parts[I]) then
      Exit(False);
  Result := True;
end;

function Matches(const pRule: TDLWriteRule; const pTokens: TArray<TToken>): Boolean;
var
  Exempt: string;
begin
  Result := False;
  if (pRule.Words <> '') and not StartsWithWords(pTokens, pRule.Words) then
    Exit;
  if (pRule.Flag <> '') and not HasWord(pTokens, pRule.Flag) then
    Exit;
  for Exempt in pRule.Unless.Split([';']) do
    if (Exempt <> '') and HasWord(pTokens, Exempt) then
      Exit;
  Result := True;
end;

function WriteRules: TArray<TDLWriteRule>;
var
  I: Integer;
begin
  SetLength(Result, Length(RULES));
  for I := 0 to High(RULES) do
    Result[I] := RULES[I];
end;

function QuietRules: TArray<TDLQuietRule>;
var
  I: Integer;
begin
  SetLength(Result, Length(QUIET));
  for I := 0 to High(QUIET) do
    Result[I] := QUIET[I];
end;

function SameFile(const pA, pB: string): Boolean;
begin
  Result := SameText(ExpandFileName(pA), ExpandFileName(pB));
end;

{ A QuietRules row decides for the verb mark: '' = quiet, else the reason to ask. }
function QuietVerdict(const pForm: TDLCommandForm; const pValues: TArray<string>; const pToks: TArray<TToken>;
  const pOwnDb: string; out pAsk: string): Boolean;
var
  Rule: TDLQuietRule;
  Flag: string;
  Idx: Integer;
begin
  Result := False;
  pAsk := '';
  for Rule in QUIET do
  begin
    if not StartsWithWords(pToks, Rule.Words) then
      Continue;
    Result := True;
    for Flag in Rule.AskFlags.Split([';']) do
      if HasWord(pToks, Flag) then
        pAsk := Rule.AskReason;
    if (Rule.NeedsFlag <> '') and not HasWord(pToks, Rule.NeedsFlag) then
      pAsk := Rule.AskReason;
    Idx := pForm.IndexOf(Rule.DbFlag);
    if (Rule.DbFlag <> '') and (Idx >= 0) and (Idx <= High(pValues)) and (pValues[Idx] <> '')
      and not SameFile(pValues[Idx], pOwnDb) then
      pAsk := Rule.AskReason;
    Exit;
  end;
end;

function WriteReasonFor(const pForm: TDLCommandForm; const pValues: TArray<string>; const pArgs: string;
  const pOwnDb: string): string;
var
  Toks: TArray<TToken>;
  I: Integer;
  Ask: string;
begin
  if not pForm.FromJson then
    Exit(WriteReason(pArgs));
  Result := '';
  Toks := Tokens(pArgs);
  if HasWord(Toks, '--dry-run') then
    Exit;
  for I := 0 to High(pForm.Params) do
    if pForm.Params[I].Writes and (I <= High(pValues)) and (pValues[I] <> '') then
      Exit(pForm.Params[I].Flag + ' writes: it changes files, a database or settings');
  if not pForm.Writes then
    Exit;
  if QuietVerdict(pForm, pValues, Toks, pOwnDb, Ask) then
    Exit(Ask);
  Result := pForm.Words + ' writes: it changes files, a database, settings or other engines';
end;

function WriteReason(const pArgs: string): string;
var
  Toks: TArray<TToken>;
  Rule: TDLWriteRule;
begin
  Result := '';
  Toks := Tokens(pArgs);
  for Rule in RULES do
    if Matches(Rule, Toks) then
      Exit(Rule.Reason);
end;

end.