unit DRagLint.FieldRepo.BreakingRows;

{ drag-lint 2.14 -- lane REPOCHECK314: the rows of a live table that break a NOT NULL or a CHECK the repository has and the
  database has not. `repo alter-table` prints them (key and value, the first N, and the SELECT for all of them) before anybody
  tightens the table. Only SELECTs; the plan itself is not touched. }

interface

uses
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Alter,
  DRagLint.FieldRepo.DbProvider;

const
  /// <summary>Rows listed per rule when --max-rows is not given.</summary>
  BREAKING_ROWS_DEFAULT = 10;
  /// <summary>TFrBreakingRule.Count when the rule could not be tested.</summary>
  BREAKING_NOT_TESTED = -1;

type
  /// <summary>One table CHECK.</summary>
  TFrTableCheck = record
    /// <summary>Constraint name.</summary>
    Name: string;
    /// <summary>`CHECK (...)` as the database keeps it.</summary>
    Source: string;
  end;

  /// <summary>One row that breaks a rule, as text of the server.</summary>
  TFrBreakingRow = record
    /// <summary>Values of KeyColumns.</summary>
    Key: TArray<TFrCell>;
    /// <summary>Values of ValueColumns.</summary>
    Values: TArray<TFrCell>;
  end;

  /// <summary>One rule and the rows that break it.</summary>
  TFrBreakingRule = record
    /// <summary>'not-null' or 'check'.</summary>
    Kind: string;
    /// <summary>`NOT NULL on COLUMN`, `CHECK of domain D on COLUMN` or `CHECK NAME`.</summary>
    Title: string;
    /// <summary>Id of the change of the plan the rule belongs to; 0 = the plan has none (a table CHECK is never added).</summary>
    ChangeId: Integer;
    /// <summary>The primary key, or RDB$DB_KEY (hexadecimal) for a table without one.</summary>
    KeyColumns: TArray<string>;
    /// <summary>The columns the rule is about, without those of the key.</summary>
    ValueColumns: TArray<string>;
    /// <summary>Number of rows; BREAKING_NOT_TESTED when the question failed.</summary>
    Count: Int64;
    /// <summary>The first rows in key order.</summary>
    Rows: TArray<TFrBreakingRow>;
    /// <summary>The SELECT for all rows; '' when the rule could not be read.</summary>
    SelectAll: string;
    /// <summary>Why the rule was not tested, or its rows not listed; '' = none.</summary>
    Problem: string;
  end;

/// <summary>The CHECK constraints the repository holds of one table.</summary>
/// <param name="pRepo">Open repository, read only.</param>
/// <param name="pTable">The table, upper-case.</param>
/// <returns>nil also for a repository older than schema 8, which keeps no CHECK text.</returns>
function ReadRepoChecks(pRepo: TFDConnection; const pTable: string): TArray<TFrTableCheck>;

/// <summary>Finds the rules the live table lacks and the rows that break them.</summary>
/// <param name="pReader">The live database.</param>
/// <param name="pDialect">Its SQL text generator.</param>
/// <param name="pRepo">The repository's facts of the table.</param>
/// <param name="pChecks">ReadRepoChecks of the table.</param>
/// <param name="pLive">The live facts.</param>
/// <param name="pPlan">The plan; gives the change ids and the renames.</param>
/// <param name="pMaxRows">Rows to list per rule; 0 = the number and the SELECT only.</param>
/// <returns>One entry per rule, also when no row breaks it. A rule that cannot be tested (it names a column that is not there yet,
/// the type changes too) has Problem and BREAKING_NOT_TESTED: never "no rows".</returns>
/// <remarks>A row for which a CHECK is unknown (NULL) does not break it, as in the database. A CHECK the database has under another
/// name counts as there. Never raises for a failed question.</remarks>
function FindBreakingRows(const pReader: IFrRowReader; const pDialect: IFrDbDialect; const pRepo: TFrRepoTable;
  const pChecks: TArray<TFrTableCheck>; const pLive: TFrTableFacts; const pPlan: TFrAlterPlan; pMaxRows: Integer): TArray<TFrBreakingRule>;

/// <summary>The condition of a CHECK text.</summary>
/// <param name="pSource">`CHECK (condition)`.</param>
/// <param name="pValue">What stands for the word VALUE of a domain; '' = leave it.</param>
/// <returns>The condition without the outer brackets; '' when the text is no CHECK. Strings, quoted names and comments keep their
/// VALUE.</returns>
/// <remarks>Pure.</remarks>
function CheckCondition(const pSource, pValue: string): string;

