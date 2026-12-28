unit DRagLint.Parser.Sql;

(* v0.40.5 Tier 1: Firebird DDL parser for MS*.SQL files.

   Implements IParser for files with extensions .sql / .SQL.
   Scans the source for top-level DDL blocks and emits TSymbol records
   into the shared symbols table (with kind = 'sql_table' / 'sql_column' /
   'sql_trigger' / 'sql_generator' / 'sql_view' / 'sql_procedure' /
   'sql_exception' / 'sql_domain' / 'sql_constraint').

   Recognised statements (case-insensitive):
     CREATE TABLE <name> ( <column_defs> )    + columns
     CREATE GENERATOR <name>
     CREATE SEQUENCE <name>                   (Firebird 3+ synonym)
     CREATE TRIGGER <name> FOR <table>        (trigger references emitted as type_use)
     CREATE VIEW <name>
     CREATE PROCEDURE <name>
     CREATE OR ALTER PROCEDURE <name>
     CREATE EXCEPTION <name>
     CREATE DOMAIN <name>                     (Firebird domain types like D_INTEGER)
     CREATE INDEX <name> ON <table>

   Scope:
     - Symbol-level only. Body of triggers/procedures is NOT parsed for
       INSERT/UPDATE/SELECT refs in v0.40.5 (deferred to v0.40.6 if needed).
     - INSERT/UPDATE INTO FIB$* metadata tables are NOT parsed in v0.40.5
       (deferred -- user-deferred decision).
     - Column data-types stored verbatim in symbols.signature.
     - Identifiers (1.19.0-alpha, D19): a QUOTED table or column name
       ("ACTION", "Mixed Case") is stored the way Firebird stores it --
       quotes stripped, "" unescaped, case kept verbatim. A bare name is
       stored as written in the script (not upper-cased). Other CREATE
       kinds (trigger, view, procedure, ...) still accept bare names only.

   Robustness:
     - Tolerates extra whitespace, comments (-- and /* */), and SET TERM
       blocks.
     - Skips strings, comments, and parenthesised expressions when looking
       for the next top-level statement separator.
     - Doesn't validate semantics -- a malformed CREATE TABLE simply emits
       whatever it can extract before bailing. *)

interface

uses
  System.SysUtils
  , System.Classes
  , System.StrUtils
  , System.Generics.Collections
  , System.RegularExpressions
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.BuildPlanItem (DRagLint.CLI.pas), DRagLint.CLI.DoIndex (DRagLint.CLI.pas), DRagLint.CLI.DoReconcileProject (DRagLint.CLI.pas), DRagLint.CLI.IndexDictionary (DRagLint.CLI.pas), DRagLint.CLI.OutlineFreshParse (DRagLint.CLI.pas)</para>
  /// <para>Used in units: DRagLint.CLI</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFirebirdSqlParser = class(TInterfacedObject, IParser)
    public
      /// <summary><!-- drag-lint:auto sum -->---- TFirebirdSqlParser ----</summary>
      /// <returns><!-- drag-lint:auto -->string -- Observed: 'firebird-sql'.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Implements: DRagLint.Core.Interfaces.IParser.LanguageName</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Parser.Sql.TFirebirdSqlParser.FileExtensions"/>
      /// <seealso cref="DRagLint.Parser.Sql.TFirebirdSqlParser.Parse"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function LanguageName: string                                               ;
      /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: ['.sql'].</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Implements: DRagLint.Core.Interfaces.IParser.FileExtensions</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Parser.Sql.TFirebirdSqlParser.LanguageName"/>
      /// <seealso cref="DRagLint.Parser.Sql.TFirebirdSqlParser.Parse"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function FileExtensions: TArray<string>                                     ;
      /// <param name="ASource"><!-- drag-lint:auto type -->const TBytes</param>
      /// <param name="AFilePath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TParseResult -- Observed: Default(TParseResult).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: Default, DRagLint.Parser.Sql.ComputeLineCol, DRagLint.Parser.Sql.FindMatchingParen, DRagLint.Parser.Sql.ParseColumnList, DRagLint.Parser.Sql.ReadSqlExceptionMessage, DRagLint.Parser.Sql.StoredIdent, DRagLint.Parser.Sql.StripCommentsAndStrings, DRagLint.Parser.Sql.TSqlState.AddRef, DRagLint.Parser.Sql.TSqlState.AddSymbol, DRagLint.Parser.Sql.TSqlState.Create, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.ToArray, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUTF8</para>
      /// <para>Implements: DRagLint.Core.Interfaces.IParser.Parse</para>
      /// <para>Complexity: 14 (cyclomatic, outer body), 153 lines (full implementation)</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Parser.Sql.ComputeLineCol"/>
      /// <seealso cref="DRagLint.Parser.Sql.FindMatchingParen"/>
      /// <seealso cref="DRagLint.Parser.Sql.ParseColumnList"/>
      /// <seealso cref="DRagLint.Parser.Sql.ReadSqlExceptionMessage"/>
      /// <seealso cref="DRagLint.Parser.Sql.StoredIdent"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Parse(const ASource: TBytes; const AFilePath: string): TParseResult;
  end;

