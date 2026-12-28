unit DRagLint.Sql.FbSnapshot;

(* v0.40.5 Tier 2: live Firebird snapshot.

   Connects to a running Firebird database via FireDAC and pulls metadata
   into the drag-lint SQLite store:

     RDB$RELATIONS         -> fb_relations
     RDB$RELATION_FIELDS   -> fb_columns
     FIB$FIELDS_INFO       -> fb_field_info  (UI metadata: caption, format,
                              edit mask, visible, ...)
     FIB$DATASETS_INFO     -> fb_datasets    (CRUD-SQL templates)
     FIB$ENUMVALUES        -> fb_enum_values (code -> label)

   Each row is stamped with `snapshot_at` (Unix epoch). Multiple snapshots
   coexist in the same table, so you can run again later and diff.

   The FIB$* tables are user-defined (Micronite-flavoured); the snapshot
   gracefully skips any of them that don't exist. RDB$* tables are
   always present in any Firebird DB.

   Usage:
     TFbSnapshot.Run(
       'Database=C:\path\micronite.fdb;User=SYSDBA;Password=...;DriverID=FB',
       ASqliteStore);
*)

interface

uses
  FireDAC .Comp    .Client
  , FireDAC .Stan    .Intf
  , FireDAC .Stan    .Def
  , FireDAC .Stan    .Async
  , FireDAC .Phys    .IB
  , FireDAC .Phys    .IBDef
  , FireDAC .Phys    .FB
  , FireDAC .Phys    .FBDef
  , DRagLint.Storage .SQLite
  ;

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Sql.FbSnapshot.pas) ?, DRagLint.CLI.OtherVerbs.DoFbSnapshot (DRagLint.CLI.OtherVerbs.pas) ?, DRagLint.Sql.FbSnapshot.TFbSnapshot.Run (DRagLint.Sql.FbSnapshot.pas)</para>
  /// <para>Used in units: DRagLint.CLI.OtherVerbs, DRagLint.Sql.FbSnapshot</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFbSnapshotStats = record
    Relations : Integer;
    Columns   : Integer;
    FieldInfos: Integer;
    Datasets  : Integer;
    EnumValues: Integer;
    SnapshotAt: Int64  ;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.OtherVerbs.DoFbSnapshot (DRagLint.CLI.OtherVerbs.pas)</para>
  /// <para>Used in units: DRagLint.CLI.OtherVerbs</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFbSnapshot = class
    public
      /// <summary>The time a snapshot is stamped with.</summary>
      /// <returns>Unix epoch seconds of the real UTC clock. Before 2.0 the LOCAL clock was read as UTC, so an older stamp is off by
      /// the zone offset; Run deletes every older row, so the two never stand side by side.</returns>
      class function StampNow: Int64; static;
      /// <param name="AConnectionString"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ASqliteStore"><!-- drag-lint:auto type -->const TSQLiteSymbolStore</param>
      /// <returns><!-- drag-lint:auto -->TFbSnapshotStats -- Observed: Default
      /// (TFbSnapshotStats).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoFbSnapshot (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?</para>
      /// <para>Calls: Copy, Default, DRagLint.Sql.FbSnapshot.ClearPriorSnapshot, DRagLint.Sql.FbSnapshot.ResolveSqlSymbolLinks, DRagLint.Sql.FbSnapshot.TableExists, DRagLint.Sql.FbSnapshot.TFbSnapshot.Run.ConnectFb, DRagLint.Sql.FbSnapshot.TFbSnapshot.StampNow, DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection, Pos, RequireFbConnectionSafe (+8 more)</para>
      /// <para>Complexity: 10 (cyclomatic, outer body), 310 lines (full implementation)</para>
      /// <para>Catches: Exception (re-raise); Exception (swallowed)</para>
      /// <para>SQL: reads FIB$DATASETS_INFO, FIB$ENUMVALUES, FIB$FIELDS_INFO, RDB$FIELDS, RDB$RELATION_FIELDS, RDB$RELATIONS; writes FB_COLUMNS, FB_DATASETS, FB_ENUM_VALUES, FB_FIELD_INFO, FB_RELATIONS</para>
      /// <para>Transaction: starts, commits, rolls back</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Sql.FbSnapshot.ClearPriorSnapshot"/>
      /// <seealso cref="DRagLint.Sql.FbSnapshot.ResolveSqlSymbolLinks"/>
      /// <seealso cref="DRagLint.Sql.FbSnapshot.TableExists"/>
      /// <seealso cref="DRagLint.Sql.FbSnapshot.TFbSnapshot.Run.ConnectFb"/>
      /// <seealso cref="DRagLint.Sql.FbSnapshot.TFbSnapshot.StampNow"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function Run(const AConnectionString: string; const ASqliteStore: TSQLiteSymbolStore): TFbSnapshotStats; static;
  end;

