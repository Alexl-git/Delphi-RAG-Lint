unit DLT.T4fs15.PropAccessMigrate;

/// <summary>Twin of run_prop_access_migrate.ps1: a pre-prop_access index (a symbols table shaped like the current schema but WITHOUT the prop_access column, schema_version stamped 10) migrates transparently on the next `index` run: the column is added exactly once, the pre-existing row reads prop_access IS NULL, schema_version moves past 16, and a SECOND index run against the already migrated DB is idempotent (exit 0, still exactly one column).</summary>
/// <remarks>Twin of run_prop_access_migrate.ps1, check for check (8 checks, 1:1). The runner's DlSqlite calls are FireDAC SQLite (the engine's own driver) on a scratch DB; the engine is spawned (TDLProcess), cwd = the scratch folder, indexing a scratch copy of tests\fixtures\formsmap. No real DB is touched. Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_prop_access_migrate.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15PropAccessMigrateTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S15PropAccessMigrateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdFix = 'pre-prop_access fixture DB created';
  IdIdx1 = 'index onto pre-prop_access db exits 0';
  IdColAdded = 'symbols.prop_access column added';
  IdOnce = 'prop_access column appears exactly once';
  IdNull = 'existing row prop_access IS NULL';
  IdVer = 'schema_version bumped past 16';
  IdIdx2 = 'second index (idempotent re-migrate) exits 0';
  IdOnce2 = 'prop_access still appears exactly once after re-migrate';
  PreSchema =
    'CREATE TABLE schema_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);' +
    'INSERT INTO schema_meta(key, value) VALUES (''schema_version'', ''10'');' +
    'CREATE TABLE files (id INTEGER PRIMARY KEY, path TEXT NOT NULL UNIQUE, mtime_unix INTEGER NOT NULL, sha256 TEXT NOT NULL, parsed_at INTEGER NOT NULL, language TEXT NOT NULL);' +
    'CREATE TABLE symbols (id INTEGER PRIMARY KEY, file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE, parent_id INTEGER REFERENCES symbols(id) ON DELETE CASCADE, ' +
    'kind TEXT NOT NULL, name TEXT NOT NULL, qualified_name TEXT NOT NULL, signature TEXT, modifiers TEXT, section TEXT, heritage TEXT, is_virtual INTEGER, ' +
    'start_line INTEGER NOT NULL, start_col INTEGER NOT NULL, end_line INTEGER NOT NULL, end_col INTEGER NOT NULL, impl_start_line INTEGER, impl_end_line INTEGER, is_helper INTEGER);' +
    'INSERT INTO files(id, path, mtime_unix, sha256, parsed_at, language) VALUES (1, ''dummy.pas'', 0, ''x'', 0, ''pascal'');' +
    'INSERT INTO symbols(id, file_id, parent_id, kind, name, qualified_name, signature, modifiers, section, heritage, is_virtual, start_line, start_col, end_line, end_col, impl_start_line, impl_end_line, is_helper) ' +
    'VALUES (1, 1, NULL, ''property'', ''Caption'', ''TFoo.Caption'', NULL, NULL, ''published'', NULL, NULL, 10, 3, 10, 30, NULL, NULL, NULL);';

type
  /// <summary>The four facts Get-PropState of the runner returns.</summary>
  TPropState = record
    HasCol: Boolean;
    NCols: Integer;
    ExistingNull: Boolean;
    Ver: string;
  end;

function OpenDb(const pDb: string): TFDConnection;
begin
  Result:= TFDConnection.Create(nil);
  Result.DriverName:= 'SQLite';
  Result.Params.Values['Database']:= pDb;
  Result.LoginPrompt:= False;
  Result.Open;  // dl:ok dataset-open-without-close@f8d5 -- REVIEWED 2026-12-09 DTEST4F: the function returns the open dataset; the caller owns and frees it
end;

procedure MakePre(const pDb: string);
begin
  TFile.WriteAllBytes(pDb, nil);   // an empty file is a valid empty SQLite DB
  var C: TFDConnection:= OpenDb(pDb);
  try
    C.ExecSQL(PreSchema);
    C.Close;
  finally
    C.Free;
  end;
end;

function PropState(const pDb: string): TPropState;
begin
  Result:= Default(TPropState);
  var C: TFDConnection:= OpenDb(pDb);
  try
    var Q: TFDQuery:= TFDQuery.Create(nil);
    try
      Q.Connection:= C;
      Q.Open('PRAGMA table_info(symbols)');
      var NameCol: TField:= Q.FieldByName('name');
      while not Q.Eof do
      begin
        if SameText(NameCol.AsString, 'prop_access') then Inc(Result.NCols);
        Q.Next;
      end;
      Result.HasCol:= Result.NCols > 0;
      if Result.HasCol then
      begin
        Q.Open('SELECT prop_access FROM symbols WHERE id=1');
        Result.ExistingNull:= (not Q.IsEmpty) and Q.Fields[0].IsNull;
      end;
      Q.Open('SELECT value FROM schema_meta WHERE key=''schema_version''');
      Result.Ver:= Q.Fields[0].AsString;
    finally
      Q.Close;
      Q.Free;
    end;
    C.Close;
  finally
    C.Free;
  end;
end;

procedure TDLT4fs15PropAccessMigrateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-pamig');
  try
    var Eng: string:= TT3.Exe;
    var Work: string:= Fx.Work;
    var Db: string:= TT4fDb.Guard(Fx.P('pre.sqlite'));
    var Fixture: string:= Fx.P('formsmap');
    Fx.CopyFixture('tests\fixtures\formsmap', 'formsmap');
    MakePre(Db);
    FRec.Add(IdFix, TFile.Exists(Db));

    var Idx1: TDLProcResult:= TDLProcess.Run(Eng, ['index', Fixture, '--db', Db], Work);
    FRec.Add(IdIdx1, Idx1.ExitCode = 0, 'exit=' + IntToStr(Idx1.ExitCode) + ' ' + Idx1.Both);

    var St: TPropState:= PropState(Db);
    FRec.Add(IdColAdded, St.HasCol);
    FRec.Add(IdOnce, St.NCols = 1, 'cols=' + IntToStr(St.NCols));
    FRec.Add(IdNull, St.ExistingNull);
    FRec.Add(IdVer, StrToIntDef(St.Ver, 0) > 16, '(got ' + St.Ver + ')');  // dl:ok magic-literal@13b0 -- REVIEWED 2026-12-09 DTEST4F: schema floor 16 copied from the runner check

    var Idx2: TDLProcResult:= TDLProcess.Run(Eng, ['index', Fixture, '--db', Db], Work);
    FRec.Add(IdIdx2, Idx2.ExitCode = 0, 'exit=' + IntToStr(Idx2.ExitCode) + ' ' + Idx2.Both);
    var St2: TPropState:= PropState(Db);
    FRec.Add(IdOnce2, St2.NCols = 1, 'cols=' + IntToStr(St2.NCols));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs15PropAccessMigrateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15PropAccessMigrateTest.T1S15PropAccessMigrateCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S15PropAccessMigrateCheck', [IdFix, IdIdx1, IdColAdded, IdOnce, IdNull, IdVer, IdIdx2, IdOnce2]);
  TDUnitX.RegisterTestFixture(TDLT4fs15PropAccessMigrateTest);

end.