/// <summary>The rules as a JSON array.</summary>
/// <param name="pRules">The rules.</param>
/// <returns>Objects kind, rule, change (0 = none), count (-1 = not tested), select, problem, rows[{key{}, values{}}]; a NULL is null, every
/// other value a string. The caller frees it.</returns>
function BreakingToJson(const pRules: TArray<TFrBreakingRule>): TJSONArray;

/// <summary>The rules as text lines.</summary>
/// <param name="pRules">The rules.</param>
/// <returns>A headline and one block per rule; nil without a rule.</returns>
function RenderBreakingText(const pRules: TArray<TFrBreakingRule>): TArray<string>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DRagLint.Sql.WideBind,
  DRagLint.FieldRepo.Schema;

const
  KIND_NOT_NULL = 'not-null';
  KIND_CHECK = 'check';
  WORD_CHECK = 'CHECK';
  WORD_VALUE = 'VALUE';
  DB_KEY = 'RDB$DB_KEY';
  CHARSET_OCTETS = 'OCTETS';
  TYPE_CHAR = 14;
  TYPE_VARCHAR = 37;
  TYPE_BLOB = 261;
  { characters of a text value that are read and printed }
  VALUE_LENGTH = 100;
  INDENT = '    ';
  SQL_LIVE_CHECKS = 'SELECT DISTINCT TRIM(RC.RDB$CONSTRAINT_NAME), CAST(TR.RDB$TRIGGER_SOURCE AS VARCHAR(8000)) FROM RDB$RELATION_CONSTRAINTS RC '
    + 'JOIN RDB$CHECK_CONSTRAINTS CC ON CC.RDB$CONSTRAINT_NAME = RC.RDB$CONSTRAINT_NAME '
    + 'JOIN RDB$TRIGGERS TR ON TR.RDB$TRIGGER_NAME = CC.RDB$TRIGGER_NAME '
    + 'WHERE RC.RDB$CONSTRAINT_TYPE = ''CHECK'' AND RC.RDB$RELATION_NAME = %s ORDER BY 1';

type
  { One token of a CHECK text: a word, or anything else that must stay as it is. }
  TToken = record
    Text: string;
    IsWord: Boolean;
  end;

  TFinder = record
    Reader: IFrRowReader;
    Dialect: IFrDbDialect;
    Live: TFrTableFacts;
    Plan: TFrAlterPlan;
    MaxRows: Integer;
    KeyColumns: TArray<string>;
    function ChangeOf(const pColumn: string; pNotNull: Boolean): Integer;
    function LiveName(const pColumn: string): string;
    function PlainColumn(const pColumn: string): string;
    function TextColumn(const pColumn: string): string;
    function NewRule(const pKind, pTitle: string; pChangeId: Integer; const pColumns: TArray<string>): TFrBreakingRule;
    procedure Test(var pRule: TFrBreakingRule; const pWhere: string);
  end;

function ReadRepoChecks(pRepo: TFDConnection; const pTable: string): TArray<TFrTableCheck>;
var
  VQuery: TFDQuery;
  VItem: TFrTableCheck;
begin
  Result := nil;
  if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_REGEN then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    OpenWide(VQuery, 'SELECT TRIM("CONSTRAINT_NAME"), "' + REPO_COL_CHECK_SOURCE + '" FROM "' + REPO_TABLE_CONSTRAINTS + '" WHERE UPPER(TRIM("TABLE_NAME")) = :T '
      + 'AND COALESCE("' + REPO_COL_CHECK_SOURCE + '", '''') <> '''' ORDER BY 1', [pTable]);
    while not VQuery.Eof do
    begin
      VItem.Name := VQuery.Fields[0].AsString;
      VItem.Source := VQuery.Fields[1].AsString;
      Result := Result + [VItem];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function IsWordChar(pChar: Char): Boolean;