implementation

uses
  System.Generics.Collections
  , System.Classes
  , System.SysUtils
  , Data.DB
  , FireDAC.Stan.Param
  , DRagLint.Core.FileTime { NowUnixUtc }
  , DRagLint.Sql.FbConnString
  ;

function TableExists(AConn: TFDConnection; const AName: string): Boolean;
var
  Q: TFDQuery;
begin
  Q:= TFDQuery.Create(nil);
  try
    try
      Q.Connection:= AConn;
      Q.Sql.Text:= 'SELECT FIRST 1 1 FROM RDB$RELATIONS WHERE UPPER(RDB$RELATION_NAME) = :n';
      Q.ParamByName('n').AsWideString:= UpperCase(AName);
      Q.Open;
      Result:= not Q.IsEmpty;
    except  // dl:ok bare-except@79dc -- REVIEWED 2026-11-19 SLZ-MARK: best-effort probe or file read with a documented fallback; the handler assigns that fallback or exits, so no result is lost silently
      Result:= False;
    end;
  finally
    Q.Free;
  end;
end;

procedure ClearPriorSnapshot(ASqlite: TFDConnection);
{ Drag-lint v0.40.5: simple rolling snapshot -- keep only the latest
  snapshot in each fb_* table. Reduce DB bloat. If you want history,
  duplicate the table or back up the sqlite before re-snapshotting. }
begin
  ASqlite.ExecSQL('DELETE FROM fb_columns'    );  // dl:ok sql-update-delete-without-where@acec -- REVIEWED 2026-11-19 SLZ-MARK: documented rolling snapshot: only the latest snapshot is kept
  ASqlite.ExecSQL('DELETE FROM fb_relations'  );  // dl:ok sql-update-delete-without-where@8545 -- REVIEWED 2026-11-19 SLZ-MARK: documented rolling snapshot: only the latest snapshot is kept
  ASqlite.ExecSQL('DELETE FROM fb_field_info' );  // dl:ok sql-update-delete-without-where@398c -- REVIEWED 2026-11-19 SLZ-MARK: documented rolling snapshot: only the latest snapshot is kept
  ASqlite.ExecSQL('DELETE FROM fb_datasets'   );  // dl:ok sql-update-delete-without-where@55ab -- REVIEWED 2026-11-19 SLZ-MARK: documented rolling snapshot: only the latest snapshot is kept
  ASqlite.ExecSQL('DELETE FROM fb_enum_values');  // dl:ok sql-update-delete-without-where@7115 -- REVIEWED 2026-11-19 SLZ-MARK: documented rolling snapshot: only the latest snapshot is kept
end;

procedure ResolveSqlSymbolLinks(ASqlite: TFDConnection);
{ Best-effort post-pass: look up sql_table_symbol_id by matching
  fb_relations.name to symbols.name where kind='sql_table'.
  Same for fb_columns -> sql_column rows, by table+column name. }
var
  Q: TFDQuery;
begin
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= ASqlite;
    Q.Sql.Text:= 'UPDATE fb_relations ' + 'SET sql_table_symbol_id = (' + '  SELECT s.id FROM symbols s ' + '  WHERE s.kind = ''sql_table'' ' +
    '    AND UPPER(s.name) = UPPER(fb_relations.name) ' + '  LIMIT 1)';
    Q.ExecSQL;
    Q.Sql.Text:= 'UPDATE fb_columns ' + 'SET sql_column_symbol_id = (' + '  SELECT c.id FROM symbols c ' + '  JOIN   symbols t ON t.id = c.parent_id ' +
    '  WHERE c.kind = ''sql_column'' AND t.kind = ''sql_table'' ' + '    AND UPPER(c.name) = UPPER(fb_columns.name) ' + '    AND UPPER(t.name) = (' +
    '      SELECT UPPER(name) FROM fb_relations ' + '      WHERE id = fb_columns.relation_id) ' + '  LIMIT 1)';
    Q.ExecSQL;
  finally
    Q.Free;
  end; // try
