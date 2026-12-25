program BarHarness;
{ VIEWER28 (2.8): the grid filter bar of the rules editor in windows narrower than its design size, at 96 and 192 dpi.
  Args: <a folder without rule books>. One line "[PASS] id" or "[FAIL] id: faults" per check. }
{$APPTYPE CONSOLE}
uses
  Winapi.Windows,
  System.SysUtils, System.Classes, System.Types,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  FitMeasure,
  ConvRules.MainForm;

function FindEdit(pParent: TWinControl; const pHint: string): TEdit;
begin
  Result:= nil;
  for var I: Integer:= 0 to pParent.ControlCount - 1 do
  begin
    if (pParent.Controls[I] is TEdit) and (TEdit(pParent.Controls[I]).TextHint = pHint) then Exit(TEdit(pParent.Controls[I]));
    if pParent.Controls[I] is TWinControl then Result:= FindEdit(TWinControl(pParent.Controls[I]), pHint);
    if Result <> nil then Exit;
  end;
end;

{ Every control below pParent must lie inside pBar; labels get the longest text of the count. }
function Outside(pBar, pParent: TWinControl): string;
begin
  Result:= '';
  for var I: Integer:= 0 to pParent.ControlCount - 1 do
  begin
    var C: TControl:= pParent.Controls[I];
    if (C is TLabel) and (TLabel(C).Caption = '') then TLabel(C).Caption:= 'Showing 888 of 888';
    var At: TPoint:= pBar.ScreenToClient(pParent.ClientToScreen(Point(C.Left, C.Top)));
    if (At.X < 0) or (At.Y < 0) or (At.X + C.Width > pBar.ClientWidth) or (At.Y + C.Height > pBar.ClientHeight) then
      Result:= Result + Format('%s at %d,%d size %dx%d in %dx%d; ', [C.ClassName, At.X, At.Y, C.Width, C.Height, pBar.ClientWidth, pBar.ClientHeight]);
    if C is TWinControl then
      if not ((C is TEdit) or (C is TButton)) then Result:= Result + Outside(pBar, TWinControl(C));
  end;
end;

{ pGrid: how wide the column of the grid shall be, in pixels at 96 dpi. }
procedure Measure(const pId: string; pGrid: Integer);
begin
  var Form: TConvRulesForm:= TConvRulesForm.Create(nil);
  try
    Form.Show;
    var Bar: TWinControl:= FindEdit(Form, 'filter From column...').Parent;
    while Bar.Align <> alTop do Bar:= Bar.Parent;
    var Grid: TWinControl:= Bar.Parent;
    Form.Width:= Form.Width - Grid.Width + MulDiv(pGrid, Form.PixelsPerInch, 96);
    Application.ProcessMessages;
    var Fault: string:= Outside(Bar, Bar);
    if Grid.Width > MulDiv(pGrid + 8, Form.PixelsPerInch, 96) then Fault:= Fault + 'the grid did not get narrow; ';
    Check(Format('%s, %d dpi', [pId, Form.PixelsPerInch]), Fault);
  finally
    Form.Free;
  end;
end;

begin
  if OnOwnDesktop then Exit;
  Application.Initialize;
  GEditorRulesFolderArg:= ParamStr(1);
  try
    Measure('bar with two rows', 640);
    Measure('bar with three rows', 340);
    Measure('bar at its design width', 900);
    var Form: TConvRulesForm:= TConvRulesForm.Create(nil);
    try
      var Area: TRect:= Screen.WorkAreaRect;
      Check('window inside the work area', if (Form.Width <= Area.Width) and (Form.Height <= Area.Height) then ''
        else Format('%dx%d on %dx%d', [Form.Width, Form.Height, Area.Width, Area.Height]));
    finally
      Form.Free;
    end;
  except
    on E: Exception do Check('harness ran to its end', E.ClassName + ': ' + E.Message);
  end;
  Writeln('FAILED: ', Failed);
  if Failed > 0 then Halt(1);
end.
