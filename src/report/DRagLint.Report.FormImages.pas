unit DRagLint.Report.FormImages;

{ drag-lint 2.12, Form Check, lane FORMS312: the pictures of the buttons and tabs of a form, for the drawing of the form on a page. A picture is read from the
  form file: Glyph.Data, or the image list that Images and ImageIndex name, when that list stands on the same form. Windows itself reads the stored list.
  Nothing is started and no window is made.

  A picture that cannot be read keeps its size and has no data; the page shows an empty frame for it. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DRagLint.Visual.Model;

type
  /// <summary>One picture.</summary>
  TFormImage = record
    /// <summary>Its size in pixels; 0 = the control has no picture.</summary>
    Width, Height: Integer;
    /// <summary>A PNG as a data address for a page; '' = it could not be read.</summary>
    Address: string;
    /// <summary>Has the control a picture?</summary>
    /// <returns>True for one with a size.</returns>
    function Exists: Boolean;
  end;

  /// <summary>Reads the pictures of one form and keeps them.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TFormImages = class
  strict private
    FForm: TVisualForm;
    FFiles: TDictionary<string, TArray<string>>;
    FKnown: TDictionary<string, TFormImage>;
    function BytesOf(const pProp: TVisualProp): TBytes;
    function FromList(const pList: TVisualObject; pIndex: Integer): TFormImage;
    function FromGlyph(const pObj: TVisualObject; const pProp: TVisualProp): TFormImage;
  public
    /// <summary>Reads nothing yet.</summary>
    /// <param name="pForm">The form; stays owned by the caller.</param>
    constructor Create(const pForm: TVisualForm);
    /// <summary>Frees what was read.</summary>
    destructor Destroy; override;
    /// <summary>The picture of a button or of the tab of a page.</summary>
    /// <param name="pObj">Any object.</param>
    /// <returns>Nothing for an object without a picture and for one whose list is not on the form.</returns>
    function OfObject(const pObj: TVisualObject): TFormImage;
    /// <summary>The size that the pictures of an image list have.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">An object with the property Images.</param>
    /// <returns>As text, 16x16; '' when the object has no ImageIndex, or its list is not on the form.</returns>
    class function SizeInList(const pForm: TVisualForm; const pObj: TVisualObject): string; static;
  end;

implementation

uses
  DRagLint.Core.Encoding,
  System.Classes,
  System.Math,
  System.NetEncoding,
  System.ZLib,
  Winapi.ActiveX,
  Winapi.CommCtrl,
  Winapi.Windows,
  DRagLint.Report.FormSource;

const
  LIST_SIZE = 16; { the size that an image list omits }
  LARGEST = 64;   { a larger picture makes the page heavy }
  BYTES_PER_PIXEL = 4;
  BITS_OF_A_BYTE = 8;
  COLOURS_WITH_ALPHA = 6; { the kind of picture in a PNG }
  { where a colour stands in a pixel }
  BLUE = 0;
  GREEN = 8;
  RED = 16;
  ROW_BITS = 32; { a row of a bitmap file ends at a multiple of them }
  ADDRESS = 'data:image/png;base64,';
  PNG_MARK: array[0..7] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A);
  OPAQUE_PIXEL = $FF000000;

function TFormImage.Exists: Boolean;
begin
  Result:= (Width > 0) and (Height > 0);
end;

{ ---------- PNG ---------- }

procedure AddNumber(const pInto: TStream; pValue: Cardinal);
begin
  { PNG has the high byte first }
  for var I:= SizeOf(pValue) - 1 downto 0 do
  begin
    var One:= Byte(pValue shr (I * BITS_OF_A_BYTE));
    pInto.WriteBuffer(One, SizeOf(One));
  end;
end;

procedure AddChunk(const pInto: TStream; const pName: string; const pData: TBytes);
begin
  AddNumber(pInto, Length(pData));
  var Checked: TBytes:= TEncoding.ASCII.GetBytes(pName) + pData;
  pInto.WriteBuffer(Checked[0], Length(Checked));
  AddNumber(pInto, crc32(0, PByte(@Checked[0]), Length(Checked)));
end;

