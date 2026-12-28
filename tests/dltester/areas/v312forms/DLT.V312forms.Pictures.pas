unit DLT.V312forms.Pictures;

/// <summary>The pictures of buttons and tabs in the drawing of a form: the pixels on the page are those of the image list and of the glyph.</summary>
/// <remarks>The list is written by the VCL itself; no window is made. Category v312forms.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Draws a form with pictures and reads them back.</summary>
  [TestFixture]
  [Category('v312forms')]
  TDLTV312PicturesTest = class
  strict private
    FWork: string;
    FSvg: string;
    FPlaces: TArray<string>;
  public
    /// <summary>Writes the form and draws it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A speed button with the second picture of the list, one with a glyph, a tab: the colour in the middle of the picture is the right one, the corner is
    /// transparent.</summary>
    /// <param name="pNo">Which picture of the page, in the order of the form.</param>
    /// <param name="pColor">Red, green, blue and alpha of the pixel in the middle.</param>
    [Test]
    [TestCase('ListFirst', '0,FF0000FF')]
    [TestCase('ListSecond', '1,00FF00FF')]
    [TestCase('Glyph', '2,0000FFFF')]
    [TestCase('Tab', '3,FF0000FF')]
    procedure PixelsOfThePicture(pNo: Integer; const pColor: string);
    /// <summary>A picture outside the list and one whose list has no data are frames of the right size, and a list of another form gives nothing.</summary>
    [Test] procedure FrameWithoutData;
    /// <summary>The text of a speed button is cut when a picture of a list takes its room, and only then.</summary>
    [Test] procedure ListPictureTakesRoom;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.NetEncoding,
  System.RegularExpressions,
  System.SysUtils,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Imaging.pngimage,
  DLT.V300FormV1.Classes,
  DLT.WorkDir,
  DRagLint.Report.FormImages,
  DRagLint.Report.FormPicture,
  DRagLint.Visual.FieldText,
  DRagLint.Visual.Model,
  DRagLint.Visual.Text;

const
  AREA = 'v312pictures';
  EOL = #13#10;
  SIDE = 16;

{ A square on a ground of clFuchsia. }
function Square(pColor: TColor): TBitmap;
begin
  Result:= TBitmap.Create;
  Result.PixelFormat:= pf24bit;
  Result.SetSize(SIDE, SIDE);
  Result.Canvas.Brush.Color:= clFuchsia;
  Result.Canvas.FillRect(Rect(0, 0, SIDE, SIDE));
  Result.Canvas.Brush.Color:= pColor;
  Result.Canvas.FillRect(Rect(4, 4, SIDE - 4, SIDE - 4));
end;

function AsText(const pComponent: TComponent): string;
begin
  var Binary:= TMemoryStream.Create;
  var Text:= TStringStream.Create('', TEncoding.ASCII);
  try
    Binary.WriteComponent(pComponent);
    Binary.Position:= 0;
    ObjectBinaryToText(Binary, Text);
    Result:= Text.DataString.TrimRight;
  finally
    Text.Free;
    Binary.Free;
  end;
end;

function ListText: string;
begin
  var List:= TImageList.Create(nil);
  try
    List.Name:= 'Pictures';
    for var Color in [clRed, clLime] do
    begin
      var Picture:= Square(Color);
      List.AddMasked(Picture, clFuchsia);
      Picture.Free;
    end;
    Result:= AsText(List);
  finally
    List.Free;
  end;
end;

{ Length and bitmap file as the VCL writes a glyph. }
function GlyphText: string;
begin
  var Picture:= Square(clBlue);
  var Bytes:= TBytesStream.Create;
  try
    Picture.SaveToStream(Bytes);
    var Size:= Integer(Bytes.Size);
    var Hex:= TStringBuilder.Create;
    try
      for var I:= 0 to SizeOf(Size) - 1 do
        Hex.Append(IntToHex(Byte(Size shr (I * 8)), 2));
      for var I:= 0 to Size - 1 do
        Hex.Append(IntToHex(Bytes.Bytes[I], 2));
      Result:= 'Glyph.Data = {' + EOL + '      ' + Hex.ToString + '}';
    finally
      Hex.Free;
    end;
  finally
    Bytes.Free;
    Picture.Free;
  end;
end;

