program WindowFitHarness;
{ IDEDPI28 (2.8): the plugin windows built in code, laid out for 96, 120, 144 and 192 dpi in two IDE fonts, without an IDE and
  without a window on the desktop of the user: it starts itself again on a desktop of its own. For every control: inside its parent, not over a neighbour, and its text not wider or higher than
  the control. The area v280idedpi28 builds it against a copy of DragLint.Plugin.LintOptionsFrame whose private part is public.
  With RED defined only the embedded panels are built, so that it also compiles against the units before the change.
  Args: <rules-sample.json>. One line "[PASS] id" or "[FAIL] id: faults" per check. }
{$APPTYPE CONSOLE}
uses
  Winapi.Windows, Winapi.Messages, Winapi.RichEdit,
  System.SysUtils, System.StrUtils, System.Classes, System.Types, System.Math, System.JSON, System.IOUtils,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Buttons, Vcl.Samples.Spin,
  DragLint.Plugin.ThemeHook,
  DragLint.Plugin.Theme,
  {$IFNDEF RED}
  DragLint.Plugin.WindowFit,
  DragLint.Plugin.CompletionForm,
  DragLint.Plugin.HoverForm,
  DragLint.Plugin.SignatureForm,
  {$ENDIF}
  DragLint.Plugin.HelpLine,
  DragLint.Plugin.StatusBar,
  DragLint.Plugin.SearchForm,
  DragLint.Plugin.UsagesForm,
  DragLint.Plugin.StructureForm,
  DragLint.Plugin.UsesDepsFrame,
  DragLint.Plugin.LintOptionsFrame;

const
  RESOLUTIONS: array[0..3] of Integer = (96, 120, 144, 192);
  TAB_COUNT = 5;
  { the dock window at 96 dpi: wide, and as narrow as beside an editor }
  WIDTHS: array[0..1] of Integer = (720, 420);
  LONG_CALL = 'Result:= Company.Orders.Calculation.CalculateDiscountForReturningCustomers(pCustomer, pOrders, pDate, pReason);';

type
  TControlAccess = class(TControl);

var
  Failed  : Integer = 0;
  Catalog : string;
  FontSize: Integer;
  FontName: string;

procedure Check(const pId, pFault: string);
begin
  if pFault = '' then
    Writeln('[PASS] ', pId)
  else
  begin
    Writeln('[FAIL] ', pId, ': ', pFault);
    Inc(Failed);
  end;
end;

function IdeFont(out AName: string; out ASize: Integer): Boolean;
begin
  AName:= FontName;
  ASize:= FontSize;
  Result:= True;
end;

procedure InstallFont(const pName: string; pSize: Integer);
begin
  FontName:= pName;
  FontSize:= pSize;
  var Hooks: TThemeHooks:= Default(TThemeHooks);
  Hooks.UiFont:= IdeFont;
  Hooks.CodeFont:= IdeFont;
  SetThemeHooks(Hooks);
end;

{ ---- the measuring ---- }

function TextSize(pFont: TFont; const pText: string; pFlags, pWidth: Integer): TSize;
begin
  var Bmp: Vcl.Graphics.TBitmap:= Vcl.Graphics.TBitmap.Create;
  try
    Bmp.Canvas.Font.Assign(pFont);
    var Area: TRect:= Rect(0, 0, pWidth, 0);
    DrawText(Bmp.Canvas.Handle, PChar(pText), -1, Area, DT_CALCRECT or pFlags);
    Result:= TSize.Create(Area.Width, Area.Height);
  finally
    Bmp.Free;
  end;
end;

{ What a control needs beside its text, at 96 dpi: the borders, a check box, an arrow. }
function BesideText(pControl: TControl): Integer;
begin
  Result:= if pControl is TCustomCheckBox then 18 else if pControl is TCustomComboBox then 22 else if pControl is TCustomButton then 8 else 0;
end;

