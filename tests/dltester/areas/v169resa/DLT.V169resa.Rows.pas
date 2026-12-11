unit DLT.V169resa.Rows;

/// <summary>1.69 EXT169-RES-A, index route: twins of the EXT169-PREP runners for the RES-A typing rows, read back
/// from a fresh folder index of the prep fixtures (engine in-process).</summary>
/// <remarks>Restates run_v169_EXT_FACTS_REF_3.ps1 and run_v169_EXT_HARDCAST_TYPE.ps1 (branch lane/v169-ext-prep; those
/// runners stay there, no PowerShell test is added here). P* = positive controls green on 1.68.3, X* = the contract
/// (CONTRACT.txt rows FACTS-REF-3 and HARDCAST-TYPE), RED on 1.68.3. Category v169resa.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>FACTS-REF-3: an inline var initialised from a member chain (`var LB := pBox.B`, `var LA := pBox.GetA`)
  /// takes the member's declared type, so a same-named member (TAlpha.Size / TBeta.Size) binds the right one.</summary>
  [TestFixture]
  [Category('v169resa')]
  TDLV169ResAFactsRef3Test = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FRefs: TTwinRows;
    function SizeSym(pLine: Integer): string;
    function ReadTypes(pLine: Integer; const pName: string): string;
  public
    /// <summary>Indexes tests\fixtures\v169\facts_ref_3 once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Instrument: six Size refs in UseSame read back.</summary>
    [Test] procedure FR_I1_Indexed;
    /// <summary>P1-P5: pBox.A.Size, pBox.GetA.Size, LN.Size (var LN := TBeta.Create), with pBox.B Size; LN read typed inline.</summary>
    [Test] procedure FR_P_Controls;
    /// <summary>X1 / X3: var LB := pBox.B -- LB.Size binds TBeta.Size, the LB read carries ref_types FrSame.TBeta/inline.</summary>
    [Test] procedure FR_X1_FieldChain;
    /// <summary>X2 / X4: var LA := pBox.GetA -- LA.Size binds TAlpha.Size, the LA read carries ref_types FrSame.TAlpha/inline.</summary>
    [Test] procedure FR_X2_ParenlessMethodChain;
  end;

  /// <summary>HARDCAST-TYPE: a hard cast T(x) to a unit-level or imported project type binds refs.symbol_id to the type
  /// (identity only: no call_edges row), as the routine-local cast does since 1.68.</summary>
  [TestFixture]
  [Category('v169resa')]
  TDLV169ResAHardcastTest = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FRefs: TTwinRows;
    function Show(pLine: Integer; const pName: string): string;
    function Cell(pLine: Integer; const pName, pCol: string): string;
  public
    /// <summary>Indexes tests\fixtures\v169\hardcast_type once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Instrument: the five cast refs on lines 28-32 read back.</summary>
    [Test] procedure HC_I1_Indexed;
    /// <summary>P1-P4: ref_types cast rows for TShape@28 / TOther@31, the routine-local TLocal@32 bound, no call_edges row.</summary>
    [Test] procedure HC_P_Controls;
    /// <summary>X1 / X2: TShape@28 and TShape@29 (unit-level class) bind uHc.TShape.</summary>
    [Test] procedure HC_X1_UnitLevelClass;
    /// <summary>X3: PInt@30 (unit-level pointer type) binds uHc.PInt.</summary>
    [Test] procedure HC_X3_PointerType;
    /// <summary>X4: TOther@31 (a used unit's class) binds uHcTypes.TOther.</summary>
    [Test] procedure HC_X4_ImportedType;
  end;

  /// <summary>W2-5 (type-not-indexed part): a hard cast to a LIBRARY type `TLibCast(x)` carries a ref_types row via
  /// cast naming the library type, as a cast to a project type does.</summary>
  [TestFixture]
  [Category('v169resa')]
  TDLV169ResAW25Test = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FRefs: TTwinRows;
    function CastAt(pLine: Integer): string;
  public
    /// <summary>Indexes tests\fixtures\v169\w2_5\lib as the library and \proj against it, once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Instrument: four cast call refs in CastAll; P1 / P2: TOwnCast casts typed CwUse.TOwnCast.</summary>
    [Test] procedure W25_P_Controls;
    /// <summary>X1 / X2: TLibCast(pLib) and TLibCast(pH.Lib) typed LibCast.TLibCast via cast.</summary>
    [Test] procedure W25_X_LibraryCast;
  end;

  /// <summary>PROCVAR-TYPES: the call of a procedural variable (`GHook();`, `GHook;`, `FHook();`, `FHook;`, declared
  /// `: TProc`) binds the variable and carries its ref_types row, like the Assigned(GHook) read beside it.</summary>
  [TestFixture]
  [Category('v169resa')]
  TDLV169ResAProcVarTest = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FRefs: TTwinRows;
    FSrc: TArray<string>;
    function Got(const pMarker, pKind, pName: string): string;
  public
    /// <summary>Indexes tests\fixtures\v169\procvar_types once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Instrument + P1 / P2: six GHook / FHook read and call refs; the Assigned reads bound and typed.</summary>
    [Test] procedure PV_P_Controls;
    /// <summary>X1-X3: GHook(); and GHook; bound to uPvHook.GHook, ref_types TProc via decl.</summary>
    [Test] procedure PV_X1_GlobalCalls;
    /// <summary>X4 / X5: FHook(); and FHook; bound to uPvHook.TPvHost.FHook, ref_types TProc via member.</summary>
    [Test] procedure PV_X4_FieldCalls;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  SQL_LIMIT_ALL = '0';
  FR_SIZE_REFS = 6;
  HC_CAST_REFS = 5;
  FR_LN_READ = 38;
  FR_LB_READ = 42;
  FR_LA_READ = 44;
  W25_CAST_REFS = 4;
  FR_A_SIZE = 36;      // fixture line numbers (FrSame.pas / uHc.pas / CwUse.pas), as the prep runners pin them
  FR_GETA_SIZE = 37;
  FR_LN_SIZE = 39;
  FR_WITH_SIZE = 41;
  FR_LB_SIZE = 43;
  FR_LA_SIZE = 45;
  HC_SHAPE_A = 28;
  HC_SHAPE_B = 29;
  HC_PINT = 30;
  HC_OTHER = 31;
  HC_LOCAL = 32;
  W25_OWN_A = 27;
  W25_OWN_B = 28;
  W25_LIB_A = 29;
  W25_LIB_B = 30;
  PV_REFS = 6;

