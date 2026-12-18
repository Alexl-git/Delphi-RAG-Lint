unit DLT.V170fixr1.Bind;

/// <summary>1.70 lane FIXR1, item R1 of the 1.70 acceptance report: a cast or call whose name matches a class's
/// forward declaration AND its full declaration (System.TObject) binds the full declaration, its member calls keep
/// their edges, and a cast through a uses entry the index could not resolve (`uses Classes` with two `*.Classes`
/// units) binds the type of the unit that entry names.</summary>
/// <remarks>Fixture tests\fixtures\v170\fixr1, copied to a scratch folder; in-process engine, no library.
/// P* = controls green before the lane (the 1.70 K2 / K3 corrections must stay), X* = the contract (RED before the
/// lane). Category v170fixr1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>R1: bindings of casts and calls in the fixr1 fixture.</summary>
  [TestFixture]
  [Category('v170fixr1')]
  TDLV170Fixr1Test = class
  strict private
    FFx: TC4Fx;
    FRows: TTwinRows;
    function CallOf(const pUnit, pName: string; pLine: Integer): string;
  public
    /// <summary>Indexes fixr1 and reads every call ref with its bound symbol and call edge.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1: LongWord(..) / PWideChar(..) in a unit that does not use AdUnit stay unbound (1.70 K2).</summary>
    [Test] procedure R1_P1_UnusedAliasStaysUnbound;
    /// <summary>P2: the same casts in a unit that uses AdUnit bind AdUnit's types.</summary>
    [Test] procedure R1_P2_UsedAliasBinds;
    /// <summary>P3: TComp(..) in a unit with no uses entry naming its unit stays unbound (1.70 K3).</summary>
    [Test] procedure R1_P3_UnseenCastStaysUnbound;
    /// <summary>X1: TObject(P) binds System.TObject's full declaration, not nothing.</summary>
    [Test] procedure R1_X1_ForwardCastBinds;
    /// <summary>X2: TObject(P).Free and Obj.Free (Obj: TObject) have their edge to System.TObject.Free.</summary>
    [Test] procedure R1_X2_FreeEdges;
    /// <summary>X3: Ctx.GetType(Obj.ClassType) picks the TClass overload of the pair, certain.</summary>
    [Test] procedure R1_X3_OverloadChoice;
    /// <summary>X4: TComp(P) under `uses Classes` (left unresolved: two *.Classes units) binds Rtl.Classes.TComp.</summary>
    [Test] procedure R1_X4_UnresolvedUsesCast;
  end;

implementation

uses
  System.SysUtils;

const
  FIXTURE_DIR = 'tests\fixtures\v170\fixr1';
  NO_LIBRARY  = 'none';
  NO_ROW      = '(no row)';
  LINE_CAST   = 16;  { Caster: TObject(P).Free }
  LINE_FREE   = 17;  { Caster: Obj.Free }
  LINE_GETTYP = 18;  { Caster: Ctx.GetType(Obj.ClassType) }
  LINE_NOAD_W = 14;  { NoAd: LongWord(P) }
  LINE_NOAD_P = 15;  { NoAd: PWideChar(P) }
  LINE_AD_W   = 17;  { WithAd: LongWord(P) }
  LINE_AD_P   = 18;  { WithAd: PWideChar(P) }
  LINE_USECLS = 14;  { UseCls: TComp(P).Hello }
  LINE_NOCLS  = 11;  { NoCls: TComp(P).Hello }

{ TDLV170Fixr1Test }

procedure TDLV170Fixr1Test.SetupFixture;
begin
  FFx:= TC4Fx.Create('v170fixr1');
  FFx.CopyFixture(FIXTURE_DIR, 'src');
  TTwinKit.Eng(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', NO_LIBRARY]);
  FRows:= TTwinKit.Sql(FFx, FFx.Db, 'SELECT u.name AS u, r.name_text AS n, r.start_line AS l, ' +
    'COALESCE(s.qualified_name, '''') AS tgt, COALESCE(s.start_line, 0) AS sl, COALESCE(t.qualified_name, '''') AS edge, ' +
    'COALESCE(t.signature, '''') AS sig, COALESCE(e.confidence, '''') AS conf FROM refs r ' +
    'JOIN symbols u ON u.file_id = r.file_id AND u.kind = ''unit'' LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'LEFT JOIN call_edges e ON e.ref_id = r.id LEFT JOIN symbols t ON t.id = e.target_symbol_id WHERE r.kind = ''call''');
end;

procedure TDLV170Fixr1Test.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ '<bound symbol>@<its line>|<edge target><signature>|<confidence>' of the one call ref pName on line pLine of pUnit. }
function TDLV170Fixr1Test.CallOf(const pUnit, pName: string; pLine: Integer): string;
begin
  var R: TArray<Integer>:= FRows.Idx(['u', pUnit, 'n', pName, 'l', IntToStr(pLine)]);
  Result:= if Length(R) = 1 then FRows.Cell(R[0], 'tgt') + '@' + FRows.Cell(R[0], 'sl') + '|' + FRows.Cell(R[0], 'edge') +
    FRows.Cell(R[0], 'sig') + '|' + FRows.Cell(R[0], 'conf') else NO_ROW;
end;

procedure TDLV170Fixr1Test.R1_P1_UnusedAliasStaysUnbound;
begin
  Assert.AreEqual('@0||', CallOf('NoAd', 'LongWord', LINE_NOAD_W), 'LongWord');
  Assert.AreEqual('@0||', CallOf('NoAd', 'PWideChar', LINE_NOAD_P), 'PWideChar');
end;

procedure TDLV170Fixr1Test.R1_P2_UsedAliasBinds;
begin
  Assert.AreEqual('AdUnit.LongWord@6||', CallOf('WithAd', 'LongWord', LINE_AD_W), 'LongWord');
  Assert.AreEqual('AdUnit.PWideChar@7||', CallOf('WithAd', 'PWideChar', LINE_AD_P), 'PWideChar');
end;

procedure TDLV170Fixr1Test.R1_P3_UnseenCastStaysUnbound;
begin
  Assert.AreEqual('@0', CallOf('NoCls', 'TComp', LINE_NOCLS).Split(['|'])[0]);
end;

procedure TDLV170Fixr1Test.R1_X1_ForwardCastBinds;
begin
  Assert.AreEqual('System.TObject@9', CallOf('Caster', 'TObject', LINE_CAST).Split(['|'])[0]);
end;

procedure TDLV170Fixr1Test.R1_X2_FreeEdges;
begin
  Assert.AreEqual('System.TObject.Free@11|System.TObject.Free|certain', CallOf('Caster', 'Free', LINE_CAST), 'cast.Free');
  Assert.AreEqual('System.TObject.Free@11|System.TObject.Free|certain', CallOf('Caster', 'Free', LINE_FREE), 'Obj.Free');
end;

procedure TDLV170Fixr1Test.R1_X3_OverloadChoice;
begin
  Assert.AreEqual('RttiU.TCtx.GetType@7|RttiU.TCtx.GetType(AClass: TClass): Integer|certain', CallOf('Caster', 'GetType', LINE_GETTYP));
end;

procedure TDLV170Fixr1Test.R1_X4_UnresolvedUsesCast;
begin
  Assert.AreEqual('Rtl.Classes.TComp@8', CallOf('UseCls', 'TComp', LINE_USECLS).Split(['|'])[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170Fixr1Test);

end.