program RuleListHarness;
{ OPTIONS311 (2.11): the rule list of the Lint rules page on a desktop of its own, without an engine and without an IDE. The area
  v311options builds it against a copy of the page whose private part is public.
  Args: <rules --json output>; the projects it makes go into the folder work beside that file.
  The environment variable RULELIST_PICTURES names a folder for pictures. One line "[PASS] id" or "[FAIL] id: why" per check. }
{$APPTYPE CONSOLE}
uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Generics.Collections, System.StrUtils, System.Classes, System.Types, System.Math, System.IOUtils, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Imaging.pngimage,
  FitMeasure,
  DRagLint.UI.Theme,
  DRagLint.Lint.Config,
  DragLint.Plugin.HostContext,
  DragLint.Plugin.WindowFit,
  DragLint.Plugin.RuleListModel,
  DragLint.Plugin.RuleList,
  DragLint.Plugin.RuleDetails,
  DragLint.Plugin.LintOptionsFrame;

const
  CONFIG_NAME = 'drag-lint-lint.json';
  { spaces and order as no program writes them: the bytes show whether the file was written }
  USER_RULES  = '{ "disabled" : ["with-statement"],  "enabled":["trailing-whitespace"] ,"thresholds":{"method-too-long":77}}';
  OPEN_MS     = 300; { the best of five: the others wait for a busy machine }
  OPENINGS    = 5;
  LETTER_MS   = 50;  { the middle one of all letters: a single one can wait for a busy machine }
  SLOWEST_MS  = 250;
  MANY_RULES  = 900;

type
  TFakeHost = class(TInterfacedObject, IDLHostContext)
  public
    function ActiveProjectDir: string;
    function ShowRuleCatalog: Boolean;
  end;

  TQuietPage = class(TLintOptionsFrame)
  protected
    procedure TellUser(const pText: string); override;
    function AskUser(const pText: string): Boolean; override;
  end;

  THackControl = class(TControl);

  THostForm = class(TForm)
  strict private
    procedure WMGetMinMaxInfo(var pMsg: TWMGetMinMaxInfo); message WM_GETMINMAXINFO;
  public
    Page: TQuietPage;
    constructor CreateAt(pPPI, pWidth, pHeight: Integer);
  end;

var
  ProjDir, Catalog, Told: string;

function TFakeHost.ActiveProjectDir: string;
begin
  Result:= ProjDir;
end;

function TFakeHost.ShowRuleCatalog: Boolean;
begin
  Result:= False;
end;

procedure TQuietPage.TellUser(const pText: string);
begin
  Told:= Told + pText;
end;

function TQuietPage.AskUser(const pText: string): Boolean;
begin
  Told:= Told + pText;
  Result:= True;
end;

procedure Expect(const pId: string; pOk: Boolean; const pDetail: string = '');
begin
  Check(pId, if pOk then '' else 'not so. ' + pDetail);
end;

{ Windows keeps a window as small as the screen, and 192 dpi needs more than many screens have. }
procedure THostForm.WMGetMinMaxInfo(var pMsg: TWMGetMinMaxInfo);
begin
  inherited;
  pMsg.MinMaxInfo.ptMaxTrackSize:= Point(8000, 8000);
end;

constructor THostForm.CreateAt(pPPI, pWidth, pHeight: Integer);
begin
  inherited CreateScaledNew(nil, pPPI);
  Position:= poDesigned;
  ClientWidth := ScaleValue(pWidth);
  ClientHeight:= ScaleValue(pHeight);
  Font.Name:= 'Segoe UI';
  Font.Height:= -MulDiv(9, pPPI, 72);
  Show;
  Page:= TQuietPage.CreatePage(Self, Self, pPPI);
  EmbedForm(Page, Self);
  Page.ShowCatalog(0, Catalog);
  Update;
end;

procedure NewProject(const pName, pText: string);
begin
  ProjDir:= TPath.Combine(ExtractFilePath(ParamStr(1)) + 'work', pName);
  TDirectory.CreateDirectory(ProjDir);
  if pText <> '' then TFile.WriteAllText(TPath.Combine(ProjDir, CONFIG_NAME), pText, TEncoding.ASCII);
end;

function ConfigText: string;
begin
  var Path: string:= TPath.Combine(ProjDir, CONFIG_NAME);
  Result:= if TFile.Exists(Path) then TFile.ReadAllText(Path) else '';
end;

procedure Press(pControl: TWinControl; pKey: Word);
begin
  pControl.Perform(WM_KEYDOWN, pKey, 0);
  pControl.Perform(WM_KEYUP, pKey, 0);
end;

