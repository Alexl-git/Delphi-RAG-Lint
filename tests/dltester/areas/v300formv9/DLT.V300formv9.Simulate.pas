unit DLT.V300formv9.Simulate;

/// <summary>2.10 Form Check, "what if": the findings a change of font, scaling or text makes, and those it takes away; the scaled form
/// against a form the VCL scales.</summary>
/// <remarks>The rule is a small one of this unit that comes in through IVisualCheck, as the product's rules do: a label that reaches
/// under an edit. Fixture WhatIf.dfm: Tahoma 8, five labels, each with an edit on its right. Category v300formv9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Visual.Model,
  DRagLint.Visual.Simulate;

type
  /// <summary>SimulateChange and TextHeightNote.</summary>
  [TestFixture]
  [Category('v300formv9')]
  TDLTV300SimulateTest = class
  strict private
    FForm: TVisualForm;
    function WhatIf(const pChanges: TArray<TVisualChange>): TVisualDifference;
    class function Names(const pFindings: TArray<TVisualFinding>): string; static;
  public
    /// <summary>Reads the fixture.</summary>
    [Setup] procedure Setup;
    /// <summary>Frees it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Tahoma 8 becomes Segoe UI 10: exactly the label that grows into its edit is new; one that lay under its edit before is
    /// kept; labels with room or with another font are not named.</summary>
    [Test] procedure FontChangeNamesOnlyNewFindings;
    /// <summary>A place of another size than the named one keeps its size.</summary>
    [Test] procedure FontChangeKeepsTheSize;
    /// <summary>A change that takes a finding away gives it in Gone.</summary>
    [Test] procedure SmallerFontTakesAFindingAway;
    /// <summary>A font nobody uses touches nothing.</summary>
    [Test] procedure UnusedFontTouchesNothing;
    /// <summary>An edit reaches exactly the value on its file and line; another line changes nothing.</summary>
    [Test] procedure EditByFileAndLine;
    /// <summary>A control that could not be judged before gives no new finding, but one that is not sure.</summary>
    [Test] procedure NotJudgedBeforeIsNotNew;
    /// <summary>A new font that is not installed: the controls cannot be judged any more, and no finding is called gone.</summary>
    [Test] procedure MissingFontIsSaid;
    /// <summary>Longer texts: a label grows, a place holder does not.</summary>
    [Test] procedure LongerText;
    /// <summary>A longer text has the added number of characters and ends with one that is drawn.</summary>
    [Test]
    [TestCase('Third', '30,Customer number Cust')]
    [TestCase('One', '1,Customer numberC')]
    [TestCase('BlankAtTheEnd', '65,Customer number CustomerC')]
    [TestCase('None', '0,Customer number')]
    procedure LongerCaption(pPercent: Integer; const pExpected: string);
    /// <summary>The form has every value it had before, also when a rule raises an exception.</summary>
    [Test] procedure FormIsPutBack;
    /// <summary>A form with Scaled = False is not scaled, and the answer says so.</summary>
    [Test] procedure ScaledOffIsSaid;
    /// <summary>Every control of the live form has the rectangle and the font height of the model after ScaleForPPI, at 125, 150, 175 and 200 %.</summary>
    [Test] procedure ScaleAsTheVcl;
    /// <summary>A stored DesignSize is scaled with the form and put back.</summary>
    [Test] procedure ScaleKeepsTheStoredArea;
    /// <summary>The font of the default style controller changes with the others and is put back.</summary>
    [Test] procedure DefaultControllerIsPutBack;
    /// <summary>TextHeight: Delphi 13 does not use it; for other versions the note says that it was not measured.</summary>
    [Test] procedure TextHeightByVersion;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  DLT.OwnStation,
  DLT.Paths,
  DLT.V300formtext.Classes,
  DRagLint.Visual.Text,
  DRagLint.Visual.TextPlace;

type
  TOpenControl = class(TControl);

  { A label that reaches under an edit. }
  TUnderEdit = class(TInterfacedObject, IVisualCheck)
  strict private
    FMeter: TVisualTextMeter;
    FRaise: Boolean;
  public
    constructor Create(pRaise: Boolean = False);
    destructor Destroy; override;
    procedure Look(const pForm: TVisualForm; const pLook: TVisualLook);
  end;

  EBroken = class(Exception);

