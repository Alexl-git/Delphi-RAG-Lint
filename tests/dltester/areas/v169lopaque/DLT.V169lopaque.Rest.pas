unit DLT.V169lopaque.Rest;

/// <summary>1.69 lane L-OPAQUE-REST: the resolver half of the L-OPAQUE contract rest
/// (tests\fixtures\v169\l_opaque, the EXT169-PREP runner run_v169_EXT_L_OPAQUE.ps1), read back from a
/// fresh folder index (lib indexed as the library, proj with --library-db; engine in-process).</summary>
/// <remarks>(a1) a PARENLESS project function / method initialises an inline var or names a for-in
/// collection (TCallResolver.DecideInlineInitType, the parenless-read candidate set); (b) a nested
/// routine's bare / Self. call reaches the ENCLOSING method's class (TCallResolver.TypeReceiverCore, kind 1).
/// Library / helper results (X2, X4, X5, X6, X12) are lane E-RENAME-RESIDUE's and are not asserted here.
/// P* = positive controls green before the lane, X* = the contract (RED before the lane). Category v169lopaque.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Parenless project-function initialisers and nested-routine calls to enclosing-class methods.</summary>
  [TestFixture]
  [Category('v169lopaque')]
  TDLV169LOpaqueRestTest = class
  strict private
    FFx: TC4Fx;
    FRcLib: Integer;
    FRcProj: Integer;
    FRefs: TTwinRows;
    FSrc: TArray<string>;
    function Row(const pMarker, pKind, pName: string): Integer;
    function BoundCall(const pMarker, pName, pWant: string): string;
  public
    /// <summary>Indexes the library then the project once and reads the call/read refs of OpqB.pas.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Instrument: both indexes ran and the refs read back (at least 60).</summary>
    [Test] procedure LO_I1_Indexed;
    /// <summary>P3: `var H := MakeFoo();` (with parens) -- H typed OpqB.TFoo, H.Bar bound.</summary>
    [Test] procedure LO_P3_ParenCallInit;
    /// <summary>P6: `for G2 in FooList do` (G2 declared) -- G2.Bar bound.</summary>
    [Test] procedure LO_P6_DeclaredForIn;
    /// <summary>P7: the method itself calls `Tick(0)` -- bound with a call edge.</summary>
    [Test] procedure LO_P7_MethodBareCall;
    /// <summary>P8: nested Inner writes FCount of the enclosing class -- bound.</summary>
    [Test] procedure LO_P8_NestedField;
    /// <summary>X1: `var F := MakeFoo;` (parenless) -- F typed OpqB.TFoo and F.Bar bound.</summary>
    [Test] procedure LO_X1_ParenlessInit;
    /// <summary>X7: `for var G in FooList do` (parenless function result) -- G.Bar bound.</summary>
    [Test] procedure LO_X7_ParenlessForInElement;
    /// <summary>X8: the for-in collection FooList (parenless function) is bound to OpqB.FooList, inline and declared.</summary>
    [Test] procedure LO_X8_ParenlessForInCollection;
    /// <summary>X9: nested Inner calls `Tick(1)` of the enclosing class -- bound with a call edge.</summary>
    [Test] procedure LO_X9_NestedBareCall;
    /// <summary>X10: nested-nested Deeper calls `Tick(3)` -- bound with a call edge.</summary>
    [Test] procedure LO_X10_NestedNestedBareCall;
    /// <summary>X11: nested Inner calls `Self.Tick(2)` -- bound with a call edge.</summary>
    [Test] procedure LO_X11_NestedSelfCall;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  SQL_LIMIT_ALL = '0';
  MIN_REFS = 60;
  K_CALL = 'call';
  K_READ = 'read';
  T_FOO = 'OpqB.TFoo';
  T_FOO_BAR = 'OpqB.TFoo.Bar';
  T_TICK = 'OpqB.TWork.Tick';

{ The 1-based line of the first source line containing pText (the fixture is shared with the PREP runner, so it carries no markers); 0 when none. }
function SrcLine(const pLines: TArray<string>; const pText: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pText) then
      Exit(I + 1);
end;

{ TDLV169LOpaqueRestTest }

