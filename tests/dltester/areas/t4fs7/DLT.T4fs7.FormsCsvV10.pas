unit DLT.T4fs7.FormsCsvV10;

/// <summary>Twin of run_forms_csv_v10.ps1: forms-csv v10 guard: polymorphic launches (dispatch-forms fixture) -- frmA opened by an override reached through dispatch_edges ("via DF.Base.IPlan.EditForm (interface dispatch)"), frmC opened through a class-reference argument (OpenChild(TfrmC)), frmD passed through a local (LCls:= TfrmD) is traced since v11 (FORMS-REACH-2, data_flows); every cell comes from a parsed csv.</summary>
/// <remarks>Same 20 checks as the runner (1:1). The repo fixture tests\fixtures\dispatch-forms is copied into a scratch folder (with the _D-RAG project json the runner writes), indexed into a scratch DB, forms-csv spawned with --output; the csv is parsed by TT7Csv (a missing row reads '<no row>' and fails). No real DB is involved: the runner was blocked only by its fixture's _D-RAG folder name. Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_forms_csv_v10.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7FormsCsvV10Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FormsCsvV10Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T4fs7.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;



procedure TDLT4fs7FormsCsvV10Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7-fcv10');
  try
    var Dir: string:= TT4s7.PrepFixture(Fx, 'tests\fixtures\dispatch-forms', 'fx', '');
    var Db: string:= TT4fDb.Guard(Fx.P('fixture10.sqlite'));
    var Out: string:= Fx.P('forms10.csv');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Dir, '--db', Db]);
    FRec.Add('index fixture exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    var Fc: TDLProcResult:= TT3.Go(Fx, ['forms-csv', '--project', Dir + '\DispatchForms.dproj', '--db', Db, '--output', Out]);
    FRec.Add('forms-csv exits 0', Fc.ExitCode = 0, 'exit=' + IntToStr(Fc.ExitCode));
    var Csv: TT7Csv:= TT7Csv.Create(TFile.ReadAllText(Out, TEncoding.UTF8));
    try
      FRec.Add('header is row 1', Csv.Header = '#,Form,Unit,How to open,Click,Control type,Handler,Opened by,Modal,Before you start,Other ways in,Confidence,Tester result,Notes,Launch proof,Proved launch path,Unproved reason', Csv.Header);
      FRec.Add('footer names algorithm v10 or later', TRegEx.IsMatch(Csv.Footer, '^,{13}"# forms-csv algorithm v1\d \|'), Csv.Footer);
      FRec.Add('4 data rows', Csv.RowCount = 4, 'got ' + IntToStr(Csv.RowCount));  // dl:ok magic-literal@9717 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var NA: string:= Csv.Got('frmA', 'Notes');
      FRec.Add('frmA Notes found by: index', TRegEx.IsMatch(NA, '(^|; )found by: index(;|$)'), '[' + NA + ']');
      FRec.Add('frmA Notes names the dispatch hop', NA.Contains('via DF.Base.IPlan.EditForm (interface dispatch)'), '[' + NA + ']');
      var NC: string:= Csv.Got('frmC', 'Notes');
      FRec.Add('frmC Notes found by: index', TRegEx.IsMatch(NC, '(^|; )found by: index(;|$)'), '[' + NC + ']');
      FRec.Add('frmA How to open', Csv.CellIs('frmA', 'How to open', 'Edit Plan'), 'want [Edit Plan] got [' + Csv.Got('frmA', 'How to open') + ']');
      FRec.Add('frmA Handler', Csv.CellIs('frmA', 'Handler', 'TfrmMain.btnEditClick'), 'want [TfrmMain.btnEditClick] got [' + Csv.Got('frmA', 'Handler') + ']');
      FRec.Add('frmA Opened by', Csv.CellIs('frmA', 'Opened by', 'TPlanA.EditForm'), 'want [TPlanA.EditForm] got [' + Csv.Got('frmA', 'Opened by') + ']');
      FRec.Add('frmA Modal', Csv.CellIs('frmA', 'Modal', 'Yes'), 'want [Yes] got [' + Csv.Got('frmA', 'Modal') + ']');
      FRec.Add('frmA Confidence', Csv.CellIs('frmA', 'Confidence', 'traced'), 'want [traced] got [' + Csv.Got('frmA', 'Confidence') + ']');
      FRec.Add('frmC How to open', Csv.CellIs('frmC', 'How to open', 'Open C'), 'want [Open C] got [' + Csv.Got('frmC', 'How to open') + ']');
      FRec.Add('frmC Handler', Csv.CellIs('frmC', 'Handler', 'TfrmMain.btnOpenClick'), 'want [TfrmMain.btnOpenClick] got [' + Csv.Got('frmC', 'Handler') + ']');
      FRec.Add('frmC Opened by', Csv.CellIs('frmC', 'Opened by', 'TfrmMain.OpenChild'), 'want [TfrmMain.OpenChild] got [' + Csv.Got('frmC', 'Opened by') + ']');
      FRec.Add('frmC Modal', Csv.CellIs('frmC', 'Modal', 'No'), 'want [No] got [' + Csv.Got('frmC', 'Modal') + ']');
      FRec.Add('frmC Confidence', Csv.CellIs('frmC', 'Confidence', 'traced'), 'want [traced] got [' + Csv.Got('frmC', 'Confidence') + ']');
      FRec.Add('frmD Confidence', Csv.CellIs('frmD', 'Confidence', 'traced'), 'want [traced] got [' + Csv.Got('frmD', 'Confidence') + ']');
      FRec.Add('frmD Handler', Csv.CellIs('frmD', 'Handler', 'TfrmMain.btnOpenVarClick'), 'want [TfrmMain.btnOpenVarClick] got [' + Csv.Got('frmD', 'Handler') + ']');
    finally
      Csv.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs7FormsCsvV10Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs7FormsCsvV10Test.T1FormsCsvV10Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FormsCsvV10Check', ['index fixture exits 0',
    'forms-csv exits 0',
    'header is row 1',
    'footer names algorithm v10 or later',
    '4 data rows',
    'frmA Notes found by: index',
    'frmA Notes names the dispatch hop',
    'frmC Notes found by: index',
    'frmA How to open',
    'frmA Handler',
    'frmA Opened by',
    'frmA Modal',
    'frmA Confidence',
    'frmC How to open',
    'frmC Handler',
    'frmC Opened by',
    'frmC Modal',
    'frmC Confidence',
    'frmD Confidence',
    'frmD Handler']);
  TDUnitX.RegisterTestFixture(TDLT4fs7FormsCsvV10Test);

end.