unit DLT.V300FormV1.Merge;

/// <summary>The layout of a form with its ancestor forms, frames and style controllers (DRagLint.Visual.Merge).</summary>
/// <remarks>Category v300formv1. Fixtures: fixtures\merge. ChildForm inherits from MiddleForm, which has no form file, and that from
/// BaseForm; PartFrame carries InnerFrame.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Report.FormTree,
  DRagLint.Visual.Merge,
  DRagLint.Visual.Model;

type
  /// <summary>Forms of a small project.</summary>
  [TestFixture]
  [Category('v300formv1')]
  TDLV300FormMergeTest = class
  strict private
    FTree: TFormTree;
    FMerge: TVisualMerge;
    FForm: TVisualForm;
    procedure Load(const pUnit: string);
    function Obj(const pKey: string): TVisualObject;
    function Notes: string;
  public
    /// <summary>Reads all files of the folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Frees them.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The rectangle in the parent and on the form of ChildForm.</summary>
    /// <param name="pKey">The object; form = the form.</param>
    /// <param name="pBounds">left,top,right,bottom in the parent.</param>
    /// <param name="pOnForm">The same on the form.</param>
    [Test]
    [TestCase('the form: one side from the heir, one from the ancestor', 'form|0,0,400,200|0,0,400,200', '|')]
    [TestCase('not mentioned by the heir', 'BasePanel.none|8,8,83,33|8,8,83,33', '|')]
    [TestCase('moved by the heir', 'MovedButton|200,8,275,33|200,8,275,33', '|')]
    [TestCase('added by the heir', 'NewEdit|300,8,360,29|300,8,360,29', '|')]
    [TestCase('frame of the ancestor, moved', 'BasePart|10,70,170,130|10,70,170,130', '|')]
    [TestCase('in it, moved', 'BasePart.PartLabel|20,4,50,17|30,74,60,87', '|')]
    [TestCase('frame in it, one value of the heir', 'BasePart.PartInner.InnerEdit|2,3,35,24|52,93,85,114', '|')]
    [TestCase('second use of the frame, size from its file', 'SecondPart|200,70,360,130|200,70,360,130', '|')]
    [TestCase('in it, not changed by the first', 'SecondPart.PartLabel|4,4,34,17|204,74,234,87', '|')]
    [TestCase('frame in it', 'SecondPart.PartInner.InnerEdit|2,3,52,24|242,93,292,114', '|')]
    procedure Places(const pKey, pBounds, pOnForm: string);
    /// <summary>DesignSize is the client area of a page, also of the other pages of its control, and of a control whose frame is not known. A known
    /// frame wins over it. An heir that gives another size makes it stale.</summary>
    /// <param name="pUnit">The form.</param>
    /// <param name="pKey">The object.</param>
    /// <param name="pBounds">left,top,right,bottom in the parent.</param>
    /// <param name="pClient">The client area.</param>
    [Test]
    [TestCase('panel with a known frame: calculated', 'AreaUnit|Boxed|0,0,100,50|0,0,100,50', '|')]
    [TestCase('panel with a frame of its own', 'AreaUnit|Bevelled|200,0,300,50|0,0,96,46', '|')]
    [TestCase('a list of one number is no size', 'AreaUnit|Broken|100,0,200,50|not known: BevelKind of Broken takes room', '|')]
    [TestCase('page', 'AreaUnit|OwnSheet|4,27,196,116|0,0,192,89', '|')]
    [TestCase('another page of the control', 'AreaUnit|OtherSheet|4,27,196,116|0,0,192,89', '|')]
    [TestCase('buttons for tabs, no row in the table', 'AreaUnit|FlatSheet|4,6,196,116|0,0,192,110', '|')]
    [TestCase('tabs at the bottom', 'AreaUnit|LowSheet|4,4,196,93|0,0,192,89', '|')]
    [TestCase('panel resized by the heir', 'AreaHeirUnit|Bevelled|200,0,320,50|not known: BevelKind of Bevelled takes room', '|')]
    [TestCase('page control resized by the heir', 'AreaHeirUnit|OwnSheet|4,24,176,116|0,0,172,92', '|')]
    [TestCase('not mentioned by the heir', 'AreaHeirUnit|FlatSheet|4,6,196,116|0,0,192,110', '|')]
    procedure StoredAreas(const pUnit, pKey, pBounds, pClient: string);
    /// <summary>Tabs at a side: the page has the size that a line of the font leaves for it, whatever the file stores.</summary>
    [Test] procedure SideTabsTakeALineOfTheFont;
    /// <summary>Values of the ancestor count: Align, BorderStyle, a caption; Visible of the heir too.</summary>
    [Test] procedure ValuesOfAll;
    /// <summary>A value names the file and line it is written in; an object the asked form when that mentions it.</summary>
    [Test] procedure WhereItIsWritten;
    /// <summary>An object the ancestor no longer has: a note and no size.</summary>
    [Test] procedure GoneFromTheAncestor;
    /// <summary>An ancestor outside the files: a note, its values are not known.</summary>
    [Test] procedure AncestorNotThere;
    /// <summary>An ancestor saved at 96 pixels per inch does not give numbers to a form saved at 120.</summary>
    [Test] procedure OtherPixelsPerInch;
    /// <summary>Style controllers in the form and in a data module, and the reasons when one is not found.</summary>
    [Test] procedure Controllers;
    /// <summary>A form that needs no other file is the same as read alone.</summary>
    [Test] procedure SameAsAlone;
    /// <summary>A form that is not among the files raises EDfmReadError.</summary>
    [Test] procedure Faults;
    /// <summary>A frame that lies on itself ends with a note.</summary>
    [Test] procedure FrameOnItself;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Paths,
  DLT.Temp,
  DLT.V300FormV1.Classes,
  DRagLint.FieldRepo.DfmRead;