{ pPixels: rows from the top, each pixel blue, green, red, alpha. }
function PngOf(const pPixels: TArray<Cardinal>; pWidth, pHeight: Integer): string;
begin
  var Header:= TBytesStream.Create;
  var Png:= TBytesStream.Create;
  try
    AddNumber(Header, pWidth);
    AddNumber(Header, pHeight);
    var Kind: TBytes:= [BITS_OF_A_BYTE, COLOURS_WITH_ALPHA, 0, 0, 0];
    Header.WriteBuffer(Kind[0], Length(Kind));
    var Raw: TBytes;
    SetLength(Raw, pHeight * (1 + pWidth * BYTES_PER_PIXEL));
    var At:= 0;
    for var Y:= 0 to pHeight - 1 do
    begin
      Raw[At]:= 0;
      Inc(At);
      for var X:= 0 to pWidth - 1 do
      begin
        var Pixel:= pPixels[Y * pWidth + X];
        Raw[At]:= Byte(Pixel shr 16);
        Raw[At + 1]:= Byte(Pixel shr 8);
        Raw[At + 2]:= Byte(Pixel);
        Raw[At + 3]:= Byte(Pixel shr 24);
        Inc(At, BYTES_PER_PIXEL);
      end;
    end;
    var Packed_: TBytes;
    ZCompress(Raw, Packed_);
    Png.WriteBuffer(PNG_MARK[0], Length(PNG_MARK));
    AddChunk(Png, 'IHDR', Copy(Header.Bytes, 0, Integer(Header.Size)));
    AddChunk(Png, 'IDAT', Packed_);
    AddChunk(Png, 'IEND', nil);
    Result:= ADDRESS + TNetEncoding.Base64String.EncodeBytesToString(Copy(Png.Bytes, 0, Integer(Png.Size)));
  finally
    Png.Free;
    Header.Free;
  end;
end;

{ ---------- drawing into memory ---------- }

type
  { A picture in memory that Windows can draw into. }
  TCanvasInMemory = record
    DC: HDC;
    Bitmap: HBITMAP;
    Before: HGDIOBJ;
    Bits: PCardinal;
    Width, Height: Integer;
    function Open(pWidth, pHeight: Integer): Boolean;
    procedure Fill(pColor: Cardinal);
    function Pixels: TArray<Cardinal>;
    procedure Close;
  end;

function TCanvasInMemory.Open(pWidth, pHeight: Integer): Boolean;
begin
  Self:= Default(TCanvasInMemory);
  Width:= pWidth;
  Height:= pHeight;
  DC:= CreateCompatibleDC(0);
  var Info:= Default(TBitmapInfo);
  Info.bmiHeader.biSize:= SizeOf(Info.bmiHeader);
  Info.bmiHeader.biWidth:= pWidth;
  Info.bmiHeader.biHeight:= -pHeight;
  Info.bmiHeader.biPlanes:= 1;
  Info.bmiHeader.biBitCount:= BYTES_PER_PIXEL * BITS_OF_A_BYTE;
  var Memory: Pointer:= nil;
  Bitmap:= CreateDIBSection(DC, Info, DIB_RGB_COLORS, Memory, 0, 0);
  Bits:= Memory;
  Result:= (DC <> 0) and (Bitmap <> 0);
  if Result then
    Before:= SelectObject(DC, Bitmap);
end;

procedure TCanvasInMemory.Fill(pColor: Cardinal);
begin
  GdiFlush;
  var At:= Bits;
  for var I:= 1 to Width * Height do
  begin
    At^:= pColor;
    Inc(At);
  end;
end;

function TCanvasInMemory.Pixels: TArray<Cardinal>;
begin
  GdiFlush;
  SetLength(Result, Width * Height);
  Move(Bits^, Result[0], Length(Result) * SizeOf(Cardinal));
end;

procedure TCanvasInMemory.Close;
begin
  if Before <> 0 then
    SelectObject(DC, Before);
  if Bitmap <> 0 then
    DeleteObject(Bitmap);
  if DC <> 0 then
    DeleteDC(DC);
end;

{ One picture drawn on white and on black: what differs lets the ground through. }
function WithAlpha(const pOnWhite, pOnBlack: TArray<Cardinal>): TArray<Cardinal>;
const
  FULL = 255;
begin
  SetLength(Result, Length(pOnWhite));
  for var I:= 0 to High(Result) do
  begin
    var Alpha: Integer:= EnsureRange(FULL - (Integer(pOnWhite[I] shr 8 and $FF) - Integer(pOnBlack[I] shr 8 and $FF)), 0, FULL);
    if Alpha = 0 then
      Continue;
    Result[I]:= Cardinal(Alpha) shl 24;
    for var Shift in [RED, GREEN, BLUE] do
      Result[I]:= Result[I] or Cardinal(Min(FULL, Integer(pOnBlack[I] shr Shift and $FF) * FULL div Alpha)) shl Shift;
  end;
