unit DLT.V169chartstail.Mode;

/// <summary>1.69 CHARTS-TAIL row 2 (ARCH-2), through the CLI: `ask round-trip --mode` picks which picture of the trace is
/// drawn and changes nothing else.</summary>
/// <remarks>Forms of tests\fixtures\v165\CH1b, SQL script of tests\fixtures\v169\chartstail\Sql; the trace of
/// FJForm.edtStatus is two rows, BINDS and STOPS. Category v169chartstail; spawned engine; needs Graphviz.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>--mode data-flow, the default, and a wrong mode.</summary>
  [TestFixture]
  [Category('v169chartstail')]
  TDLTV169ChartsTailModeTest = class
  strict private
    FFx: TC4Fx;
    function Ask(const pOut: string; const pMode: string; out pText: string): Integer;
    function TraceOf(const pOut: string): string;
  public
    /// <summary>Indexes the forms and the script.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>--mode data-flow draws the data-flow diagram: both rows in boxes, one arrow.</summary>
    [Test] procedure M1_DataFlowIsDrawn;
    /// <summary>Control: without --mode, and with --mode full, the full chart is drawn.</summary>
    [Test] procedure M2_DefaultIsTheFullChart;
    /// <summary>The trace text is the same in both modes.</summary>
    [Test] procedure M3_TheTraceDoesNotChange;
    /// <summary>The COMMAND line carries the mode, so a rerun draws the same picture.</summary>
    [Test] procedure M4_CommandCarriesTheMode;
    /// <summary>Another mode is refused by name.</summary>
    [Test] procedure M5_WrongModeIsRefused;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.DotExe,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs4.Common,
  DLT.T4fs17.H3Common;

const
  DATA_FLOW = 'data-flow';
  DB_FORMS = 'forms.sqlite';
  DB_SQL = 'sql.sqlite';
  FLOW_HEAD = 'digraph dataflow';
  FULL_HEAD = 'digraph roundtrip';
  ANY_DOT = '*.dot';

procedure TDLTV169ChartsTailModeTest.SetupFixture;
begin
  SetEnvironmentVariable('DRAGLINT_DOT', PChar(DotExe));
  FFx:= TC4Fx.Create('v169chartstailmode');
  TT4s.CopyTop(FFx, 'tests\fixtures\v165\CH1b', 'forms');
  TT4s.CopyTop(FFx, 'tests\fixtures\v169\chartstail\Sql', 'sql');
  TT3.Go(FFx, ['index', FFx.P('forms'), '--db', FFx.P(DB_FORMS)]);
  TT3.Go(FFx, ['index', FFx.P('sql'), '--db', FFx.P(DB_SQL)]);
end;

procedure TDLTV169ChartsTailModeTest.TearDownFixture;
begin
  FFx.Free;
  SetEnvironmentVariable('DRAGLINT_DOT', nil);
end;

function TDLTV169ChartsTailModeTest.Ask(const pOut: string; const pMode: string; out pText: string): Integer;
begin
  var More: TArray<string>:= ['--server-db', FFx.P(DB_FORMS), '--sql-db', FFx.P(DB_SQL)];
  if pMode <> '' then
    More:= More + ['--mode', pMode];
  var R: TDLProcResult:= TT17H3.Ask(FFx, 'round-trip', 'FJForm.edtStatus', FFx.P(DB_FORMS), FFx.P(pOut), More);
  pText:= R.Both;
  Result:= R.ExitCode;
end;

// the numbered rows of a run's trace
function TDLTV169ChartsTailModeTest.TraceOf(const pOut: string): string;
begin
  Result:= '';
  for var S: string in TFile.ReadAllLines(TT17H3.Newest(FFx.P(pOut), 'trace.dlgraph')) do
    if S.StartsWith('[') then
      Result:= Result + S + '|';
end;

procedure TDLTV169ChartsTailModeTest.M1_DataFlowIsDrawn;
var
  Text: string;
begin
  Assert.AreEqual(0, Ask('m1', DATA_FLOW, Text), Text);
  var Dot: string:= TT17H3.DotText(FFx.P('m1'), ANY_DOT);
  Assert.Contains(Dot, FLOW_HEAD);
  Assert.Contains(Dot, 'TITLE="[01] BINDS edtStatus');
  Assert.Contains(Dot, 'TITLE="[02] SETS FJData.dsOrders.DataSet ');
  Assert.Contains(Dot, 'STOPS no call of qryOrders.Open ');
  Assert.Contains(Dot, 'n1 -> n2 [id=');
end;

procedure TDLTV169ChartsTailModeTest.M2_DefaultIsTheFullChart;
var
  Text: string;
begin
  Assert.AreEqual(0, Ask('m2', '', Text), Text);
  Assert.Contains(TT17H3.DotText(FFx.P('m2'), ANY_DOT), FULL_HEAD);
  Assert.AreEqual(0, Ask('m2f', 'full', Text), Text);
  Assert.Contains(TT17H3.DotText(FFx.P('m2f'), ANY_DOT), FULL_HEAD);
end;

procedure TDLTV169ChartsTailModeTest.M3_TheTraceDoesNotChange;
var
  Text: string;
begin
  Assert.AreEqual(0, Ask('m3a', '', Text), Text);
  Assert.AreEqual(0, Ask('m3b', DATA_FLOW, Text), Text);
  Assert.Contains(TraceOf('m3a'), '[08] WRITES ORDERS.STATUS ');
  Assert.AreEqual(TraceOf('m3a'), TraceOf('m3b'), 'numbered rows');
end;

procedure TDLTV169ChartsTailModeTest.M4_CommandCarriesTheMode;
var
  Text: string;
begin
  Ask('m4', DATA_FLOW, Text);
  Assert.Contains(Text, 'COMMAND round-trip --target "FJForm.edtStatus" --mode data-flow');
end;

procedure TDLTV169ChartsTailModeTest.M5_WrongModeIsRefused;
var
  Text: string;
begin
  Assert.AreEqual(1, Ask('m5', 'both', Text), Text);
  Assert.Contains(Text, '--mode "both" is not one of full, data-flow');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV169ChartsTailModeTest);

end.