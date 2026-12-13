unit DLT.T4fs7.FormsCsvV6;

/// <summary>Twin of run_forms_csv_v6.ps1: forms-csv v6 guard on the formsmap-v6 fixture: the menu path strings, control, handler, launching routine, modality (and the reason when it stays '?'), the Before-you-start hints of every hop, the other-ways-in count and the Confidence of every row (20 rows); a popup form declared in the project's _D-RAG\drag-lint-project.json with two bad entries skipped with their own stderr line; no popup form hard-coded in the engine's forms units; a broken or popupForms-less project json never stops the CSV.</summary>
/// <remarks>Same 101 checks as the runner (1:1). The repo fixture tests\fixtures\formsmap-v6 is copied into a scratch folder (the popup json is written into the copy, so the repo carries no _D-RAG folder), indexed into a scratch DB; forms-csv is a spawned CLI call with --output (stderr merged as the runner's 2>&1); the footer's algorithm number is read from src\forms\DRagLint.FormsMap.pas. No real DB (the runner's blocker was only the _D-RAG folder name). Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_forms_csv_v6.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7FormsCsvV6Test = class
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
    procedure T1FormsCsvV6Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4fs7.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;



procedure TDLT4fs7FormsCsvV6Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7-fcv6');
  try
    var PopupJson: string:= '{ "ownRoots": ["."], "popupForms": [ { "note": "no form here" }, { "form": 5, "note": "form is a number" }, { "form": "frmPopup6", "note": "popup via TPopupHost6 (right-click a grid > Layout)" } ] }';
    var Dir: string:= TT4s7.PrepFixture(Fx, 'tests\fixtures\formsmap-v6', 'fx', PopupJson);
    var Db: string:= TT4fDb.Guard(Fx.P('fixture6.sqlite'));
    var Out: string:= Fx.P('forms6.csv');
    var Hard: Integer:= 0;
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('src\forms'), '*.pas') do
      if TRegEx.IsMatch(TFile.ReadAllText(F, TEncoding.ANSI), 'frmgridlayout|TGridMenuPopup|KnownPopupForms', [roIgnoreCase]) then
        Inc(Hard);
    FRec.Add('no hard-coded popup form in src\forms', Hard = 0, 'files=' + IntToStr(Hard));
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Dir, '--db', Db]);
    FRec.Add('index fixture exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    var Fc: TDLProcResult:= TT3.Go(Fx, ['forms-csv', '--project', Dir + '\Demo6.dproj', '--db', Db, '--output', Out]);
    FRec.Add('forms-csv exits 0', Fc.ExitCode = 0, 'exit=' + IntToStr(Fc.ExitCode));
    var Err: string:= Fc.Both.Replace(#13#10, ' | ');
    FRec.Add('popupForms: entry without form skipped on stderr', TRegEx.Matches(Fc.Both, '(?m)^.*entry has no "form".*$').Count = 1, Err);
    FRec.Add('popupForms: non-string form skipped on stderr', TRegEx.Matches(Fc.Both, '(?m)^.*"form" is not a string.*$').Count = 1, Err);
    FRec.Add('csv exists', TFile.Exists(Out));
    var Raw: string:= TFile.ReadAllText(Out, TEncoding.UTF8);
    FRec.Add('rows are CRLF-terminated', Raw.EndsWith(#13#10) and not TRegEx.IsMatch(Raw, '[^'#13']'#10), 'length ' + IntToStr(Length(Raw)));
    var Csv: TT7Csv:= TT7Csv.Create(Raw);
    try
      FRec.Add('v6 header is row 1', Csv.Header = '#,Form,Unit,How to open,Click,Control type,Handler,Opened by,Modal,Before you start,Other ways in,Confidence,Tester result,Notes,Launch proof,Proved launch path,Unproved reason', Csv.Header);
      var Algo: string:= TRegEx.Match(TFile.ReadAllText(TDLPaths.Repo('src\forms\DRagLint.FormsMap.pas'), TEncoding.ANSI), 'FORMS_CSV_ALGORITHM\s*=\s*''(\d+)''').Groups[1].Value;
      FRec.Add('FORMS_CSV_ALGORITHM read from FormsMap.pas', Algo <> '', 'got [' + Algo + ']');
      FRec.Add('footer names the current algorithm', (Algo <> '') and TRegEx.IsMatch(Csv.Footer, '^,{13}"# forms-csv algorithm v' + Algo + ' \|'), Csv.Footer);
      FRec.Add('20 data rows', Csv.RowCount = 20, 'got ' + IntToStr(Csv.RowCount));  // dl:ok magic-literal@b7a5 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add('frmMain6 How to open', Csv.CellIs('frmMain6', 'How to open', 'Main form (opens at startup)'), 'want [Main form (opens at startup)] got [' + Csv.Got('frmMain6', 'How to open') + ']');
      FRec.Add('frmMain6 Confidence', Csv.CellIs('frmMain6', 'Confidence', 'traced'), 'want [traced] got [' + Csv.Got('frmMain6', 'Confidence') + ']');
      FRec.Add('frmGroups6 Unit', Csv.CellIs('frmGroups6', 'Unit', 'uGroups6'), 'want [uGroups6] got [' + Csv.Got('frmGroups6', 'Unit') + ']');
      FRec.Add('frmGroups6 How to open', Csv.CellIs('frmGroups6', 'How to open', 'Main menu: Setup > Groups > Assign Groups'), 'want [Main menu: Setup > Groups > Assign Groups] got [' + Csv.Got('frmGroups6', 'How to open') + ']');
      FRec.Add('frmGroups6 Click', Csv.CellIs('frmGroups6', 'Click', 'Assign Groups'), 'want [Assign Groups] got [' + Csv.Got('frmGroups6', 'Click') + ']');
      FRec.Add('frmGroups6 Control type', Csv.CellIs('frmGroups6', 'Control type', 'TMenuItem'), 'want [TMenuItem] got [' + Csv.Got('frmGroups6', 'Control type') + ']');
      FRec.Add('frmGroups6 Handler', Csv.CellIs('frmGroups6', 'Handler', 'TfrmMain6.mnuAssignGroupsClick'), 'want [TfrmMain6.mnuAssignGroupsClick] got [' + Csv.Got('frmGroups6', 'Handler') + ']');
      FRec.Add('frmGroups6 Opened by', Csv.CellIs('frmGroups6', 'Opened by', 'uHelpers6.OpenAssignGroups'), 'want [uHelpers6.OpenAssignGroups] got [' + Csv.Got('frmGroups6', 'Opened by') + ']');
      FRec.Add('frmGroups6 Modal', Csv.CellIs('frmGroups6', 'Modal', 'Yes'), 'want [Yes] got [' + Csv.Got('frmGroups6', 'Modal') + ']');
      FRec.Add('frmGroups6 Before you start', Csv.CellIs('frmGroups6', 'Before you start', 'frmMain6: select a row in qryItems first (the handler reads qryItems.FieldByName)'), 'want [frmMain6: select a row in qryItems first (the handler reads qryItems.FieldByName)] got [' + Csv.Got('frmGroups6', 'Before you start') + ']');
      FRec.Add('frmGroups6 Other ways in', Csv.CellIs('frmGroups6', 'Other ways in', '0'), 'want [0] got [' + Csv.Got('frmGroups6', 'Other ways in') + ']');
      FRec.Add('frmGroups6 Confidence', Csv.CellIs('frmGroups6', 'Confidence', 'traced'), 'want [traced] got [' + Csv.Got('frmGroups6', 'Confidence') + ']');
      FRec.Add('frmGroups6 Notes', Csv.CellIs('frmGroups6', 'Notes', 'found by: index'), 'want [found by: index] got [' + Csv.Got('frmGroups6', 'Notes') + ']');
      FRec.Add('frmGroupEdit6 How to open', Csv.CellIs('frmGroupEdit6', 'How to open', 'Main menu: Setup > Groups > Assign Groups -> in frmGroups6: Edit Group'), 'want [Main menu: Setup > Groups > Assign Groups -> in frmGroups6: Edit Group] got [' + Csv.Got('frmGroupEdit6', 'How to open') + ']');
      FRec.Add('frmGroupEdit6 Click', Csv.CellIs('frmGroupEdit6', 'Click', 'Edit Group'), 'want [Edit Group] got [' + Csv.Got('frmGroupEdit6', 'Click') + ']');
      FRec.Add('frmGroupEdit6 Control type', Csv.CellIs('frmGroupEdit6', 'Control type', 'TButton'), 'want [TButton] got [' + Csv.Got('frmGroupEdit6', 'Control type') + ']');
      FRec.Add('frmGroupEdit6 Handler', Csv.CellIs('frmGroupEdit6', 'Handler', 'TfrmGroups6.btnEditGroupClick'), 'want [TfrmGroups6.btnEditGroupClick] got [' + Csv.Got('frmGroupEdit6', 'Handler') + ']');
      FRec.Add('frmGroupEdit6 Confidence', Csv.CellIs('frmGroupEdit6', 'Confidence', 'traced'), 'want [traced] got [' + Csv.Got('frmGroupEdit6', 'Confidence') + ']');
      FRec.Add('frmGroupEdit6 Before you start', Csv.CellIs('frmGroupEdit6', 'Before you start', 'frmMain6: select a row in qryItems first (the handler reads qryItems.FieldByName); frmGroups6: select an item in lbGroups first (the handler reads lbGroups.ItemIndex)'), 'want [frmMain6: select a row in qryItems first (the handler reads qryItems.FieldByName); frmGroups6: select an item in lbGroups first (the handler reads lbGroups.ItemIndex)] got [' + Csv.Got('frmGroupEdit6', 'Before you start') + ']');
      FRec.Add('frmEdit6 How to open', Csv.CellIs('frmEdit6', 'How to open', 'Main menu: Edit > Edit Item'), 'want [Main menu: Edit > Edit Item] got [' + Csv.Got('frmEdit6', 'How to open') + ']');
      FRec.Add('frmEdit6 Click', Csv.CellIs('frmEdit6', 'Click', 'Edit Item'), 'want [Edit Item] got [' + Csv.Got('frmEdit6', 'Click') + ']');
      FRec.Add('frmEdit6 Handler', Csv.CellIs('frmEdit6', 'Handler', 'TfrmMain6.btnEditItemClick'), 'want [TfrmMain6.btnEditItemClick] got [' + Csv.Got('frmEdit6', 'Handler') + ']');
      FRec.Add('frmEdit6 Opened by', Csv.CellIs('frmEdit6', 'Opened by', 'TfrmMain6.btnEditItemClick'), 'want [TfrmMain6.btnEditItemClick] got [' + Csv.Got('frmEdit6', 'Opened by') + ']');
      FRec.Add('frmEdit6 Modal', Csv.CellIs('frmEdit6', 'Modal', 'Yes'), 'want [Yes] got [' + Csv.Got('frmEdit6', 'Modal') + ']');
      FRec.Add('frmEdit6 Before you start', Csv.CellIs('frmEdit6', 'Before you start', 'frmMain6: select a row in qryItems first (the handler reads qryItems.FieldByName)'), 'want [frmMain6: select a row in qryItems first (the handler reads qryItems.FieldByName)] got [' + Csv.Got('frmEdit6', 'Before you start') + ']');
      FRec.Add('frmEdit6 Other ways in', Csv.CellIs('frmEdit6', 'Other ways in', '1'), 'want [1] got [' + Csv.Got('frmEdit6', 'Other ways in') + ']');
      FRec.Add('frmEdit6 Confidence', Csv.CellIs('frmEdit6', 'Confidence', 'traced'), 'want [traced] got [' + Csv.Got('frmEdit6', 'Confidence') + ']');
      FRec.Add('frmEdit6 Notes', Csv.CellIs('frmEdit6', 'Notes', 'found by: index; also: Tab ''Data'' > Edit Item'), 'want [found by: index; also: Tab ''Data'' > Edit Item] got [' + Csv.Got('frmEdit6', 'Notes') + ']');
      FRec.Add('frmReports6 How to open', Csv.CellIs('frmReports6', 'How to open', 'Tab ''Reports'' > Run Reports'), 'want [Tab ''Reports'' > Run Reports] got [' + Csv.Got('frmReports6', 'How to open') + ']');
      FRec.Add('frmReports6 Click', Csv.CellIs('frmReports6', 'Click', 'Run Reports'), 'want [Run Reports] got [' + Csv.Got('frmReports6', 'Click') + ']');
      FRec.Add('frmReports6 Control type', Csv.CellIs('frmReports6', 'Control type', 'TButton'), 'want [TButton] got [' + Csv.Got('frmReports6', 'Control type') + ']');
      FRec.Add('frmReports6 Handler', Csv.CellIs('frmReports6', 'Handler', 'TfrmMain6.actReportsExecute'), 'want [TfrmMain6.actReportsExecute] got [' + Csv.Got('frmReports6', 'Handler') + ']');
      FRec.Add('frmReports6 Modal', Csv.CellIs('frmReports6', 'Modal', 'No'), 'want [No] got [' + Csv.Got('frmReports6', 'Modal') + ']');
      FRec.Add('frmReports6 Confidence', Csv.CellIs('frmReports6', 'Confidence', 'traced'), 'want [traced] got [' + Csv.Got('frmReports6', 'Confidence') + ']');
      FRec.Add('frmLog6 How to open', Csv.CellIs('frmLog6', 'How to open', 'Main menu: Setup > Groups > Assign Groups -> in frmGroups6: [lbGroups] (double-click)'), 'want [Main menu: Setup > Groups > Assign Groups -> in frmGroups6: [lbGroups] (double-click)] got [' + Csv.Got('frmLog6', 'How to open') + ']');
      FRec.Add('frmLog6 Click', Csv.CellIs('frmLog6', 'Click', '[lbGroups] (double-click)'), 'want [[lbGroups] (double-click)] got [' + Csv.Got('frmLog6', 'Click') + ']');
      FRec.Add('frmLog6 Control type', Csv.CellIs('frmLog6', 'Control type', 'TListBox'), 'want [TListBox] got [' + Csv.Got('frmLog6', 'Control type') + ']');
      FRec.Add('frmLog6 Handler', Csv.CellIs('frmLog6', 'Handler', 'TfrmGroups6.lbGroupsDblClick'), 'want [TfrmGroups6.lbGroupsDblClick] got [' + Csv.Got('frmLog6', 'Handler') + ']');
      FRec.Add('frmLog6 Opened by', Csv.CellIs('frmLog6', 'Opened by', 'TfrmGroups6.actOpenLogExecute'), 'want [TfrmGroups6.actOpenLogExecute] got [' + Csv.Got('frmLog6', 'Opened by') + ']');
      FRec.Add('frmLog6 Modal', Csv.CellIs('frmLog6', 'Modal', 'No'), 'want [No] got [' + Csv.Got('frmLog6', 'Modal') + ']');
      FRec.Add('frmLog6 Confidence', Csv.CellIs('frmLog6', 'Confidence', 'traced'), 'want [traced] got [' + Csv.Got('frmLog6', 'Confidence') + ']');
      FRec.Add('frmNag6 How to open', Csv.CellIs('frmNag6', 'How to open', '(no control: TfrmMain6.DoNagTimer)'), 'want [(no control: TfrmMain6.DoNagTimer)] got [' + Csv.Got('frmNag6', 'How to open') + ']');
      FRec.Add('frmNag6 Click', Csv.CellIs('frmNag6', 'Click', ''), 'want [] got [' + Csv.Got('frmNag6', 'Click') + ']');
      FRec.Add('frmNag6 Handler', Csv.CellIs('frmNag6', 'Handler', 'TfrmMain6.DoNagTimer'), 'want [TfrmMain6.DoNagTimer] got [' + Csv.Got('frmNag6', 'Handler') + ']');
      FRec.Add('frmNag6 Modal', Csv.CellIs('frmNag6', 'Modal', 'Yes'), 'want [Yes] got [' + Csv.Got('frmNag6', 'Modal') + ']');
      FRec.Add('frmNag6 Confidence', Csv.CellIs('frmNag6', 'Confidence', 'handler-only'), 'want [handler-only] got [' + Csv.Got('frmNag6', 'Confidence') + ']');
      FRec.Add('frmNag6 Notes', Csv.CellIs('frmNag6', 'Notes', 'found by: index; DoNagTimer is not bound to any control in uMain6.dfm (assigned in code?)'), 'want [found by: index; DoNagTimer is not bound to any control in uMain6.dfm (assigned in code?)] got [' + Csv.Got('frmNag6', 'Notes') + ']');
      FRec.Add('frmLonely6 How to open', Csv.CellIs('frmLonely6', 'How to open', '(no path from frmMain6)'), 'want [(no path from frmMain6)] got [' + Csv.Got('frmLonely6', 'How to open') + ']');
      FRec.Add('frmLonely6 Confidence', Csv.CellIs('frmLonely6', 'Confidence', 'unresolved'), 'want [unresolved] got [' + Csv.Got('frmLonely6', 'Confidence') + ']');
      FRec.Add('frmLonely6 Notes', Csv.CellIs('frmLonely6', 'Notes', 'no caller found (index or text scan)'), 'want [no caller found (index or text scan)] got [' + Csv.Got('frmLonely6', 'Notes') + ']');
      FRec.Add('frmPopup6 Confidence', Csv.CellIs('frmPopup6', 'Confidence', 'unresolved'), 'want [unresolved] got [' + Csv.Got('frmPopup6', 'Confidence') + ']');
      FRec.Add('frmPopup6 Notes', Csv.CellIs('frmPopup6', 'Notes', 'popup via TPopupHost6 (right-click a grid > Layout)'), 'want [popup via TPopupHost6 (right-click a grid > Layout)] got [' + Csv.Got('frmPopup6', 'Notes') + ']');
      FRec.Add('frmImport6 How to open', Csv.CellIs('frmImport6', 'How to open', 'Tab ''More'' > Import'), 'want [Tab ''More'' > Import] got [' + Csv.Got('frmImport6', 'How to open') + ']');
      FRec.Add('frmImport6 Handler', Csv.CellIs('frmImport6', 'Handler', 'TfrmMain6.btnImportClick'), 'want [TfrmMain6.btnImportClick] got [' + Csv.Got('frmImport6', 'Handler') + ']');
      FRec.Add('frmImport6 Opened by', Csv.CellIs('frmImport6', 'Opened by', 'TImportVM6.OpenImport'), 'want [TImportVM6.OpenImport] got [' + Csv.Got('frmImport6', 'Opened by') + ']');
      FRec.Add('frmImport6 Modal', Csv.CellIs('frmImport6', 'Modal', 'Yes'), 'want [Yes] got [' + Csv.Got('frmImport6', 'Modal') + ']');
      FRec.Add('frmImport6 Before you start', Csv.CellIs('frmImport6', 'Before you start', 'frmMain6: it refuses with "Connect to a source first" until that is set up'), 'want [frmMain6: it refuses with "Connect to a source first" until that is set up] got [' + Csv.Got('frmImport6', 'Before you start') + ']');
      FRec.Add('frmImport6 Notes', Csv.CellIs('frmImport6', 'Notes', 'found by: index; via uImportVM6.IImportVM6.OpenImport (interface dispatch)'), 'want [found by: index; via uImportVM6.IImportVM6.OpenImport (interface dispatch)] got [' + Csv.Got('frmImport6', 'Notes') + ']');
      FRec.Add('frmMdi6 Modal', Csv.CellIs('frmMdi6', 'Modal', 'No'), 'want [No] got [' + Csv.Got('frmMdi6', 'Modal') + ']');
      FRec.Add('frmMdi6 Notes', Csv.CellIs('frmMdi6', 'Notes', 'found by: index; modal from uMdi6.dfm: FormStyle = fsMDIChild'), 'want [found by: index; modal from uMdi6.dfm: FormStyle = fsMDIChild] got [' + Csv.Got('frmMdi6', 'Notes') + ']');
      FRec.Add('frmPanel6 Modal', Csv.CellIs('frmPanel6', 'Modal', 'No'), 'want [No] got [' + Csv.Got('frmPanel6', 'Modal') + ']');
      FRec.Add('frmPanel6 Notes', Csv.CellIs('frmPanel6', 'Notes', 'found by: index; modal from uPanel6.dfm: Visible = True'), 'want [found by: index; modal from uPanel6.dfm: Visible = True] got [' + Csv.Got('frmPanel6', 'Notes') + ']');
      FRec.Add('frmSerial6 Opened by', Csv.CellIs('frmSerial6', 'Opened by', 'TfrmMain6.btnSerialClick'), 'want [TfrmMain6.btnSerialClick] got [' + Csv.Got('frmSerial6', 'Opened by') + ']');
      FRec.Add('frmSerial6 Modal', Csv.CellIs('frmSerial6', 'Modal', 'Yes'), 'want [Yes] got [' + Csv.Got('frmSerial6', 'Modal') + ']');
      FRec.Add('frmSerial6 Before you start', Csv.CellIs('frmSerial6', 'Before you start', 'frmMain6: it refuses with "Add an item before defining serial numbers" until that is set up'), 'want [frmMain6: it refuses with "Add an item before defining serial numbers" until that is set up] got [' + Csv.Got('frmSerial6', 'Before you start') + ']');
      FRec.Add('frmSerial6 Notes', Csv.CellIs('frmSerial6', 'Notes', 'found by: index'), 'want [found by: index] got [' + Csv.Got('frmSerial6', 'Notes') + ']');
      FRec.Add('frmCache6 Modal', Csv.CellIs('frmCache6', 'Modal', '?'), 'want [?] got [' + Csv.Got('frmCache6', 'Modal') + ']');
      FRec.Add('frmCache6 Notes', Csv.CellIs('frmCache6', 'Notes', 'found by: index; modal unknown: TfrmMain6.btnCacheClick creates frmCache6 but does not show it there'), 'want [found by: index; modal unknown: TfrmMain6.btnCacheClick creates frmCache6 but does not show it there] got [' + Csv.Got('frmCache6', 'Notes') + ']');
      FRec.Add('frmArchive6 Modal', Csv.CellIs('frmArchive6', 'Modal', 'Yes'), 'want [Yes] got [' + Csv.Got('frmArchive6', 'Modal') + ']');
      FRec.Add('frmArchive6 Before you start', Csv.CellIs('frmArchive6', 'Before you start', 'frmMain6: it refuses with "Nothing to archive" until that is set up'), 'want [frmMain6: it refuses with "Nothing to archive" until that is set up] got [' + Csv.Got('frmArchive6', 'Before you start') + ']');
      FRec.Add('frmAfter6 Opened by', Csv.CellIs('frmAfter6', 'Opened by', 'uHelpers6.OpenAfter6'), 'want [uHelpers6.OpenAfter6] got [' + Csv.Got('frmAfter6', 'Opened by') + ']');
      FRec.Add('frmAfter6 Before you start', Csv.CellIs('frmAfter6', 'Before you start', 'frmMain6: it refuses with "Load items first" until that is set up'), 'want [frmMain6: it refuses with "Load items first" until that is set up] got [' + Csv.Got('frmAfter6', 'Before you start') + ']');
      FRec.Add('frmBoth6 Modal', Csv.CellIs('frmBoth6', 'Modal', '?'), 'want [?] got [' + Csv.Got('frmBoth6', 'Modal') + ']');
      FRec.Add('frmBoth6 Notes', Csv.CellIs('frmBoth6', 'Notes', 'found by: index; modal unknown: shown both modally and modelessly'), 'want [found by: index; modal unknown: shown both modally and modelessly] got [' + Csv.Got('frmBoth6', 'Notes') + ']');
      FRec.Add('frmWith6 Modal', Csv.CellIs('frmWith6', 'Modal', '?'), 'want [?] got [' + Csv.Got('frmWith6', 'Modal') + ']');
      FRec.Add('frmWith6 Notes', Csv.CellIs('frmWith6', 'Notes', 'found by: index; modal unknown: TfrmMain6.btnWithClick creates frmWith6 but does not show it there'), 'want [found by: index; modal unknown: TfrmMain6.btnWithClick creates frmWith6 but does not show it there] got [' + Csv.Got('frmWith6', 'Notes') + ']');
      FRec.Add('frmSelf6 Modal', Csv.CellIs('frmSelf6', 'Modal', 'No'), 'want [No] got [' + Csv.Got('frmSelf6', 'Modal') + ']');
      FRec.Add('frmSelf6 Notes', Csv.CellIs('frmSelf6', 'Notes', 'found by: index'), 'want [found by: index] got [' + Csv.Got('frmSelf6', 'Notes') + ']');
      FRec.Add('frmWithOk6 Modal', Csv.CellIs('frmWithOk6', 'Modal', 'Yes'), 'want [Yes] got [' + Csv.Got('frmWithOk6', 'Modal') + ']');
      FRec.Add('no row says ? without a reason', Csv.CountCol('Modal', '?') = Csv.CountColRx('Notes', 'modal unknown: '), 'modal ? rows=' + IntToStr(Csv.CountCol('Modal', '?')));
      FRec.Add('positive control: Tester result blank on all rows', (Csv.CountCol('Tester result', '') = Csv.RowCount) and (Csv.RowCount > 0));
      FRec.Add('positive control: a nested menu path is present', Csv.CountColRx('How to open', '^Main menu: .* > .* > .*') >= 1);
      // a broken drag-lint-project.json never stops the CSV: re-run on the same index
      var Cases: TArray<string>:= ['malformed json', 'no popupForms key'];
      var Jsons: TArray<string>:= ['{ "popupForms": [ { "form": ', '{ "ownRoots": ["."] }'];
      for var K: Integer:= 0 to 1 do
      begin
        TFile.WriteAllText(Dir + '\_D-RAG\drag-lint-project.json', Jsons[K], TEncoding.ASCII);
        var Out2: string:= Fx.P('forms6-' + IntToStr(K) + '.csv');
        var R2: TDLProcResult:= TT3.Go(Fx, ['forms-csv', '--project', Dir + '\Demo6.dproj', '--db', Db, '--output', Out2]);
        var C2: TT7Csv:= TT7Csv.Create(if TFile.Exists(Out2) then TFile.ReadAllText(Out2, TEncoding.UTF8) else '');
        try
          FRec.Add(Cases[K] + ': forms-csv exits 0', R2.ExitCode = 0, 'exit=' + IntToStr(R2.ExitCode));
          FRec.Add(Cases[K] + ': CSV still has every row', C2.RowCount = Csv.RowCount, 'got ' + IntToStr(C2.RowCount));
          FRec.Add(Cases[K] + ': frmPopup6 Notes', C2.CellIs('frmPopup6', 'Notes', 'no caller found (index or text scan)'), 'got [' + C2.Got('frmPopup6', 'Notes') + ']');
          FRec.Add(Cases[K] + ': stderr line iff malformed', TRegEx.IsMatch(R2.Both, 'popupForms" ignored') = (K = 0), R2.Both.Replace(#13#10, ' | '));
        finally
          C2.Free;
        end;
      end;
    finally
      Csv.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs7FormsCsvV6Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs7FormsCsvV6Test.T1FormsCsvV6Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FormsCsvV6Check', ['no hard-coded popup form in src\forms',
    'index fixture exits 0',
    'forms-csv exits 0',
    'popupForms: entry without form skipped on stderr',
    'popupForms: non-string form skipped on stderr',
    'csv exists',
    'rows are CRLF-terminated',
    'v6 header is row 1',
    'FORMS_CSV_ALGORITHM read from FormsMap.pas',
    'footer names the current algorithm',
    '20 data rows',
    'frmMain6 How to open',
    'frmMain6 Confidence',
    'frmGroups6 Unit',
    'frmGroups6 How to open',
    'frmGroups6 Click',
    'frmGroups6 Control type',
    'frmGroups6 Handler',
    'frmGroups6 Opened by',
    'frmGroups6 Modal',
    'frmGroups6 Before you start',
    'frmGroups6 Other ways in',
    'frmGroups6 Confidence',
    'frmGroups6 Notes',
    'frmGroupEdit6 How to open',
    'frmGroupEdit6 Click',
    'frmGroupEdit6 Control type',
    'frmGroupEdit6 Handler',
    'frmGroupEdit6 Confidence',
    'frmGroupEdit6 Before you start',
    'frmEdit6 How to open',
    'frmEdit6 Click',
    'frmEdit6 Handler',
    'frmEdit6 Opened by',
    'frmEdit6 Modal',
    'frmEdit6 Before you start',
    'frmEdit6 Other ways in',
    'frmEdit6 Confidence',
    'frmEdit6 Notes',
    'frmReports6 How to open',
    'frmReports6 Click',
    'frmReports6 Control type',
    'frmReports6 Handler',
    'frmReports6 Modal',
    'frmReports6 Confidence',
    'frmLog6 How to open',
    'frmLog6 Click',
    'frmLog6 Control type',
    'frmLog6 Handler',
    'frmLog6 Opened by',
    'frmLog6 Modal',
    'frmLog6 Confidence',
    'frmNag6 How to open',
    'frmNag6 Click',
    'frmNag6 Handler',
    'frmNag6 Modal',
    'frmNag6 Confidence',
    'frmNag6 Notes',
    'frmLonely6 How to open',
    'frmLonely6 Confidence',
    'frmLonely6 Notes',
    'frmPopup6 Confidence',
    'frmPopup6 Notes',
    'frmImport6 How to open',
    'frmImport6 Handler',
    'frmImport6 Opened by',
    'frmImport6 Modal',
    'frmImport6 Before you start',
    'frmImport6 Notes',
    'frmMdi6 Modal',
    'frmMdi6 Notes',
    'frmPanel6 Modal',
    'frmPanel6 Notes',
    'frmSerial6 Opened by',
    'frmSerial6 Modal',
    'frmSerial6 Before you start',
    'frmSerial6 Notes',
    'frmCache6 Modal',
    'frmCache6 Notes',
    'frmArchive6 Modal',
    'frmArchive6 Before you start',
    'frmAfter6 Opened by',
    'frmAfter6 Before you start',
    'frmBoth6 Modal',
    'frmBoth6 Notes',
    'frmWith6 Modal',
    'frmWith6 Notes',
    'frmSelf6 Modal',
    'frmSelf6 Notes',
    'frmWithOk6 Modal',
    'no row says ? without a reason',
    'positive control: Tester result blank on all rows',
    'positive control: a nested menu path is present',
    'malformed json: forms-csv exits 0',
    'malformed json: CSV still has every row',
    'malformed json: frmPopup6 Notes',
    'malformed json: stderr line iff malformed',
    'no popupForms key: forms-csv exits 0',
    'no popupForms key: CSV still has every row',
    'no popupForms key: frmPopup6 Notes',
    'no popupForms key: stderr line iff malformed']);
  TDUnitX.RegisterTestFixture(TDLT4fs7FormsCsvV6Test);

end.