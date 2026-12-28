unit DLT.V300FormV1.Model;

/// <summary>The layout model of one form file: rectangles, client areas, what is hidden, pages, growth, and the reasons for "not
/// known" (DRagLint.Visual.Model).</summary>
/// <remarks>Category v300formv1. The class facts come from a table of the tests; no index, no window.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Visual.Model;

type
  /// <summary>One form file read into the model.</summary>
  [TestFixture]
  [Category('v300formv1')]
  TDLV300FormModelTest = class
  strict private
    FForm: TVisualForm;
    procedure Load(const pFixture: string);
    function Obj(const pKey: string): TVisualObject;
    class function Describe(const pForm: TVisualForm): string; static;
  public
    /// <summary>Reads Layout.dfm.</summary>
    [Setup] procedure Setup;
    /// <summary>Frees the form.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The stored rectangle in the parent, and the place on the form with the edges of every parent.</summary>
    /// <param name="pKey">The object.</param>
    /// <param name="pBounds">left,top,right,bottom in the parent.</param>
    /// <param name="pOnForm">The same on the form.</param>
    [Test]
    [TestCase('label', 'TitleLabel|8,6,69,19|8,6,69,19', '|')]
    [TestCase('in a panel, the bevel moves nothing', 'PanelEdit|16,20,137,41|16,44,137,65', '|')]
    [TestCase('in a panel with a 3D edge', 'FramedLabel|10,12,40,25|20,106,50,119', '|')]
    [TestCase('in a panel with a flat edge', 'FlatLabel|10,12,40,25|147,105,177,118', '|')]
    [TestCase('page below the tabs', 'SecondSheet|4,24,196,116|12,174,204,266', '|')]
    [TestCase('on a page', 'SecondEdit|10,10,90,31|22,184,102,205', '|')]
    [TestCase('page of a skinned control', 'SkinSheet|4,24,196,116|428,174,620,266', '|')]
    [TestCase('page of a notebook has no tabs', 'Book[1]|0,0,150,100|8,280,158,380', '|')]
    [TestCase('in a repeated panel', 'RowEdit|6,10,96,31|178,292,268,313', '|')]
    [TestCase('class nobody knows, size stored', 'StrangeBox|400,280,500,340|400,280,500,340', '|')]
    procedure Places(const pKey, pBounds, pOnForm: string);
    /// <summary>The area for the children, and the part of it without bevel, border and padding.</summary>
    /// <param name="pKey">The object; form = the form.</param>
    /// <param name="pClient">The client area.</param>
    /// <param name="pInner">The inner area.</param>
    [Test]
    [TestCase('form', 'form|0,0,640,460|0,0,640,460', '|')]
    [TestCase('panel: border 3, two bevels of 2, padding 4', 'TopPanel|0,0,640,60|11,7,633,53', '|')]
    [TestCase('panel with a 3D edge', 'FramedPanel|0,0,116,46|0,0,116,46', '|')]
    [TestCase('panel with a flat edge', 'FlatPanel|0,0,118,48|0,0,118,48', '|')]
    [TestCase('scroll box, all fits', 'SmallScroll|0,0,96,46|0,0,96,46', '|')]
    [TestCase('page', 'FirstSheet|0,0,192,92|0,0,192,92', '|')]
    [TestCase('repeater: one panel', 'Rows|0,0,200,50|0,0,200,50', '|')]
    procedure Areas(const pKey, pClient, pInner: string);
    /// <summary>What is not known has a reason and stands in the notes; nothing else stands there.</summary>
    [Test] procedure NotKnownHasAReason;
    /// <summary>Hidden objects, all inside them, and what is no control.</summary>
    /// <param name="pKey">The object.</param>
    /// <param name="pShown">The name of the TVisualShown value.</param>
    /// <param name="pWhy">Part of the reason.</param>
    [Test]
    [TestCase('shown', 'PanelEdit|vsShown|', '|')]
    [TestCase('hidden', 'HiddenGroup|vsNotVisible|HiddenGroup has Visible', '|')]
    [TestCase('inside a hidden one', 'HiddenCheck|vsInsideHidden|HiddenGroup has Visible', '|')]
    [TestCase('page without a tab', 'SecretSheet|vsPageNotVisible|SecretSheet has TabVisible', '|')]
    [TestCase('on a page without a tab', 'SecretEdit|vsInsideHidden|SecretSheet has TabVisible', '|')]
    [TestCase('on a page behind another', 'FirstEdit|vsShown|', '|')]
    [TestCase('timer', 'Clock|vsNoControl|TTimer is no control', '|')]
    [TestCase('unknown class without a size', 'StrangePart|vsNoControl|TAcmePart is not known', '|')]
    [TestCase('report designer', 'PaperLabel|vsReport|Paper belongs to a report', '|')]
    procedure Shown(const pKey, pShown, pWhy: string);
    /// <summary>The page of an object and whether the form opens with it.</summary>
    /// <param name="pKey">The object.</param>
    /// <param name="pPage">The key of its page; none = on no page.</param>
    /// <param name="pActive">The name of the TVisualAnswer value.</param>
    [Test]
    [TestCase('on none', 'PanelEdit|none|vaYes', '|')]
    [TestCase('behind', 'FirstEdit|FirstSheet|vaNo', '|')]
    [TestCase('in front', 'SecondEdit|SecondSheet|vaYes', '|')]
    [TestCase('no active page stored', 'LeftEdit|LeftSheet|vaNotKnown', '|')]
    [TestCase('skinned', 'SkinLabel|SkinSheet|vaYes', '|')]
    [TestCase('notebook, behind', 'BookEdit|Book[0]|vaNo', '|')]
    [TestCase('notebook, in front', 'BookMemo|Book[1]|vaYes', '|')]
    procedure Pages(const pKey, pPage, pActive: string);
    /// <summary>What grows with the window, by Align, Anchors, limits and its parents.</summary>
    /// <param name="pKey">The object; form = the form.</param>
    /// <param name="pWide">The name of the TVisualAnswer value for the width.</param>
    /// <param name="pHigh">The same for the height.</param>
    [Test]
    [TestCase('form', 'form|vaYes|vaYes', '|')]
    [TestCase('alTop', 'TopPanel|vaYes|vaNo', '|')]
    [TestCase('tied left and right', 'PanelEdit|vaYes|vaNo', '|')]
    [TestCase('tied right only', 'PanelButton|vaNo|vaNo', '|')]
    [TestCase('not tied', 'FramedPanel|vaNo|vaNo', '|')]
    [TestCase('alClient', 'BodyPanel|vaYes|vaYes', '|')]
    [TestCase('alLeft', 'SidePanel|vaNo|vaYes', '|')]
    [TestCase('alClient with a limit', 'LimitedPanel|vaYes|vaNo', '|')]
    [TestCase('default of the class', 'Status|vaYes|vaNo', '|')]
    [TestCase('page of a fixed control', 'FirstSheet|vaNo|vaNo', '|')]
    [TestCase('unknown class', 'StrangeBox|vaNotKnown|vaNotKnown', '|')]
    procedure Growth(const pKey, pWide, pHigh: string);
    /// <summary>Texts are decoded, numbers and flags take the class default, and a value knows its line.</summary>
    [Test] procedure Values;
    /// <summary>A binary form, with and without the resource header of Delphi 5, gives the same model.</summary>
    [Test] procedure BinaryIsTheSame;
    /// <summary>A form that scrolls stores its outer size: no client area. A dialog does not grow. 120 pixels per inch are read.</summary>
    [Test] procedure ScrollingDialog;
    /// <summary>One file of an inherited form: what the ancestor or the frame gives is not known, with that reason.</summary>
    [Test] procedure HeirAlone;
    /// <summary>A frame: its size is the client area, whether it grows is open, the pixels per inch are assumed.</summary>
    [Test] procedure Frame;
    /// <summary>A data module has no layout and gives no note.</summary>
    [Test] procedure DataModule;
    /// <summary>Without class facts only the stored boxes are left.</summary>
    [Test] procedure WithoutFacts;
    /// <summary>A change of a value counts after Calculate, and notes of the caller stay.</summary>
    [Test] procedure ChangeAndCalculate;
    /// <summary>A missing and a damaged file raise EDfmReadError.</summary>
    [Test] procedure Faults;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Rtti,
  System.SysUtils,
  System.Types,
  DLT.Paths,
  DLT.Temp,
  DLT.V300FormV1.Classes,
  DRagLint.FieldRepo.DfmRead;

