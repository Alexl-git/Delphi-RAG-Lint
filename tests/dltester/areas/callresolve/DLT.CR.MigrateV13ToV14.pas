unit DLT.CR.MigrateV13ToV14;

/// <summary>A v13 index (schema_version 13, no call_edges table) is migrated by the next `index` run: the
/// call_edges table, both its indexes and its rows (populated) come back, schema_version is >= 14, the
/// column set is exactly confidence / edge_kind / receiver_type_symbol_id / ref_id / target_symbol_id (edge_kind since 1.67:
/// the migration runs on to the current schema, docs\INDEX-SCHEMA.md), and
/// `find-callers --resolved` answers on the migrated database.</summary>
/// <remarks>Twin of tests\callresolve\run_migrate_v13_to_v14.ps1 (13 checks -> 13 tests, same
/// expectations; fixture receivers.pas). The old runner mutated and read the database through
/// DlSqlite.ps1 (sqlite3.dll); the twin uses FireDAC (the engine's own driver) for the same statements.
/// Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_migrate_v13_to_v14.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrMigrateV13ToV14Test = class
  strict private
    FWork: string;
    FSeedExit: Integer;
    FSeedDbExists: Boolean;
    FMutationOk: Boolean;
    FBeforeVersion: string;
    FBeforeTables: Integer;
    FMigrateExit: Integer;
    FVersion: string;
    FHasTable: Integer;
    FHasIdxTarget: Integer;
    FHasIdxRef: Integer;
    FRows: Integer;
    FColumns: string;
    FCallersExit: Integer;
    function Scalar(const pDb, pSql: string): string;
  public
    /// <summary>Seeds the index, downgrades it to v13, re-indexes and reads the schema facts once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>seed index (current engine) exits 0.</summary>
    [Test] procedure SeedIndexExitsZero;
    /// <summary>seed db created.</summary>
    [Test] procedure SeedDbCreated;
    /// <summary>v13 mutation script exits 0.</summary>
    [Test] procedure MutationScriptRan;
    /// <summary>BEFORE: schema_version == 13.</summary>
    [Test] procedure BeforeSchemaVersion13;
    /// <summary>BEFORE: call_edges table ABSENT.</summary>
    [Test] procedure BeforeCallEdgesAbsent;
    /// <summary>migrate reindex exits 0.</summary>
    [Test] procedure MigrateReindexExitsZero;
    /// <summary>AFTER: schema_version >= 14.</summary>
    [Test] procedure AfterSchemaVersionAtLeast14;
    /// <summary>AFTER: call_edges table EXISTS.</summary>
    [Test] procedure AfterCallEdgesExists;
    /// <summary>AFTER: idx_call_edges_target created.</summary>
    [Test] procedure AfterTargetIndexCreated;
    /// <summary>AFTER: idx_call_edges_ref created.</summary>
    [Test] procedure AfterRefIndexCreated;
    /// <summary>AFTER: call_edges POPULATED (> 0 rows).</summary>
    [Test] procedure AfterCallEdgesPopulated;
    /// <summary>AFTER: call_edges has the expected columns.</summary>
    [Test] procedure AfterExpectedColumns;
    /// <summary>find-callers --resolved exits 0 on the migrated db.</summary>
    [Test] procedure FindCallersResolvedOnMigratedDb;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.Variants,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

const
  SCHEMA_V13 = '13';
  MIN_VERSION = 14;
  EXPECTED_COLS = 'confidence,edge_kind,receiver_type_symbol_id,ref_id,target_symbol_id';  { 1.67 EXT168-STORE: + edge_kind }

function TDLCrMigrateV13ToV14Test.Scalar(const pDb, pSql: string): string;
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    var V: Variant:= C.ExecSQLScalar(pSql);
    Result:= if VarIsNull(V) or VarIsEmpty(V) then '' else VarToStr(V);
  finally
    C.Free;
  end;
end;