procedure TDLV169LOpaqueRestTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169lopaque');
  FFx.CopyFixture('tests\fixtures\v169\l_opaque');
  FSrc:= TFile.ReadAllLines(FFx.P('proj\OpqB.pas'));
  FRcLib:= TTwinKit.Eng(FFx, ['index', FFx.P('lib'), '--db', FFx.P('lib.sqlite'), '--library-db', 'none']).ExitCode;
  FRcProj:= TTwinKit.Eng(FFx, ['index', FFx.P('proj'), '--db', FFx.Db, '--library-db', FFx.P('lib.sqlite')]).ExitCode;
  FRefs:= TTwinKit.Sql(FFx, FFx.Db,
    'SELECT r.start_line AS l, r.kind AS k, r.name_text AS n, COALESCE(s.qualified_name, '''') AS tgt, ' +
    'COALESCE(t.type_qname, '''') AS ty, COALESCE(ce.confidence, '''') AS conf ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'LEFT JOIN ref_types t ON t.ref_id = r.id LEFT JOIN call_edges ce ON ce.ref_id = r.id ' +
    'WHERE f.path LIKE ''%OpqB.pas'' AND r.kind IN (''call'', ''read'', ''write'')', SQL_LIMIT_ALL);
end;

procedure TDLV169LOpaqueRestTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ The single row of kind pKind and name pName on the line holding pMarker; -1 when there is not exactly one. }
function TDLV169LOpaqueRestTest.Row(const pMarker, pKind, pName: string): Integer;
begin
  var R:= FRefs.Idx(['l', IntToStr(SrcLine(FSrc, pMarker)), 'k', pKind, 'n', pName]);
  Result:= if Length(R) = 1 then R[0] else -1;
end;

{ '' when the call pName on the marker line names pWant with a call edge; else what was found. }
function TDLV169LOpaqueRestTest.BoundCall(const pMarker, pName, pWant: string): string;
begin
  Result:= '';
  var R:= Row(pMarker, K_CALL, pName);
  if R < 0 then Exit('no single call ' + pName + ' at "' + pMarker + '"');
  if (FRefs.Cell(R, 'tgt') <> pWant) or (FRefs.Cell(R, 'conf') = '') then
    Result:= pName + ' at "' + pMarker + '": tgt=''' + FRefs.Cell(R, 'tgt') + ''' edge=''' + FRefs.Cell(R, 'conf') + '''';
end;

procedure TDLV169LOpaqueRestTest.LO_I1_Indexed;
begin
  Assert.AreEqual(0, FRcLib, 'library index exit code');
  Assert.AreEqual(0, FRcProj, 'project index exit code');
  Assert.IsTrue(FRefs.Count >= MIN_REFS, 'refs read back: ' + IntToStr(FRefs.Count));
end;

procedure TDLV169LOpaqueRestTest.LO_P3_ParenCallInit;
begin
  var Why:= BoundCall('H.Bar;', 'Bar', T_FOO_BAR);
  var V:= Row('H.Bar;', K_READ, 'H');
  if (V < 0) or (FRefs.Cell(V, 'ty') <> T_FOO) then Why:= Why + ' H not typed ' + T_FOO;
  Assert.IsTrue(Why = '', Why);
end;

procedure TDLV169LOpaqueRestTest.LO_P6_DeclaredForIn;
begin
  var Why:= BoundCall('G2.Bar;', 'Bar', T_FOO_BAR);
  Assert.IsTrue(Why = '', Why);
end;

procedure TDLV169LOpaqueRestTest.LO_P7_MethodBareCall;
begin
  var Why:= BoundCall('Tick(0);', 'Tick', T_TICK);
  Assert.IsTrue(Why = '', Why);
end;

procedure TDLV169LOpaqueRestTest.LO_P8_NestedField;
begin
  var R:= FRefs.Idx(['l', IntToStr(SrcLine(FSrc, 'FCount := FCount + 1;')), 'k', 'write', 'n', 'FCount']);
  Assert.IsTrue((Length(R) = 1) and (FRefs.Cell(R[0], 'tgt') = 'OpqB.TWork.FCount'), 'FCount write not bound');
end;

procedure TDLV169LOpaqueRestTest.LO_X1_ParenlessInit;
begin
  var Why:= BoundCall('F.Bar;', 'Bar', T_FOO_BAR);
  var V:= Row('F.Bar;', K_READ, 'F');
  if (V < 0) or (FRefs.Cell(V, 'ty') <> T_FOO) then Why:= Why + ' F not typed ' + T_FOO;
  Assert.IsTrue(Why = '', Why);
end;

procedure TDLV169LOpaqueRestTest.LO_X7_ParenlessForInElement;
begin
  var Why:= BoundCall('G.Bar;', 'Bar', T_FOO_BAR);
  Assert.IsTrue(Why = '', Why);
end;

procedure TDLV169LOpaqueRestTest.LO_X8_ParenlessForInCollection;
begin
  var Why:= '';
  for var Marker in ['for var G in FooList do', 'for G2 in FooList do'] do
  begin
    var R:= Row(Marker, K_READ, 'FooList');
    if (R < 0) or (FRefs.Cell(R, 'tgt') <> 'OpqB.FooList') then Why:= Why + 'FooList unbound at "' + Marker + '"; ';
  end;
  Assert.IsTrue(Why = '', Why);
end;

procedure TDLV169LOpaqueRestTest.LO_X9_NestedBareCall;
begin
  var Why:= BoundCall('Tick(1);', 'Tick', T_TICK);
  Assert.IsTrue(Why = '', Why);
end;

procedure TDLV169LOpaqueRestTest.LO_X10_NestedNestedBareCall;
begin
  var Why:= BoundCall('Tick(3);', 'Tick', T_TICK);
  Assert.IsTrue(Why = '', Why);
end;

procedure TDLV169LOpaqueRestTest.LO_X11_NestedSelfCall;
begin
  var Why:= BoundCall('Self.Tick(2);', 'Tick', T_TICK);
  Assert.IsTrue(Why = '', Why);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169LOpaqueRestTest);

end.
