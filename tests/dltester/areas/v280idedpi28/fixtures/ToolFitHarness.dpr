program ToolFitHarness;
{ IDEDPI28 (2.8): the windows of the separate programs that are built in code (rules editor and its dialogs, field repository, project
  setup, the question of DL Console), laid out for 96, 120, 144 and 192 dpi in two fonts, then moved to a monitor with each of the
  other scalings. A dialog is opened by its own public call: a timer measures it while it is modal and closes it.
  Args: <a folder without rule books>; its name says the look: dark (Verdana 11) or light (Segoe UI 9). One line "[PASS] id" or "[FAIL] id: faults" per check. }
{$APPTYPE CONSOLE}
uses
  Winapi.Windows, Winapi.Messages, Winapi.CommCtrl,
  System.SysUtils, System.Classes,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls,
  FitMeasure,
  DragLint.Plugin.WindowFit,
  DRagLint.UI.Theme,
  ConvRules.Model,
  ConvRules.Engine,
  ConvRules.EngineProgress,
  ConvRules.ConvertRun,
  ConvRules.RuleCatalog,
  ConvRules.RuleChains,
  ConvRules.ChainForm,
  ConvRules.CurationForm,
  ConvRules.EngineWait,
  ConvRules.GlyphForm,
  ConvRules.MainForm,
  ConvRules.MappingForm,
  ConvRules.Migrate,
  ConvRules.MigrateForm,
  ConvRules.QualifyFix,
  ConvRules.QualifyForm,
  ConvRules.RuleChooser,
  ConvRules.UnitPicker,
  DRagLint.FieldRepoEd.Form,
  DRagLint.FieldRepoEd.Reconcile,
  ProjectSetup.MainForm,
  DRagLint.Console.Confirm;

const
  POLL_MS = 10;
  { the engine wait window asks after this }
  ASK_MS  = 1;
  SHOW_MS = 1;
  LIMIT   = 9000;

type
  TNamed = class(TControl); { opens Caption }

  { Measures the modal window that is open, after its move to Target, and closes it. }
  TMeasurer = class
  strict private
    FTimer: TTimer;
    procedure Tick(pSender: TObject);
  public
    Start : Integer;
    Target: Integer;
    Seen  : Integer;
    Fault : string;
    { the wait window: measured when its question shows }
    Until_: string;
    Done  : Boolean;
    constructor Create;
    destructor Destroy; override;
  end;

var
  Measurer: TMeasurer;
  Folder  : string;
  Hook    : HHOOK;

{ Windows keeps a window as small as the screen, and 192 dpi needs more than many screens have. }
function NoLimit(pWnd: HWND; pMsg: UINT; pW: WPARAM; pL: LPARAM; pId, pData: UINT_PTR): LRESULT; stdcall;
begin
  Result:= DefSubclassProc(pWnd, pMsg, pW, pL);
  if pMsg = WM_GETMINMAXINFO then PMinMaxInfo(pL).ptMaxTrackSize:= Point(LIMIT, LIMIT);
end;

{ Every new window that is not a control gets NoLimit. }
function WatchNew(pCode: Integer; pW: WPARAM; pL: LPARAM): LRESULT; stdcall;
begin
  var Info: PCWPRetStruct:= PCWPRetStruct(pL);
  if (pCode = HC_ACTION) and (Info.message = WM_CREATE) and (GetWindowLong(Info.hwnd, GWL_STYLE) and WS_CHILD = 0) then
    SetWindowSubclass(Info.hwnd, @NoLimit, 1, 0);
  Result:= CallNextHookEx(Hook, pCode, pW, pL);
end;
{ The columns of the lists have room for their titles. }
function ColumnFaults(pParent: TWinControl): string;
begin
  Result:= '';
  for var I: Integer:= 0 to pParent.ControlCount - 1 do
    if pParent.Controls[I] is TListView then
    begin
      var L: TListView:= TListView(pParent.Controls[I]);
      if L.ViewStyle = vsReport then
        for var K: Integer:= 0 to L.Columns.Count - 1 do
          if (L.Columns[K].Width > 0) and (TextWidth(L, L.Columns[K].Caption) + 6 > L.Columns[K].Width) then
            Result:= Result + Format('column "%s" %d px, needs %d; ', [L.Columns[K].Caption, L.Columns[K].Width, TextWidth(L, L.Columns[K].Caption) + 6]);
    end
    else if pParent.Controls[I] is TWinControl then Result:= Result + ColumnFaults(TWinControl(pParent.Controls[I]));
end;

