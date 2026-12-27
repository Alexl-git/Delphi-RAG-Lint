unit DLT.V300formtext.Fonts;

/// <summary>2.10 Form Check: the font chain and the reasons why a text is not placed, on forms made by hand.</summary>
/// <remarks>What the VCL does with the same values is proved in DLT.V300formtext.Live; here are the cases without a live twin.
/// Category v300formtext.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Visual.Model,
  DRagLint.Visual.Text;

type
  /// <summary>Font chain and refusals.</summary>
  [TestFixture]
  [Category('v300formtext')]
  TDLTV300FontsTest = class
  strict private
    FForm: TVisualForm;
    FLabel: TVisualObject;
    FMeter: TVisualTextMeter;
    procedure Put(const pObj: TVisualObject; const pName, pText: string);
    procedure PutFont(const pObj: TVisualObject; const pPrefix, pName: string; pHeight: Integer);
    function FontOf(const pObj: TVisualObject): string;
    function WhyNot(const pObj: TVisualObject): string;
  public
    /// <summary>A form in Tahoma -13 with one label.</summary>
    [Setup] procedure Setup;
    /// <summary>Frees both.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A style controller gives the font; a font of the control itself wins over it.</summary>
    [Test] procedure Controller;
    /// <summary>A controller without a font leaves that of the parent; one that was not found makes the font unknown.</summary>
    [Test] procedure ControllerWithoutFont;
    /// <summary>The default style controller of the program gives the font when neither the control nor its own controller has one.</summary>
    [Test] procedure DefaultController;
    /// <summary>A form without a font: known for Delphi 13, assumed and said so for the others.</summary>
    [Test] procedure FormWithoutFont;
    /// <summary>A class that does not take its parent's font starts with the default of Delphi.</summary>
    [Test] procedure ClassWithoutParentFont;
    /// <summary>Font.Size is turned into a height with the pixels per inch of the form.</summary>
    [Test] procedure SizeAndPixelsPerInch;
    /// <summary>Every refusal has its reason, and the same label without the obstacle is placed.</summary>
    [Test] procedure Refusals;
  end;

implementation

uses
  System.SysUtils,
  DLT.V300formtext.Classes,
  DRagLint.Visual.TextPlace;

const
  DELPHI_5 = 13;
  DELPHI_13 = 37;
  PPI = 96;

procedure TDLTV300FontsTest.Put(const pObj: TVisualObject; const pName, pText: string);
begin
  var Prop: TVisualProp:= Default(TVisualProp);
  Prop.Name:= pName;
  Prop.Text:= pText;
  pObj.SetProp(Prop);
end;

procedure TDLTV300FontsTest.PutFont(const pObj: TVisualObject; const pPrefix, pName: string; pHeight: Integer);
begin
  Put(pObj, pPrefix + 'Name', pName);
  Put(pObj, pPrefix + 'Height', pHeight.ToString);
end;

procedure TDLTV300FontsTest.Setup;
begin
  FMeter:= TVisualTextMeter.Create;
  FForm:= TVisualForm.Create('', TDLVLiveClasses.Create);
  FForm.AddObject(nil, 'LiveForm', 'TLiveForm', 'object');
  PutFont(FForm.Root, 'Font.', 'Tahoma', -13);
  FLabel:= FForm.AddObject(FForm.Root, 'LblA', 'TLabel', 'object');
  Put(FLabel, 'Left', '10');
  Put(FLabel, 'Top', '20');
  Put(FLabel, 'Width', '50');
  Put(FLabel, 'Height', '13');
  Put(FLabel, 'Caption', 'Amount');
  FForm.Calculate;
end;

procedure TDLTV300FontsTest.TearDown;
begin
  FreeAndNil(FForm);
  FreeAndNil(FMeter);
end;

function TDLTV300FontsTest.FontOf(const pObj: TVisualObject): string;
begin
  var Answer: TVisualFontAnswer:= EffectiveFont(pObj, PPI, DefaultFormFont(DELPHI_13));
  Result:= if Answer.Known then Format('%s %d', [Answer.Font.Name, Answer.Font.Height]) else '? ' + Answer.Why;
end;

function TDLTV300FontsTest.WhyNot(const pObj: TVisualObject): string;
begin
  FForm.Calculate;
  var Place: TVisualTextPlace:= PlaceText(FMeter, pObj, PPI, DefaultFormFont(DELPHI_13));
  Result:= if Place.Known then 'placed' else Place.Why;
end;

procedure TDLTV300FontsTest.Controller;
begin
  Put(FLabel, 'Style.StyleController', 'DataMod.Styles');
  FLabel.StyleController:= FForm.AddOther('Styles', 'TcxEditStyleController');
  PutFont(FLabel.StyleController, 'Style.Font.', 'Segoe UI', -15);
  Assert.AreEqual('Segoe UI -15', FontOf(FLabel), 'controller');
  PutFont(FLabel, 'Style.Font.', 'Arial', -9);
  Assert.AreEqual('Arial -9', FontOf(FLabel), 'its own font wins');
