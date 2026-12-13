unit DLT.T4fs7.FormsCsvV8;

/// <summary>Twin of run_forms_csv_v8.ps1: forms-csv v8 guard: code-added menu items are grafted into "How to open" -- menu-tree external roots keyed TClass.mnuTools (one per form, a helper-added item bound at the call site, no root named after the helper parameter), and forms-csv names a direct code item, a helper-added item, a code submenu under the .dfm item and a second form's own two-hop path while the design-time item stays unchanged.</summary>
/// <remarks>Same 26 checks as the runner (1:1). The repo fixture tests\fixtures\formsmap-v8 is copied into a scratch folder, indexed into a scratch DB; menu-tree --format json and forms-csv are spawned CLI calls; the footer's algorithm number is read from src\forms\DRagLint.FormsMap.pas like the runner. No real DB (the runner's blocker was only the fixture's _D-RAG folder name). Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_forms_csv_v8.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7FormsCsvV8Test = class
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
    procedure T1FormsCsvV8Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4fs1.Common,
  DLT.T4fs7.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

/// <summary>The captions of the children of one external menu root, joined with '|'.</summary>
function Caps(pRoot: TJSONValue): string;
begin
  Result:= '';
  for var C: TJSONValue in TT4s1.Arr(pRoot, 'children') do
    Result:= Result + (if Result = '' then '' else '|') + TT4s1.Str(C, 'caption');
end;

/// <summary>The external root whose identPath ends with pSuffix (nil when none).</summary>
function RootEnding(const pExt: TArray<TJSONValue>; const pSuffix: string): TJSONValue;
begin
  Result:= nil;
  for var E: TJSONValue in pExt do
    if TT4s1.Str(E, 'identPath').EndsWith(pSuffix, True) then
      Exit(E);
end;

