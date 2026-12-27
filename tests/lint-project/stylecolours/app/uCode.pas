unit uCode;

interface

uses
  System.Types, Vcl.Controls, Vcl.Graphics, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls;

type
  TCodeForm = class(TForm)
    NameEdit: TEdit;
    WarningPanel: TPanel;
    List: TListBox;
    Memo: TRichEdit;
    procedure ShowState(pBad: Boolean);
    procedure ShowPlain;
    procedure ShowText;
    procedure ListDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure ListDrawText(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure ListDrawBoth(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure ListDrawRed(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure ListDrawSwatch(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure ListDrawNumber(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure ListDrawBar(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure ListDrawClear(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure PrintReport(pBitmap: TBitmap);
  end;

implementation

procedure TCodeForm.ShowState(pBad: Boolean);
begin
  if pBad then
    NameEdit.Color:= clYellow { hit:colour-fixed-in-code }
  else
    NameEdit.Color:= clWhite;
  NameEdit.Font.Color:= clRed;
  Memo.SelAttributes.Color:= clBlue;
  with NameEdit.Font do
    Color:= clBlue;
  NameEdit.Color:= clWindow;
  WarningPanel.Color:= clYellow;
  if pBad then
  begin
    NameEdit.Color:= clYellow;
    NameEdit.Font.Color:= clBlack;
  end;
end;

procedure TCodeForm.ShowPlain;
begin
  NameEdit.Color:= clWhite; { hit:colour-fixed-in-code }
end;

procedure TCodeForm.ShowText;
begin
  NameEdit.Font.Color:= RGB(0, 0, 0); { hit:colour-fixed-in-code }
end;

procedure TCodeForm.ListDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
begin
  if Index = 1 then
    List.Canvas.Brush.Color:= clYellow; { hit:paint-colour-half-pair }
  List.Canvas.TextRect(Rect, Rect.Left, Rect.Top, List.Items[Index]);
end;

procedure TCodeForm.ListDrawText(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
begin
  with List.Canvas do
  begin
    Font.Color:= clNavy; { hit:paint-colour-half-pair }
    TextOut(Rect.Left, Rect.Top, List.Items[Index]);
  end;
end;

procedure TCodeForm.ListDrawBoth(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
begin
  List.Canvas.Brush.Color:= clYellow;
  List.Canvas.Font .Color:= clBlack;
  List.Canvas.TextRect(Rect, Rect.Left, Rect.Top, List.Items[Index]);
end;

procedure TCodeForm.ListDrawRed(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
begin
  List.Canvas.Font.Color:= clRed;
  List.Canvas.TextOut(Rect.Left, Rect.Top, List.Items[Index]);
end;

procedure TCodeForm.ListDrawSwatch(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
begin
  List.Canvas.Brush.Color:= clYellow;
  List.Canvas.FillRect(Rect);
end;

procedure TCodeForm.ListDrawNumber(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
begin
  List.Canvas.Brush.Color:= $00A5FFA5; { hit:component-hardcoded-color }
  List.Canvas.TextRect(Rect, Rect.Left, Rect.Top, List.Items[Index]);
end;

procedure TCodeForm.ListDrawBar(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
begin
  List.Canvas.TextOut(Rect.Left, Rect.Top, List.Items[Index]);
  List.Canvas.Brush.Color:= clYellow;
  List.Canvas.FillRect(Rect);
end;

procedure TCodeForm.ListDrawClear(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
begin
  List.Canvas.Brush.Style:= bsClear;
  List.Canvas.Font.Color:= clBlack;
  List.Canvas.TextOut(Rect.Left, Rect.Top, List.Items[Index]);
end;

procedure TCodeForm.PrintReport(pBitmap: TBitmap);
begin
  pBitmap.Canvas.Brush.Color:= clWhite;
  Color:= clWhite;
end;

end.