const
  AREA = 'V300FormV1';
  FOLDER = 'tests\dltester\areas\v300formv1\fixtures\merge';

function Show(const pRect: TVisualRect): string;
begin
  Result:= if pRect.Known then Format('%d,%d,%d,%d', [pRect.Rect.Left, pRect.Rect.Top, pRect.Rect.Right, pRect.Rect.Bottom])
    else 'not known: ' + pRect.Why;
end;

procedure TDLV300FormMergeTest.Setup;
begin
  FTree:= TFormTree.Create(TDirectory.GetFiles(TDLPaths.Repo(FOLDER)));
  FMerge:= TVisualMerge.Create(FTree, TDLVisualTable.Create);
end;

procedure TDLV300FormMergeTest.TearDown;
begin
  FreeAndNil(FForm);
  FreeAndNil(FMerge);
  FreeAndNil(FTree);
end;

procedure TDLV300FormMergeTest.Load(const pUnit: string);
begin
  FreeAndNil(FForm);
  FForm:= FMerge.Read(TPath.Combine(TDLPaths.Repo(FOLDER), pUnit + '.dfm'));
end;

function TDLV300FormMergeTest.Obj(const pKey: string): TVisualObject;
begin
  Result:= if pKey = 'form' then FForm.Root else FForm.Find(pKey);
  Assert.IsNotNull(Result, 'no object ' + pKey);
end;

function TDLV300FormMergeTest.Notes: string;
begin
  Result:= '';
  for var Note in FForm.Notes do
    Result:= Result + Note.Obj.Key + ' ' + Note.What + ': ' + Note.Why + sLineBreak;
end;

procedure TDLV300FormMergeTest.Places(const pKey, pBounds, pOnForm: string);
begin
  Load('ChildUnit');
  var Key:= if pKey = 'BasePanel.none' then 'BaseButton' else pKey;
  Assert.AreEqual(pBounds, Show(Obj(Key).Bounds), 'in the parent');
  Assert.AreEqual(pOnForm, Show(Obj(Key).OnForm), 'on the form');
end;

procedure TDLV300FormMergeTest.StoredAreas(const pUnit, pKey, pBounds, pClient: string);
begin
  Load(pUnit);
  Assert.AreEqual(pBounds, Show(Obj(pKey).Bounds), 'in the parent');
  Assert.AreEqual(pClient, Show(Obj(pKey).Client), 'client area');