function IndexFolder(pFx: TC4Fx): Integer;
begin
  Result:= TTwinKit.Eng(pFx, ['index', pFx.Work, '--db', pFx.Db, '--library-db', 'none']).ExitCode;
end;

{ TDLV169ResAFactsRef3Test }

procedure TDLV169ResAFactsRef3Test.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169resa-fr3');
  FFx.CopyFixture('tests\fixtures\v169\facts_ref_3');
  FRc:= IndexFolder(FFx);
  FRefs:= TTwinKit.Sql(FFx, FFx.Db,
    'SELECT r.start_line AS l, r.kind AS k, r.name_text AS n, COALESCE(s.qualified_name, '''') AS sym, ' +
    'COALESCE((SELECT t.type_qname || ''/'' || t.via FROM ref_types t WHERE t.ref_id = r.id), '''') AS rt ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE f.path LIKE ''%FrSame.pas'' AND r.start_line BETWEEN 36 AND 45', SQL_LIMIT_ALL);
end;

procedure TDLV169ResAFactsRef3Test.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV169ResAFactsRef3Test.SizeSym(pLine: Integer): string;
begin
  var Rows:= FRefs.Idx(['l', IntToStr(pLine), 'n', 'Size']);
  Result:= if Length(Rows) = 1 then FRefs.Cell(Rows[0], 'sym') else '<' + IntToStr(Length(Rows)) + ' rows>';