{ Every tab as the user sees it: it gets its size when he opens it. }
procedure OpenTabs(pParent: TWinControl);
begin
  for var I: Integer:= 0 to pParent.ControlCount - 1 do
    if pParent.Controls[I] is TPageControl then
    begin
      var Pages: TPageControl:= TPageControl(pParent.Controls[I]);
      for var K: Integer:= Pages.PageCount - 1 downto 0 do Pages.ActivePageIndex:= K;
    end
    else if pParent.Controls[I] is TWinControl then OpenTabs(TWinControl(pParent.Controls[I]));
end;

function FormFaults(pForm: TCustomForm; pTarget: Integer): string;
begin
  OpenTabs(pForm);
  Result:= '';
  if TForm(pForm).PixelsPerInch <> Measurer.Start then Result:= Format('starts at %d dpi; ', [TForm(pForm).PixelsPerInch]);
  if Measurer.Start <> pTarget then MoveToMonitorOf(pForm, pTarget);
  Application.ProcessMessages;
  OpenTabs(pForm);
  Result:= Result + Faults(pForm, pTarget) + ColumnFaults(pForm);
  if TForm(pForm).PixelsPerInch <> pTarget then Result:= Result + 'still at ' + TForm(pForm).PixelsPerInch.ToString + ' dpi';
end;

constructor TMeasurer.Create;
begin
  inherited;
  FTimer:= TTimer.Create(nil);
  FTimer.Interval:= POLL_MS;
  FTimer.OnTimer:= Tick;
end;

destructor TMeasurer.Destroy;
begin
  FTimer.Free;
  inherited;
end;

function HasVisible(pForm: TCustomForm; const pCaption: string): Boolean;
begin
  Result:= pCaption = '';
  for var I: Integer:= 0 to pForm.ControlCount - 1 do
    Result:= Result or (pForm.Controls[I].Visible and SameText(TNamed(pForm.Controls[I]).Caption, pCaption));
end;

procedure TMeasurer.Tick(pSender: TObject);
begin
  if Done then Exit;
  for var I: Integer:= 0 to Screen.CustomFormCount - 1 do
  begin
    var F: TCustomForm:= Screen.CustomForms[I];
    if not (fsModal in F.FormState) or not HasVisible(F, Until_) then Continue;
    FTimer.Enabled:= False;
    try
      Inc(Seen);
      try
        Fault:= FormFaults(F, Target);
      except
        on E: Exception do Fault:= E.ClassName + ': ' + E.Message;
      end;
    finally
      Done:= True;
      F.ModalResult:= mrCancel;
      FTimer.Enabled:= True;
    end;
    Exit;
  end;
end;

procedure Each(const pId: string; const pShow: TProc);
begin
  for var PPI: Integer in RESOLUTIONS do
    for var Other: Integer in RESOLUTIONS do
    begin
      StartOnMonitorOf(PPI);
      Measurer.Start:= PPI;
      Measurer.Target:= Other;
      Measurer.Seen:= 0;
      Measurer.Done:= False;
      Measurer.Fault:= 'the window did not open';
      try
        pShow();
      except
        on E: Exception do Measurer.Fault:= E.ClassName + ': ' + E.Message;
      end;
      Check(Format('%s, %s %d, %d to %d dpi', [pId, FontName, FontSize, PPI, Other]), Measurer.Fault);
    end;
end;

{ pWidth: of the window at 96 dpi; 0 = it is a dialog. }
procedure Main(pForm: TCustomForm; pWidth: Integer);
begin
  try
    { Windows cuts a new window to the screen before NoLimit is there: give it its own width }
    if pWidth > 0 then
    begin
      pForm.HandleNeeded;
      pForm.Width:= ScaleToFont(pForm, pWidth);
      if pForm.Width <> ScaleToFont(pForm, pWidth) then raise Exception.Create('the screen limits the window to ' + pForm.Width.ToString);
    end;
    pForm.Show;
    Measurer.Fault:= FormFaults(pForm, Measurer.Target);
  finally
    pForm.Free;
  end;
end;

