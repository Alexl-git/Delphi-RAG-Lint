unit DLT.V240eventidx24.EventIdx;

/// <summary>EVENTIDX24: the index of event-handler bindings is indirect_edges (kinds dfm-event, event,
/// method-pointer; ref_id NULL = no call site in the index). A class with a FORWARD declaration
/// (`TFoo = class;` before its body) is two class rows of one name in one file; the indirect pass's
/// ClassNamed took the bodiless stub, so on the base every .dfm binding of a forward-declared form is
/// dropped and a forward-declared component's event is never paired with the call behind it (the
/// resolver also bound the property specifiers `read FOnPing` to the stub, so the field was not found).
/// X = rows the fix adds (RED on the base), P = positive controls (rows the base already has),
/// C = controls that must not change.</summary>
/// <remarks>Spawned engine: `index` of the copied fixture tests\fixtures\v240\EVENTIDX, then `sql --json`.
/// Category v240eventidx24. Measured on a project index copy (2026-12-22, engine 2.3.0): 11 of 26 real
/// .dfm handler bindings missing, all on the one forward-declared form.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>EVENTIDX24 checks over tests\fixtures\v240\EVENTIDX.</summary>
  [TestFixture]
  [Category('v240eventidx24')]
  TDLTV240EventIdxTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V240EventIdxCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit;

const
  ID_IX    = 'index exit 0';
  ID_MARK  = 'markers';
  ID_INS1  = 'instrument: .dfm event properties parsed (>= 4)';
  ID_INS2  = 'instrument: symbol_facts sees Btn1.OnClick on the forward-declared form';
  ID_P1    = 'P1 plain form: Btn2Click has a dfm-event row';
  ID_P2    = 'P2 code binding Tmr.OnTimer := TmrTick has an event row at CODEBIND';
  ID_X1    = 'X1 forward-declared form: Btn1Click has exactly one dfm-event row';
  ID_X2    = 'X2 forward-declared form: FormCreate has a dfm-event row';
  ID_X3    = 'X3 forward-declared component: Pinger1Ping is paired with the FOnPing call at PINGCALL';
  ID_C1    = 'C1 UnusedHandler (bound nowhere) has no row';
  ID_C2    = 'C2 Btn2Click keeps exactly one row, via Btn2.OnClick';
  ID_F0    = 'F0 EVENTFIX24 fixture: index exit 0 + FIRECALL marker';
  ID_F1    = 'F1 EVENTFIX24 Clicker1Click (forward-declared component, slot called nowhere) has one dfm-event row, resolved';
  ID_F2    = 'F2 EVENTFIX24 control: Btn3Click (component class not in the index) has one dfm-event row, resolved';
  ID_F3    = 'F3 EVENTFIX24 positive control: Caller1Fire is paired with the FOnFire call at FIRECALL, by-name';
  ID_F4    = 'F4 EVENTFIX24 forward-declared form: Btn1Click and FormCreate rows are resolved';
  CONF_RES = 'resolved';
  CONF_BYN = 'by-name';
  KIND_DFM = 'dfm-event';
  KIND_EV  = 'event';

  SQL_EDGES =
    'SELECT t.name AS target, e.kind AS kind, e.via_text AS via, COALESCE(e.ref_id, 0) AS ref, ' +
    'COALESCE(r.start_line, 0) AS rline, e.bind_line AS bline, e.confidence AS conf ' +
    'FROM indirect_edges e JOIN symbols t ON t.id = e.target_symbol_id LEFT JOIN refs r ON r.id = e.ref_id';

function EdgeList(const pRows: TTwinRows): string;
begin
  Result:= '';
  for var I: Integer:= 0 to pRows.Count - 1 do
    Result:= Result + (if Result = '' then '' else '; ') + pRows.Cell(I, 'target') + '/' + pRows.Cell(I, 'kind') +
      '/' + pRows.Cell(I, 'via') + '/ref=' + pRows.Cell(I, 'ref') + '@' + pRows.Cell(I, 'rline') + '/' + pRows.Cell(I, 'conf');
end;