const
  FIXTURE = 'tests\dltester\areas\v300formv9\fixtures\WhatIf.dfm';
  LIVE_FIXTURE = 'tests\dltester\areas\v300formtext\fixtures\Live.dfm';
  TESTS = 'DLT.V300formv9.Simulate.TDLTV300SimulateTest.';
  RULE = 'under-edit';
  DELPHI_13 = 37;
  DELPHI_5 = 13;
  DELPHI_12 = 36;
  LIVE_CONTROLS = 23;

constructor TUnderEdit.Create(pRaise: Boolean);
begin
  inherited Create;
  FMeter:= TVisualTextMeter.Create;
  FRaise:= pRaise;
end;

destructor TUnderEdit.Destroy;
begin
  FMeter.Free;
  inherited;
end;

procedure TUnderEdit.Look(const pForm: TVisualForm; const pLook: TVisualLook);
begin
  if FRaise then
    raise EBroken.Create('broken rule');
  for var Obj in pForm.Objects do
  begin
    if Obj.Facts.Role <> vrLabel then
      Continue;
    var Place:= PlaceText(FMeter, Obj, pForm.PixelsPerInch.Value, DefaultFormFont(0));
    if not Place.Known or (Place.Why <> '') then
      pLook.AddNotJudged(RULE, Obj, Place.Why)
    else
      for var Other in pForm.Objects do
        if SameText(Other.ClsName, 'TEdit') and Other.Bounds.Rect.IntersectsWith(Place.Bounds) then
          pLook.Add(TVisualFinding.Make(RULE, pForm, Obj, 'under ' + Other.ObjName, Other));
  end;
end;

{ ---------- helpers ---------- }

procedure TDLTV300SimulateTest.Setup;
begin
  FForm:= TVisualForm.Read(TPath.Combine(TDLPaths.RepoRoot, FIXTURE), TDLVLiveClasses.Create);
end;

procedure TDLTV300SimulateTest.TearDown;
begin
  FreeAndNil(FForm);
end;

function TDLTV300SimulateTest.WhatIf(const pChanges: TArray<TVisualChange>): TVisualDifference;
begin
  Result:= SimulateChange(FForm, pChanges, [TUnderEdit.Create]);
end;

class function TDLTV300SimulateTest.Names(const pFindings: TArray<TVisualFinding>): string;
begin
  Result:= '';
  for var Finding in pFindings do
    Result:= (Result + ' ' + Finding.Key).Trim;
end;

{ Every value and every rectangle. }
function DumpOf(const pForm: TVisualForm): string;
begin
  Result:= '';
  for var Obj in pForm.Objects do
  begin
    var Box:= Obj.Bounds.Rect;
    Result:= Result + sLineBreak + Format('%s %d,%d,%d,%d %d', [Obj.Key, Box.Left, Box.Top, Box.Right, Box.Bottom, Obj.Facts.TextPadding.Left]);
    for var Prop in Obj.Props do
      Result:= Result + Format('|%s=%s@%d', [Prop.Name, Prop.Text, Prop.Line]);
  end;
end;

{ ---------- fonts ---------- }

procedure TDLTV300SimulateTest.FontChangeNamesOnlyNewFindings;
begin
  var Answer:= WhatIf([TVisualChange.Font('Tahoma', 'Segoe UI', 8, 10)]);
  Assert.IsTrue(Answer.Touched);
  Assert.AreEqual('LblNear', Names(Answer.New));
  Assert.AreEqual('LblUnder LblGoes', Names(Answer.Kept));
  Assert.AreEqual('', Names(Answer.Gone) + Names(Answer.Unsure));
  Assert.AreEqual(14, Answer.New[0].Line, 'the line of the label');
  Assert.AreEqual('under EdtNear', Answer.New[0].Text);
end;

procedure TDLTV300SimulateTest.FontChangeKeepsTheSize;
begin
  Assert.Contains(Names(WhatIf([TVisualChange.Font('Tahoma', 'Segoe UI', 8, 24)]).New), 'LblFar', 'control: at 24 points the far one reaches its edit');
  Assert.AreEqual('LblNear', Names(WhatIf([TVisualChange.Font('Tahoma', 'Segoe UI', 9, 24)]).New), 'no place has 9 points');
end;

procedure TDLTV300SimulateTest.SmallerFontTakesAFindingAway;
begin
  var Answer:= WhatIf([TVisualChange.Font('Courier New', 'Tahoma', 14, 8)]);
  Assert.AreEqual('LblGoes', Names(Answer.Gone));
  Assert.AreEqual('', Names(Answer.New));
  Assert.AreEqual('LblUnder', Names(Answer.Kept));
end;

