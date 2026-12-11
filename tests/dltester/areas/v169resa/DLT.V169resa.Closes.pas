unit DLT.V169resa.Closes;

/// <summary>1.69 EXT169-RES-A: regression guards for the row items found ALREADY FIXED (no code change in 1.69): W2-7,
/// SR-1, P1026-N10, 150-RB1-btn, each on a fresh folder index of tests\fixtures\v169\res_a_closes (engine in-process).</summary>
/// <remarks>Green on 1.68.3 and on this lane: there is no RED, the guards pin the fix the EXT169-PREP ROUTED.txt
/// DROP proofs found (W2-7 1.63 FOLD-RES F6, SR-1 1.67 STORE-CASE, P1026-N10 1.34 QUAL, 150-RB1-btn RenameProof
/// DecideOutsideElement). Category v169resa.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Closed rows W2-7 / SR-1 / P1026-N10 / 150-RB1-btn, one test each.</summary>
  [TestFixture]
  [Category('v169resa')]
  TDLV169ResAClosesTest = class
  strict private
    FFx: TC4Fx;
    function Idx(const pSub, pDb: string; const pLib: string = 'none'): Integer;
  public
    /// <summary>Copies tests\fixtures\v169\res_a_closes once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>W2-7: `A[i].X` over an open array of class, a dynamic array of record and TArray&lt;T&gt; binds X and
    /// writes the element type.</summary>
    [Test] procedure W27_SubscriptMemberBinds;
    /// <summary>SR-1: `power(..)` and `C.power(..)` reach the library's Power although a field `power` exists.</summary>
    [Test] procedure SR1_OtherCaseCallReachesLibrary;
    /// <summary>P1026-N10: `MakeJob.Streaming` with `function MakeJob: uN10.TJob` binds uN10.TJob.Streaming.</summary>
    [Test] procedure N10_QualifiedResultTypeBinds;
    /// <summary>150-RB1-btn: rename uBtA.TItem.Name is proved; B.Name / Btn.Name (library TButton) are another symbol's.</summary>
    [Test] procedure Btn_RenameProvedPastLibraryReceivers;
  end;

implementation

uses
  System.SysUtils;

const
  SQL_LIMIT_ALL = '0';
  W27_REFS = 3;
  SR1_CALLS = 2;

{ TDLV169ResAClosesTest }

procedure TDLV169ResAClosesTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169resa-closes');
  FFx.CopyFixture('tests\fixtures\v169\res_a_closes');
end;

procedure TDLV169ResAClosesTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV169ResAClosesTest.Idx(const pSub, pDb: string; const pLib: string): Integer;
begin
  Result:= TTwinKit.Eng(FFx, ['index', FFx.P(pSub), '--db', FFx.P(pDb), '--library-db', pLib]).ExitCode;
end;

procedure TDLV169ResAClosesTest.W27_SubscriptMemberBinds;
begin
  Assert.AreEqual(0, Idx('w27', 'w27.sqlite'), 'index exit code');
  var R:= TTwinKit.Sql(FFx, FFx.P('w27.sqlite'),
    'SELECT COALESCE(s.qualified_name, '''') AS q, COALESCE((SELECT e.type_qname FROM ref_element_types e WHERE e.ref_id = r.id), '''') AS el ' +
    'FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = ''member-access'' AND r.name_text = ''X''', SQL_LIMIT_ALL);
  Assert.AreEqual(W27_REFS, R.Count, 'X member refs');
  Assert.AreEqual(2, R.CountWhere(['q', 'uW27.TItem.X', 'el', 'uW27.TItem']), 'open array + TArray: TItem.X with element type');
  Assert.AreEqual(1, R.CountWhere(['q', 'uW27.TRec.X', 'el', 'uW27.TRec']), 'dynamic array of record: TRec.X with element type');
end;

procedure TDLV169ResAClosesTest.SR1_OtherCaseCallReachesLibrary;
begin
  Assert.AreEqual(0, Idx('sr1\lib', 'sr1lib.sqlite'), 'library index exit code');
  Assert.AreEqual(0, Idx('sr1\proj', 'sr1.sqlite', FFx.P('sr1lib.sqlite')), 'project index exit code');
  var R:= TTwinKit.Sql(FFx, FFx.P('sr1.sqlite'),
    'SELECT COALESCE(r.external_target, '''') AS xt FROM refs r WHERE r.kind = ''call'' AND r.name_text = ''power''', SQL_LIMIT_ALL);
  Assert.AreEqual(SR1_CALLS, R.Count, 'power call refs');
  Assert.AreEqual(1, R.CountWhere(['xt', 'LibMath.Power']), 'bare power(..) -> LibMath.Power');
  Assert.AreEqual(1, R.CountWhere(['xt', 'LibMath.TCalc.Power']), 'C.power(..) -> LibMath.TCalc.Power');
end;

procedure TDLV169ResAClosesTest.N10_QualifiedResultTypeBinds;
begin
  Assert.AreEqual(0, Idx('n10', 'n10.sqlite'), 'index exit code');
  var R:= TTwinKit.Sql(FFx, FFx.P('n10.sqlite'),
    'SELECT COALESCE(s.qualified_name, '''') AS q FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.kind = ''member-access'' AND r.name_text = ''Streaming''', SQL_LIMIT_ALL);
  Assert.AreEqual(1, R.CountWhere(['q', 'uN10.TJob.Streaming']), 'MakeJob.Streaming bound');
end;

procedure TDLV169ResAClosesTest.Btn_RenameProvedPastLibraryReceivers;
begin
  Assert.AreEqual(0, Idx('btn\lib', 'btnlib.sqlite'), 'library index exit code');
  Assert.AreEqual(0, Idx('btn\proj', 'btn.sqlite', FFx.P('btnlib.sqlite')), 'project index exit code');
  var R:= TTwinKit.Eng(FFx, ['rename', '--kind', 'symbol', '--name', 'uBtA.TItem.Name', '--to', 'Caption2', '--plan',
    '--db', FFx.P('btn.sqlite'), '--library-db', FFx.P('btnlib.sqlite')]);
  Assert.IsTrue(R.StdOut.Contains('decided: 2 edit(s)'), 'two edits (declaration + X.Name): ' + R.StdOut);
  Assert.IsTrue(R.StdOut.Contains('undecided: 0'), 'nothing undecided: ' + R.StdOut);
  Assert.IsTrue(R.StdOut.Contains('proved:'), 'the plan is proved: ' + R.StdOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ResAClosesTest);

end.