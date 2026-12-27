unit DLT.V300formtext.Live;

/// <summary>2.10 Form Check, the proof with live controls: a form file is loaded by the VCL and read by the layout model; every
/// control has the same rectangle, the same font and its text at the same place. And what a stored TextHeight does at load.</summary>
/// <remarks>Runs in a window station of its own: nothing is on a screen. Themes are off there; the margins of themed controls come
/// from margintool. Category v300formtext.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Model against live form.</summary>
  [TestFixture]
  [Category('v300formtext')]
  TDLTV300LiveTest = class
  public
    /// <summary>Rectangle, size with AutoSize and font of every control.</summary>
    [Test] procedure SameBoundsAndFont;
    /// <summary>The pixels of every caption lie where the model puts them, 1 pixel more or less; also of a button and a check box that break a
    /// word which is longer than a line.</summary>
    [Test] procedure SameInk;
    /// <summary>A TextHeight that does not fit the font changes nothing in Delphi 13; a PixelsPerInch of 120 does scale.</summary>
    [Test] procedure TextHeightDoesNotScale;
  end;

implementation

uses
  Winapi.Messages,
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.Math,
  System.SysUtils,
  System.Types,
  System.TypInfo,
  System.UITypes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.Graphics,
  Vcl.StdCtrls,
  DLT.OwnStation,
  DLT.Paths,
  DLT.V300formtext.Classes,
  DRagLint.Visual.Model,
  DRagLint.Visual.Text,
  DRagLint.Visual.TextPlace;

type
  TLiveForm = class(TForm);
  TOpenControl = class(TControl);
  TCheck = reference to procedure(pControl: TControl; pObj: TVisualObject; const pPlace: TVisualTextPlace);

const
  FIXTURE = 'tests\dltester\areas\v300formtext\fixtures\Live.dfm';
  TESTS = 'DLT.V300formtext.Live.TDLTV300LiveTest.';
  DELPHI_13 = 37;
  TEXTS_EXPECTED = 22;

function FixtureText: string;
begin
  Result:= TFile.ReadAllText(TPath.Combine(TDLPaths.RepoRoot, FIXTURE), TEncoding.ASCII);
end;

{ The form as a program would load it. }
function LoadForm(const pText: string): TForm;
begin
  var Source: TStringStream:= TStringStream.Create(pText, TEncoding.ASCII);
  var Binary: TMemoryStream:= TMemoryStream.Create;
  try
    ObjectTextToBinary(Source, Binary);
    Binary.Position:= 0;
    Result:= TLiveForm.CreateNew(nil);
    try
      Binary.ReadComponent(Result);
    except
      Result.Free;
      raise;
    end;
  finally
    Binary.Free;
    Source.Free;
  end;
end;

{ Calls pCheck for every control of the fixture with its object in the model. }
procedure ForEachControl(const pCheck: TCheck);
begin
  var Form: TForm:= LoadForm(FixtureText);
  var Meter: TVisualTextMeter:= TVisualTextMeter.Create;
  var Model: TVisualForm:= TVisualForm.Read(TPath.Combine(TDLPaths.RepoRoot, FIXTURE), TDLVLiveClasses.Create);
  try
    Form.BorderStyle:= bsNone;  // WM_PRINT counts windowed children from the frame, labels from the client area
    Form.Visible:= True;
    Form.ActiveControl:= nil;  // no focus rectangle around a caption
    for var I: Integer:= 0 to Form.ComponentCount - 1 do
      if Form.Components[I] is TControl then
      begin
        var Control: TControl:= TControl(Form.Components[I]);
        var Obj: TVisualObject:= Model.Find(Control.Name);
        Assert.IsNotNull(Obj, Control.Name + ' is in the model');
        pCheck(Control, Obj, PlaceText(Meter, Obj, Model.PixelsPerInch.Value, DefaultFormFont(DELPHI_13)));
      end;
  finally
    Model.Free;
    Meter.Free;
    Form.Free;
  end;
end;

function RectText(const pRect: TRect): string;
begin
  Result:= Format('%d,%d %dx%d', [pRect.Left, pRect.Top, pRect.Width, pRect.Height]);
end;

function FontText(const pFont: TVisualFont): string;
begin
  Result:= Format('%s %d %d%d%d', [pFont.Name, pFont.Height, Ord(pFont.Bold), Ord(pFont.Italic), Ord(pFont.Underline)]);
end;

procedure TDLTV300LiveTest.SameBoundsAndFont;
begin
  if TDLOwnStation.Delegated(TESTS + 'SameBoundsAndFont') then
    Exit;
  var Wrong: string:= '';
  var Placed: Integer:= 0;
  ForEachControl(
    procedure(pControl: TControl; pObj: TVisualObject; const pPlace: TVisualTextPlace)
    begin
      var Font: TFont:= TOpenControl(pControl).Font;
      var Live: string:= RectText(pControl.BoundsRect);
      var Mine: string:= RectText(pObj.Bounds.Rect);
      if pPlace.Known then
      begin
        Inc(Placed);
        Live:= Live + ' ' + FontText(TVisualFont.Make(Font.Name, Font.Height, SetToString(PTypeInfo(TypeInfo(TFontStyles)), Byte(Font.Style), True)));
        Mine:= RectText(pPlace.Bounds) + ' ' + FontText(pPlace.Font.Font);
      end;
      if Live <> Mine then
        Wrong:= Wrong + sLineBreak + pControl.Name + ': live ' + Live + ', model ' + Mine + ' ' + pPlace.Why;
    end);
  Assert.AreEqual('', Wrong);
  Assert.AreEqual(TEXTS_EXPECTED, Placed, 'controls with a text');
