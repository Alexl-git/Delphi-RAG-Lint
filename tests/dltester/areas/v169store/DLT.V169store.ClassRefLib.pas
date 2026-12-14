unit DLT.V169store.ClassRefLib;

/// <summary>1.69 EXT169-STORE2 row CLASSREF-LIB (STORE half): classref_args carries class_qname /
/// param_qname, and class_symbol_id / param_symbol_id are nullable, so a class (or a callee
/// parameter) that lives in a LIBRARY store can be recorded by name.</summary>
/// <remarks>Contract: C:\TEMP\claude\lanes\v168\EXT169-PREP\CONTRACT.txt row CLASSREF-LIB (runner
/// run_v169_EXT_CLASSREF_LIB.ps1). The library BINDING (DispatchResolver / LibraryOracle) is lane
/// EXT169-RES-B's: until it lands, the writer is driven directly (S3) with the rows RES-B will hand it.
/// Fixture tests\fixtures\v169\classref_lib: lib\uCrLib.pas indexed as a library DB, proj\uCrProj.pas
/// indexed with --library-db. P1 is the positive control (the project-class row exists at all).
/// Category v169store.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>classref_args shape, project-row names, the by-name writer and the migration.</summary>
  [TestFixture]
  [Category('v169store')]
  TDLV169StoreClassRefLibTest = class
  strict private
    FDir   : string;
    FDb    : string;
    FLibDb : string;
    class function Scalar(const pDb, pSql: string): string; static;
    class function RefIdAt(const pDb, pName: string; pLine: Integer): Int64; static;
  public
    /// <summary>Indexes the library and the project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1: CrReg(TCrProjThing) stores a row bound to the project class (green before the row).</summary>
    [Test] procedure P1_ProjectClassRowBound;
    /// <summary>S1: class_qname and param_qname exist; class_symbol_id and param_symbol_id are nullable.</summary>
    [Test] procedure S1_Shape;
    /// <summary>S2: the project-class row carries class_qname and param_qname.</summary>
    [Test] procedure S2_ProjectRowNamed;
    /// <summary>S3: WriteClassRefArgs stores a library-class row (ClassId 0 + ClassQName) and a
    /// library-callee row (ParamId 0 + ParamQName as well).</summary>
    [Test] procedure S3_WriterTakesLibraryRows;
    /// <summary>M1: Migrate rebuilds a pre-1.69 classref_args (NOT NULL ids, no names) in place,
    /// keeps its rows, names them from symbols, and a second Migrate changes nothing.</summary>
    [Test] procedure M1_MigrateRebuildsOldShape;
    /// <summary>R1 (EXT169-PIN): the index pass itself stores CrReg(TCrLibThing) by name -- a class the
    /// project does not declare binds to the one library class of that name in a unit the site uses.</summary>
    [Test] procedure R1_IndexPassBindsLibraryClass;
    /// <summary>R2 (EXT169-PIN, contract X3): a LIBRARY callee -- CrLibRegister(TCrLibThing) and
    /// CrLibRegister(TCrProjThing) -- gets rows by name: no param id, param_qname of the library parameter,
    /// the library class by name or the project class by id.</summary>
    [Test] procedure R2_IndexPassLibraryCallee;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Variants,
  DRagLint.Core.Interfaces,
  DRagLint.Index.DispatchResolver,
  DRagLint.Storage.SQLite,
  FireDAC.Comp.Client,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE = 'tests\fixtures\v169\classref_lib';
  LINE_LIB_CLASS  = 24;  { CrReg(TCrLibThing) }
  LINE_LIB_CALLEE = 26;  { CrLibRegister(TCrLibThing) }
  LINE_LIB_CALLEE_PROJ = 25;  { CrLibRegister(TCrProjThing) }
  { the CrReg(TCrProjThing) row, line 23 }
  PROJ_ROW = 'SELECT %s FROM classref_args ca JOIN refs r ON r.id = ca.ref_id ' +
             'WHERE r.name_text = ''CrReg'' AND r.start_line = 23 AND ca.arg_index = 0';

procedure TDLV169StoreClassRefLibTest.SetupFixture;
var
  R: TDLRunResult;
begin
  FDir:= TDLWorkDir.New('v169store-classref');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FDir, 'fx'));
  FLibDb:= TPath.Combine(FDir, 'lib.sqlite');
  FDb   := TPath.Combine(FDir, 'proj.sqlite');
  R:= TDLEngine.Run(['index', TPath.Combine(FDir, 'fx\lib'), '--db', FLibDb, '--library-db', 'none'], FDir);
  Assert.IsTrue(TFile.Exists(FLibDb), 'library index built no DB: ' + R.Both);
  R:= TDLEngine.Run(['index', TPath.Combine(FDir, 'fx\proj'), '--db', FDb, '--library-db', FLibDb], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'project index built no DB: ' + R.Both);
end;

procedure TDLV169StoreClassRefLibTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

class function TDLV169StoreClassRefLibTest.Scalar(const pDb, pSql: string): string;
begin
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(pDb, True);
  Result:= VarToStrDef((Store as TSQLiteSymbolStore).GetConnection.ExecSQLScalar(pSql), '<null>');