procedure TDLTV240EventIdxTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v240eventidx24');
  try
    Fx.CopyFixture('tests\fixtures\v240\EVENTIDX', 'src');
    FRec.Add(ID_IX, TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]).ExitCode = 0, 'the scratch index failed');
    var LPing: Integer:= TTwinKit.LineOf(TFile.ReadAllLines(Fx.P('src\Pinger.pas')), 'PINGCALL');
    var LBind: Integer:= TTwinKit.LineOf(TFile.ReadAllLines(Fx.P('src\FwdForm.pas')), 'CODEBIND');
    FRec.Add(ID_MARK, (LPing > 0) and (LBind > 0), 'fixture markers missing');
    var Props: TTwinRows:= TTwinKit.Sql(Fx, Fx.Db, 'SELECT COUNT(*) AS n FROM dfm_properties WHERE name LIKE ''On%''');
    FRec.Add(ID_INS1, (Props.Count = 1) and (StrToIntDef(Props.Cell(0, 'n'), 0) >= 4), 'got ' + (if Props.Count > 0 then Props.Cell(0, 'n') else '<none>'));  // dl:ok magic-literal -- REVIEWED 2026-12-22 EVENTIDX24: the fixture's four On* properties (OnCreate, two OnClick, OnPing)
    var Facts: TTwinRows:= TTwinKit.Sql(Fx, Fx.Db, 'SELECT COALESCE(f.dfm_event, '''') AS ev FROM symbols s ' +
      'JOIN symbol_facts f ON f.symbol_id = s.id WHERE s.qualified_name = ''FwdForm.TFwdForm.Btn1Click''');
    FRec.Add(ID_INS2, (Facts.Count = 1) and SameText(Facts.Cell(0, 'ev'), 'Btn1.OnClick'), 'symbol_facts.dfm_event: ' + (if Facts.Count > 0 then Facts.Cell(0, 'ev') else '<no row>'));
    var E: TTwinRows:= TTwinKit.Sql(Fx, Fx.Db, SQL_EDGES);
    var All: string:= 'indirect_edges: ' + EdgeList(E);
    FRec.Add(ID_P1, E.CountWhere(['target', 'Btn2Click', 'kind', KIND_DFM]) = 1, All);
    FRec.Add(ID_P2, Length(E.Idx(['target', 'TmrTick', 'kind', KIND_EV, 'bline', IntToStr(LBind)])) = 1, All);
    FRec.Add(ID_X1, E.CountWhere(['target', 'Btn1Click', 'kind', KIND_DFM]) = 1, All);
    FRec.Add(ID_X2, E.CountWhere(['target', 'FormCreate', 'kind', KIND_DFM]) = 1, All);
    FRec.Add(ID_X3, Length(E.Idx(['target', 'Pinger1Ping', 'kind', KIND_DFM, 'rline', IntToStr(LPing)])) = 1, All);
    FRec.Add(ID_C1, E.CountWhere(['target', 'UnusedHandler']) = 0, All);
    FRec.Add(ID_C2, Length(E.Idx(['target', 'Btn2Click', 'via', 'Btn2.OnClick'])) = 1, All);
    FRec.Add(ID_F4, (E.CountWhere(['target', 'Btn1Click', 'kind', KIND_DFM, 'conf', CONF_RES]) = 1) and
      (E.CountWhere(['target', 'FormCreate', 'kind', KIND_DFM, 'conf', CONF_RES]) = 1), All);
    { EVENTFIX24: a dfm-event row without a call site is the handler binding alone; finding the
      component's event slot by name (only possible once the forward stub is skipped) must not
      downgrade it -- the 2.4 library re-parse lost 'resolved' on 1302 sites (TToolButton has a stub). }
    Fx.CopyFixture('tests\fixtures\v240\EVENTFIX', 'fix');
    var FixDb: string:= Fx.P('fix.sqlite');
    var LFire: Integer:= TTwinKit.LineOf(TFile.ReadAllLines(Fx.P('fix\Clicker.pas')), 'FIRECALL');
    FRec.Add(ID_F0, (TTwinKit.Eng(Fx, ['index', Fx.P('fix'), '--db', FixDb]).ExitCode = 0) and (LFire > 0), 'fixture index failed or FIRECALL missing');
    var F: TTwinRows:= TTwinKit.Sql(Fx, FixDb, SQL_EDGES);
    var FAll: string:= 'indirect_edges: ' + EdgeList(F);
    FRec.Add(ID_F1, (F.CountWhere(['target', 'Clicker1Click', 'kind', KIND_DFM]) = 1) and
      (F.CountWhere(['target', 'Clicker1Click', 'kind', KIND_DFM, 'ref', '0', 'conf', CONF_RES]) = 1), FAll);
    FRec.Add(ID_F2, (F.CountWhere(['target', 'Btn3Click', 'kind', KIND_DFM]) = 1) and
      (F.CountWhere(['target', 'Btn3Click', 'kind', KIND_DFM, 'conf', CONF_RES]) = 1), FAll);
    FRec.Add(ID_F3, Length(F.Idx(['target', 'Caller1Fire', 'kind', KIND_DFM, 'rline', IntToStr(LFire), 'conf', CONF_BYN])) = 1, FAll);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV240EventIdxTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV240EventIdxTest.V240EventIdxCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V240EventIdxCheck', [ID_IX, ID_MARK, ID_INS1, ID_INS2, ID_P1, ID_P2, ID_X1, ID_X2, ID_X3, ID_C1, ID_C2, ID_F0, ID_F1, ID_F2, ID_F3, ID_F4]);
  TDUnitX.RegisterTestFixture(TDLTV240EventIdxTest);

end.