function TextFault(pControl: TControl; const pName: string; pPPI: Integer): string;
begin
  Result:= '';
  var C: TControlAccess:= TControlAccess(pControl);
  var Texts: TArray<string>:= [C.Text];
  if pControl is TComboBox then Texts:= TComboBox(pControl).Items.ToStringArray;
  if (pControl is TPanel) or (pControl is TScrollBox) or (pControl is TCustomForm) or (pControl is TToolBar) then Exit;
  var Wrap: Integer:= if (pControl is TLabel) and TLabel(pControl).WordWrap then DT_WORDBREAK else DT_SINGLELINE;
  if (pControl is TLabel) and (Pos(sLineBreak, C.Text) > 0) then Wrap:= 0;
  { an ellipsis or a hint gives the user the rest }
  var Shortens: Boolean:= ((pControl is TLabel) and (TLabel(pControl).EllipsisPosition <> epNone)) or
    ((pControl is TCustomCheckBox) and ContainsText(pControl.Hint, string(C.Text).Replace('|', '/')));
  for var Text: string in Texts do
    if Text <> '' then
    begin
      var Need: TSize:= TextSize(C.Font, Text, Wrap, pControl.Width);
      if not (pControl is TCustomEdit) and not Shortens and (Need.cx + MulDiv(BesideText(pControl), pPPI, 96) > pControl.Width) then
        Result:= Result + Format('%s is %d px wide, "%s" needs %d; ', [pName, pControl.Width, Text, Need.cx]);
      if Need.cy > pControl.Height then
        Result:= Result + Format('%s is %d px high, "%s" needs %d; ', [pName, pControl.Height, Text, Need.cy]);
    end;
end;

function FontFault(pControl: TControl; const pName: string; pPPI: Integer): string;
begin
  Result:= '';
  var Font: TFont:= TControlAccess(pControl).Font;
  if SameText(Font.Name, FontName) and (Abs(Abs(Font.Height) - MulDiv(FontSize, pPPI, 72)) > 1) then
    Result:= Format('%s has a font %d px high at %d dpi; ', [pName, Abs(Font.Height), pPPI]);
end;

{ Every visible control below pParent. }
function Faults(pParent: TWinControl; pPPI: Integer): string;
begin
  Result:= '';
  var Scrolls: Boolean:= pParent is TScrollBox;
  for var I: Integer:= 0 to pParent.ControlCount - 1 do
  begin
    var C: TControl:= pParent.Controls[I];
    if not C.Visible or (C.Width = 0) then Continue;
    var R: TRect:= C.BoundsRect;
    var Name: string:= Format('%s "%s" [%d,%d,%d,%d]', [C.ClassName, Copy(TControlAccess(C).Text, 1, 30), R.Left, R.Top, R.Right, R.Bottom]);
    if not Scrolls and ((R.Left < 0) or (R.Top < 0) or (R.Right > pParent.ClientWidth) or (R.Bottom > pParent.ClientHeight)) then
      Result:= Result + Format('%s outside its %s %dx%d; ', [Name, pParent.ClassName, pParent.ClientWidth, pParent.ClientHeight]);
    for var K: Integer:= I + 1 to pParent.ControlCount - 1 do
      if pParent.Controls[K].Visible and (pParent.Controls[K].Width > 0) and R.IntersectsWith(pParent.Controls[K].BoundsRect) then
        Result:= Result + Format('%s covers %s "%s"; ', [Name, pParent.Controls[K].ClassName, TControlAccess(pParent.Controls[K]).Text]);
    Result:= Result + TextFault(C, Name, pPPI) + FontFault(C, Name, pPPI);
    if (C is TWinControl) and not (C is TCustomListView) and not (C is TCustomTreeView) and not (C is TSpinEdit) then Result:= Result + Faults(TWinControl(C), pPPI);
  end;
end;

{ POSITIVE CONTROL: each kind of fault is seen. }
procedure Control;
begin
  InstallFont('Segoe UI', 9);
  var F: TForm:= TForm.CreateNew(nil);
  try
    F.ClientWidth:= 200;
    F.Font.Name:= 'Segoe UI';
    var B: TButton:= TButton.Create(F);
    B.Parent:= F;
    B.Caption:= 'A caption that is too long';
    B.SetBounds(0, 0, 40, 25);
    var L: TLabel:= TLabel.Create(F);
    L.AutoSize:= False;
    L.Parent:= F;
    L.Caption:= 'Wg';
    L.SetBounds(20, 10, 100, 5);
    var E: TEdit:= TEdit.Create(F);
    E.Parent:= F;
    E.Left:= 190;
    E.Top:= 60;
    var Text: string:= Faults(F, 96);
    var Missing: string:= '';
    for var Want: string in TArray<string>.Create('px wide, "A caption', 'px high, "Wg"', 'covers TButton', 'outside its TForm') do
      if not Text.Contains(Want) then Missing:= Missing + Want + ' not in: ' + Text;
    Check('CONTROL: every kind of fault is seen', Missing);
    F.Font.Height:= -40;
    Check('CONTROL: a font of another resolution is seen', if Faults(F, 96).Contains('has a font') then '' else 'no');
  finally
    F.Free;
  end;
