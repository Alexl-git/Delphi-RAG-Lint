unit DRagLint.V210.SqlPsql;

{ 2.1 lane RULESCHEMA -- the checks on the body of one Firebird procedure, trigger, function or EXECUTE BLOCK:
    sql-hidden-exception   -- WHEN ANY DO with a handler that does nothing
    sql-unused-variable    -- a declared variable that nothing names
    sql-cursor-not-closed  -- OPEN without CLOSE
  A body with a computed part or with procedures of its own is not checked for variables. }

interface

uses
  DRagLint.V200.SqlShape
  , DRagLint.V210.SqlScript
  ;

const
  /// <summary>A handler for every error that does nothing.</summary>
  RULE_SQL_HIDDEN = 'sql-hidden-exception';
  /// <summary>A local variable that nothing uses.</summary>
  RULE_SQL_UNUSED = 'sql-unused-variable';
  /// <summary>A cursor that is opened and not closed.</summary>
  RULE_SQL_CURSOR = 'sql-cursor-not-closed';

/// <summary>WHEN ANY DO whose handler is empty or only leaves the block.</summary>
/// <param name="ASql">The statement.</param>
/// <param name="AText">The text the tokens come from: a comment inside the handler makes it deliberate.</param>
/// <returns>The hits; nil when none or when the statement is no procedure.</returns>
function FindHiddenExceptions(const ASql: TSqlTokens; const AText: string): TArray<TSqlHit>;

/// <summary>Declared variables and cursors that nothing names.</summary>
/// <param name="ASql">The statement.</param>
/// <returns>The hits; nil when none or when the statement is no procedure.</returns>
/// <remarks>
/// A column of the same name counts as a use.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V210.SchemaRules.TFileTexts.Check (DRagLint.V210.SchemaRules.pas)</para>
/// <para>Calls: DRagLint.V210.SqlPsql.BodyStart, DRagLint.V210.SqlPsql.DeclaredNames, DRagLint.V210.SqlPsql.HasHole, DRagLint.V210.SqlScript.SqlHit, DRagLint.V210.SqlScript.SqlNameOf, System.SysUtils.Format/2, System.SysUtils.SameText/2</para>
/// <seealso cref="DRagLint.V210.SqlPsql.BodyStart"/>
/// <seealso cref="DRagLint.V210.SqlPsql.DeclaredNames"/>
/// <seealso cref="DRagLint.V210.SqlPsql.HasHole"/>
/// <seealso cref="DRagLint.V210.SqlScript.SqlHit"/>
/// <seealso cref="DRagLint.V210.SqlScript.SqlNameOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindUnusedVariables(const ASql: TSqlTokens): TArray<TSqlHit>;

/// <summary>Declared cursors with an OPEN and no CLOSE.</summary>
/// <param name="ASql">The statement.</param>
/// <returns>One hit per cursor, at its first OPEN; nil when none.</returns>
function FindOpenCursors(const ASql: TSqlTokens): TArray<TSqlHit>;

implementation

uses
  System.SysUtils
  ;

const
  MSG_HIDDEN = 'WHEN ANY DO with an empty handler: every error disappears and the changes of the block are undone in silence -- handle the expected error by name, or log it and raise it again.';
  MSG_UNUSED = 'Variable %s is declared and never used.';
  MSG_CURSOR = 'Cursor %s is opened and never closed: it stays open to the end of the procedure, and a second OPEN fails -- add CLOSE %0:s.';
  ANY_DO = 2;  // from WHEN to DO

{ The index of the main BEGIN; -1 when the statement has no body or has procedures of its own. }
function BodyStart(const ASql: TSqlTokens): Integer;
begin
  if IsModuleHead(ASql, 0) then
    for Result:= 0 to High(ASql) do
    begin
      if ASql[Result].IsWord('BEGIN') then Exit;
      if ASql[Result].IsWord('DECLARE') and InWords(TokenAt(ASql, Result + 1), ['PROCEDURE', 'FUNCTION']) then Break;
    end;
  Result:= -1;
end;

{ The names after DECLARE [VARIABLE]. }
function DeclaredNames(const ASql: TSqlTokens; ABody: Integer): TArray<Integer>;
begin
  Result:= nil;
  for var I: Integer:= 0 to ABody - 1 do
    if ASql[I].IsWord('DECLARE') then
    begin
      var At: Integer:= if TokenAt(ASql, I + 1).IsWord('VARIABLE') then I + 2 else I + 1;
      if IsNameToken(TokenAt(ASql, At)) then Result:= Result + [At];
    end;
