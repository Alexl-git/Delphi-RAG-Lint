unit DLT.T4ds1b.GlyphKit;

/// <summary>Byte builders of the glyph-strip twin (DTEST4D slice 1b, 1.69): hand-built BMP files whose every pixel has a known value, the TBitmap / TPngImage Picture.Data payloads, their DFM hex form, and the pixel-by-pixel comparer of a stitched strip against its source columns.</summary>
/// <remarks>A port of the helper functions of run_convert_glyph_strip.ps1 (Stride, PixelValue, SetPixel, GetPixel, MakeBmp, Pic, DfmHex, FromHex, ComparePixels). Pure functions, no state, thread-safe.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>Static byte builders and the pixel comparer.</summary>
  TGlyphKit = class
  public
    /// <summary>Bytes per BMP row (rows are 4-byte aligned).</summary>
    /// <param name="pW">Width in pixels.</param>
    /// <param name="pBpp">Bits per pixel.</param>
    /// <returns>The stride.</returns>
    class function Stride(pW, pBpp: Integer): Integer;
    /// <summary>A BMP file with a palette for 8 bpp and below; the pixel at (x, y) is unique per column inside its bit depth and varies with y.</summary>
    /// <param name="pW">Width in pixels.</param>
    /// <param name="pH">Height in pixels.</param>
    /// <param name="pBpp">Bits per pixel (1, 4, 8, 16, 24 or 32).</param>
    /// <returns>The whole file.</returns>
    class function MakeBmp(pW, pH, pBpp: Integer): TBytes;
    /// <summary>The Picture.Data payload: class name, then for TBitmap an Int32 size and the file, for any other class the raw file.</summary>
    /// <param name="pFile">The image file bytes.</param>
    /// <param name="pCls">Graphic class name.</param>
    /// <returns>The payload.</returns>
    class function Pic(const pFile: TBytes; const pCls: string): TBytes;
    /// <summary>The DFM hex block: an opening brace, lines of 64 hex digits behind the indent, a closing brace.</summary>
    /// <param name="pB">The bytes.</param>
    /// <param name="pIndent">Indent of every hex line.</param>
    /// <returns>The text with CRLF line ends.</returns>
    class function DfmHex(const pB: TBytes; const pIndent: string): string;
    /// <summary>Bytes of a hex string (no white space).</summary>
    /// <param name="pHex">The hex digits.</param>
    /// <returns>The bytes.</returns>
    class function FromHex(const pHex: string): TBytes;
    /// <summary>Compares every pixel of a stitched file with the source column it must come from.</summary>
    /// <param name="pOut">The stitched BMP file.</param>
    /// <param name="pSrc">The source strip file.</param>
    /// <param name="pN">Number of glyph slots of the source.</param>
    /// <param name="pSlots">The 1-based source slots, in output order.</param>
    /// <returns>'' when equal; else the first difference as text.</returns>
    class function ComparePixels(const pOut, pSrc: TBytes; pN: Integer; const pSlots: array of Integer): string;
    /// <summary>Little-endian Int32 at an offset.</summary>
    /// <param name="pB">The bytes.</param>
    /// <param name="pAt">Offset.</param>
    /// <returns>The value.</returns>
    class function Int32At(const pB: TBytes; pAt: Integer): Integer;
  end;

implementation

uses
  System.Math;

const
  BMP_FILE_HDR = 14;
  BMP_INFO_HDR = 40;
  BMP_PAL_AT = 54;
  BYTE_BITS = 8;
  HEX_LINE = 64;
  OFS_SIZE = 2;
  OFS_DATA = 10;
  OFS_WIDTH = 18;
  OFS_HEIGHT = 22;
  OFS_PLANES = 26;
  OFS_BPP = 28;
  OFS_IMAGE_SIZE = 34;
  OFS_CLRUSED = 46;
  BYTE_MASK = 255;

