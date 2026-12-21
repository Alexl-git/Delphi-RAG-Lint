unit DRagLint.V210.SqlScript;

{ 2.1 lane RULESCHEMA -- what the query, procedure and table rules share: the statements of a SQL text (SET TERM and GO are
  understood, the ; inside a procedure body ends nothing) and the record a check returns. No file, no index. }

interface

uses
  DRagLint.V200.SqlShape
  ;

type
  /// <summary>One defect of a SQL text.</summary>
  TSqlHit = record
    /// <summary>The rule that reports it.</summary>
    RuleId : string;
    /// <summary>Its first character, 1-based, in the checked text.</summary>
    Pos    : Integer;
    /// <summary>Its length in characters, at least 1.</summary>
    Len    : Integer;
    /// <summary>The message.</summary>
    Message: string;
  end;

/// <summary>Builds a hit on one token.</summary>
/// <param name="ARule">The rule id.</param>
/// <param name="AToken">Where it stands.</param>
/// <param name="AMessage">The message.</param>
/// <returns>The hit.</returns>
function SqlHit(const ARule: string; const AToken: TSqlToken; const AMessage: string): TSqlHit;

/// <summary>Splits a SQL text into its statements.</summary>
/// <param name="ATokens">The tokens of the text.</param>
/// <returns>The statements in order, without their terminators; SET TERM statements are left out.</returns>
/// <remarks>
/// A procedure, trigger, function or EXECUTE BLOCK is one statement also where ; is the terminator.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V210.SchemaRules.TFileTexts.Create (DRagLint.V210.SchemaRules.pas)</para>
/// <para>Calls: Copy, DRagLint.V210.SqlScript.IsModuleHead, DRagLint.V210.SqlScript.ModuleEnd, DRagLint.V210.SqlScript.NewTerminator, DRagLint.V210.SqlScript.TerminatorAt, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
/// <para>Returns: Found.ToArray</para>
/// <seealso cref="DRagLint.V210.SqlScript.IsModuleHead"/>
/// <seealso cref="DRagLint.V210.SqlScript.ModuleEnd"/>
/// <seealso cref="DRagLint.V210.SqlScript.NewTerminator"/>
/// <seealso cref="DRagLint.V210.SqlScript.TerminatorAt"/>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SplitSqlStatements(const ATokens: TSqlTokens): TArray<TSqlTokens>;

/// <summary>True for CREATE / ALTER / RECREATE PROCEDURE, TRIGGER, FUNCTION and for EXECUTE BLOCK.</summary>
/// <param name="ATokens">The tokens.</param>
/// <param name="AFirst">The index of the statement's first token.</param>
/// <returns>False for every other statement.</returns>
function IsModuleHead(const ATokens: TSqlTokens; AFirst: Integer): Boolean;

/// <summary>The bracket that closes the group opened at AOpen.</summary>
/// <param name="ATokens">The tokens.</param>
/// <param name="AOpen">The index of the opening bracket.</param>
/// <returns>Its index; Length(ATokens) when the group is not closed.</returns>
function GroupEnd(const ATokens: TSqlTokens; AOpen: Integer): Integer;

/// <summary>True for a word or a quoted name.</summary>
/// <param name="AToken">The token.</param>
/// <returns>Keywords are words too.</returns>
function IsNameToken(const AToken: TSqlToken): Boolean;

/// <summary>The name a token stands for: a bare name in upper case, a quoted one without its quotes, a parameter without its mark.</summary>
/// <param name="AToken">The token.</param>
/// <returns>'' for any other token.</returns>
function SqlNameOf(const AToken: TSqlToken): string;

implementation

uses
  System.SysUtils
  , System.Generics.Collections
  ;

const
  SEMICOLON = ';';
  OR_ALTER = 2;       // tokens of OR ALTER
  SET_TERM_WORDS = 2; // tokens before the new terminator

function SqlHit(const ARule: string; const AToken: TSqlToken; const AMessage: string): TSqlHit;
begin
  Result.RuleId := ARule;
  Result.Pos    := AToken.Pos;
  Result.Len    := Length(AToken.Text);
  Result.Message:= AMessage;
end;

function IsNameToken(const AToken: TSqlToken): Boolean;
begin
  Result:= AToken.Kind in [stkWord, stkQuoted];
end;

function SqlNameOf(const AToken: TSqlToken): string;
begin
  case AToken.Kind of
    stkWord  : Result:= UpperCase(AToken.Text);
    stkQuoted: Result:= Copy(AToken.Text, 2, Length(AToken.Text) - 2);
    stkParam : Result:= UpperCase(Copy(AToken.Text, 2, MaxInt));
  else
    Result:= '';
  end;
end;