const
  AREA = 'V300FormV1';
  FIXTURES = 'tests\dltester\areas\v300formv1\fixtures\';
  LAYOUT = 'Layout.dfm';

function Fixture(const pName: string): string;
begin
  Result:= TDLPaths.Repo(FIXTURES + pName);
end;

function Show(const pRect: TVisualRect): string; overload;
begin
  Result:= if pRect.Known then Format('%d,%d,%d,%d', [pRect.Rect.Left, pRect.Rect.Top, pRect.Rect.Right, pRect.Rect.Bottom])
    else 'not known: ' + pRect.Why;
end;

function Show(pAnswer: TVisualAnswer): string; overload;
begin
  Result:= TRttiEnumerationType.GetName(pAnswer);
end;

procedure TDLV300FormModelTest.Load(const pFixture: string);
begin
  FreeAndNil(FForm);
  FForm:= TVisualForm.Read(Fixture(pFixture), TDLVisualTable.Create);
end;

procedure TDLV300FormModelTest.Setup;
begin
  Load(LAYOUT);
end;

procedure TDLV300FormModelTest.TearDown;
begin
  FreeAndNil(FForm);
end;

function TDLV300FormModelTest.Obj(const pKey: string): TVisualObject;
begin
  Result:= if pKey = 'form' then FForm.Root else FForm.Find(pKey);
  Assert.IsNotNull(Result, 'no object ' + pKey);
