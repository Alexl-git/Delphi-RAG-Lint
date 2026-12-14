unit DLT.V169lopaque.DataFlow;

/// <summary>1.69 lane L-OPAQUE-REST, data-flow side (READ169-ALIAS gap): a PARENLESS call of a function
/// method on a receiver (`S:= K.GetCmd;`) carries every row of the parenthesised call (`S:= K.GetCmd();`) --
/// TCollector.EvalDot in DRagLint.Index.DataFlowFacts. Read back from a fresh folder index of
/// tests\fixtures\v169\l_opaque_df (engine in-process).</summary>
/// <remarks>A row is compared by (dst kind, dst name, src kind, src index, src name, value class); the source
/// line differs by construction. The parenless form also keeps the receiver's own rows (the pre-1.56 object row,
/// T4ds7 (d)), so the contract is paren rows SUBSET OF parenless rows. P* = positive control green before the lane
/// (a property read keeps its rows), X* = the contract (RED before the lane: a local receiver K gave only K's rows).
/// Category v169lopaque.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Parenless function-method calls flow like the parenthesised call.</summary>
  [TestFixture]
  [Category('v169lopaque')]
  TDLV169LOpaqueDataFlowTest = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FRows: TTwinRows;
    function RowsOf(const pRoutine: string): string;
    function Missing(const pParen, pBare: string): string;
  public
    /// <summary>Indexes tests\fixtures\v169\l_opaque_df once and reads its data_flows rows.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Instrument: the index ran and the paren forms wrote their GetCmd rows.</summary>
    [Test] procedure DF_I1_Indexed;
    /// <summary>P1: `S:= K.Cmd2` (a property with a getter) keeps both rows: param K and ref Cmd2.</summary>
    [Test] procedure DF_P1_PropertyUnchanged;
    /// <summary>X1: on a parameter receiver, `K.GetCmd` writes every row of `K.GetCmd()` (already green before the
    /// lane through 1.67 PARAMCHAIN; kept so the two receiver kinds stay pinned together).</summary>
    [Test] procedure DF_X1_ParamReceiver;
    /// <summary>X2: on a local receiver, `K.GetCmd` writes every row of `K.GetCmd()` (was: K's own source only).</summary>
    [Test] procedure DF_X2_LocalReceiver;
  end;

implementation

uses
  System.SysUtils,
  System.Classes;

const
  SQL_LIMIT_ALL = '0';
  SEP = '|';

{ TDLV169LOpaqueDataFlowTest }

procedure TDLV169LOpaqueDataFlowTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169lopaque-df');
  FFx.CopyFixture('tests\fixtures\v169\l_opaque_df');
  FRc:= TTwinKit.Eng(FFx, ['index', FFx.Work, '--db', FFx.Db, '--library-db', 'none']).ExitCode;
  FRows:= TTwinKit.Sql(FFx, FFx.Db,
    'SELECT s.name AS r, d.dst_kind AS dk, d.dst_name AS dn, d.src_kind AS sk, d.src_index AS si, d.src_name AS sn, ' +
    'COALESCE(d.val_class, '''') AS vc FROM data_flows d JOIN symbols s ON s.id = d.symbol_id', SQL_LIMIT_ALL);
end;

procedure TDLV169LOpaqueDataFlowTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ The sorted, ';'-joined rows of routine pRoutine, each as dk|dn|sk|si|sn|vc. }
function TDLV169LOpaqueDataFlowTest.RowsOf(const pRoutine: string): string;
begin
  var L:= TStringList.Create;
  try
    for var I in FRows.Idx(['r', pRoutine]) do
      L.Add(FRows.Cell(I, 'dk') + SEP + FRows.Cell(I, 'dn') + SEP + FRows.Cell(I, 'sk') + SEP +
        FRows.Cell(I, 'si') + SEP + FRows.Cell(I, 'sn') + SEP + FRows.Cell(I, 'vc'));
    L.Sort;
    L.Delimiter:= ';';
    L.StrictDelimiter:= True;
    Result:= L.DelimitedText;
  finally
    L.Free;
  end;
end;

{ The rows of pParen (';'-joined) that pBare lacks, ';'-joined; '' when none. }
function TDLV169LOpaqueDataFlowTest.Missing(const pParen, pBare: string): string;
begin
  Result:= '';
  var Have:= ';' + RowsOf(pBare) + ';';
  for var Row in RowsOf(pParen).Split([';']) do
    if (Row <> '') and not Have.Contains(';' + Row + ';') then Result:= Result + Row + ';';
end;

procedure TDLV169LOpaqueDataFlowTest.DF_I1_Indexed;
begin
  Assert.AreEqual(0, FRc, 'index exit code');
  Assert.IsTrue(RowsOf('UseParen').Contains('ref|-1|GetCmd'), 'UseParen rows: ' + RowsOf('UseParen'));
  Assert.IsTrue(RowsOf('UseParenLocal').Contains('ref|-1|GetCmd'), 'UseParenLocal rows: ' + RowsOf('UseParenLocal'));
end;

procedure TDLV169LOpaqueDataFlowTest.DF_P1_PropertyUnchanged;
begin
  var R:= RowsOf('UseProp');
  Assert.IsTrue(R.Contains('param|0|K') and R.Contains('ref|-1|Cmd2'), 'UseProp rows: ' + R);
end;

procedure TDLV169LOpaqueDataFlowTest.DF_X1_ParamReceiver;
begin
  var M:= Missing('UseParen', 'UseBare');
  Assert.IsTrue(M = '', 'paren rows missing from the parenless form: ' + M + ' (parenless: ' + RowsOf('UseBare') + ')');
end;

procedure TDLV169LOpaqueDataFlowTest.DF_X2_LocalReceiver;
begin
  var M:= Missing('UseParenLocal', 'UseBareLocal');
  Assert.IsTrue(M = '', 'paren rows missing from the parenless form: ' + M + ' (parenless: ' + RowsOf('UseBareLocal') + ')');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169LOpaqueDataFlowTest);

end.