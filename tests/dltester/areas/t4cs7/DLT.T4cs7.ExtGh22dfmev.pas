unit DLT.T4cs7.ExtGh22dfmev;

/// <summary>Twin of run_v168_EXT_GH22DFMEV.ps1 (EXT168-GH22DFMEV, GitHub #22): a DFM event property is recognised by its value, not by an On prefix: BeforeOpen / AfterScroll / dotted Properties.OnChange / After* on an unindexed class / a custom name whose value is a root-class method get symbol_facts.dfm_event and an event-binding ref. P = positive controls, X = the extraction contract.</summary>
/// <remarks>16 runner checks -> 16 tests, 1:1. Spawned engine: index of the copied fixture tests\fixtures\v168\gh22dfmev, then `sql --json`. Category t4cs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v168_EXT_GH22DFMEV.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs7')]
  TDLT4cs7ExtGh22dfmevTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4cs7ExtGh22dfmevCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T4cs7.Common;

const
  ID_IX = 'index built';
  ID_INS1 = 'instrument: dfm_properties parsed (>= 9 rows)';
  ID_INS2 = 'instrument: routine facts read back (>= 6)';
  ID_P1 = 'P1 Form1.OnCreate keeps its dfm_event';
  ID_P2 = 'P2 event-binding ref for FormCreate';
  ID_P3 = 'P3 DataSource = ds1 / DataSet = cds / Color = clBtnFace are NOT bindings';
  ID_X1 = 'X1 BeforeOpen (no On prefix)';
  ID_X2 = 'X2 AfterScroll (no On prefix)';
  ID_X3 = 'X3 dotted Properties.OnChange';
  ID_X4 = 'X4 After* on a class outside the index';
  ID_X5 = 'X5 custom name whose value is a root-class method';
  ID_X6 = 'X6 event-binding ref cdsBeforeOpen';
  ID_X7 = 'X7 event-binding ref cdsAfterScroll';
  ID_X8 = 'X8 event-binding ref ed1Change';
  ID_X9 = 'X9 event-binding ref compAfterLoaded';
  ID_X10 = 'X10 event-binding ref tmrTick';

function BindList(const pBind: TTwinRows): string;
begin
  Result:= '';
  for var I: Integer:= 0 to pBind.Count - 1 do
    Result:= Result + (if Result = '' then '' else ',') + pBind.Cell(I, 'name');
end;

procedure WantEv(pRec: TC4Rec; const pId: string; const pFacts: TTwinRows; const pQ, pExp: string);  // dl:ok data-clump@f68e -- REVIEWED 2026-12-07 LINT168: test-helper signatures mirror the transcribed runner checks (record, query and name travel together by the 1:1 map to the runner); grouping them in a record would hide the map
begin
  var Hit: TArray<Integer>:= pFacts.Idx(['q', pQ]);
  var Got: string:= (if Length(Hit) > 0 then pFacts.Cell(Hit[Length(Hit) - 1], 'ev') else '<no row>');
  pRec.Add(pId, SameText(Got, pExp), pQ + ' dfm_event=''' + Got + ''', expected ''' + pExp + '''');
end;

procedure WantBind(pRec: TC4Rec; const pId: string; const pBind: TTwinRows; const pName: string);
begin
  pRec.Add(pId, pBind.CountWhere(['name', pName]) > 0, 'event-binding refs: ' + BindList(pBind));
end;
procedure TDLT4cs7ExtGh22dfmevTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs7gh22dfmev');
  try
    var Log: string;
    FRec.Add(ID_IX, S7IndexFixture(Fx, 'tests\fixtures\v168\gh22dfmev', Log), Log);
    var Props: TTwinRows:= S7Sql(Fx, 'SELECT COUNT(*) AS n FROM dfm_properties');
    FRec.Add(ID_INS1, (Props.Count = 1) and (StrToIntDef(Props.Cell(0, 'n'), 0) >= 9), 'got ' + (if Props.Count > 0 then Props.Cell(0, 'n') else '<none>'));  // dl:ok magic-literal@d0ef -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var Facts: TTwinRows:= S7Sql(Fx, 'SELECT s.qualified_name AS q, COALESCE(f.dfm_event, '''') AS ev FROM symbols s JOIN symbol_facts f ON f.symbol_id = s.id');
    FRec.Add(ID_INS2, Facts.Count >= 6, 'got ' + IntToStr(Facts.Count));  // dl:ok magic-literal@e160 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var Bind: TTwinRows:= S7Sql(Fx, 'SELECT name_text AS name FROM refs WHERE kind = ''event-binding''');
    WantEv(FRec, ID_P1, Facts, 'Unit1.TForm1.FormCreate', 'Form1.OnCreate');
    WantBind(FRec, ID_P2, Bind, 'FormCreate');
    FRec.Add(ID_P3, (Bind.CountWhere(['name', 'ds1']) + Bind.CountWhere(['name', 'cds']) + Bind.CountWhere(['name', 'clBtnFace'])) = 0, 'event-binding refs: ' + BindList(Bind));
    WantEv(FRec, ID_X1, Facts, 'Unit1.TForm1.cdsBeforeOpen', 'cds.BeforeOpen');
    WantEv(FRec, ID_X2, Facts, 'Unit1.TForm1.cdsAfterScroll', 'cds.AfterScroll');
    WantEv(FRec, ID_X3, Facts, 'Unit1.TForm1.ed1Change', 'ed1.Properties.OnChange');
    WantEv(FRec, ID_X4, Facts, 'Unit1.TForm1.compAfterLoaded', 'comp.AfterLoaded');
    WantEv(FRec, ID_X5, Facts, 'Unit1.TForm1.tmrTick', 'tmr.Tick');
    WantBind(FRec, ID_X6, Bind, 'cdsBeforeOpen');
    WantBind(FRec, ID_X7, Bind, 'cdsAfterScroll');
    WantBind(FRec, ID_X8, Bind, 'ed1Change');
    WantBind(FRec, ID_X9, Bind, 'compAfterLoaded');
    WantBind(FRec, ID_X10, Bind, 'tmrTick');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs7ExtGh22dfmevTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs7ExtGh22dfmevTest.T4cs7ExtGh22dfmevCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs7ExtGh22dfmevCheck', [ID_IX, ID_INS1, ID_INS2, ID_P1, ID_P2, ID_P3, ID_X1, ID_X2, ID_X3, ID_X4, ID_X5, ID_X6, ID_X7, ID_X8, ID_X9, ID_X10]);
  TDUnitX.RegisterTestFixture(TDLT4cs7ExtGh22dfmevTest);

end.
