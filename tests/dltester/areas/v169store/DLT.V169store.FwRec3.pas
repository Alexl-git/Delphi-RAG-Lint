unit DLT.V169store.FwRec3;

/// <summary>1.69 EXT169-STORE row FWREC-3 (STORE half): files.form_file_id pairs every .pas with its
/// form file (.dfm first, else .fmx; NULL without one, kept for a binary form file too), a text .fmx
/// gets the .dfm store branches (dfm_properties, dfm_nav_*), symbol_facts.dfm_event reads an .fmx
/// sibling, and an `index --project` scope adds each unit's .fmx sibling.</summary>
/// <remarks>Contract: C:\TEMP\claude\lanes\v168\EXT169-PREP\CONTRACT.txt row FWREC-3 (runner
/// run_v169_EXT_FWREC_3.ps1 checks P1-P3 and X1-X6), plus B1 (binary form pairing, a uFwBin pair the
/// setup writes beside the fixture copy), X7 (the .fmx store branches) and M1 (project mode).
/// Indexes tests\fixtures\v169\fwrec_3 through TDLEngine.Run (inproc or exe mode) twice -- folder
/// mode and `--project FwApp.dproj` -- and reads both DBs back through read-only stores. P1-P3 are
/// the positive controls (the .dfm half that worked before 1.69). Category v169store.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Interfaces;

type
  /// <summary>The unit -> form file pairing on the fwrec_3 fixture.</summary>
  [TestFixture]
  [Category('v169store')]
  TDLV169StoreFwRec3Test = class
  strict private
    FDir    : string;
    FWork   : string;
    FPrjWork: string;
    FStore  : ISymbolStore;
    FPrj    : ISymbolStore;
  public
    /// <summary>Indexes the fixture in folder mode and in project mode, opens both DBs read-only.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the stores and drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1-P3: uFwVcl.dfm is indexed, its objects and the VCL handler wiring are read back.</summary>
    [Test] procedure P1_P3_VclControls;
    /// <summary>X1/X2: uFwFmx.fmx has a files row and its two objects.</summary>
    [Test] procedure X1_X2_FmxIndexed;
    /// <summary>X3-X5: form_file_id pairs uFwVcl.pas -> .dfm, uFwFmx.pas -> .fmx, uFwPlain.pas NULL.</summary>
    [Test] procedure X3_X5_FormFileId;
    /// <summary>X6: the FMX handler TFwFmxForm.Button1Click reads 'Button1.OnClick'.</summary>
    [Test] procedure X6_FmxDfmEvent;
    /// <summary>X7: the text .fmx gets dfm_properties and dfm_nav_nodes rows like a .dfm.</summary>
    [Test] procedure X7_FmxStoreBranches;
    /// <summary>B1: a BINARY form file is paired all the same (uFwBin.pas -> uFwBin.dfm).</summary>
    [Test] procedure B1_BinaryFormPaired;
    /// <summary>M1: `index --project` indexes the .fmx sibling and pairs it.</summary>
    [Test] procedure M1_ProjectModeFmxSibling;
  end;