end; // procedure

class function TFbSnapshot.StampNow: Int64;
begin
  Result:= NowUnixUtc;
end;

class function TFbSnapshot.Run(const AConnectionString: string; const ASqliteStore: TSQLiteSymbolStore): TFbSnapshotStats;  // dl:ok method-too-long@5080 -- REVIEWED SLZ-S11 2026-11-22: measured 275 lines (max 250); one linear snapshot script, a split is outside the mechanical SLZ batch
var
  FbConn    : TFDConnection             ;
  SQLite    : TFDConnection             ;
  QSrc      : TFDQuery                  ;
  QIns      : TFDQuery                  ;
  SnapshotAt: Int64                     ;
  RelMap    : TDictionary<string, Int64>;
  RelId     : Int64                     ;
  RelName   : string                    ;

  procedure ConnectFb;
  var
    Params: TStringList;
    Pair  : string     ;
    P     : Integer    ;
  begin
    RequireFbConnectionSafe(AConnectionString);
    FbConn:= TFDConnection.Create(nil);
    Params:= TStringList.Create;
    try
      { Convert ';' separated key=value list into TFDConnection.Params. }
      for Pair in AConnectionString.Split([';'], TStringSplitOptions.ExcludeEmpty) do
      begin
        P:= Pos('=', Pair);
        if P > 0 then Params.Add(Trim(Copy(Pair, 1, P - 1)) + '=' + Trim(Copy(Pair, P + 1, MaxInt)));
      end;
      if Params.IndexOfName('DriverID') = -1 then Params.Add('DriverID=FB');
      FbConn.Params.Assign(Params);
    finally
      Params.Free;
    end;
    FbConn.LoginPrompt:= False;
    FbConn.Open;
  end; // procedure

