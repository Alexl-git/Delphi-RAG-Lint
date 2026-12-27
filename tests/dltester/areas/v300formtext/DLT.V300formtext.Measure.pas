unit DLT.V300formtext.Measure;

/// <summary>2.10 Form Check: TVisualTextMeter gives a text the size a live TLabel of the VCL gives itself, says when a font is not
/// installed, gives every drawing object back and works in several threads.</summary>
/// <remarks>The labels have no window and no parent; nothing is shown. RED before the unit existed (does not compile). Category
/// v300formtext.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Visual.Text;

type
  /// <summary>The text measure.</summary>
  [TestFixture]
  [Category('v300formtext')]
  TDLTV300MeasureTest = class
  strict private
    FMeter: TVisualTextMeter;
    procedure CheckLikeLabel(const pFont: TVisualFont; const pText: string; const pStyle: TVisualTextStyle; pAutoText: Boolean = False);
  public
    /// <summary>One meter for all tests.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Width and height equal those of a live AutoSize label, for every font, height, style and text.</summary>
    /// <param name="pName">Font.</param>
    [Test]
    [TestCase('Tahoma', 'Tahoma')]
    [TestCase('SegoeUI', 'Segoe UI')]
    [TestCase('MSSansSerif', 'MS Sans Serif')]
    [TestCase('Arial', 'Arial')]
    [TestCase('CourierNew', 'Courier New')]
    [TestCase('Verdana', 'Verdana')]
    [TestCase('MSShellDlg', 'MS Shell Dlg')]
    [TestCase('MSShellDlg2', 'MS Shell Dlg 2')]
    procedure SameAsLabel(const pName: string);
    /// <summary>The same with WordWrap at five box widths, one of them below the longest word.</summary>
    /// <param name="pName">Font.</param>
    [Test]
    [TestCase('Tahoma', 'Tahoma')]
    [TestCase('SegoeUI', 'Segoe UI')]
    [TestCase('MSSansSerif', 'MS Sans Serif')]
    procedure SameAsWrappedLabel(const pName: string);
    /// <summary>A font that is not installed gives no numbers at all; the same call with an installed font does.</summary>
    [Test] procedure MissingFontIsNotMeasured;
    /// <summary>A list that calls a missing font installed is not believed: Windows is asked what it draws with.</summary>
    [Test] procedure WrongListIsFoundOut;
    /// <summary>A name of the replacement list is measured and the font that draws is named.</summary>
    [Test] procedure SubstituteIsNamed;
    /// <summary>The drawn pixels: capitals leave room above and below, a descender reaches lower, blanks draw nothing.</summary>
    [Test] procedure InkBox;
    /// <summary>The shorter lines of a right-aligned text start further right.</summary>
    [Test] procedure InkFollowsAlignment;
    /// <summary>2 000 measures leave the number of GDI objects of the process as it was.</summary>
    [Test] procedure HandlesAreGivenBack;
    /// <summary>Eight threads with one meter get the numbers a single thread gets.</summary>
    [Test] procedure SeveralThreads;
    /// <summary>Captions that say nothing about the text at run time, and captions that do.</summary>
    /// <param name="pCaption">Caption.</param>
    /// <param name="pName">Name.</param>
    /// <param name="pClass">Class.</param>
    /// <param name="pExpected">Place holder?</param>
    [Test]
    [TestCase('Empty', ',lblA,TLabel,True')]
    [TestCase('Blank', '  ,lblA,TLabel,True')]
    [TestCase('OneCharacter', '*,lblA,TLabel,True')]
    [TestCase('Name', 'lblTotal,LblTotal,TLabel,True')]
    [TestCase('DefaultName', 'Label12,lblA,TLabel,True')]
    [TestCase('DefaultNameOther', 'cxLabel3,lblA,TcxLabel,True')]
    [TestCase('Number', '0.00,lblA,TLabel,True')]
    [TestCase('Gap', 'From     To,lblA,TLabel,True')]
    [TestCase('Text', 'Total,lblA,TLabel,False')]
    [TestCase('TextWithNumber', 'Label of 12,lblA,TLabel,False')]
    [TestCase('TextLikeClass', 'Labels,lblA,TLabel,False')]
    [TestCase('NumberAndText', '12 rows,lblA,TLabel,False')]
    procedure Placeholder(const pCaption, pName, pClass: string; pExpected: Boolean);
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  System.Threading,
  System.UITypes,
  Winapi.Windows,
  Vcl.Graphics,
  Vcl.StdCtrls;

