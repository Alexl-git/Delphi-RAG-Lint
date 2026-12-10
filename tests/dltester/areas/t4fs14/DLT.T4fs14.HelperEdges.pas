unit DLT.T4fs14.HelperEdges;

/// <summary>Indexing the helper probe fixture populates exactly one type_helpers edge (TColorHelper -> TColor, kind record) and none for the unrelated record TPlain, the helper method ToByte is indexed as a member; a pre-v15 database (schema v14, no symbols.is_helper, no type_helpers table) migrates on the next index run (column added, schema_version stamped >= 15, table created and populated).</summary>
/// <remarks>Twin of run_helper_edges.ps1: 12 checks, one test case each, same conditions and order. The runner built the v14 database and read the index through the engine's sqlite3.dll (DlSqlite.ps1); the twin does both with FireDAC SQLite (DLT.T4fs14.Common TT14Db) on scratch files. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_helper_edges.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14HelperEdgesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1HelperEdgesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T4f.Common,
  DLT.T4fs14.Common;

const
  IdIdx1 = 'index probe fixture exits 0';
  IdEdge1 = 'exactly 1 type_helpers edge for TColor';
  IdEdge2 = 'edge helper symbol is TColorHelper';
  IdEdge3 = 'edge helper_kind = record';
  IdEdge4 = '0 type_helpers edges for TPlain';
  IdEdge5 = 'ToByte (helper method) is indexed as a member';
  IdV14 = 'v14 fixture DB created';
  IdIdx2 = 'index onto v14 db exits 0 (no "no such table/column" error)';
  IdMig1 = 'symbols.is_helper column added';
  IdMig2 = 'schema_version stamped >= 15';
  IdMig3 = 'type_helpers table created';
  IdMig4 = 'type_helpers populated post-migrate';
  MinVersion = 15;

/// <summary>The statements that build a schema-v14 index database (no symbols.is_helper, no type_helpers).</summary>
function V14Schema: TArray<string>;
begin
  Result:= [
    'CREATE TABLE schema_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
    'INSERT INTO schema_meta(key, value) VALUES (''schema_version'', ''14'')',
    'CREATE TABLE files (id INTEGER PRIMARY KEY, path TEXT NOT NULL UNIQUE, mtime_unix INTEGER NOT NULL, sha256 TEXT NOT NULL, parsed_at INTEGER NOT NULL, language TEXT NOT NULL)',
    'CREATE TABLE symbols (id INTEGER PRIMARY KEY, file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE, parent_id INTEGER REFERENCES symbols(id) ON DELETE CASCADE, ' +
      'kind TEXT NOT NULL, name TEXT NOT NULL, qualified_name TEXT NOT NULL, signature TEXT, modifiers TEXT, section TEXT, heritage TEXT, is_virtual INTEGER, ' +
      'start_line INTEGER NOT NULL, start_col INTEGER NOT NULL, end_line INTEGER NOT NULL, end_col INTEGER NOT NULL, impl_start_line INTEGER, impl_end_line INTEGER)',
    'CREATE TABLE refs (id INTEGER PRIMARY KEY, symbol_id INTEGER REFERENCES symbols(id) ON DELETE SET NULL, file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE, ' +
      'kind TEXT NOT NULL, name_text TEXT NOT NULL, start_line INTEGER NOT NULL, start_col INTEGER NOT NULL, end_line INTEGER NOT NULL, end_col INTEGER NOT NULL, ' +
      'enclosing_symbol_id INTEGER REFERENCES symbols(id) ON DELETE SET NULL)',
    'CREATE TABLE type_ancestors (symbol_id INTEGER NOT NULL REFERENCES symbols(id) ON DELETE CASCADE, ordinal INTEGER NOT NULL, ancestor_name TEXT NOT NULL, ' +
      'ancestor_kind TEXT, ancestor_symbol_id INTEGER, ancestor_file_id INTEGER)'];
end;