{ ---- opening, searching, switching ---- }

{ The catalog with enough more rules to have 900. }
function BigCatalog(const pJSON: string): string;
begin
  Result:= pJSON;
  var Model: TRuleListModel:= TRuleListModel.Create;
  try
    var More: string:= '';
    for var I: Integer:= Model.LoadCatalog(pJSON) + 1 to MANY_RULES do
      More:= More + Format('{"id":"extra-rule-%d","category":"extra-%d","title":"An additional rule for the measurement, number %d",' +
        '"default_severity":"hint","default_enabled":%s,"fixable":false,"params":[]},', [I, I mod 5, I, if Odd(I) then 'true' else 'false']);
    var At: Integer:= Pos('"rules"', Result);
    At:= Pos('[', Result, At);
    Insert(More, Result, At + 1);
  finally
    Model.Free;
  end;
end;

procedure Speed;
begin
  NewProject('speed', USER_RULES);
  var Small: string:= Catalog;
  Catalog:= BigCatalog(Small);
  THostForm.CreateAt(96, 1000, 700).Free; { fonts and styles are loaded once per process }
  var OpenMs: Double:= Infinity;
  var F: THostForm:= nil;
  var Watch: TStopwatch;
  for var Round: Integer:= 1 to OPENINGS do
  begin
    F.Free;
    Watch:= TStopwatch.StartNew;
    F:= THostForm.CreateAt(96, 1000, 700);
    OpenMs:= Min(OpenMs, Watch.Elapsed.TotalMilliseconds);
  end;
  try
    Writeln(Format('OPEN_MS=%.0f (best of five) with %d rules', [OpenMs, Length(F.Page.FModel.Rules)]));
    Expect('opens in time with 900 rules', (OpenMs < OPEN_MS) and (Length(F.Page.FModel.Rules) >= MANY_RULES), Format('%.0f ms', [OpenMs]));
    var Times: TArray<Double>:= nil;
    var Typed: string:= '';
    for var Letter: Char in 'string free leak' do
    begin
      Typed:= Typed + Letter;
      Watch:= TStopwatch.StartNew;
      F.Page.FEdtSearch.Text:= Typed;
      F.Update;
      Times:= Times + [Watch.Elapsed.TotalMilliseconds];
    end;
    TArray.Sort<Double>(Times);
    var Middle: Double:= Times[Length(Times) div 2];
    var Worst: Double:= Times[High(Times)];
    Writeln(Format('LETTER_MS=%.0f, slowest %.0f', [Middle, Worst]));
    Expect('typing is answered at once', (Middle < LETTER_MS) and (Worst < SLOWEST_MS), Format('%.0f ms, slowest %.0f ms', [Middle, Worst]));
    F.Page.FEdtSearch.Text:= '';
    F.Page.OpenAllClick(nil);
    Watch:= TStopwatch.StartNew;
    F.Page.FList.Perform(WM_VSCROLL, SB_BOTTOM, 0);
    F.Page.FList.Update;
    Writeln(Format('SCROLL_MS=%.0f', [Watch.Elapsed.TotalMilliseconds]));
    var Count: Integer:= 0;
    for var I: Integer:= 0 to F.Page.ComponentCount - 1 do
      if F.Page.Components[I] is TControl then Inc(Count);
    Expect('no control per rule', Count < 60, Count.ToString);
  finally
    F.Free;
    Catalog:= Small;
  end;
end;

