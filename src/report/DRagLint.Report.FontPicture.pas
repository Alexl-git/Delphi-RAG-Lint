unit DRagLint.Report.FontPicture;

{ drag-lint 2.12 -- lane FONTSIZE312: a line of text drawn by Windows with a font, as a PNG for a page. The browser would draw it in its own way, with
  other edges and other sizes than a form. Grey edges, never ClearType, so that every PC gives the same picture. }

interface

/// <summary>Draws the sample line.</summary>
/// <param name="pFont">A font that is on this PC; for another one Windows would draw a replacement.</param>
/// <param name="pPixels">Height of the font in pixels.</param>
/// <returns>A data: address for an img element, black on white; '' when nothing could be drawn.</returns>
function FontPicture(const pFont: string; pPixels: Integer): string;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.NetEncoding,
  Winapi.Windows,
  Vcl.Graphics,
  Vcl.Imaging.pngimage;

const
  SAMPLE = 'The quick brown fox: Save, Customer no. 0123';
  MARGIN = 3;

function FontPicture(const pFont: string; pPixels: Integer): string;
begin
  Result:= '';
  var Bitmap:= TBitmap.Create;
  var Picture:= TPngImage.Create;
  var Bytes:= TBytesStream.Create;
  var Text:= TBase64Encoding.Create(0);
  try
    Bitmap.PixelFormat:= pf24bit;
    Bitmap.Canvas.Font.PixelsPerInch:= 96;
    Bitmap.Canvas.Font.Quality:= fqAntialiased;
    Bitmap.Canvas.Font.Name:= pFont;
    Bitmap.Canvas.Font.Height:= -pPixels;
    Bitmap.Canvas.Font.Color:= clBlack;
    var Size:= Bitmap.Canvas.TextExtent(SAMPLE);
    if Size.cx <= 0 then
      Exit;
    Bitmap.SetSize(Size.cx + 2 * MARGIN, Size.cy + 2 * MARGIN);
    Bitmap.Canvas.Brush.Color:= clWhite;
    Bitmap.Canvas.FillRect(TRect.Create(0, 0, Bitmap.Width, Bitmap.Height));
    Bitmap.Canvas.TextOut(MARGIN, MARGIN, SAMPLE);
    Picture.Assign(Bitmap);
    Picture.SaveToStream(Bytes);
    Result:= 'data:image/png;base64,' + Text.EncodeBytesToString(Copy(Bytes.Bytes, 0, Bytes.Size));
  finally
    Text.Free;
    Bytes.Free;
    Picture.Free;
    Bitmap.Free;
  end;
end;

end.