procedure TDLT4fs14HelperEdgesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-helper-edges');
  try
    Fx.CopyFixture('tests\refactor\fixtures\enumhelper', 'enumhelper');
    var Fixture: string:= Fx.P('enumhelper');

    // 1. end-to-end: index the probe fixture, assert type_helpers content
    var Db1: string:= TT4fDb.Guard(Fx.P('probe.sqlite'));
    var Idx1: TC4Res:= Fx.Run(['index', Fixture, '--db', Db1]);
    FRec.Add(IdIdx1, Idx1.Code = 0, Idx1.Out);
    var Helper: TArray<TArray<string>>:= TT14Db.Rows(Db1, 'SELECT th.target_name, th.helper_kind, s.name FROM type_helpers th JOIN symbols s ON s.id = th.helper_symbol_id WHERE th.target_name = ''TColor''');
    var Plain: TArray<TArray<string>>:= TT14Db.Rows(Db1, 'SELECT * FROM type_helpers WHERE target_name = ''TPlain''');
    var ToByte: TArray<TArray<string>>:= TT14Db.Rows(Db1, 'SELECT qualified_name FROM symbols WHERE qualified_name = ''ProbeHelper.TColorHelper.ToByte''');
    var HelperName: string:= '';
    var HelperKind: string:= '';
    if Length(Helper) > 0 then
    begin
      HelperName:= Helper[0][2];
      HelperKind:= Helper[0][1];
    end;
    FRec.Add(IdEdge1, Length(Helper) = 1, 'edges=' + IntToStr(Length(Helper)));
    FRec.Add(IdEdge2, HelperName = 'TColorHelper', 'got ' + HelperName);
    FRec.Add(IdEdge3, HelperKind = 'record', 'got ' + HelperKind);
    FRec.Add(IdEdge4, Length(Plain) = 0, 'edges=' + IntToStr(Length(Plain)));
    FRec.Add(IdEdge5, Length(ToByte) = 1, 'rows=' + IntToStr(Length(ToByte)));

    // 2. migration regression: pre-v15 DB must self-heal on the next run
    var Db2: string:= TT4fDb.Guard(Fx.P('v14.sqlite'));
    TFile.WriteAllBytes(Db2, []);
    var V14Ok: Boolean:= True;
    try
      TT14Db.Exec(Db2, V14Schema);
    except
      on E: Exception do V14Ok:= False;
    end;
    FRec.Add(IdV14, V14Ok and TFile.Exists(Db2), 'v14 fixture not created');
    var Idx2: TC4Res:= Fx.Run(['index', Fixture, '--db', Db2]);
    FRec.Add(IdIdx2, Idx2.Code = 0, Idx2.Out);

    var HasIsHelper: Boolean:= False;
    for var Col: TArray<string> in TT14Db.Rows(Db2, 'PRAGMA table_info(symbols)') do
      if Col[1] = 'is_helper' then HasIsHelper:= True;
    var VerFound: Boolean;
    var Ver: string:= TT14Db.Scalar(Db2, 'SELECT value FROM schema_meta WHERE key=''schema_version''', VerFound);
    var ThFound: Boolean;
    TT14Db.Scalar(Db2, 'SELECT name FROM sqlite_master WHERE type=''table'' AND name=''type_helpers''', ThFound);
    var RowsFound: Boolean;
    var Rows3: string:= TT14Db.Scalar(Db2, 'SELECT COUNT(*) FROM type_helpers WHERE target_name=''TColor''', RowsFound);
    FRec.Add(IdMig1, HasIsHelper, 'is_helper missing');
    FRec.Add(IdMig2, StrToIntDef(Ver, 0) >= MinVersion, 'schema_version=' + Ver);
    FRec.Add(IdMig3, ThFound, 'type_helpers table missing');
    FRec.Add(IdMig4, Rows3 = '1', 'rows=' + Rows3);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs14HelperEdgesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14HelperEdgesTest.T1HelperEdgesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HelperEdgesCheck', [IdIdx1, IdEdge1, IdEdge2, IdEdge3, IdEdge4, IdEdge5, IdV14, IdIdx2, IdMig1, IdMig2, IdMig3, IdMig4]);
  TDUnitX.RegisterTestFixture(TDLT4fs14HelperEdgesTest);

end.