procedure Keyboard;
begin
  NewProject('keys', USER_RULES);
  var F: THostForm:= THostForm.CreateAt(96, 1000, 700);
  try
    var P: TQuietPage:= F.Page;
    Expect('every group starts closed', (P.FList.Picked.Rule < 0) and (P.FList.Picked.Group = 0));
    Expect('Windows gets the text of a line', P.FList.Items[0].Contains(' on'), P.FList.Items[0]);
    Press(P.FList, VK_RIGHT);
    Expect('Right opens the group', not P.FModel.Folded[0]);
    Press(P.FList, VK_RIGHT);
    var Subject: Integer:= P.FList.Picked.Group;
    Expect('Right again goes to its first subject', (P.FList.Picked.Rule < 0) and (P.FModel.ParentOf(Subject) = 0));
    Press(P.FList, VK_RIGHT);
    Expect('Right opens the subject', not P.FModel.Folded[Subject]);
    Press(P.FList, VK_RIGHT);
    Expect('Right again goes to its first rule', P.FList.Picked.Rule >= 0);
    var Rule: Integer:= P.FList.Picked.Rule;
    Expect('the details show it', P.FDetails.Controls[0] is TLabel and (TLabel(P.FDetails.Controls[0]).Caption = P.FModel.Rules[Rule].Id));
    var Was: Boolean:= P.FModel.Checked[Rule];
    Press(P.FList, VK_SPACE);
    Expect('Space switches the rule', (P.FModel.Checked[Rule] <> Was) and P.Dirty and P.FBtnCancel.Enabled);
    Expect('Save says so', P.FBtnSave.Caption = 'Save *');
    Press(P.FList, VK_LEFT);
    Expect('Left goes to the subject', (P.FList.Picked.Rule < 0) and (P.FList.Picked.Group = Subject));
    Press(P.FList, VK_LEFT);
    Expect('Left closes the subject', P.FModel.Folded[Subject]);
    Press(P.FList, VK_LEFT);
    Expect('Left goes to the group', (P.FList.Picked.Rule < 0) and (P.FList.Picked.Group = 0));
    Press(P.FList, VK_LEFT);
    Expect('Left again closes it', P.FModel.Folded[0]);
    P.FBtnCancel.Click;
    Expect('Cancel puts it back', (P.FModel.Checked[Rule] = Was) and not P.Dirty and (ConfigText = USER_RULES));
    P.FList.Perform(WM_CHAR, Ord('l'), 0);
    P.FEdtSearch.Perform(WM_CHAR, Ord('e'), 0);
    Expect('a letter typed in the list searches', P.FEdtSearch.Text = 'le', P.FEdtSearch.Text);
    Press(P.FEdtSearch, VK_DOWN);
    Expect('Down goes to the first hit', P.FList.Focused and (P.FList.Picked.Rule >= 0), BoolToStr(P.FList.Focused, True) + P.FList.Picked.Rule.ToString);
    P.FList.Perform(WM_CHAR, 27, 0);
    Expect('Esc clears the search', (P.FEdtSearch.Text = '') and not P.FModel.Filtered);
  finally
    F.Free;
  end;
end;

procedure Buttons;
begin
  NewProject('buttons', USER_RULES);
  var F: THostForm:= THostForm.CreateAt(96, 1000, 700);
  try
    var P: TQuietPage:= F.Page;
    Expect('the counter names what the user changed', string(P.FLblCounts.Caption).EndsWith('on, 3 changed by you'), P.FLblCounts.Caption);
    P.FChkChanged.Checked:= True;
    Expect('only changed ones', P.FModel.ShownCount = 3, P.FModel.ShownCount.ToString);
    P.FChkChanged.Checked:= False;
    var OnBefore: Integer:= P.FModel.OnCount;
    P.FEdtSearch.Text:= 'dfm';
    Expect('the buttons name the shown rules', P.FBtnAll.Caption = 'Check ' + P.FModel.ShownCount.ToString + ' shown', P.FBtnAll.Caption);
    Expect('a search changes no state', P.FModel.OnCount = OnBefore);
    var Shown: TArray<TRuleRow>:= P.FModel.Rows;
    P.FBtnNone.Click;
    var Wrong: Integer:= 0;
    for var Row: TRuleRow in Shown do
      if (Row.Rule >= 0) and P.FModel.Checked[Row.Rule] then Inc(Wrong);
    Expect('Clear switches the shown rules off', Wrong = 0);
    Expect('and no other rule', P.FModel.Checked[P.FModel.IndexOf('trailing-whitespace')] and (P.FModel.OnCount > 0));
    P.FBtnDefault.Click;
    P.FEdtSearch.Text:= '';
    Expect('Default for the shown ones brings them back', P.FModel.OnCount = OnBefore, P.FModel.OnCount.ToString);
    P.FBtnAll.Click;
    Expect('Check all', P.FModel.OnCount = Length(P.FModel.Rules));
    P.FBtnNone.Click;
    Expect('Clear all', P.FModel.OnCount = 0);
    P.FBtnDefault.Click;
    Expect('Default only: the parameter stays the only change', P.FModel.ChangedCount = 1, P.FModel.ChangedCount.ToString);
    P.FBtnCancel.Click;
    Expect('Cancel undoes all of it', (P.FModel.OnCount = OnBefore) and not P.Dirty);
  finally
    F.Free;
  end;
end;

