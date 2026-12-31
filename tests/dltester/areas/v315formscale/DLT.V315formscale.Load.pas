unit DLT.V315formscale.Load;

/// <summary>The form after loading: the multiplication by the real height of a line over the stored TextHeight, as a Delphi 5 does it.</summary>
/// <remarks>The numbers are compared with a real form of the VCL whose controls ScaleControls multiplies: the routine a Delphi 5 calls when it reads
/// the form. Which Delphi does it is decided by the compiler version. Category v315formscale.</remarks>

interface

uses
  System.Types,
  DUnitX.TestFramework,
  DRagLint.Visual.Model,
  DRagLint.Visual.Simulate;

type
  /// <summary>MakeLoaded, LoadText and the change of the kind vcLoad.</summary>
  [TestFixture]
  [Category('v315formscale')]
  TDLTV315LoadTest = class
  strict private
    FWork: string;
    FForm: TVisualForm;
    FSeen: string;
    function Write(const pName, pText: string): string;
    procedure Loaded(const pForm: TVisualForm; const pKeys: TArray<string>; pCompiler: Integer);
  public
    /// <summary>Makes the work folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Frees the form of a test.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Which Delphi multiplies: Delphi 5 and older; Delphi 13 does not; between them it is not known.</summary>
    [Test]
    [TestCase('Delphi3', '10,1')]
    [TestCase('Delphi5', '13,1')]
    [TestCase('Delphi6', '14,0')]
    [TestCase('Delphi12', '36,0')]
    [TestCase('Delphi13', '37,2')]
    [TestCase('NotKnown', '0,0')]
    procedure Behaviour(pCompiler, pExpected: Integer);
    /// <summary>The form of the report: TextHeight 24 for a font of 28 pixels. The button of 187 + 197 ends at 448, the window keeps its 408 pixels.</summary>
    [Test] procedure SampleLeavesTheWindow;
    /// <summary>A control tied to the right edge of a docked panel stays, one in a panel inside of that follows.</summary>
    [Test] procedure AnchorsInADockedPanel;
    /// <summary>The same at another scale, against a form that Delphi 13 loads.</summary>
    [Test] procedure AnchorsAtAnotherScale;
    /// <summary>The same with a stored client area: the window grows with the button.</summary>
    [Test] procedure ClientAreaGrows;
    /// <summary>Nothing happens with Scaled = False, with the right TextHeight, without one, and for another Delphi.</summary>
    [Test]
    [TestCase('ScaledFalse', 'Scaled = False;TextHeight = 24|13', '|')]
    [TestCase('Fits', 'TextHeight = 28|13', '|')]
    [TestCase('None', 'ShowHint = True|13', '|')]
    [TestCase('Delphi13', 'TextHeight = 24|37', '|')]
    [TestCase('Delphi7', 'TextHeight = 24|15', '|')]
    procedure NothingIsMultiplied(const pLines: string; pCompiler: Integer);
    /// <summary>A font that is not installed: nothing is multiplied and the reason names it. With a font that stands in for it the form is known.</summary>
    [Test] procedure MissingFont;
    /// <summary>Every control has the place ScaleControls gives it: docked, anchored, nested, edits and combo boxes with their own height.</summary>
    [Test] procedure AsTheVcl;
    /// <summary>What an ancestor places is multiplied by its factor, what the heir writes by that of the heir, and a frame by that of the form it is
    /// on.</summary>
    [Test] procedure AncestorHeirAndFrame;
    /// <summary>Another screen: Delphi 5 measures the font there and multiplies once.</summary>
    [Test] procedure AnotherScreen;
    /// <summary>A window with its frame keeps its size when a form is loaded on another screen by Delphi 13; its controls are scaled and docked again.</summary>
    [Test] procedure OuterSizeStaysAtAnotherScale;
    /// <summary>The form has its own values afterwards, and Load is empty.</summary>
    [Test] procedure PutBack;
    /// <summary>The loading is done in both looks: a finding it makes is not one of the change.</summary>
    [Test] procedure LoadingIsNoChange;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  Winapi.Windows,
  Vcl.Buttons,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  DLT.OwnStation,
  DLT.V300formtext.Classes,
  DLT.WorkDir,
  DRagLint.Report.FormTree,
  DRagLint.Visual.LoadScale,
  DRagLint.Visual.Merge;