end;

{ ---- the panels of the dock window ---- }

type
  TPanels = class(TForm)
  strict private
    procedure WMGetMinMaxInfo(var pMsg: TWMGetMinMaxInfo); message WM_GETMINMAXINFO;
  public
    Tabs : array[0..TAB_COUNT - 1] of TTabSheet;
    Lint : TLintOptionsFrame;
    constructor CreateAt(pPPI, pWidth: Integer);
    procedure MoveToMonitorOf(pPPI: Integer);
    function AllFaults(pPPI: Integer): string;
  end;

procedure ShowHidden(pParent: TWinControl);
begin
  { the second row of the Search tab and the clear button of the rule search }
  for var I: Integer:= 0 to pParent.ControlCount - 1 do
    if (pParent.Controls[I] is TPanel) and not pParent.Controls[I].Visible then pParent.Controls[I].Visible:= True;
end;

{ Windows keeps a window as small as the screen, and 192 dpi needs more than many screens have. }
procedure TPanels.WMGetMinMaxInfo(var pMsg: TWMGetMinMaxInfo);
begin
  inherited;
  pMsg.MinMaxInfo.ptMaxTrackSize:= Point(8000, 8000);
end;

constructor TPanels.CreateAt(pPPI, pWidth: Integer);
begin
  inherited CreateScaledNew(nil, pPPI);
  ThemeUiFont(Font, pPPI);
  ClientWidth := ScaleValue(pWidth);
  ClientHeight:= ScaleValue(900);
  var Help: TDLHelpLine:= TDLHelpLine.Create(Self);
  Help.Parent:= Self;
  var Strip: TDragLintStatusBar:= TDragLintStatusBar.Create(Self);
  Strip.Parent:= Self;
  var Pages: TPageControl:= TPageControl.Create(Self);
  Pages.Parent:= Self;
  Pages.Align:= alClient;
  for var I: Integer:= 0 to TAB_COUNT - 1 do
  begin
    Tabs[I]:= TTabSheet.Create(Self);
    Tabs[I].PageControl:= Pages;
    Tabs[I].Caption:= 'Tab ' + I.ToString;
  end;
  Position:= poDesigned;
  Show; { on the desktop of this process, see OnOwnDesktop; the VCL lays out only what is shown }
  CreateEmbeddedStructure(Self, Tabs[0]);
  CreateEmbeddedSearch(Self, Tabs[1]);
  CreateEmbeddedUsages(Self, Tabs[2]);
  CreateEmbeddedUsesDeps(Self, Tabs[3]);
  { as CreateEmbeddedLintOptions, which also starts the engine }
  {$IFDEF RED}
  Lint:= TLintOptionsFrame.Create(Self);
  Lint.BorderStyle:= bsNone;
  Lint.FormStyle:= fsNormal;
  Lint.Align:= alClient;
  Lint.Parent:= Tabs[4];
  Lint.Visible:= True;
  {$ELSE}
  Lint:= TLintOptionsFrame.CreatePage(Self, Tabs[4], HostPPI(Tabs[4]));
  EmbedForm(Lint, Tabs[4]);
  {$ENDIF}
  Lint.RenderCatalog(Catalog);
  Lint.FBtnSearchClear.Visible:= True;
  ShowHidden(Tabs[1]);
end;

{ What Windows sends when the window is dragged to a monitor with another scaling: the new resolution and the new rectangle. }
procedure TPanels.MoveToMonitorOf(pPPI: Integer);
begin
  var Place: TRect:= Bounds(Left, Top, MulDiv(Width, pPPI, PixelsPerInch), MulDiv(Height, pPPI, PixelsPerInch));
  SendMessage(Handle, WM_DPICHANGED, MakeWParam(pPPI, pPPI), LPARAM(@Place));
end;