function Control(const pName, pClass: string; pTop, pWidth: Integer; const pLines: string): string;
begin
  Result:= Format('  object %s: %s'#13#10'    Left = 8'#13#10'    Top = %d'#13#10'    Width = %d'#13#10'    Height = 25'#13#10'    %s'#13#10'  end'#13#10, [pName, pClass, pTop, pWidth, pLines]);
end;

procedure TDLTV312PicturesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  var Path:= TPath.Combine(FWork, 'uPictures.dfm');
  TFile.WriteAllText(Path, 'object Host: TForm' + EOL + '  ClientHeight = 400' + EOL + '  ClientWidth = 400' + EOL + '  Font.Height = -11' + EOL + '  Font.Name = ''Tahoma''' + EOL + '  PixelsPerInch = 96' + EOL +
    Control('First', 'TSpeedButton', 0, 100, 'Images = Pictures' + EOL + '    ImageIndex = 0') +
    Control('Second', 'TSpeedButton', 30, 100, 'Images = Pictures' + EOL + '    ImageIndex = 1' + EOL + '    Caption = ''Go''') +
    Control('Own', 'TSpeedButton', 60, 100, GlyphText) +
    Control('Pages', 'TPageControl', 90, 300, 'Images = Pictures' + EOL + '    ActivePage = Page' + EOL + '    object Page: TTabSheet' + EOL + '      Caption = ''Page''' + EOL + '    end') +
    Control('TooFar', 'TSpeedButton', 130, 100, 'Images = Pictures' + EOL + '    ImageIndex = 7') +
    Control('Foreign', 'TSpeedButton', 160, 100, 'Images = Data.Pictures' + EOL + '    ImageIndex = 0') +
    Control('Empty', 'TSpeedButton', 190, 100, 'Images = NoData' + EOL + '    ImageIndex = 0') +
    Control('Narrow', 'TSpeedButton', 220, 60, 'Images = Pictures' + EOL + '    ImageIndex = 0' + EOL + '    Caption = ''Hilfsmittel''') +
    Control('Wide', 'TSpeedButton', 250, 66, 'Images = Pictures' + EOL + '    ImageIndex = 0' + EOL + '    Caption = ''Hilfsmittel''') +
    '  object NoData: TImageList' + EOL + '    Height = 24' + EOL + '    Width = 24' + EOL + '  end' + EOL +
    '  ' + ListText.Replace(#13#10, #13#10'  ') + EOL + 'end' + EOL, TEncoding.ASCII);
  var Form:= TVisualForm.Read(Path, TDLVisualTable.Create);
  var Meter:= TVisualTextMeter.Create;
  var Painter:= TFormPainter.Create(Form, Meter, 'f');
  try
    FSvg:= Painter.Draw(nil, False)[0].Svg;
    for var Name in ['Narrow', 'Wide'] do
      FPlaces:= FPlaces + [TVisualFieldText.OfPicture(Meter, Form.Find(Name), 96, 1, TFormImages.SizeInList(Form, Form.Find(Name))).Text];
  finally
    Painter.Free;
    Meter.Free;
    Form.Free;
  end;
end;

procedure TDLTV312PicturesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV312PicturesTest.PixelsOfThePicture(pNo: Integer; const pColor: string);
begin
  var Pictures:= TRegEx.Matches(FSvg, 'href="data:image/png;base64,([^"]+)"');
  Assert.IsTrue(Pictures.Count > pNo, FSvg);
  var Png:= TPngImage.Create;
  var Bytes:= TBytesStream.Create(TNetEncoding.Base64.DecodeStringToBytes(Pictures[pNo].Groups[1].Value));
  try
    Png.LoadFromStream(Bytes);
    Assert.AreEqual(SIDE, Png.Width);
    Assert.AreEqual(SIDE, Png.Height);
    var Color:= ColorToRGB(Png.Pixels[SIDE div 2, SIDE div 2]);
    Assert.AreEqual(pColor, IntToHex(Byte(Color), 2) + IntToHex(Byte(Color shr 8), 2) + IntToHex(Byte(Color shr 16), 2) + IntToHex(Png.AlphaScanline[SIDE div 2][SIDE div 2], 2));
    Assert.AreEqual<Integer>(0, Png.AlphaScanline[SIDE - 1][0], 'the corner');
  finally
    Bytes.Free;
    Png.Free;
  end;
end;

procedure TDLTV312PicturesTest.FrameWithoutData;
begin
  { First, Second, Own, Page, Narrow, Wide have data }
  Assert.AreEqual(6, TRegEx.Matches(FSvg, '<image ').Count, FSvg);
  Assert.AreEqual(1, TRegEx.Matches(FSvg, 'width="24" height="24" fill="none"').Count, 'the list without data');
  Assert.AreEqual(1, TRegEx.Matches(FSvg, 'width="16" height="16" fill="none"').Count, 'the picture that the list does not have');
end;

procedure TDLTV312PicturesTest.ListPictureTakesRoom;
begin
  Assert.Contains(FPlaces[0], 'with a picture of 16 px');
  Assert.Contains(FPlaces[0], 'are cut');
  Assert.AreEqual('', FPlaces[1]);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312PicturesTest);

end.