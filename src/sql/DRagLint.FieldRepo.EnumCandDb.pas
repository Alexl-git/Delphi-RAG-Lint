unit DRagLint.FieldRepo.EnumCandDb;

{ drag-lint 1.64 lane ENUMCAND -- evidence (d) of `repo enum-candidates --connection`: the column type and
  the distinct values (with row counts) of every candidate column, read from a Firebird database in ONE
  read-only snapshot transaction that is rolled back at the end. Never writes, never runs DDL; the
  connection string passes DRagLint.Sql.FbConnString.RequireFbConnectionSafe first. Owner rule: a value
  outside the enum is REPORTED (TEnumCandColumn.OutOfSet, computed by TEnumCandReport.Score), never mapped. }

interface

uses
  DRagLint.FieldRepo.EnumCandReport
  ;

type
  /// <summary>Reads column types and distinct values of the candidate columns from Firebird.</summary>
  /// <remarks>
  /// Stateless; class methods only. Read-only (snapshot, read-only transaction, rolled back).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoEnumCand.RunRepoEnumCandVerb (DRagLint.CLI.RepoEnumCand.pas), DRagLint.CLI.RepoEnumGen.CollectJson (DRagLint.CLI.RepoEnumGen.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoEnumCand, DRagLint.CLI.RepoEnumGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumCandDb = class
  public
    /// <summary>Adds the database's columns of every FIELD: candidate (type from RDB$ metadata, Source 'database',
    /// replacing a repository / index row of the same table) and reads each column's distinct values.</summary>
    /// <param name="AConnection">FireDAC connection string (Database=..;User_Name=..;Password=..; DriverID=FB is
    /// added when missing).</param>
    /// <param name="ACands">Candidates; their Columns are extended in place. Call TEnumCandReport.Score afterwards.</param>
    /// <exception cref="EFbConnStringError">Raised for a refused connection key, before anything is opened.</exception>
    /// <exception cref="Exception">Raised when the database cannot be opened.</exception>
    /// <remarks>
    /// A table or column name that is not a plain upper-case identifier is skipped (DbError says so); a
    /// failing value query sets that column's DbError and the run goes on.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoEnumCand.RunRepoEnumCandVerb (DRagLint.CLI.RepoEnumCand.pas), DRagLint.CLI.RepoEnumGen.CollectJson (DRagLint.CLI.RepoEnumGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.EnumCandDb.AddDbColumns, DRagLint.FieldRepo.EnumCandDb.OpenFb, DRagLint.FieldRepo.EnumCandDb.ReadValues, System.Classes.TStrings.SetTextStr</para>
    /// <para>Transaction: starts, rolls back</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandDb.AddDbColumns"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandDb.OpenFb"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandDb.ReadValues"/>
    /// <seealso cref="System.Classes.TStrings.SetTextStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Fill(const AConnection: string; var ACands: TArray<TEnumCandidate>); static;
  end;

implementation

uses
  System.SysUtils
  , System.Classes
  , FireDAC.Stan.Intf
  , FireDAC.Stan.Option
  , FireDAC.Stan.Def
  , FireDAC.Stan.Async
  , FireDAC.Stan.Param
  , FireDAC.DApt
  , FireDAC.Comp.Client
  , FireDAC.Phys.IB
  , FireDAC.Phys.IBDef
  , FireDAC.Phys.FB
  , FireDAC.Phys.FBDef
  , DRagLint.Sql.FbConnString
  ;

const
  SQL_COLUMNS =
    'SELECT TRIM(rf.RDB$RELATION_NAME), TRIM(rf.RDB$FIELD_SOURCE), f.RDB$FIELD_TYPE, f.RDB$CHARACTER_LENGTH ' +
    'FROM RDB$RELATION_FIELDS rf JOIN RDB$FIELDS f ON f.RDB$FIELD_NAME = rf.RDB$FIELD_SOURCE ' +
    'JOIN RDB$RELATIONS r ON r.RDB$RELATION_NAME = rf.RDB$RELATION_NAME ' +
    'WHERE rf.RDB$FIELD_NAME = :f AND COALESCE(r.RDB$SYSTEM_FLAG, 0) = 0 AND r.RDB$VIEW_BLR IS NULL ' +
    'ORDER BY 1';
  KEY_DRIVER = 'DriverID';
  DRIVER_FB = 'FB';
  ERR_NAME = 'not a plain identifier, not read';
  FB_CHAR = 14;  { RDB$FIELD_TYPE of CHAR }
  FB_VARCHAR = 37;  { RDB$FIELD_TYPE of VARCHAR }
  SOURCE_DATABASE = 'database';

function PlainIdent(const AName: string): Boolean;
begin
  Result:= AName <> '';
  for var LCh: Char in AName do
    if not CharInSet(LCh, ['A'..'Z', '0'..'9', '_', '$']) then Exit(False);
end;