end;

procedure TDLV300FormMergeTest.SideTabsTakeALineOfTheFont;
begin
  Load('AreaUnit');
  Assert.AreEqual('24,4,196,116', Show(Obj('SideSheet').Bounds), 'as a page control with Tahoma 8 gives it, measured in a program; the 170 x 112 of the file are not used');
end;

procedure TDLV300FormMergeTest.ValuesOfAll;
begin
  Load('ChildUnit');
  Assert.AreEqual('ChildForm TChildForm Child', string.Join(' ', [FForm.Root.ObjName, FForm.Root.ClsName, FForm.Root.Text('Caption')]));
  Assert.AreEqual('Tahoma', FForm.Root.Text('Font.Name'), 'from the ancestor, over a form class without a file');
  Assert.AreEqual('alTop', Obj('BasePanel').Align);
  Assert.IsTrue(Obj('BasePanel').GrowsWide = vaNo, 'the dialog style of the ancestor holds the width');
  Assert.IsTrue(Obj('MovedButton').Shown = vsNotVisible);
  Assert.AreEqual('Part', Obj('BasePart.PartLabel').Text('Caption'));
  Assert.AreEqual('Second', Obj('SecondPart.PartLabel').Text('Caption'));
  Assert.IsFalse(FForm.Root.Incomplete);
  Assert.IsFalse(Obj('BasePanel').Incomplete);
  Assert.IsTrue(FForm.PixelsPerInch.Origin = voStored);
  Assert.AreEqual<Integer>(3, Obj('BasePanel').Children.Count);
  Assert.IsTrue(Obj('BasePanel').Children.Last = Obj('NewEdit'), 'a new object comes last');
end;

procedure TDLV300FormMergeTest.WhereItIsWritten;
begin
  Load('ChildUnit');
  var Prop: TVisualProp;
  Assert.IsTrue(Obj('MovedButton').Find('Left', Prop));
  Assert.AreEqual('ChildUnit.dfm 8', ExtractFileName(Prop.Path) + ' ' + Prop.Line.ToString);
  Assert.IsTrue(Obj('MovedButton').Find('Width', Prop));
  Assert.AreEqual('BaseUnit.dfm 29', ExtractFileName(Prop.Path) + ' ' + Prop.Line.ToString);
  Assert.AreEqual('ChildUnit.dfm 7', ExtractFileName(Obj('MovedButton').Path) + ' ' + Obj('MovedButton').Line.ToString);
  Assert.AreEqual('BaseUnit.dfm 18', ExtractFileName(Obj('BaseButton').Path) + ' ' + Obj('BaseButton').Line.ToString);
  Assert.AreEqual('ChildUnit.dfm 33', ExtractFileName(Obj('SecondPart').Path) + ' ' + Obj('SecondPart').Line.ToString);
  Assert.AreEqual('PartUnit.dfm 14', ExtractFileName(Obj('SecondPart.PartInner').Path) + ' ' + Obj('SecondPart.PartInner').Line.ToString);
end;

procedure TDLV300FormMergeTest.GoneFromTheAncestor;
begin
  Load('ChildUnit');
  Assert.AreEqual('GoneButton Ancestor: GoneButton is no longer in the ancestor form or frame' + sLineBreak +
    'GoneButton Bounds: Top comes from the ancestor form, which was not read' + sLineBreak, Notes);
end;

procedure TDLV300FormMergeTest.AncestorNotThere;
begin
  Load('OrphanUnit');
  Assert.Contains(Notes, ' Ancestor: the ancestor form of TOrphanForm is not among the files');
  Assert.IsTrue(FForm.Root.Incomplete);
  Assert.IsFalse(Obj('FarPanel').Bounds.Known);
  Assert.AreEqual(200, Obj('FarPanel').Width.Value);
  Assert.DoesNotContain(Notes, 'no longer', 'one reason is enough');
end;

