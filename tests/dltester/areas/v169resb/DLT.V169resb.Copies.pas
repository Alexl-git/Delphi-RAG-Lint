unit DLT.V169resb.Copies;

/// <summary>1.69 EXT169-RES-B, COND-SEL copy route: twins of the EXT169-PREP runners run_v169_EXT_COPY_CONF,
/// run_v169_EXT_COND_ORACLE_REST and run_v169_EXT_COPY_PTR (branch lane/v169-ext-prep; the runners stay there).</summary>
/// <remarks>Each fixture's lib\ is a registry library root (DRAGLINT_TEST_BDS_REGISTRY fixture); the project is
/// indexed with settings.conditionalCopies off (control: the library answers) and auto (lib units the project
/// conditions differently become project copies). P* = positive controls, X* = the contract. Category v169resb.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>One copy fixture: the library DB over lib\, the project indexed copies off and copies auto.</summary>
  TResBCopyRun = record
    Fx: TC4Fx;
    LibDb: string;
    DbOff: string;
    DbAuto: string;
    RcOff: Integer;
    RcAuto: Integer;
    CopyPath: string;
    Src: TArray<string>;
    /// <summary>Copies tests\fixtures\v169\pFixture, writes the registry fixture, indexes lib\ and pProject twice.</summary>
    procedure Setup(const pTag, pFixture, pProject, pCopyUnit, pSrcUnit: string);
    /// <summary>Restores the registry variable and drops the scratch folder.</summary>
    procedure TearDown;
    /// <summary>1-based line of the first source line ending in `// pMarker` (or `// pMarker <text>`); 0 when missing.</summary>
    function LineOf(const pMarker: string): Integer;
    /// <summary>project_copies rows of pDb.</summary>
    function Copies(const pDb: string): Integer;
  end;

  /// <summary>COPY-CONF: a call no declared overload fits (`TFeature.Create(AOwner, 1, 2)`) stays certain and bound
  /// when System.Classes is a COND-SEL copy, exactly as through the library: the copy's TComponent.Create twin that
  /// TFeature.Create overrides is dropped whatever the site arity.</summary>
  [TestFixture]
  [Category('v169resb')]
  TDLV169ResBCopyConfTest = class
  strict private
    FRun: TResBCopyRun;
    function CallAt(const pDb, pMarker, pName: string): string;
  public
    /// <summary>Indexes tests\fixtures\v169\copy_conf (ProjC) copies off and auto.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the environment.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>I / P1-P5: one copy; F1 / F2 certain through the library; F2 certain and F3 into the copy with copies.</summary>
    [Test] procedure CC_P_Controls;
    /// <summary>X1-X3: F1 through the copy = sym TFeature.Create, one certain edge, as through the library.</summary>
    [Test] procedure CC_X1_NoFitStaysCertain;
  end;

  /// <summary>COND-ORACLE-REST: through a COND-SEL copy a bare inherited READ (field Size, property Data) and the
  /// default-property index-access of the copied class reached through a LIBRARY descendant bind to the copy, not
  /// the library name.</summary>
  [TestFixture]
  [Category('v169resb')]
  TDLV169ResBCondOracleRestTest = class
  strict private
    FRun: TResBCopyRun;
    function AnswerAt(const pDb, pMarker, pKind, pName: string): string;
  public
    /// <summary>Indexes tests\fixtures\v169\cond_oracle_rest (ProjR) copies off and auto.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the environment.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>I / P1-P4: the library run answers by name; the copy is live; declared-member refs bind the copy.</summary>
    [Test] procedure CO_P_Controls;
    /// <summary>X1 / X2: bare Size / Data inside TMine.Run bind the copy's members.</summary>
    [Test] procedure CO_X1_BareInheritedReads;
    /// <summary>X3: D[0] answers the copy's Items; X4: no RMain ref names OLib in external_target.</summary>
    [Test] procedure CO_X3_DefaultPropertyAndNoLibraryName;
  end;

  /// <summary>COPY-PTR (pinned: already green on lane/v169-ext f9a253a5d): the built-in `Pointer` is never typed as
  /// the project's generic record Spring.Pointer&lt;T&gt;, through the library or a COND-SEL copy of System.Classes.</summary>
  [TestFixture]
  [Category('v169resb')]
  TDLV169ResBCopyPtrTest = class
  strict private
    FRun: TResBCopyRun;
    function FactAt(const pDb, pMarker, pKind, pName, pTable: string): string;
  public
    /// <summary>Indexes tests\fixtures\v169\copy_ptr (ProjQ) copies off and auto.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the environment.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>I / P1-P4: one copy, the copy live, Pointer&lt;Integer&gt; binds the generic, Integer unbound.</summary>
    [Test] procedure CP_P_Controls;
    /// <summary>X1-X4: L[0], L.Items[1], P and Result are never the generic Spring.Pointer.</summary>
    [Test] procedure CP_X_BuiltinPointer;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows;