end;

class function TDLV169StoreClassRefLibTest.RefIdAt(const pDb, pName: string; pLine: Integer): Int64;
begin
  Result:= StrToInt64Def(Scalar(pDb, Format('SELECT id FROM refs WHERE kind = ''call'' AND name_text = ''%s'' ' +
    'AND start_line = %d', [pName, pLine])), 0);
end;

procedure TDLV169StoreClassRefLibTest.P1_ProjectClassRowBound;
begin
  Assert.AreEqual('uCrProj.TCrProjThing', Scalar(FDb, Format(PROJ_ROW,
    ['(SELECT qualified_name FROM symbols WHERE id = ca.class_symbol_id)'])));
end;

procedure TDLV169StoreClassRefLibTest.S1_Shape;
const
  COL = 'SELECT COALESCE(MAX(%s), ''<none>'') FROM pragma_table_info(''classref_args'') WHERE name = ''%s''';
begin
  Assert.AreEqual('0', Scalar(FDb, Format(COL, ['"notnull"', 'class_symbol_id'])), 'class_symbol_id nullable');
  Assert.AreEqual('0', Scalar(FDb, Format(COL, ['"notnull"', 'param_symbol_id'])), 'param_symbol_id nullable');
  Assert.AreEqual('TEXT', Scalar(FDb, Format(COL, ['type', 'class_qname'])), 'class_qname');
  Assert.AreEqual('TEXT', Scalar(FDb, Format(COL, ['type', 'param_qname'])), 'param_qname');
end;

procedure TDLV169StoreClassRefLibTest.S2_ProjectRowNamed;
begin
  Assert.AreEqual('uCrProj.TCrProjThing|uCrProj.CrReg.AClass', Scalar(FDb, Format(PROJ_ROW,
    ['COALESCE(ca.class_qname, ''<null>'') || ''|'' || COALESCE(ca.param_qname, ''<null>'')'])));
end;

procedure TDLV169StoreClassRefLibTest.S3_WriterTakesLibraryRows;
var
  Db  : string;
  A, B: TClassRefArg;