end;

{ The form as it is drawn. The lock keeps the VCL from giving the device context back while the controls draw. }
function Picture(pForm: TForm): Vcl.Graphics.TBitmap;
begin
  Result:= Vcl.Graphics.TBitmap.Create;
  Result.PixelFormat:= pf32bit;
  Result.SetSize(pForm.ClientWidth, pForm.ClientHeight);
  Result.Canvas.Lock;
  try
    pForm.Perform(WM_PRINT, WPARAM(Result.Canvas.Handle), PRF_CLIENT or PRF_ERASEBKGND or PRF_CHILDREN);
  finally
    Result.Canvas.Unlock;
  end;
  GdiFlush;
end;

{ The pixels that change when the caption goes away, in the client area of the form. The size stays: no AutoSize. }
function CaptionInk(pForm: TForm; pControl: TControl): TRect;
begin
  if GetPropInfo(pControl, 'AutoSize') <> nil then
    SetEnumProp(pControl, 'AutoSize', 'False');
  Result:= TRect.Create(MaxInt, MaxInt, 0, 0);
  var Caption: string:= TOpenControl(pControl).Caption;
  var Full: Vcl.Graphics.TBitmap:= Picture(pForm);
  TOpenControl(pControl).Caption:= '';
  var Empty: Vcl.Graphics.TBitmap:= Picture(pForm);
  TOpenControl(pControl).Caption:= Caption;
  try
    for var Y: Integer:= 0 to Full.Height - 1 do
    begin
      var A: PCardinal:= Full.ScanLine[Y];
      var B: PCardinal:= Empty.ScanLine[Y];
      for var X: Integer:= 0 to Full.Width - 1 do
      begin
        { dark with the caption and light without: the line of a group box is light where the text stands }
        if (GetGValue(A^) < 128) and (GetGValue(B^) >= 128) then
          Result:= TRect.Create(Min(Result.Left, X), Min(Result.Top, Y), Max(Result.Right, X + 1), Y + 1);
        Inc(A);
        Inc(B);
      end;
    end;
  finally
    Empty.Free;
    Full.Free;
  end;
end;

procedure TDLTV300LiveTest.SameInk;
begin
  if TDLOwnStation.Delegated(TESTS + 'SameInk') then
    Exit;
  var Wrong: string:= '';
  var Compared: Integer:= 0;
  ForEachControl(
    procedure(pControl: TControl; pObj: TVisualObject; const pPlace: TVisualTextPlace)
    begin
      if not pPlace.Known then
        Exit;
      Inc(Compared);
      var Form: TForm:= TForm(pControl.Owner);
      var Mine: TRect:= pPlace.Ink;
      Mine.Offset(Form.ScreenToClient(pControl.Parent.ClientToScreen(TPoint.Zero)));
      var Live: TRect:= CaptionInk(Form, pControl);
      if MaxIntValue([Abs(Live.Left - Mine.Left), Abs(Live.Top - Mine.Top), Abs(Live.Right - Mine.Right), Abs(Live.Bottom - Mine.Bottom)]) > 1 then
        Wrong:= Wrong + sLineBreak + pControl.Name + ': live ' + RectText(Live) + ', model ' + RectText(Mine);
    end);
  Assert.AreEqual('', Wrong);
  Assert.AreEqual(TEXTS_EXPECTED, Compared, 'controls with a text');
end;

{ Client size of the form, rectangle and font height of one button. }
function LoadedSizes(const pText: string): string;
begin
  var Form: TForm:= LoadForm(pText);
  try
    var Button: TButton:= TButton(Form.FindComponent('BtnGo'));
    Result:= Format('%dx%d %s %d', [Form.ClientWidth, Form.ClientHeight, RectText(Button.BoundsRect), Button.Font.Height]);
  finally
    Form.Free;
  end;
end;

procedure TDLTV300LiveTest.TextHeightDoesNotScale;
const
  STORED = '  TextHeight = 16';
begin
  if TDLOwnStation.Delegated(TESTS + 'TextHeightDoesNotScale') then
    Exit;
  Assert.IsTrue(FixtureText.Contains(STORED), 'the fixture stores it');
  var Expected: string:= '640x420 430,8 120x25 -13';
  Assert.AreEqual(Expected, LoadedSizes(FixtureText), 'as stored');
  Assert.AreEqual(Expected, LoadedSizes(FixtureText.Replace(STORED, '  TextHeight = 13')), 'smaller');
  Assert.AreEqual(Expected, LoadedSizes(FixtureText.Replace(STORED, '  TextHeight = 32')), 'larger');
  Assert.AreEqual(Expected, LoadedSizes(FixtureText.Replace(STORED, '')), 'none');
  Assert.AreNotEqual(Expected, LoadedSizes(FixtureText.Replace(STORED, '  PixelsPerInch = 120')), 'control: PixelsPerInch scales');
end;

initialization
  System.Classes.RegisterClasses([TLabel, TStaticText, TButton, TCheckBox, TRadioButton, TGroupBox, TPanel]);
  TDUnitX.RegisterTestFixture(TDLTV300LiveTest);

end.