function OpenFb(const AConnection: string): TFDConnection;
begin
  RequireFbConnectionSafe(AConnection);
  Result:= TFDConnection.Create(nil);
  try
    Result.ConnectionString:= AConnection;
    if Result.Params.Values[KEY_DRIVER] = '' then Result.Params.Values[KEY_DRIVER]:= DRIVER_FB;
    Result.LoginPrompt:= False;
    Result.TxOptions.ReadOnly:= True;
    Result.TxOptions.Isolation:= xiSnapshot;
    Result.TxOptions.AutoCommit:= False;
    Result.Open;  // dl:ok dataset-open-without-close@f8d5 -- REVIEWED 2026-12-02 v164 INT: OpenFb returns the open connection to its caller, which owns and frees it; the except arm frees it on a failed open
  except
    Result.Free;
    raise;
  end;
end;

{ Replaces (same table) or appends the database's own type row of each table holding the column. }
procedure AddDbColumns(AQuery: TFDQuery; var ACand: TEnumCandidate);
var
  LCol: TEnumCandColumn;
begin
  AQuery.ParamByName('f').AsString:= ACand.FieldName;
  AQuery.Open;
  try
    while not AQuery.Eof do
    begin
      LCol:= Default(TEnumCandColumn);
      LCol.Source:= SOURCE_DATABASE;
      LCol.TableName:= AQuery.Fields[0].AsString;
      LCol.Domain:= AQuery.Fields[1].AsString;
      if AQuery.Fields[2].AsInteger in [FB_CHAR, FB_VARCHAR] then LCol.CharLength:= AQuery.Fields[3].AsInteger;
      LCol.SqlType:= TEnumCandReport.FbTypeText(AQuery.Fields[2].AsInteger, LCol.CharLength);
      var LFound: Boolean:= False;
      for var I: Integer:= 0 to High(ACand.Columns) do
        if SameText(ACand.Columns[I].TableName, LCol.TableName) then
        begin
          LCol.IsEnum:= ACand.Columns[I].IsEnum;
          LCol.EnumType:= ACand.Columns[I].EnumType;
          ACand.Columns[I]:= LCol;
          LFound:= True;
        end;
      if not LFound then ACand.Columns:= ACand.Columns + [LCol];
      AQuery.Next;
    end;
  finally
    AQuery.Close;
  end;
end;

{ Distinct values of one column, most rows first, at most ENUM_DB_MAX_DISTINCT (+1 to see the cap). }
procedure ReadValues(ADb: TFDConnection; const AField: string; var ACol: TEnumCandColumn);
var
  LQuery: TFDQuery;
  LValue: TEnumCandDbValue;
begin
  if not (PlainIdent(ACol.TableName) and PlainIdent(AField)) then
  begin
    ACol.DbError:= ERR_NAME;
    Exit;
  end;
  LQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= ADb;
    LQuery.SQL.Text:= Format('SELECT FIRST %d "%s", COUNT(*) FROM "%s" GROUP BY 1 ORDER BY 2 DESC, 1',  // dl:ok taint-sql-injection@2373 -- REVIEWED 2026-12-23 FPFIX25-5B: FP shape, validated -- ReadValues exits at line 147 unless PlainIdent accepts both names (only A-Z 0-9 _ $ allowed), so no quote or space reaches the quoted identifiers; the %d slot is a constant. The rule cannot see a project whitelist guard (design row TAINTGUARD26)
      [ENUM_DB_MAX_DISTINCT + 2, AField, ACol.TableName]);
    try
      LQuery.Open;
      while not LQuery.Eof do
      begin
        if LQuery.Fields[0].IsNull then ACol.DbNulls:= LQuery.Fields[1].AsLargeInt
        else if Length(ACol.DbValues) >= ENUM_DB_MAX_DISTINCT then ACol.DbCapped:= True
        else
        begin
          LValue.Value:= TrimRight(LQuery.Fields[0].AsString);
          LValue.Count:= LQuery.Fields[1].AsLargeInt;
          ACol.DbValues:= ACol.DbValues + [LValue];
        end;
        LQuery.Next;
      end;
      ACol.DbChecked:= True;
    except
      on E: Exception do ACol.DbError:= E.Message;
    end;
  finally
    LQuery.Free;
  end;
end;

class procedure TEnumCandDb.Fill(const AConnection: string; var ACands: TArray<TEnumCandidate>);
var
  LDb: TFDConnection;
  LMeta: TFDQuery;
begin
  LDb:= OpenFb(AConnection);
  try
    LDb.StartTransaction;
    try
      LMeta:= TFDQuery.Create(nil);
      try
        LMeta.Connection:= LDb;
        LMeta.SQL.Text:= SQL_COLUMNS;
        for var I: Integer:= 0 to High(ACands) do
        begin
          if ACands[I].FieldName = '' then Continue;
          AddDbColumns(LMeta, ACands[I]);
          for var J: Integer:= 0 to High(ACands[I].Columns) do
            if ACands[I].Columns[J].Source = SOURCE_DATABASE then ReadValues(LDb, ACands[I].FieldName, ACands[I].Columns[J]);  // dl:ok query-in-loop@935d -- REVIEWED 2026-12-02 v164 ENUMCAND: one GROUP BY per candidate column is the measurement itself (distinct values of that column)
        end;
      finally
        LMeta.Free;
      end;
    finally
      LDb.Rollback;
    end;
  finally
    LDb.Free;
  end;
end;

end.
