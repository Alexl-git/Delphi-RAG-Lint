unit DLT.V300formv3.ClassFacts;

/// <summary>2.10 Form Check: the role, the published properties and the default values of a control class come from its
/// ancestors in the index; rules\visual-classes.json gives the exceptions.</summary>
/// <remarks>Category v300formv3. Two small indexes of the fixture itself: lib\ stands for the platform library, proj\ for the
/// project. No index of the machine is read.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Interfaces,
  DRagLint.Visual.Model,
  DLT.T2c4.Common;

type
  /// <summary>One library and one project with a form.</summary>
  [TestFixture]
  [Category('v300formv3')]
  TDLV300ClassFactsTest = class
  private
    FFx: TC4Fx;
    FStore, FLib: ISymbolStore;
    function Reader(const pTable: string): IVisualClasses;
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The role by ancestor, with the table of the product.</summary>
    /// <param name="pClass">The class.</param>
    /// <param name="pRole">Name of the TVisualRole value.</param>
    /// <param name="pWindowed">Name of the TVisualAnswer value.</param>
    [Test]
    [TestCase('TLabel', 'TLabel,vrLabel,vaNo')]
    [TestCase('Raize label', 'TRzLabel,vrLabel,vaNo')]
    [TestCase('DevExpress label', 'TcxLabel,vrLabel,vaYes')]
    [TestCase('DevExpress editor', 'TcxTextEdit,vrEdit,vaYes')]
    [TestCase('JVCL label', 'TJvLabel,vrLabel,vaNo')]
    [TestCase('Orpheus field', 'TOvcSimpleField,vrEdit,vaYes')]
    [TestCase('heir in the project', 'TMyLabel,vrLabel,vaNo')]
    [TestCase('repeater', 'TDBCtrlGrid,vrRepeater,vaYes')]
    [TestCase('windowed', 'TJvBox,vrWindowed,vaYes')]
    [TestCase('no control', 'TTimer,vrNonVisual,vaNo')]
    [TestCase('unknown', 'TNowhere,vrUnknown,vaNotKnown')]
    procedure Role(const pClass, pRole, pWindowed: string);
    /// <summary>The distance from border to text in the table of the product; without it the texts of a class stay "not known".</summary>
    /// <param name="pClass">The class.</param>
    /// <param name="pSides">left top right bottom; empty when it is not known.</param>
    [Test]
    [TestCase('TLabel', 'TLabel,0 0 0 0')]
    [TestCase('Raize label', 'TRzLabel,0 0 0 0')]
    [TestCase('DevExpress label', 'TcxLabel,2 2 2 2')]
    [TestCase('not measured', 'TOvcSimpleField,')]
    procedure Padding(const pClass, pSides: string);
    /// <summary>Without any table row the chain of TJvLabel goes through the alias TJvGraphicControl = TJvExGraphicControl, also
    /// when an old release with a class of that name is in the library.</summary>
    [Test] procedure Alias_IsFollowed;
    /// <summary>TcxLabel publishes Properties.WordWrap, Properties.Alignment.Horz and Style.Font, and no WordWrap of its own.</summary>
    [Test] procedure SubObjects_DottedNames;
    /// <summary>A property that is only protected in the ancestor is not published.</summary>
    [Test] procedure Protected_IsNotPublished;
    /// <summary>The default comes from the nearest default clause; a constant gives its value; nodefault gives none.</summary>
    /// <param name="pClass">The class.</param>
    /// <param name="pName">The property.</param>
    /// <param name="pValue">The value; empty when it is not known.</param>
    [Test]
    [TestCase('inherited', 'TRzLabel,AutoSize,True')]
    [TestCase('redeclared', 'TToolBar,Align,alTop')]
    [TestCase('constant', 'TOvcSimpleField,WordWrap,False')]
    [TestCase('nodefault', 'TOvcSimpleField,Align,')]
    [TestCase('constant of a unit no index has', 'TLostDefault,WordWrap,')]
    [TestCase('constant that only an unused unit has', 'TIncDefault,WordWrap,True')]
    [TestCase('enumeration value with its type', 'TAliasDefault,Cut,bvTile')]
    [TestCase('colour', 'TAliasDefault,Color,clFace')]
    [TestCase('constant of the same name', 'TAliasDefault,Cursor,crPlain')]
    [TestCase('constant of a record', 'TAliasDefault,Limit,')]
    [TestCase('enumeration value of a used unit, constant of a stranger', 'TAliasDefault,Edge,bvSharp')]
    [TestCase('no clause', 'TLabel,Caption,')]
    [TestCase('sub-object', 'TcxLabel,Properties.WordWrap,False')]
    procedure DefaultValue(const pClass, pName, pValue: string);
    /// <summary>A row goes before the ancestors: role, default, padding and inset, for the class and its heirs.</summary>
    [Test] procedure TableRow_Overrides;
    /// <summary>A class whose ancestor is in no index is opaque and the reason names the ancestor.</summary>
    [Test] procedure MissingAncestor_IsNamed;
    /// <summary>Two classes of one name: the uses clause of the form decides; without a form the class is opaque.</summary>
    [Test] procedure Namesakes;
    /// <summary>The form uses a unit that no index has, and only a stranger declares a class of that name: the class is not known. With every used
    /// unit in an index the one class of the name is taken, as TReader does with a registered class.</summary>
    [Test] procedure Stranger_IsNotTaken;
    /// <summary>An ancestor named as an alias in a unit of the same folder: an alias in its implementation part does not count, and with an alias
    /// and a class of the name in two used units the ancestor is not known.</summary>
    [Test] procedure AliasBeside_OfAnotherUnit;
    /// <summary>A control of an ancestor form has the class that the unit of the ancestor form means, also when the unit of the heir uses another class
    /// of that name.</summary>
    [Test] procedure HeirKeepsTheClassOfTheAncestor;
    /// <summary>A wrong row raises, names the class, and leaves the table as it was.</summary>
    /// <param name="pRow">The row.</param>
    [Test]
    [TestCase('role', '{"role": "lable"}')]
    [TestCase('field', '{"rolle": "label"}')]
    [TestCase('padding', '{"textPadding": [1; 2]}')]
    procedure WrongRow_Raises(const pRow: string);
    /// <summary>A missing table file raises.</summary>
    [Test] procedure MissingTable_Raises;
  end;