end;

{ ---------- reading ---------- }

constructor TFormImages.Create(const pForm: TVisualForm);
begin
  inherited Create;
  FForm:= pForm;
  FFiles:= TDictionary<string, TArray<string>>.Create;
  FKnown:= TDictionary<string, TFormImage>.Create;
end;

destructor TFormImages.Destroy;
begin
  FKnown.Free;
  FFiles.Free;
  inherited;
end;

{ The bytes of a value in braces. }
function TFormImages.BytesOf(const pProp: TVisualProp): TBytes;
begin
  Result:= nil;
  var Lines: TArray<string>;
  if not FFiles.TryGetValue(pProp.Path, Lines) then
  begin
    Lines:= TSourcePage.ByteText(TFormSource.Read(pProp.Path).Bytes).Split([#10]);
    FFiles.Add(pProp.Path, Lines);
  end;
  var Digits:= TStringBuilder.Create;
  try
    for var I:= pProp.Line - 1 to High(Lines) do
    begin
      var Line:= Lines[I];
      if I = pProp.Line - 1 then
        Line:= Line.Substring(Line.IndexOf('{') + 1);
      Digits.Append(Line.Replace('}', '').Trim);
      if Line.Contains('}') then
        Break;
    end;
    SetLength(Result, Digits.Length div 2);
    if (Result <> nil) and (HexToBin(PChar(Digits.ToString), 0, Result, 0, Length(Result)) <> Length(Result)) then
      Result:= nil;
  finally
    Digits.Free;
  end;
end;

function ListOf(const pForm: TVisualForm; const pObj: TVisualObject; out pIndex: Integer): TVisualObject;
begin
  Result:= nil;
  var From:= pObj;
  if (pObj.Facts.Role = vrPage) and (pObj.Parent <> nil) then
    From:= pObj.Parent;
  var Name:= From.Text('Images');
  { a page has the picture 0 when its file does not say another one }
  pIndex:= StrToIntDef(pObj.Text('ImageIndex'), if From <> pObj then 0 else -1);
  if (Name <> '') and (pIndex >= 0) then
    Result:= pForm.Find(Name);
end;

function SizeOfList(const pList: TVisualObject): TPoint;
begin
  Result:= Point(StrToIntDef(pList.Text('Width'), LIST_SIZE), StrToIntDef(pList.Text('Height'), LIST_SIZE));
end;

class function TFormImages.SizeInList(const pForm: TVisualForm; const pObj: TVisualObject): string;
begin
  var Index: Integer;
  var List:= ListOf(pForm, pObj, Index);
  if List = nil then
    Exit('');
  Result:= Format('%dx%d', [SizeOfList(List).X, SizeOfList(List).Y]);
end;

function ReadList(const pBytes: TBytes): HIMAGELIST;
begin
  Result:= 0;
  if pBytes = nil then
    Exit;
  var Source:= TBytesStream.Create(pBytes);
  var Adapter: IStream:= TStreamAdapter.Create(Source, soOwned);
  Result:= ImageList_Read(Adapter);
end;

function TFormImages.FromList(const pList: TVisualObject; pIndex: Integer): TFormImage;
begin
  Result:= Default(TFormImage);
  Result.Width:= SizeOfList(pList).X;
  Result.Height:= SizeOfList(pList).Y;
  var Prop: TVisualProp;
  if (Max(Result.Width, Result.Height) > LARGEST) or not pList.Find('Bitmap', Prop) then
    Exit;
  var List:= ReadList(BytesOf(Prop));
  if List = 0 then
    Exit;
  var Memory: TCanvasInMemory;
  try
    if (pIndex >= ImageList_GetImageCount(List)) or not Memory.Open(Result.Width, Result.Height) then
      Exit;
    try
      var Drawn: array[Boolean] of TArray<Cardinal>;
      for var White:= False to True do
      begin
        Memory.Fill(if White then $FFFFFF else 0);
        ImageList_Draw(List, pIndex, Memory.DC, 0, 0, ILD_TRANSPARENT);
        Drawn[White]:= Memory.Pixels;
      end;
      Result.Address:= PngOf(WithAlpha(Drawn[True], Drawn[False]), Result.Width, Result.Height);
    finally
      Memory.Close;
    end;
  finally
    ImageList_Destroy(List);
  end;
end;

{ A bitmap file behind its length: the colour of the lower left pixel is transparent, and only the first of several pictures side by side is shown. }
function TFormImages.FromGlyph(const pObj: TVisualObject; const pProp: TVisualProp): TFormImage; // dl:ok too-many-exit-points@2d31 -- REVIEWED 2026-12-28 FORMS312: one guard for each way the bytes can be damaged
const
  COUNT_AT = 4;     { the length before the file }
  START_AT = 14;    { of the value: where the pixels begin }
  HEADER_AT = 18;   { of the value: the header behind the 14 bytes of the file }
  MOST_PICTURES = 4;
begin
  Result:= Default(TFormImage);
  var Parts:= pProp.Text.Split(['x']);
  if Length(Parts) <> 2 then
    Exit;
  var Whole:= StrToIntDef(Parts[0], 0);
  Result.Height:= StrToIntDef(Parts[1], 0);
  if (Whole <= 0) or (Result.Height <= 0) then
    Exit;
  var Count:= if pObj.Has('NumGlyphs') then StrToIntDef(pObj.Text('NumGlyphs'), 1) else if (Whole mod Result.Height = 0) and (Whole div Result.Height <= MOST_PICTURES) then Whole div Result.Height else 1;
  Result.Width:= Whole div Max(1, Count);
  var Bytes:= BytesOf(pProp);
  if (Max(Result.Width, Result.Height) > LARGEST) or (Length(Bytes) < HEADER_AT + SizeOf(TBitmapInfoHeader)) then
    Exit;
  var PixelsAt:= COUNT_AT + PInteger(@Bytes[START_AT])^;
  var Info:= PBitmapInfo(@Bytes[HEADER_AT]);
  if not InRange(PixelsAt, HEADER_AT, High(Bytes)) or (Info.bmiHeader.biSizeImage > Cardinal(Length(Bytes) - PixelsAt)) then
    Exit;
  { without a stored size the rows have to be there }
  var RowSize:= (Whole * Info.bmiHeader.biBitCount + ROW_BITS - 1) div ROW_BITS * (ROW_BITS div BITS_OF_A_BYTE);
  if (Info.bmiHeader.biCompression = BI_RGB) and (RowSize * Result.Height > Length(Bytes) - PixelsAt) then
    Exit;
  var Memory: TCanvasInMemory;
  try
    if not Memory.Open(Whole, Result.Height) or (SetDIBitsToDevice(Memory.DC, 0, 0, Whole, Result.Height, 0, 0, 0, Result.Height, @Bytes[PixelsAt], Info^, DIB_RGB_COLORS) = 0) then
      Exit;
    var Drawn:= Memory.Pixels;
    var Ground:= Drawn[(Result.Height - 1) * Whole] and $FFFFFF;
    var Own: TArray<Cardinal>;
    SetLength(Own, Result.Width * Result.Height);
    for var Y:= 0 to Result.Height - 1 do
      for var X:= 0 to Result.Width - 1 do
      begin
        var Pixel:= Drawn[Y * Whole + X] and $FFFFFF;
        Own[Y * Result.Width + X]:= if Pixel = Ground then 0 else Pixel or OPAQUE_PIXEL;
      end;
    Result.Address:= PngOf(Own, Result.Width, Result.Height);
  finally
    Memory.Close;
  end;
end;

function TFormImages.OfObject(const pObj: TVisualObject): TFormImage;
begin
  Result:= Default(TFormImage);
  if pObj.Facts.Role not in [vrButton, vrPage] then
    Exit;
  var Glyph: TVisualProp;
  var Index:= -1;
  var List: TVisualObject:= nil;
  var Key: string;
  if pObj.Find('Glyph.Data', Glyph) and (Glyph.Text <> '') then
    Key:= Glyph.Path + '|' + Glyph.Line.ToString
  else
  begin
    List:= ListOf(FForm, pObj, Index);
    if List = nil then
      Exit;
    Key:= List.Key + '|' + Index.ToString;
  end;
  if FKnown.TryGetValue(Key, Result) then
    Exit;
  Result:= if List = nil then FromGlyph(pObj, Glyph) else FromList(List, Index);
  FKnown.Add(Key, Result);
end;

end.