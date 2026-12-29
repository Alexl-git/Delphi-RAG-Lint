unit DLT.V312forms.Rows;

/// <summary>Tabs of a page control in several rows: the model gives the page the place that the VCL gives it.</summary>
/// <remarks>Live page controls on a window station of their own. The positive control is the comparison itself: it also counts how many cases have
/// more than one row. Category v312forms.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Compares the model with real page controls.</summary>
  [TestFixture]
  [Category('v312forms')]
  TDLTV312RowsTest = class
  strict private
    FWork: string;
  public
    /// <summary>Makes the work folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>120 page controls with 2 to 11 tabs of different texts, widths of 220 to 600 pixels, tabs, buttons and flat buttons, with pictures and with a fixed
    /// width of the tabs: the page is where the VCL puts it.</summary>
    [Test] procedure PagesAsTheVcl;
    /// <summary>Tabs at a side whose rows depend on the width of turned letters are not known, and the reason says so.</summary>
    [Test] procedure TurnedLettersAreNotKnown;
    /// <summary>A form of 120 and of 144 pixels per inch: the page has the height that the stored size of a real program gives.</summary>
    /// <param name="pPixels">Pixels per inch.</param>
    /// <param name="pFont">Its font.</param>
    /// <param name="pHeight">The height of the font.</param>
    /// <param name="pLost">What the page control is higher than its page.</param>
    [Test]
    [TestCase('Dpi120', '120,MS Sans Serif,-14,31')]
    [TestCase('Dpi144', '144,Tahoma,-17,36')]
    procedure OtherScale(pPixels: Integer; const pFont: string; pHeight, pLost: Integer);
    /// <summary>The rows of a descendant are not known, because it can place its tabs in its own way; those of TPageControl are.</summary>
    [Test] procedure DescendantIsNotKnown;
    /// <summary>The room inside a form that stores its outer size: the frame and the scroll bar of Windows at the scale of the form.</summary>
    /// <param name="pPixels">Pixels per inch.</param>
    /// <param name="pWidth">The width that is left of 640.</param>
    /// <param name="pHeight">The height that is left of 480, below a menu.</param>
    /// <param name="pBeside">The width beside a vertical scroll bar.</param>
    [Test]
    [TestCase('At96', '96,624,421,607')]
    [TestCase('At120', '120,622,408,601')]
    [TestCase('At144', '144,618,394,592')]
    [TestCase('At192', '192,614,370,580')]
    procedure RoomInTheWindow(pPixels, pWidth, pHeight, pBeside: Integer);
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Math,
  System.SysUtils,
  System.Types,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.Forms,
  DLT.OwnStation,
  DLT.V300FormV1.Classes,
  DLT.WorkDir,
  DRagLint.Visual.Model,
  DRagLint.Visual.WindowSize;

const
  AREA = 'v312rows';
  TESTS = 'DLT.V312forms.Rows.TDLTV312RowsTest.';
  CASES = 120;
  EOL = #13#10;
  WORDS: array[0..11] of string = ('A', 'Go', 'File', 'General', 'Options', 'Customer', 'Code Editor', '&Search', 'Suppressed Messages', '&Details of the order', 'X1', 'Delphi 6/7');