procedure TDLTV300SimulateTest.UnusedFontTouchesNothing;
begin
  var Answer:= WhatIf([TVisualChange.Font('Verdana', 'Segoe UI', 8, 10)]);
  Assert.IsFalse(Answer.Touched);
  Assert.AreEqual<Integer>(0, Length(Answer.New) + Length(Answer.Kept));
end;

procedure TDLTV300SimulateTest.EditByFileAndLine;
begin
  var Prop: TVisualProp;
  Assert.IsTrue(FForm.Find('LblOwn').Find('Font.Height', Prop));
  var Answer:= WhatIf([TVisualChange.Edits([TVisualEdit.Make(FForm.Path, Prop.Line, 'Font.Height', '-16')])]);
  Assert.AreEqual('LblOwn', Names(Answer.New));
  Answer:= WhatIf([TVisualChange.Edits([TVisualEdit.Make(FForm.Path, Prop.Line + 1, 'Font.Height', '-16')])]);
  Assert.IsFalse(Answer.Touched, 'another line');
  Answer:= WhatIf([TVisualChange.Edits([TVisualEdit.Make(FForm.Path + 'x', Prop.Line, 'Font.Height', '-16')])]);
  Assert.IsFalse(Answer.Touched, 'another file');
end;

procedure TDLTV300SimulateTest.NotJudgedBeforeIsNotNew;
begin
  var Prop: TVisualProp;
  Assert.IsTrue(FForm.Find('LblUnder').Find('Caption', Prop));
  Prop.Text:= '';
  FForm.Find('LblUnder').SetProp(Prop);
  FForm.Calculate;
  var Answer:= WhatIf([TVisualChange.Edits([TVisualEdit.Make(Prop.Path, Prop.Line, 'Caption', 'Customer number')])]);
  Assert.AreEqual('LblUnder', Names(Answer.Unsure));
  Assert.AreEqual('', Names(Answer.New));
end;

procedure TDLTV300SimulateTest.MissingFontIsSaid;
begin
  var Answer:= WhatIf([TVisualChange.Font('Tahoma', 'No Such Font 9931')]);
  Assert.AreEqual('', Names(Answer.Gone) + Names(Answer.New));
  Assert.AreEqual<Integer>(3, Length(Answer.NoLonger), 'LblNear, LblFar, LblUnder; the place holder was not judged before');
  Assert.AreEqual('LblNear', Answer.NoLonger[0].Key);
  Assert.Contains(Answer.NoLonger[0].Why, 'No Such Font 9931 is not installed');
end;

{ ---------- longer texts ---------- }

procedure TDLTV300SimulateTest.LongerText;
begin
  var Answer:= WhatIf([TVisualChange.LongerText(40)]);
  Assert.AreEqual('LblNear LblOwn', Names(Answer.New));
  Assert.AreEqual('LblUnder LblGoes', Names(Answer.Kept));
end;

type
  { Keeps the captions it sees. }
  TCaptions = class(TInterfacedObject, IVisualCheck)
  public
    Seen: TStringList;
    procedure Look(const pForm: TVisualForm; const pLook: TVisualLook);
  end;

procedure TCaptions.Look(const pForm: TVisualForm; const pLook: TVisualLook);
begin
  if Seen.Count = 0 then
    for var Name in ['LblNear', 'Label7'] do
      Seen.Add(pForm.Find(Name).Text('Caption'));
end;

procedure TDLTV300SimulateTest.LongerCaption(pPercent: Integer; const pExpected: string);
begin
  var Captions:= TCaptions.Create;
  var Check: IVisualCheck:= Captions;
  Captions.Seen:= TStringList.Create;
  try
    var Answer:= SimulateChange(FForm, [TVisualChange.LongerText(pPercent)], [Check]);
    Assert.AreEqual(pPercent > 0, Answer.Touched);
    if not Answer.Touched then
      Exit;
    Assert.AreEqual(pExpected, Captions.Seen[0]);
    Assert.AreEqual('Label7', Captions.Seen[1], 'place holder');
  finally
    Captions.Seen.Free;
  end;
end;

{ ---------- the form afterwards ---------- }

procedure TDLTV300SimulateTest.FormIsPutBack;
begin
  var Before:= DumpOf(FForm);
  var Changes: TArray<TVisualChange>:= [TVisualChange.Font('Tahoma', 'Segoe UI', 8, 10), TVisualChange.Scale(144), TVisualChange.LongerText(50)];
  Assert.IsTrue(WhatIf(Changes).Touched);
  Assert.AreEqual(Before, DumpOf(FForm));
  var Raised:= False;
  try
    SimulateChange(FForm, Changes, [TUnderEdit.Create(True)]);
  except
    on E: EBroken do
      Raised:= True;
  end;
  Assert.IsTrue(Raised, 'the exception of the rule comes through');
  Assert.AreEqual(Before, DumpOf(FForm), 'after an exception');