end;

procedure TDLTV300FontsTest.ControllerWithoutFont;
begin
  Put(FLabel, 'Style.StyleController', 'DataMod.Styles');
  Assert.AreEqual('? the style controller DataMod.Styles was not found', FontOf(FLabel), 'missing');
  FLabel.StyleControllerWhy:= 'the unit is not in the project';
  Assert.AreEqual('? the unit is not in the project', FontOf(FLabel), 'missing, with the reason of the merge');
  FLabel.StyleController:= FForm.AddOther('Styles', 'TcxEditStyleController');
  Assert.AreEqual('Tahoma -13', FontOf(FLabel), 'no font in it');
end;

procedure TDLTV300FontsTest.DefaultController;
begin
  FLabel.DefaultController:= FForm.AddOther('Usual', 'TcxDefaultEditStyleController');
  Assert.AreEqual('Tahoma -13', FontOf(FLabel), 'no font in it');
  PutFont(FLabel.DefaultController, 'Style.Font.', 'Verdana', -19);
  Assert.AreEqual('Verdana -19', FontOf(FLabel), 'default controller');
  Put(FLabel, 'Style.StyleController', 'DataMod.Styles');
  FLabel.StyleController:= FForm.AddOther('Styles', 'TcxEditStyleController');
  Assert.AreEqual('Verdana -19', FontOf(FLabel), 'its own controller has no font');
  PutFont(FLabel.StyleController, 'Style.Font.', 'Segoe UI', -15);
  Assert.AreEqual('Segoe UI -15', FontOf(FLabel), 'its own controller wins');
  PutFont(FLabel, 'Style.Font.', 'Arial', -9);
  Assert.AreEqual('Arial -9', FontOf(FLabel), 'its own font wins');
end;

procedure TDLTV300FontsTest.FormWithoutFont;
begin
  FForm.Root.Props.Clear;
  Assert.AreEqual('Segoe UI -12', FontOf(FLabel), 'Delphi 13');
  Assert.AreEqual('', EffectiveFont(FLabel, PPI, DefaultFormFont(DELPHI_13)).Why, 'nothing assumed');
  var Old: TVisualFontAnswer:= EffectiveFont(FLabel, PPI, DefaultFormFont(DELPHI_5));
  Assert.AreEqual('MS Sans Serif', Old.Font.Name, 'Delphi 5');
  Assert.Contains(Old.Why, 'assumed');
end;

procedure TDLTV300FontsTest.ClassWithoutParentFont;
begin
  var Bar: TVisualObject:= FForm.AddObject(FForm.Root, 'Bar', 'TStatusBar', 'object');
  FForm.Calculate;
  Assert.AreEqual('Segoe UI -12', FontOf(Bar), 'default of the class');
  Put(Bar, 'ParentFont', 'True');
  Assert.AreEqual('Tahoma -13', FontOf(Bar), 'control: switched on');
end;

procedure TDLTV300FontsTest.SizeAndPixelsPerInch;
begin
  Put(FLabel, 'Font.Name', 'Arial');
  Put(FLabel, 'Font.Size', '12');
  Assert.AreEqual(-16, EffectiveFont(FLabel, 96, DefaultFormFont(DELPHI_13)).Font.Height, '96');
  Assert.AreEqual(-20, EffectiveFont(FLabel, 120, DefaultFormFont(DELPHI_13)).Font.Height, '120');
end;

procedure TDLTV300FontsTest.Refusals;
begin
  Assert.AreEqual('placed', WhyNot(FLabel), 'control');
  Put(FLabel, 'Caption', 'LblA');
  Assert.Contains(WhyNot(FLabel), 'place holder');
  Put(FLabel, 'Caption', 'Amount');
  PutFont(FLabel, 'Font.', 'No Such Font 4711', -11);
  Assert.AreEqual('font No Such Font 4711 is not installed on this machine', WhyNot(FLabel));
  PutFont(FLabel, 'Font.', 'Arial', -11);
  Assert.AreEqual('placed', WhyNot(FLabel), 'control: installed');
  var Facts: TVisualClassFacts:= FLabel.Facts;
  Facts.TextPaddingKnown:= False;
  FLabel.Facts:= Facts;
  Assert.Contains(PlaceText(FMeter, FLabel, PPI, DefaultFormFont(DELPHI_13)).Why, 'distance between border and text');
  var Panel: TVisualObject:= FForm.AddObject(FForm.Root, 'PnlA', 'TPanel', 'object');
  Put(Panel, 'Caption', 'Amount');
  Assert.Contains(WhyNot(Panel), 'is not looked at');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300FontsTest);

end.
