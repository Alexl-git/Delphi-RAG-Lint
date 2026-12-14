unit DLT.V169storereq.Facts;

/// <summary>1.69 lane STORE-REQ: the facts FORMS-REACH-2 asked the store for
/// (C:\TEMP\claude\lanes\v169\FORMS-REACH-2\STORE-REQUEST.md R1-R4).</summary>
/// <remarks>Fixture tests\fixtures\v169\store-req (uSrHost / uSrImpl), indexed once with no library.
/// R4 is the one code change: a function handler assigned to a UNIT-QUALIFIED procedure variable
/// (`uSrHost.SrEditHook:= SrShowEditor`) is now bound as a procedure value
/// (TCallResolver.AssignedTypeText), so indirect_edges pairs it with the `SrEditHook(Self)` call.
/// R1-R3 pin facts that ALREADY exist, each with its join, so a consumer can rely on them:
/// R1 the constructed class of `F:= TX.Create` is ref_types.via = 'ctor' at the data_flows source
/// position; R2 FindClass / GetClass string literals and RegisterClass(TX) are call_literal_args rows,
/// the class of RegisterClass(TX) is the read ref at the literal's position; R3 a write of a field is
/// complete in refs (write / member-access, symbol_id = the field) even where data_flows labels a bare
/// write of an inherited field of another unit 'write' instead of 'field'. Category v169storereq.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>R1-R4 on the store-req fixture.</summary>
  [TestFixture]
  [Category('v169storereq')]
  TDLV169StoreReqFactsTest = class
  strict private
    FDir: string;
    FDb : string;
    class function Scalar(const pDb, pSql: string): string; static;
  public
    /// <summary>Indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>R4 control: the BARE hook write `SrViewHook:= SrShowViewer` already yields a
    /// method-pointer edge from the `SrViewHook(Self)` call to SrShowViewer.</summary>
    [Test] procedure R4_Control_BareHookEdge;
    /// <summary>R4: the read of SrShowEditor on `uSrHost.SrEditHook:= SrShowEditor` binds to the routine.</summary>
    [Test] procedure R4_UnitQualifiedHookReadBound;
    /// <summary>R4: indirect_edges holds a resolved method-pointer row from the `SrEditHook(Self)` call ref
    /// (TSrPlan.EditForm) to SrShowEditor, via_text the written variable.</summary>
    [Test] procedure R4_UnitQualifiedHookEdge;
    /// <summary>R1: the data_flows row of `FOp:= TSrOpenA.Create` joins, at its source position, a ref_types
    /// row via 'ctor' naming uSrImpl.TSrOpenA; the class-literal row `FCls:= TSrRegC` joins none.</summary>
    [Test] procedure R1_CtorClassAtSourcePosition;
    /// <summary>R2: FindClass('TSrRegA') / GetClass('TSrRegB') are string call_literal_args rows;
    /// RegisterClass(TSrRegA) is an ident row whose position holds a read ref bound to uSrImpl.TSrRegA; RegisterClasses([TSrRegB,
    /// TSrRegC]) gets one such row per element (the 1.69 STORE-REQ parser change).</summary>
    [Test] procedure R2_RegistryLiterals;
    /// <summary>R3: the field write `FCls:= TSrRegC` is a data_flows 'field' row and a write ref bound to the field.</summary>
    [Test] procedure R3_FieldWriteRows;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Variants,
  DRagLint.Core.Interfaces,
  DRagLint.Storage.SQLite,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE = 'tests\fixtures\v169\store-req';
  { uSrImpl.pas lines }
  LINE_CTOR     = 59;  { the FOp constructor write }
  LINE_FIELD    = 60;  { the FCls class-literal write }
  LINE_FINDCLS  = 69;  { the FindClass string literal }
  LINE_GETCLS   = 70;  { the GetClass string literal }
  LINE_HOOK_Q   = 84;  { the unit-qualified hook binding }
  LINE_REGCLS   = 86;  { the RegisterClass call }
  LINE_REGCLSES = 87;  { the RegisterClasses class list }
  { uSrHost.pas lines }
  LINE_EDIT_CALL = 33;  { the call through SrEditHook }
  LINE_VIEW_CALL = 39;  { the call through SrViewHook }
  EDGE = 'SELECT COALESCE(MAX(i.kind || ''|'' || i.confidence || ''|'' || i.via_text || ''|'' || ' +
         'c.qualified_name || ''|'' || r.start_line), ''<none>'') FROM indirect_edges i ' +
         'JOIN symbols t ON t.id = i.target_symbol_id JOIN refs r ON r.id = i.ref_id ' +
         'JOIN symbols c ON c.id = i.caller_symbol_id WHERE t.qualified_name = ''%s''';

