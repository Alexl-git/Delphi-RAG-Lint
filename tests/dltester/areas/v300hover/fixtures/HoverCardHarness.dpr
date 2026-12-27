program HoverCardHarness;
{ HOVER300 (2.10): the hover card with very long lines and with short ones, at 96, 144 and 192 dpi in two code fonts, without an IDE
  and on a desktop of its own. A long card is no wider than a part of the monitor, shows every character inside its window, and its
  broken lines still act on a click. A short card is not broken at all. Compiles against the form before the change too.
  One line "[PASS] id" or "[FAIL] id: faults" per check, and "[SIZE] id width x height". }
{$APPTYPE CONSOLE}
uses
  Winapi.Windows, Winapi.Messages, Winapi.RichEdit,
  System.SysUtils, System.StrUtils, System.Classes, System.Types, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.ComCtrls,
  FitMeasure in '..\..\v280idedpi28\fixtures\FitMeasure.pas',
  DragLint.Plugin.ThemeHook,
  DragLint.Plugin.Theme,
  DragLint.Plugin.WindowFit,
  DragLint.Plugin.HoverForm;

const
  SCALES: array[0..2] of Integer = (96, 144, 192);
  RETURN_LINE = 1210;
  { the frame of the window outside its client area, at most, in pixels at 96 dpi; and the width of a scroll bar }
  FRAME = 40;

var
  JumpedTo: Integer;

function CodeFontOf(out AName: string; out ASize: Integer): Boolean;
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
  Hooks.UiFont:= CodeFontOf;
  Hooks.CodeFont:= CodeFontOf;
  SetThemeHooks(Hooks);
end;

{ The limit, written down apart from the form: 1000 pixels at 96 dpi, three fifths of the monitor. }
function Widest(pPPI: Integer; const pArea: TRect): Integer;
begin
  Result:= Min(MulDiv(1000, pPPI, 96), MulDiv(pArea.Width, 60, 100)) + MulDiv(FRAME, pPPI, 96);
end;

function Edits(pForm: TWinControl): TArray<TRichEdit>;
begin
  Result:= nil;
  for var I: Integer:= 0 to pForm.ControlCount - 1 do
    if (pForm.Controls[I] is TRichEdit) and pForm.Controls[I].Visible then Result:= Result + [TRichEdit(pForm.Controls[I])];
end;

function Body(pForm: TWinControl): TRichEdit;
begin
  Result:= nil;
  for var Edit: TRichEdit in Edits(pForm) do
    if Edit.Align = alClient then Result:= Edit;
end;

function Grid(pForm: TWinControl): TListView;
begin
  Result:= nil;
  for var I: Integer:= 0 to pForm.ControlCount - 1 do
    if pForm.Controls[I] is TListView then Result:= TListView(pForm.Controls[I]);
end;

function Rows(pEdit: TRichEdit): Integer;
begin
  Result:= pEdit.Perform(EM_GETLINECOUNT, 0, 0);
end;

{ Every row of the text ends inside the control, and the last one is not below it when the card is lower than the monitor. }
function TextFault(pEdit: TRichEdit; pWhole: Boolean): string;
begin
  Result:= '';
  for var I: Integer:= 0 to pEdit.Lines.Count - 1 do
  begin
    var Text: string:= pEdit.Lines[I];
    var Last: Integer:= pEdit.Perform(EM_LINEINDEX, I, 0) + Text.TrimRight.Length;
    if I < pEdit.Lines.Count - 1 then Dec(Last);
    var P: TPoint;
    SendMessage(pEdit.Handle, EM_POSFROMCHAR, WPARAM(@P), Last);
    if P.X > pEdit.ClientWidth then Exit(Format('text up to %d, control %d: %s; ', [P.X, pEdit.ClientWidth, Copy(Text, 1, 60)]));
    if pWhole and (I = pEdit.Lines.Count - 1) and (P.Y + Abs(pEdit.Font.Height) > pEdit.ClientHeight) then
      Result:= Result + Format('the last row at %d, control %d high: %s; ', [P.Y, pEdit.ClientHeight, Copy(Text, 1, 60)]);
  end;
end;

