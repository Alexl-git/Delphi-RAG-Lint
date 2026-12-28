unit DLT.V311forms.Layout;

/// <summary>The numbers of the layout model are those of the real controls: the page under its tabs, and what the VCL docks again when an heir or the
/// form around a frame gives another size.</summary>
/// <remarks>The page controls are made and compared here, on a desktop nobody sees. The places in the inherited forms and frames were read from
/// a running program made of the same form files (Delphi 13, Windows 11). Category v311forms.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Visual.Model;

type
  /// <summary>Page controls and docking.</summary>
  [TestFixture]
  [Category('v311forms')]
  TDLTV311LayoutTest = class
  strict private
    FWork: string;
    function MergedForm(const pFile: string): TVisualForm;
    procedure Places(const pFile, pBefore, pExpected: string);
  public
    /// <summary>Makes the work folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The page of each page control has the place the VCL gives it: four fonts and five sizes, the tabs at each side, buttons, a given height,
    /// pictures, no visible tab.</summary>
    [Test] procedure PagesAsTheVcl;
    /// <summary>Tabs that can stand in several rows are not known, and the reason says so.</summary>
    [Test] procedure SeveralRowsAreNotKnown;
    /// <summary>An heir with another client size: the docked panels follow, with what is anchored in them; a control anchored in the form itself
    /// stays, and so does a control the heir places.</summary>
    [Test] procedure HeirOfAnotherSize;
    /// <summary>A frame that is larger or smaller on the form than in its file: the same.</summary>
    [Test] procedure FrameOfAnotherSize;
    /// <summary>The page of a page control that fills a larger heir.</summary>
    [Test] procedure PageOfAnHeir;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  System.Types,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.Forms,
  DLT.OwnStation,
  DLT.Paths,
  DLT.V300FormV1.Classes,
  DLT.WorkDir,
  DRagLint.Report.FormTree,
  DRagLint.Visual.Merge,
  DRagLint.Visual.TextPlace;

const
  AREA = 'v311forms';
  TESTS = 'DLT.V311forms.Layout.TDLTV311LayoutTest.';
  FIXTURES = 'tests\dltester\areas\v311forms\fixtures\';

type
  { One page control: its lines, those of the first page, those of the image list, and the second page }
  TPageCase = record
    Pages, First, Images: string;
    Second: Boolean;
  end;