function TPanels.AllFaults(pPPI: Integer): string;
begin
  { every tab as large as the one that is open: a tab gets its size when the user opens it }
  for var I: Integer:= 0 to TAB_COUNT - 1 do
  begin
    Tabs[I].PageControl.ActivePageIndex:= I;
    Update;
  end;
  Result:= '';
  for var I: Integer:= 0 to ControlCount - 1 do
    if not (Controls[I] is TPageControl) then
      Result:= Result + TextFault(Controls[I], Controls[I].ClassName, pPPI) + Faults(Controls[I] as TWinControl, pPPI);
  for var I: Integer:= 0 to TAB_COUNT - 1 do
  begin
    var Text: string:= Faults(Tabs[I], pPPI);
    if Text <> '' then Result:= Result + sLineBreak + '    tab ' + I.ToString + ': ' + Text;
  end;
end;

procedure Panels(const pTheme: string);
begin
  for var PPI: Integer in RESOLUTIONS do
    for var Other: Integer in RESOLUTIONS do
      for var Wide: Integer in WIDTHS do
      begin
        { a new window for each move: every move rounds, and the user moves a window once or twice, not twelve times }
        var P: TPanels:= TPanels.CreateAt(PPI, Wide);
        try
          if Other <> PPI then P.MoveToMonitorOf(Other);
          Check(Format('dock panels %d wide, %s, %d to %d dpi', [Wide, pTheme, PPI, Other]), P.AllFaults(Other));
        finally
          P.Free;
        end;
      end;
end;
{$IFNDEF RED}
{ ---- the pop-ups ---- }

const
  COMPLETION_ITEMS = '[{"label":"CalculateDiscountForReturningCustomers","kind":2,"detail":"[protected] (const pCustomer: TCustomer; pOrders: ' +
    'TOrderList): Currency"},{"label":"Count","kind":10,"detail":": Integer"}]';

procedure Completion(const pTheme: string; pPPI: Integer);
begin
  var F: TDragLintCompletionForm:= TDragLintCompletionForm.CreateList(nil, pPPI);
  var Items: TJSONArray:= TJSONObject.ParseJSONValue(COMPLETION_ITEMS) as TJSONArray;
  try
    F.FillList(Items);
    var L: TListBox:= F.Controls[0] as TListBox;
    var Fault: string:= Faults(F, pPPI);
    for var Row: string in L.Items do
    begin
      var Bold: TFont:= TFont.Create;
      try
        Bold.Assign(L.Font);
        Bold.Style:= [fsBold];
        if TextSize(Bold, Row, DT_SINGLELINE, 0).cx + 4 > L.ClientWidth then Fault:= Fault + 'row cut: ' + Row;
      finally
        Bold.Free;
      end;
    end;
    if L.ItemHeight < TextSize(L.Font, 'Wg', DT_SINGLELINE, 0).cy then Fault:= Fault + 'rows of ' + L.ItemHeight.ToString;
    if L.ItemHeight * L.Items.Count > L.ClientHeight then Fault:= Fault + 'the last row is cut';
    Check(Format('completion list, %s, %d dpi', [pTheme, pPPI]), Fault);
  finally
    Items.Free;
    F.Free;
  end;
end;

procedure Signature(const pTheme: string; pPPI: Integer);
begin
  var F: TDragLintSignatureForm:= TDragLintSignatureForm.CreateHint(nil, pPPI);
  try
    F.SetSignature('function CalculateDiscount(const pCustomer: TCustomer; pOrders: TOrderList; out pReason: string): Currency');
    Check(Format('signature help, %s, %d dpi', [pTheme, pPPI]), Faults(F, pPPI));
  finally
    F.Free;
  end;
end;

{ The end of the longest line of a rich edit, measured by the control itself, lies inside it. }
function RichFault(pEdit: TRichEdit): string;
begin
  Result:= '';
  for var I: Integer:= 0 to pEdit.Lines.Count - 1 do
  begin
    var Last: Integer:= pEdit.Perform(EM_LINEINDEX, I, 0) + Length(pEdit.Lines[I]);
    var P: TPoint;
    SendMessage(pEdit.Handle, EM_POSFROMCHAR, WPARAM(@P), Last);
    if P.X > pEdit.ClientWidth then Result:= Result + Format('text %d px, control %d: %s; ', [P.X, pEdit.ClientWidth, pEdit.Lines[I]]);
    if (I = pEdit.Lines.Count - 1) and (P.Y + Abs(pEdit.Font.Height) > pEdit.ClientHeight) then
      Result:= Result + Format('the last line at %d, control %d high; ', [P.Y, pEdit.ClientHeight]);
  end;
