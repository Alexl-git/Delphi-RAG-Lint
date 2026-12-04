unit DLT.T2g1.MigrateV12;

/// <summary>An `index` run onto a schema-v12 database migrates it (refs.enclosing_symbol_id added, schema_version stamped >= 13,
/// idx_refs_enclosing created) and forms-csv then works; `forms-csv` directly on a v12 database is refused with the reason (older than
/// this engine reads, re-index it) and never dies on the old column.</summary>
/// <remarks>Twin of tests\autotest\run_migrate_v12.ps1, complete (10 checks, one test each). The runner built the v12 database with a
/// python script; the twin builds the same four tables with FireDAC SQLite (the engine's own driver). Category t2g1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_migrate_v12.ps1 twin.</summary>
  [TestFixture]
  [Category('t2g1')]
  TDLT2g1MigrateV12Test = class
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
    procedure G1MigrateV12Check(const pId: string);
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
  DLT.T2g1.Common;

const
  V12_SCHEMA =
    'CREATE TABLE schema_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);' +
    'INSERT INTO schema_meta(key, value) VALUES (''schema_version'', ''12'');' +
    'CREATE TABLE files (id INTEGER PRIMARY KEY, path TEXT NOT NULL UNIQUE, mtime_unix INTEGER NOT NULL, sha256 TEXT NOT NULL, parsed_at INTEGER NOT NULL, language TEXT NOT NULL);' +
    'CREATE TABLE symbols (id INTEGER PRIMARY KEY, file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE, parent_id INTEGER REFERENCES symbols(id) ON DELETE CASCADE, ' +
    'kind TEXT NOT NULL, name TEXT NOT NULL, qualified_name TEXT NOT NULL, signature TEXT, modifiers TEXT, section TEXT, heritage TEXT, is_virtual INTEGER, ' +
    'start_line INTEGER NOT NULL, start_col INTEGER NOT NULL, end_line INTEGER NOT NULL, end_col INTEGER NOT NULL, impl_start_line INTEGER, impl_end_line INTEGER);' +
    'CREATE TABLE refs (id INTEGER PRIMARY KEY, symbol_id INTEGER REFERENCES symbols(id) ON DELETE SET NULL, file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE, ' +
    'kind TEXT NOT NULL, name_text TEXT NOT NULL, start_line INTEGER NOT NULL, start_col INTEGER NOT NULL, end_line INTEGER NOT NULL, end_col INTEGER NOT NULL);';

/// <summary>Creates a schema-v12 index database (the four old tables, schema_version 12).</summary>
procedure MakeV12(const pDb: string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL(V12_SCHEMA);
    C.Close;
  finally
    C.Free;
  end;
end;

/// <summary>The three facts the runner read back from a migrated database: column, version, index.</summary>
function StateOf(const pDb: string): string;
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    var Q: TFDQuery:= TFDQuery.Create(nil);
    try
      Q.Connection:= C;
      Q.Open('PRAGMA table_info(refs)');
      var HasCol: Boolean:= False;
      var NameCol: TField:= Q.FieldByName('name');
      while not Q.Eof do
      begin
        HasCol:= HasCol or SameText(NameCol.AsString, 'enclosing_symbol_id');
        Q.Next;
      end;
      Q.Open('SELECT value FROM schema_meta WHERE key=''schema_version''');
      var Ver: Integer:= StrToIntDef(Q.Fields[0].AsString, 0);
      Q.Open('SELECT name FROM sqlite_master WHERE name=''idx_refs_enclosing''');
      Result:= BoolToStr(HasCol, True) + ' ' + BoolToStr(Ver >= 13, True) + ' ' + BoolToStr(not Q.IsEmpty, True) + ' (version ' + IntToStr(Ver) + ')';  // dl:ok magic-literal@8239 -- REVIEWED 2026-12-03 DTEST2g: test fixture value copied from the PowerShell runner (a line, column, byte or count the check pins)
    finally
      Q.Free;
    end;
    C.Close;
  finally
    C.Free;
  end;
end;

procedure TDLT2g1MigrateV12Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2g1migv12');
  try
    var Db: string:= Fx.P('v12.sqlite');
    MakeV12(Db);
    FRec.Add('v12 fixture DB created', TFile.Exists(Db), 'no database at ' + Db);
    var Fixture: string:= Fx.P('formsmap');
    Fx.CopyFixture('tests\fixtures\formsmap', 'formsmap');
    var Idx: TC4Res:= Fx.Run(['index', Fixture, '--db', Db]);
    FRec.Add('index onto v12 db exits 0', Idx.Code = 0, 'exit=' + IntToStr(Idx.Code) + ' ' + Idx.Out);
    var State: string:= StateOf(Db);
    FRec.Add('refs.enclosing_symbol_id added', State.StartsWith('True '), 'state: ' + State);
    FRec.Add('schema_version stamped >= 13', State.Substring(State.IndexOf(' ') + 1).StartsWith('True '), 'state: ' + State);
    FRec.Add('idx_refs_enclosing created', State.Contains('True True True'), 'state: ' + State);
    var Csv: TC4Res:= Fx.Run(['forms-csv', '--project', Fixture + '\Demo.dproj', '--db', Db, '--out', Fx.P('forms.csv')]);
    FRec.Add('forms-csv exits 0', Csv.Code = 0, 'exit=' + IntToStr(Csv.Code) + ' ' + Csv.Out);
    FRec.Add('csv exists', TFile.Exists(Fx.P('forms.csv')), 'no forms.csv');
    var Db2: string:= Fx.P('v12b.sqlite');
    MakeV12(Db2);
    var Old: TC4Res:= Fx.Run(['forms-csv', '--project', Fixture + '\Demo.dproj', '--db', Db2, '--out', Fx.P('forms2.csv')]);
    FRec.Add('forms-csv directly on v12 db is refused', Old.Code <> 0, 'exit=' + IntToStr(Old.Code));
    FRec.Add('forms-csv directly on v12 db names the reason', C4Rx(Old.Out, 'v12 is older than this engine reads') and C4Rx(Old.Out, 're-index it'), Old.Out.Trim);
    FRec.Add('forms-csv directly on v12 db never dies on the old column', not C4Rx(Old.Out, 'no such column'), Old.Out.Trim);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2g1MigrateV12Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2g1MigrateV12Test.G1MigrateV12Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('G1MigrateV12Check', ['v12 fixture DB created', 'index onto v12 db exits 0', 'refs.enclosing_symbol_id added', 'schema_version stamped >= 13', 'idx_refs_enclosing created',
    'forms-csv exits 0', 'csv exists', 'forms-csv directly on v12 db is refused', 'forms-csv directly on v12 db names the reason', 'forms-csv directly on v12 db never dies on the old column']);
  TDUnitX.RegisterTestFixture(TDLT2g1MigrateV12Test);

end.