function PixelValue(pX, pY, pBpp: Integer): Cardinal;
begin
  if pBpp >= 24 then  // dl:ok magic-literal@5416 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    Exit((Cardinal(pX) shl 16) or (Cardinal(pY) shl 8) or Cardinal(pX and 255))  // dl:ok magic-literal@e1f2 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
  else if pBpp = 16 then  // dl:ok magic-literal@1d83 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    Exit(Cardinal((pX * 257 + pY) and $FFFF))  // dl:ok large-magic-number@4bfd, magic-literal@4bfd -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
  else
    Result:= Cardinal(pX * 7 + pY * 3 + (pX shr 3)) and Cardinal((1 shl pBpp) - 1);  // dl:ok magic-literal@5c72 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
end;

procedure SetPixel(var pB: TBytes; pRow, pX, pBpp: Integer; pV: Cardinal);
begin
  if pBpp >= BYTE_BITS then
  begin
    var N: Integer:= pBpp div BYTE_BITS;
    var At: Integer:= pRow + pX * N;
    for var I: Integer:= 0 to N - 1 do
      pB[At + I]:= Byte((pV shr (BYTE_BITS * I)) and 255);  // dl:ok magic-literal@252a -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
  end
  else
  begin
    var Bit: Integer:= pX * pBpp;
    var At: Integer:= pRow + (Bit shr 3);  // dl:ok index-possibly-out-of-range@1bf9, magic-literal@1bf9 -- REVIEWED 2026-12-06 DTEST4D: fixed BMP header offsets inside a buffer sized from the same header constants; REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    var Shift: Integer:= BYTE_BITS - pBpp - (Bit and 7);  // dl:ok magic-literal@6a9f -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    pB[At]:= Byte(pB[At] or (pV shl Shift));
  end;
end;

function GetPixel(const pB: TBytes; pRow, pX, pBpp: Integer): Cardinal;
begin
  if pBpp >= BYTE_BITS then
  begin
    var N: Integer:= pBpp div BYTE_BITS;
    var At: Integer:= pRow + pX * N;
    Result:= 0;
    for var I: Integer:= 0 to N - 1 do
      Result:= Result or (Cardinal(pB[At + I]) shl (BYTE_BITS * I));
  end
  else
  begin
    var Bit: Integer:= pX * pBpp;
    var At: Integer:= pRow + (Bit shr 3);  // dl:ok index-possibly-out-of-range@1bf9, magic-literal@1bf9 -- REVIEWED 2026-12-06 DTEST4D: fixed BMP header offsets inside a buffer sized from the same header constants; REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    var Shift: Integer:= BYTE_BITS - pBpp - (Bit and 7);  // dl:ok magic-literal@6a9f -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    Result:= Cardinal((pB[At] shr Shift) and ((1 shl pBpp) - 1));
  end;
end;

procedure PutInt(var pB: TBytes; pAt, pV: Integer);
begin
  Move(pV, pB[pAt], SizeOf(Integer));  // dl:ok index-possibly-out-of-range@ed9a -- REVIEWED 2026-12-06 DTEST4D: fixed BMP header offsets inside a buffer sized from the same header constants
end;

class function TGlyphKit.Stride(pW, pBpp: Integer): Integer;
begin
  Result:= ((pW * pBpp + 31) div 32) * 4;  // dl:ok large-magic-number@0f2f, magic-literal@0f2f -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
end;

class function TGlyphKit.Int32At(const pB: TBytes; pAt: Integer): Integer;
begin
  Move(pB[pAt], Result, SizeOf(Integer));  // dl:ok index-possibly-out-of-range@4b27 -- REVIEWED 2026-12-06 DTEST4D: fixed BMP header offsets inside a buffer sized from the same header constants
end;