function Fault(pForm: TDragLintHoverForm; pPPI: Integer; const pArea: TRect): string;
begin
  Result:= '';
  { no half-empty card: the text needs the height it got, up to three rows and the scroll bars }
  var Text: TRichEdit:= Body(pForm);
  var Needed: Integer:= Max(3, Rows(Text)) * LineHeight(Text.Font);
  if Text.Height > Needed + MulDiv(150, pPPI, 96) then Result:= Format('%d high for %d rows; ', [Text.Height, Rows(Text)]);
  if pForm.Width > Widest(pPPI, pArea) then Result:= Result + Format('%d wide, at most %d; ', [pForm.Width, Widest(pPPI, pArea)]);
  for var Edit: TRichEdit in Edits(pForm) do
    Result:= Result + TextFault(Edit, pForm.Height < pArea.Height - MulDiv(FRAME, pPPI, 96));
  var L: TListView:= Grid(pForm);
  if L.Visible and (L.Columns[0].Width + L.Columns[1].Width + L.Columns[2].Width > L.ClientWidth) then
    Result:= Result + 'the columns are wider than the grid; ';
  if not pArea.Contains(pForm.BoundsRect) then Result:= Result + 'outside the work area; ';
end;

function LongText(const pStart: string): string;
begin
  Result:= pStart;
  for var I: Integer:= 1 to 40 do Result:= Result + Format('Shop.Orders.Calculation.Part%d.TDiscount.Returning%d, ', [I, I]);
  Result:= Result + 'the end';
end;

