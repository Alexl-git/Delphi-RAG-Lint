unit DLT.T3s9.V165ExtDfmev;

/// <summary>Twin of run_v165_EXT_DFMEV.ps1 (1.65 lane EXT-DFMEV): symbol_facts.dfm_event binds to the DFM ROOT class (and its ancestors) or a child component, never by bare method name across classes (fixture tests\fixtures\v165\extdfmev: FocusForm, InhForm, DataMod, FrameU, NoHerForm). P* are the positive controls (root-class / ancestor handlers keep their wiring), N* the negatives (unrelated same-named methods carry no dfm_event), I1 the EXTFIX-165 guard that no file FAILED to index.</summary>
/// <remarks>17 runner checks -> 17 tests, 1:1 (ids = the runner's Check names): index built, I1, the >= 10 row instrument, P1..P7 and N1..N7. The runner's default scratch folder is a bare C:\TEMP\draglint_v165_extdfmev_PID; the twin works in a scratch folder under the run root (TDLWorkDir). The engine is a SPAWNED engine (DLT.T3s1.Common TT3.Go; `sql --json --limit 0`). Category t3s9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_EXT_DFMEV.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s9')]
  TDLT3s9V165ExtDfmevTest = class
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
    procedure T1ExtDfmevCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.T3s1.Common,
  DLT.T3s9.Common;

type
  /// <summary>One `Want` line of the runner: id, qualified name, expected dfm_event.</summary>
  TSpec = record
    Id: string;
    QName: string;
    Expected: string;
  end;

const
  ID_INDEX = 'index built';
  ID_I1 = 'I1 no file FAILED to index (EXTFIX-165)';
  ID_FACTS = 'facts read back (instrument: >= 10 routine rows)';
  MIN_FACTS = 10;
  QUERY = 'SELECT s.qualified_name, COALESCE(f.dfm_event, '''') FROM symbols s JOIN symbol_facts f ON f.symbol_id = s.id';
  SPECS: array[0..13] of TSpec = (
    (Id: 'P1 root-class handler keeps its wiring'; QName: 'FocusForm.TfrmFocus.FormCreate'; Expected: 'frmFocus.OnCreate'),
    (Id: 'N1 unrelated class, same method name: no wiring'; QName: 'FocusForm.TOther.FormCreate'; Expected: ''),
    (Id: 'P2 inherited DFM: same-unit ancestor handler bound'; QName: 'InhForm.TBaseLocal.FormCreate'; Expected: 'frmInh.OnCreate'),
    (Id: 'P3 inherited DFM: root redeclaration bound'; QName: 'InhForm.TfrmInh.FormShow'; Expected: 'frmInh.OnShow'),
    (Id: 'N2 inherited DFM: hidden ancestor method not bound'; QName: 'InhForm.TBaseLocal.FormShow'; Expected: ''),
    (Id: 'N3 inherited DFM: unrelated class not bound'; QName: 'InhForm.TUnrelated.FormCreate'; Expected: ''),
    (Id: 'P4 data module root handler'; QName: 'DataMod.TDM.DataModuleCreate'; Expected: 'DM.OnCreate'),
    (Id: 'P5 data module child-component handler'; QName: 'DataMod.TDM.Timer1Timer'; Expected: 'Timer1.OnTimer'),
    (Id: 'N4 data module: unrelated class (root event)'; QName: 'DataMod.THelper.DataModuleCreate'; Expected: ''),
    (Id: 'N5 data module: unrelated class (child event)'; QName: 'DataMod.THelper.Timer1Timer'; Expected: ''),
    (Id: 'P6 frame root: child-component handler'; QName: 'FrameU.TFrame1.Button1Click'; Expected: 'Button1.OnClick'),
    (Id: 'N6 frame: second frame class not bound'; QName: 'FrameU.TOtherFrame.Button1Click'; Expected: ''),
    (Id: 'P7 root class without heritage list: handler bound'; QName: 'NoHerForm.TfrmNoHer.FormCreate'; Expected: 'frmNoHer.OnCreate'),
    (Id: 'N7 heritage-less unrelated class not bound'; QName: 'NoHerForm.TPlainNoHer.FormCreate'; Expected: ''));

procedure TDLT3s9V165ExtDfmevTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s9extdfmev');
  var Facts: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    Fx.CopyFixture('tests\fixtures\v165\extdfmev', 'fx');
    var Db: string:= Fx.P('fx.sqlite');
    var IxLog: string:= TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]).Both;
    FRec.Add(ID_INDEX, TFile.Exists(Db));
    FRec.Add(ID_I1, not C4Rx(IxLog, 'FAILED to index|ERROR indexing'), IxLog);
    for var R: TArray<string> in TT9.SqlAll(Fx, Db, QUERY).Rows do
      Facts.AddOrSetValue(R[0], R[1]);
    FRec.Add(ID_FACTS, Facts.Count >= MIN_FACTS, 'got ' + IntToStr(Facts.Count) + ' rows');
    for var S: TSpec in SPECS do
    begin
      var Got: string;
      if not Facts.TryGetValue(S.QName, Got) then
        Got:= '<no row>';
      FRec.Add(S.Id, SameText(Got, S.Expected), Format('%s dfm_event=''%s'', expected ''%s''', [S.QName, Got, S.Expected]));
    end;
  finally
    Facts.Free;
    Fx.Free;
  end;
end;

procedure TDLT3s9V165ExtDfmevTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s9V165ExtDfmevTest.T1ExtDfmevCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [ID_INDEX, ID_I1, ID_FACTS];
  for var S: TSpec in SPECS do
    Result:= Result + [S.Id];
end;

initialization
  TC4Registry.Add('T1ExtDfmevCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT3s9V165ExtDfmevTest);

end.
