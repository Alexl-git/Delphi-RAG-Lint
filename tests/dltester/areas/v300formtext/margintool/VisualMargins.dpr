program VisualMargins;

{ One-time measuring tool of Form Check (2.10), no test: how much wider than its text a VCL control must be so that the whole
  caption is drawn. The values go into the class table (rules\visual-classes.json).

  Windows' own controls paint only when their desktop is visible to them, which it is not on a window station of its own. So
  the tool starts itself again on a private desktop of the normal station. That desktop is never switched to: nothing is
  shown, no input is sent, no setting is changed. The second process ends before the desktop is closed.

  Output, tab separated: class, font, height, text width, text height, first and last drawn pixel
  of the text by itself; then measured in the control: where the text box starts, and at the narrowest width that still draws
  the whole caption the free pixels left and right of it and the width minus the text width;
  last the size with AutoSize minus the size of the text, for a class that has it.
  A "# " line gives Windows, theme and pixels per inch. Themed controls: put VisualMargins.exe.manifest (common controls 6)
  beside the exe. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Math,
  System.TypInfo,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Buttons,
  Vcl.Themes,
  {$IFDEF DEVEXPRESS}
  cxLabel,
  cxButtons,
  cxCheckBox,
  cxRadioGroup,
  cxGroupBox,
  {$ENDIF}
  DRagLint.Visual.Text;

type
  TWinControlClass = class of TWinControl;
  TOpenControl = class(TControl);

  { The text left of the box. }
  TCheckBoxTextLeft = class(TCheckBox)
  public
    constructor Create(pOwner: TComponent); override;
  end;

const
  CHILD_SWITCH = '--child';
  RUN_MS = 300_000;
  CAPTION_TEXT = 'Handle Hgi';
  ROOM = 60;
  FONTS: array[0..2] of string = ('Tahoma', 'Segoe UI', 'MS Sans Serif');
  HEIGHTS: array[0..2] of Integer = (-11, -12, -16);
  CLASSES: TArray<TWinControlClass> = [TButton, TBitBtn, TCheckBox, TCheckBoxTextLeft, TRadioButton, TGroupBox, TRadioGroup, TStaticText, TPanel
    {$IFDEF DEVEXPRESS}, TcxLabel, TcxButton, TcxCheckBox, TcxRadioButton, TcxGroupBox{$ENDIF}];

constructor TCheckBoxTextLeft.Create(pOwner: TComponent);
begin
  inherited;
  Alignment := taLeftJustify;
end;

{ Starts this program on the desktop and waits for it. }
procedure RunChild(const pDesktop: string);
begin
  var Start := Default(TStartupInfo);
  Start.cb := SizeOf(Start);
  Start.lpDesktop := PChar(pDesktop);
  Start.dwFlags := STARTF_USESTDHANDLES;
  Start.hStdOutput := GetStdHandle(STD_OUTPUT_HANDLE);
  Start.hStdError := GetStdHandle(STD_ERROR_HANDLE);
  SetHandleInformation(Start.hStdOutput, HANDLE_FLAG_INHERIT, HANDLE_FLAG_INHERIT);
  SetHandleInformation(Start.hStdError, HANDLE_FLAG_INHERIT, HANDLE_FLAG_INHERIT);
  var Command: string := '"' + ParamStr(0) + '" ' + CHILD_SWITCH;
  UniqueString(Command);
  var Child: TProcessInformation;
  Win32Check(CreateProcess(nil, PChar(Command), nil, nil, True, 0, nil, nil, Start, Child));
  try
    if WaitForSingleObject(Child.hProcess, RUN_MS) <> WAIT_OBJECT_0 then
      TerminateProcess(Child.hProcess, 1);
    WaitForSingleObject(Child.hProcess, INFINITE);
    var Code: DWORD;
    GetExitCodeProcess(Child.hProcess, Code);
    ExitCode := Integer(Code);
  finally
    CloseHandle(Child.hThread);
    CloseHandle(Child.hProcess);
  end;
end;

procedure RunOnPrivateDesktop;
begin
  var Name := 'VisualMargins' + GetCurrentProcessId.ToString;
  var Desktop := CreateDesktop(PChar(Name), nil, nil, 0, GENERIC_ALL, nil);
  Win32Check(Desktop <> 0);
  try
    RunChild(Name);
  finally
    CloseDesktop(Desktop);
  end;
end;

{ The name of the desktop this thread draws on. }
function DesktopName: string;
begin
  var Buffer: array[0..MAX_PATH] of Char;
  var Needed: DWORD;
  Win32Check(GetUserObjectInformation(GetThreadDesktop(GetCurrentThreadId), UOI_NAME, @Buffer, SizeOf(Buffer), Needed));
  Result := Buffer;
end;

function Picture(pControl: TWinControl): TBitmap;
begin
  Result := TBitmap.Create;
  Result.PixelFormat := pf32bit;
  Result.SetSize(pControl.Width, pControl.Height);
  Result.Canvas.Brush.Color := clBtnFace;
  Result.Canvas.FillRect(Rect(0, 0, Result.Width, Result.Height));
  pControl.Update;
  Result.Canvas.Lock;  // without it the VCL gives the bitmap's device context back in the middle of the drawing
  try
    pControl.Perform(WM_PRINT, WPARAM(Result.Canvas.Handle), PRF_CLIENT or PRF_NONCLIENT or PRF_ERASEBKGND);
  finally
    Result.Canvas.Unlock;
  end;
  GdiFlush;
end;

function IsDark(pPixel: Cardinal): Boolean;
begin
  Result := GetRValue(pPixel) + GetGValue(pPixel) + GetBValue(pPixel) < 3 * 128;
end;

{ The dark pixels the control has only with its caption: the caption is black, a themed frame that makes room for it is not. }
function CaptionPixels(pControl: TWinControl; out pBox: TRect): Integer;
begin
  Result := 0;
  pBox := Rect(MaxInt, MaxInt, 0, 0);
  TOpenControl(pControl).Caption := CAPTION_TEXT;
  var Full := Picture(pControl);
  TOpenControl(pControl).Caption := '';
  var Empty := Picture(pControl);
  try
    for var Y := 0 to Full.Height - 1 do
    begin
      var A: PCardinal := Full.ScanLine[Y];
      var B: PCardinal := Empty.ScanLine[Y];
      for var X := 0 to Full.Width - 1 do
      begin
        if IsDark(A^) and not IsDark(B^) then
        begin
          Inc(Result);
          pBox := Rect(Min(pBox.Left, X), Min(pBox.Top, Y), Max(pBox.Right, X + 1), Y + 1);
        end;
        Inc(A);
        Inc(B);
      end;
    end;
  finally
    Empty.Free;
    Full.Free;
  end;
end;

procedure MeasureOne(pMeter: TVisualTextMeter; pForm: TForm; pClass: TWinControlClass; const pFont: string; pHeight: Integer);
begin
  var Ruler := TLabel.Create(nil);
  var Control := pClass.Create(nil);
  try
    Ruler.Font.Name := pFont;
    Ruler.Font.Height := pHeight;
    Ruler.Caption := CAPTION_TEXT;
    Control.Parent := pForm;
    pForm.Font := Ruler.Font;  // the controls follow their parent
    var Auto := '';
    if GetPropInfo(Control, 'AutoSize') <> nil then
    begin
      TOpenControl(Control).Caption := CAPTION_TEXT;
      SetEnumProp(Control, 'AutoSize', 'True');
      Auto := Format('%dx%d', [Control.Width - Ruler.Width, Control.Height - Ruler.Height]);
      SetEnumProp(Control, 'AutoSize', 'False');
    end;
    Control.SetBounds(0, 0, Ruler.Width + ROOM, Ruler.Height + 20);
    var Size := pMeter.Measure(TVisualFont.Make(pFont, pHeight), CAPTION_TEXT, TVisualTextStyle.Plain);
    var Box, Narrow, Last: TRect;
    var Whole := CaptionPixels(Control, Box);
    Last := Box;
    var Extra := ROOM;
    { one step narrower as long as the caption loses nothing }
    while (Extra > -Ruler.Width) and (Whole > 0) do
    begin
      Control.Width := Ruler.Width + Extra - 1;
      if (CaptionPixels(Control, Narrow) < Whole) or (Narrow.Width < Box.Width) then
        Break;
      Last := Narrow;
      Dec(Extra);
    end;
    Writeln(string.Join(#9, [pClass.ClassName, pFont, pHeight, Ruler.Width, Ruler.Height, Size.Ink.Left, Size.Ink.Right,
      Box.Left - Size.Ink.Left, Last.Left, Ruler.Width + Extra - Last.Right, if Whole = 0 then 'not drawn' else Extra.ToString, Auto]));
  finally
    Control.Free;
    Ruler.Free;
  end;
end;

procedure MeasureAll;
begin
  if not DesktopName.StartsWith('VisualMargins') then
    raise EInvalidOpException.Create('not on the private desktop: ' + DesktopName);
  var Form := TForm.CreateNew(nil);
  var Meter := TVisualTextMeter.Create;
  try
    Form.SetBounds(0, 0, 900, 600);
    Form.Visible := True;
    Writeln('# ', TOSVersion.ToString, '; themed=', StyleServices.Enabled, '; ppi=', Screen.PixelsPerInch, '; desktop drawn=', IsWindowVisible(Form.Handle));
    for var Font in FONTS do
      for var Height in HEIGHTS do
        for var Cls in CLASSES do
          MeasureOne(Meter, Form, Cls, Font, Height);
  finally
    Meter.Free;
    Form.Free;
  end;
end;

begin
  try
    if ParamStr(1) = CHILD_SWITCH then
      MeasureAll
    else
      RunOnPrivateDesktop;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