procedure Saving;
begin
  NewProject('save', USER_RULES);
  var F: THostForm:= THostForm.CreateAt(96, 1000, 700);
  try
    var P: TQuietPage:= F.Page;
    Told:= '';
    P.FEdtSearch.Text:= 'string';
    P.Save;
    Expect('Save without a change keeps every byte', (ConfigText = USER_RULES) and (Told = ''), ConfigText + Told);
    P.FEdtSearch.Text:= 'method too long';
    P.FList.Pick(P.FModel.IndexOf('method-too-long'));
    Expect('the parameter of the picked rule has a field', (Length(P.FDetails.Editors) = 1) and (P.FDetails.Editors[0].Perform(WM_GETTEXTLENGTH, 0, 0) = 2));
    P.FDetails.Editors[0].SetTextBuf('78');
    P.FEdtSearch.Text:= 'something else'; { the change of 2.10 and before was lost here }
    P.FEdtSearch.Text:= '';
    P.Save;
    var Cfg: TLintConfig:= TLintConfig.Load(TPath.Combine(ProjDir, CONFIG_NAME), '');
    Expect('a parameter is kept over a search and saved', Cfg.ThresholdFor('method-too-long', 0) = 78, ConfigText);
    Expect('no other threshold is written', Length(Cfg.ThresholdPairs) = 1, ConfigText);
    Expect('the lists are the same', (string.Join(',', Cfg.DisabledIds) = 'with-statement') and (string.Join(',', Cfg.EnabledIds) = 'trailing-whitespace'));
    Expect('saved: nothing is open', not P.Dirty and (P.FBtnSave.Caption = 'Save'));
  finally
    F.Free;
  end;
end;

{ Two rules share the setting param_prefix; the preset sets eight at once. }
procedure Presets;
begin
  NewProject('preset', '');
  var F: THostForm:= THostForm.CreateAt(96, 1000, 700);
  try
    var P: TQuietPage:= F.Page;
    P.FEdtSearch.Text:= 'naming';
    P.FEdtSearch.Text:= '';
    P.FCboPreset.ItemIndex:= 0;
    P.PresetSelected(P.FCboPreset);
    Expect('a preset is a change', P.Dirty and (P.FModel.SlotText[P.FModel.SlotNamed('param_prefix')] = 'A'),
      P.FCboPreset.ItemIndex.ToString + ' ' + P.FModel.SlotText[P.FModel.SlotNamed('param_prefix')] + ' ' + BoolToStr(P.Dirty, True));
    P.Save;
    var Cfg: TLintConfig:= TLintConfig.Load(TPath.Combine(ProjDir, CONFIG_NAME), '');
    Expect('and is saved', Cfg.Naming.ParamPrefix = 'A', ConfigText);
    Expect('the box names it after the save', P.FCboPreset.ItemIndex = 0);
    P.FModel.SlotText[P.FModel.SlotNamed('field_prefix')]:= 'X';
    P.FieldEdited(nil);
    Expect('another value: Custom', P.FCboPreset.ItemIndex = P.CustomIndex);
  finally
    F.Free;
  end;
end;

{ ---- layout and pictures ---- }

procedure Fits;
begin
  NewProject('fits', USER_RULES);
  FontName:= 'Segoe UI';
  FontSize:= 9;
  for var PPI: Integer in RESOLUTIONS do
    for var Width: Integer in TArray<Integer>.Create(1000, 420) do
    begin
      var F: THostForm:= THostForm.CreateAt(PPI, Width, 800);
      try
        var P: TQuietPage:= F.Page;
        P.FEdtSearch.Text:= 'method';
        P.FList.Pick(P.FModel.IndexOf('method-too-long'));
        Check(Format('fits, %d wide, %d dpi', [Width, PPI]), Faults(F, PPI));
        P.FEdtSearch.Text:= '';
        P.OpenAllClick(nil);
        for var I: Integer:= 0 to High(P.FModel.Rules) do
          if (P.FModel.Rules[I].Category = NAMING_CATEGORY) and (P.FModel.SlotsOf(I) <> nil) then P.FList.Pick(I);
        Check(Format('fits with the naming fields, %d wide, %d dpi', [Width, PPI]), Faults(F, PPI));
        var CodeH: Integer:= THackControl(P.FDetails.Code).Font.Height;
        Expect(Format('the example has the size of this resolution, %d wide, %d dpi', [Width, PPI]), Abs(CodeH) >= MulDiv(8, PPI, 72),
          Format('%d, panel %d, page %d', [CodeH, P.FDetails.CurrentPPI, P.CurrentPPI]));
        Expect(Format('a line is as high as its text, %d wide, %d dpi', [Width, PPI]), P.FList.ItemRect(0).Height >= LineHeight(P.Font));
      finally
        F.Free;
      end;
    end;
end;

function Painted(pForm: TForm): Vcl.Graphics.TBitmap; forward;