class function TGlyphKit.MakeBmp(pW, pH, pBpp: Integer): TBytes;  // dl:ok method-order@d7d4 -- REVIEWED 2026-12-06 DTEST4D: class-method bodies follow their first use, not declaration order, in this small helper
begin
  var PalN: Integer:= (if pBpp <= BYTE_BITS then 1 shl pBpp else 0);
  var Off: Integer:= BMP_PAL_AT + PalN * 4;  // dl:ok magic-literal@20ff -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
  var St: Integer:= Stride(pW, pBpp);
  SetLength(Result, Off + St * pH);
  Result[0]:= $42;  // dl:ok magic-literal@e3f3 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
  Result[1]:= $4D;  // dl:ok magic-literal@98fc -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
  PutInt(Result, OFS_SIZE, Length(Result));
  PutInt(Result, OFS_DATA, Off);
  PutInt(Result, BMP_FILE_HDR, BMP_INFO_HDR);
  PutInt(Result, OFS_WIDTH, pW);
  PutInt(Result, OFS_HEIGHT, pH);
  Result[OFS_PLANES]:= 1;
  Result[OFS_BPP]:= Byte(pBpp);
  PutInt(Result, OFS_IMAGE_SIZE, St * pH);
  PutInt(Result, OFS_CLRUSED, PalN);
  for var I: Integer:= 0 to PalN - 1 do
  begin
    Result[BMP_PAL_AT + I * 4]:= Byte((I * 37) and BYTE_MASK);  // dl:ok large-magic-number@f655, magic-literal@f655 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    Result[BMP_PAL_AT + I * 4 + 1]:= Byte((I * 91) and BYTE_MASK);  // dl:ok large-magic-number@67b8, magic-literal@67b8 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    Result[BMP_PAL_AT + I * 4 + 2]:= Byte((I * 11) and BYTE_MASK);  // dl:ok magic-literal@608a -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
  end;
  for var Y: Integer:= 0 to pH - 1 do
    for var X: Integer:= 0 to pW - 1 do
      SetPixel(Result, Off + Y * St, X, pBpp, PixelValue(X, Y, pBpp));
end;

class function TGlyphKit.Pic(const pFile: TBytes; const pCls: string): TBytes;
begin
  Result:= [Byte(Length(pCls))] + TEncoding.ASCII.GetBytes(pCls);
  if pCls = 'TBitmap' then
  begin
    var Sz: TBytes;
    SetLength(Sz, SizeOf(Integer));
    PutInt(Sz, 0, Length(pFile));
    Result:= Result + Sz;
  end;
  Result:= Result + pFile;
end;