implementation

type
  TSqlState = class
    Symbols   : TList<TSymbol>       ;
    References: TList<TReference>    ;
    Literals  : TList<TStringLiteral>;
    constructor Create;
    destructor Destroy; override;
    function AddSymbol(AKind: TSymbolKind; const AName, AQName: string; AParentIdx: Integer; AStartLine, AStartCol, AEndLine,
      AEndCol: Integer; const ASignature: string = ''): Integer;
    procedure AddRef(const AKind, ANameText: string; AStartLine, AStartCol, AEndLine, AEndCol: Integer);
  end;

constructor TSqlState.Create;
begin
  inherited Create;
  Symbols   := TList<TSymbol        >.Create;
  References:= TList<TReference     >.Create;
  Literals  := TList<TStringLiteral >.Create;
end;

destructor TSqlState.Destroy;
begin
  Symbols.Free;
  References.Free;
  Literals.Free;
  inherited;
end;

function TSqlState.AddSymbol(AKind: TSymbolKind; const AName, AQName: string; AParentIdx, AStartLine, AStartCol, AEndLine, AEndCol: Integer; const ASignature: string): Integer;
var
  S: TSymbol;
begin
  S:= Default(TSymbol);
  S.FileId:= -1; { indexer fills }
  S.ParentId     := AParentIdx;
  S.Kind         := AKind;
  S.Name         := AName;
  S.QualifiedName:= AQName;
  S.Signature    := ASignature;
  S.StartLine    := AStartLine;
  S.StartCol     := AStartCol;
  S.EndLine      := AEndLine;
  S.EndCol       := AEndCol;
  Result:= Symbols.Count;
  Symbols.Add(S);
end;

procedure TSqlState.AddRef(const AKind, ANameText: string; AStartLine, AStartCol, AEndLine, AEndCol: Integer);
var
  R: TReference;
begin
  R:= Default(TReference);
  R.FileId:= -1;
  R.Kind     := AKind;
  R.NameText := ANameText;
  R.StartLine:= AStartLine;
  R.StartCol := AStartCol;
  R.EndLine  := AEndLine;
  R.EndCol   := AEndCol;
  References.Add(R);
end;

{ ---- helpers ---- }

procedure ComputeLineCol(const AText: string; APos: Integer; out ALine, ACol: Integer);
var
  I     : Integer;
  LastNl: Integer;
