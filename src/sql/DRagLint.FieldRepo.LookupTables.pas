unit DRagLint.FieldRepo.LookupTables;

{ drag-lint 1.62 -- the DESTTABLE list reader (contract 2026-12-01-contracts-162.md section 2.6, errata E5): the ORM3
  preload list and `repo lookup-source --tables`. Owned by lane LOOKUP-ORM3-S (.2); lane LOOKUP-SPEC wrote this
  scaffold (commit 1). Uses LookupTier + the repository schema only -- never LookupSource. }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.LookupTier; // dl:unit DRagLint.FieldRepo.LookupTier accepted -- the lookup row filter is the tier contract (contracts-162 2.6) every lookup reader shares

type
  /// <summary>A lookup table of the repository: the ORM3 preload list and `repo lookup-source --tables`.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.LookupTables.pas) ?, DRagLint.CLI.RepoLookup.Run (DRagLint.CLI.RepoLookup.pas) ?, DRagLint.FieldRepo.LookupLayerOrm3Server.RegisteredTables (DRagLint.FieldRepo.LookupLayerOrm3Server.pas) ?, DRagLint.FieldRepo.LookupTables.LookupTables (DRagLint.FieldRepo.LookupTables.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoLookup, DRagLint.FieldRepo.LookupLayerOrm3Server, DRagLint.FieldRepo.LookupTables</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupTableInfo = record
    /// <summary>The table name.</summary>
    Table: string;
    /// <summary>DESTKEY when every lookup row into Table agrees, else the repository PK of Table, else ''.</summary>
    KeyColumn: string;
    /// <summary>Lookup rows into Table; 0 = added by fieldrepo.lookup.layer.tables only.</summary>
    LookupFields: Integer;
    /// <summary>True when fieldrepo.lookup.layer.tables added it.</summary>
    FromSettings: Boolean;
    /// <summary>Rows in the database; -1 = no database connection given.</summary>
    RowCount: Int64;
  end;

/// <summary>Every DESTTABLE of the repository's lookup rows, plus Settings.LayerTables, minus
/// Settings.LayerTablesExclude, sorted by name, case-insensitive distinct.</summary>
/// <param name="pRepo">The open repository connection; read only.</param>
/// <param name="pSettings">The project's lookup settings.</param>
/// <param name="pDb">The application database for row counts; nil = RowCount -1.</param>
/// <returns>The tables; nil when there are none.</returns>
/// <remarks>
/// Reads; never writes. No size cap (E1).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoLookup.Run (DRagLint.CLI.RepoLookup.pas), DRagLint.FieldRepo.LookupLayerOrm3Server.RegisteredTables (DRagLint.FieldRepo.LookupLayerOrm3Server.pas)</para>
/// <para>Calls: CompareText, Default, DRagLint.FieldRepo.LookupTables.CountRows, DRagLint.FieldRepo.LookupTables.InNameList, DRagLint.FieldRepo.LookupTables.ReadLookupRows, DRagLint.FieldRepo.LookupTables.RepoPrimaryKey, Trim, UpperCase</para>
/// <seealso cref="DRagLint.FieldRepo.LookupTables.CountRows"/>
/// <seealso cref="DRagLint.FieldRepo.LookupTables.InNameList"/>
/// <seealso cref="DRagLint.FieldRepo.LookupTables.ReadLookupRows"/>
/// <seealso cref="DRagLint.FieldRepo.LookupTables.RepoPrimaryKey"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LookupTables(pRepo: TFDConnection; const pSettings: TLookupSettings;
  pDb: TFDConnection = nil): TArray<TLookupTableInfo>;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  Data.DB;

const
  SQL_LOOKUP_ROWS = 'SELECT "DESTTABLE", "DESTKEY" FROM "DL_FIELDS_INFO" WHERE ' + LOOKUP_ROW_WHERE;  // dl:ok sql-injection-concat@63f0 -- REVIEWED 2026-12-01 REVFIX-B S10: LOOKUP_ROW_WHERE is a compile-time constant (LookupTier), not input
  SQL_PK_COLUMNS = 'SELECT "FIELD_NAME" FROM "DL_FIELDS_INFO" WHERE UPPER("TABLE_NAME") = UPPER(:T) ' +
    'AND "PRIMARY_KEY" <> 0 ORDER BY "FIELD_NAME"';
  NO_ROWS = -1;

type
  { What the lookup rows say about one table, before the settings are applied. }
  TTableAcc = record
    Name: string;
    Keys: TStringList;
    Fields: Integer;
    FromSettings: Boolean;
  end;

function InNameList(const pList: TArray<string>; const pName: string): Boolean;
var
  S: string;
