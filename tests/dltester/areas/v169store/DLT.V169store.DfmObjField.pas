unit DLT.V169store.DfmObjField;

/// <summary>1.69 EXT169-STORE row DFMOBJ-FIELD: dfm_objects.pas_symbol_id links every .dfm object to the
/// .pas symbol it stands for -- the root object to its form class, a child to the published field of
/// the same name on that class or an ancestor class; NULL for an object with no field.</summary>
/// <remarks>Contract: C:\TEMP\claude\lanes\v168\EXT169-PREP\CONTRACT.txt row DFMOBJ-FIELD (runner
/// run_v169_EXT_DFMOBJ_FIELD.ps1 checks X1-X5) plus the inherited-form case the row's notes ask for
/// (K1 / K2, fixture uDfBase / uDfKid). Indexes tests\fixtures\v169\dfmobj_field through TDLEngine.Run
/// (inproc or exe mode), reads the DB back through a read-only store. P1 is the positive control (the
/// five uDfForm objects are read back at all). Category v169store.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The object -> field link on the dfmobj_field fixture.</summary>
  [TestFixture]
  [Category('v169store')]
  TDLV169StoreDfmObjFieldTest = class
  strict private
    FDir  : string;
    FLinks: string;
    function LinkOf(const pName: string): string;
  public
    /// <summary>Indexes the fixture once and reads every (object, linked symbol) pair.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1: the five uDfForm objects and the three kid objects are read back.</summary>
    [Test] procedure P1_ObjectsReadBack;
    /// <summary>X1-X3: Button1, Panel1 and the nested Button2 link to the TDfForm fields.</summary>
    [Test] procedure X1_X3_ChildrenLinkFields;
    /// <summary>X4: the root object DfForm links to the class uDfForm.TDfForm.</summary>
    [Test] procedure X4_RootLinksClass;
    /// <summary>X5: Orphan (no field) stays NULL.</summary>
    [Test] procedure X5_OrphanNull;
    /// <summary>K1/K2: inherited form -- BaseLabel links to the ANCESTOR field, KidBtn to its own.</summary>
    [Test] procedure K1_K2_InheritedForm;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Variants,
  DRagLint.Core.Interfaces,
  DRagLint.Storage.SQLite,
  FireDAC.Comp.Client,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE = 'tests\fixtures\v169\dfmobj_field';
  OBJECTS = 8;
  SEP = '|';

procedure TDLV169StoreDfmObjFieldTest.SetupFixture;
var
  Work, Db: string;
  R: TDLRunResult;
begin
  FDir:= TDLWorkDir.New('v169store-dfmobj');
  Work:= TPath.Combine(FDir, 'fx');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), Work);
  Db:= TPath.Combine(FDir, 'fx.sqlite');
  R:= TDLEngine.Run(['index', Work, '--db', Db, '--library-db', 'none'], FDir);
  Assert.IsTrue(TFile.Exists(Db), 'index built no DB: ' + R.Both);
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(Db, True); { owns the store; read through its connection }
  var Conn: TFDConnection:= (Store as TSQLiteSymbolStore).GetConnection;
  { pragma_table_info, not the column itself: a DB without the column reads as all-NULL links (RED) }
  var HasCol: string:= VarToStrDef(Conn.ExecSQLScalar(
    'SELECT COUNT(*) FROM pragma_table_info(''dfm_objects'') WHERE name = ''pas_symbol_id'''), '0');
  FLinks:= VarToStrDef(Conn.ExecSQLScalar('SELECT group_concat(o.name || ''='' || ' +
    (if HasCol = '1' then 'COALESCE(s.qualified_name, ''<null>'')' else '''<nocol>''') + ', ''' + SEP + ''') ' +
    'FROM dfm_objects o' + (if HasCol = '1' then ' LEFT JOIN symbols s ON s.id = o.pas_symbol_id' else '')), '');
  FLinks:= SEP + FLinks + SEP;
end;

procedure TDLV169StoreDfmObjFieldTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV169StoreDfmObjFieldTest.LinkOf(const pName: string): string;
var
  P, Q: Integer;
begin
  P:= Pos(SEP + pName + '=', FLinks);
  if P = 0 then Exit('<no row>');
  P:= P + Length(SEP + pName + '=');
  Q:= Pos(SEP, FLinks, P);
  Result:= Copy(FLinks, P, Q - P);
end;

procedure TDLV169StoreDfmObjFieldTest.P1_ObjectsReadBack;
begin
  { FLinks is '|a=x|b=y|': Split gives an empty item before the first and after the last pair }
  Assert.AreEqual<Integer>(OBJECTS, Length(FLinks.Split([SEP])) - 2, 'objects read back: ' + FLinks);
end;

procedure TDLV169StoreDfmObjFieldTest.X1_X3_ChildrenLinkFields;
begin
  Assert.AreEqual('uDfForm.TDfForm.Button1', LinkOf('Button1'), 'X1');
  Assert.AreEqual('uDfForm.TDfForm.Panel1', LinkOf('Panel1'), 'X2');
  Assert.AreEqual('uDfForm.TDfForm.Button2', LinkOf('Button2'), 'X3 nested in Panel1');
end;

procedure TDLV169StoreDfmObjFieldTest.X4_RootLinksClass;
begin
  Assert.AreEqual('uDfForm.TDfForm', LinkOf('DfForm'));
end;

procedure TDLV169StoreDfmObjFieldTest.X5_OrphanNull;
begin
  Assert.AreEqual('<null>', LinkOf('Orphan'));
end;

procedure TDLV169StoreDfmObjFieldTest.K1_K2_InheritedForm;
begin
  Assert.AreEqual('uDfKid.TDfKid', LinkOf('DfKid'), 'K0 inherited root');
  Assert.AreEqual('uDfBase.TDfBase.BaseLabel', LinkOf('BaseLabel'), 'K1 field on the ancestor');
  Assert.AreEqual('uDfKid.TDfKid.KidBtn', LinkOf('KidBtn'), 'K2 own field');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169StoreDfmObjFieldTest);

end.