const
  SQL_LIMIT_ALL = '0';
  ENV_REG = 'DRAGLINT_TEST_BDS_REGISTRY';
  GENERIC_POINTER = 'Spring.Pointer';

var
  GSavedReg: string;

function RegistryJson(const pLib: string): string;
begin
  var Win: TJSONObject:= TJSONObject.Create;
  Win.AddPair('Search Path', pLib);
  Win.AddPair('Browsing Path', '');
  var Win64: TJSONObject:= TJSONObject.Create;
  Win64.AddPair('Search Path', pLib);
  Win64.AddPair('Browsing Path', '');
  var Lb: TJSONObject:= TJSONObject.Create;
  Lb.AddPair('Win32', Win);
  Lb.AddPair('Win64', Win64);
  var Ver: TJSONObject:= TJSONObject.Create;
  Ver.AddPair('RootDir', 'C:\NoStudio');  // dl:ok hardcoded-absolute-path@7690 -- REVIEWED 2026-12-12 EXT169-RES-B: registry fixture value copied from the prep runner, no file is written there
  Ver.AddPair('Library', Lb);
  Ver.AddPair('Environment Variables', TJSONObject.Create);
  var Top: TJSONObject:= TJSONObject.Create;
  try
    Top.AddPair('37.0', Ver);
    Result:= Top.ToJSON;
  finally
    Top.Free;
  end;
end;

{ TResBCopyRun }

procedure TResBCopyRun.Setup(const pTag, pFixture, pProject, pCopyUnit, pSrcUnit: string);

  procedure SetCopies(const pValue: string);
  begin
    TFile.WriteAllText(Fx.P('.drag-lint.json'), '{ "settings": { "conditionalCopies": "' + pValue + '" } }', TEncoding.ASCII);
  end;