procedure TDLV300FormMergeTest.OtherPixelsPerInch;
begin
  Load('DenseUnit');
  Assert.Contains(Notes, 'BaseUnit.dfm was saved at 96 pixels per inch, this form at 120');
  Assert.IsFalse(Obj('BasePanel').Bounds.Known);
  Assert.IsNull(FForm.Find('BaseButton'));
end;

procedure TDLV300FormMergeTest.Controllers;
begin
  Load('StyledUnit');
  Assert.AreEqual('Verdana', Obj('FarLabel').StyleController.Text('Style.Font.Name'));
  Assert.AreEqual(-16, Obj('FarLabel').StyleController.Number('Style.Font.Height').Value);
  Assert.IsTrue(Obj('FarLabel').StyleController = Obj('SecondFarLabel').StyleController, 'one copy');
  Assert.AreEqual('StyleUnit.dfm', ExtractFileName(Obj('FarLabel').StyleController.Path));
  Assert.IsTrue(Obj('NearLabel').StyleController = Obj('OwnStyle'));
  Assert.IsNull(Obj('PlainLabel').StyleController);
  Assert.AreEqual('', Obj('PlainLabel').StyleControllerWhy, 'none is named, so none is missing');
  Assert.IsNull(Obj('LostLabel').StyleController);
  Assert.AreEqual('the style controller StyleMod.NoStyle is not in StyleUnit.dfm', Obj('LostLabel').StyleControllerWhy);
  Assert.AreEqual('the style controller NoMod.BigStyle: no form NoMod among the files', Obj('StrayLabel').StyleControllerWhy);
  Assert.AreEqual('the style controller TwinMod.Any: 2 forms have the name TwinMod', Obj('TwinLabel').StyleControllerWhy);
  Assert.Contains(Notes, 'TwinLabel StyleController: ');
  Load('TwinUserUnit');
  Assert.AreEqual('TwinBUnit.dfm', ExtractFileName(Obj('TwinLabel').StyleController.Path), 'of two modules of one name the one the unit uses');
end;

procedure TDLV300FormMergeTest.SameAsAlone;
begin
  Load('InnerUnit');
  var Alone:= TVisualForm.Read(TPath.Combine(TDLPaths.Repo(FOLDER), 'InnerUnit.dfm'), TDLVisualTable.Create);
  try
    Assert.AreEqual<Integer>(Alone.Objects.Count, FForm.Objects.Count);
    for var I:= 0 to Alone.Objects.Count - 1 do
      Assert.AreEqual(Alone.Objects[I].Key + Alone.Objects[I].Line.ToString + Show(Alone.Objects[I].OnForm),
        FForm.Objects[I].Key + FForm.Objects[I].Line.ToString + Show(FForm.Objects[I].OnForm));
    Assert.AreEqual('2,3,52,24', Show(FForm.Objects[1].OnForm));
  finally
    Alone.Free;
  end;
end;

procedure TDLV300FormMergeTest.Faults;
begin
  Assert.WillRaise(
    procedure
    begin
      Load('NotThere');
    end, EDfmReadError);
end;

procedure TDLV300FormMergeTest.FrameOnItself;
begin
  var Dir:= TDLTemp.NewTestDir(AREA, 'itself');
  var Form:= TPath.Combine(Dir, 'LoopUnit.dfm');
  var Code:= TPath.Combine(Dir, 'LoopUnit.pas');
  TFile.WriteAllText(Code, 'unit LoopUnit; interface uses Vcl.Forms; type TLoop = class(TFrame) end; implementation end.');
  TFile.WriteAllText(Form, 'object Loop: TLoop'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  inline Again: TLoop'#13#10'    Left = 1'#13#10 +
    '    Top = 1'#13#10'  end'#13#10'end'#13#10);
  var Tree:= TFormTree.Create([Code, Form]);
  try
    var Merge:= TVisualMerge.Create(Tree, nil);
    try
      FForm:= Merge.Read(Form);
      Assert.Contains(Notes, 'LoopUnit.dfm contains itself');
    finally
      Merge.Free;
    end;
  finally
    Tree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300FormMergeTest);

end.