end;

class function TDLV300FormModelTest.Describe(const pForm: TVisualForm): string;
begin
  var Lines:= TStringBuilder.Create;
  try
    for var Item in pForm.Objects do
      Lines.AppendLine(string.Join(' | ', [Item.Key, Item.ClsName, Item.Line.ToString, Show(Item.Bounds), Show(Item.Client), Show(Item.Inner),
        Show(Item.OnForm), Item.WhyNotShown, Show(Item.OnActivePage), Show(Item.GrowsWide), Show(Item.GrowsHigh), Item.Text('Caption')]));
    for var Note in pForm.Notes do
      Lines.AppendLine(Note.Obj.Key + ' ' + Note.What + ': ' + Note.Why);
    Result:= Lines.ToString;
  finally
    Lines.Free;
  end;
end;

procedure TDLV300FormModelTest.Places(const pKey, pBounds, pOnForm: string);
begin
  Assert.AreEqual(pBounds, Show(Obj(pKey).Bounds), 'in the parent');
  Assert.AreEqual(pOnForm, Show(Obj(pKey).OnForm), 'on the form');
end;

procedure TDLV300FormModelTest.Areas(const pKey, pClient, pInner: string);
begin
  Assert.AreEqual(pClient, Show(Obj(pKey).Client), 'client');
  Assert.AreEqual(pInner, Show(Obj(pKey).Inner), 'inner');
end;

procedure TDLV300FormModelTest.NotKnownHasAReason;
begin
  var Lines:= '';
  for var Note in FForm.Notes do
    Lines:= Lines + Note.Obj.Key + ' ' + Note.What + ': ' + Note.Why + sLineBreak;
  Assert.AreEqual(
    'FullScroll Client: scroll bars take room in FullScroll' + sLineBreak +
    'HiddenGroup Inner: the caption line of a group box depends on its font' + sLineBreak +

    'SkinLabel Bounds: the form file stores no Width: with AutoSize the text gives it' + sLineBreak +
    'StrangeBox Client: the class TAcmeBox is not known' + sLineBreak, Lines);
  Assert.AreEqual('12', Obj('SkinLabel').Left.Value.ToString, 'the place of a label without a size is still known');
  Assert.AreEqual('24,4,196,116', Show(Obj('LeftSheet').Bounds), 'tabs at a side take a line of Tahoma 8, 13, and 7, and stand 4 before the page');
  Assert.AreEqual('250,164,330,185', Show(Obj('LeftEdit').OnForm));
  Assert.AreEqual('10,10,90,31', Show(Obj('LeftEdit').Bounds), 'but its place on the page is known');
end;