procedure TDLV169StoreReqFactsTest.SetupFixture;
var
  R: TDLRunResult;
begin
  FDir:= TDLWorkDir.New('v169storereq-facts');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FDir, 'fx'));
  { the 150-IC-3 sub-fixture is the other test's }
  TDirectory.Delete(TPath.Combine(FDir, 'fx\ic3'), True);
  FDb:= TPath.Combine(FDir, 'fx.sqlite');
  R:= TDLEngine.Run(['index', TPath.Combine(FDir, 'fx'), '--db', FDb, '--library-db', 'none'], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'index built no DB: ' + R.Both);
end;

procedure TDLV169StoreReqFactsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

class function TDLV169StoreReqFactsTest.Scalar(const pDb, pSql: string): string;
begin
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(pDb, True);
  Result:= VarToStrDef((Store as TSQLiteSymbolStore).GetConnection.ExecSQLScalar(pSql), '<null>');
end;

procedure TDLV169StoreReqFactsTest.R4_Control_BareHookEdge;
begin
  Assert.AreEqual(Format('method-pointer|resolved|SrViewHook|uSrHost.TSrPlan.ViewForm|%d', [LINE_VIEW_CALL]),
    Scalar(FDb, Format(EDGE, ['uSrImpl.SrShowViewer'])));
end;

procedure TDLV169StoreReqFactsTest.R4_UnitQualifiedHookReadBound;
begin
  Assert.AreEqual('uSrImpl.SrShowEditor', Scalar(FDb, Format('SELECT COALESCE(MAX(s.qualified_name), ''<unbound>'') ' +
    'FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id JOIN files f ON f.id = r.file_id ' +
    'WHERE f.path LIKE ''%%uSrImpl.pas'' AND r.kind = ''read'' AND r.name_text = ''SrShowEditor'' AND r.start_line = %d',
    [LINE_HOOK_Q])));
end;

procedure TDLV169StoreReqFactsTest.R4_UnitQualifiedHookEdge;
begin
  Assert.AreEqual(Format('method-pointer|resolved|uSrHost.SrEditHook|uSrHost.TSrPlan.EditForm|%d', [LINE_EDIT_CALL]),
    Scalar(FDb, Format(EDGE, ['uSrImpl.SrShowEditor'])));
end;

procedure TDLV169StoreReqFactsTest.R1_CtorClassAtSourcePosition;
const
  ROW = 'SELECT COALESCE(MAX(COALESCE(t.via || ''|'' || k.qualified_name, ''<none>'')), ''<no-row>'') FROM data_flows d ' +
        'JOIN files f ON f.id = d.file_id LEFT JOIN refs r ON r.file_id = d.file_id AND r.start_line = d.src_line ' +
        'AND r.start_col = d.src_col LEFT JOIN ref_types t ON t.ref_id = r.id AND t.via = ''ctor'' ' +
        'LEFT JOIN symbols k ON k.id = t.type_symbol_id ' +
        'WHERE f.path LIKE ''%%uSrImpl.pas'' AND d.dst_kind = ''field'' AND d.dst_name = ''%s'' AND d.dst_line = %d';
begin
  Assert.AreEqual('ctor|uSrImpl.TSrOpenA', Scalar(FDb, Format(ROW, ['FOp', LINE_CTOR])), 'TX.Create row');
  Assert.AreEqual('<none>', Scalar(FDb, Format(ROW, ['FCls', LINE_FIELD])), 'class-literal row: no ctor fact');
end;

procedure TDLV169StoreReqFactsTest.R2_RegistryLiterals;
const
  LIT = 'SELECT COALESCE(MAX(a.lit_kind || ''|'' || a.value), ''<none>'') FROM call_literal_args a ' +
        'WHERE a.callee_name = ''%s'' AND a.arg_index = 0 AND a.call_line = %d';
begin
  Assert.AreEqual('string|TSrRegA', Scalar(FDb, Format(LIT, ['FindClass', LINE_FINDCLS])), 'FindClass');
  Assert.AreEqual('string|TSrRegB', Scalar(FDb, Format(LIT, ['GetClass', LINE_GETCLS])), 'GetClass');
  Assert.AreEqual('ident|TSrRegA', Scalar(FDb, Format(LIT, ['RegisterClass', LINE_REGCLS])), 'RegisterClass');
  Assert.AreEqual('uSrImpl.TSrRegA', Scalar(FDb, Format('SELECT COALESCE(MAX(s.qualified_name), ''<none>'') ' +
    'FROM call_literal_args a JOIN refs r ON r.file_id = a.file_id AND r.start_line = a.lit_line ' +
    'AND r.start_col = a.lit_col AND r.kind = ''read'' JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE a.callee_name = ''RegisterClass'' AND a.call_line = %d', [LINE_REGCLS])), 'registered class by position');
  { STORE-REQ R2: one row per element of the RegisterClasses class list, each bound by position }
  Assert.AreEqual('ident|TSrRegB|uSrImpl.TSrRegB,ident|TSrRegC|uSrImpl.TSrRegC', Scalar(FDb, Format('SELECT COALESCE(GROUP_CONCAT(x, '',''), ''<none>'') ' +
    'FROM (SELECT a.lit_kind || ''|'' || a.value || ''|'' || COALESCE(s.qualified_name, ''<unbound>'') AS x FROM call_literal_args a ' +
    'LEFT JOIN refs r ON r.file_id = a.file_id AND r.start_line = a.lit_line AND r.start_col = a.lit_col AND r.kind = ''read'' ' +
    'LEFT JOIN symbols s ON s.id = r.symbol_id WHERE a.callee_name = ''RegisterClasses'' AND a.call_line = %d AND a.arg_index = 0 ' +
    'ORDER BY a.lit_col)', [LINE_REGCLSES])), 'RegisterClasses elements');
end;

procedure TDLV169StoreReqFactsTest.R3_FieldWriteRows;
begin
  Assert.AreEqual('field|TSrRegC', Scalar(FDb, Format('SELECT COALESCE(MAX(d.dst_kind || ''|'' || d.src_name), ''<none>'') ' +
    'FROM data_flows d JOIN files f ON f.id = d.file_id WHERE f.path LIKE ''%%uSrImpl.pas'' AND d.dst_name = ''FCls'' ' +
    'AND d.dst_line = %d', [LINE_FIELD])), 'data_flows field row');
  Assert.AreEqual('uSrImpl.TSrMain.FCls', Scalar(FDb, Format('SELECT COALESCE(MAX(s.qualified_name), ''<none>'') ' +
    'FROM refs r JOIN symbols s ON s.id = r.symbol_id JOIN files f ON f.id = r.file_id ' +
    'WHERE f.path LIKE ''%%uSrImpl.pas'' AND r.kind = ''write'' AND r.start_line = %d', [LINE_FIELD])), 'write ref');
  { cross-unit inherited field: data_flows splits the two writes, refs binds both }
  Assert.AreEqual('write|field', Scalar(FDb, 'SELECT GROUP_CONCAT(k, ''|'') FROM (SELECT d.dst_kind AS k FROM data_flows d ' +
    'JOIN files f ON f.id = d.file_id WHERE f.path LIKE ''%uSrChild.pas'' AND d.dst_name = ''FKind'' ORDER BY d.dst_line)'),
    'data_flows labels the bare inherited write ''write''');
  Assert.AreEqual('2', Scalar(FDb, 'SELECT COUNT(*) FROM refs r JOIN symbols s ON s.id = r.symbol_id ' +
    'JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%uSrChild.pas'' AND s.qualified_name = ''uSrHost.TSrKindBase.FKind'' ' +
    'AND (r.kind = ''write'' OR (r.kind = ''member-access'' AND r.access_mode = ''write''))'), 'refs: both writes bound to the field');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169StoreReqFactsTest);

end.