/// <summary>Every row of pSql on pStore's connection as 'f1:f2' (fields joined by ':', rows by ' '),
/// with pRoot plus a path delimiter cut from the text.</summary>
/// <param name="pStore">A TSQLiteSymbolStore (read-only is enough); not nil.</param>
/// <param name="pRoot">The fixture work folder whose prefix is cut from paths.</param>
/// <param name="pSql">The SELECT to run.</param>
/// <returns>The rows as text; '&lt;error: ...&gt;' when the statement fails (a column the DB does not
/// have), so a missing column reads as a failed comparison, not an exception.</returns>
/// <remarks>Shared by the FWREC-2 / FWREC-3 tests (DLT.V169store.FwRec2).</remarks>
function V169Rows(const pStore: ISymbolStore; const pRoot, pSql: string): string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Storage.SQLite,
  FireDAC.Comp.Client,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE  = 'tests\fixtures\v169\fwrec_3';
  NULL_TXT = '<null>';
  SQL_PAIR = 'SELECT u.path, COALESCE(ff.path, ''' + NULL_TXT + ''') FROM files u LEFT JOIN files ff ' +
    'ON ff.id = u.form_file_id WHERE u.path LIKE ''%.pas'' ORDER BY u.path';
  BIN_PAS  = 'unit uFwBin;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10;

/// <summary>Indexes one copy of the fixture into its own DB; returns the store, read-only.</summary>
function IndexCopy(const pDir, pName: string; const pProject: Boolean; out pWork: string): ISymbolStore;
var
  Db: string;
  R : TDLRunResult;
begin
  pWork:= TPath.Combine(pDir, pName);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), pWork);
  Db:= TPath.Combine(pDir, pName + '.sqlite');
  if pProject then
    R:= TDLEngine.Run(['index', '--project', TPath.Combine(pWork, 'FwApp.dproj'), '--db', Db, '--library-db', 'none'], pDir)
  else
  begin
    { B1: a binary form file (TPF0 stream) beside a unit that names it }
    TFile.WriteAllText(TPath.Combine(pWork, 'uFwBin.pas'), BIN_PAS, TEncoding.ASCII);
    TFile.WriteAllBytes(TPath.Combine(pWork, 'uFwBin.dfm'), TEncoding.ASCII.GetBytes('TPF0'#10'TFwBinForm'#9'FwBinForm'#0#0));
    R:= TDLEngine.Run(['index', pWork, '--db', Db, '--library-db', 'none'], pDir);
  end;
  Assert.IsTrue(TFile.Exists(Db), pName + ': index built no DB: ' + R.Both);
  Result:= TSQLiteSymbolStore.Create(Db, True);
end;

procedure TDLV169StoreFwRec3Test.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v169store-fwrec3');
  FStore:= IndexCopy(FDir, 'fx', False, FWork);
  FPrj:= IndexCopy(FDir, 'prj', True, FPrjWork);
end;

procedure TDLV169StoreFwRec3Test.TearDownFixture;
begin
  FStore:= nil;
  FPrj:= nil;
  TDLWorkDir.Drop(FDir);
end;

function V169Rows(const pStore: ISymbolStore; const pRoot, pSql: string): string;
var
  Q : TFDQuery;
  SB: TStringBuilder;
begin
  Q:= TFDQuery.Create(nil);
  SB:= TStringBuilder.Create;
  try
    Q.Connection:= (pStore as TSQLiteSymbolStore).GetConnection;
    try
      Q.Open(pSql);
    except
      on E: Exception do Exit('<error: ' + E.Message + '>');
    end;
    while not Q.Eof do
    begin
      if SB.Length > 0 then SB.Append(' ');
      for var I: Integer:= 0 to Q.FieldCount - 1 do
      begin
        if I > 0 then SB.Append(':');
        SB.Append(Q.Fields[I].AsString);
      end;
      Q.Next;
    end;
    Result:= StringReplace(SB.ToString, IncludeTrailingPathDelimiter(pRoot), '', [rfReplaceAll, rfIgnoreCase]);
  finally
    SB.Free;
    Q.Free;
  end;
end;

procedure TDLV169StoreFwRec3Test.P1_P3_VclControls;
begin
  Assert.AreEqual('dfm', V169Rows(FStore, FWork, 'SELECT language FROM files WHERE path LIKE ''%uFwVcl.dfm'''), 'P1');
  Assert.AreEqual('FwVclForm:TFwVclForm Button1:TButton', V169Rows(FStore, FWork, 'SELECT o.name, o.class_name FROM dfm_objects o ' +
    'JOIN files f ON f.id = o.file_id WHERE f.path LIKE ''%uFwVcl.dfm'' ORDER BY o.ordinal'), 'P2');
  Assert.AreEqual('Button1.OnClick', V169Rows(FStore, FWork, 'SELECT x.dfm_event FROM symbol_facts x JOIN symbols s ON s.id = x.symbol_id ' +
    'WHERE s.qualified_name = ''uFwVcl.TFwVclForm.Button1Click'''), 'P3');
