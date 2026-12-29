unit DLT.V312fontsize.Meter;

/// <summary>TFontMeter, its table, and LookAtFont: which font is on this PC.</summary>
/// <remarks>Uses fonts every Windows has. Nothing is installed: a font that is missing or replaced comes from an injected lookup. Category v312fontsize.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Heights of letters and the state of a font.</summary>
  [TestFixture]
  [Category('v312fontsize')]
  TDLTV312FontMeterTest = class
  public
    /// <summary>Height of the small letters at 96 dpi for a size in points; the limit is Tahoma 8 with 6 pixels.</summary>
    [Test]
    [TestCase('Tahoma7', 'Tahoma,7,5')]
    [TestCase('Tahoma8', 'Tahoma,8,6')]
    [TestCase('Calibri8', 'Calibri,8,5')]
    [TestCase('Calibri9', 'Calibri,9,6')]
    [TestCase('Courier8', 'Courier New,8,5')]
    [TestCase('Sans8', 'MS Sans Serif,8,6')]
    procedure SmallLetters(const pFont: string; pPoints, pHeight: Integer);
    /// <summary>Carlito is not on every PC: its numbers come from the table when it is missing, and are the same.</summary>
    [Test]
    procedure MissingFontFromTheTable;
    /// <summary>What Windows draws and what the table holds are the same for fonts every Windows has, in all sizes of the table.</summary>
    [Test]
    [TestCase('Tahoma', 'Tahoma')]
    [TestCase('Arial', 'Arial')]
    [TestCase('CourierNew', 'Courier New')]
    procedure TableAndDrawingAgree(const pFont: string);
    /// <summary>The generated unit holds every font of docs\research\font-sizes-2026-12\sizes.tsv.</summary>
    [Test]
    procedure TableAndUnitAgree;
    /// <summary>A size is drawn once, however often it is asked for.</summary>
    [Test]
    procedure DrawnOnce;
    /// <summary>The first size that reaches Tahoma 8: 9 for Calibri; none for Small Fonts, which ends below it.</summary>
    [Test]
    [TestCase('Calibri', 'Calibri,9')]
    [TestCase('SmallFonts', 'Small Fonts,0')]
    [TestCase('Unknown', 'No Such Font 312,0')]
    procedure ReadablePoints(const pFont: string; pPoints: Integer);
    /// <summary>A name nobody has is missing, and Windows says what it draws; an alias, the VCL name Default, a bitmap font and an @ name are not.</summary>
    [Test]
    procedure StateOfAFont;
    /// <summary>A font the lookup knows, such as one installed for this user only, is installed.</summary>
    [Test]
    procedure UserFontIsInstalled;
    /// <summary>A Japanese font name whose bytes were read as Latin letters is no font name; one with a few foreign letters is.</summary>
    [Test]
    procedure GarbledName;
    /// <summary>A name that goes on is found: Courier Ne gives Courier New.</summary>
    [Test]
    procedure SimilarName;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DRagLint.Report.FontMeter,
  DRagLint.Report.Fonts,
  DRagLint.Report.FontsInstalled,
  DRagLint.Report.FontSizeTable,
  DRagLint.Visual.MissingFonts;

const
  NOWHERE = 'No Such Font 312';
  FIRST_PIXELS = 6;
  LAST_PIXELS = 32;

{ No font is installed, so that every number comes from the table. }
function EmptyPC: TFontLookup;
begin
  Result:= function(const pName: string; out pSubstitute: string): Boolean
    begin
      pSubstitute:= '';
      Result:= False;
    end;
end;

procedure TDLTV312FontMeterTest.SmallLetters(const pFont: string; pPoints, pHeight: Integer);
begin
  var Meter:= TFontMeter.Create;
  try
    Assert.AreEqual(pHeight, Meter.Measure(pFont, PixelsOfPoints(pPoints, FONT_STANDARD_PIXELS)).SmallLetter);
  finally
    Meter.Free;
  end;
end;

procedure TDLTV312FontMeterTest.MissingFontFromTheTable;
begin
  var Meter:= TFontMeter.Create(EmptyPC());
  try
    var Eight:= Meter.Measure('Carlito', PixelsOfPoints(8, FONT_STANDARD_PIXELS));
    Assert.IsTrue(Eight.Numbers = fnTable, 'from the table');
    Assert.AreEqual(5, Eight.SmallLetter);
    Assert.AreEqual(6, Meter.Measure('Carlito', PixelsOfPoints(9, FONT_STANDARD_PIXELS)).SmallLetter);
    Assert.IsTrue(Meter.Measure(NOWHERE, 11).Numbers = fnNone, 'nothing is invented');
    Assert.AreEqual(0, Meter.Drawn);
  finally
    Meter.Free;
  end;