begin
  ALine := 1;
  LastNl:= 0;
  for I:= 1 to APos - 1 do
    if (I <= Length(AText)) and (AText[I] = #10) then
    begin
      Inc(ALine);
      LastNl:= I;
    end;
  ACol:= APos - LastNl;
  if ACol < 1 then ACol:= 1;
end;

function StripCommentsAndStrings(const AText: string; AKeepStrings: Boolean = False): string;
{ Replaces comments and string literals with spaces so the regex passes
  don't see SQL keywords that appear inside them. Length-preserving so
  positions still map back to the original. AKeepStrings (2.11): comments only. }
var
  I         : Integer       ;
  N         : Integer       ;
  C         : Char          ;
  C2        : Char          ;
  Buf       : TStringBuilder;
  InLineCmt : Boolean       ;
  InBlockCmt: Boolean       ;
  InString  : Boolean       ;
begin
  N:= Length(AText);
  Buf:= TStringBuilder.Create(N);
  try
    InLineCmt := False;
    InBlockCmt:= False;
    InString  := False;
    I         := 1;
    while I <= N do
    begin
      C:= AText[I];
      C2:= if I < N then AText[I + 1] else #0;

      if InLineCmt then
      begin
        if C = #10 then InLineCmt:= False;
        if (C = #13) or (C = #10) then Buf.Append(C) else Buf.Append(' ');
      end
      else if InBlockCmt then
      begin
        if (C = '*') and (C2 = '/') then
        begin
          InBlockCmt:= False;
          Buf.Append('  ');
          Inc(I, 2);
          Continue;
        end;
        if (C = #13) or (C = #10) then Buf.Append(C) else Buf.Append(' ');
      end
      else if InString then
      begin
        if C = '''' then
        begin
          if C2 = '''' then
          begin
            Buf.Append(if AKeepStrings then '''''' else '  ');
            Inc(I, 2);
            Continue;
          end
          else InString:= False;
        end;
        if (C = #13) or (C = #10) then Buf.Append(C)
        else if AKeepStrings or (C = '''') then Buf.Append(C)
        else Buf.Append(' ');
      end
      else
      begin
        if (C = '-') and (C2 = '-') then begin InLineCmt:= True; Buf.Append(' '); end
        else if (C = '/') and (C2 = '*') then begin InBlockCmt:= True; Buf.Append(' '); end
        else if C = '''' then begin InString:= True; Buf.Append(''''); end
        else Buf.Append(C);
      end;
      Inc(I);
    end; // while
    Result:= Buf.ToString;
  finally
    Buf.Free;
  end; // try
end; // function

function FindMatchingParen(const AText: string; AOpenIdx: Integer): Integer;
{ Scans from the '(' at AOpenIdx for the matching ')'. Returns 0 on no match.
  String/comment-stripped text only -- callers must pass the cleaned text. }
var
  Depth: Integer;
  I    : Integer;
  N    : Integer;
begin
  Result:= 0;
  N:= Length(AText);
  if (AOpenIdx < 1) or (AOpenIdx > N) or (AText[AOpenIdx] <> '(') then Exit;
  Depth:= 0;
  for I:= AOpenIdx to N do
  begin
    if AText[I]      = '(' then Inc(Depth)
    else if AText[I] = ')' then
    begin
      Dec(Depth);
      if Depth = 0 then Exit(I);
    end;
  end;
end;

// D19 (1.19.0-alpha): reads the Firebird QUOTED identifier that starts at
// AText[APos] (which must be '"') and returns it the way Firebird stores it in
// its metadata: quotes stripped, each doubled "" unescaped to one '"', case kept
// VERBATIM (a quoted identifier is case-sensitive; only an unquoted one is
// folded to upper case by the server -- which this extractor does NOT do for
// unquoted names either; they are stored as written). On return APos is just
// past the closing quote. An unterminated identifier returns everything after
// the opening quote and leaves APos past the end.
function ReadQuotedIdent(const AText: string; var APos: Integer): string;
var
  N, Start: Integer;
begin
  N:= Length(AText);
  Inc(APos); // past the opening quote
  Start:= APos;
  while APos <= N do
  begin
    if AText[APos] = '"' then
    begin
      if (APos < N) and (AText[APos + 1] = '"') then
      begin
        Inc(APos, 2); // an escaped quote, part of the name
        Continue;
      end;
      Break;
    end;
    Inc(APos);
  end;
  Result:= StringReplace(Copy(AText, Start, APos - Start), '""', '"', [rfReplaceAll]);
  if APos <= N then Inc(APos); // past the closing quote
end;

// D19: an identifier as matched by the CREATE-statement regexes -- quoted or
// bare -- in its stored form (see ReadQuotedIdent). A bare identifier is
// returned unchanged.
function StoredIdent(const AMatched: string): string;
var
  P: Integer;
begin
  if (AMatched <> '') and (AMatched[1] = '"') then
  begin
    P:= 1;
    Result:= ReadQuotedIdent(AMatched, P);
  end
  else Result:= AMatched;
end;

// True when AText starts (case-insensitively) with AWord as a WHOLE word:
// the character after it, if any, cannot continue an identifier.
function StartsWithSqlWord(const AText, AWord: string): Boolean;
begin
  Result:= AnsiStartsText(AWord, AText)
    and ((Length(AText) = Length(AWord))
         or not CharInSet(AText[Length(AWord) + 1], ['A'..'Z','a'..'z','0'..'9','_','$']));
end;

{ 2.11: every run of blanks outside a literal becomes one blank. }
function FoldBlanks(const APlain: string): string;
begin
  var InLiteral: Boolean:= False;
  var Pending: Boolean:= False;
  var Used: Integer:= 0;
  SetLength(Result, Length(APlain)); { a blank is only written for one that was read }
  for var Ch: Char in APlain do
  begin
    if (Ch <= ' ') and not InLiteral then
    begin
      Pending:= Used > 0;
      Continue;
    end;
    if Pending then
    begin
      Inc(Used);
      Result[Used]:= ' ';
    end;
    Pending:= False;
    if Ch = '''' then InLiteral:= not InLiteral;
    Inc(Used);
    Result[Used]:= Ch;
  end;
  SetLength(Result, Used);
end;

const
  SQL_IDENT = '("(?:[^"]|"")+"|[A-Za-z_$][A-Za-z0-9_$]*)';
  WORD_CHECK = 'CHECK';

{ 2.11: adds the CHECK constraint whose word CHECK starts at ACheckPos: sql_constraint, text in the signature. AShape has
  neither comments nor literals (brackets are searched there), APlain has the literals. An unnamed one is called CHECK. }
procedure AddCheck(const AShape, APlain, ATable, AName: string; ACheckPos, AStartPos, ATableIdx: Integer; AState: TSqlState);  // dl:ok too-many-parameters@6d4d -- REVIEWED 2026-12-28 2.11: one statement in two forms, its table and two places in it; a record would have these two callers only
var
  Line, Col, EndLine, EndCol: Integer;
begin
  var OpenAt: Integer:= PosEx('(', AShape, ACheckPos);
  var CloseAt: Integer:= FindMatchingParen(AShape, OpenAt);
  if CloseAt = 0 then Exit;
  ComputeLineCol(AShape, AStartPos, Line, Col);
  ComputeLineCol(AShape, CloseAt + 1, EndLine, EndCol);
  var Stored: string:= if AName = '' then WORD_CHECK else StoredIdent(AName);
  AState.AddSymbol(skSqlConstraint, Stored, ATable + '.' + Stored, ATableIdx, Line, Col, EndLine, EndCol,
    FoldBlanks(Copy(APlain, ACheckPos, CloseAt - ACheckPos + 1)));
end;

{ 2.11: ALTER TABLE t ADD [CONSTRAINT c] CHECK (..), also several in one statement. }
procedure ParseAlterChecks(const AShape, APlain: string; AState: TSqlState);
begin
  var RxAdd: TRegEx:= TRegEx.Create('\bADD\s+(?:CONSTRAINT\s+' + SQL_IDENT + '\s+)?(CHECK)\s*\(', [roIgnoreCase]);
  for var Alter: TMatch in TRegEx.Matches(AShape, '\bALTER\s+TABLE\s+' + SQL_IDENT + '\s[^;^]*', [roIgnoreCase]) do
  begin
    var Table: string:= StoredIdent(Alter.Groups[1].Value);
    var TableIdx: Integer:= -1;
    for var I: Integer:= 0 to AState.Symbols.Count - 1 do
      if (AState.Symbols[I].Kind = skSqlTable) and SameText(AState.Symbols[I].Name, Table) then TableIdx:= I;
    for var Add: TMatch in RxAdd.Matches(Alter.Value) do
      AddCheck(AShape, APlain, Table, Add.Groups[1].Value, Alter.Index + Add.Groups[2].Index - 1, Alter.Index + Add.Index - 1,
        TableIdx, AState);
  end;
end;

{ 2.11: what a domain declares, from just after its name to the end of the statement, without AS. }
function DomainText(const AShape, APlain: string; AFrom: Integer): string;
begin
  var Stop: TMatch:= TRegEx.Create('[;^]|\b(?:CREATE|ALTER|COMMIT|GO|SET\s+TERM)\b', [roIgnoreCase]).Match(AShape, AFrom);
  Result:= FoldBlanks(Copy(APlain, AFrom, if Stop.Success then Stop.Index - AFrom else MaxInt));
  if StartsWithSqlWord(Result, 'AS') then Result:= Trim(Copy(Result, Length('AS') + 1, MaxInt));
end;

procedure ParseColumnList(const AShape, AText: string; ATableIdx: Integer; const ATableName: string; AStartPos, AEndPos: Integer; AState: TSqlState);
{ Splits a comma-separated column-def list at the top level (respecting
  nested parens used in NUMERIC(10,2) etc.) and emits a sql_column per item.
  ATableIdx is the table's symbol index for parent linkage. 2.11: the list is
  split on AShape (no comments, no literals), so a comma in a comment or in a
  literal no longer starts a column; AText has the literals, no comments. }
var
  Depth   : Integer;
  I       : Integer;
  Start   : Integer;
  Name    : string ;
  TypeText: string ;
  ColLine : Integer;
  ColCol  : Integer;

  procedure FlushItem(AItemStart, AItemEnd: Integer);
  var
    Item   : string ;
    Trimmed: string ;
    J      : Integer;
  begin
    Item:= Copy(AText, AItemStart, AItemEnd - AItemStart + 1);
    Trimmed:= Trim(Item);
    if Trimmed = '' then Exit;
    { Skip table-level constraint clauses -- as WHOLE words (1.19.0-alpha):
      a bare prefix test dropped real columns named UNIQUE_FLAG and
      CONSTRAINT_NAME (MS1.SQL:3880, :1796). }
    if StartsWithSqlWord(Trimmed, 'PRIMARY KEY') then Exit;
    if StartsWithSqlWord(Trimmed, 'FOREIGN KEY') then Exit;
    if StartsWithSqlWord(Trimmed, 'UNIQUE'     ) then Exit;
    if StartsWithSqlWord(Trimmed, 'CHECK'      ) or StartsWithSqlWord(Trimmed, 'CONSTRAINT') then
    begin
      var Check: TMatch:= TRegEx.Match(Trimmed, '^(?:CONSTRAINT\s+' + SQL_IDENT + '\s+)?(CHECK)\s*\(', [roIgnoreCase]);
      var First: Integer:= AItemStart + Length(Item) - Length(TrimLeft(Item));
      if Check.Success then
        AddCheck(AShape, AText, ATableName, Check.Groups[1].Value, First + Check.Groups[2].Index - 1, First, ATableIdx, AState);
      Exit;
    end;
    { Pull the first word as the column name; rest is the type/signature.
      D19 (1.19.0-alpha): a QUOTED name ("ACTION", "TABLE" -- the reserved
      words Firebird requires to be quoted) used to yield an empty word and
      the column was dropped. It is now read by ReadQuotedIdent and stored the
      Firebird way: quotes stripped, "" unescaped, case kept verbatim. }
    if (Trimmed <> '') and (Trimmed[1] = '"') then
    begin
      J:= 1;
      Name:= ReadQuotedIdent(Trimmed, J);
      TypeText:= Trim(Copy(Trimmed, J, MaxInt)); // J is just past the closing quote
    end
    else
    begin
      J:= 1;
      while (J <= Length(Trimmed)) and (CharInSet(Trimmed[J], ['A'..'Z','a'..'z','0'..'9','_','$'])) do Inc(J);
      Name:= Trim(Copy(Trimmed, 1, J - 1));
      TypeText:= Trim(Copy(Trimmed, J + 1, MaxInt));
    end;
    if Name = '' then Exit;
    { Position the column on its OWN first character, not on AItemStart: the
      item starts just past the comma, so for a column written on its own line
      AItemStart is the newline BEFORE it and the column was recorded one line
      early (2026-09-28, INBOX-sql-column-start-line-one-early). The leading
      blanks Trim removed are exactly what to skip. }
    ComputeLineCol(AText, AItemStart + (Length(Item) - Length(TrimLeft(Item))), ColLine, ColCol);
    AState.AddSymbol(skSqlColumn, Name, ATableName + '.' + Name, ATableIdx, ColLine, ColCol, ColLine, ColCol + Length(Name), FoldBlanks(TypeText));
  end; // procedure

begin
  if (AStartPos < 1) or (AEndPos < AStartPos) then Exit;
  Depth:= 0;
  Start:= AStartPos;
  for I:= AStartPos to AEndPos do
  begin
    case AShape[I] of
      '(': Inc(Depth);
      ')': Dec(Depth);
      ',': if Depth = 0 then
      begin
        FlushItem(Start, I - 1);
        Start:= I + 1;
      end;
    end;
  end;
  FlushItem(Start, AEndPos);
end; // begin

// v10: read the single-quoted message after `CREATE EXCEPTION name`. AScanFrom
// is 1-based, just past the name. Skips whitespace; if the next non-space char
// is a quote, decodes the literal ('' -> ') and returns it, setting AOpenPos/
// AClosePos (1-based) to the opening/closing quote positions. Returns '' with
// AOpenPos=0 when no string follows (a bare re-raise).
function ReadSqlExceptionMessage(const ARaw: string; AScanFrom: Integer;
  out AOpenPos, AClosePos: Integer): string;
var i, n: Integer; ch: Char;
begin
  Result:= ''; AOpenPos:= 0; AClosePos:= 0;
  n:= Length(ARaw);
  i:= AScanFrom;
  while (i <= n) and (ARaw[i] <= ' ') do Inc(i);
  if (i > n) or (ARaw[i] <> '''') then Exit;
  AOpenPos:= i;
  Inc(i);
  while i <= n do
  begin
    ch:= ARaw[i];
    if ch = '''' then
    begin
      if (i < n) and (ARaw[i + 1] = '''') then
      begin
        Result:= Result + '''';
        Inc(i, 2);
        Continue;
      end
      else
      begin
        AClosePos:= i;
        Break;
      end;
    end;
    Result:= Result + ch;
    Inc(i);
  end;
end;

{ ---- TFirebirdSqlParser ---- }

function TFirebirdSqlParser.LanguageName: string;
begin
  Result:= 'firebird-sql';
end;

function TFirebirdSqlParser.FileExtensions: TArray<string>;
begin
  Result:= ['.sql'];
end;

function TFirebirdSqlParser.Parse(const ASource: TBytes; const AFilePath: string): TParseResult;
var
  State  : TSqlState;
  Raw    : string   ;
  Cleaned: string   ;
  RxTable: TRegEx   ;
  RxGen  : TRegEx   ;
  RxTrig : TRegEx   ;
  RxView : TRegEx   ;
  RxProc : TRegEx   ;
  RxExc  : TRegEx   ;
  RxDom  : TRegEx   ;
  RxIdx  : TRegEx   ;
  M      : TMatch   ;
  Line   : Integer  ;
  Col    : Integer  ;
  EndLine: Integer  ;
  EndCol : Integer  ;
  Name   : string   ;
  Idx    : Integer  ;
  OpenP  : Integer  ;
  CloseP : Integer  ;
begin
  Result:= Default(TParseResult);
  Raw:= TEncoding.UTF8.GetString(ASource);
  { Decode strict-ANSI fallback: project rule says .pas/.dfm are 7-bit ANSI,
    SQL is the same. UTF-8 decoder handles ASCII transparently. }
  Cleaned:= StripCommentsAndStrings(Raw);
  var Plain: string:= StripCommentsAndStrings(Raw, True);

  State:= TSqlState.Create;
  try
    { D19: the table name may be a QUOTED identifier ("Name", "" escaping a
      quote); StoredIdent strips it to the Firebird stored form below. }
    RxTable:= TRegEx.Create( '\bCREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?("(?:[^"]|"")+"|[A-Za-z_$][A-Za-z0-9_$]*)\s*\(', [roIgnoreCase]);
    RxGen:= TRegEx.Create( '\bCREATE\s+(?:GENERATOR|SEQUENCE)\s+([A-Za-z_$][A-Za-z0-9_$]*)', [roIgnoreCase]);
    RxTrig:= TRegEx.Create( '\bCREATE\s+(?:OR\s+ALTER\s+)?TRIGGER\s+([A-Za-z_$][A-Za-z0-9_$]*)\s+(?:FOR|ON)\s+([A-Za-z_$][A-Za-z0-9_$]*)', [roIgnoreCase]);
    RxView:= TRegEx.Create( '\bCREATE\s+(?:OR\s+ALTER\s+)?VIEW\s+([A-Za-z_$][A-Za-z0-9_$]*)', [roIgnoreCase]);
    RxProc:= TRegEx.Create( '\bCREATE\s+(?:OR\s+ALTER\s+)?PROCEDURE\s+([A-Za-z_$][A-Za-z0-9_$]*)', [roIgnoreCase]);
    RxExc:= TRegEx.Create( '\bCREATE\s+EXCEPTION\s+([A-Za-z_$][A-Za-z0-9_$]*)', [roIgnoreCase]);
    RxDom:= TRegEx.Create( '\bCREATE\s+DOMAIN\s+' + SQL_IDENT, [roIgnoreCase]);
    RxIdx:= TRegEx.Create( '\bCREATE\s+(?:UNIQUE\s+)?(?:ASC|DESC|ASCENDING|DESCENDING)?\s*INDEX\s+([A-Za-z_$][A-Za-z0-9_$]*)\s+ON\s+([A-Za-z_$][A-Za-z0-9_$]*)', [roIgnoreCase]);

    { ---- CREATE TABLE + columns ---- }
    M:= RxTable.Match(Cleaned);
    while M.Success do
    begin
      Name:= StoredIdent(M.Groups[1].Value);
      ComputeLineCol(Raw, M.Index, Line, Col);
      { Find paren of the column list (the regex anchors at the '(' that ends
        the match -- we need its position in the cleaned text). }
      OpenP:= M.Index + M.Length - 1;
      CloseP:= FindMatchingParen(Cleaned, OpenP);
      if CloseP > OpenP then ComputeLineCol(Raw, CloseP, EndLine, EndCol)
      else
      begin
        EndLine:= Line;
        EndCol:= Col + Length(Name);
      end;
      Idx:= State.AddSymbol(skSqlTable, Name, Name, -1, Line, Col, EndLine, EndCol);
      if CloseP > OpenP then ParseColumnList(Cleaned, Plain, Idx, Name, OpenP + 1, CloseP - 1, State);
      M:= M.NextMatch;
    end; // while

    ParseAlterChecks(Cleaned, Plain, State);

    { ---- CREATE GENERATOR / SEQUENCE ---- }
    M:= RxGen.Match(Cleaned);
    while M.Success do
    begin
      Name:= M.Groups[1].Value;
      ComputeLineCol(Raw, M.Index, Line, Col);
      State.AddSymbol(skSqlGenerator, Name, Name, -1, Line, Col, Line, Col + Length(Name));
      M:= M.NextMatch;
    end;

    { ---- CREATE TRIGGER ---- (emits a ref to the target table) }
    M:= RxTrig.Match(Cleaned);
    while M.Success do
    begin
      Name:= M.Groups[1].Value;
      ComputeLineCol(Raw, M.Index, Line, Col);
      State.AddSymbol(skSqlTrigger, Name, Name, -1, Line, Col, Line, Col + Length(Name));
      State.AddRef('sql_table_ref', M.Groups[2].Value, Line, Col, Line, Col + M.Length);
      M:= M.NextMatch;
    end;

    M:= RxView.Match(Cleaned);
    while M.Success do
    begin
      Name:= M.Groups[1].Value;
      ComputeLineCol(Raw, M.Index, Line, Col);
      State.AddSymbol(skSqlView, Name, Name, -1, Line, Col, Line, Col + Length(Name));
      M:= M.NextMatch;
    end;

    M:= RxProc.Match(Cleaned);
    while M.Success do
    begin
      Name:= M.Groups[1].Value;
      ComputeLineCol(Raw, M.Index, Line, Col);
      State.AddSymbol(skSqlProcedure, Name, Name, -1, Line, Col, Line, Col + Length(Name));
      M:= M.NextMatch;
    end;

    M:= RxExc.Match(Cleaned);
    while M.Success do
    begin
      Name:= M.Groups[1].Value;
      ComputeLineCol(Raw, M.Index, Line, Col);
      State.AddSymbol(skSqlException, Name, Name, -1, Line, Col, Line, Col + Length(Name));
      // v10: harvest the exception message text for the text index.
      var OpenPos, ClosePos: Integer;
      var Msg: string;
      Msg:= ReadSqlExceptionMessage(Raw, M.Groups[1].Index + M.Groups[1].Length, OpenPos, ClosePos);
      if (Msg <> '') and (OpenPos > 0) then
      begin
        var MLine, MCol, ELine, ECol: Integer;
        ComputeLineCol(Raw, OpenPos, MLine, MCol);
        if ClosePos > 0 then ComputeLineCol(Raw, ClosePos, ELine, ECol)
        else begin ELine:= MLine; ECol:= MCol + Length(Msg); end;
        var Lit: TStringLiteral;
        Lit:= Default(TStringLiteral);
        Lit.Source:= 'sql'; Lit.Kind:= 'sql-exception'; Lit.OwnerName:= Name; Lit.Text:= Msg;
        Lit.StartLine:= MLine; Lit.StartCol:= MCol;
        Lit.EndLine:= ELine; Lit.EndCol:= ECol + 1;
        State.Literals.Add(Lit);
      end;
      M:= M.NextMatch;
    end;

    M:= RxDom.Match(Cleaned);
    while M.Success do
    begin
      Name:= StoredIdent(M.Groups[1].Value);
      ComputeLineCol(Raw, M.Index, Line, Col);
      State.AddSymbol(skSqlDomain, Name, Name, -1, Line, Col, Line, Col + Length(Name),
        DomainText(Cleaned, Plain, M.Index + M.Length));
      M:= M.NextMatch;
    end;

    M:= RxIdx.Match(Cleaned);
    while M.Success do
    begin
      Name:= M.Groups[1].Value;
      ComputeLineCol(Raw, M.Index, Line, Col);
      State.AddSymbol(skSqlIndex, Name, Name, -1, Line, Col, Line, Col + Length(Name));
      State.AddRef('sql_table_ref', M.Groups[2].Value, Line, Col, Line, Col + M.Length);
      M:= M.NextMatch;
    end;

    Result.Symbols   := State.Symbols   .ToArray;
    Result.References:= State.References.ToArray;
    Result.Literals  := State.Literals  .ToArray;
  finally
    State.Free;
  end; // try
end; // function

end.
