unit DRagLint.Console.Writes;

/// <summary>Which commands write, as DATA: the console asks before it runs one.</summary>
/// <remarks>Pure functions, no VCL. The rules are a table (WriteRules): a new writing verb or flag is one more row.
/// "Writes" means: changes source files, the repository, a configuration or the system. Filling the index of the
/// open project (<c>index</c>) is the console's everyday work and does not ask.</remarks>

interface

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

/// <summary>The table.</summary>
/// <returns>Every rule, in the order they are tried.</returns>
function WriteRules: TArray<TDLWriteRule>;

/// <summary>Says whether a command writes.</summary>
/// <param name="pArgs">The arguments without 'drag-lint', as typed or built.</param>
/// <returns>The reason of the first rule that matches; '' when the command only reads.</returns>
/// <remarks>A quoted word is a value, never a flag: <c>query --text "--apply"</c> reads.</remarks>
function WriteReason(const pArgs: string): string;

implementation

uses
  System.SysUtils;

const
  RULES: array[0..13] of TDLWriteRule = (
    (Words: ''; Flag: '--apply'; Unless: '--dry-run'; Reason: '--apply writes the source files or the data the command names'),
    (Words: ''; Flag: '--in-place'; Unless: '--dry-run'; Reason: '--in-place overwrites the real files'),
    (Words: 'format'; Flag: ''; Unless: '--dry-run;--diff'; Reason: 'format rewrites the file in place'),
    (Words: 'init'; Flag: ''; Unless: '--dry-run'; Reason: 'init writes the project configuration'),
    (Words: 'purge-locals'; Flag: ''; Unless: ''; Reason: 'purge-locals drops rows from the index database'),
    (Words: 'mcp-config'; Flag: ''; Unless: '--dry-run'; Reason: 'mcp-config writes the configuration file of an AI client'),
    (Words: 'protocol register'; Flag: ''; Unless: '--dry-run'; Reason: 'protocol register changes the registry of the current user'),
    (Words: 'protocol unregister'; Flag: ''; Unless: '--dry-run'; Reason: 'protocol unregister changes the registry of the current user'),
    (Words: 'stop-now'; Flag: ''; Unless: '--dry-run'; Reason: 'stop-now ends the running engines'),
    (Words: 'ide-release'; Flag: ''; Unless: '--status'; Reason: 'ide-release changes the hold that keeps the IDE plugin from starting engines'),
    (Words: 'rules disable'; Flag: ''; Unless: ''; Reason: 'rules disable writes the lint configuration'),
    (Words: 'rules enable'; Flag: ''; Unless: ''; Reason: 'rules enable writes the lint configuration'),
    (Words: 'repo import-fb'; Flag: ''; Unless: ''; Reason: 'repo import-fb copies the Firebird registry into the repository file'),
    (Words: 'repo backup'; Flag: ''; Unless: 'list;purge'; Reason: 'repo backup writes a backup file'));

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