procedure TDLT4fs7FormsCsvV8Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Keep: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7-fcv8');
  try
    var Dir: string:= TT4s7.PrepFixture(Fx, 'tests\fixtures\formsmap-v8', 'fx', '');
    var Db: string:= TT4fDb.Guard(Fx.P('fixture8.sqlite'));
    var Out: string:= Fx.P('forms8.csv');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Dir, '--db', Db]);
    FRec.Add('index fixture exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    var Mt: TDLProcResult:= TT3.Go(Fx, ['menu-tree', '--project', Dir + '\Demo8.dproj', '--db', Db, '--format', 'json']);
    FRec.Add('menu-tree exits 0', Mt.ExitCode = 0, 'exit=' + IntToStr(Mt.ExitCode));
    var Tree: TJSONValue:= TJSONObject.ParseJSONValue(Mt.StdOut.Trim);
    if Tree <> nil then
      Keep.Add(Tree);
    var Ext: TArray<TJSONValue>:= TT4s1.Arr(Tree, 'external');
    var Tools: Integer:= 0;
    var Named: string:= '';
    for var E: TJSONValue in Ext do
    begin
      if TRegEx.IsMatch(TT4s1.Str(E, 'ident'), '^Tfrm(Main|Side)8\.mnuTools$') then
        Inc(Tools);
      Named:= Named + TT4s1.Str(E, 'ident') + ' ';
    end;
    FRec.Add('two external roots mnuTools, keyed TClass.mnuTools (one per form, not merged)', Tools = 2, 'got ' + IntToStr(Length(Ext)) + ': ' + Named);
    var MainExt: TJSONValue:= RootEnding(Ext, '\uMain8.pas');
    var SideExt: TJSONValue:= RootEnding(Ext, '\uSide8.pas');
    FRec.Add('main mnuTools: Code &Reports, Helper Export, More', Caps(MainExt) = 'Code &Reports|Helper Export|More', Caps(MainExt));
    var HelperHandler: string:= '<none>';
    for var C: TJSONValue in TT4s1.Arr(MainExt, 'children') do
      if (TT4s1.Str(C, 'caption') = 'Helper Export') and (HelperHandler = '<none>') then
        HelperHandler:= TT4s1.Str(C, 'handler');
    FRec.Add('helper item: handler bound at the call site', HelperHandler = 'uMain8.TfrmMain8.mnuHelperExportClick', 'got [' + HelperHandler + ']');
    var ParamRoots: Integer:= 0;
    for var E: TJSONValue in Ext do
      if TT4s1.Str(E, 'ident') = 'pParent' then
        Inc(ParamRoots);
    FRec.Add('no external root named after the helper parameter', ParamRoots = 0);
    FRec.Add('side mnuTools: only Side Code', Caps(SideExt) = 'Side Code', Caps(SideExt));
    var Fc: TDLProcResult:= TT3.Go(Fx, ['forms-csv', '--project', Dir + '\Demo8.dproj', '--db', Db, '--output', Out]);
    FRec.Add('forms-csv exits 0', Fc.ExitCode = 0, 'exit=' + IntToStr(Fc.ExitCode));
    var Csv: TT7Csv:= TT7Csv.Create(TFile.ReadAllText(Out, TEncoding.UTF8));
    try
      FRec.Add('header is row 1', Csv.Header = '#,Form,Unit,How to open,Click,Control type,Handler,Opened by,Modal,Before you start,Other ways in,Confidence,Tester result,Notes,Launch proof,Proved launch path,Unproved reason', Csv.Header);
      var Algo: string:= TRegEx.Match(TFile.ReadAllText(TDLPaths.Repo('src\forms\DRagLint.FormsMap.pas'), TEncoding.ANSI), 'FORMS_CSV_ALGORITHM\s*=\s*''(\d+)''').Groups[1].Value;
      FRec.Add('footer names the current algorithm (>= 8)', (Algo <> '') and (StrToIntDef(Algo, 0) >= 8) and TRegEx.IsMatch(Csv.Footer, '^,{13}"# forms-csv algorithm v' + Algo + ' \|'), Csv.Footer);  // dl:ok magic-literal@70ec -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add('7 data rows', Csv.RowCount = 7, 'got ' + IntToStr(Csv.RowCount));  // dl:ok magic-literal@e9a1 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add('frmDesign8 How to open', Csv.CellIs('frmDesign8', 'How to open', 'Main menu: Tools > Design Item'), 'want [Main menu: Tools > Design Item] got [' + Csv.Got('frmDesign8', 'How to open') + ']');
      FRec.Add('frmDesign8 Handler', Csv.CellIs('frmDesign8', 'Handler', 'TfrmMain8.mnuDesignClick'), 'want [TfrmMain8.mnuDesignClick] got [' + Csv.Got('frmDesign8', 'Handler') + ']');
      FRec.Add('frmReports8 How to open', Csv.CellIs('frmReports8', 'How to open', 'Main menu: Tools > Code Reports'), 'want [Main menu: Tools > Code Reports] got [' + Csv.Got('frmReports8', 'How to open') + ']');
      FRec.Add('frmReports8 Click', Csv.CellIs('frmReports8', 'Click', 'Code Reports'), 'want [Code Reports] got [' + Csv.Got('frmReports8', 'Click') + ']');
      FRec.Add('frmReports8 Control type', Csv.CellIs('frmReports8', 'Control type', 'TMenuItem'), 'want [TMenuItem] got [' + Csv.Got('frmReports8', 'Control type') + ']');
      FRec.Add('frmReports8 Handler', Csv.CellIs('frmReports8', 'Handler', 'TfrmMain8.mnuCodeReportsClick'), 'want [TfrmMain8.mnuCodeReportsClick] got [' + Csv.Got('frmReports8', 'Handler') + ']');
      FRec.Add('frmReports8 Opened by', Csv.CellIs('frmReports8', 'Opened by', 'TfrmMain8.mnuCodeReportsClick'), 'want [TfrmMain8.mnuCodeReportsClick] got [' + Csv.Got('frmReports8', 'Opened by') + ']');
      FRec.Add('frmReports8 Confidence', Csv.CellIs('frmReports8', 'Confidence', 'traced'), 'want [traced] got [' + Csv.Got('frmReports8', 'Confidence') + ']');
      FRec.Add('frmExport8 How to open', Csv.CellIs('frmExport8', 'How to open', 'Main menu: Tools > Helper Export'), 'want [Main menu: Tools > Helper Export] got [' + Csv.Got('frmExport8', 'How to open') + ']');
      FRec.Add('frmExport8 Handler', Csv.CellIs('frmExport8', 'Handler', 'TfrmMain8.mnuHelperExportClick'), 'want [TfrmMain8.mnuHelperExportClick] got [' + Csv.Got('frmExport8', 'Handler') + ']');
      FRec.Add('frmExport8 Confidence', Csv.CellIs('frmExport8', 'Confidence', 'traced'), 'want [traced] got [' + Csv.Got('frmExport8', 'Confidence') + ']');
      FRec.Add('frmDeep8 How to open', Csv.CellIs('frmDeep8', 'How to open', 'Main menu: Tools > More > Deep Item'), 'want [Main menu: Tools > More > Deep Item] got [' + Csv.Got('frmDeep8', 'How to open') + ']');
      FRec.Add('frmDeep8 Confidence', Csv.CellIs('frmDeep8', 'Confidence', 'traced'), 'want [traced] got [' + Csv.Got('frmDeep8', 'Confidence') + ']');
      FRec.Add('frmSideChild8 How to open', Csv.CellIs('frmSideChild8', 'How to open', 'Side -> in frmSide8: Main menu: Side Tools > Side Code'), 'want [Side -> in frmSide8: Main menu: Side Tools > Side Code] got [' + Csv.Got('frmSideChild8', 'How to open') + ']');
      FRec.Add('frmSideChild8 Handler', Csv.CellIs('frmSideChild8', 'Handler', 'TfrmSide8.mnuSideCodeClick'), 'want [TfrmSide8.mnuSideCodeClick] got [' + Csv.Got('frmSideChild8', 'Handler') + ']');
    finally
      Csv.Free;
    end;
  finally
    Fx.Free;
    Keep.Free;
  end;
end;

procedure TDLT4fs7FormsCsvV8Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs7FormsCsvV8Test.T1FormsCsvV8Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FormsCsvV8Check', ['index fixture exits 0',
    'menu-tree exits 0',
    'two external roots mnuTools, keyed TClass.mnuTools (one per form, not merged)',
    'main mnuTools: Code &Reports, Helper Export, More',
    'helper item: handler bound at the call site',
    'no external root named after the helper parameter',
    'side mnuTools: only Side Code',
    'forms-csv exits 0',
    'header is row 1',
    'footer names the current algorithm (>= 8)',
    '7 data rows',
    'frmDesign8 How to open',
    'frmDesign8 Handler',
    'frmReports8 How to open',
    'frmReports8 Click',
    'frmReports8 Control type',
    'frmReports8 Handler',
    'frmReports8 Opened by',
    'frmReports8 Confidence',
    'frmExport8 How to open',
    'frmExport8 Handler',
    'frmExport8 Confidence',
    'frmDeep8 How to open',
    'frmDeep8 Confidence',
    'frmSideChild8 How to open',
    'frmSideChild8 Handler']);
  TDUnitX.RegisterTestFixture(TDLT4fs7FormsCsvV8Test);

end.