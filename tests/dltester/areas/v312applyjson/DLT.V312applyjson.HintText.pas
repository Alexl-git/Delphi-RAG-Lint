unit DLT.V312applyjson.HintText;

/// <summary>2.12 IDELOOK312: the grey hint of an empty search field can be read in a dark and in a light theme.</summary>
/// <remarks>Category v312applyjson. The pictures are taken from an edit that paints into a bitmap.</remarks>

interface

uses
  System.UITypes,
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v312applyjson')]
  TDLV312HintTextTest = class
  strict private
    function BestContrast(pText, pBack: TColor; pReadable: Boolean; const pContent: string): Double;
  public
    /// <summary>4.5 to 1 against the background, and still dimmer than the text.</summary>
    /// <param name="pText">The text colour, BGR.</param>
    /// <param name="pBack">The background, BGR.</param>
    [Test]
    [TestCase('dark', '14737632,3288621')]
    [TestCase('dark-blue', '16777215,4932906')]
    [TestCase('light', '0,16777215')]
    [TestCase('cream', '3355443,15793151')]
    procedure TheHintColourIsReadableAndDim(pText, pBack: Integer);
    /// <summary>Two colours that are close: the hint takes the text colour, the best there is.</summary>
    [Test]
    procedure WithoutContrastTheTextColourIsTaken;
    /// <summary>On a dark field the grey Windows draws a hint in is under 3 to 1 (the fault); the hint of SetReadableHint is over 4.</summary>
    [Test]
    procedure ADarkFieldShowsAReadableHint;
    /// <summary>On a white field too.</summary>
    [Test]
    procedure ALightFieldShowsAReadableHint;
    /// <summary>A field with text shows its text only.</summary>
    [Test]
    procedure AFilledFieldShowsNoHint;
    /// <summary>A second call replaces the hint and adds nothing.</summary>
    [Test]
    procedure ASecondCallReplacesTheHint;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.Graphics,
  DragLint.Plugin.HintText;

const
  DARK_BACK  = TColor($322E2D);
  DARK_TEXT  = TColor($E0E0E0);
  READABLE   = 4.5;
  PAINTED    = 4.0; { anti-aliased strokes do not reach the full colour }
  UNREADABLE = 3.0;
  HINT       = 'Search a rule by name';
  EDIT_WIDTH = 300;

{ An edit of these colours painted into a bitmap: the highest contrast of a pixel against the background. }
function TDLV312HintTextTest.BestContrast(pText, pBack: TColor; pReadable: Boolean; const pContent: string): Double;
begin
  Result:= 1;
  var Form:= TForm.CreateNew(nil);
  var Shot:= Vcl.Graphics.TBitmap.Create;
  try
    var Edit:= TEdit.Create(Form);
    Edit.Parent:= Form;
    Edit.StyleElements:= [];
    Edit.BorderStyle:= bsNone;
    Edit.Width:= EDIT_WIDTH;
    Edit.Color:= pBack;
    Edit.Font.Color:= pText;
    Edit.Text:= pContent;
    if pReadable then SetReadableHint(Edit, HINT) else Edit.TextHint:= HINT;
    Edit.HandleNeeded;
    Shot.PixelFormat:= pf24bit;
    Shot.SetSize(Edit.Width, Edit.Height);
    Shot.Canvas.Lock; { else the VCL frees the bitmap's DC after the first message to a window }
    try
      Edit.Perform(WM_ERASEBKGND, WPARAM(Shot.Canvas.Handle), 0);
      Edit.Perform(WM_PAINT, WPARAM(Shot.Canvas.Handle), 0);
    finally
      Shot.Canvas.Unlock;
    end;
    for var Y:= 1 to Shot.Height - 2 do
      for var X:= 1 to Shot.Width - 2 do
        Result:= Max(Result, ColorContrast(Shot.Canvas.Pixels[X, Y], pBack));
  finally
    Shot.Free;
    Form.Free;
  end;
end;

procedure TDLV312HintTextTest.TheHintColourIsReadableAndDim(pText, pBack: Integer);
begin
  var Contrast:= ColorContrast(HintColor(pText, pBack), pBack);
  Assert.IsTrue(Contrast >= READABLE, Format('contrast %.2f', [Contrast]));
  Assert.IsTrue(Contrast < ColorContrast(pText, pBack), 'the hint is as strong as text');
end;

procedure TDLV312HintTextTest.WithoutContrastTheTextColourIsTaken;
begin
  Assert.AreEqual(Integer($707070), Integer(HintColor($707070, $505050)));
end;

procedure TDLV312HintTextTest.ADarkFieldShowsAReadableHint;
begin
  { this program has no manifest for the common controls 6, so a plain edit draws no hint here: the control is the colour }
  var Windows:= ColorContrast(clGrayText, DARK_BACK);
  var Ours:= BestContrast(DARK_TEXT, DARK_BACK, True, '');
  Assert.IsTrue((Windows > 1) and (Windows < UNREADABLE), Format('control: the hint of Windows has %.2f', [Windows]));
  Assert.IsTrue(Ours >= PAINTED, Format('contrast %.2f', [Ours]));
end;

procedure TDLV312HintTextTest.ALightFieldShowsAReadableHint;
begin
  var Ours:= BestContrast(clBlack, clWhite, True, '');
  Assert.IsTrue(Ours >= PAINTED, Format('contrast %.2f', [Ours]));
end;

procedure TDLV312HintTextTest.AFilledFieldShowsNoHint;
begin
  Assert.AreEqual(BestContrast(DARK_TEXT, DARK_BACK, False, '.'), BestContrast(DARK_TEXT, DARK_BACK, True, '.'), 0.001);
end;

procedure TDLV312HintTextTest.ASecondCallReplacesTheHint;
begin
  var Edit:= TEdit.Create(nil);
  try
    SetReadableHint(Edit, 'one');
    var Count:= Edit.ComponentCount;
    SetReadableHint(Edit, 'two');
    Assert.AreEqual('two', Edit.TextHint);
    Assert.AreEqual(Count, Edit.ComponentCount);
  finally
    Edit.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV312HintTextTest);

end.