end;

function TDLV169ResAFactsRef3Test.ReadTypes(pLine: Integer; const pName: string): string;
begin
  var Rows:= FRefs.Idx(['l', IntToStr(pLine), 'n', pName, 'k', 'read']);
  Result:= if Length(Rows) = 1 then FRefs.Cell(Rows[0], 'rt') else '<' + IntToStr(Length(Rows)) + ' rows>';
end;

procedure TDLV169ResAFactsRef3Test.FR_I1_Indexed;
begin
  Assert.AreEqual(0, FRc, 'index exit code');
  Assert.AreEqual(FR_SIZE_REFS, FRefs.CountWhere(['n', 'Size']), 'Size refs read back');
end;

procedure TDLV169ResAFactsRef3Test.FR_P_Controls;
begin
  Assert.AreEqual('FrSame.TAlpha.Size', SizeSym(FR_A_SIZE), 'P1 pBox.A.Size');
  Assert.AreEqual('FrSame.TAlpha.Size', SizeSym(FR_GETA_SIZE), 'P2 pBox.GetA.Size');
  Assert.AreEqual('FrSame.TBeta.Size', SizeSym(FR_LN_SIZE), 'P3 LN.Size');
  Assert.AreEqual('FrSame.TBeta.Size', SizeSym(FR_WITH_SIZE), 'P4 with pBox.B Size');
  Assert.AreEqual('FrSame.TBeta/inline', ReadTypes(FR_LN_READ + 1, 'LN'), 'P5 LN read ref_types');
end;

procedure TDLV169ResAFactsRef3Test.FR_X1_FieldChain;
begin
  Assert.AreEqual('FrSame.TBeta.Size', SizeSym(FR_LB_SIZE), 'X1 LB.Size');
  Assert.AreEqual('FrSame.TBeta/inline', ReadTypes(FR_LB_READ + 1, 'LB'), 'X3 LB read ref_types');
end;

procedure TDLV169ResAFactsRef3Test.FR_X2_ParenlessMethodChain;
begin
  Assert.AreEqual('FrSame.TAlpha.Size', SizeSym(FR_LA_SIZE), 'X2 LA.Size');
  Assert.AreEqual('FrSame.TAlpha/inline', ReadTypes(FR_LA_READ + 1, 'LA'), 'X4 LA read ref_types');
end;

{ TDLV169ResAHardcastTest }

procedure TDLV169ResAHardcastTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169resa-hc');
  FFx.CopyFixture('tests\fixtures\v169\hardcast_type');
  FRc:= IndexFolder(FFx);
  FRefs:= TTwinKit.Sql(FFx, FFx.Db,
    'SELECT r.start_line AS l, r.name_text AS n, COALESCE(s.qualified_name, '''') AS tgt, ' +
    '(SELECT COUNT(*) FROM call_edges ce WHERE ce.ref_id = r.id) AS edges, ' +
    'COALESCE((SELECT t.type_qname FROM ref_types t WHERE t.ref_id = r.id AND t.via = ''cast''), '''') AS cast ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE f.path LIKE ''%uHc.pas'' AND r.kind = ''call'' AND r.start_line BETWEEN 28 AND 32 ' +
    'AND r.name_text IN (''TShape'', ''PInt'', ''TOther'', ''TLocal'')', SQL_LIMIT_ALL);
end;

procedure TDLV169ResAHardcastTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV169ResAHardcastTest.Cell(pLine: Integer; const pName, pCol: string): string;
begin
  var Rows:= FRefs.Idx(['l', IntToStr(pLine), 'n', pName]);
  Result:= if Length(Rows) = 1 then FRefs.Cell(Rows[0], pCol) else '<' + IntToStr(Length(Rows)) + ' rows>';
end;