procedure Dialogs;
begin
  Each('rule chains', procedure
    begin
      var Got: TArray<TRuleChain>;
      TChainForm.Run(nil, nil, Got);
    end);
  Each('curation', procedure begin TCurationForm.Execute(nil, '') end);
  Each('engine wait with its question', procedure
    begin
      var GaveUp: Boolean;
      Measurer.Until_:= 'Keep waiting';
      try
        RunWithWaitQuestion('Reading the properties of TLongComponentName', SHOW_MS, ASK_MS,
          function: string begin Result:= 'The engine still reads the library index. The first call after a new index takes up to two minutes. Keep waiting?' end,
          function(const pProgress: TProgressProc; const pCancel: TCancelToken): Integer
          begin
            while not Measurer.Done do Sleep(1);
            Result:= 0;
          end, GaveUp);
      finally
        Measurer.Until_:= '';
      end;
    end);
  Each('glyph', procedure
    begin
      var Opts: TGlyphDialogOptions:= Default(TGlyphDialogOptions);
      Opts.FromPath:= 'Glyph';
      Opts.ToPath:= 'OptionsImage.Glyph';
      Opts.CountTarget:= 'OptionsImage.NumGlyphs';
      var Add: Boolean;
      RunGlyphExprDialog(nil, Opts, Add);
    end);
  Each('mapping', procedure
    begin
      var Nodes: TArray<TRuleNode>:= nil;
      TMappingForm.EditMapping(nil, 'Colors', Nodes, nil, Default(TProptree), 'TcxGrid');
    end);
  Each('migrate', procedure
    begin
      var Pick: TMigratePick;
      TMigrateForm.Run(nil, 'OnActivate', 'OnActivate: TNotifyEvent', '#convert TOvcTable -> TcxGrid', True, '', 3, nil, Pick);
    end);
  Each('qualify', procedure
    begin
      var Fixes: TArray<TQualifyFix>;
      SetLength(Fixes, 1);
      Fixes[0]:= Default(TQualifyFix);
      Fixes[0].RuleLine:= 12;
      Fixes[0].Current:= 'TEdit';
      Fixes[0].Name:= 'TEdit';
      var Picks: TArray<TQualifyPick>;
      TQualifyForm.Run(nil, 'Sample.rules', Fixes, Picks);
    end);
  Each('rule chooser', procedure
    begin
      var Entry: TRuleCatalogEntry;
      TRuleChooserForm.Execute(nil, 'TOvcTable', nil, Entry);
    end);
  Each('unit picker', procedure
    begin
      var Name: string;
      TUnitPickerForm.Execute(nil, 'Add unit (#use)', '', psFrom, Default(TUnitPickSource), Name);
    end);
  Each('replacement units', procedure
    begin
      var Names: TArray<string>;
      TUnitPickerForm.ExecuteMulti(nil, 'Replacements for Forms', 'Forms', psTo, Default(TUnitPickSource), Names);
    end);
  Each('console question', procedure
    begin
      var Always: Boolean;
      var Owner: TForm:= TForm.CreateNew(nil);
      try
        ConfirmWrite(Owner, 'drag-lint index --project C:\Shop\Shop.dproj --db C:\Shop\_D-RAG\Shop.sqlite', 'This command writes the index of the project.', Always);
      finally
        Owner.Free;
      end;
    end);
end;

procedure MainWindows;
begin
  Each('rules editor', procedure begin Main(TConvRulesForm.Create(nil), 1600) end);
  Each('field repository', procedure
    begin
      var F: TRepoEditorForm:= TRepoEditorForm.CreateEditor(nil);
      var Pages: TPageControl:= nil;
      for var I: Integer:= 0 to F.ControlCount - 1 do
        if F.Controls[I] is TPageControl then Pages:= TPageControl(F.Controls[I]);
      var Sheet: TTabSheet:= TTabSheet.Create(F);
      Sheet.PageControl:= Pages;
      TReconcileView.CreateOn(Sheet, '');
      Main(F, 1080);
    end);
  Each('project setup', procedure begin Main(TSetupForm.CreateSetup(nil, ''), 0) end);
end;

procedure All(pMode: TDLThemeMode; const pFont: string; pSize: Integer);
begin
  FontName:= pFont;
  FontSize:= pSize;
  var Spec: TDLFontSpec;
  Spec.Name:= pFont;
  Spec.Size:= pSize;
  TDLTheme.ForceMode(pMode);
  TDLTheme.ForceUiFont(Spec);
  Dialogs;
  MainWindows;
end;

begin
  if OnOwnDesktop then Exit;
  SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
  Application.Initialize;
  Folder:= ParamStr(1);
  GEditorRulesFolderArg:= Folder;
  Hook:= SetWindowsHookEx(WH_CALLWNDPROCRET, @WatchNew, 0, GetCurrentThreadId);
  Measurer:= TMeasurer.Create;
  try
    if Folder.EndsWith('dark') then All(dtmDark, 'Verdana', 11) else All(dtmLight, 'Segoe UI', 9);
  except
    on E: Exception do Check('harness ran to its end', E.ClassName + ': ' + E.Message);
  end;
  Measurer.Free;
  UnhookWindowsHookEx(Hook);
  Writeln('FAILED: ', Failed);
  if Failed > 0 then Halt(1);
end.