function LongModel: TDragLintHoverModel;
begin
  Result:= Default(TDragLintHoverModel);
  Result.QualifiedName:= 'Shop.Orders.TOrder.CalculateDiscount';
  Result.Signature:= 'function CalculateDiscount(';
  for var I: Integer:= 1 to 12 do Result.Signature:= Result.Signature + Format('const pCustomerNumber%d: TCustomer; ', [I]);
  Result.Signature:= Result.Signature + 'pLast: Integer): Currency';
  Result.UnitFile:= 'Shop.Orders.pas';
  Result.DefLine:= 1204;
  Result.DocLines:= [LongText('What it is for: ')];
  Result.ReturnType:= 'Currency';
  Result.Returns:= ['0', LongText('pOrders.Sum * ').Replace(', ', ' + ')];
  Result.ReturnLines:= [1200, RETURN_LINE];
  Result.Facts:= [LongText('Covered by: '), 'Reads: C:\' + DupeString('AVeryLongFolderNameWithoutAnyBlank\', 12) + 'Shop.ini'];
  Result.Diagnostics:= [LongText('[object-leak] Object "List" may be leaked: ')];
end;

function LongCallers: TArray<TDragLintCallerInfo>;
begin
  SetLength(Result, 3);
  for var I: Integer:= 0 to High(Result) do
  begin
    Result[I].FilePath:= 'C:\Shop\Shop.Orders.Calculation.pas';
    Result[I].Line:= 120 + I;
    Result[I].CodeText:= LongText('Sum:= Sum - Order.CalculateDiscount(');
  end;
end;

procedure Jump(AQName: string; ALine: Integer);
begin
  JumpedTo:= ALine;
end;

{ A click on the last row of the long return value goes to its source line. }
function ClickFault(pForm: TDragLintHoverForm): string;
begin
  var Edit: TRichEdit:= Body(pForm);
  var At: Integer:= string(Edit.Text).Replace(#13#10, #13).LastIndexOf('Returning40 +');
  if At < 0 then Exit('the return value is not in the text');
  Edit.SelStart:= At;
  JumpedTo:= 0;
  Edit.OnClick(Edit);
  for var I: Integer:= 1 to 50 do
  begin
    CheckSynchronize(10);
    Application.ProcessMessages;
    if JumpedTo <> 0 then Break;
  end;
  Result:= if JumpedTo = RETURN_LINE then '' else Format('went to line %d', [JumpedTo]);
end;

procedure Size(const pId: string; pForm: TForm);
begin
  Writeln(Format('[SIZE] %s %d x %d, body %d high, %d rows', [pId, pForm.Width, pForm.Height, Body(pForm).Height, Rows(Body(pForm))]));
end;

procedure LongCards(const pLook: string; pPPI: Integer);
begin
  var Area: TRect:= Screen.PrimaryMonitor.WorkareaRect;
  var F: TDragLintHoverForm:= TDragLintHoverForm.CreateHover(nil, pPPI);
  try
    F.LayoutAt(Area.Left, Area.Top, LongModel, LongCallers, False, HOVER_NO_ANCHOR, 0);
    Size(Format('long card, %s, %d dpi', [pLook, pPPI]), F);
    Check(Format('long card, %s, %d dpi', [pLook, pPPI]), Fault(F, pPPI, Area));
    var Text: string:= Edits(F)[0].Text + Edits(F)[1].Text;
    Check(Format('long card is complete, %s, %d dpi', [pLook, pPPI]), if Text.Contains('pLast: Integer): Currency') and
      Text.Contains(LongText('Covered by: ')) and Text.Contains('\Shop.ini') then '' else 'a text is missing');
    var L: TListView:= Grid(F);
    var Tip: string:= '';
    if Assigned(L.OnInfoTip) then L.OnInfoTip(L, L.Items[1], Tip);
    Check(Format('a cut caller row has its text in the hint, %s, %d dpi', [pLook, pPPI]),
      if Tip.Contains(LongCallers[1].CodeText) and Tip.Contains(LongCallers[1].FilePath + ' (121)') then '' else 'hint: ' + Tip);
  finally
    F.Free;
  end;
  { the click closes the card, and the card frees itself }
  F:= TDragLintHoverForm.CreateHover(Application, pPPI);
  F.LayoutAt(Area.Left, Area.Top, LongModel, nil, False, HOVER_NO_ANCHOR, 0);
  Check(Format('a click on a broken line, %s, %d dpi', [pLook, pPPI]), ClickFault(F));
  FreeDragLintHovers;
  F:= TDragLintHoverForm.CreateHover(nil, pPPI);
  try
    F.LayoutAt(Area.Left, Area.Top, 'Diagnostics', LongText('[object-leak] '), nil, False, HOVER_NO_ANCHOR, 0);
    Check(Format('long text without a model, %s, %d dpi', [pLook, pPPI]), Fault(F, pPPI, Area));
  finally
    F.Free;
  end;
end;

{ Rows and lines are the same in number: nothing was broken. }
function BrokenFault(pForm: TDragLintHoverForm): string;
begin
  Result:= '';
  for var Edit: TRichEdit in Edits(pForm) do
  begin
    var Lines: Integer:= string(Edit.Text).Replace(#13#10, #13).CountChar(#13) + 1;
    if Rows(Edit) <> Lines then Result:= Result + Format('%d lines in %d rows; ', [Lines, Rows(Edit)]);
  end;
end;

procedure ShortCards(const pLook: string; pPPI: Integer);
var
  Model: TDragLintHoverModel;
begin
  Model:= Default(TDragLintHoverModel);
  Model.QualifiedName:= 'Shop.TOrder.Close';
  Model.Signature:= 'function Close(pNow: Boolean): Integer';
  Model.UnitFile:= 'Shop.pas';
  Model.DefLine:= 12;
  Model.ReturnType:= 'Integer';
  Model.Returns:= ['FCount'];
  Model.ReturnLines:= [15];
  Model.Facts:= ['Complexity: 14', 'Reads: FCount'];
  var Area: TRect:= Screen.PrimaryMonitor.WorkareaRect;
  var F: TDragLintHoverForm:= TDragLintHoverForm.CreateHover(nil, pPPI);
  try
    F.LayoutAt(Area.Left, Area.Top, Model, nil, False, HOVER_NO_ANCHOR, 0);
    Size(Format('short card, %s, %d dpi', [pLook, pPPI]), F);
    Check(Format('short card, %s, %d dpi', [pLook, pPPI]), Fault(F, pPPI, Area) + BrokenFault(F));
  finally
    F.Free;
  end;
  F:= TDragLintHoverForm.CreateHover(nil, pPPI);
  try
    F.LayoutAt(Area.Left, Area.Top, 'Diagnostics', '[magic-literal] The number 42 appears in the code.', nil, True, HOVER_NO_ANCHOR, 0);
    Size(Format('short text, %s, %d dpi', [pLook, pPPI]), F);
    Check(Format('short text, %s, %d dpi', [pLook, pPPI]), Fault(F, pPPI, Area) + BrokenFault(F));
  finally
    F.Free;
  end;
end;

begin
  if OnOwnDesktop then Exit;
  SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
  Application.Initialize;
  try
    GOnNavigateToQname:= Jump;
    Writeln(Format('[AREA] %d x %d', [Screen.PrimaryMonitor.WorkareaRect.Width, Screen.PrimaryMonitor.WorkareaRect.Height]));
    for var Look: string in TArray<string>.Create('Consolas 9', 'Verdana 11') do
    begin
      InstallFont(Look.Split([' '])[0], Look.Split([' '])[1].ToInteger);
      for var PPI: Integer in SCALES do
      begin
        LongCards(Look, PPI);
        ShortCards(Look, PPI);
      end;
    end;
  except
    on E: Exception do Check('harness ran to its end', E.ClassName + ': ' + E.Message);
  end;
  Writeln('FAILED: ', Failed);
  if Failed > 0 then Halt(1);
end.