begin
  Db:= TPath.Combine(FDir, 'writer.sqlite');
  TFile.Copy(FDb, Db, True);
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(Db);
  Store.Migrate;
  var Obj: TSQLiteSymbolStore:= Store as TSQLiteSymbolStore;
  A:= Default(TClassRefArg);
  A.RefId     := RefIdAt(Db, 'CrReg', LINE_LIB_CLASS);
  A.ParamId   := StrToInt64Def(Scalar(Db, 'SELECT id FROM symbols WHERE qualified_name = ''uCrProj.CrReg.AClass'''), 0);
  A.ClassQName:= 'uCrLib.TCrLibThing';
  A.Confidence:= 'exact';
  B:= Default(TClassRefArg);
  B.RefId     := RefIdAt(Db, 'CrLibRegister', LINE_LIB_CALLEE);
  B.ParamQName:= 'uCrLib.CrLibRegister.AClass';
  B.ClassQName:= 'uCrLib.TCrLibThing';
  B.Confidence:= 'exact';
  Assert.IsTrue((A.RefId > 0) and (A.ParamId > 0) and (B.RefId > 0), 'instrument: fixture ids found');
  Obj.GetConnection.StartTransaction;
  try
    { the index pass stores the CrReg row itself since R1 (EXT169-PIN): drop it so the writer's own row is read }
    Obj.GetConnection.ExecSQL(Format('DELETE FROM classref_args WHERE ref_id IN (%d, %d)', [A.RefId, B.RefId]));
    Obj.WriteClassRefArgs([A, B]);
    Obj.GetConnection.Commit;
  except
    Obj.GetConnection.Rollback;
    raise;
  end;
  Store:= nil;
  Assert.AreEqual('<null>|uCrLib.TCrLibThing|uCrProj.CrReg.AClass', Scalar(Db, Format(
    'SELECT COALESCE(class_symbol_id, ''<null>'') || ''|'' || class_qname || ''|'' || param_qname ' +
    'FROM classref_args WHERE ref_id = %d', [A.RefId])), 'library class, project callee');
  Assert.AreEqual('<null>|<null>|uCrLib.TCrLibThing|uCrLib.CrLibRegister.AClass', Scalar(Db, Format(
    'SELECT COALESCE(param_symbol_id, ''<null>'') || ''|'' || COALESCE(class_symbol_id, ''<null>'') || ''|'' || ' +
    'class_qname || ''|'' || param_qname FROM classref_args WHERE ref_id = %d', [B.RefId])), 'library callee');
end;

procedure TDLV169StoreClassRefLibTest.M1_MigrateRebuildsOldShape;
const
  OLD_DDL = 'CREATE TABLE classref_args (' +
            '  ref_id          INTEGER NOT NULL REFERENCES refs(id) ON DELETE CASCADE,' +
            '  arg_index       INTEGER NOT NULL,' +
            '  param_symbol_id INTEGER NOT NULL REFERENCES symbols(id) ON DELETE CASCADE,' +
            '  class_symbol_id INTEGER NOT NULL REFERENCES symbols(id) ON DELETE CASCADE,' +
            '  confidence      TEXT NOT NULL,' +
            '  PRIMARY KEY (ref_id, arg_index))';
var
  Db, Before: string;
begin
  Db:= TPath.Combine(FDir, 'migrate.sqlite');
  TFile.Copy(FDb, Db, True);
  begin
    var Old: ISymbolStore:= TSQLiteSymbolStore.Create(Db);
    var C:= (Old as TSQLiteSymbolStore).GetConnection;
    C.ExecSQL('CREATE TEMP TABLE keep AS SELECT ref_id, arg_index, param_symbol_id, class_symbol_id, confidence ' +
              'FROM classref_args WHERE class_symbol_id IS NOT NULL AND param_symbol_id IS NOT NULL');
    C.ExecSQL('DROP TABLE classref_args');
    C.ExecSQL(OLD_DDL);
    C.ExecSQL('INSERT INTO classref_args(ref_id, arg_index, param_symbol_id, class_symbol_id, confidence) ' +
              'SELECT ref_id, arg_index, param_symbol_id, class_symbol_id, confidence FROM keep');
  end;
  Before:= Scalar(Db, 'SELECT COUNT(*) FROM classref_args');
  Assert.AreNotEqual('0', Before, 'instrument: the old-shape table holds rows');
  Assert.AreEqual('<none>', Scalar(Db, 'SELECT COALESCE(MAX(name), ''<none>'') FROM pragma_table_info(''classref_args'') ' +
    'WHERE name = ''class_qname'''), 'instrument: old shape has no class_qname');
  for var Pass: Integer:= 1 to 2 do
  begin
    var Store: ISymbolStore:= TSQLiteSymbolStore.Create(Db);
    Store.Migrate;
    Store:= nil;
    Assert.AreEqual(Before, Scalar(Db, 'SELECT COUNT(*) FROM classref_args'), Format('pass %d: rows kept', [Pass]));
    Assert.AreEqual('0', Scalar(Db, 'SELECT "notnull" FROM pragma_table_info(''classref_args'') ' +
      'WHERE name = ''class_symbol_id'''), Format('pass %d: class_symbol_id nullable', [Pass]));
    Assert.AreEqual('uCrProj.TCrProjThing|uCrProj.CrReg.AClass', Scalar(Db, Format(PROJ_ROW,
      ['COALESCE(ca.class_qname, ''<null>'') || ''|'' || COALESCE(ca.param_qname, ''<null>'')'])),
      Format('pass %d: names filled from symbols', [Pass]));
    Assert.AreEqual('2', Scalar(Db, 'SELECT COUNT(*) FROM sqlite_master WHERE type = ''index'' ' +
      'AND name IN (''idx_classref_args_class'', ''idx_classref_args_param'')'), Format('pass %d: FK indexes', [Pass]));
  end;
end;

procedure TDLV169StoreClassRefLibTest.R1_IndexPassBindsLibraryClass;
begin
  Assert.AreEqual('uCrLib.TCrLibThing', Scalar(FDb, 'SELECT ca.class_qname FROM classref_args ca ' +
    'JOIN refs r ON r.id = ca.ref_id WHERE r.name_text = ''CrReg'' AND r.start_line = ' + IntToStr(LINE_LIB_CLASS)),
    'R1 class_qname');
  Assert.AreEqual('<null>|uCrProj.CrReg.AClass', Scalar(FDb, 'SELECT COALESCE(ca.class_symbol_id, ''<null>'') || ''|'' || ' +
    'p.qualified_name FROM classref_args ca JOIN refs r ON r.id = ca.ref_id JOIN symbols p ON p.id = ca.param_symbol_id ' +
    'WHERE r.name_text = ''CrReg'' AND r.start_line = ' + IntToStr(LINE_LIB_CLASS)), 'R1 row: no class id, project param');
end;

procedure TDLV169StoreClassRefLibTest.R2_IndexPassLibraryCallee;
const
  ROW = 'SELECT COALESCE(ca.param_symbol_id, ''<null>'') || ''|'' || COALESCE(ca.param_qname, ''<null>'') || ''|'' || ' +
        'COALESCE(k.qualified_name, ca.class_qname, ''<null>'') FROM classref_args ca JOIN refs r ON r.id = ca.ref_id ' +
        'LEFT JOIN symbols k ON k.id = ca.class_symbol_id WHERE r.name_text = ''CrLibRegister'' AND r.start_line = %d';
begin
  Assert.AreEqual('<null>|uCrLib.CrLibRegister.AClass|uCrLib.TCrLibThing',
    Scalar(FDb, Format(ROW, [LINE_LIB_CALLEE])), 'R2 library callee, library class');
  Assert.AreEqual('<null>|uCrLib.CrLibRegister.AClass|uCrProj.TCrProjThing',
    Scalar(FDb, Format(ROW, [LINE_LIB_CALLEE_PROJ])), 'R2 library callee, project class');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169StoreClassRefLibTest);

end.
