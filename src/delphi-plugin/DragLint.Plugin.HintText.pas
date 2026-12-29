unit DragLint.Plugin.HintText;

{ 2.12 IDELOOK312: the grey hint of an empty search field ("type part of a name"). Windows draws the hint of TEdit.TextHint in
  its own dark grey, whatever the colours of the field: on a dark IDE theme it cannot be read. SetReadableHint keeps that
  property and draws the hint again, over the old one, in a grey made from the field's own two colours. }

interface

uses
  System.UITypes,
  Vcl.StdCtrls;

/// <summary>Gives an edit a hint that is shown while it is empty and has no focus, readable in a light and a dark theme.</summary>
/// <param name="pEdit">The edit; it owns what this call adds.</param>
/// <param name="pHint">The hint; a later call replaces it.</param>
/// <remarks>Main thread only. The colours are asked at every paint, so a change of the theme needs no call.</remarks>
procedure SetReadableHint(pEdit: TEdit; const pHint: string);

/// <summary>The colour of a hint: dimmer than the text, with a contrast of at least 4.5 to 1 against the background where the
/// text itself has that.</summary>
/// <param name="pText">The text colour of the field.</param>
/// <param name="pBack">The background of the field.</param>
/// <returns>An RGB colour between the two.</returns>
function HintColor(pText, pBack: TColor): TColor;

/// <summary>The contrast of two colours as WCAG 2 defines it.</summary>
/// <param name="pOne">A colour; system colours are resolved.</param>
/// <param name="pTwo">The other colour.</param>
/// <returns>1 (equal) to 21 (black and white).</returns>
function ColorContrast(pOne, pTwo: TColor): Double;

implementation

uses
  System.Classes,
  System.Types,
  System.Math,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Graphics;

const
  READABLE_CONTRAST = 4.5; { WCAG 2 level AA for normal text }
  FULL_SHARE        = 100;
  FIRST_SHARE       = 60;  { percent of the text colour in the hint: dimmer than text }
  SHARE_STEP        = 5;

type
  { Draws the hint of the edit that owns it. }
  THintPainter = class(TComponent)
  strict private
    FEdit   : TEdit;
    FOldProc: TWndMethod;
    procedure EditProc(var AMessage: TMessage);
    procedure PaintHint(pDC: HDC);
    function ShowsHint: Boolean;
  public
    constructor Create(AOwner: TComponent); override;
  end;

function LinearOf(pChannel: Byte): Double;
begin
  var Part:= pChannel / High(Byte);
  Result:= if Part <= 0.03928 then Part / 12.92 else Power((Part + 0.055) / 1.055, 2.4);  // dl:ok magic-literal@b383 -- REVIEWED 2026-12-29 IDELOOK312: the sRGB curve as WCAG 2 prints it
end;

function LuminanceOf(pColor: TColor): Double;
begin
  var Rgb: TColorRef:= ColorToRGB(pColor);
  Result:= 0.2126 * LinearOf(GetRValue(Rgb)) + 0.7152 * LinearOf(GetGValue(Rgb)) + 0.0722 * LinearOf(GetBValue(Rgb));  // dl:ok magic-literal@e660 -- REVIEWED 2026-12-29 IDELOOK312: the weights of WCAG 2
end;

function ColorContrast(pOne, pTwo: TColor): Double;
const
  FLARE = 0.05; { WCAG 2: light the screen reflects }
begin
  var One:= LuminanceOf(pOne);
  var Two:= LuminanceOf(pTwo);
  Result:= (Max(One, Two) + FLARE) / (Min(One, Two) + FLARE);
end;

function Mixed(pText, pBack: TColorRef; pShare: Integer): TColor;

  function Channel(pOver, pUnder: Byte): Byte;
  begin
    Result:= (pOver * pShare + pUnder * (FULL_SHARE - pShare)) div FULL_SHARE;
  end;

begin
  Result:= TColor(RGB(Channel(GetRValue(pText), GetRValue(pBack)), Channel(GetGValue(pText), GetGValue(pBack)),
    Channel(GetBValue(pText), GetBValue(pBack))));
end;

function HintColor(pText, pBack: TColor): TColor;
begin
  var Share:= FIRST_SHARE;
  repeat
    Result:= Mixed(ColorToRGB(pText), ColorToRGB(pBack), Share);
    Inc(Share, SHARE_STEP);
  until (Share > FULL_SHARE) or (ColorContrast(Result, pBack) >= READABLE_CONTRAST);
end;

constructor THintPainter.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FEdit:= AOwner as TEdit;
  FOldProc:= FEdit.WindowProc;
  FEdit.WindowProc:= EditProc;
end;

function THintPainter.ShowsHint: Boolean;
begin
  Result:= (FEdit.TextHint <> '') and FEdit.HandleAllocated and not FEdit.Focused and (GetWindowTextLength(FEdit.Handle) = 0);
end;

{ The brush and both colours are what the field itself paints with: its parent answers WM_CTLCOLOREDIT, a style included. }
procedure THintPainter.PaintHint(pDC: HDC);
begin
  var Saved:= SaveDC(pDC);
  try
    var Brush: HBRUSH:= SendMessage(GetParent(FEdit.Handle), WM_CTLCOLOREDIT, WPARAM(pDC), LPARAM(FEdit.Handle));
    var Area: TRect;
    SendMessage(FEdit.Handle, EM_GETRECT, 0, LPARAM(@Area));
    if Brush <> 0 then FillRect(pDC, Area, Brush);
    SelectObject(pDC, FEdit.Font.Handle);
    SetTextColor(pDC, TColorRef(HintColor(GetTextColor(pDC), GetBkColor(pDC))));
    SetBkMode(pDC, TRANSPARENT);
    DrawText(pDC, PChar(FEdit.TextHint), Length(FEdit.TextHint), Area, DT_LEFT or DT_TOP or DT_SINGLELINE or DT_NOPREFIX);
  finally
    RestoreDC(pDC, Saved);
  end;
end;

procedure THintPainter.EditProc(var AMessage: TMessage);
begin
  FOldProc(AMessage);
  if (AMessage.Msg <> WM_PAINT) or not ShowsHint then Exit;
  if AMessage.WParam <> 0 then PaintHint(HDC(AMessage.WParam)) { asked to paint into a bitmap }
  else
  begin
    var Canvas:= GetDC(FEdit.Handle);
    try
      PaintHint(Canvas);
    finally
      ReleaseDC(FEdit.Handle, Canvas);
    end;
  end;
end;

procedure SetReadableHint(pEdit: TEdit; const pHint: string);
begin
  pEdit.TextHint:= pHint;
  for var I:= 0 to pEdit.ComponentCount - 1 do
    if pEdit.Components[I] is THintPainter then Exit;
  THintPainter.Create(pEdit); { the edit owns it }
end;

end.