procedure TDLCrMigrateV13ToV14Test.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('migrate13', ['receivers.pas'], Src);
  var Db: string:= TPath.Combine(FWork, 'v13.sqlite');
  FSeedExit:= TCR.Index(Src, Db, FWork).ExitCode;
  FSeedDbExists:= TFile.Exists(Db);
  FMutationOk:= False;
  try
    var C: TFDConnection:= TFDConnection.Create(nil);
    try
      C.DriverName:= 'SQLite';
      C.Params.Values['Database']:= Db;
      C.LoginPrompt:= False;
      C.Open;
      C.ExecSQL('UPDATE schema_meta SET value=''13'' WHERE key=''schema_version''');
      C.ExecSQL('DROP TABLE IF EXISTS call_edges');
      FMutationOk:= True;
    finally
      C.Free;
    end;
  except  // dl:ok try-except-swallowed@a3a9 -- REVIEWED 2026-12-03 DTEST1a-3: the swallowed exception is the expected outcome being probed
    on Exception do
      FMutationOk:= False;
  end;
  FBeforeVersion:= Scalar(Db, 'SELECT value FROM schema_meta WHERE key=''schema_version''');
  FBeforeTables:= StrToIntDef(Scalar(Db, 'SELECT COUNT(*) FROM sqlite_master WHERE type=''table'' AND name=''call_edges'''), -1);
  FMigrateExit:= TCR.Index(Src, Db, FWork).ExitCode;
  FVersion:= Scalar(Db, 'SELECT value FROM schema_meta WHERE key=''schema_version''');
  FHasTable:= StrToIntDef(Scalar(Db, 'SELECT COUNT(*) FROM sqlite_master WHERE type=''table'' AND name=''call_edges'''), -1);
  FHasIdxTarget:= StrToIntDef(Scalar(Db, 'SELECT COUNT(*) FROM sqlite_master WHERE name=''idx_call_edges_target'''), -1);
  FHasIdxRef:= StrToIntDef(Scalar(Db, 'SELECT COUNT(*) FROM sqlite_master WHERE name=''idx_call_edges_ref'''), -1);
  FRows:= StrToIntDef(Scalar(Db, 'SELECT COUNT(*) FROM call_edges'), -1);
  var Cols: TList<string>:= TList<string>.Create;
  try
    var C: TFDConnection:= TFDConnection.Create(nil);
    try
      C.DriverName:= 'SQLite';
      C.Params.Values['Database']:= Db;
      C.LoginPrompt:= False;
      C.Open;
      var Q: TFDQuery:= TFDQuery.Create(nil);
      try
        Q.Connection:= C;
        Q.Open('PRAGMA table_info(call_edges)');
        var NameField: TField:= Q.FieldByName('name');
        while not Q.Eof do
        begin
          Cols.Add(NameField.AsString);
          Q.Next;
        end;
      finally
        Q.Free;
      end;
    finally
      C.Free;
    end;
    Cols.Sort;
    FColumns:= string.Join(',', Cols.ToArray);
  finally
    Cols.Free;
  end;
  FCallersExit:= TDLEngine.Run(['query', 'find-callers', '--name', 'Run', '--resolved', '--db', Db], FWork).ExitCode;
end;

procedure TDLCrMigrateV13ToV14Test.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrMigrateV13ToV14Test.SeedIndexExitsZero;
begin
  Assert.AreEqual(0, FSeedExit, 'seed index exit code');
end;

procedure TDLCrMigrateV13ToV14Test.SeedDbCreated;
begin
  Assert.IsTrue(FSeedDbExists, 'seed db missing');
end;

procedure TDLCrMigrateV13ToV14Test.MutationScriptRan;
begin
  Assert.IsTrue(FMutationOk, 'v13 mutation failed');
end;

procedure TDLCrMigrateV13ToV14Test.BeforeSchemaVersion13;
begin
  Assert.AreEqual(SCHEMA_V13, FBeforeVersion, 'schema_version before');
end;

procedure TDLCrMigrateV13ToV14Test.BeforeCallEdgesAbsent;
begin
  Assert.AreEqual(0, FBeforeTables, 'call_edges tables before');
end;

procedure TDLCrMigrateV13ToV14Test.MigrateReindexExitsZero;
begin
  Assert.AreEqual(0, FMigrateExit, 'migrate reindex exit code');
end;

procedure TDLCrMigrateV13ToV14Test.AfterSchemaVersionAtLeast14;
begin
  Assert.IsTrue(StrToIntDef(FVersion, 0) >= MIN_VERSION, 'schema_version=' + FVersion);
end;

procedure TDLCrMigrateV13ToV14Test.AfterCallEdgesExists;
begin
  Assert.AreEqual(1, FHasTable, 'call_edges tables after');
end;

procedure TDLCrMigrateV13ToV14Test.AfterTargetIndexCreated;
begin
  Assert.AreEqual(1, FHasIdxTarget, 'idx_call_edges_target');
end;

procedure TDLCrMigrateV13ToV14Test.AfterRefIndexCreated;
begin
  Assert.AreEqual(1, FHasIdxRef, 'idx_call_edges_ref');
end;

procedure TDLCrMigrateV13ToV14Test.AfterCallEdgesPopulated;
begin
  Assert.IsTrue(FRows > 0, 'rows=' + IntToStr(FRows));
end;

procedure TDLCrMigrateV13ToV14Test.AfterExpectedColumns;
begin
  Assert.AreEqual(EXPECTED_COLS, FColumns, False, 'got: ' + FColumns);
end;

procedure TDLCrMigrateV13ToV14Test.FindCallersResolvedOnMigratedDb;
begin
  Assert.AreEqual(0, FCallersExit, 'find-callers exit code');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrMigrateV13ToV14Test);

end.