const
  AREA = 'v315formscale';
  TESTS = 'DLT.V315formscale.Load.TDLTV315LoadTest.';
  DELPHI_5 = 13;
  DELPHI_13 = 37;
  { Segoe UI of 20 pixels, bold: a line is 28 pixels high, as that of the font in the report }
  FONT_28 = 'Font.Height = -20;Font.Name = ''Segoe UI'';Font.Style = [fsBold]';
  OUTER = 'Width = 408;Height = 249';
  INNER = 'ClientWidth = 400;ClientHeight = 222';
  BUTTON = 'object BitBtn1: TBitBtn;Left = 187;Top = 171;Width = 197;Height = 41;Caption = ''Close'';end';

type
  TOpenForm = class(TForm);

  { Counts a finding for each control that ends past 400 pixels. }
  TFarRight = class(TInterfacedObject, IVisualCheck)
  public
    procedure Look(const pForm: TVisualForm; const pLook: TVisualLook);
  end;

procedure TFarRight.Look(const pForm: TVisualForm; const pLook: TVisualLook);
begin
  for var Obj in pForm.Objects do
    if (Obj.Parent <> nil) and Obj.Bounds.Known and (Obj.Bounds.Rect.Right > 400) then
      pLook.Add(TVisualFinding.Make('far-right', pForm, Obj, 'far'));
end;

{ ';' = a new line. }
function FormText(const pHead: string; const pObjects: string = BUTTON): string;
begin
  Result:= ('object Host: TForm;' + pHead + ';' + pObjects + ';end;').Replace(';', #13#10);
end;

function PlaceText(const pRect: TRect): string;
begin
  Result:= Format('%d,%d,%d,%d', [pRect.Left, pRect.Top, pRect.Width, pRect.Height]);
end;

procedure TDLTV315LoadTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA + 'load');
end;

procedure TDLTV315LoadTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV315LoadTest.TearDown;
begin
  FreeAndNil(FForm);
end;