function PageForm(const pLines: TArray<string>; const pCaptions: TArray<string>; pWidth: Integer; const pFont: string; pHeight, pPixels: Integer): string;
begin
  Result:= 'object Host: TForm' + EOL + Format('  ClientHeight = 300'#13#10'  ClientWidth = %d'#13#10'  Font.Height = %d'#13#10'  Font.Name = ''%s'''#13#10'  PixelsPerInch = %d', [pWidth, pHeight, pFont, pPixels]) + EOL +
    '  object Images: TImageList' + EOL + '  end' + EOL + '  object Pages: TPageControl' + EOL + Format('    Left = 0'#13#10'    Top = 0'#13#10'    Width = %d'#13#10'    Height = 300', [pWidth]) + EOL;
  for var Line in pLines do
    Result:= Result + '    ' + Line + EOL;
  for var I:= 0 to High(pCaptions) do
    Result:= Result + Format('    object Page%d: TTabSheet'#13#10'      Caption = ''%s'''#13#10'    end', [I, pCaptions[I]]) + EOL;
  Result:= Result + '  end' + EOL + 'end' + EOL;
end;

{ The page as the VCL places it; pRows: how many rows of tabs there are. }
function LivePage(const pText: string; out pRows: Integer): TRect;
const
  TCM_GETROWCOUNT = $132C;
begin
  var Source:= TStringStream.Create(pText, TEncoding.ASCII);
  var Binary:= TMemoryStream.Create;
  var Host:= TForm.CreateNew(nil);
  try
    ObjectTextToBinary(Source, Binary);
    Binary.Position:= 0;
    Binary.ReadComponent(Host);
    var Pages:= Host.FindComponent('Pages') as TPageControl;
    Pages.HandleNeeded;
    pRows:= Pages.Perform(TCM_GETROWCOUNT, 0, 0);
    Result:= Pages.Pages[0].BoundsRect;
  finally
    Host.Free;
    Binary.Free;
    Source.Free;
  end;
end;

procedure TDLTV312RowsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
end;

procedure TDLTV312RowsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function PlaceText(const pRect: TRect): string;
begin
  Result:= Format('%d,%d,%d,%d', [pRect.Left, pRect.Top, pRect.Right, pRect.Bottom]);
end;

function ReadForm(const pPath, pText: string): TVisualForm;
begin
  TFile.WriteAllText(pPath, pText, TEncoding.ASCII);
  Result:= TVisualForm.Read(pPath, TDLVisualTable.Create);
end;

procedure TDLTV312RowsTest.PagesAsTheVcl;
const
  FONTS: array[0..2] of string = ('Tahoma', 'MS Sans Serif', 'Segoe UI');
  HEIGHTS: array[0..2] of Integer = (-11, -12, -16);
  MORE: array[0..5] of string = ('', '', 'Style = tsButtons', 'Style = tsFlatButtons', 'TabPosition = tpBottom', 'TabWidth = 90');
begin
  if TDLOwnStation.Delegated(TESTS + 'PagesAsTheVcl') then
    Exit;
  RandSeed:= CASES;
  var Wrong:= '';
  var WithRows:= 0;
  for var I:= 1 to CASES do
  begin
    var Captions: TArray<string>:= nil;
    for var N:= 1 to RandomRange(2, 12) do
      Captions:= Captions + [WORDS[Random(Length(WORDS))]];
    var Lines: TArray<string>:= ['MultiLine = True'];
    var Extra:= MORE[I mod Length(MORE)];
    if Extra <> '' then
      Lines:= Lines + [Extra]
    else if Odd(I div Length(MORE)) then
      Lines:= Lines + ['Images = Images'];
    var Text:= PageForm(Lines, Captions, RandomRange(220, 600), FONTS[Random(Length(FONTS))], HEIGHTS[Random(Length(HEIGHTS))], 96);
    var Form:= ReadForm(TPath.Combine(FWork, 'uPage.dfm'), Text);
    try
      var Page:= Form.Find('Page0');
      var Rows: Integer;
      var Live:= PlaceText(LivePage(Text, Rows));
      WithRows:= WithRows + Ord(Rows > 1);
      var Model:= if Page.Bounds.Known then PlaceText(Page.Bounds.Rect) else Page.Bounds.Why;
      if (Live <> Model) or (Page.Height.Origin = voAssumed) then
        Wrong:= Wrong + Format('%s [%s] %d rows: %s, the VCL %s'#10, [string.Join('|', Captions), string.Join(' ', Lines), Rows, Model, Live]);
    finally
      Form.Free;
    end;
  end;
  Assert.AreEqual('', Wrong);
  Assert.IsTrue(WithRows > CASES div 3, Format('only %d page controls had more than one row', [WithRows]));
end;

procedure TDLTV312RowsTest.TurnedLettersAreNotKnown;
begin
  { 6 tabs of 'Customer' (Tahoma 8: 48 + 12) need 360 pixels, and the control is 300 high: two rows; 5 of them 300: that depends on the letters }
  for var Count in [6, 5] do
  begin
    var Captions: TArray<string>:= nil;
    for var N:= 1 to Count do
      Captions:= Captions + ['Customer'];
    var Form:= ReadForm(TPath.Combine(FWork, 'uSide.dfm'), PageForm(['MultiLine = True', 'TabPosition = tpLeft'], Captions, 400, 'Tahoma', -11, 96));
    try
      var Page:= Form.Find('Page0').Bounds;
      Assert.AreEqual(Count = 6, Page.Known, Page.Why);
      if not Page.Known then
        Assert.Contains(Page.Why, 'more than one row');
    finally
      Form.Free;
    end;
  end;
end;

procedure TDLTV312RowsTest.OtherScale(pPixels: Integer; const pFont: string; pHeight, pLost: Integer);
begin
  var Form:= ReadForm(TPath.Combine(FWork, 'uScale.dfm'), PageForm([], ['One', 'Two'], 400, pFont, pHeight, pPixels));
  try
    var Page:= Form.Find('Page0');
    Assert.IsTrue(Page.Bounds.Known, Page.Bounds.Why);
    Assert.AreEqual(pLost, 300 - Page.Bounds.Rect.Height);
    Assert.IsTrue(Page.Height.Origin = voCalculated, 'only assumed');
  finally
    Form.Free;
  end;
end;

procedure TDLTV312RowsTest.DescendantIsNotKnown;
begin
  for var Name in ['TPageControl', 'TOwnPages'] do
  begin
    var Text:= 'object Host: TForm' + EOL + '  ClientWidth = 400' + EOL + '  ClientHeight = 300' + EOL + '  Font.Height = -11' + EOL + '  Font.Name = ''Tahoma''' + EOL + '  PixelsPerInch = 96' + EOL +
      '  object Pages: ' + Name + EOL + '    Left = 0' + EOL + '    Top = 0' + EOL + '    Width = 300' + EOL + '    Height = 200' + EOL + '    MultiLine = True' + EOL + '    ActivePage = Page1' + EOL;
    for var I:= 1 to 3 do
      Text:= Text + Format('    object Page%d: TTabSheet'#13#10'      Caption = ''Page''', [I]) + EOL + '    end' + EOL;
    var Form:= ReadForm(TPath.Combine(FWork, 'uOwn.dfm'), Text + '  end' + EOL + 'end' + EOL);
    try
      var Page:= Form.Find('Page1').Bounds;
      Assert.AreEqual(Name = 'TPageControl', Page.Known, Page.Why);
    finally
      Form.Free;
    end;
  end;
end;

procedure TDLTV312RowsTest.RoomInTheWindow(pPixels, pWidth, pHeight, pBeside: Integer);
begin
  for var WithBar in [False, True] do
  begin
    var Text:= 'object Host: TForm' + EOL + Format('  Width = 640'#13#10'  Height = 480'#13#10'  AutoScroll = True'#13#10'  Menu = Main'#13#10'  PixelsPerInch = %d'#13#10'  TextHeight = 13', [pPixels]) + EOL + '  object Main: TMainMenu' + EOL + '    object Item: TMenuItem' + EOL +
      '      Caption = ''File''' + EOL + '    end' + EOL + '  end' + EOL + Format('  object Low: TButton'#13#10'    Left = 0'#13#10'    Top = %d'#13#10'    Width = 75'#13#10'    Height = 25'#13#10'  end', [if WithBar then 600 else 10]) + EOL + 'end' + EOL;
    var Form:= ReadForm(TPath.Combine(FWork, 'uRoom.dfm'), Text);
    try
      var Room:= RoomForRepair(Form);
      Assert.IsTrue(Room.Known, Room.Why);
      Assert.AreEqual(if WithBar then pBeside else pWidth, Room.Rect.Width);
      Assert.AreEqual(if WithBar then 625 else pHeight, Room.Rect.Height);
    finally
      Form.Free;
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312RowsTest);

end.