end;

function HoverFault(pForm: TDragLintHoverForm; pPPI: Integer; const pArea: TRect): string;
begin
  Result:= Faults(pForm, pPPI);
  for var I: Integer:= 0 to pForm.ControlCount - 1 do
    if (pForm.Controls[I] is TRichEdit) and pForm.Controls[I].Visible then
      Result:= Result + RichFault(TRichEdit(pForm.Controls[I]))
    else if (pForm.Controls[I] is TListView) and pForm.Controls[I].Visible then
    begin
      var L: TListView:= TListView(pForm.Controls[I]);
      for var Item: TListItem in L.Items do
      begin
        if L.StringWidth(Item.Caption) + 6 > L.Columns[0].Width then Result:= Result + 'unit cut: ' + Item.Caption + '; ';
        for var K: Integer:= 0 to Item.SubItems.Count - 1 do
          if L.StringWidth(Item.SubItems[K]) + 6 > L.Columns[K + 1].Width then Result:= Result + 'cell cut: ' + Item.SubItems[K] + '; ';
      end;
      var Rows: TRect:= L.Items[L.Items.Count - 1].DisplayRect(drBounds);
      if Rows.Bottom > L.ClientHeight then Result:= Result + Format('the last caller ends at %d, grid %d high; ', [Rows.Bottom, L.ClientHeight]);
      if Rows.Right > L.ClientWidth then Result:= Result + Format('columns %d, grid %d; ', [Rows.Right, L.ClientWidth]);
    end;
  if not pArea.Contains(pForm.BoundsRect) then Result:= Result + 'outside the work area; ';
end;

procedure Hover(const pTheme: string; pPPI: Integer);
var
  Model  : TDragLintHoverModel;
  Callers: TArray<TDragLintCallerInfo>;
begin
  Model:= Default(TDragLintHoverModel);
  Model.QualifiedName:= 'Shop.Orders.TOrder.CalculateDiscount';
  Model.Signature:= 'function CalculateDiscount(const pCustomer: TCustomer; pOrders: TOrderList): Currency';
  Model.UnitFile:= 'Shop.Orders.pas';
  Model.DefLine:= 1204;
  SetLength(Model.Params, 1);
  Model.Params[0].Modifier:= 'const';
  Model.Params[0].Name:= 'pCustomer';
  Model.Params[0].TypeText:= 'TCustomer';
  Model.ReturnType:= 'Currency';
  Model.Returns:= ['pOrders.Sum * FFactor'];
  Model.ReturnLines:= [1210];
  Model.Facts:= ['Complexity: 14', 'Reads: FFactor'];
  Model.Diagnostics:= ['[object-leak] Object "List" may be leaked: created but not freed or transferred on some path.'];
  SetLength(Callers, 3);
  for var I: Integer:= 0 to High(Callers) do
  begin
    Callers[I].FilePath:= 'C:\Shop\Shop.Orders.Calculation.Discounts.Returning.pas';
    Callers[I].Line:= 123456;
    Callers[I].CodeText:= 'Sum:= Sum - Order.CalculateDiscount(Customer, Orders);';
  end;
  var Area: TRect:= Screen.PrimaryMonitor.WorkareaRect;
  var At: TPoint:= Area.TopLeft;
  var F: TDragLintHoverForm:= TDragLintHoverForm.CreateHover(nil, pPPI);
  try
    F.LayoutAt(At.X, At.Y, Model, Callers, False, HOVER_NO_ANCHOR, 0);
    { the work area of this machine can be too small for 192 dpi; then the popup scrolls and only its place is checked }
    var Fault: string:= if (F.Width < Area.Width) and (F.Height < Area.Height) then HoverFault(F, pPPI, Area)
      else if Area.Contains(F.BoundsRect) then '' else 'outside the work area';
    Check(Format('hover, %s, %d dpi', [pTheme, pPPI]), Fault);
  finally
    F.Free;
  end;
  F:= TDragLintHoverForm.CreateHover(nil, pPPI);
  try
    F.LayoutAt(Area.Right, Area.Bottom, 'Diagnostics', '[magic-literal] The number 42 appears in the code.', nil, True, -500, -40);
    Check(Format('diagnostics hover in the corner, %s, %d dpi', [pTheme, pPPI]), HoverFault(F, pPPI, Area));
    Check(Format('an anchor left of the main monitor is kept, %s, %d dpi', [pTheme, pPPI]), if F.DwellAnchor = Point(-500, -40) then ''
      else Format('%d,%d', [F.DwellAnchor.X, F.DwellAnchor.Y]));
  finally
    F.Free;
  end;