end;

function HasHole(const ASql: TSqlTokens): Boolean;
begin
  for var T: TSqlToken in ASql do
    if T.Kind = stkHole then Exit(True);
  Result:= False;
end;

function FindUnusedVariables(const ASql: TSqlTokens): TArray<TSqlHit>;
begin
  Result:= nil;
  var Body: Integer:= BodyStart(ASql);
  if (Body < 0) or HasHole(ASql) then Exit;
  for var At: Integer in DeclaredNames(ASql, Body) do
  begin
    var Name: string:= SqlNameOf(ASql[At]);
    var Used: Boolean:= False;
    for var I: Integer:= 0 to High(ASql) do
      Used:= Used or ((I <> At) and SameText(SqlNameOf(ASql[I]), Name));
    if not Used then Result:= Result + [SqlHit(RULE_SQL_UNUSED, ASql[At], Format(MSG_UNUSED, [Name]))];
  end;
end;

{ The first AVerb <cursor>; -1 when there is none. }
function CursorCall(const ASql: TSqlTokens; ABody: Integer; const AVerb, ACursor: string): Integer;
begin
  for Result:= ABody to High(ASql) do
    if ASql[Result].IsWord(AVerb) and SameText(SqlNameOf(TokenAt(ASql, Result + 1)), ACursor) then Exit;
  Result:= -1;
end;

function FindOpenCursors(const ASql: TSqlTokens): TArray<TSqlHit>;
begin
  Result:= nil;
  var Body: Integer:= BodyStart(ASql);
  if (Body < 0) or HasHole(ASql) then Exit;
  for var At: Integer in DeclaredNames(ASql, Body) do
  begin
    if not (TokenAt(ASql, At + 1).IsWord('CURSOR') or TokenAt(ASql, At + 2).IsWord('CURSOR')) then Continue;
    var Name: string:= SqlNameOf(ASql[At]);
    var Open: Integer:= CursorCall(ASql, Body, 'OPEN', Name);
    if (Open >= 0) and (CursorCall(ASql, Body, 'CLOSE', Name) < 0) then
      Result:= Result + [SqlHit(RULE_SQL_CURSOR, ASql[Open + 1], Format(MSG_CURSOR, [Name]))];
  end;
end;

{ The last token of the handler that begins at AFirst: its END, or the ; of a single statement. }
function HandlerEnd(const ASql: TSqlTokens; AFirst: Integer): Integer;
begin
  var Depth: Integer:= 0;
  for Result:= AFirst to High(ASql) do
  begin
    if InWords(ASql[Result], ['BEGIN', 'CASE']) then Inc(Depth)
    else if ASql[Result].IsWord('END') then Dec(Depth);
    if (Depth = 0) and (ASql[Result].IsWord('END') or ASql[Result].IsSymbol(';')) then Exit;
  end;
  Result:= High(ASql);
end;

function DoesNothing(const ASql: TSqlTokens; AFirst, ALast: Integer): Boolean;
begin
  for var I: Integer:= AFirst to ALast do
    if not (ASql[I].IsSymbol(';') or InWords(ASql[I], ['BEGIN', 'END', 'EXIT', 'SUSPEND', 'LEAVE', 'CONTINUE', 'BREAK'])) then Exit(False);
  Result:= True;
end;

function FindHiddenExceptions(const ASql: TSqlTokens; const AText: string): TArray<TSqlHit>;
begin
  Result:= nil;
  if not IsModuleHead(ASql, 0) then Exit;
  for var I: Integer:= 0 to High(ASql) - ANY_DO do
  begin
    if not (ASql[I].IsWord('WHEN') and ASql[I + 1].IsWord('ANY') and ASql[I + ANY_DO].IsWord('DO')) then Continue;
    var First: Integer:= I + ANY_DO + 1;
    var Last : Integer:= HandlerEnd(ASql, First);
    if (First > Last) or (not DoesNothing(ASql, First, Last)) then Continue;
    var Written: string:= Copy(AText, ASql[I].Pos, ASql[Last].EndPos - ASql[I].Pos);
    if not (Written.Contains('--') or Written.Contains('/*')) then Result:= Result + [SqlHit(RULE_SQL_HIDDEN, ASql[I], MSG_HIDDEN)];
  end;
end;

end.