function GroupEnd(const ATokens: TSqlTokens; AOpen: Integer): Integer;
begin
  var Depth: Integer:= 0;
  for Result:= AOpen to High(ATokens) do
    if ATokens[Result].IsSymbol('(') then Inc(Depth)
    else if ATokens[Result].IsSymbol(')') then
    begin
      Dec(Depth);
      if Depth = 0 then Exit;
    end;
  Result:= Length(ATokens);
end;

function IsModuleHead(const ATokens: TSqlTokens; AFirst: Integer): Boolean;
begin
  var Verb: TSqlToken:= TokenAt(ATokens, AFirst);
  if Verb.IsWord('EXECUTE') then Exit(TokenAt(ATokens, AFirst + 1).IsWord('BLOCK'));
  if not InWords(Verb, ['CREATE', 'ALTER', 'RECREATE']) then Exit(False);
  var At: Integer:= AFirst + 1;
  if TokenAt(ATokens, At).IsWord('OR') then Inc(At, OR_ALTER);
  Result:= InWords(TokenAt(ATokens, At), ['PROCEDURE', 'TRIGGER', 'FUNCTION']);
end;

{ The index after the last END of the module that begins at AFirst. A module without a body ends at its first ;. }
function ModuleEnd(const ATokens: TSqlTokens; AFirst: Integer): Integer;
begin
  var Depth: Integer:= 0;
  var HasAs: Boolean:= False;
  Result:= AFirst;
  while Result < Length(ATokens) do
  begin
    var T: TSqlToken:= ATokens[Result];
    if T.IsWord('AS') then HasAs:= True
    else if T.IsSymbol(SEMICOLON) and (not HasAs) then Exit
    else if InWords(T, ['BEGIN', 'CASE']) then Inc(Depth)
    else if T.IsWord('END') then
    begin
      Dec(Depth);
      { a local procedure is followed by the next declaration or the main body }
      if (Depth <= 0) and (not InWords(TokenAt(ATokens, Result + 1), ['BEGIN', 'DECLARE'])) then Exit(Result + 1);
    end;
    Inc(Result);
  end;
end;

{ GO between two batches; GO is also a table alias. }
function IsBatchEnd(const ATokens: TSqlTokens; AAt: Integer): Boolean;
begin
  Result:= ATokens[AAt].IsWord('GO') and ((AAt = High(ATokens)) or InWords(ATokens[AAt + 1], ['CREATE', 'ALTER', 'DROP', 'INSERT', 'UPDATE',
    'DELETE', 'SELECT', 'SET', 'USE', 'EXEC', 'EXECUTE', 'GRANT', 'DECLARE', 'IF', 'GO', 'PRINT']));
end;

{ The number of tokens the terminator takes at AAt; 0 = it does not stand there. }
function TerminatorAt(const ATokens: TSqlTokens; AAt: Integer; const ATerm: string): Integer;
begin
  if (ATerm = SEMICOLON) and IsBatchEnd(ATokens, AAt) then Exit(1);
  var Text: string:= '';
  Result:= 0;
  while (Length(Text) < Length(ATerm)) and (AAt + Result < Length(ATokens)) do
  begin
    Text:= Text + ATokens[AAt + Result].Text;  // dl:ok concat-in-loop@a53c -- RULESCHEMA: a terminator of one or two tokens
    Inc(Result);
  end;
  if not SameText(Text, ATerm) then Result:= 0;
end;

{ The terminator a SET TERM statement sets; '' for any other statement. }
function NewTerminator(const AStatement: TSqlTokens): string;
begin
  Result:= '';
  if TokenAt(AStatement, 0).IsWord('SET') and TokenAt(AStatement, 1).IsWord('TERM') then
    for var I: Integer:= SET_TERM_WORDS to High(AStatement) do Result:= Result + AStatement[I].Text;  // dl:ok concat-in-loop@bbc2 -- RULESCHEMA: a terminator of one or two tokens
end;

function SplitSqlStatements(const ATokens: TSqlTokens): TArray<TSqlTokens>;
begin
  var Found: TList<TSqlTokens>:= TList<TSqlTokens>.Create;
  try
    var Term : string:= SEMICOLON;
    var First: Integer:= 0;
    var At   : Integer:= 0;
    while First < Length(ATokens) do
    begin
      if (At = First) and (Term = SEMICOLON) and IsModuleHead(ATokens, First) then At:= ModuleEnd(ATokens, First);
      var Size: Integer:= if At < Length(ATokens) then TerminatorAt(ATokens, At, Term) else 1;
      if Size = 0 then
      begin
        Inc(At);
        Continue;
      end;
      var Statement: TSqlTokens:= Copy(ATokens, First, At - First);
      var Changed: string:= NewTerminator(Statement);
      if Changed <> '' then Term:= Changed
      else if Length(Statement) > 0 then Found.Add(Statement);
      Inc(At, Size);
      First:= At;
    end;
    Result:= Found.ToArray;
  finally
    Found.Free;
  end;
end;

end.