end;

procedure Hint(const pTheme: string; pPPI: Integer);
const
  LEFT_MONITOR: TRect = (Left: -2560; Top: -200; Right: 0; Bottom: 1160);
begin
  var F: TIdeHintWindow:= TIdeHintWindow.Create(nil);
  try
    var R: TRect:= F.MeasureHint(DupeString('[W] magic-literal: the number 42 appears in the code. ', 6), Point(-20, 1150), LEFT_MONITOR, pPPI);
    var Fault: string:= if LEFT_MONITOR.Contains(R) then '' else 'outside the monitor';
    if R.Width > MulDiv(420, pPPI, 96) then Fault:= Fault + ' too wide: ' + R.Width.ToString;
    if R.Height < 3 * MulDiv(FontSize, pPPI, 72) then Fault:= Fault + ' too low: ' + R.Height.ToString;
    Check(Format('inline hint on a monitor left of the main one, %s, %d dpi', [pTheme, pPPI]), Fault);
  finally
    F.Free;
  end;
end;
{$ENDIF}

procedure All(const pTheme, pFont: string; pSize: Integer);
begin
  InstallFont(pFont, pSize);
  Panels(pTheme);
  {$IFNDEF RED}
  for var PPI: Integer in RESOLUTIONS do
  begin
    Completion(pTheme, PPI);
    Signature(pTheme, PPI);
    Hover(pTheme, PPI);
    Hint(pTheme, PPI);
  end;
  {$ENDIF}
end;

{ True after this program ran to its end on a desktop of its own; False in that second run. }
function OnOwnDesktop: Boolean;
const
  AGAIN = 'own-desktop';
begin
  Result:= ParamStr(2) <> AGAIN;
  if not Result then Exit;
  var Name: string:= 'dl-windowfit-' + GetCurrentProcessId.ToString;
  var Desktop: HDESK:= CreateDesktop(PChar(Name), nil, nil, 0, GENERIC_ALL, nil);
  Win32Check(Desktop <> 0);
  try
    var Start: TStartupInfo:= Default(TStartupInfo);
    Start.cb:= SizeOf(Start);
    { with the window station: the tester may run in one that is not the user's }
    var Station: array[0..255] of Char;
    var Needed: DWORD:= 0;
    Win32Check(GetUserObjectInformation(GetProcessWindowStation, UOI_NAME, @Station, SizeOf(Station), Needed));
    var Place: string:= string(Station) + '\' + Name;
    Start.lpDesktop:= PChar(Place);
    Start.dwFlags:= STARTF_USESTDHANDLES;
    Start.hStdOutput:= GetStdHandle(STD_OUTPUT_HANDLE);
    Start.hStdError:= Start.hStdOutput;
    var Cmd: string:= Format('"%s" "%s" %s', [ParamStr(0), ParamStr(1), AGAIN]);
    var Proc: TProcessInformation;
    Win32Check(CreateProcess(nil, PChar(Cmd), nil, nil, True, 0, nil, nil, Start, Proc));
    WaitForSingleObject(Proc.hProcess, INFINITE);
    var Code: DWORD:= 1;
    GetExitCodeProcess(Proc.hProcess, Code);
    ExitCode:= Integer(Code);
    CloseHandle(Proc.hThread);
    CloseHandle(Proc.hProcess);
  finally
    CloseDesktop(Desktop);
  end;
end;

begin
  if OnOwnDesktop then Exit;
  SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
  Application.Initialize;
  try
    Catalog:= TFile.ReadAllText(ParamStr(1));
    Control;
    All('light', 'Segoe UI', 9);
    All('dark', 'Verdana', 11);
  except
    on E: Exception do Check('harness ran to its end', E.ClassName + ': ' + E.Message);
  end;
  Writeln('FAILED: ', Failed);
  if Failed > 0 then Halt(1);
end.