function TDLTV315LoadTest.Write(const pName, pText: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
  TFile.WriteAllText(Result, pText, TEncoding.ASCII);
end;

{ FSeen gets the size of the form and the places of the controls while the form is loaded. }
procedure TDLTV315LoadTest.Loaded(const pForm: TVisualForm; const pKeys: TArray<string>; pCompiler: Integer);
begin
  FSeen:= '';
  WhileChanged(pForm, [TVisualChange.Load(pCompiler)],
    procedure
    begin
      FSeen:= Format('%dx%d', [pForm.Root.Bounds.Rect.Width, pForm.Root.Bounds.Rect.Height]);
      for var Key in pKeys do
        FSeen:= FSeen + ' ' + PlaceText(pForm.Find(Key).Bounds.Rect);
    end);
end;

procedure TDLTV315LoadTest.Behaviour(pCompiler, pExpected: Integer);
begin
  Assert.AreEqual(pExpected, Integer(Ord(LoadBehaviourOf(pCompiler))));
end;

procedure TDLTV315LoadTest.SampleLeavesTheWindow;
begin
  FForm:= TVisualForm.Read(Write('uSample.dfm', FormText(OUTER + ';' + FONT_28 + ';PixelsPerInch = 96;TextHeight = 24')), TDLVLiveClasses.Create);
  var Text:= '';
  WhileChanged(FForm, [TVisualChange.Load(DELPHI_5)],
    procedure
    begin
      Text:= LoadText(FForm);
      Assert.IsTrue(FForm.Load.Scaled);
      Assert.AreEqual(384, FForm.Load.Bounds[1].Rect.Right, 'as the file says');
      Assert.AreEqual(448, FForm.Find('BitBtn1').Bounds.Rect.Right);
    end);
  Assert.Contains(Text, 'TextHeight = 24, but a line of Segoe UI 15 bold is 28 px high');
  Assert.Contains(Text, '28/24');
  Assert.Contains(Text, 'keeps its Width and Height');
  Loaded(FForm, ['BitBtn1'], DELPHI_5);
  Assert.AreEqual('408x249 218,200,230,47', FSeen);
end;

{ As Controls.pas of Delphi 5: a control tied to the right edge of a docked panel stays where the multiplication put it, one in a panel inside of that follows. }
procedure TDLTV315LoadTest.AnchorsInADockedPanel;
const
  TIED = 'TButton;Left = 300;Top = 6;Width = 60;Height = 24;Anchors = [akTop, akRight];end;';
begin
  FForm:= TVisualForm.Read(Write('uTied.dfm', FormText('BorderStyle = bsNone;Width = 400;Height = 222;' + FONT_28 + ';PixelsPerInch = 96;TextHeight = 24',
    'object Top: TPanel;Left = 0;Top = 0;Width = 400;Height = 96;Align = alTop;object One: ' + TIED +
    'object Bar: TPanel;Left = 0;Top = 48;Width = 400;Height = 48;Align = alBottom;object Two: ' + TIED + 'end;end')), TDLVLiveClasses.Create);
  Loaded(FForm, ['Top', 'One', 'Bar', 'Two'], DELPHI_5);
  Assert.AreEqual('400x222 0,0,400,112 350,7,70,28 0,56,400,56 283,7,70,28', FSeen);
end;

procedure TDLTV315LoadTest.ClientAreaGrows;
begin
  FForm:= TVisualForm.Read(Write('uInner.dfm', FormText(INNER + ';' + FONT_28 + ';PixelsPerInch = 96;TextHeight = 24')), TDLVLiveClasses.Create);
  Loaded(FForm, ['BitBtn1'], DELPHI_5);
  Assert.AreEqual('467x259 218,200,230,47', FSeen);
end;

procedure TDLTV315LoadTest.NothingIsMultiplied(const pLines: string; pCompiler: Integer);
begin
  FForm:= TVisualForm.Read(Write('uNothing.dfm', FormText(INNER + ';' + FONT_28 + ';' + pLines)), TDLVLiveClasses.Create);
  Loaded(FForm, ['BitBtn1'], pCompiler);
  Assert.AreEqual('400x222 187,171,197,41', FSeen);
end;

procedure TDLTV315LoadTest.MissingFont;
begin
  FForm:= TVisualForm.Read(Write('uMissing.dfm', FormText(INNER + ';' + FONT_28.Replace('Segoe UI', 'No Such Font 9931') + ';TextHeight = 24')), TDLVLiveClasses.Create);
  var Text:= '';
  WhileChanged(FForm, [TVisualChange.Load(DELPHI_5)],
    procedure
    begin
      Text:= LoadText(FForm);
      Assert.IsFalse(FForm.Load.Scaled);
      Assert.AreEqual(384, FForm.Find('BitBtn1').Bounds.Rect.Right);
    end);
  Assert.Contains(Text, 'No Such Font 9931, is not installed here');
  WhileChanged(FForm, [TVisualChange.Font('No Such Font 9931', 'Segoe UI'), TVisualChange.Load(DELPHI_5)],
    procedure
    begin
      Assert.AreEqual(448, FForm.Find('BitBtn1').Bounds.Rect.Right, 'with the font that stands in');
    end);
end;

{ ---------- against the VCL ---------- }

function LoadForm(const pText: string): TOpenForm;
begin
  var Source:= TStringStream.Create(pText, TEncoding.ASCII);
  var Binary:= TMemoryStream.Create;
  try
    ObjectTextToBinary(Source, Binary);
    Binary.Position:= 0;
    Result:= TOpenForm.CreateNew(nil);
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

const
  LIVE_OBJECTS = 'object Top: TPanel;Left = 0;Top = 0;Width = 400;Height = 37;Align = alTop;' +
      'object Inside: TButton;Left = 11;Top = 7;Width = 75;Height = 23;Caption = ''Go'';end;' +
      'object Tied: TButton;Left = 313;Top = 7;Width = 75;Height = 23;Anchors = [akTop, akRight];Caption = ''Tied'';end;end;' +
    'object Side: TPanel;Left = 311;Top = 37;Width = 89;Height = 185;Align = alRight;' +
      'object Deep: TPanel;Left = 5;Top = 9;Width = 71;Height = 101;object Deeper: TButton;Left = 3;Top = 5;Width = 61;Height = 21;Caption = ''In'';end;end;end;' +
    'object Fill: TMemo;Left = 0;Top = 37;Width = 311;Height = 185;Align = alClient;end;' +
    'object Edit: TEdit;Left = 21;Top = 51;Width = 121;Height = 36;Text = ''x'';end;' +
    'object Combo: TComboBox;Left = 23;Top = 99;Width = 145;Height = 36;Text = ''x'';end;' +
    'object Box: TGroupBox;Left = 171;Top = 51;Width = 127;Height = 99;Caption = ''Box'';' +
      'object Radio: TRadioButton;Left = 9;Top = 33;Width = 97;Height = 19;Caption = ''One'';end;end';

{ Loads the text, multiplies the real form as the reading of Delphi 5 does, and compares every control. }
function DifferencesOf(const pText: string; const pForm: TVisualForm; pInner: Boolean; out pCompared: Integer): string;
const
  TO_ = 28;
  FROM = 24;
begin
  var Wrong:= '';
  var Count:= 0;
  var Live:= LoadForm(pText);
  try
    Live.HandleNeeded;
    var Inside:= Point(Live.ClientWidth, Live.ClientHeight);
    Live.DisableAlign;
    try
      Live.ScaleControls(TO_, FROM);
      if pInner then
      begin
        Live.ClientWidth:= MulDiv(Inside.X, TO_, FROM);
        Live.ClientHeight:= MulDiv(Inside.Y, TO_, FROM);
      end;
    finally
      Live.EnableAlign;
    end;
    WhileChanged(pForm, [TVisualChange.Load(DELPHI_5)],
      procedure
      begin
        for var I:= 0 to Live.ComponentCount - 1 do
        begin
          var Control:= Live.Components[I] as TControl;
          var Mine:= PlaceText(pForm.Find(Control.Name).Bounds.Rect);
          var Real:= PlaceText(Control.BoundsRect);
          Inc(Count);
          if Mine <> Real then
            Wrong:= Wrong + Format('%s: the VCL %s, the model %s'#10, [Control.Name, Real, Mine]);
        end;
      end);
  finally
    Live.Free;
  end;
  pCompared:= Count;
  Result:= Wrong;
end;

procedure TDLTV315LoadTest.AsTheVcl;
begin
  if TDLOwnStation.Delegated(TESTS + 'AsTheVcl') then
    Exit;
  var Text:= FormText(INNER + ';' + FONT_28 + ';PixelsPerInch = 96;TextHeight = 24', LIVE_OBJECTS);
  FForm:= TVisualForm.Read(Write('uLive.dfm', Text), TDLVLiveClasses.Create);
  var Compared: Integer;
  Assert.AreEqual('', DifferencesOf(Text, FForm, True, Compared), 'the window grows');
  Assert.AreEqual(11, Compared, 'controls');
  FreeAndNil(FForm);
  { without a frame the outer size is the inner one, so the file fits every Windows }
  Text:= FormText('BorderStyle = bsNone;Width = 400;Height = 222;' + FONT_28 + ';PixelsPerInch = 96;TextHeight = 24', LIVE_OBJECTS);
  FForm:= TVisualForm.Read(Write('uLiveOuter.dfm', Text), TDLVLiveClasses.Create);
  Assert.AreEqual('', DifferencesOf(Text, FForm, False, Compared), 'the window keeps its size');
end;

procedure TDLTV315LoadTest.AncestorHeirAndFrame;
begin
  var Base:= Write('uBase.dfm', 'object Base: TBase'#13#10 + ('Width = 408;Height = 249;' + FONT_28 + ';PixelsPerInch = 96;TextHeight = 24;' +
    'object A: TButton;Left = 60;Top = 60;Width = 60;Height = 24;end;object B: TButton;Left = 60;Top = 120;Width = 60;Height = 24;end;end;').Replace(';', #13#10));
  Write('uBase.pas', 'unit uBase; interface uses Forms; type TBase = class(TForm) A, B: TButton; end; implementation {$R *.dfm} end.');
  var Part:= Write('uPart.dfm', 'object Part: TPart'#13#10 + ('Left = 0;Top = 0;Width = 120;Height = 60;TabOrder = 0;object P: TButton;Left = 12;Top = 12;Width = 60;Height = 24;end;end;').Replace(';', #13#10));
  Write('uPart.pas', 'unit uPart; interface uses Forms; type TPart = class(TFrame) P: TButton; end; implementation {$R *.dfm} end.');
  var Heir:= Write('uHeir.dfm', 'inherited Heir: THeir'#13#10 + ('TextHeight = 14;inherited B: TButton;Left = 100;end;object C: TButton;Left = 10;Top = 10;Width = 60;Height = 24;end;' +
    'inline Part1: TPart;Left = 200;Top = 100;Width = 120;Height = 60;TabOrder = 3;end;end;').Replace(';', #13#10));
  Write('uHeir.pas', 'unit uHeir; interface uses uBase, uPart; type THeir = class(TBase) C: TButton; Part1: TPart; end; implementation {$R *.dfm} end.');
  var Tree:= TFormTree.Create([Base, ChangeFileExt(Base, '.pas'), Part, ChangeFileExt(Part, '.pas'), Heir, ChangeFileExt(Heir, '.pas')]);
  var Merge:= TVisualMerge.Create(Tree, TDLVLiveClasses.Create);
  try
    FForm:= Merge.Read(Heir);
    Assert.AreEqual<Integer>(2, Length(FForm.Levels));
    Assert.AreEqual(LowerCase(Base), LowerCase(FForm.Levels[0].Path), 'the ancestor first');
    Assert.AreEqual('24', FForm.Levels[0].Text('TextHeight'));
    Loaded(FForm, ['A', 'B', 'C', 'Part1', 'Part1.P'], DELPHI_5);
    { the ancestor 28/24, the heir 28/14 }
    Assert.AreEqual('408x249 70,70,70,28 200,140,70,28 20,20,120,48 400,200,240,120 24,24,120,48', FSeen);
  finally
    Merge.Free;
    Tree.Free;
  end;
end;

procedure TDLTV315LoadTest.AnotherScreen;
begin
  FForm:= TVisualForm.Read(Write('uScreen.dfm', FormText(INNER + ';' + FONT_28 + ';PixelsPerInch = 96;TextHeight = 28')), TDLVLiveClasses.Create);
  var Look:= SimulateChange(FForm, [TVisualChange.Scale(192)], [TFarRight.Create], [TVisualChange.Load(DELPHI_5)]);
  Assert.IsTrue(Look.Touched);
  Assert.AreEqual<Integer>(1, Length(Look.New), 'twice as large');
  WhileChanged(FForm, [TVisualChange.Scale(192), TVisualChange.Load(DELPHI_5)],
    procedure
    begin
      Assert.AreEqual(192, FForm.PixelsPerInch.Value);
      Assert.AreEqual('-40', FForm.Root.Text('Font.Height'));
      Assert.AreEqual(MulDiv(384, FForm.Load.Levels[0].Real, 28), FForm.Find('BitBtn1').Bounds.Rect.Right);
    end);
end;

procedure TDLTV315LoadTest.OuterSizeStaysAtAnotherScale;
begin
  if TDLOwnStation.Delegated(TESTS + 'OuterSizeStaysAtAnotherScale') then
    Exit;
  var Text:= FormText('BorderStyle = bsNone;Width = 400;Height = 222;Font.Height = -26;Font.Name = ''Segoe UI'';PixelsPerInch = 120;TextHeight = 35', LIVE_OBJECTS);
  FForm:= TVisualForm.Read(Write('uOuter.dfm', Text), TDLVLiveClasses.Create);
  var Live:= LoadForm(Text);
  try
    Live.HandleNeeded;
    Assert.AreEqual(96, Live.PixelsPerInch, 'control: a screen of 96');
    var Wrong:= '';
    WhileChanged(FForm, [TVisualChange.Scale(96), TVisualChange.Load(DELPHI_13)],
      procedure
      begin
        for var Name in ['Top', 'Inside', 'Tied', 'Side', 'Deep', 'Deeper', 'Fill', 'Box', 'Radio'] do
        begin
          var Real:= PlaceText((Live.FindComponent(Name) as TControl).BoundsRect);
          var Mine:= PlaceText(FForm.Find(Name).Bounds.Rect);
          if Real <> Mine then
            Wrong:= Wrong + Format('%s: the VCL %s, the model %s'#10, [Name, Real, Mine]);
        end;
        Wrong:= Wrong + (if (Live.Width = FForm.Root.Bounds.Rect.Width) and (Live.Height = FForm.Root.Bounds.Rect.Height) then '' else 'the window');
      end);
    Assert.AreEqual('', Wrong);
  finally
    Live.Free;
  end;
end;

procedure TDLTV315LoadTest.AnchorsAtAnotherScale;
const
  TIED = 'TButton;Left = 300;Top = 6;Width = 60;Height = 24;Anchors = [akTop, akRight];end;';
begin
  if TDLOwnStation.Delegated(TESTS + 'AnchorsAtAnotherScale') then
    Exit;
  var Text:= FormText('BorderStyle = bsNone;Width = 400;Height = 222;Font.Height = -26;Font.Name = ''Segoe UI'';PixelsPerInch = 120;TextHeight = 35',
    'object Top: TPanel;Left = 0;Top = 0;Width = 400;Height = 100;Align = alTop;BevelOuter = bvNone;object One: ' + TIED +
    'object Bar: TPanel;Left = 0;Top = 50;Width = 400;Height = 50;Align = alBottom;object Two: ' + TIED + 'end;end');
  FForm:= TVisualForm.Read(Write('uTied13.dfm', Text), TDLVLiveClasses.Create);
  var Live:= LoadForm(Text);
  try
    Live.Show;
    var Wrong:= '';
    WhileChanged(FForm, [TVisualChange.Scale(96), TVisualChange.Load(DELPHI_13)],
      procedure
      begin
        for var Name in ['Top', 'One', 'Bar', 'Two'] do
        begin
          var Real:= PlaceText((Live.FindComponent(Name) as TControl).BoundsRect);
          var Mine:= PlaceText(FForm.Find(Name).Bounds.Rect);
          if Real <> Mine then
            Wrong:= Wrong + Format('%s: the VCL %s, the model %s'#10, [Name, Real, Mine]);
        end;
      end);
    Assert.AreEqual('', Wrong);
  finally
    Live.Free;
  end;
end;

procedure TDLTV315LoadTest.PutBack;
begin
  FForm:= TVisualForm.Read(Write('uBack.dfm', FormText(OUTER + ';' + FONT_28 + ';PixelsPerInch = 96;TextHeight = 24')), TDLVLiveClasses.Create);
  Loaded(FForm, ['BitBtn1'], DELPHI_5);
  Assert.Contains(FSeen, '218,200', 'control: it was loaded');
  Assert.AreEqual('187,171,197,41', PlaceText(FForm.Find('BitBtn1').Bounds.Rect));
  Assert.IsFalse(FForm.Load.Done);
  Assert.AreEqual('', LoadText(FForm));
end;

procedure TDLTV315LoadTest.LoadingIsNoChange;
begin
  FForm:= TVisualForm.Read(Write('uTwice.dfm', FormText(OUTER + ';' + FONT_28 + ';PixelsPerInch = 96;TextHeight = 24')), TDLVLiveClasses.Create);
  var Always: TArray<TVisualChange>:= [TVisualChange.Load(DELPHI_5)];
  Assert.IsFalse(SimulateChange(FForm, [TVisualChange.Font('Verdana', 'Tahoma')], [TFarRight.Create], Always).Touched, 'no Verdana in it');
  var Answer:= SimulateChange(FForm, [TVisualChange.Edits([TVisualEdit.Make(FForm.Path, FForm.Find('BitBtn1').Line + 5, 'Caption', 'Shut')])], [TFarRight.Create], Always);
  Assert.IsTrue(Answer.Touched);
  Assert.AreEqual<Integer>(1, Length(Answer.Kept), 'the button is too far right before the change too');
  Assert.AreEqual<Integer>(0, Length(Answer.New));
  { a TextHeight that fits takes the finding away }
  var Height: TVisualProp;
  Assert.IsTrue(FForm.Root.Find('TextHeight', Height));
  Answer:= SimulateChange(FForm, [TVisualChange.Edits([TVisualEdit.Make(FForm.Path, Height.Line, 'TextHeight', '28')])], [TFarRight.Create], Always);
  Assert.AreEqual<Integer>(1, Length(Answer.Gone));
end;

initialization
  System.Classes.RegisterClasses([TBitBtn, TButton, TComboBox, TEdit, TGroupBox, TMemo, TPanel, TRadioButton]);
  TDUnitX.RegisterTestFixture(TDLTV315LoadTest);

end.