function TDLV169ResAHardcastTest.Show(pLine: Integer; const pName: string): string;
begin
  Result:= pName + '@' + IntToStr(pLine) + ' tgt=''' + Cell(pLine, pName, 'tgt') + ''' cast=''' + Cell(pLine, pName, 'cast') +
    ''' edges=' + Cell(pLine, pName, 'edges');
end;

procedure TDLV169ResAHardcastTest.HC_I1_Indexed;
begin
  Assert.AreEqual(0, FRc, 'index exit code');
  Assert.AreEqual(HC_CAST_REFS, FRefs.Count, 'cast refs on lines 28-32');
end;

procedure TDLV169ResAHardcastTest.HC_P_Controls;
begin
  Assert.AreEqual('uHc.TShape', Cell(HC_SHAPE_A, 'TShape', 'cast'), 'P1 ' + Show(HC_SHAPE_A, 'TShape'));
  Assert.AreEqual('uHcTypes.TOther', Cell(HC_OTHER, 'TOther', 'cast'), 'P2 ' + Show(HC_OTHER, 'TOther'));
  Assert.AreEqual('uHc.Use.TLocal', Cell(HC_LOCAL, 'TLocal', 'tgt'), 'P3 ' + Show(HC_LOCAL, 'TLocal'));
  Assert.AreEqual(0, FRefs.CountWhere(['edges', '1']), 'P4 no call_edges row for a cast ref');
end;

procedure TDLV169ResAHardcastTest.HC_X1_UnitLevelClass;
begin
  Assert.AreEqual('uHc.TShape', Cell(HC_SHAPE_A, 'TShape', 'tgt'), 'X1 ' + Show(HC_SHAPE_A, 'TShape'));
  Assert.AreEqual('uHc.TShape', Cell(HC_SHAPE_B, 'TShape', 'tgt'), 'X2 ' + Show(HC_SHAPE_B, 'TShape'));
end;

procedure TDLV169ResAHardcastTest.HC_X3_PointerType;
begin
  Assert.AreEqual('uHc.PInt', Cell(HC_PINT, 'PInt', 'tgt'), 'X3 ' + Show(HC_PINT, 'PInt'));
end;

procedure TDLV169ResAHardcastTest.HC_X4_ImportedType;
begin
  Assert.AreEqual('uHcTypes.TOther', Cell(HC_OTHER, 'TOther', 'tgt'), 'X4 ' + Show(HC_OTHER, 'TOther'));
end;

{ TDLV169ResAW25Test }

procedure TDLV169ResAW25Test.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169resa-w25');
  FFx.CopyFixture('tests\fixtures\v169\w2_5');
  var Lib:= FFx.P('lib.sqlite');
  FRc:= TTwinKit.Eng(FFx, ['index', FFx.P('lib'), '--db', Lib, '--library-db', 'none']).ExitCode;
  FRc:= FRc + TTwinKit.Eng(FFx, ['index', FFx.P('proj'), '--db', FFx.Db, '--library-db', Lib]).ExitCode;
  FRefs:= TTwinKit.Sql(FFx, FFx.Db,
    'SELECT r.start_line AS l, COALESCE((SELECT t.type_qname FROM ref_types t WHERE t.ref_id = r.id AND t.via = ''cast''), '''') AS cast ' +
    'FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%CwUse.pas'' AND r.kind = ''call'' AND r.start_line BETWEEN 27 AND 30',
    SQL_LIMIT_ALL);
end;

procedure TDLV169ResAW25Test.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV169ResAW25Test.CastAt(pLine: Integer): string;
begin
  var Rows:= FRefs.Idx(['l', IntToStr(pLine)]);
  Result:= if Length(Rows) = 1 then FRefs.Cell(Rows[0], 'cast') else '<' + IntToStr(Length(Rows)) + ' rows>';
end;

procedure TDLV169ResAW25Test.W25_P_Controls;
begin
  Assert.AreEqual(0, FRc, 'index exit codes');
  Assert.AreEqual(W25_CAST_REFS, FRefs.Count, 'cast call refs in CastAll');
  Assert.AreEqual('CwUse.TOwnCast', CastAt(W25_OWN_A), 'P1 TOwnCast(pOwn)');
  Assert.AreEqual('CwUse.TOwnCast', CastAt(W25_OWN_B), 'P2 TOwnCast(pH.Own)');