begin
  Result:= False;
  for S in pList do
  begin
    if SameText(Trim(S), pName) then
    begin
      Exit(True);
    end;
  end;
end;

{ The repository primary key of pTable when it is a single column, else ''. }
function RepoPrimaryKey(pRepo: TFDConnection; const pTable: string): string;
var
  Q: TFDQuery;
begin
  Result:= '';
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= pRepo;
    Q.SQL.Text:= SQL_PK_COLUMNS;
    Q.ParamByName('T').AsString:= pTable;
    Q.Open;
    if Q.RecordCount = 1 then
    begin
      Result:= Trim(Q.Fields[0].AsString);
    end;
  finally
    Q.Free;
  end;
end;

function CountRows(pDb: TFDConnection; const pTable: string): Int64;
begin
  Result:= NO_ROWS;
  if pDb = nil then
  begin
    Exit;
  end;
  try
    Result:= pDb.ExecSQLScalar('SELECT COUNT(*) FROM "' + StringReplace(UpperCase(pTable), '"', '""', [rfReplaceAll]) + '"');  // dl:ok taint-sql-injection@9917 -- REVIEWED 2026-12-01 INT 3b:
  except
    on Exception do
    begin
      Result:= NO_ROWS;
    end;
  end;
end;

{ Reads the lookup rows into one accumulator per case-insensitive table name. }
procedure ReadLookupRows(pRepo: TFDConnection; pAcc: TDictionary<string, TTableAcc>);
var
  Q: TFDQuery;
  Acc: TTableAcc;
  Name, Key: string;
begin
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= pRepo;
    Q.Open(SQL_LOOKUP_ROWS);
    while not Q.Eof do
    begin
      Name:= Trim(Q.Fields[0].AsString);
      Key:= Trim(Q.Fields[1].AsString);
      if not pAcc.TryGetValue(UpperCase(Name), Acc) then
      begin
        Acc:= Default(TTableAcc);
        Acc.Name:= Name;
        Acc.Keys:= TStringList.Create;
        Acc.Keys.CaseSensitive:= False;
        Acc.Keys.Sorted:= True;
        Acc.Keys.Duplicates:= dupIgnore;
      end;
      Inc(Acc.Fields);
      if Key <> '' then
      begin
        Acc.Keys.Add(Key);
      end;
      pAcc.AddOrSetValue(UpperCase(Name), Acc);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function LookupTables(pRepo: TFDConnection; const pSettings: TLookupSettings;
  pDb: TFDConnection): TArray<TLookupTableInfo>;
var
  Acc: TDictionary<string, TTableAcc>;
  Item: TTableAcc;
  Info: TLookupTableInfo;
  Names: TList<string>;
  Name, Key: string;
begin
  Result:= nil;
  Acc:= TDictionary<string, TTableAcc>.Create;
  Names:= TList<string>.Create;
  try
    if pRepo <> nil then
    begin
      ReadLookupRows(pRepo, Acc);
    end;
    for Name in pSettings.LayerTables do
    begin
      Key:= UpperCase(Trim(Name));
      if (Key <> '') and not Acc.ContainsKey(Key) then
      begin
        Item:= Default(TTableAcc);
        Item.Name:= Trim(Name);
        Item.Keys:= TStringList.Create;
        Item.FromSettings:= True;
        Acc.Add(Key, Item);
      end;
    end;
    for Name in Acc.Keys do
    begin
      if not InNameList(pSettings.LayerTablesExclude, Acc[Name].Name) then
      begin
        Names.Add(Name);
      end;
    end;
    Names.Sort(TComparer<string>.Construct(
      function(const pLeft, pRight: string): Integer
      begin
        Result:= CompareText(pLeft, pRight);
      end));
    SetLength(Result, Names.Count);
    for var I:= 0 to Names.Count - 1 do
    begin
      Item:= Acc[Names[I]];
      Info:= Default(TLookupTableInfo);
      Info.Table:= Item.Name;
      Info.LookupFields:= Item.Fields;
      Info.FromSettings:= Item.FromSettings;
      if Item.Keys.Count = 1 then
      begin
        Info.KeyColumn:= Item.Keys[0];
      end
      else if pRepo <> nil then
      begin
        Info.KeyColumn:= RepoPrimaryKey(pRepo, Item.Name);
      end;
      Info.RowCount:= CountRows(pDb, Item.Name);
      Result[I]:= Info;
    end;
  finally
    for Item in Acc.Values do
    begin
      Item.Keys.Free;
    end;
    Names.Free;
    Acc.Free;
  end;
end;

end.
