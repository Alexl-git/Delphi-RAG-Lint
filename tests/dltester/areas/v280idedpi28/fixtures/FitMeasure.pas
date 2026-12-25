unit FitMeasure;
{ IDEDPI28 (2.8): the measuring part of the two window harnesses. For every control below a window: inside its parent, not over a
  neighbour, and its text not wider or higher than the control. And the start on a desktop of its own. }

interface

uses
  Vcl.Controls, Vcl.Forms;

const
  RESOLUTIONS: array[0..3] of Integer = (96, 120, 144, 192);

type
  TControlAccess = class(TControl);

var
  Failed  : Integer = 0;
  FontSize: Integer;
  FontName: string;

{ One line "[PASS] id" or "[FAIL] id: faults". }
procedure Check(const pId, pFault: string);
function TextFault(pControl: TControl; const pName: string; pPPI: Integer): string;
{ Every visible control below pParent. }
function Faults(pParent: TWinControl; pPPI: Integer): string;
function TextWidth(pControl: TControl; const pText: string; pBold: Boolean = False): Integer;
{ What Windows sends when the window is dragged to a monitor with another scaling: the new resolution and the new rectangle. }
procedure MoveToMonitorOf(pForm: TCustomForm; pPPI: Integer);
{ From now on every window that is created stands on a monitor with this resolution. The VCL asks Windows through two functions that
  are linked with delay, so the answer can be given here. }
procedure StartOnMonitorOf(pPPI: Integer);
{ True after this program ran to its end on a desktop of its own; False in that second run. }
function OnOwnDesktop: Boolean;

implementation

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.StrUtils, System.Classes, System.Types,
  Vcl.Graphics, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Samples.Spin;

type
  TFormAccess = class(TCustomForm);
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

function TextWidth(pControl: TControl; const pText: string; pBold: Boolean): Integer;
begin
  var Font: TFont:= TFont.Create;
  try
    Font.Assign(TControlAccess(pControl).Font);
    if pBold then Font.Style:= [fsBold];
    Result:= TextSize(Font, pText, DT_SINGLELINE, 0).cx;
  finally
    Font.Free;
  end;
end;

var
  { 0 = as Windows says }
  MonitorPPI: Integer = 0;

function FakeDpiForMonitor(pMonitor: HMONITOR; pType: Integer; out pX, pY: UINT): HRESULT; stdcall;
begin
  pX:= MonitorPPI;
  pY:= MonitorPPI;
  Result:= S_OK;
end;

function FakeDpiForWindow(pWnd: HWND): UINT; stdcall;
begin
  Result:= MonitorPPI;
end;

function DpiHook(pNote: dliNotification; pInfo: PDelayLoadInfo): Pointer; stdcall;
begin
  Result:= nil;
  if (pNote <> dliNotePreGetProcAddress) or not pInfo.dlp.fImportByName then Exit;
  if SameText(string(AnsiString(pInfo.dlp.szProcName)), 'GetDpiForMonitor') then Result:= @FakeDpiForMonitor;
  if SameText(string(AnsiString(pInfo.dlp.szProcName)), 'GetDpiForWindow') then Result:= @FakeDpiForWindow;
end;

procedure StartOnMonitorOf(pPPI: Integer);
begin
  MonitorPPI:= pPPI;
  SetDliNotifyHook2(DpiHook);
end;

procedure MoveToMonitorOf(pForm: TCustomForm; pPPI: Integer);
begin
  var Now: Integer:= TForm(pForm).PixelsPerInch;
  if MonitorPPI > 0 then MonitorPPI:= pPPI;
  var Place: TRect:= Bounds(pForm.Left, pForm.Top, MulDiv(pForm.Width, pPPI, Now), MulDiv(pForm.Height, pPPI, Now));
  SendMessage(pForm.Handle, WM_DPICHANGED, MakeWParam(pPPI, pPPI), LPARAM(@Place));
end;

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

end.