const
  NO_FONT = 'No Such Font 4711';
  LONG_TEXT = 'The quick brown fox jumps over the lazy dog and does not come back before Thursday';
  TEXTS: array[0..9] of string = ('', 'Name', '&Save as...', 'R&&D costs', '&', 'Agjpqy,;()', 'WWWWiiii  ', 'Total'#9'EUR'#9'%', 'First line'#13#10'and the second one'#13#10,
    'Stra'#$00DF'e, M'#$00FC'nchen');
  STYLES: array[0..3] of string = ('[]', '[fsBold]', '[fsItalic]', '[fsBold, fsUnderline]');
  HEIGHTS: array[0..5] of Integer = (-11, -12, -13, -16, -27, 16);
  WIDTHS: array[0..4] of Integer = (10, 60, 97, 200, 2000);

procedure TDLTV300MeasureTest.SetupFixture;
begin
  FMeter:= TVisualTextMeter.Create;
end;

procedure TDLTV300MeasureTest.TearDownFixture;
begin
  FreeAndNil(FMeter);
end;

procedure SetFont(pTarget: TFont; const pFont: TVisualFont);
begin
  pTarget.Name:= pFont.Name;
  pTarget.Height:= pFont.Height;
  pTarget.Style:= [];
  if pFont.Bold then pTarget.Style:= pTarget.Style + [fsBold];
  if pFont.Italic then pTarget.Style:= pTarget.Style + [fsItalic];
  if pFont.Underline then pTarget.Style:= pTarget.Style + [fsUnderline];
end;

procedure TDLTV300MeasureTest.CheckLikeLabel(const pFont: TVisualFont; const pText: string; const pStyle: TVisualTextStyle; pAutoText: Boolean);
begin
  var Lbl: TLabel:= TLabel.Create(nil);
  try
    Lbl.AutoSize:= False;
    SetFont(Lbl.Font, pFont);
    Lbl.ShowAccelChar:= pStyle.ShowAccelChar;
    Lbl.WordWrap:= pStyle.WordWrap;
    Lbl.Caption:= pText;
    if pStyle.WordWrap then
      Lbl.Width:= pStyle.BoxWidth;
    Lbl.AutoSize:= True;
    var Size: TVisualTextSize:= FMeter.Measure(pFont, pText, pStyle);
    var What: string:= Format('%s %d "%s" wrap %d', [pFont.Name, pFont.Height, pText, pStyle.BoxWidth]);
    Assert.IsTrue(Size.Measured, What + ' measured');
    Assert.AreEqual(Format('%d x %d', [Lbl.Width, Lbl.Height]), Format('%d x %d', [Size.Width, Size.Height]), What);
  finally
    Lbl.Free;
  end;
end;

procedure TDLTV300MeasureTest.SameAsLabel(const pName: string);
begin
  var Raw: TVisualTextStyle:= TVisualTextStyle.Plain;
  Raw.ShowAccelChar:= False;
  for var Height: Integer in HEIGHTS do
    for var Style: string in STYLES do
      for var Text: string in TEXTS do
      begin
        CheckLikeLabel(TVisualFont.Make(pName, Height, Style), Text, TVisualTextStyle.Plain);
        CheckLikeLabel(TVisualFont.Make(pName, Height, Style), Text, Raw);
      end;
end;

procedure TDLTV300MeasureTest.SameAsWrappedLabel(const pName: string);
begin
  for var Height: Integer in HEIGHTS do
    for var Width: Integer in WIDTHS do
      CheckLikeLabel(TVisualFont.Make(pName, Height), LONG_TEXT, TVisualTextStyle.Wrapped(Width));
end;

procedure TDLTV300MeasureTest.MissingFontIsNotMeasured;
begin
  var Size: TVisualTextSize:= FMeter.Measure(TVisualFont.Make(NO_FONT, -11), 'Name', TVisualTextStyle.Plain);
  Assert.AreEqual(Ord(vtFontMissing), Ord(Size.Status), 'status');
  Assert.AreEqual(0, Size.Width + Size.Height + Size.Lines, 'no numbers');
  Assert.IsTrue(FMeter.Measure(TVisualFont.Make('Tahoma', -11), 'Name', TVisualTextStyle.Plain).Measured, 'control: an installed font is measured');
  Assert.AreEqual(Ord(vtNotMeasured), Ord(Default(TVisualTextSize).Status), 'an unfilled record says so');
end;

procedure TDLTV300MeasureTest.WrongListIsFoundOut;
begin
  var Meter: TVisualTextMeter:= TVisualTextMeter.Create(
    function(const pName: string; out pSubstitute: string): Boolean
    begin
      pSubstitute:= '';
      Result:= True;
    end);
  try
    Assert.AreEqual(Ord(vtFontMissing), Ord(Meter.Measure(TVisualFont.Make(NO_FONT, -11), 'Name', TVisualTextStyle.Plain).Status), NO_FONT);
    Assert.IsTrue(Meter.Measure(TVisualFont.Make('Tahoma', -11), 'Name', TVisualTextStyle.Plain).Measured, 'control');
  finally
    Meter.Free;
  end;
end;

procedure TDLTV300MeasureTest.SubstituteIsNamed;
begin
  var Size: TVisualTextSize:= FMeter.Measure(TVisualFont.Make('MS Shell Dlg 2', -11), 'Name', TVisualTextStyle.Plain);
  Assert.IsTrue(Size.Measured, 'measured');
  Assert.AreNotEqual('', Size.Substitute, 'named');
  Assert.AreEqual(FMeter.Measure(TVisualFont.Make(Size.Substitute, -11), 'Name', TVisualTextStyle.Plain).Width, Size.Width, 'width of the font that draws');
  Assert.AreEqual('', FMeter.Measure(TVisualFont.Make('Tahoma', -11), 'Name', TVisualTextStyle.Plain).Substitute, 'control: Tahoma draws itself');
end;

procedure TDLTV300MeasureTest.InkBox;
begin
  var Font: TVisualFont:= TVisualFont.Make('Segoe UI', -27);
  var Capital: TVisualTextSize:= FMeter.Measure(Font, 'HEH', TVisualTextStyle.Plain);
  var Low: TVisualTextSize:= FMeter.Measure(Font, 'HgH', TVisualTextStyle.Plain);
  var Blank: TVisualTextSize:= FMeter.Measure(Font, '   ', TVisualTextStyle.Plain);
  Assert.IsTrue(Capital.Ink.Top > 0, 'room above capitals');
  Assert.IsTrue(Capital.Ink.Bottom < Capital.Height, 'room below capitals');
  Assert.IsTrue((Capital.Ink.Left >= 0) and (Capital.Ink.Right <= Capital.Width) and (Capital.Ink.Width > Capital.Width div 2), 'inside the width');
  Assert.AreEqual(Capital.Ink.Top, Low.Ink.Top, 'the same capitals');
  Assert.IsTrue(Low.Ink.Bottom > Capital.Ink.Bottom, 'the descender');
  Assert.IsTrue(Blank.Measured and Blank.Ink.IsEmpty and (Blank.Width > 0), 'blanks have a width and no ink');
end;

procedure TDLTV300MeasureTest.InkFollowsAlignment;
begin
  var Style: TVisualTextStyle:= TVisualTextStyle.Plain;
  var Font: TVisualFont:= TVisualFont.Make('Tahoma', -11);
  var AtLeft: TVisualTextSize:= FMeter.Measure(Font, 'i'#13#10'      wide', Style);
  Style.Alignment:= taRightJustify;
  var AtRight: TVisualTextSize:= FMeter.Measure(Font, 'i'#13#10'      wide', Style);
  Assert.AreEqual(2, AtLeft.Lines, 'lines');
  Assert.AreEqual(AtLeft.Width, AtRight.Width, 'the box does not change');
  Assert.IsTrue(AtRight.Ink.Left > AtLeft.Ink.Left + 5, 'the short line moved');
end;

procedure TDLTV300MeasureTest.HandlesAreGivenBack;
begin
  FMeter.Measure(TVisualFont.Make('Tahoma', -11), LONG_TEXT, TVisualTextStyle.Plain);
  var Before: DWORD:= GetGuiResources(GetCurrentProcess, GR_GDIOBJECTS);
  for var I: Integer:= 1 to 1000 do
  begin
    FMeter.Measure(TVisualFont.Make('Tahoma', -8 - I mod 20), LONG_TEXT, TVisualTextStyle.Wrapped(I));
    FMeter.Measure(TVisualFont.Make(NO_FONT, -8 - I mod 20), LONG_TEXT, TVisualTextStyle.Plain);
  end;
  Assert.IsTrue(Before > 0, 'the counter works');
  Assert.AreEqual(Before, GetGuiResources(GetCurrentProcess, GR_GDIOBJECTS), 'GDI objects');
end;

procedure TDLTV300MeasureTest.SeveralThreads;
const
  THREADS = 8;
  ROUNDS = 300;
begin
  var Expected: TArray<TVisualTextSize>;
  SetLength(Expected, ROUNDS);
  for var I: Integer:= 0 to ROUNDS - 1 do
    Expected[I]:= FMeter.Measure(TVisualFont.Make('Segoe UI', -8 - I mod 30), LONG_TEXT, TVisualTextStyle.Wrapped(I));
  var Wrong: Integer:= 0;
  var Running: TArray<ITask>;
  for var T: Integer:= 1 to THREADS do
    Running:= Running + [TTask.Run(
      procedure
      begin
        for var I: Integer:= 0 to ROUNDS - 1 do
        begin
          var Size: TVisualTextSize:= FMeter.Measure(TVisualFont.Make('Segoe UI', -8 - I mod 30), LONG_TEXT, TVisualTextStyle.Wrapped(I));
          if not Size.Measured or (Size.Width <> Expected[I].Width) or (Size.Height <> Expected[I].Height) or (Size.Ink <> Expected[I].Ink) then
            AtomicIncrement(Wrong);
        end;
      end)];
  TTask.WaitForAll(Running);
  Assert.AreEqual(0, Wrong, 'different answers');
end;

procedure TDLTV300MeasureTest.Placeholder(const pCaption, pName, pClass: string; pExpected: Boolean);
begin
  Assert.AreEqual(pExpected, IsPlaceholderCaption(pCaption, pName, pClass));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300MeasureTest);

end.