end;

procedure TDLV169ResAW25Test.W25_X_LibraryCast;
begin
  Assert.AreEqual('LibCast.TLibCast', CastAt(W25_LIB_A), 'X1 TLibCast(pLib)');
  Assert.AreEqual('LibCast.TLibCast', CastAt(W25_LIB_B), 'X2 TLibCast(pH.Lib)');
end;

{ TDLV169ResAProcVarTest }

procedure TDLV169ResAProcVarTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169resa-pv');
  FFx.CopyFixture('tests\fixtures\v169\procvar_types');
  FSrc:= TFile.ReadAllLines(FFx.P('uPvHook.pas'));
  FRc:= IndexFolder(FFx);
  FRefs:= TTwinKit.Sql(FFx, FFx.Db,
    'SELECT r.kind AS k, r.name_text AS n, r.start_line AS l, COALESCE(s.qualified_name, '''') AS q, ' +
    'COALESCE(t.type_qname, '''') AS t, COALESCE(t.via, '''') AS via FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'LEFT JOIN ref_types t ON t.ref_id = r.id WHERE r.name_text IN (''GHook'', ''FHook'') AND r.kind IN (''read'', ''call'')',
    SQL_LIMIT_ALL);
end;

procedure TDLV169ResAProcVarTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ 'q|t|via' of the one pKind ref named pName on the marker line; '<n rows>' otherwise. }
function TDLV169ResAProcVarTest.Got(const pMarker, pKind, pName: string): string;
begin
  var Rows:= FRefs.Idx(['l', IntToStr(TTwinKit.LineOf(FSrc, pMarker)), 'k', pKind, 'n', pName]);
  Result:= if Length(Rows) = 1 then FRefs.Cell(Rows[0], 'q') + '|' + FRefs.Cell(Rows[0], 't') + '|' + FRefs.Cell(Rows[0], 'via')
    else '<' + IntToStr(Length(Rows)) + ' rows>';
end;

procedure TDLV169ResAProcVarTest.PV_P_Controls;
begin
  Assert.AreEqual(0, FRc, 'index exit code');
  Assert.AreEqual(PV_REFS, FRefs.Count, 'GHook / FHook read + call refs');
  Assert.AreEqual('uPvHook.GHook|TProc|decl', Got('pv-global-assigned', 'read', 'GHook'), 'P1 Assigned(GHook)');
  Assert.AreEqual('uPvHook.TPvHost.FHook|TProc|member', Got('pv-field-assigned', 'read', 'FHook'), 'P2 Assigned(FHook)');
end;

procedure TDLV169ResAProcVarTest.PV_X1_GlobalCalls;
begin
  Assert.AreEqual('uPvHook.GHook|TProc|decl', Got('pv-global-call-parens', 'call', 'GHook'), 'X1 / X2 GHook();');
  Assert.AreEqual('uPvHook.GHook|TProc|decl', Got('pv-global-call-bare', 'call', 'GHook'), 'X3 GHook;');
end;

procedure TDLV169ResAProcVarTest.PV_X4_FieldCalls;
begin
  Assert.AreEqual('uPvHook.TPvHost.FHook|TProc|member', Got('pv-field-call-parens', 'call', 'FHook'), 'X4 FHook();');
  Assert.AreEqual('uPvHook.TPvHost.FHook|TProc|member', Got('pv-field-call-bare', 'call', 'FHook'), 'X5 FHook;');
end;

initialization  TDUnitX.RegisterTestFixture(TDLV169ResAFactsRef3Test);
  TDUnitX.RegisterTestFixture(TDLV169ResAHardcastTest);
  TDUnitX.RegisterTestFixture(TDLV169ResAW25Test);
  TDUnitX.RegisterTestFixture(TDLV169ResAProcVarTest);

end.