end;

procedure TDLTV312FontMeterTest.TableAndDrawingAgree(const pFont: string);
begin
  var Here:= TFontMeter.Create;
  var Table:= TFontMeter.Create(EmptyPC());
  try
    for var Pixels:= FIRST_PIXELS to LAST_PIXELS do
    begin
      Assert.IsTrue(Here.Measure(pFont, Pixels).Numbers = fnDrawn, pFont + ' is on this PC');
      Assert.AreEqual(Table.Measure(pFont, Pixels).SmallLetter, Here.Measure(pFont, Pixels).SmallLetter, Format('small letter at %d', [Pixels]));
      Assert.AreEqual(Table.Measure(pFont, Pixels).Capital, Here.Measure(pFont, Pixels).Capital, Format('capital at %d', [Pixels]));
    end;
  finally
    Table.Free;
    Here.Free;
  end;
end;

procedure TDLTV312FontMeterTest.TableAndUnitAgree;
begin
  var Fonts: TArray<string>:= nil;
  for var Line in TFile.ReadAllLines(TDLPaths.Repo('docs\research\font-sizes-2026-12\sizes.tsv')) do
    if not Line.StartsWith('#') and not Line.StartsWith('font'#9) and (Line.Trim <> '') then
      Fonts:= Fonts + [Line.Split([#9])[0]];
  Assert.AreEqual(Integer(Length(FONT_SIZE_TABLE)), Integer(Length(Fonts)));
  for var I:= 0 to High(Fonts) do
    Assert.IsTrue(FONT_SIZE_TABLE[I].StartsWith(Fonts[I] + '|'), Fonts[I]);
end;

procedure TDLTV312FontMeterTest.DrawnOnce;
begin
  var Meter:= TFontMeter.Create;
  try
    Meter.Measure('Tahoma', 11);
    var Once:= Meter.Drawn;
    Meter.Measure('tahoma', 11);
    Assert.AreEqual(1, Once);
    Assert.AreEqual(Once, Meter.Drawn);
  finally
    Meter.Free;
  end;
end;

procedure TDLTV312FontMeterTest.ReadablePoints(const pFont: string; pPoints: Integer);
begin
  var Meter:= TFontMeter.Create;
  try
    Assert.AreEqual(pPoints, Meter.ReadablePoints(pFont));
  finally
    Meter.Free;
  end;
end;

procedure TDLTV312FontMeterTest.StateOfAFont;
begin
  var Fonts:= InstalledFontLookup();
  var Missing:= LookAtFont(Fonts, NOWHERE);
  Assert.IsTrue(Missing.State = fstMissing, 'missing');
  Assert.AreNotEqual('', Missing.DrawnWith, 'the font Windows draws');
  Assert.AreNotEqual(NOWHERE, Missing.DrawnWith);
  for var Name in ['MS Shell Dlg', 'MS Shell Dlg 2', 'Helv', 'Tms Rmn', 'Default'] do
    Assert.IsTrue(LookAtFont(Fonts, Name).State = fstAlias, Name);
  for var Name in ['Tahoma', 'TAHOMA', '@Tahoma', 'MS Sans Serif', 'Small Fonts'] do
    Assert.IsTrue(LookAtFont(Fonts, Name).State = fstInstalled, Name);
end;

procedure TDLTV312FontMeterTest.UserFontIsInstalled;
begin
  var Asked:= '';
  var Lookup: TFontLookup:= function(const pName: string; out pSubstitute: string): Boolean
    begin
      pSubstitute:= '';
      Asked:= pName;
      Result:= pName = NOWHERE;
    end;
  Assert.IsTrue(LookAtFont(Lookup, '@' + NOWHERE).State = fstInstalled);
  Assert.AreEqual(NOWHERE, Asked);
end;

procedure TDLTV312FontMeterTest.GarbledName;
begin
  Assert.IsTrue(IsGarbledFontName(#$201A#$006C#$201A#$0072' '#$0192'S'#$0192'V'#$0192'b'#$0192'N'), 'MS Gothic');
  Assert.IsTrue(IsGarbledFontName(#$00CB#$00CE#$00CC#$00E5), 'SimSun');
  Assert.IsFalse(IsGarbledFontName('S'#$00F8'ndag Sans'));
  Assert.IsFalse(IsGarbledFontName('Tahoma'));
end;

procedure TDLTV312FontMeterTest.SimilarName;
begin
  Assert.AreEqual('Courier New', SimilarFont('Courier Ne'));
  Assert.AreEqual('', SimilarFont(NOWHERE));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312FontMeterTest);

end.