begin
  Result    := Default       (TFbSnapshotStats);
  SnapshotAt:= StampNow;
  Result.SnapshotAt:= SnapshotAt;

  FbConn:= nil;
  SQLite:= ASqliteStore.GetConnection;
  RelMap:= TDictionary<string, Int64>.Create;
  try
    ConnectFb;

    SQLite.StartTransaction;
    try
      ClearPriorSnapshot(SQLite);

      { ---- RDB$RELATIONS -> fb_relations ---- }
      QSrc:= TFDQuery.Create(nil);
      QIns:= TFDQuery.Create(nil);
      try
        QSrc.Connection:= FbConn;
        QSrc.Sql.Text:= 'SELECT TRIM(RDB$RELATION_NAME) AS NAME, ' + '       TRIM(RDB$OWNER_NAME) AS OWNER_NAME, ' + '       COALESCE(RDB$SYSTEM_FLAG, 0) AS SYSTEM_FLAG, ' +
        '       RDB$DESCRIPTION AS DESCR ' + 'FROM RDB$RELATIONS ' + 'WHERE COALESCE(RDB$SYSTEM_FLAG, 0) = 0 ' + 'ORDER BY RDB$RELATION_NAME';
        QSrc.Open;

        QIns.Connection:= SQLite;
        QIns.Sql.Text:= 'INSERT INTO fb_relations(name, owner, system_flag, description, snapshot_at) ' + 'VALUES (:n, :o, :sf, :d, :sa) ';
        QIns.Params.ParamByName('n' ).DataType:= ftWideString;
        QIns.Params.ParamByName('o' ).DataType:= ftWideString;
        QIns.Params.ParamByName('sf').DataType:= ftInteger;
        QIns.Params.ParamByName('d' ).DataType:= ftWideString;
        QIns.Params.ParamByName('sa').DataType:= ftLargeint;
        QIns.Prepare;

        while not QSrc.Eof do
        begin
          RelName:= QSrc.FieldByName('NAME').AsString;  // dl:ok field-by-name-in-loop@1076 -- REVIEWED SLZ-S11 2026-11-22: one FieldByName per row over a short metadata/index result; caching TField refs is a perf refactor with no measured cost
          QIns.ParamByName('n').AsWideString:= RelName;
          QIns.ParamByName('o' ).AsWideString := QSrc.FieldByName('OWNER_NAME' ).AsString;
          QIns.ParamByName('sf').AsInteger:= QSrc.FieldByName('SYSTEM_FLAG').AsInteger;
          QIns.ParamByName('d' ).AsWideString := QSrc.FieldByName('DESCR'      ).AsString;
          QIns.ParamByName('sa').AsLargeInt:= SnapshotAt;
          QIns.ExecSQL;
          RelId:= SQLite.GetLastAutoGenValue('');
          RelMap.AddOrSetValue(UpperCase(RelName), RelId);
          Inc(Result.Relations);
          QSrc.Next;
        end;
      finally
        QSrc.Free;
        QIns.Free;
      end; // try

      { ---- RDB$RELATION_FIELDS -> fb_columns ---- }
      QSrc:= TFDQuery.Create(nil);
      QIns:= TFDQuery.Create(nil);
      try
        QSrc.Connection:= FbConn;
        QSrc.Sql.Text:= 'SELECT TRIM(RF.RDB$RELATION_NAME) AS REL, ' + '       TRIM(RF.RDB$FIELD_NAME)    AS NM, ' + '       RF.RDB$FIELD_POSITION       AS POS, ' +
        '       TRIM(RF.RDB$FIELD_SOURCE)   AS SRC, ' + '       F.RDB$FIELD_TYPE            AS FT, ' + '       F.RDB$FIELD_LENGTH          AS FL, ' +
        '       F.RDB$FIELD_SCALE           AS FSC, ' + '       F.RDB$FIELD_PRECISION       AS FPR, ' + '       COALESCE(RF.RDB$NULL_FLAG, 0) AS NULLFL, ' +
        '       F.RDB$DEFAULT_SOURCE        AS DEFV, ' + '       RF.RDB$DESCRIPTION          AS DESCR ' + 'FROM RDB$RELATION_FIELDS RF ' +
        'LEFT JOIN RDB$FIELDS F ON F.RDB$FIELD_NAME = RF.RDB$FIELD_SOURCE ' + 'WHERE COALESCE(RF.RDB$SYSTEM_FLAG, 0) = 0 ' + 'ORDER BY RF.RDB$RELATION_NAME, RF.RDB$FIELD_POSITION';
        QSrc.Open;

        QIns.Connection:= SQLite;
        QIns.Sql.Text:= 'INSERT INTO fb_columns(' + '  relation_id, name, position, field_source, field_type, ' + '  field_length, field_scale, field_precision, nullable, ' +
        '  default_value, description, snapshot_at) ' + 'VALUES (:rid, :n, :p, :src, :ft, :fl, :fsc, :fpr, :nul, :def, :d, :sa)';
        QIns.Params.ParamByName('rid').DataType:= ftLargeint;
        QIns.Params.ParamByName('n'  ).DataType:= ftWideString;
        QIns.Params.ParamByName('p'  ).DataType:= ftInteger;
        QIns.Params.ParamByName('src').DataType:= ftWideString;
        QIns.Params.ParamByName('ft' ).DataType:= ftInteger;
        QIns.Params.ParamByName('fl' ).DataType:= ftInteger;
        QIns.Params.ParamByName('fsc').DataType:= ftInteger;
        QIns.Params.ParamByName('fpr').DataType:= ftInteger;
        QIns.Params.ParamByName('nul').DataType:= ftInteger;
        QIns.Params.ParamByName('def').DataType:= ftWideString;
        QIns.Params.ParamByName('d'  ).DataType:= ftWideString;
        QIns.Params.ParamByName('sa' ).DataType:= ftLargeint;
        QIns.Prepare;

        while not QSrc.Eof do
        begin
          RelName:= UpperCase(QSrc.FieldByName('REL').AsString);  // dl:ok field-by-name-in-loop@5494 -- REVIEWED SLZ-S11 2026-11-22: one FieldByName per row over a short metadata/index result; caching TField refs is a perf refactor with no measured cost
          if not RelMap.TryGetValue(RelName, RelId) then
          begin
            QSrc.Next;
            Continue;
          end;
          QIns.ParamByName('rid').AsLargeInt:= RelId;
          QIns.ParamByName('n'  ).AsWideString := QSrc.FieldByName('NM'    ).AsString;
          QIns.ParamByName('p'  ).AsInteger:= QSrc.FieldByName('POS'   ).AsInteger;
          QIns.ParamByName('src').AsWideString := QSrc.FieldByName('SRC'   ).AsString;
          QIns.ParamByName('ft' ).AsInteger:= QSrc.FieldByName('FT'    ).AsInteger;
          QIns.ParamByName('fl' ).AsInteger:= QSrc.FieldByName('FL'    ).AsInteger;
          QIns.ParamByName('fsc').AsInteger:= QSrc.FieldByName('FSC'   ).AsInteger;
          QIns.ParamByName('fpr').AsInteger:= QSrc.FieldByName('FPR'   ).AsInteger;
          QIns.ParamByName('nul').AsInteger:= QSrc.FieldByName('NULLFL').AsInteger;
          QIns.ParamByName('def').AsWideString := QSrc.FieldByName('DEFV'  ).AsString;
          QIns.ParamByName('d'  ).AsWideString := QSrc.FieldByName('DESCR' ).AsString;
          QIns.ParamByName('sa').AsLargeInt:= SnapshotAt;
          QIns.ExecSQL;
          Inc(Result.Columns);
          QSrc.Next;
        end; // while
      finally
        QSrc.Free;
        QIns.Free;
      end; // try

      { ---- FIB$FIELDS_INFO -> fb_field_info (optional) ----
        Best-effort: skip on permission denied, schema mismatch, etc. so a
        partial snapshot still commits. }
      if TableExists(FbConn, 'FIB$FIELDS_INFO') then
      try
        QSrc:= TFDQuery.Create(nil);
        QIns:= TFDQuery.Create(nil);
        try
          QSrc.Connection:= FbConn;
          { Project-specific schema -- the actual FIB$FIELDS_INFO in Micronite
            v6 doesn't carry READ_ONLY. Stick to fields confirmed present in
            the MS*.SQL DDL. Other variants of FIB$* across projects will
            have their own columns; if needed, extend this list later. }
          QSrc.Sql.Text:= 'SELECT TRIM(FIELD_NAME) AS FN, TRIM(TABLE_NAME) AS TN, ' + '       DISPLAY_LABEL, DISPLAY_FORMAT, EDIT_FORMAT, ' +
          '       VISIBLE, TRIGGERED, DISPLAY_WIDTH, ' + '       FIB$VERSION ' + 'FROM FIB$FIELDS_INFO';
          QSrc.Open;
          QIns.Connection:= SQLite;
          QIns.Sql.Text:= 'INSERT INTO fb_field_info(field_name, table_name, display_label, ' + '  display_format, edit_format, visible, triggered, ' +
          '  display_width, fib_version, snapshot_at) VALUES ' + '(:fn, :tn, :dl, :df, :ef, :v, :tr, :w, :ver, :sa)';
          QIns.Params.ParamByName('fn' ).DataType:= ftWideString;
          QIns.Params.ParamByName('tn' ).DataType:= ftWideString;
          QIns.Params.ParamByName('dl' ).DataType:= ftWideString;
          QIns.Params.ParamByName('df' ).DataType:= ftWideString;
          QIns.Params.ParamByName('ef' ).DataType:= ftWideString;
          QIns.Params.ParamByName('v'  ).DataType:= ftInteger;
          QIns.Params.ParamByName('tr' ).DataType:= ftInteger;
          QIns.Params.ParamByName('w'  ).DataType:= ftInteger;
          QIns.Params.ParamByName('ver').DataType:= ftInteger;
          QIns.Params.ParamByName('sa' ).DataType:= ftLargeint;
          QIns.Prepare;
          while not QSrc.Eof do
          begin
            QIns.ParamByName('fn').AsWideString:= QSrc.FieldByName('FN'            ).AsString;  // dl:ok field-by-name-in-loop@866a -- REVIEWED 2026-10-26 (extract-136 review): pre-existing loop shape, the branch only switched the param setter to AsWideString; a one-shot snapshot import of a few hundred rows, not a hot path
            QIns.ParamByName('tn').AsWideString:= QSrc.FieldByName('TN'            ).AsString;
            QIns.ParamByName('dl').AsWideString:= QSrc.FieldByName('DISPLAY_LABEL' ).AsString;
            QIns.ParamByName('df').AsWideString:= QSrc.FieldByName('DISPLAY_FORMAT').AsString;
            QIns.ParamByName('ef').AsWideString:= QSrc.FieldByName('EDIT_FORMAT'   ).AsString;
            { D_BOOLEAN is CHAR(1) 'T'/'F' in Micronite v6; map to 0/1. }
            QIns.ParamByName('v' ).AsInteger:= Ord(UpCase(string(QSrc.FieldByName('VISIBLE'  ).AsString + ' ')[1]) = 'T');
            QIns.ParamByName('tr').AsInteger:= Ord(UpCase(string(QSrc.FieldByName('TRIGGERED').AsString + ' ')[1]) = 'T');
            QIns.ParamByName('w'  ).AsInteger:= QSrc.FieldByName('DISPLAY_WIDTH').AsInteger;
            QIns.ParamByName('ver').AsInteger:= QSrc.FieldByName('FIB$VERSION'  ).AsInteger;
            QIns.ParamByName('sa').AsLargeInt:= SnapshotAt;
            QIns.ExecSQL;
            Inc(Result.FieldInfos);
            QSrc.Next;
          end; // while
        finally
          QSrc.Free;
          QIns.Free;
        end; // try
      except
        on E: Exception do Writeln(ErrOutput, 'fb-snapshot: FIB$FIELDS_INFO skipped: ', E.Message);
      end; // try

      { ---- FIB$DATASETS_INFO -> fb_datasets (optional) ---- }
      if TableExists(FbConn, 'FIB$DATASETS_INFO') then
      try
        QSrc:= TFDQuery.Create(nil);
        QIns:= TFDQuery.Create(nil);
        try
          QSrc.Connection:= FbConn;
          QSrc.Sql.Text:= 'SELECT DS_ID, DESCRIPTION, SELECT_SQL, UPDATE_SQL, INSERT_SQL, ' + '       DELETE_SQL, REFRESH_SQL, NAME_GENERATOR, KEY_FIELD, ' +
          '       UPDATE_TABLE_NAME, UPDATE_ONLY_MODIFIED_FIELDS, ' + '       CONDITIONS, FIB$VERSION ' + 'FROM FIB$DATASETS_INFO';
          QSrc.Open;
          QIns.Connection:= SQLite;
          QIns.Sql.Text:= 'INSERT INTO fb_datasets(ds_id, description, select_sql, ' + '  update_sql, insert_sql, delete_sql, refresh_sql, ' +
          '  name_generator, key_field, update_table_name, ' + '  update_only_modified_fields, conditions, fib_version, ' +
          '  snapshot_at) VALUES (:dsid, :desc, :ss, :us, :is_, :ds, :rs, ' + '  :ng, :kf, :utn, :uomf, :c, :ver, :sa)';
          QIns.Params.ParamByName('dsid').DataType:= ftInteger;
          QIns.Params.ParamByName('desc').DataType:= ftWideString;
          QIns.Params.ParamByName('ss'  ).DataType:= ftWideString;
          QIns.Params.ParamByName('us'  ).DataType:= ftWideString;
          QIns.Params.ParamByName('is_' ).DataType:= ftWideString;
          QIns.Params.ParamByName('ds'  ).DataType:= ftWideString;
          QIns.Params.ParamByName('rs'  ).DataType:= ftWideString;
          QIns.Params.ParamByName('ng'  ).DataType:= ftWideString;
          QIns.Params.ParamByName('kf'  ).DataType:= ftWideString;
          QIns.Params.ParamByName('utn' ).DataType:= ftWideString;
          QIns.Params.ParamByName('uomf').DataType:= ftInteger;
          QIns.Params.ParamByName('c'   ).DataType:= ftWideString;
          QIns.Params.ParamByName('ver' ).DataType:= ftInteger;
          QIns.Params.ParamByName('sa'  ).DataType:= ftLargeint;
          QIns.Prepare;
          while not QSrc.Eof do
          begin
            QIns.ParamByName('dsid').AsInteger:= QSrc.FieldByName('DS_ID'            ).AsInteger;  // dl:ok field-by-name-in-loop@0393 -- REVIEWED SLZ-S11 2026-11-22: one FieldByName per row over a short metadata/index result; caching TField refs is a perf refactor with no measured cost
            QIns.ParamByName('desc').AsWideString := QSrc.FieldByName('DESCRIPTION'      ).AsString;
            QIns.ParamByName('ss'  ).AsWideString := QSrc.FieldByName('SELECT_SQL'       ).AsString;
            QIns.ParamByName('us'  ).AsWideString := QSrc.FieldByName('UPDATE_SQL'       ).AsString;
            QIns.ParamByName('is_' ).AsWideString := QSrc.FieldByName('INSERT_SQL'       ).AsString;
            QIns.ParamByName('ds'  ).AsWideString := QSrc.FieldByName('DELETE_SQL'       ).AsString;
            QIns.ParamByName('rs'  ).AsWideString := QSrc.FieldByName('REFRESH_SQL'      ).AsString;
            QIns.ParamByName('ng'  ).AsWideString := QSrc.FieldByName('NAME_GENERATOR'   ).AsString;
            QIns.ParamByName('kf'  ).AsWideString := QSrc.FieldByName('KEY_FIELD'        ).AsString;
            QIns.ParamByName('utn' ).AsWideString := QSrc.FieldByName('UPDATE_TABLE_NAME').AsString;
            QIns.ParamByName('uomf').AsInteger:= Ord(UpCase(string(QSrc.FieldByName('UPDATE_ONLY_MODIFIED_FIELDS').AsString + ' ')[1]) = 'T');  // dl:ok duplicate-code@1819 -- REVIEWED SLZ-S11 2026-11-22: measured 169 tokens; sibling builder/query idiom, a shared helper is outside the mechanical SLZ batch
            QIns.ParamByName('c'  ).AsWideString := QSrc.FieldByName('CONDITIONS' ).AsString;
            QIns.ParamByName('ver').AsInteger:= QSrc.FieldByName('FIB$VERSION').AsInteger;
            QIns.ParamByName('sa').AsLargeInt:= SnapshotAt;
            QIns.ExecSQL;
            Inc(Result.Datasets);
            QSrc.Next;
          end; // while
        finally
          QSrc.Free;
          QIns.Free;
        end; // try
      except
        on E: Exception do Writeln(ErrOutput, 'fb-snapshot: FIB$DATASETS_INFO skipped: ', E.Message);
      end; // try

      { ---- FIB$ENUMVALUES -> fb_enum_values (optional) ----
        Micronite v6 schema:
          ENUMTYPE   - enum logical name
          EORDER     - display order
          NAME       - short value identifier
          ESTRING    - display label
          DOCUMENTATION - optional notes
          EVALUE     - the actual code/value
        We map: enum_name <- ENUMTYPE, value_code <- EVALUE, value_label <- ESTRING. }
      if TableExists(FbConn, 'FIB$ENUMVALUES') then
      try
        QSrc:= TFDQuery.Create(nil);
        QIns:= TFDQuery.Create(nil);
        try
          QSrc.Connection:= FbConn;
          QSrc.Sql.Text:= 'SELECT ENUMTYPE, EVALUE, ESTRING FROM FIB$ENUMVALUES';
          QSrc.Open;
          QIns.Connection:= SQLite;
          QIns.Sql.Text:= 'INSERT INTO fb_enum_values(enum_name, value_code, value_label, ' + '  snapshot_at) VALUES (:en, :vc, :vl, :sa)';
          QIns.Params.ParamByName('en').DataType:= ftWideString;
          QIns.Params.ParamByName('vc').DataType:= ftWideString;
          QIns.Params.ParamByName('vl').DataType:= ftWideString;
          QIns.Params.ParamByName('sa').DataType:= ftLargeint;
          QIns.Prepare;
          while not QSrc.Eof do
          begin
            QIns.ParamByName('en').AsWideString:= QSrc.FieldByName('ENUMTYPE').AsString;  // dl:ok field-by-name-in-loop@78ff -- REVIEWED 2026-10-26 (extract-136 review): pre-existing loop shape, the branch only switched the param setter to AsWideString; a one-shot snapshot import of a few hundred rows, not a hot path
            QIns.ParamByName('vc').AsWideString:= QSrc.FieldByName('EVALUE'  ).AsString;
            QIns.ParamByName('vl').AsWideString:= QSrc.FieldByName('ESTRING' ).AsString;
            QIns.ParamByName('sa').AsLargeInt:= SnapshotAt;
            QIns.ExecSQL;
            Inc(Result.EnumValues);
            QSrc.Next;
          end;
        finally
          QSrc.Free;
          QIns.Free;
        end; // try
      except
        on E: Exception do Writeln(ErrOutput, 'fb-snapshot: FIB$ENUMVALUES skipped: ', E.Message);
      end; // try

      ResolveSqlSymbolLinks(SQLite);
      SQLite.Commit;
    except
      SQLite.Rollback;
      raise;
    end; // try
  finally
    RelMap.Free;
    FbConn.Free;
  end; // try
end; // begin

end.