procedure TDLV300FormModelTest.Shown(const pKey, pShown, pWhy: string);
begin
  Assert.AreEqual(pShown, TRttiEnumerationType.GetName(Obj(pKey).Shown));
  if pWhy <> '' then
    Assert.Contains(Obj(pKey).WhyNotShown, pWhy);
  Assert.AreEqual(pWhy = '', Obj(pKey).WhyNotShown = '', 'a reason exactly when it is not shown');
end;

procedure TDLV300FormModelTest.Pages(const pKey, pPage, pActive: string);
begin
  var Page:= Obj(pKey).Page;
  Assert.AreEqual(pPage, if Page = nil then 'none' else Page.Key);
  Assert.AreEqual(pActive, Show(Obj(pKey).OnActivePage));
end;

procedure TDLV300FormModelTest.Growth(const pKey, pWide, pHigh: string);
begin
  Assert.AreEqual(pWide, Show(Obj(pKey).GrowsWide), 'wide');
  Assert.AreEqual(pHigh, Show(Obj(pKey).GrowsHigh), 'high');
end;

procedure TDLV300FormModelTest.Values;
begin
  Assert.AreEqual('It''s a title', Obj('TitleLabel').Text('caption'), 'a decoded text, any case of the name');
  Assert.AreEqual('vaYes', Show(Obj('TitleLabel').Flag('AutoSize')), 'the default of the class');
  Assert.IsFalse(Obj('TitleLabel').Has('AutoSize'), 'the file does not write it');
  Assert.AreEqual('vaNotKnown', Show(Obj('TitleLabel').Flag('WordWrap')), 'neither written nor in the table');
  Assert.IsTrue(Obj('TopPanel').Number('BevelWidth').Origin = voStored);
  Assert.IsTrue(Obj('BodyPanel').Number('BevelWidth').Origin = voDefault);
  Assert.IsFalse(Obj('TopPanel').Number('Align').Known, 'alTop is no number');
  var Prop: TVisualProp;
  Assert.IsTrue(Obj('PanelEdit').Find('Anchors', Prop));
  Assert.AreEqual(37, Prop.Line);
  Assert.AreEqual(Fixture(LAYOUT), Prop.Path);
  Assert.AreEqual(32, Obj('PanelEdit').Line);
  Assert.AreEqual('voDefault 96', TRttiEnumerationType.GetName(FForm.PixelsPerInch.Origin) + ' ' + FForm.PixelsPerInch.Value.ToString);
  Assert.IsTrue(Obj('SecondEdit').IsInside(Obj('Tabs')));
  Assert.IsFalse(Obj('Tabs').IsInside(Obj('Tabs')));
end;

procedure TDLV300FormModelTest.BinaryIsTheSame;
begin
  var Expected:= Describe(FForm);
  Assert.Contains(Expected, 'PanelEdit | TEdit | 32 | 16,20,137,41');
  var Dir:= TDLTemp.NewTestDir(AREA, 'binary');
  for var WithHeader:= False to True do
  begin
    var Path:= TPath.Combine(Dir, if WithHeader then 'Old.dfm' else 'Bare.dfm');
    var Source:= TFileStream.Create(Fixture(LAYOUT), fmOpenRead or fmShareDenyWrite);
    try
      var Target:= TFileStream.Create(Path, fmCreate);
      try
        if WithHeader then
          ObjectTextToResource(Source, Target)
        else
          ObjectTextToBinary(Source, Target);
      finally
        Target.Free;
      end;
    finally
      Source.Free;
    end;
    var Form:= TVisualForm.Read(Path, TDLVisualTable.Create);
    try
      Assert.AreEqual(Expected, Describe(Form), Path);
    finally
      Form.Free;
    end;
  end;
end;

procedure TDLV300FormModelTest.ScrollingDialog;
begin
  Load('Scrolling.dfm');
  Assert.IsTrue(FForm.RootKind = rkForm);
  Assert.AreEqual(120, FForm.PixelsPerInch.Value);
  Assert.IsTrue(FForm.Root.Scrolls);
  Assert.AreEqual('0,0,300,200', Show(FForm.Root.Bounds));
  Assert.Contains(FForm.Root.Client.Why, 'depends on Windows');
  Assert.AreEqual('vaNo', Show(Obj('Wide').GrowsWide), 'a dialog has no edge to pull');
  Assert.AreEqual('0,0,280,20', Show(Obj('Wide').OnForm), 'places on the form need no client area');
  Load(LAYOUT);
  Assert.IsFalse(FForm.Root.Scrolls, 'a form with ClientWidth does not scroll');