end;

procedure TDLV169StoreFwRec3Test.X1_X2_FmxIndexed;
begin
  Assert.AreEqual('dfm', V169Rows(FStore, FWork, 'SELECT language FROM files WHERE path LIKE ''%uFwFmx.fmx'''), 'X1');
  Assert.AreEqual('FwFmxForm:TFwFmxForm Button1:TButton', V169Rows(FStore, FWork, 'SELECT o.name, o.class_name FROM dfm_objects o ' +
    'JOIN files f ON f.id = o.file_id WHERE f.path LIKE ''%uFwFmx.fmx'' ORDER BY o.ordinal'), 'X2');
end;

procedure TDLV169StoreFwRec3Test.X3_X5_FormFileId;
begin
  Assert.AreEqual('uFwBin.pas:uFwBin.dfm uFwFmx.pas:uFwFmx.fmx uFwPlain.pas:' + NULL_TXT + ' uFwVcl.pas:uFwVcl.dfm',
    V169Rows(FStore, FWork, SQL_PAIR));
end;

procedure TDLV169StoreFwRec3Test.X6_FmxDfmEvent;
begin
  Assert.AreEqual('Button1.OnClick', V169Rows(FStore, FWork, 'SELECT x.dfm_event FROM symbol_facts x JOIN symbols s ON s.id = x.symbol_id ' +
    'WHERE s.qualified_name = ''uFwFmx.TFwFmxForm.Button1Click'''));
end;

procedure TDLV169StoreFwRec3Test.X7_FmxStoreBranches;
const
  { '1:1' = the form file has dfm_properties rows AND dfm_nav_nodes rows }
  SQL_N = 'SELECT (SELECT COUNT(*) FROM dfm_properties p WHERE p.file_id = f.id) > 0, ' +
    '(SELECT COUNT(*) FROM dfm_nav_nodes n WHERE n.file_id = f.id) > 0 FROM files f WHERE f.path LIKE ''%%%s''';
begin
  Assert.AreEqual('1:1', V169Rows(FStore, FWork, Format(SQL_N, ['uFwVcl.dfm'])), 'control: the .dfm has properties and nav nodes');
  Assert.AreEqual('1:1', V169Rows(FStore, FWork, Format(SQL_N, ['uFwFmx.fmx'])), 'the .fmx has properties and nav nodes');
end;

procedure TDLV169StoreFwRec3Test.B1_BinaryFormPaired;
begin
  Assert.AreEqual('uFwBin.dfm', V169Rows(FStore, FWork, 'SELECT path FROM files WHERE path LIKE ''%uFwBin.dfm'''), 'control: binary form has a files row');
  Assert.AreEqual('uFwBin.pas:uFwBin.dfm', V169Rows(FStore, FWork, StringReplace(SQL_PAIR, '''%.pas''', '''%uFwBin.pas''', [])));
end;

procedure TDLV169StoreFwRec3Test.M1_ProjectModeFmxSibling;
begin
  Assert.AreEqual('uFwVcl.dfm', V169Rows(FPrj, FPrjWork, 'SELECT path FROM files WHERE path LIKE ''%uFwVcl.dfm'''), 'control: .dfm sibling in scope');
  Assert.AreEqual('uFwFmx.fmx', V169Rows(FPrj, FPrjWork, 'SELECT path FROM files WHERE path LIKE ''%uFwFmx.fmx'''), 'the .fmx sibling in scope');
  Assert.AreEqual('uFwFmx.pas:uFwFmx.fmx uFwPlain.pas:' + NULL_TXT + ' uFwVcl.pas:uFwVcl.dfm', V169Rows(FPrj, FPrjWork, SQL_PAIR));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169StoreFwRec3Test);

end.
