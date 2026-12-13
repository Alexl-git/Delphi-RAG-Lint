unit DLT.T4fs7.FormsCsvV9;

/// <summary>Twin of run_forms_csv_v9.ps1: forms-csv v9 guard: code-added DevExpress bar links (a local ItemLinks.Add link, a sub-item inserted into Bars[0], a helper with the popup passed in) are grafted into the form's .dfm bar tree so "How to open" names the code-linked item, while the .dfm-declared rows (main-menu button, ribbon item, backstage button) stay.</summary>
/// <remarks>Same 19 checks as the runner (1:1). The repo fixture tests\fixtures\formsmap-v9 is copied into a scratch folder, indexed into a scratch DB and forms-csv spawned with --output; the csv is parsed by TT7Csv (a missing row reads '<no row>' and fails). No real DB is involved: the runner was blocked only by its fixture's _D-RAG folder name. Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_forms_csv_v9.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7FormsCsvV9Test = class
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
    procedure T1FormsCsvV9Check(const pId: string);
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



procedure TDLT4fs7FormsCsvV9Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7-fcv9');
  try
    var Dir: string:= TT4s7.PrepFixture(Fx, 'tests\fixtures\formsmap-v9', 'fx', '');
    var Db: string:= TT4fDb.Guard(Fx.P('fixture9.sqlite'));
    var Out: string:= Fx.P('forms9.csv');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Dir, '--db', Db]);
    FRec.Add('index fixture exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    var Fc: TDLProcResult:= TT3.Go(Fx, ['forms-csv', '--project', Dir + '\Demo9.dproj', '--db', Db, '--output', Out]);
    FRec.Add('forms-csv exits 0', Fc.ExitCode = 0, 'exit=' + IntToStr(Fc.ExitCode));
    var Csv: TT7Csv:= TT7Csv.Create(TFile.ReadAllText(Out, TEncoding.UTF8));
    try
      FRec.Add('header is row 1', Csv.Header = '#,Form,Unit,How to open,Click,Control type,Handler,Opened by,Modal,Before you start,Other ways in,Confidence,Tester result,Notes,Launch proof,Proved launch path,Unproved reason', Csv.Header);
      var Algo: Integer:= StrToIntDef(TRegEx.Match(Csv.Footer, 'algorithm v(\d+) \|').Groups[1].Value, 0);
      FRec.Add('footer names algorithm v9 or later (v10: dispatch launches)', (Algo >= 9) and TRegEx.IsMatch(Csv.Footer, '^,{13}"# forms-csv algorithm v\d+ \|'), Csv.Footer);  // dl:ok magic-literal@14a8 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add('7 data rows', Csv.RowCount = 7, 'got ' + IntToStr(Csv.RowCount));  // dl:ok magic-literal@e9a1 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add('frmA9 How to open', Csv.CellIs('frmA9', 'How to open', 'Main menu: Setup > Groups'), 'want [Main menu: Setup > Groups] got [' + Csv.Got('frmA9', 'How to open') + ']');
      FRec.Add('frmA9 Control type', Csv.CellIs('frmA9', 'Control type', 'TdxBarButton'), 'want [TdxBarButton] got [' + Csv.Got('frmA9', 'Control type') + ']');
      FRec.Add('frmB9 How to open', Csv.CellIs('frmB9', 'How to open', 'Ribbon: Lists > Lists Bar > Customer List'), 'want [Ribbon: Lists > Lists Bar > Customer List] got [' + Csv.Got('frmB9', 'How to open') + ']');
      FRec.Add('frmB9 Control type', Csv.CellIs('frmB9', 'Control type', 'TdxBarLargeButton'), 'want [TdxBarLargeButton] got [' + Csv.Got('frmB9', 'Control type') + ']');
      FRec.Add('frmC9 How to open', Csv.CellIs('frmC9', 'How to open', 'Ribbon: Lists > Lists Bar > Vendor List'), 'want [Ribbon: Lists > Lists Bar > Vendor List] got [' + Csv.Got('frmC9', 'How to open') + ']');
      FRec.Add('frmC9 Click', Csv.CellIs('frmC9', 'Click', 'Vendor List'), 'want [Vendor List] got [' + Csv.Got('frmC9', 'Click') + ']');
      FRec.Add('frmC9 Control type', Csv.CellIs('frmC9', 'Control type', 'TdxBarButton'), 'want [TdxBarButton] got [' + Csv.Got('frmC9', 'Control type') + ']');
      FRec.Add('frmC9 Handler', Csv.CellIs('frmC9', 'Handler', 'TfrmMain9.btnVendorsClick'), 'want [TfrmMain9.btnVendorsClick] got [' + Csv.Got('frmC9', 'Handler') + ']');
      FRec.Add('frmC9 Confidence', Csv.CellIs('frmC9', 'Confidence', 'traced'), 'want [traced] got [' + Csv.Got('frmC9', 'Confidence') + ']');
      FRec.Add('frmD9 How to open', Csv.CellIs('frmD9', 'How to open', 'Main menu: Presets > Reset Presets'), 'want [Main menu: Presets > Reset Presets] got [' + Csv.Got('frmD9', 'How to open') + ']');
      FRec.Add('frmD9 Handler', Csv.CellIs('frmD9', 'Handler', 'TfrmMain9.btnResetClick'), 'want [TfrmMain9.btnResetClick] got [' + Csv.Got('frmD9', 'Handler') + ']');
      FRec.Add('frmE9 How to open', Csv.CellIs('frmE9', 'How to open', 'Right-click menu popGrid > Export Grid'), 'want [Right-click menu popGrid > Export Grid] got [' + Csv.Got('frmE9', 'How to open') + ']');
      FRec.Add('frmE9 Handler', Csv.CellIs('frmE9', 'Handler', 'TfrmMain9.btnExportClick'), 'want [TfrmMain9.btnExportClick] got [' + Csv.Got('frmE9', 'Handler') + ']');
      FRec.Add('frmF9 How to open', Csv.CellIs('frmF9', 'How to open', 'File menu > Exit'), 'want [File menu > Exit] got [' + Csv.Got('frmF9', 'How to open') + ']');
    finally
      Csv.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs7FormsCsvV9Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs7FormsCsvV9Test.T1FormsCsvV9Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FormsCsvV9Check', ['index fixture exits 0',
    'forms-csv exits 0',
    'header is row 1',
    'footer names algorithm v9 or later (v10: dispatch launches)',
    '7 data rows',
    'frmA9 How to open',
    'frmA9 Control type',
    'frmB9 How to open',
    'frmB9 Control type',
    'frmC9 How to open',
    'frmC9 Click',
    'frmC9 Control type',
    'frmC9 Handler',
    'frmC9 Confidence',
    'frmD9 How to open',
    'frmD9 Handler',
    'frmE9 How to open',
    'frmE9 Handler',
    'frmF9 How to open']);
  TDUnitX.RegisterTestFixture(TDLT4fs7FormsCsvV9Test);

end.