end;

procedure TDLV300FormModelTest.HeirAlone;
begin
  Load('Heir.dfm');
  Assert.IsTrue(FForm.RootKind = rkNotKnown);
  Assert.Contains(Obj('BasePanel').Bounds.Why, 'ancestor form');
  Assert.AreEqual(200, Obj('BasePanel').Width.Value, 'what the heir writes is known');
  Assert.AreEqual('', Obj('BasePanel').Align, 'Align of the ancestor may be anything');
  Assert.AreEqual('4,4,54,25', Show(Obj('OwnEdit').Bounds));
  Assert.IsFalse(Obj('OwnEdit').OnForm.Known);
  Assert.Contains(Obj('PartFrame').Bounds.Why, 'file of the frame');
  Assert.IsNotNull(FForm.Find('PartFrame.PartLabel'), 'the parts of a frame carry its name');
  Assert.AreEqual('vaNotKnown', Show(FForm.Root.GrowsWide));
  Assert.IsTrue(FForm.PixelsPerInch.Origin = voAssumed);
end;

procedure TDLV300FormModelTest.Frame;
begin
  Load('Part.dfm');
  Assert.IsTrue(FForm.RootKind = rkFrame);
  Assert.AreEqual('0,0,160,40', Show(FForm.Root.Client));
  Assert.AreEqual('vaNotKnown', Show(FForm.Root.GrowsWide));
  Assert.IsTrue(FForm.PixelsPerInch.Origin = voAssumed);
  Assert.AreNotEqual('', FForm.PixelsPerInch.Why);
end;

procedure TDLV300FormModelTest.DataModule;
begin
  Load('Module.dfm');
  Assert.IsTrue(FForm.RootKind = rkDataModule);
  Assert.IsTrue(FForm.Root.Shown = vsNoControl);
  Assert.IsTrue(Obj('Ticks').Shown = vsNoControl);
  Assert.AreEqual<Integer>(0, FForm.Notes.Count);
end;

procedure TDLV300FormModelTest.WithoutFacts;
begin
  FreeAndNil(FForm);
  FForm:= TVisualForm.Read(Fixture(LAYOUT), nil);
  Assert.AreEqual('8,6,69,19', Show(Obj('TitleLabel').OnForm));
  Assert.AreEqual('0,0,640,460', Show(FForm.Root.Client), 'the form itself needs no facts');
  Assert.Contains(Obj('TopPanel').Client.Why, 'TPanel is not known');
  Assert.IsFalse(Obj('PanelEdit').OnForm.Known, 'the edge of an unknown parent is not known');
  Assert.IsTrue(Obj('Clock').Shown = vsNoControl, 'no size, so no box');
end;

procedure TDLV300FormModelTest.ChangeAndCalculate;
begin
  var Notes:= FForm.Notes.Count;
  FForm.AddNote(Obj('Tabs'), 'Frame', 'kept');
  var Prop: TVisualProp;
  Assert.IsTrue(Obj('Tabs').Find('Width', Prop));
  Prop.Text:= '300';
  Obj('Tabs').SetProp(Prop);
  Assert.AreEqual('4,24,196,116', Show(Obj('FirstSheet').Bounds), 'before');
  FForm.Calculate;
  Assert.AreEqual('4,24,296,116', Show(Obj('FirstSheet').Bounds), 'after');
  Assert.AreEqual<Integer>(Notes + 1, FForm.Notes.Count, 'each note once, the own one kept');
end;

procedure TDLV300FormModelTest.Faults;
begin
  Assert.WillRaise(
    procedure
    begin
      TVisualForm.Read(Fixture('NotThere.dfm'), nil).Free;
    end, EDfmReadError);
  var Path:= TPath.Combine(TDLTemp.NewTestDir(AREA, 'faults'), 'Cut.dfm');
  TFile.WriteAllBytes(Path, TEncoding.ANSI.GetBytes('TPF0'#8'TCutForm'#7'CutForm'#4'Left'#2));
  Assert.WillRaise(
    procedure
    begin
      TVisualForm.Read(Path, nil).Free;
    end, EDfmReadError);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300FormModelTest);

end.