{ The picked line is seen: its left edge has another colour than the line after it. }
procedure PickIsMarked;
begin
  NewProject('mark', USER_RULES);
  for var Mode: TDLThemeMode in TArray<TDLThemeMode>.Create(dtmLight, dtmDark) do
  begin
    TDLTheme.ForceMode(Mode);
    var F: THostForm:= THostForm.CreateAt(96, 1000, 700);
    try
      F.Page.FEdtSearch.Text:= 'method';
      var Bmp: Vcl.Graphics.TBitmap:= Painted(F);
      try
        var List: TRuleListBox:= F.Page.FList;
        var Zero: TPoint:= F.ScreenToClient(List.ClientToScreen(Point(2, 2)));
        var Row: TRect:= List.ItemRect(List.ItemIndex);
        var Picked: TColor:= Bmp.Canvas.Pixels[Zero.X, Zero.Y + Row.Top];
        var Next: TColor:= Bmp.Canvas.Pixels[Zero.X, Zero.Y + Row.Bottom];
        Expect('the picked line is marked' + (if Mode = dtmDark then ', dark' else ', light'), Picked <> Next, IntToHex(Picked));
        { black on white in the dark was the fault of the first version }
        Expect('the background follows the style' + (if Mode = dtmDark then ', dark' else ', light'),
          (GetRValue(ColorToRGB(Next)) < 128) = (Mode = dtmDark), IntToHex(Next));
      finally
        Bmp.Free;
      end;
    finally
      F.Free;
    end;
  end;
  TDLTheme.ForceMode(dtmLight);
end;

function Painted(pForm: TForm): Vcl.Graphics.TBitmap;
begin
  Result:= Vcl.Graphics.TBitmap.Create;
  Result.PixelFormat:= pf24bit;
  Result.SetSize(pForm.ClientWidth, pForm.ClientHeight);
  Result.Canvas.Lock;
  pForm.PaintTo(Result.Canvas, 0, 0); { a picture of the screen shows nothing on a desktop that is not on it }
  Result.Canvas.Unlock;
end;

procedure Picture(pForm: TForm; const pName: string);
begin
  pForm.Update;
  RedrawWindow(pForm.Handle, nil, 0, RDW_INVALIDATE or RDW_ALLCHILDREN or RDW_UPDATENOW or RDW_FRAME);
  var Bmp: Vcl.Graphics.TBitmap:= Painted(pForm);
  var Png: TPngImage:= TPngImage.Create;
  try
    Png.Assign(Bmp);
    Png.SaveToFile(TPath.Combine(GetEnvironmentVariable('RULELIST_PICTURES'), pName + '.png'));
  finally
    Png.Free;
    Bmp.Free;
  end;
end;

procedure Pictures(const pLook: string; pMode: TDLThemeMode);
begin
  TDLTheme.ForceMode(pMode);
  NewProject('pictures-' + pLook, USER_RULES);
  for var PPI: Integer in TArray<Integer>.Create(96, 144, 192) do
  begin
    var F: THostForm:= THostForm.CreateAt(PPI, 1000, 640);
    try
      F.Caption:= 'Lint rules';
      Picture(F, Format('%s-%d-groups', [pLook, PPI]));
      F.Page.FEdtSearch.Text:= 'string free';
      Picture(F, Format('%s-%d-search', [pLook, PPI]));
      F.Page.FEdtSearch.Text:= 'method';
      F.Page.FList.Pick(F.Page.FModel.IndexOf('method-too-long'));
      Picture(F, Format('%s-%d-rule', [pLook, PPI]));
    finally
      F.Free;
    end;
  end;
  var N: THostForm:= THostForm.CreateAt(96, 440, 720);
  try
    N.Page.OpenAllClick(nil);
    N.Page.FList.Pick(N.Page.FModel.IndexOf('param-prefix'));
    Picture(N, pLook + '-96-narrow');
  finally
    N.Free;
  end;
end;

begin
  if OnOwnDesktop then Exit;
  SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
  Application.Initialize;
  try
    Catalog:= TFile.ReadAllText(ParamStr(1));
    DLSetHostContext(TFakeHost.Create);
    TDLTheme.ForceMode(dtmLight);
    if GetEnvironmentVariable('RULELIST_PICTURES') <> '' then
    begin
      Pictures('light', dtmLight);
      Pictures('dark', dtmDark);
    end
    else
    begin
      Speed;
      Keyboard;
      Buttons;
      Saving;
      Presets;
      PickIsMarked;
      Fits;
    end;
  except
    on E: Exception do Check('harness ran to its end', E.ClassName + ': ' + E.Message);
  end;
  Writeln('FAILED: ', Failed);
  ExitCode:= Ord(Failed > 0);
end.