begin
  GSavedReg:= GetEnvironmentVariable(ENV_REG);
  Fx:= TC4Fx.Create(pTag);
  Fx.CopyFixture('tests\fixtures\v169\' + pFixture);
  var Lib: string:= Fx.P('lib');
  CopyPath:= LowerCase(TPath.Combine(Lib, pCopyUnit));
  Src:= TFile.ReadAllLines(Fx.P(pSrcUnit));
  var RegFix: string:= Fx.P('bds-registry.json');
  TFile.WriteAllText(RegFix, RegistryJson(Lib), TEncoding.ASCII);
  SetEnvironmentVariable(ENV_REG, PChar(RegFix));
  LibDb:= Fx.P('library.sqlite');
  TTwinKit.Eng(Fx, ['index', Lib, '--db', LibDb]);
  SetCopies('off');
  DbOff:= TPath.ChangeExtension(LibDb, '.off.sqlite');
  RcOff:= TTwinKit.Eng(Fx, ['index', '--project', Fx.P(pProject), '--db', DbOff, '--library-db', LibDb]).ExitCode;
  SetCopies('auto');
  DbAuto:= TPath.ChangeExtension(LibDb, '.auto.sqlite');
  RcAuto:= TTwinKit.Eng(Fx, ['index', '--project', Fx.P(pProject), '--db', DbAuto, '--library-db', LibDb]).ExitCode;
end;

procedure TResBCopyRun.TearDown;
begin
  SetEnvironmentVariable(ENV_REG, (if GSavedReg = '' then nil else PChar(GSavedReg)));
  FreeAndNil(Fx);
end;

function TResBCopyRun.LineOf(const pMarker: string): Integer;
begin
  for var I: Integer:= 0 to High(Src) do
    if Src[I].Contains('// ' + pMarker + ' ') or Src[I].TrimRight.EndsWith('// ' + pMarker) then Exit(I + 1);
  Result:= 0;
end;

function TResBCopyRun.Copies(const pDb: string): Integer;
begin
  var Rows: TTwinRows:= TTwinKit.Sql(Fx, pDb,
    'SELECT lower(f.path) AS p FROM project_copies c JOIN files f ON f.id = c.file_id', SQL_LIMIT_ALL);
  Result:= Rows.Count;
  if (Result = 1) and (Rows.Cell(0, 'p') <> CopyPath) then Result:= -1;
end;

{ TDLV169ResBCopyConfTest }

procedure TDLV169ResBCopyConfTest.SetupFixture;
begin
  FRun.Setup('v169resb-cc', 'copy_conf', 'ProjC.dproj', 'System.Classes.pas', 'FtrDefs.pas');
end;

procedure TDLV169ResBCopyConfTest.TearDownFixture;
begin
  FRun.TearDown;
end;

function TDLV169ResBCopyConfTest.CallAt(const pDb, pMarker, pName: string): string;
begin
  var G: TTwinRows:= TTwinKit.Sql(FRun.Fx, pDb,
    'SELECT COALESCE(s.qualified_name, ''none'') AS q, COALESCE((SELECT s2.qualified_name FROM symbols s2 WHERE s2.id = ce.target_symbol_id), '''') AS t, ' +
    'COALESCE((SELECT lower(f2.path) FROM symbols s2 JOIN files f2 ON f2.id = s2.file_id WHERE s2.id = ce.target_symbol_id), '''') AS tp, ' +
    'COALESCE(ce.confidence, '''') AS c FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'LEFT JOIN call_edges ce ON ce.ref_id = r.id WHERE lower(f.path) LIKE ''%\ftrdefs.pas'' AND r.kind = ''call'' ' +
    'AND r.name_text = ''' + pName + ''' AND r.start_line = ' + IntToStr(FRun.LineOf(pMarker)), SQL_LIMIT_ALL);
  if G.Count < 1 then Exit('refs=0');
  var Edges: Integer:= 0;
  var Tgt: string:= '-';
  var Conf: string:= '-';
  for var R: Integer:= 0 to G.Count - 1 do
    if G.Cell(R, 't') <> '' then
    begin
      Inc(Edges);
      if Tgt <> '-' then Continue;
      Tgt := G.Cell(R, 't') + '@' + (if G.Cell(R, 'tp') = FRun.CopyPath then 'copy' else 'own');
      Conf:= G.Cell(R, 'c');
    end;
  Result:= 'sym=' + G.Cell(0, 'q') + '|edges=' + IntToStr(Edges) + '|t=' + Tgt + '|c=' + Conf;
end;

procedure TDLV169ResBCopyConfTest.CC_P_Controls;
const
  OWN_CERTAIN = 'sym=FtrDefs.TFeature.Create|edges=1|t=FtrDefs.TFeature.Create@own|c=certain';
begin
  Assert.AreEqual(0, FRun.RcOff + FRun.RcAuto, 'index exit codes');
  Assert.AreEqual(0, FRun.Copies(FRun.DbOff), 'I3 no copy with copies off');
  Assert.AreEqual(1, FRun.Copies(FRun.DbAuto), 'I4 one copy (lib\System.Classes.pas) with copies auto');
  Assert.AreEqual(OWN_CERTAIN, CallAt(FRun.DbOff, 'F1', 'Create'), 'P1 library run F1');
  Assert.AreEqual(OWN_CERTAIN, CallAt(FRun.DbOff, 'F2', 'Create'), 'P2 library run F2');
  Assert.AreEqual(OWN_CERTAIN, CallAt(FRun.DbAuto, 'F2', 'Create'), 'P3 copy run F2 (fits the kept twin)');
  Assert.AreEqual('sym=System.Classes.TComponent.COnly|edges=1|t=System.Classes.TComponent.COnly@copy|c=certain',
    CallAt(FRun.DbAuto, 'F3', 'COnly'), 'P4 the copy is live');
end;

procedure TDLV169ResBCopyConfTest.CC_X1_NoFitStaysCertain;
begin
  Assert.AreEqual(CallAt(FRun.DbOff, 'F1', 'Create'), CallAt(FRun.DbAuto, 'F1', 'Create'),
    'X1-X3 copy run F1 answers like the library run (sym TFeature.Create, one certain edge)');
end;

{ TDLV169ResBCondOracleRestTest }

procedure TDLV169ResBCondOracleRestTest.SetupFixture;
begin
  FRun.Setup('v169resb-co', 'cond_oracle_rest', 'ProjR.dproj', 'OLib.pas', 'RMain.pas');
end;

procedure TDLV169ResBCondOracleRestTest.TearDownFixture;
begin
  FRun.TearDown;
end;

function TDLV169ResBCondOracleRestTest.AnswerAt(const pDb, pMarker, pKind, pName: string): string;

  function Where(const pPath: string): string;
  begin
    Result:= if pPath = FRun.CopyPath then 'copy' else if pPath <> '' then TPath.GetFileName(pPath) else '-';
  end;

begin
  var G: TTwinRows:= TTwinKit.Sql(FRun.Fx, pDb,
    'SELECT COALESCE(s.qualified_name, '''') AS q, COALESCE((SELECT lower(f2.path) FROM files f2 WHERE f2.id = s.file_id), '''') AS sp, ' +
    'COALESCE(r.external_target, '''') AS x, COALESCE((SELECT s2.qualified_name FROM symbols s2 WHERE s2.id = ce.target_symbol_id), '''') AS t, ' +
    'COALESCE((SELECT lower(f3.path) FROM symbols s3 JOIN files f3 ON f3.id = s3.file_id WHERE s3.id = ce.target_symbol_id), '''') AS tp ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN call_edges ce ON ce.ref_id = r.id ' +
    'WHERE lower(f.path) LIKE ''%\rmain.pas'' AND r.start_line = ' + IntToStr(FRun.LineOf(pMarker)) +
    ' AND r.kind = ''' + pKind + ''' AND r.name_text = ''' + pName + ''' ORDER BY r.start_col', SQL_LIMIT_ALL);
  if G.Count < 1 then Exit('refs=0');
  if G.Cell(0, 'q') <> '' then Exit('sym:' + G.Cell(0, 'q') + '@' + Where(G.Cell(0, 'sp')));
  if G.Cell(0, 't') <> '' then Exit('edge:' + G.Cell(0, 't') + '@' + Where(G.Cell(0, 'tp')));
  if G.Cell(0, 'x') <> '' then Exit('ext:' + G.Cell(0, 'x'));
  Result:= 'none';
end;

procedure TDLV169ResBCondOracleRestTest.CO_P_Controls;
begin
  Assert.AreEqual(0, FRun.RcOff + FRun.RcAuto, 'index exit codes');
  Assert.AreEqual(0, FRun.Copies(FRun.DbOff), 'I3 no copy with copies off');
  Assert.AreEqual(1, FRun.Copies(FRun.DbAuto), 'I4 one copy (lib\OLib.pas) with copies auto');
  Assert.AreEqual('ext:OLib.TOThing.Size', AnswerAt(FRun.DbOff, 'R1', 'read', 'Size'), 'P1 library run R1');
  Assert.AreEqual('ext:OLib.TOThing.Data', AnswerAt(FRun.DbOff, 'R2', 'read', 'Data'), 'P1 library run R2');
  Assert.AreEqual('ext:OLib.TOThing.Items', AnswerAt(FRun.DbOff, 'R6', 'index-access', '[]'), 'P1 library run R6');
  Assert.AreEqual('sym:OLib.TOThing.OOnly@copy', AnswerAt(FRun.DbAuto, 'R3', 'call', 'OOnly'), 'P2 R3 into the copy');
  Assert.AreEqual('sym:OLib.TOThing.Foo@copy', AnswerAt(FRun.DbAuto, 'R7', 'call', 'Foo'), 'P2 R7 into the copy');
  Assert.AreEqual('sym:OLib.TOThing.Size@copy', AnswerAt(FRun.DbAuto, 'R4', 'member-access', 'Size'), 'P3 R4 D.Size');
  Assert.AreEqual('sym:OLib.TOThing.Data@copy', AnswerAt(FRun.DbAuto, 'R5', 'member-access', 'Data'), 'P3 R5 D.Data');
  Assert.AreEqual('sym:OLib.TOThing.Size@copy', AnswerAt(FRun.DbAuto, 'R9', 'member-access', 'Size'), 'P3 R9 GO.Size');
  Assert.AreEqual('sym:OLib.GOCount@copy', AnswerAt(FRun.DbAuto, 'R8', 'read', 'GOCount'), 'P4 R8 GOCount');
end;

procedure TDLV169ResBCondOracleRestTest.CO_X1_BareInheritedReads;
begin
  Assert.AreEqual('sym:OLib.TOThing.Size@copy', AnswerAt(FRun.DbAuto, 'R1', 'read', 'Size'), 'X1 bare Size');
  Assert.AreEqual('sym:OLib.TOThing.Data@copy', AnswerAt(FRun.DbAuto, 'R2', 'read', 'Data'), 'X2 bare Data');
end;

procedure TDLV169ResBCondOracleRestTest.CO_X3_DefaultPropertyAndNoLibraryName;
begin
  var R6: string:= AnswerAt(FRun.DbAuto, 'R6', 'index-access', '[]');
  Assert.IsTrue((R6 = 'sym:OLib.TOThing.Items@copy') or (R6 = 'edge:OLib.TOThing.Items@copy'), 'X3 D[0] got ' + R6);
  var Ext: TTwinRows:= TTwinKit.Sql(FRun.Fx, FRun.DbAuto,
    'SELECT r.start_line AS ln, r.external_target AS x FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE lower(f.path) LIKE ''%\rmain.pas'' AND r.external_target LIKE ''OLib.%''', SQL_LIMIT_ALL);
  Assert.AreEqual(0, Ext.Count, 'X4 RMain refs naming OLib in external_target');
end;

{ TDLV169ResBCopyPtrTest }

procedure TDLV169ResBCopyPtrTest.SetupFixture;
begin
  FRun.Setup('v169resb-cp', 'copy_ptr', 'ProjQ.dproj', 'System.Classes.pas', 'PMain.pas');
end;

procedure TDLV169ResBCopyPtrTest.TearDownFixture;
begin
  FRun.TearDown;
end;

function TDLV169ResBCopyPtrTest.FactAt(const pDb, pMarker, pKind, pName, pTable: string): string;
begin
  var G: TTwinRows:= TTwinKit.Sql(FRun.Fx, pDb,
    'SELECT COALESCE(t.type_qname, '''') AS tq, COALESCE(t.type_symbol_id, 0) AS tid, ' +
    'COALESCE((SELECT s.qualified_name FROM symbols s WHERE s.id = t.type_symbol_id), '''') AS tsq ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN ' + pTable + ' t ON t.ref_id = r.id ' +
    'WHERE lower(f.path) LIKE ''%\pmain.pas'' AND r.start_line = ' + IntToStr(FRun.LineOf(pMarker)) +
    ' AND r.kind = ''' + pKind + ''' AND r.name_text = ''' + pName + ''' ORDER BY r.start_col', SQL_LIMIT_ALL);
  if G.Count < 1 then Exit('refs=0');
  if (G.Cell(0, 'tq') = '') and (G.Cell(0, 'tid') = '0') then Exit('none');
  Result:= G.Cell(0, 'tq') + '#' + (if G.Cell(0, 'tid') = '0' then '-' else if G.Cell(0, 'tsq') = GENERIC_POINTER then 'gen' else 'sym');
end;

function IsGenericPointer(const pFact: string): Boolean;
begin
  Result:= pFact.EndsWith('#gen') or pFact.StartsWith(GENERIC_POINTER + '#');
end;

procedure TDLV169ResBCopyPtrTest.CP_P_Controls;
begin
  Assert.AreEqual(0, FRun.RcOff + FRun.RcAuto, 'index exit codes');
  Assert.AreEqual(0, FRun.Copies(FRun.DbOff), 'I3 no copy with copies off');
  Assert.AreEqual(1, FRun.Copies(FRun.DbAuto), 'I4 one copy (lib\System.Classes.pas) with copies auto');
  var POnly: TTwinRows:= TTwinKit.Sql(FRun.Fx, FRun.DbAuto,
    'SELECT s.qualified_name AS q FROM refs r JOIN files f ON f.id = r.file_id JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE lower(f.path) LIKE ''%\pmain.pas'' AND r.kind = ''call'' AND r.name_text = ''POnly'' AND r.start_line = ' +
    IntToStr(FRun.LineOf('P3')), SQL_LIMIT_ALL);
  Assert.IsTrue((POnly.Count = 1) and (POnly.Cell(0, 'q') = 'System.Classes.TList.POnly'), 'P2 the copy is live');
  Assert.IsTrue(IsGenericPointer(FactAt(FRun.DbOff, 'P5', 'read', 'G', 'ref_types')), 'P3 Pointer<Integer> library run');
  Assert.IsTrue(IsGenericPointer(FactAt(FRun.DbAuto, 'P5', 'read', 'G', 'ref_types')), 'P3 Pointer<Integer> copy run');
  var N: string:= FactAt(FRun.DbAuto, 'P4', 'write', 'N', 'ref_types');
  Assert.IsFalse(N.EndsWith('#sym') or N.EndsWith('#gen'), 'P4 N: Integer got ' + N);
end;

procedure TDLV169ResBCopyPtrTest.CP_X_BuiltinPointer;
begin
  Assert.IsFalse(IsGenericPointer(FactAt(FRun.DbOff, 'P1', 'read', 'L', 'ref_subscript_types')), 'P1 library run L[0]');
  Assert.IsFalse(IsGenericPointer(FactAt(FRun.DbAuto, 'P1', 'read', 'L', 'ref_subscript_types')), 'X1 copy run L[0]');
  Assert.IsFalse(IsGenericPointer(FactAt(FRun.DbAuto, 'P2', 'member-access', 'Items', 'ref_subscript_types')), 'X2 Items subscript');
  Assert.IsFalse(IsGenericPointer(FactAt(FRun.DbAuto, 'P2', 'member-access', 'Items', 'ref_types')), 'X2 Items type');
  for var Db: string in [FRun.DbOff, FRun.DbAuto] do
  begin
    Assert.IsFalse(IsGenericPointer(FactAt(Db, 'P1', 'write', 'P', 'ref_types')), 'X3 P: Pointer in ' + Db);
    Assert.IsFalse(IsGenericPointer(FactAt(Db, 'P2', 'write', 'Result', 'ref_types')), 'X4 Result in ' + Db);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ResBCopyConfTest);
  TDUnitX.RegisterTestFixture(TDLV169ResBCondOracleRestTest);
  TDUnitX.RegisterTestFixture(TDLV169ResBCopyPtrTest);

end.
