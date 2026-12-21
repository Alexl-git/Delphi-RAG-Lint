unit DLT.V220x1.OverloadReceiver;

/// <summary>A bare name used as a member-access receiver (`X1Log.Info`) can only be a value: when the name is an
/// overload set, the resolver types the receiver from the one overload a parenless read may call -- a function
/// that takes no required argument -- and ignores the procedures and the functions that need an argument.</summary>
/// <remarks>Fixture tests\fixtures\v220x1 (uX1Log: X1Log = 1 zero-argument function + 3 procedures + 1 function
/// with 3 required arguments; X1Only = one function; X1Need = 1 function with a required argument + 1 procedure).
/// R1-R3 are RED on resolver 2.0.0; C1 is the positive control (bound before and after); N1 the negative control
/// (no zero-argument function: stays unbound). Category v220x1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Overloaded routine as a member-access receiver (2.2 row X1).</summary>
  [TestFixture]
  [Category('v220x1')]
  TDLV220x1OverloadReceiverTest = class
  strict private
    FWork: string;
    FDb: string;
    function Edge(pLine: Integer; const pName, pKind: string; const pRcv: string = ''): string;
  public
    /// <summary>Indexes tests\fixtures\v220x1 into a scratch DB.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>R1 `X1Log.Info('a')`: call edge to IX1Logger.Info, receiver interface IX1Logger.</summary>
    [Test] procedure R1OverloadReceiverCall;
    /// <summary>R2 `X1Log.Category('c').Info('b')`: the chained call types through the zero-argument function.</summary>
    [Test] procedure R2OverloadReceiverChain;
    /// <summary>R3 the bare read `X1Log` before `.Info` is a call of the zero-argument function.</summary>
    [Test] procedure R3OverloadReceiverReadIsCall;
    /// <summary>C1 CONTROL `X1Only.Info('d')` (one function) binds before and after.</summary>
    [Test] procedure C1SingleFunctionReceiver;
    /// <summary>N1 NEGATIVE `X1Need.Info('e')`: no overload callable without arguments -- stays unbound.</summary>
    [Test] procedure N1NoParenlessOverloadStaysUnbound;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  LINE_INFO   = 14;
  LINE_CHAIN  = 15;
  LINE_ONLY   = 16;
  LINE_NEED   = 17;

function TDLV220x1OverloadReceiverTest.Edge(pLine: Integer; const pName, pKind: string; const pRcv: string): string;
begin
  var Q: string:=
    'SELECT COALESCE((SELECT kind||'':''||qualified_name FROM symbols WHERE id=ce.receiver_type_symbol_id),''-'') AS rcv, ' +
    'COALESCE((SELECT qualified_name FROM symbols WHERE id=ce.target_symbol_id),''-'') AS tgt ' +
    'FROM refs r JOIN files f ON f.id=r.file_id LEFT JOIN call_edges ce ON ce.ref_id=r.id ' +
    'WHERE f.path LIKE ''%\uX1Use.pas'' AND r.start_line=' + IntToStr(pLine) +
    ' AND r.name_text=''' + pName + ''' AND r.kind=''' + pKind + '''';
  if pRcv <> '' then Q:= Q + ' AND r.receiver_text=''' + pRcv + '''';
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork, Q);
  if R.RowCount <> 1 then
    Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'rcv') + '|' + R.Cell(0, 'tgt');
end;

procedure TDLV220x1OverloadReceiverTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v220x1');
  FDb:= TPath.Combine(FWork, 'v220x1.sqlite');
  Assert.AreEqual(0, TCR.Index(TDLPaths.Repo('tests\fixtures\v220x1'), FDb, FWork).ExitCode, 'index exit');
end;

procedure TDLV220x1OverloadReceiverTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV220x1OverloadReceiverTest.R1OverloadReceiverCall;
begin
  var E: string:= Edge(LINE_INFO, 'Info', 'call');
  Assert.IsTrue(E = 'interface:uX1Log.IX1Logger|uX1Log.IX1Logger.Info', 'edge=' + E);
end;

procedure TDLV220x1OverloadReceiverTest.R2OverloadReceiverChain;
begin
  var E: string:= Edge(LINE_CHAIN, 'Category', 'call');
  Assert.IsTrue(E = 'interface:uX1Log.IX1Logger|uX1Log.IX1Logger.Category', 'Category edge=' + E);
  E:= Edge(LINE_CHAIN, 'Info', 'call', 'X1Log.Category(''''c'''')');
  Assert.IsTrue(E = 'interface:uX1Log.IX1Logger|uX1Log.IX1Logger.Info', 'Info edge=' + E);
end;

procedure TDLV220x1OverloadReceiverTest.R3OverloadReceiverReadIsCall;
begin
  var E: string:= Edge(LINE_INFO, 'X1Log', 'read');
  Assert.IsTrue(E = '-|uX1Log.X1Log', 'edge=' + E);
  { the overload bound is the FUNCTION, not one of the procedures }
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT s.kind FROM refs r JOIN files f ON f.id=r.file_id JOIN call_edges ce ON ce.ref_id=r.id ' +
    'JOIN symbols s ON s.id=ce.target_symbol_id WHERE f.path LIKE ''%\uX1Use.pas'' AND r.start_line=' +
    IntToStr(LINE_INFO) + ' AND r.name_text=''X1Log'' AND r.kind=''read''');
  Assert.IsTrue((R.RowCount = 1) and (R.Cell(0, 'kind') = 'function'), 'target kind=' + (if R.RowCount = 1 then R.Cell(0, 'kind') else '<none>'));
end;

procedure TDLV220x1OverloadReceiverTest.C1SingleFunctionReceiver;
begin
  var E: string:= Edge(LINE_ONLY, 'Info', 'call');
  Assert.IsTrue(E = 'interface:uX1Log.IX1Logger|uX1Log.IX1Logger.Info', 'edge=' + E);
end;

procedure TDLV220x1OverloadReceiverTest.N1NoParenlessOverloadStaysUnbound;
begin
  var E: string:= Edge(LINE_NEED, 'Info', 'call');
  Assert.IsTrue(E = '-|-', 'edge=' + E);
  E:= Edge(LINE_NEED, 'X1Need', 'read');
  Assert.IsTrue(E = '-|-', 'read edge=' + E);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220x1OverloadReceiverTest);

end.