begin
  Result := CharInSet(pChar, ['A'..'Z', 'a'..'z', '0'..'9', '_', '$']) or (pChar > #127);
end;

{ Position after the token that starts at pStart; pEnd = the text that ends it. }
function AfterEnd(const pText: string; pStart, pSkip: Integer; const pEnd: string): Integer;
var
  VPos: Integer;
begin
  VPos := Pos(pEnd, pText, pStart + pSkip);
  Result := if VPos = 0 then Length(pText) + 1 else VPos + Length(pEnd);
end;

{ Strings, quoted names and comments are one token each; a doubled quote only makes two of them. }
function Tokens(const pText: string): TArray<TToken>;
var
  VPos, VNext: Integer;
  VToken: TToken;
begin
  Result := nil;
  VPos := 1;
  while VPos <= Length(pText) do
  begin
    VToken.IsWord := False;
    if CharInSet(pText[VPos], ['''', '"']) then
      VNext := AfterEnd(pText, VPos, 1, pText[VPos])
    else if Copy(pText, VPos, 2) = '/*' then
      VNext := AfterEnd(pText, VPos, 2, '*/')
    else if Copy(pText, VPos, 2) = '--' then
      VNext := AfterEnd(pText, VPos, 2, #10)
    else
    begin
      VNext := VPos;
      while (VNext <= Length(pText)) and IsWordChar(pText[VNext]) do
        Inc(VNext);
      VToken.IsWord := VNext > VPos;
      if not VToken.IsWord then
        Inc(VNext);
    end;
    VToken.Text := Copy(pText, VPos, VNext - VPos);
    Result := Result + [VToken];
    VPos := VNext;
  end;
end;

function CheckCondition(const pSource, pValue: string): string;
var
  VToken: TToken;
  VText: string;
  VParts: TArray<string>;
begin
  Result := '';
  VText := Trim(pSource);
  if not StartsText(WORD_CHECK, VText) then
    Exit;
  VText := Trim(VText.Substring(Length(WORD_CHECK)));
  if not (VText.StartsWith('(') and VText.EndsWith(')')) then
    Exit;
  VParts := nil;
  for VToken in Tokens(VText.Substring(1, Length(VText) - 2)) do
    VParts := VParts + [if VToken.IsWord and (pValue <> '') and SameText(VToken.Text, WORD_VALUE) then pValue else VToken.Text];
  Result := Trim(string.Join('', VParts));
end;

{ A comment to the end of the line must not take the bracket with it. }
function Negated(const pCondition: string): string;
begin
  Result := 'NOT (' + pCondition + (if pCondition.Contains('--') then #10 else '') + ')';
end;

{ For the comparison of two CHECK texts: blanks do not count, nor does the case outside of strings and quoted names. }
function Canonical(const pSource: string): string;
var
  VToken: TToken;
  VParts: TArray<string>;
begin
  VParts := nil;
  for VToken in Tokens(pSource) do
    if VToken.IsWord then
      VParts := VParts + [VToken.Text.ToUpper]
    else if Trim(VToken.Text) <> '' then
      VParts := VParts + [VToken.Text];
  Result := string.Join(' ', VParts);
end;

{ The live columns a condition names, in its order. }
function NamedColumns(const pCondition: string; const pLive: TFrTableFacts): TArray<string>;
var
  VToken: TToken;
  VColumn: TFrColumnFacts;
  VName: string;
begin
  Result := nil;
  for VToken in Tokens(pCondition) do
  begin
    VName := if VToken.IsWord then VToken.Text.ToUpper else if VToken.Text.StartsWith('"') then VToken.Text.DeQuotedString('"') else '';
    if (VName <> '') and pLive.FindColumn(VName, VColumn) and not MatchText(VColumn.Name, Result) then
      Result := Result + [VColumn.Name];
  end;
end;

{ TFinder }

{ NOT NULL has a change of its own, else it comes with the domain of a type change. }
function TFinder.ChangeOf(const pColumn: string; pNotNull: Boolean): Integer;
var
  VChange: TFrAlterChange;
begin
  Result := 0;
  for VChange in Plan.Changes do
    if SameText(VChange.Column, pColumn) then
      if pNotNull and (VChange.Kind = fakNullability) then
        Exit(VChange.Change.Id)
      else if (VChange.Kind = fakType) or (VChange.Kind = fakSafeType) then
        Result := VChange.Change.Id;
end;

{ A planned rename: the live table still has the old name. }
function TFinder.LiveName(const pColumn: string): string;
var
  VChange: TFrAlterChange;
begin
  Result := pColumn;
  for VChange in Plan.Changes do
    if (VChange.Kind = fakRename) and SameText(VChange.Column, pColumn) then
      Exit(VChange.Change.OldValue);
end;

function TFinder.PlainColumn(const pColumn: string): string;
begin
  Result := if pColumn = DB_KEY then 'HEX_ENCODE(CAST(' + DB_KEY + ' AS CHAR(8) CHARACTER SET OCTETS))' else Dialect.QuoteIdent(pColumn);
end;

{ The value as text made by the server, so that no setting of this PC changes a date or a number. }
function TFinder.TextColumn(const pColumn: string): string;
var
  VColumn: TFrColumnFacts;
  VName: string;
begin
  VName := PlainColumn(pColumn);
  Result := Format('CAST(%s AS VARCHAR(%d))', [VName, VALUE_LENGTH]);
  if not Live.FindColumn(pColumn, VColumn) then
    Exit;
  if VColumn.DataType.FieldType = TYPE_BLOB then
    Result := Format('CASE WHEN %s IS NULL THEN NULL ELSE ''(BLOB)'' END', [VName])
  else if VColumn.DataType.FieldType in [TYPE_CHAR, TYPE_VARCHAR] then
    Result := if SameText(VColumn.DataType.Charset, CHARSET_OCTETS) then Format('HEX_ENCODE(SUBSTRING(%s FROM 1 FOR %d))', [VName, VALUE_LENGTH])
      else Format('SUBSTRING(%s FROM 1 FOR %d)', [VName, VALUE_LENGTH]);
end;

function TFinder.NewRule(const pKind, pTitle: string; pChangeId: Integer; const pColumns: TArray<string>): TFrBreakingRule;
var
  VColumn: string;
begin
  Result := Default(TFrBreakingRule);
  Result.Kind := pKind;
  Result.Title := pTitle;
  Result.ChangeId := pChangeId;
  Result.Count := BREAKING_NOT_TESTED;
  Result.KeyColumns := KeyColumns;
  for VColumn in pColumns do
    if not MatchText(VColumn, KeyColumns) then
      Result.ValueColumns := Result.ValueColumns + [VColumn];
end;

procedure TFinder.Test(var pRule: TFrBreakingRule; const pWhere: string);
var
  VPlain, VTexts, VKeys: TArray<string>;
  VOrder, VFrom, VColumn: string;
  VCells: TArray<TFrCell>;
  VRow: TFrBreakingRow;
begin
  VPlain := nil;
  VTexts := nil;
  VKeys := nil;
  for VColumn in pRule.KeyColumns + pRule.ValueColumns do
  begin
    VPlain := VPlain + [PlainColumn(VColumn)];
    VTexts := VTexts + [TextColumn(VColumn)];
  end;
  for VColumn in pRule.KeyColumns do
    if VColumn <> DB_KEY then
      VKeys := VKeys + [Dialect.QuoteIdent(VColumn)];
  VOrder := if VKeys = nil then '' else ' ORDER BY ' + string.Join(', ', VKeys);
  VFrom := ' FROM ' + Dialect.QuoteIdent(Live.TableName) + ' WHERE ' + pWhere;
  pRule.SelectAll := 'SELECT ' + string.Join(', ', VPlain) + VFrom + VOrder;
  try
    VCells := Reader.ReadRows('SELECT COUNT(*)' + VFrom)[0];
    pRule.Count := StrToInt64(VCells[0].Text);
    if (pRule.Count = 0) or (MaxRows <= 0) then
      Exit;
    for VCells in Reader.ReadRows('SELECT ' + string.Join(', ', VTexts) + VFrom + VOrder + Format(' FETCH FIRST %d ROWS ONLY', [MaxRows])) do
    begin
      VRow.Key := Copy(VCells, 0, Length(pRule.KeyColumns));
      VRow.Values := Copy(VCells, Length(pRule.KeyColumns), Length(pRule.ValueColumns));
      pRule.Rows := pRule.Rows + [VRow];
    end;
  except
    on E: Exception do
      pRule.Problem := (if pRule.Count = BREAKING_NOT_TESTED then 'not tested: ' else 'the rows cannot be listed: ') + E.Message;
  end;
end;

{ The CHECK of a domain the column gets and has not today. }
function MissingDomainCheck(const pColumn: TFrRepoColumn; const pRepo: TFrRepoTable; const pLive: TFrTableFacts;
  const pLiveColumn: TFrColumnFacts; out pWanted: TFrDomainFacts): Boolean;
var
  VDomain, VToday: TFrDomainFacts;
begin
  pWanted := Default(TFrDomainFacts);
  if pColumn.DomainName = '' then
    Exit(False);
  { the repository says what is wanted, also for a domain that is there with another CHECK (repo alter-table does not change it) }
  if not pLive.FindDomain(pColumn.DomainName, pWanted) then
    pWanted := Default(TFrDomainFacts);
  for VDomain in pRepo.Domains do
    if SameText(VDomain.Name, pColumn.DomainName) then
      pWanted := VDomain;
  if not pLive.FindDomain(pLiveColumn.DomainName, VToday) then
    VToday := Default(TFrDomainFacts);
  Result := (pWanted.CheckSource <> '') and (Canonical(pWanted.CheckSource) <> Canonical(VToday.CheckSource));
end;

procedure AddColumnRules(const pFinder: TFinder; const pRepo: TFrRepoTable; const pColumn: TFrRepoColumn; var pRules: TArray<TFrBreakingRule>);
var
  VLive: TFrColumnFacts;
  VDomain: TFrDomainFacts;
  VRule: TFrBreakingRule;
  VCondition, VName: string;
  VCheck: Boolean;
begin
  if not pFinder.Live.FindColumn(pFinder.LiveName(pColumn.Name), VLive) or (VLive.ComputedSource <> '') then
    Exit;
  VName := pFinder.Dialect.QuoteIdent(VLive.Name);
  VCheck := MissingDomainCheck(pColumn, pRepo, pFinder.Live, VLive, VDomain);
  if (pColumn.NotNull or VDomain.NotNull) and not VLive.NotNull and not pFinder.Live.IsPrimaryKey(VLive.Name) then
  begin
    VRule := pFinder.NewRule(KIND_NOT_NULL, 'NOT NULL on ' + pColumn.Name, pFinder.ChangeOf(pColumn.Name, True), [VLive.Name]);
    pFinder.Test(VRule, VName + ' IS NULL');
    pRules := pRules + [VRule];
  end;
  if not VCheck then
    Exit;
  VRule := pFinder.NewRule(KIND_CHECK, Format('CHECK of domain %s on %s', [VDomain.Name, pColumn.Name]), pFinder.ChangeOf(pColumn.Name, False), [VLive.Name]);
  VCondition := CheckCondition(VDomain.CheckSource, VName);
  if VCondition = '' then
    VRule.Problem := 'not tested: the text of the CHECK was not understood: ' + VDomain.CheckSource
  else
    pFinder.Test(VRule, Negated(VCondition));
  pRules := pRules + [VRule];
end;

procedure AddTableRules(const pFinder: TFinder; const pChecks: TArray<TFrTableCheck>; var pRules: TArray<TFrBreakingRule>);
var
  VCheck: TFrTableCheck;
  VRow: TArray<TFrCell>;
  VRule: TFrBreakingRule;
  VCondition: string;
  VLive: TArray<string>;
begin
  if Length(pChecks) = 0 then
    Exit;
  VLive := nil;
  try
    for VRow in pFinder.Reader.ReadRows(Format(SQL_LIVE_CHECKS, [QuotedStr(pFinder.Live.TableName)])) do
      VLive := VLive + [Canonical(VRow[1].Text)];
  except
    on E: Exception do
    begin
      VRule := pFinder.NewRule(KIND_CHECK, 'CHECK constraints of the table', 0, nil);
      VRule.Problem := 'not tested: the constraints of the database cannot be read: ' + E.Message;
      pRules := pRules + [VRule];
      Exit;
    end;
  end;
  for VCheck in pChecks do
  begin
    if MatchStr(Canonical(VCheck.Source), VLive) then
      Continue;
    VCondition := CheckCondition(VCheck.Source, '');
    VRule := pFinder.NewRule(KIND_CHECK, 'CHECK ' + VCheck.Name, 0, NamedColumns(VCondition, pFinder.Live));
    if VCondition = '' then
      VRule.Problem := 'not tested: the text of the CHECK was not understood: ' + VCheck.Source
    else
      pFinder.Test(VRule, Negated(VCondition));
    pRules := pRules + [VRule];
  end;
end;

function FindBreakingRows(const pReader: IFrRowReader; const pDialect: IFrDbDialect; const pRepo: TFrRepoTable;
  const pChecks: TArray<TFrTableCheck>; const pLive: TFrTableFacts; const pPlan: TFrAlterPlan; pMaxRows: Integer): TArray<TFrBreakingRule>;
var
  VFinder: TFinder;
  VKey: TFrKeyFacts;
  VColumn: TFrRepoColumn;
begin
  Result := nil;
  VFinder := Default(TFinder);
  VFinder.Reader := pReader;
  VFinder.Dialect := pDialect;
  VFinder.Live := pLive;
  VFinder.Plan := pPlan;
  VFinder.MaxRows := pMaxRows;
  for VKey in pLive.Keys do
    if VKey.Kind = 'PK' then
      VFinder.KeyColumns := VKey.Columns;
  if Length(VFinder.KeyColumns) = 0 then
    VFinder.KeyColumns := [DB_KEY];
  for VColumn in pRepo.Columns do
    AddColumnRules(VFinder, pRepo, VColumn, Result);
  AddTableRules(VFinder, pChecks, Result);
end;

function CellsJson(const pNames: TArray<string>; const pCells: TArray<TFrCell>): TJSONObject;
var
  VI: Integer;
begin
  Result := TJSONObject.Create;
  for VI := 0 to High(pCells) do
    if pCells[VI].IsNull then
      Result.AddPair(pNames[VI], TJSONNull.Create)
    else
      Result.AddPair(pNames[VI], pCells[VI].Text);
end;

function BreakingToJson(const pRules: TArray<TFrBreakingRule>): TJSONArray;
var
  VRule: TFrBreakingRule;
  VRow: TFrBreakingRow;
  VItem, VLine: TJSONObject;
  VRows: TJSONArray;
begin
  Result := TJSONArray.Create;
  for VRule in pRules do
  begin
    VItem := TJSONObject.Create;
    Result.AddElement(VItem);
    VItem.AddPair('kind', VRule.Kind);
    VItem.AddPair('rule', VRule.Title);
    VItem.AddPair('change', TJSONNumber.Create(VRule.ChangeId));
    VItem.AddPair('count', TJSONNumber.Create(VRule.Count));
    VItem.AddPair('select', VRule.SelectAll);
    VItem.AddPair('problem', VRule.Problem);
    VRows := TJSONArray.Create;
    VItem.AddPair('rows', VRows);
    for VRow in VRule.Rows do
    begin
      VLine := TJSONObject.Create;
      VRows.AddElement(VLine);
      VLine.AddPair('key', CellsJson(VRule.KeyColumns, VRow.Key));
      VLine.AddPair('values', CellsJson(VRule.ValueColumns, VRow.Values));
    end;
  end;
end;

function CellsText(const pNames: TArray<string>; const pCells: TArray<TFrCell>): string;
var
  VI: Integer;
begin
  Result := '';
  for VI := 0 to High(pCells) do
    Result := Result + (if VI = 0 then '' else ', ') + pNames[VI] + ' = ' + (if pCells[VI].IsNull then 'NULL'
      else pCells[VI].Text.Replace(#13, ' ').Replace(#10, ' '));
end;

function RenderBreakingText(const pRules: TArray<TFrBreakingRule>): TArray<string>;
var
  VRule: TFrBreakingRule;
  VRow: TFrBreakingRow;
  VHead: string;
begin
  Result := nil;
  if Length(pRules) = 0 then
    Exit;
  Result := ['rows that break a rule of the repository the database does not have yet:'];
  for VRule in pRules do
  begin
    VHead := INDENT + VRule.Title + (if VRule.ChangeId > 0 then Format(' [%d]', [VRule.ChangeId]) else ' (repo alter-table does not add it)') + ': ';
    if VRule.Count = 0 then
      VHead := VHead + 'no row breaks it'
    else if VRule.Count > 0 then
      VHead := VHead + Format('%d row(s) break it', [VRule.Count]);
    Result := Result + [VHead + (if (VRule.Problem <> '') and (VRule.Count > 0) then '; ' else '') + VRule.Problem.Replace(#13#10, ' ').Replace(#10, ' ')];
    for VRow in VRule.Rows do
      Result := Result + [INDENT + INDENT + CellsText(VRule.KeyColumns, VRow.Key) + (if Length(VRow.Values) = 0 then '' else ': ' + CellsText(VRule.ValueColumns, VRow.Values))];
    if VRule.Count > Length(VRule.Rows) then
      Result := Result + [INDENT + INDENT + Format('%d more', [VRule.Count - Length(VRule.Rows)])];
    if (VRule.SelectAll <> '') and (VRule.Count <> 0) then
      Result := Result + [INDENT + INDENT + 'all of them: ' + VRule.SelectAll.Replace(#13#10, #10).Replace(#10, sLineBreak) + ';'];
  end;
end;

end.