implementation

uses
  System.SysUtils,
  System.TypInfo,
  DRagLint.Report.FormTree,
  DRagLint.Storage.SQLite,
  DRagLint.Visual.ClassFacts,
  DRagLint.Visual.Merge,
  DLT.Paths;

const
  PRODUCT_TABLE = 'rules\visual-classes.json';
  FORM_FILE = 'proj\MainForm.dfm';
  HEIR_FILE = 'proj\HeirForm.dfm';

function UnitText(const pName, pUses, pTypes: string): string;
begin
  Result:= 'unit ' + pName + ';'#10'interface'#10;
  if pUses <> '' then Result:= Result + 'uses ' + pUses + ';'#10;
  Result:= Result + pTypes + #10'implementation'#10'end.'#10;
end;

procedure TDLV300ClassFactsTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v300formv3');
  FFx.Put('lib\System.Classes.pas', UnitText('System.Classes', '',
    'type'#10'  TPersistent = class(TObject)'#10'  end;'#10'  TComponent = class(TPersistent)'#10'  end;'));
  FFx.Put('lib\Vcl.Controls.pas', UnitText('Vcl.Controls', 'System.Classes',
    'type'#10'  TAlign = (alNone, alTop);'#10 +
    '  TControl = class(TComponent)'#10'  protected'#10'    property WordWrap: Boolean read FW write FW default False;'#10 +
    '  public'#10'    property Align: TAlign read FA write FA default alNone;'#10 +
    '  published'#10'    property Left: Integer read FL write FL;'#10'  end;'#10 +
    '  TGraphicControl = class(TControl)'#10'  end;'#10'  TWinControl = class(TControl)'#10'  end;'#10 +
    '  TCustomControl = class(TWinControl)'#10'  end;'));
  FFx.Put('lib\Vcl.StdCtrls.pas', UnitText('Vcl.StdCtrls', 'System.Classes, Vcl.Controls',
    'type'#10'  TCustomLabel = class(TGraphicControl)'#10'  protected'#10 +
    '    property AutoSize: Boolean read FZ write FZ default True;'#10'  end;'#10 +
    '  TLabel = class(TCustomLabel)'#10'  published'#10'    property AutoSize;'#10'    property Caption: string read FC write FC;'#10'  end;'));
  FFx.Put('lib\Vcl.ExtCtrls.pas', UnitText('Vcl.ExtCtrls', 'System.Classes, Vcl.Controls',
    'type'#10'  TTimer = class(TComponent)'#10'  end;'#10'  TCustomPanel = class(TCustomControl)'#10'  end;'#10 +
    '  TToolWindow = class(TWinControl)'#10'  end;'#10 +
    '  TToolBar = class(TToolWindow)'#10'  published'#10'    property Align default alTop;'#10'  end;'#10 +
    '  TDBCtrlGrid = class(TWinControl)'#10'  end;'));
  FFx.Put('lib\RzLabel.pas', UnitText('RzLabel', 'Vcl.StdCtrls', 'type'#10'  TRzLabel = class(TLabel)'#10'  end;'));
  FFx.Put('lib\cxEdit.pas', UnitText('cxEdit', 'System.Classes, Vcl.Controls',
    'type'#10'  TcxAlign = class(TPersistent)'#10'  published'#10'    property Horz: Integer read FH write FH;'#10'  end;'#10 +
    '  TcxStyle = class(TPersistent)'#10'  published'#10'    property Font: string read FF write FF;'#10'  end;'#10 +
    '  TcxProps = class(TPersistent)'#10'  published'#10'    property Alignment: TcxAlign read FL write FL;'#10 +
    '    property WordWrap: Boolean read FW write FW default False;'#10'  end;'#10 +
    '  TcxCustomEdit = class(TCustomControl)'#10'  published'#10'    property Properties: TcxProps read FP write FP;'#10 +
    '    property Style: TcxStyle read FS write FS;'#10'  end;'#10'  TcxTextEdit = class(TcxCustomEdit)'#10'  end;'));
  FFx.Put('lib\cxLabel.pas', UnitText('cxLabel', 'cxEdit',
    'type'#10'  TcxCustomLabel = class(TcxCustomEdit)'#10'  end;'#10'  TcxLabel = class(TcxCustomLabel)'#10'  end;'));
  FFx.Put('lib\OvcSF.pas', UnitText('OvcSF', 'Vcl.Controls',
    'const'#10'  DEF_WRAP = False;'#10'type'#10'  TOvcBaseEntryField = class(TCustomControl)'#10'  end;'#10 +
    '  TOvcSimpleField = class(TOvcBaseEntryField)'#10'  published'#10 +
    '    property WordWrap default DEF_WRAP;'#10'    property Align nodefault;'#10'  end;'));
  { JVCL: the base names are aliases, and an old release in tests\ has classes of these names; the index
    binds TJvCustomLabel's ancestor to the old class. }
  FFx.Put('lib\jv\run\JvExControls.pas', UnitText('JvExControls', 'Vcl.Controls',
    'type'#10'  TJvExGraphicControl = class(TGraphicControl)'#10'  end;'#10'  TJvExCustomControl = class(TCustomControl)'#10'  end;'));
  FFx.Put('lib\jv\run\JvComponent.pas', UnitText('JvComponent', 'JvExControls',
    'type'#10'  TJvGraphicControl = TJvExGraphicControl;'#10'  TJvCustomControl = TJvExCustomControl;'));
  FFx.Put('lib\jv\tests\JvComponent.pas', UnitText('JvComponent', 'Vcl.Controls',
    'type'#10'  TJvGraphicControl = class(TWinControl)'#10'  end;'#10'  TJvCustomControl = class(TWinControl)'#10'  end;'));
  FFx.Put('lib\jv\run\JvLabel.pas', UnitText('JvLabel', 'JvComponent',
    'type'#10'  TJvCustomLabel = class(TJvGraphicControl)'#10'  protected'#10 +
    '    property AutoSize: Boolean read FZ write FZ default True;'#10'  end;'#10 +
    '  TJvLabel = class(TJvCustomLabel)'#10'  published'#10'    property AutoSize;'#10'  end;'#10 +
    '  TJvBox = class(TJvCustomControl)'#10'  end;'));
  FFx.Put('lib\TwinA.pas', UnitText('TwinA', 'Vcl.Controls, Vcl.ExtCtrls', 'type'#10'  TTwin = class(TCustomPanel)'#10'  end;'));
  FFx.Put('lib\TwinB.pas', UnitText('TwinB', 'Vcl.Controls', 'type'#10'  TTwin = class(TGraphicControl)'#10'  end;'));
  { strangers of the name of a constant; OvcSF uses neither unit }
  FFx.Put('lib\Zed.pas', UnitText('Zed', '', 'const'#10'  DEF_WRAP = True;'#10'  LOST_WRAP = True;'#10'  INC_WRAP = True;'));
  FFx.Put('lib\LostDef.pas', UnitText('LostDef', 'Vcl.Controls, Gone',
    'type'#10'  TLostDefault = class(TCustomControl)'#10'  published'#10'    property WordWrap default LOST_WRAP;'#10'  end;'));
  FFx.Put('lib\IncDef.pas', UnitText('IncDef', 'Vcl.Controls',
    'type'#10'  TIncDefault = class(TCustomControl)'#10'  published'#10'    property WordWrap default INC_WRAP;'#10'  end;'));
  { constants that are another name of a value }
  FFx.Put('lib\Cuts.pas', UnitText('Cuts', '', 'type'#10'  TCut = (bvPlain, bvTile, bvSharp);'#10'  TColors = record'#10'  const'#10'    Face = 1;'#10'  end;'#10 +
    '  TLimits = record'#10'  const'#10'    Most = 9;'#10'  end;'#10'const'#10'  crPlain = 0;'));
  FFx.Put('lib\Sharp.pas', UnitText('Sharp', '', 'const'#10'  bvSharp = 7;'));
  FFx.Put('lib\AliasDef.pas', UnitText('AliasDef', 'Vcl.Controls, Cuts', 'const'#10'  DEF_CUT = TCut.bvTile;'#10'  clFace = TColors.Face;'#10'  DEF_LIMIT = TLimits.Most;'#10 +
    '  crPlain = Cuts.crPlain;'#10'type'#10'  TAliasDefault = class(TCustomControl)'#10'  published'#10'    property Cut: TCut default DEF_CUT;'#10 +
    '    property Color: Integer default clFace;'#10'    property Cursor: Integer default crPlain;'#10'    property Limit: Integer default DEF_LIMIT;'#10 +
    '    property Edge: TCut default bvSharp;'#10'  end;'));
  FFx.Put('lib\MixReal.pas', UnitText('MixReal', 'Vcl.Controls', 'type'#10'  TMixBase = class(TGraphicControl)'#10'  end;'));
  FFx.Put('lib\mix\PrivAlias.pas', 'unit PrivAlias;'#10'interface'#10'uses Vcl.Controls;'#10'implementation'#10'type'#10'  TMixBase = TWinControl;'#10'end.'#10);
  FFx.Put('lib\mix\PubAlias.pas', UnitText('PubAlias', 'Vcl.Controls', 'type'#10'  TMixBase = TWinControl;'));
  FFx.Put('lib\mix\MixBox.pas', UnitText('MixBox', 'PrivAlias, MixReal', 'type'#10'  TMixBox = class(TMixBase)'#10'  end;'));
  FFx.Put('lib\mix\MixPub.pas', UnitText('MixPub', 'PubAlias, MixReal', 'type'#10'  TMixPub = class(TMixBase)'#10'  end;'));
  FFx.Put('lib\Orphan.pas', UnitText('Orphan', 'Gone', 'type'#10'  TOrphan = class(TGoneBase)'#10'  end;'));

  FFx.Put('proj\MyCtl.pas', UnitText('MyCtl', 'RzLabel', 'type'#10'  TMyLabel = class(TRzLabel)'#10'  end;'));
  FFx.Put('proj\MainForm.pas', UnitText('MainForm',
    'Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, RzLabel, cxEdit, cxLabel, OvcSF, JvLabel, TwinB, Orphan, MyCtl, LostDef, IncDef, AliasDef, MixBox, MixPub',
    'type'#10'  TMain = class(TWinControl)'#10'    Label1: TLabel;'#10'  end;'));
  FFx.Put(FORM_FILE, 'object Main: TMain'#10'  Left = 0'#10'  object Label1: TLabel'#10'    Left = 8'#10'  end'#10'end'#10);
  FFx.Put('proj\Stranger.pas', UnitText('Stranger', 'Vcl.Controls', 'type'#10'  TGoneBox = class(TGraphicControl)'#10'  end;'));
  FFx.Put('proj\LostForm.pas', UnitText('LostForm', 'Vcl.Controls, Gone', 'type'#10'  TLost = class(TWinControl)'#10'    Box: TGoneBox;'#10'  end;'));
  FFx.Put('proj\LostForm.dfm', 'object Lost: TLost'#10'  object Box: TGoneBox'#10'  end'#10'end'#10);
  FFx.Put('proj\OpenForm.pas', UnitText('OpenForm', 'Vcl.Controls', 'type'#10'  TOpen = class(TWinControl)'#10'  end;'));
  FFx.Put('proj\OpenForm.dfm', 'object Open: TOpen'#10'  object Box: TGoneBox'#10'  end'#10'end'#10);
  FFx.Put('proj\BaseForm.pas', UnitText('BaseForm', 'Vcl.Controls, TwinA', 'type'#10'  TBase = class(TWinControl)'#10'    Twin1: TTwin;'#10'  end;'));
  FFx.Put('proj\BaseForm.dfm', 'object Base: TBase'#10'  object Twin1: TTwin'#10'    Left = 1'#10'  end'#10'end'#10);
  FFx.Put('proj\HeirForm.pas', UnitText('HeirForm', 'Vcl.Controls, BaseForm, TwinB', 'type'#10'  THeir = class(TBase)'#10'  end;'));
  FFx.Put(HEIR_FILE, 'inherited Heir: THeir'#10'  inherited Twin1: TTwin'#10'    Left = 2'#10'  end'#10'end'#10);
  Assert.AreEqual(0, FFx.Index(FFx.P('lib'), FFx.P('lib.sqlite')).Code, 'library indexed');
  Assert.AreEqual(0, FFx.Index(FFx.P('proj'), FFx.P('proj.sqlite')).Code, 'project indexed');
  FLib  := TSQLiteSymbolStore.Create(FFx.P('lib.sqlite'), True);
  FStore:= TSQLiteSymbolStore.Create(FFx.P('proj.sqlite'), True);
end;

procedure TDLV300ClassFactsTest.TearDownFixture;
begin
  FStore:= nil;
  FLib  := nil;
  FreeAndNil(FFx);
end;

{ pTable: '' = no table, else the file. }
function TDLV300ClassFactsTest.Reader(const pTable: string): IVisualClasses;
begin
  var Table: TVisualClassTable:= TVisualClassTable.Create;
  if pTable <> '' then Table.LoadFromFile(pTable);
  Result:= TVisualClassFactsReader.Create(FStore, FLib, Table);
end;

function DefaultOf(const pFacts: TVisualClassFacts; const pName: string): string;
begin
  if not pFacts.DefaultOf(pName, Result) then Result:= '';
end;

procedure TDLV300ClassFactsTest.Role(const pClass, pRole, pWindowed: string);
begin
  var Facts: TVisualClassFacts:= Reader(TDLPaths.Repo(PRODUCT_TABLE)).FactsOf(pClass, FFx.P(FORM_FILE));
  Assert.AreEqual(pRole, GetEnumName(TypeInfo(TVisualRole), Ord(Facts.Role)), Facts.Why);
  Assert.AreEqual(pWindowed, GetEnumName(TypeInfo(TVisualAnswer), Ord(Facts.Windowed)), Facts.Why);
  Assert.AreEqual(pClass, Facts.ClsName);
  Assert.AreNotEqual('', Facts.Why);
end;

procedure TDLV300ClassFactsTest.Padding(const pClass, pSides: string);
begin
  var Facts: TVisualClassFacts:= Reader(TDLPaths.Repo(PRODUCT_TABLE)).FactsOf(pClass, FFx.P(FORM_FILE));
  var Sides: string:= '';
  if Facts.TextPaddingKnown then
    Sides:= Format('%d %d %d %d', [Facts.TextPadding.Left, Facts.TextPadding.Top, Facts.TextPadding.Right, Facts.TextPadding.Bottom]);
  Assert.AreEqual(pSides, Sides);
end;

procedure TDLV300ClassFactsTest.Alias_IsFollowed;
begin
  var Facts: TVisualClassFacts:= Reader('').FactsOf('TJvLabel', FFx.P(FORM_FILE));
  Assert.AreEqual(Ord(vrGraphic), Ord(Facts.Role), Facts.Why);
  Assert.AreEqual(Ord(vaNo), Ord(Facts.Windowed), 'the class of the old release is a TWinControl');
  Assert.AreEqual(Ord(vaYes), Ord(Facts.Publishes('Left')), 'a property from above the alias');
  Assert.AreEqual('True', DefaultOf(Facts, 'AutoSize'));
end;

procedure TDLV300ClassFactsTest.SubObjects_DottedNames;
begin
  var Facts: TVisualClassFacts:= Reader('').FactsOf('TcxLabel', FFx.P(FORM_FILE));
  for var Name: string in ['Properties.WordWrap', 'Properties.Alignment.Horz', 'Style.Font'] do
    Assert.AreEqual(Ord(vaYes), Ord(Facts.Publishes(Name)), Name);
  Assert.AreEqual(Ord(vaNo), Ord(Facts.Publishes('WordWrap')));
end;

procedure TDLV300ClassFactsTest.Protected_IsNotPublished;
begin
  var Facts: TVisualClassFacts:= Reader('').FactsOf('TRzLabel', FFx.P(FORM_FILE));
  Assert.AreEqual(Ord(vaYes), Ord(Facts.Publishes('AutoSize')), 'published again by TLabel');
  Assert.AreEqual(Ord(vaNo), Ord(Facts.Publishes('WordWrap')), 'protected in TControl');
end;

procedure TDLV300ClassFactsTest.DefaultValue(const pClass, pName, pValue: string);
begin
  var Facts: TVisualClassFacts:= Reader('').FactsOf(pClass, FFx.P(FORM_FILE));
  Assert.AreEqual(Ord(vaYes), Ord(Facts.Publishes(pName)), 'published');
  Assert.AreEqual(pValue, DefaultOf(Facts, pName));
end;

procedure TDLV300ClassFactsTest.TableRow_Overrides;
begin
  FFx.Put('own.json', '{"classes": {"TLabel": {"role": "decoration", "defaults": {"AutoSize": false},'#10 +
    '"textPadding": [1, 2, 3, 4], "clientInset": [5, 6, 7, 8]}}}'#10);
  var Facts: TVisualClassFacts:= Reader(FFx.P('own.json')).FactsOf('TRzLabel', FFx.P(FORM_FILE));
  Assert.AreEqual(Ord(vrDecoration), Ord(Facts.Role), Facts.Why);
  Assert.IsTrue(SameText('False', DefaultOf(Facts, 'AutoSize')), DefaultOf(Facts, 'AutoSize'));
  Assert.IsTrue(Facts.TextPaddingKnown and (Facts.TextPadding.Left = 1) and (Facts.TextPadding.Bottom = 4), 'padding');
  Assert.IsTrue(Facts.ClientInsetKnown and (Facts.ClientInset.Top = 6) and (Facts.ClientInset.Right = 7), 'inset');
  Assert.AreEqual(Ord(vrLabel), Ord(Reader('').FactsOf('TRzLabel', FFx.P(FORM_FILE)).Role), 'without the table');
end;

procedure TDLV300ClassFactsTest.MissingAncestor_IsNamed;
begin
  var Facts: TVisualClassFacts:= Reader('').FactsOf('TOrphan', FFx.P(FORM_FILE));
  Assert.AreEqual(Ord(vrUnknown), Ord(Facts.Role));
  Assert.AreEqual(Ord(vaNotKnown), Ord(Facts.Windowed));
  Assert.Contains(Facts.Why, 'TGoneBase');
  FFx.Put('orphan.json', '{"classes": {"TOrphan": {"role": "label"}}}'#10);
  Facts:= Reader(FFx.P('orphan.json')).FactsOf('TOrphan', FFx.P(FORM_FILE));
  Assert.AreEqual(Ord(vrLabel), Ord(Facts.Role), 'the table knows it');
  Assert.Contains(Facts.Why, 'TGoneBase');
end;

procedure TDLV300ClassFactsTest.Namesakes;
begin
  var Facts: TVisualClassFacts:= Reader('').FactsOf('TTwin', FFx.P(FORM_FILE));
  Assert.AreEqual(Ord(vrGraphic), Ord(Facts.Role), 'the form uses TwinB: ' + Facts.Why);
  Facts:= Reader('').FactsOf('TTwin', '');
  Assert.AreEqual(Ord(vrUnknown), Ord(Facts.Role), Facts.Why);
  Assert.Contains(Facts.Why, '2 classes');
end;

procedure TDLV300ClassFactsTest.Stranger_IsNotTaken;
begin
  var Facts: TVisualClassFacts:= Reader('').FactsOf('TGoneBox', FFx.P('proj\LostForm.dfm'));
  Assert.AreEqual(Ord(vrUnknown), Ord(Facts.Role), 'Stranger is not used: ' + Facts.Why);
  Facts:= Reader('').FactsOf('TGoneBox', FFx.P('proj\OpenForm.dfm'));
  Assert.AreEqual(Ord(vrGraphic), Ord(Facts.Role), 'every used unit is indexed: ' + Facts.Why);
end;

procedure TDLV300ClassFactsTest.AliasBeside_OfAnotherUnit;
begin
  var Facts: TVisualClassFacts:= Reader('').FactsOf('TMixBox', FFx.P(FORM_FILE));
  Assert.AreEqual(Ord(vaNo), Ord(Facts.Windowed), 'the alias stands in an implementation part: ' + Facts.Why);
  Facts:= Reader('').FactsOf('TMixPub', FFx.P(FORM_FILE));
  Assert.AreNotEqual(Ord(vaYes), Ord(Facts.Windowed), 'the class of the unit used last is meant: ' + Facts.Why);
end;

procedure TDLV300ClassFactsTest.HeirKeepsTheClassOfTheAncestor;
begin
  var Tree: TFormTree:= TFormTree.Create([FFx.P('proj\BaseForm.dfm'), FFx.P('proj\BaseForm.pas'), FFx.P(HEIR_FILE), FFx.P('proj\HeirForm.pas')]);
  var Merge: TVisualMerge:= nil;
  var Form: TVisualForm:= nil;
  try
    Merge:= TVisualMerge.Create(Tree, Reader(''));
    Form:= Merge.Read(FFx.P(HEIR_FILE));
    Assert.AreEqual(Ord(vrPanel), Ord(Form.Find('Twin1').Facts.Role), 'BaseForm uses TwinA: ' + Form.Find('Twin1').Facts.Why);
  finally
    Form.Free;
    Merge.Free;
    Tree.Free;
  end;
end;

procedure TDLV300ClassFactsTest.WrongRow_Raises(const pRow: string);
begin
  FFx.Put('good.json', '{"classes": {"TGood": {"role": "label"}}}'#10);
  FFx.Put('bad.json', '{"classes": {"TGood": {"role": "edit"}, "TBad": ' + pRow.Replace(';', ',') + '}}'#10);
  var Table: TVisualClassTable:= TVisualClassTable.Create;
  try
    Table.LoadFromFile(FFx.P('good.json'));
    var Text: string:= '';
    try
      Table.LoadFromFile(FFx.P('bad.json'));
    except
      on E: EVisualClassTable do Text:= E.Message;
    end;
    Assert.Contains(Text, 'TBad');
    var Row: TVisualClassRow;
    Assert.AreEqual(1, Table.Count);
    Assert.IsTrue(Table.Find('tgood', Row) and (Row.Role = vrLabel), 'the row that was there');
  finally
    Table.Free;
  end;
end;

procedure TDLV300ClassFactsTest.MissingTable_Raises;
begin
  var Table: TVisualClassTable:= TVisualClassTable.Create;
  try
    Assert.WillRaise(
      procedure
      begin
        Table.LoadFromFile(FFx.P('none.json'));
      end, EVisualClassTable);
  finally
    Table.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300ClassFactsTest);

end.