const
  CASES: array[0..15] of TPageCase = (
    (Pages: ''; First: ''; Images: ''; Second: True),
    (Pages: 'TabPosition = tpBottom'; First: ''; Images: ''; Second: True),
    (Pages: 'MultiLine = True'#10'TabPosition = tpLeft'; First: ''; Images: ''; Second: False),
    (Pages: 'MultiLine = True'#10'TabPosition = tpRight'; First: ''; Images: ''; Second: False),
    (Pages: 'MultiLine = True'; First: ''; Images: ''; Second: False),
    (Pages: 'Style = tsButtons'; First: ''; Images: ''; Second: True),
    (Pages: 'Style = tsFlatButtons'#10'TabHeight = 30'; First: ''; Images: ''; Second: True),
    (Pages: 'TabHeight = 16'; First: ''; Images: ''; Second: True),
    (Pages: 'TabHeight = 25'#10'TabPosition = tpBottom'; First: ''; Images: ''; Second: True),
    (Pages: 'Images = Images'; First: ''; Images: ''; Second: True),
    (Pages: 'Images = Images'; First: ''; Images: 'Height = 24'#10'Width = 24'; Second: True),
    (Pages: ''; First: 'TabVisible = False'; Images: ''; Second: False),
    (Pages: 'TabPosition = tpBottom'; First: 'TabVisible = False'; Images: ''; Second: False),
    (Pages: ''; First: 'BorderWidth = 6'; Images: ''; Second: True),
    (Pages: 'Font.Height = -19'#10'Font.Name = ''Tahoma'''#10'ParentFont = False'; First: ''; Images: ''; Second: True),
    (Pages: 'RaggedRight = True'; First: ''; Images: ''; Second: True));
  FONTS: array[0..3] of string = ('Tahoma', 'Segoe UI', 'MS Sans Serif', 'Verdana');
  HEIGHTS: array[0..4] of Integer = (-11, -12, -16, -19, -32);

function Lines(const pText, pIndent: string): string;
begin
  Result:= '';
  for var Line in pText.Split([#10], TStringSplitOptions.ExcludeEmpty) do
    Result:= Result + pIndent + Line + #13#10;
end;

function PageForm(const pCase: TPageCase; const pFont: string; pHeight: Integer): string;
begin
  Result:= 'object Host: TForm'#13#10 + Lines(Format('Left = 0'#10'Top = 0'#10'ClientHeight = 300'#10'ClientWidth = 400'#10'Font.Height = %d'#10'Font.Name = ''%s'''#10'PixelsPerInch = 96', [pHeight, pFont]), '  ') +
    '  object Images: TImageList'#13#10 + Lines(pCase.Images, '    ') + '  end'#13#10'  object Pages: TPageControl'#13#10 +
    Lines('Left = 0'#10'Top = 0'#10'Width = 400'#10'Height = 300'#10'ActivePage = First'#10 + pCase.Pages, '    ') +
    '    object First: TTabSheet'#13#10 + Lines('Caption = ''First'''#10 + pCase.First, '      ') + '    end'#13#10 +
    (if pCase.Second then '    object Second: TTabSheet'#13#10'      Caption = ''Second'''#13#10'    end'#13#10 else '') + '  end'#13#10'end'#13#10;
end;

{ The page as the VCL places it. }
function LivePage(const pText: string): TRect;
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
    Result:= Pages.Pages[0].BoundsRect;
  finally
    Host.Free;
    Binary.Free;
    Source.Free;
  end;
end;

procedure TDLTV311LayoutTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA + 'layout');
end;

procedure TDLTV311LayoutTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function PlaceText(const pRect: TRect): string;
begin
  Result:= Format('%d,%d,%d,%d', [pRect.Left, pRect.Top, pRect.Right, pRect.Bottom]);
end;

{ No side differs by more than 4 pixels. }
function IsNear(const pOne, pOther: TRect): Boolean;
const
  NEAR_BY = 4;
begin
  Result:= (Abs(pOne.Left - pOther.Left) <= NEAR_BY) and (Abs(pOne.Right - pOther.Right) <= NEAR_BY) and
    (pOne.Top = pOther.Top) and (pOne.Bottom = pOther.Bottom);
end;

procedure TDLTV311LayoutTest.PagesAsTheVcl;
begin
  if TDLOwnStation.Delegated(TESTS + 'PagesAsTheVcl') then
    Exit;
  var Wrong:= '';
  var Compared:= 0;
  var Path:= TPath.Combine(FWork, 'uPage.dfm');
  for var Font in FONTS do
    for var Height in HEIGHTS do
      for var Item in CASES do
      begin
        var Text:= PageForm(Item, Font, Height);
        TFile.WriteAllText(Path, Text, TEncoding.ASCII);
        var Form:= TVisualForm.Read(Path, TDLVisualTable.Create);
        try
          var Page:= Form.Find('First');
          var Live:= PlaceText(LivePage(Text));
          var Model:= if Page.Bounds.Known then PlaceText(Page.Bounds.Rect) else Page.Bounds.Why;
          Inc(Compared);
          { a tab at a side is drawn with turned letters, whose line has another height: that one is only assumed }
          var AtSide:= Item.Pages.Contains('tpLeft') or Item.Pages.Contains('tpRight');
          if AtSide and Page.Bounds.Known and (Page.Height.Origin = voAssumed) and IsNear(Page.Bounds.Rect, LivePage(Text)) then
            Continue;
          if (Live <> Model) or (Page.Height.Origin = voAssumed) then
            Wrong:= Wrong + Format('%s %d [%s|%s|%s]: %s, the VCL %s'#10, [Font, Height, Item.Pages.Replace(#10, ' '), Item.First, Item.Images, Model, Live]);
        finally
          Form.Free;
        end;
      end;
  Assert.AreEqual('', Wrong);
  Assert.AreEqual(320, Compared, 'page controls');
end;

procedure TDLTV311LayoutTest.SeveralRowsAreNotKnown;
const
  ROWS: TPageCase = (Pages: 'MultiLine = True'; First: ''; Images: ''; Second: True);
begin
  var Path:= TPath.Combine(FWork, 'uRows.dfm');
  TFile.WriteAllText(Path, PageForm(ROWS, 'Tahoma', -11), TEncoding.ASCII);
  var Form:= TVisualForm.Read(Path, TDLVisualTable.Create);
  try
    Assert.IsFalse(Form.Find('First').Bounds.Known);
    Assert.Contains(Form.Find('First').Bounds.Why, 'more than one row');
  finally
    Form.Free;
  end;
end;

{ ---------- the font of a DevExpress control ---------- }

{ The numbers are those of the real controls of DevExpress for Delphi 13: TcxLabel, TcxCheckBox and TcxTextEdit answer the same. }
procedure TDLTV311LayoutTest.FontOfADevExpressControl(const pCase, pLines, pFont: string; pHeight, pParent: Integer);
const
  DELPHI_13 = 37;
begin
  var Path:= TPath.Combine(FWork, 'uFont.dfm');
  TFile.WriteAllText(Path, 'object Host: TForm'#13#10 + Lines(Format('ClientHeight = 300'#10'ClientWidth = 400'#10'Font.Height = %d'#10'Font.Name = ''Tahoma'''#10'PixelsPerInch = 96', [pParent]), '  ') +
    '  object WithFont: TcxEditStyleController'#13#10 + Lines('Style.Font.Height = -19'#10'Style.Font.Name = ''Verdana''', '    ') + '  end'#13#10 +
    '  object NoFont: TcxEditStyleController'#13#10'  end'#13#10 +
    '  object Def: TcxDefaultEditStyleController'#13#10 + Lines('Style.Font.Height = -16'#10'Style.Font.Name = ''Arial''', '    ') + '  end'#13#10 +
    '  object Shown: TcxLabel'#13#10 + Lines(pLines.Replace(';', #10), '    ') + '  end'#13#10'end'#13#10, TEncoding.ASCII);
  var Tree:= TFormTree.Create([Path]);
  var Merge:= TVisualMerge.Create(Tree, TDLVisualTable.Create);
  var Form:= Merge.Read(Path);
  try
    var Shown:= Form.Find('Shown');
    if pCase.StartsWith('default') then
      Shown.DefaultController:= Form.Find('Def');
    var Font:= EffectiveFont(Shown, 96, DefaultFormFont(DELPHI_13));
    Assert.AreEqual(pFont, Font.Font.Name);
    Assert.AreEqual(pHeight, Font.Font.Height);
  finally
    Form.Free;
    Merge.Free;
    Tree.Free;
  end;
end;

{ ---------- docking ---------- }
>>>><<<<
    [Test] procedure PageOfAnHeir;
  end;
====
    [Test] procedure PageOfAnHeir;
    /// <summary>Which font a DevExpress control takes: its own, else that of its style controller, else that of the default one, else that of the parent.</summary>
    /// <param name="pCase">The case; 'default' at the start: the program has a TcxDefaultEditStyleController with Arial.</param>
    /// <param name="pLines">What the control stores, ';' between the lines.</param>
    /// <param name="pFont">The font the real control had.</param>
    /// <param name="pHeight">Its height.</param>
    /// <param name="pParent">The font height of the form, Tahoma.</param>
    [TestCase('Parent', 'plain|TabOrder = 0|Tahoma|-16|-16', '|')]
    [TestCase('Own', 'own|ParentFont = False;Style.Font.Height = -24;Style.Font.Name = ''Courier New''|Courier New|-24|-16', '|')]
    [TestCase('OwnAndController', 'own|ParentFont = False;Style.Font.Height = -24;Style.Font.Name = ''Courier New'';Style.StyleController = WithFont|Courier New|-24|-16', '|')]
    [TestCase('Controller', 'controller|Style.StyleController = WithFont|Verdana|-19|-16', '|')]
    [TestCase('ControllerWithoutFont', 'controller|Style.StyleController = NoFont|Tahoma|-16|-16', '|')]
    [TestCase('Default', 'default|TabOrder = 0|Arial|-16|-11', '|')]
    [TestCase('DefaultAndOwn', 'default|ParentFont = False;Style.Font.Height = -24;Style.Font.Name = ''Courier New''|Courier New|-24|-11', '|')]
    [TestCase('DefaultAndController', 'default|Style.StyleController = WithFont|Verdana|-19|-11', '|')]
    [TestCase('DefaultAndEmptyController', 'default|Style.StyleController = NoFont|Arial|-16|-11', '|')]
    [TestCase('DefaultWithoutParentFont', 'default|ParentFont = False|Arial|-16|-11', '|')]
    [TestCase('NoParentFont', 'none|ParentFont = False|Segoe UI|-12|-16', '|')]
    procedure FontOfADevExpressControl(const pCase, pLines, pFont: string; pHeight, pParent: Integer);
  end;

function TDLTV311LayoutTest.MergedForm(const pFile: string): TVisualForm;
begin
  var Files: TArray<string>:= [];
  for var Path in TDirectory.GetFiles(TDLPaths.Repo(FIXTURES)) do
    Files:= Files + [Path];
  var Tree:= TFormTree.Create(Files);
  try
    var Merge:= TVisualMerge.Create(Tree, TDLVisualTable.Create);
    try
      Result:= Merge.Read(TDLPaths.Repo(FIXTURES + pFile));
    finally
      Merge.Free;
    end;
  finally
    Tree.Free;
  end;
end;

{ pExpected: name=left,top,right,bottom with a blank between; pBefore is put before each name. }
procedure TDLTV311LayoutTest.Places(const pFile, pBefore, pExpected: string);
begin
  var Form:= MergedForm(pFile);
  try
    var Found:= '';
    for var Item in pExpected.Split([' ']) do
    begin
      var Name:= Item.Split(['='])[0];
      var Obj:= Form.Find(pBefore + Name);
      Assert.IsNotNull(Obj, pBefore + Name);
      Found:= Found + (if Found = '' then '' else ' ') + Name + '=' + (if Obj.Bounds.Known then PlaceText(Obj.Bounds.Rect) else Obj.Bounds.Why);
    end;
    Assert.AreEqual(pExpected, Found, pFile + ' ' + pBefore);
  finally
    Form.Free;
  end;
end;

procedure TDLTV311LayoutTest.HeirOfAnotherSize;
begin
  Places('uBase.dfm', '', 'B=220,200,300,225 C=10,60,310,85 P=0,0,320,41 R=230,8,310,33 Q=0,41,320,240');
  Places('uHeirs.dfm', '', 'B=220,200,300,225 C=10,60,310,85 P=0,0,420,41 R=330,8,410,33 Q=0,41,420,340');
  Places('uHeirOwn.dfm', '', 'B=5,200,85,225 C=10,60,310,85 P=0,0,420,41 R=330,8,410,33 Q=0,41,420,240');
end;

procedure TDLTV311LayoutTest.FrameOfAnotherSize;
const
  HOST = 'uHost.dfm';
begin
  Places(HOST, 'FrSame.', 'B=220,200,300,225 C=10,60,310,85 P=0,0,320,41 R=230,8,310,33 Q=0,41,320,240');
  Places(HOST, 'FrBig.', 'B=220,200,300,225 C=10,60,310,85 P=0,0,420,41 R=330,8,410,33 Q=0,41,420,340');
  Places(HOST, 'FrSmall.', 'B=220,200,300,225 C=10,60,310,85 P=0,0,200,41 R=110,8,190,33 Q=0,41,200,100');
  Places(HOST, 'FrOwn.', 'B=5,200,85,225 C=10,60,310,85 P=0,0,420,41 R=330,8,410,33 Q=0,41,420,240');
end;

procedure TDLTV311LayoutTest.PageOfAnHeir;
begin
  Places('uTabs.dfm', '', 'PC=0,0,320,240 S1=4,24,316,236 B1=200,100,280,125 P1=0,180,312,212');
  Places('uTabsHeir.dfm', '', 'PC=0,0,420,340 S1=4,24,416,336 B1=300,100,380,125 P1=0,280,412,312');
end;

initialization
  System.Classes.RegisterClasses([TPageControl, TTabSheet, TImageList]);
  TDUnitX.RegisterTestFixture(TDLTV311LayoutTest);

end.