end;

{ ---------- scaling ---------- }

procedure TDLTV300SimulateTest.ScaledOffIsSaid;
begin
  var Prop: TVisualProp;
  FForm.Root.Find('ClientWidth', Prop);
  Prop.Name:= 'Scaled';
  Prop.Text:= 'False';
  FForm.Root.SetProp(Prop);
  var Answer:= WhatIf([TVisualChange.Scale(192)]);
  Assert.IsFalse(Answer.Touched);
  Assert.AreEqual<Integer>(1, Length(Answer.Notes));
  Assert.Contains(Answer.Notes[0], 'Scaled = False');
end;

type
  { Compares a live form with the model while the change is in it. }
  TAgainstLive = class(TInterfacedObject, IVisualCheck)
  strict private
    FLive: TForm;
    FMeter: TVisualTextMeter;
    FLooked: Boolean;
  public
    Wrong: string;
    Compared: Integer;
    constructor Create(const pLive: TForm);
    destructor Destroy; override;
    procedure Look(const pForm: TVisualForm; const pLook: TVisualLook);
  end;

constructor TAgainstLive.Create(const pLive: TForm);
begin
  inherited Create;
  FLive:= pLive;
  FMeter:= TVisualTextMeter.Create;
end;

destructor TAgainstLive.Destroy;
begin
  FMeter.Free;
  inherited;
end;

function RectText(const pRect: TRect): string;
begin
  Result:= Format('%d,%d %dx%d', [pRect.Left, pRect.Top, pRect.Width, pRect.Height]);
end;

procedure TAgainstLive.Look(const pForm: TVisualForm; const pLook: TVisualLook);
begin
  if FLooked then
    Exit; { the second look sees the form as it was }
  FLooked:= True;
  for var I:= 0 to FLive.ComponentCount - 1 do
  begin
    if FLive.Components[I] is not TControl then
      Continue;
    var Control:= TControl(FLive.Components[I]);
    var Obj:= pForm.Find(Control.Name);
    var Place:= PlaceText(FMeter, Obj, pForm.PixelsPerInch.Value, DefaultFormFont(DELPHI_13));
    var Live:= RectText(Control.BoundsRect);
    var Mine:= RectText(if Place.Known then Place.Bounds else Obj.Bounds.Rect);
    if Place.Known then
    begin
      Live:= Live + ' ' + IntToStr(TOpenControl(Control).Font.Height);
      Mine:= Mine + ' ' + IntToStr(Place.Font.Font.Height);
    end;
    Inc(Compared);
    if Live <> Mine then
      Wrong:= Wrong + sLineBreak + Control.Name + ': live ' + Live + ', model ' + Mine;
  end;
  var Size:= Format('%dx%d', [FLive.ClientWidth, FLive.ClientHeight]);
  var Mine:= Format('%dx%d', [pForm.Root.Client.Rect.Width, pForm.Root.Client.Rect.Height]);
  if Size <> Mine then
    Wrong:= Wrong + sLineBreak + 'form: live ' + Size + ', model ' + Mine;
end;

type
  TLiveForm = class(TForm);

function LoadForm(const pPath: string): TForm;
begin
  var Source:= TStringStream.Create(TFile.ReadAllText(pPath, TEncoding.ASCII), TEncoding.ASCII);
  var Binary:= TMemoryStream.Create;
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

procedure CompareScaled(const pPath: string; pPixels: Integer);
begin
  var Live:= LoadForm(pPath);
  var Model:= TVisualForm.Read(pPath, TDLVLiveClasses.Create);
  try
    Live.HandleNeeded;
    var Width:= Live.ClientWidth;
    Live.ScaleForPPI(pPixels);
    Assert.AreEqual(Width * pPixels div USER_DEFAULT_SCREEN_DPI, Live.ClientWidth, 'control: the VCL scaled the form');
    var Against:= TAgainstLive.Create(Live);
    var Check: IVisualCheck:= Against;
    Assert.IsTrue(SimulateChange(Model, [TVisualChange.Scale(pPixels)], [Check]).Touched, 'the model was scaled');
    Assert.AreEqual('', Against.Wrong, IntToStr(pPixels));
    Assert.AreEqual(LIVE_CONTROLS, Against.Compared, 'controls');
  finally
    Model.Free;
    Live.Free;
  end;