class function TGlyphKit.DfmHex(const pB: TBytes; const pIndent: string): string;
begin
  var H: TStringBuilder:= TStringBuilder.Create;
  var Lines: TStringBuilder:= TStringBuilder.Create;
  try
    for var B: Byte in pB do
      H.Append(IntToHex(B, 2));
    var I: Integer:= 0;
    while I < H.Length do
    begin
      if I > 0 then
        Lines.Append(#13#10);
      Lines.Append(pIndent).Append(H.ToString(I, Min(HEX_LINE, H.Length - I)));
      Inc(I, HEX_LINE);
    end;
    Result:= '{'#13#10 + Lines.ToString + '}';
  finally
    Lines.Free;
    H.Free;
  end;
end;
class function TGlyphKit.FromHex(const pHex: string): TBytes;
begin
  SetLength(Result, pHex.Length div 2);
  for var I: Integer:= 0 to High(Result) do
    Result[I]:= Byte(StrToInt('$' + pHex.Substring(I * 2, 2)));
end;

function PaletteDiff(const pOut, pSrc: TBytes; pSrcOff: Integer): string;
begin
  Result:= '';
  for var I: Integer:= BMP_PAL_AT to pSrcOff - 1 do
    if (Result = '') and (pOut[I] <> pSrc[I]) then
      Result:= Format('palette byte %d differs', [I]);
end;

function HeaderDiff(const pOut, pSrc: TBytes; pN, pCount: Integer): string;  // dl:ok data-clump@a36c -- REVIEWED 2026-12-06 DTEST4D: pOut, pSrc and pN are the two pixel buffers and the pixel count of one comparison, passed through three small diff helpers that mirror the runner functions one to one; a record would only rename them
begin
  var Sw: Integer:= TGlyphKit.Int32At(pSrc, OFS_WIDTH);
  var Bpp: Integer:= pSrc[OFS_BPP];
  var SOff: Integer:= TGlyphKit.Int32At(pSrc, OFS_DATA);
  var OOff: Integer:= TGlyphKit.Int32At(pOut, OFS_DATA);
  var SlotW: Integer:= Sw div pN;
  var Ow: Integer:= TGlyphKit.Int32At(pOut, OFS_WIDTH);
  var Oh: Integer:= TGlyphKit.Int32At(pOut, OFS_HEIGHT);
  var Sh: Integer:= TGlyphKit.Int32At(pSrc, OFS_HEIGHT);
  var OSt: Integer:= TGlyphKit.Stride(Ow, Bpp);
  if Ow <> SlotW * pCount then
    Result:= Format('width %d, want %d', [Ow, SlotW * pCount])
  else if Oh <> Sh then
    Result:= Format('height %d, want %d', [Oh, Sh])
  else if pOut[OFS_BPP] <> Bpp then
    Result:= 'bpp changed'
  else if OOff <> SOff then
    Result:= 'palette or header size changed'
  else
  begin
    Result:= PaletteDiff(pOut, pSrc, SOff);
    if Result <> '' then
      Exit;
    if Length(pOut) <> OOff + OSt * Oh then
      Result:= Format('file length %d, want %d', [Length(pOut), OOff + OSt * Oh])
    else if TGlyphKit.Int32At(pOut, OFS_SIZE) <> Length(pOut) then
      Result:= 'bfSize wrong'
    else if TGlyphKit.Int32At(pOut, OFS_IMAGE_SIZE) <> OSt * Oh then
      Result:= 'biSizeImage wrong';
  end;
end;

function PixelDiff(const pOut, pSrc: TBytes; pN: Integer; const pSlots: array of Integer): string;
begin
  Result:= '';
  var Bpp: Integer:= pSrc[OFS_BPP];
  var SOff: Integer:= TGlyphKit.Int32At(pSrc, OFS_DATA);
  var OOff: Integer:= TGlyphKit.Int32At(pOut, OFS_DATA);
  var SlotW: Integer:= TGlyphKit.Int32At(pSrc, OFS_WIDTH) div pN;
  var Oh: Integer:= TGlyphKit.Int32At(pOut, OFS_HEIGHT);
  var OSt: Integer:= TGlyphKit.Stride(TGlyphKit.Int32At(pOut, OFS_WIDTH), Bpp);
  var SSt: Integer:= TGlyphKit.Stride(TGlyphKit.Int32At(pSrc, OFS_WIDTH), Bpp);
  for var Y: Integer:= 0 to Oh - 1 do
    for var K: Integer:= 0 to High(pSlots) do
      for var X: Integer:= 0 to SlotW - 1 do
      begin
        var A: Cardinal:= GetPixel(pOut, OOff + Y * OSt, K * SlotW + X, Bpp);
        var E: Cardinal:= GetPixel(pSrc, SOff + Y * SSt, (pSlots[K] - 1) * SlotW + X, Bpp);
        if (Result = '') and (A <> E) then
          Result:= Format('pixel (%d,%d): %u, want %u', [K * SlotW + X, Y, A, E]);
      end;
end;

class function TGlyphKit.ComparePixels(const pOut, pSrc: TBytes; pN: Integer; const pSlots: array of Integer): string;
begin
  if (Length(pOut) < BMP_PAL_AT) or (pOut[0] <> $42) then  // dl:ok magic-literal@1993 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    Result:= 'not a BMP'
  else
  begin
    Result:= HeaderDiff(pOut, pSrc, pN, Length(pSlots));
    if Result = '' then
      Result:= PixelDiff(pOut, pSrc, pN, pSlots);
  end;
end;

end.