end;

procedure TDLTV300SimulateTest.ScaleAsTheVcl;
begin
  if TDLOwnStation.Delegated(TESTS + 'ScaleAsTheVcl') then
    Exit;
  for var Pixels in [120, 144, 168, 192] do
    CompareScaled(TPath.Combine(TDLPaths.RepoRoot, LIVE_FIXTURE), Pixels);
end;
{ ---------- TextHeight ---------- }

type
  { Keeps the client area of an object and the font of its default style controller. }
  TKeeps = class(TInterfacedObject, IVisualCheck)
  public
    Key, Seen: string;
    procedure Look(const pForm: TVisualForm; const pLook: TVisualLook);
  end;

procedure TKeeps.Look(const pForm: TVisualForm; const pLook: TVisualLook);
begin
  var Obj:= pForm.Find(Key);
  var Area:= Obj.Client.Rect;
  Seen:= Seen + Format('%dx%d ', [Area.Width, Area.Height]);
  if Obj.DefaultController <> nil then
    Seen:= Seen + Obj.DefaultController.Text('Style.Font.Name') + ' ';
end;

function WrittenProp(const pForm: TVisualForm; const pName, pText: string): TVisualProp;
begin
  Result:= Default(TVisualProp);
  Result.Name:= pName;
  Result.Text:= pText;
  Result.Path:= pForm.Path;
end;

procedure TDLTV300SimulateTest.ScaleKeepsTheStoredArea;
begin
  var Form:= TVisualForm.Read(TPath.Combine(TDLPaths.RepoRoot, LIVE_FIXTURE), TDLVLiveClasses.Create);
  try
    var Panel: TVisualObject:= nil;
    for var Obj in Form.Objects do
      if (Panel = nil) and (Obj.Facts.Role = vrPanel) then
        Panel:= Obj;
    Panel.SetProp(WrittenProp(Form, 'BevelKind', 'bkTile'));
    Panel.SetProp(WrittenProp(Form, 'DesignSize', '50 40'));
    Form.Calculate;
    var Keeps:= TKeeps.Create;
    var Check: IVisualCheck:= Keeps;
    Keeps.Key:= Panel.Key;
    Assert.IsTrue(SimulateChange(Form, [TVisualChange.Scale(192)], [Check]).Touched);
    Assert.AreEqual('100x80 50x40 ', Keeps.Seen, 'scaled, then as before');
    Assert.AreEqual('50 40', Panel.Text('DesignSize'));
  finally
    Form.Free;
  end;
end;

procedure TDLTV300SimulateTest.DefaultControllerIsPutBack;
begin
  var Controller:= FForm.AddOther('Styles', 'TcxDefaultEditStyleController');
  Controller.SetProp(WrittenProp(FForm, 'Style.Font.Name', 'Tahoma'));
  FForm.Find('LblNear').DefaultController:= Controller;
  var Keeps:= TKeeps.Create;
  var Check: IVisualCheck:= Keeps;
  Keeps.Key:= 'LblNear';
  SimulateChange(FForm, [TVisualChange.Font('Tahoma', 'Segoe UI')], [Check]);
  Assert.Contains(Keeps.Seen, 'Tahoma ');
  Assert.Contains(Keeps.Seen, 'Segoe UI ');
  Assert.AreEqual('Tahoma', Controller.Text('Style.Font.Name'));
end;

procedure TDLTV300SimulateTest.TextHeightByVersion;
begin
  Assert.AreEqual('TextHeight = 13 stays: Delphi 13 reads it and does not use it, so the form keeps its size', TextHeightNote(FForm, DELPHI_13));
  Assert.Contains(TextHeightNote(FForm, DELPHI_12), 'was not measured');
  Assert.DoesNotContain(TextHeightNote(FForm, DELPHI_12), 'Delphi 13');
  Assert.Contains(TextHeightNote(FForm, DELPHI_5), 'Delphi 5 and older multiply every control');
  Assert.Contains(TextHeightNote(FForm, 0), 'Delphi 13 reads it and does not use it');
  Assert.Contains(TextHeightNote(FForm, 0), 'older Delphi');
  FForm.Root.RemoveProp('TextHeight');
  Assert.AreEqual('', TextHeightNote(FForm, 0));
end;

initialization
  System.Classes.RegisterClasses([TLabel, TStaticText, TButton, TCheckBox, TRadioButton, TGroupBox, TPanel]);
  TDUnitX.RegisterTestFixture(TDLTV300SimulateTest);

end.