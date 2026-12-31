unit DLT.V316forms.Container;

/// <summary>form-remove-container when the container or its controls have Align or Anchors. Each case is a small form; Delphi loads it before and after,
/// as it opens, larger and smaller, and every control must stand at the same pixels. The refusals leave the file alone.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Align and Anchors in and around the container Box.</summary>
  [TestFixture]
  [Category('v316forms')]
  TDLTV316ContainerTest = class
  strict private
    FWork: string;
    FLibrary: string; { the library index for --library-db }
    function Path(const pName: string): string;
    procedure Make(const pObjects, pCode, pOther: string);
    function Run(const pMore: array of string; pExit: Integer): string;
    procedure MakeLibrary;
    procedure Stays(const pObjects: string; const pWanted: array of string);
    procedure Refused(const pObjects, pReason: string; const pCode: string = ''; const pOther: string = '');
  public
    /// <summary>Makes the folder.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Removes it.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>A panel of a fixed size with controls at each side: they get fixed places.</summary>
    [Test]
    procedure DockedInAFixedPanel;
    /// <summary>The same with a bevel, a border, padding and margins.</summary>
    [Test]
    procedure DockedInsideABevel;
    /// <summary>A panel tied to all four sides: its docked controls are tied to the form.</summary>
    [Test]
    procedure DockedInAnAnchoredPanel;
    /// <summary>A panel that fills the form above a status bar: its controls keep Align and Anchors, also beside a splitter.</summary>
    [Test]
    procedure PanelFillsTheRest;
    /// <summary>A panel at the top beside a memo that fills the form: the one control in it takes over the Align.</summary>
    [Test]
    procedure OneControlTakesTheAlign;
    /// <summary>A panel that fills the form, and one at its lower edge: the controls are tied to the form.</summary>
    [Test]
    procedure AnchorsInADockedPanel;
    /// <summary>A panel tied to the lower right corner takes its controls along.</summary>
    [Test]
    procedure PanelInTheCorner;
    /// <summary>The container stands in another panel, which is docked itself.</summary>
    [Test]
    procedure PanelInAPanel;
    /// <summary>A docked label sets its size by its text once it is not docked any more, so it gets AutoSize = False.</summary>
    [Test]
    procedure DockedLabel;
    /// <summary>Positive control: the measurement sees Align and Anchors that are lost.</summary>
    [Test]
    procedure MeasurementSeesAWrongForm;
    /// <summary>Without the panel at the top the memo would take its room.</summary>
    [Test]
    procedure TakesTheRoomIsRefused;
    /// <summary>A control in the middle of a panel that grows.</summary>
    [Test]
    procedure MiddleIsRefused;
    /// <summary>A splitter beside the panel changes its size.</summary>
    [Test]
    procedure SplitterBesideIsRefused;
    /// <summary>Code that hides a control docked in the panel, in the unit of the form or in another one.</summary>
    [Test]
    procedure CodeThatHidesIsRefused;
    /// <summary>The caption line of a group box depends on the font.</summary>
    [Test]
    procedure GroupBoxIsRefused;
    /// <summary>A DesignSize that is not the size of the panel moves nothing: Delphi takes the size the panel has when all is read.</summary>
    [Test]
    procedure OtherDesignSizeMovesNothing;
    /// <summary>A docked control that does not stand where Delphi puts it.</summary>
    [Test]
    procedure OtherPlaceIsRefused;
    /// <summary>A docked control that is hidden.</summary>
    [Test]
    procedure HiddenIsRefused;
    /// <summary>A status bar in the panel has Align by its class; the file does not name it.</summary>
    [Test]
    procedure AlignOfTheClassIsSeen;
    /// <summary>Constraints and WordWrap decide about the size once the Align is gone.</summary>
    [Test]
    procedure OwnSizeIsRefused;
    /// <summary>A Raize panel: its frames, border and padding are calculated. The numbers were measured on a loaded form with Raize 8.0.3.</summary>
    [Test]
    procedure RaizePanelGoes;
    /// <summary>A number the file does not have is one reason, not two.</summary>
    [Test]
    procedure MissingNumberIsSaidOnce;
    /// <summary>A group box of DevExpress takes its background from a skin, and the answer says so.</summary>
    [Test]
    procedure SkinnedPanelIsRefused;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  System.Types,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  DLT.Engine,
  DLT.WorkDir;

const
  AREA = 'v316forms';
  FORM_FILE = 'src\uForm.dfm';
  UNIT_FILE = 'src\uForm.pas';
  OTHER_FILE = 'src\uUser.pas';
  CRLF = #13#10;
  WIDE = 400;
  HIGH_ = 300;
  PLAIN = 'BevelOuter = bvNone';

{ One object of a form file: the place as four numbers, the properties with `;` between them, then the objects in it. }
function Obj(const pName, pClass, pPlace: string; const pProps: string = ''; const pInside: string = ''): string;
begin
  var Place:= pPlace.Split([' ']);
  Result:= Format('object %s: %s'#10'  Left = %s'#10'  Top = %s'#10'  Width = %s'#10'  Height = %s'#10, [pName, pClass, Place[0], Place[1], Place[2], Place[3]]);
  for var Prop in pProps.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    Result:= Result + '  ' + Prop.Trim + #10;
  for var Line in pInside.Split([#10], TStringSplitOptions.ExcludeEmpty) do
    Result:= Result + '  ' + Line + #10;
  Result:= Result + 'end'#10;
end;

procedure AddPlaces(pForm: TForm; pParent: TWinControl; const pStage: string; pLines: TStrings);
begin
  for var I:= 0 to pParent.ControlCount - 1 do
  begin
    var Control:= pParent.Controls[I];
    var Place:= pParent.ClientToScreen(Control.BoundsRect.TopLeft) - pForm.ClientToScreen(Point(0, 0));
    if Control.Name <> 'Box' then
      pLines.Add(Format('%s %s: %d,%d %dx%d', [pStage, Control.Name, Place.X, Place.Y, Control.Width, Control.Height]));
    if Control is TWinControl then
      AddPlaces(pForm, TWinControl(Control), pStage, pLines);
  end;
end;

{ Where Delphi puts the controls of a form file: as it opens, larger, and smaller. }
function PlacesOf(const pFile: string): string;
begin
  var Lines:= TStringList.Create;
  var Text:= TBytesStream.Create(TFile.ReadAllBytes(pFile));
  var Binary:= TMemoryStream.Create;
  var Form:= TForm.CreateNew(nil);
  try
    ObjectTextToBinary(Text, Binary);
    Binary.Position:= 0;
    Binary.ReadComponent(Form);
    Form.HandleNeeded;
    AddPlaces(Form, Form, 'open', Lines);
    Form.ClientWidth:= WIDE + 131;
    Form.ClientHeight:= HIGH_ + 77;
    AddPlaces(Form, Form, 'larger', Lines);
    Form.ClientWidth:= WIDE - 40;
    Form.ClientHeight:= HIGH_ - 30;
    AddPlaces(Form, Form, 'smaller', Lines);
    Lines.Sort;
    Result:= Lines.Text;
  finally
    Form.Free;
    Binary.Free;
    Text.Free;
    Lines.Free;
  end;
end;

function TDLTV316ContainerTest.Path(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

{ The fields of the unit: one for each object of the form. }
function FieldsOf(const pObjects: string): string;
begin
  Result:= '';
  for var Line in pObjects.Split([#10]) do
    if Line.Trim.StartsWith('object ') then
      Result:= Result + '    ' + Line.Trim.Substring(Length('object ')) + ';'#10;
end;

procedure TDLTV316ContainerTest.Make(const pObjects, pCode, pOther: string);

  procedure Write(const pFile, pText: string);
  begin
    TFile.WriteAllText(Path(pFile), pText.Replace(#10, CRLF), TEncoding.ASCII);
  end;

begin
  var Inside:= '';
  for var Line in pObjects.Split([#10], TStringSplitOptions.ExcludeEmpty) do
    Inside:= Inside + '  ' + Line + #10;
  Write(FORM_FILE, Format('object MainForm: TMainForm'#10'  Left = 0'#10'  Top = 0'#10'  ClientHeight = %d'#10'  ClientWidth = %d'#10'  Color = clBtnFace'#10 +
    '  PixelsPerInch = 96'#10'  TextHeight = 13'#10'%send'#10, [HIGH_, WIDE, Inside]));
  Write(UNIT_FILE, 'unit uForm;'#10#10'interface'#10#10'uses'#10'  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, RzPanel, cxGroupBox;'#10#10'type'#10 +
    '  TMainForm = class(TForm)'#10 + FieldsOf(pObjects) + '    Extra: TPanel;'#10'    ExtraBox: TGroupBox;'#10'    procedure Work;'#10'  end;'#10#10'var'#10'  MainForm: TMainForm;'#10#10 +
    'implementation'#10#10'{$R *.dfm}'#10#10'procedure TMainForm.Work;'#10'begin'#10'  Caption:= ''x'';'#10'  ' + pCode + #10'end;'#10#10'end.'#10);
  Write(OTHER_FILE, 'unit uUser;'#10#10'interface'#10#10'procedure Use;'#10#10'implementation'#10#10'uses'#10'  uForm;'#10#10'procedure Use;'#10'begin'#10'  MainForm.Work;'#10'  ' +
    pOther + #10'end;'#10#10'end.'#10);
  TDLEngine.Run(['index', Path('src'), '--db', Path('app.sqlite')], FWork);
end;

function TDLTV316ContainerTest.Run(const pMore: array of string; pExit: Integer): string;
begin
  var Arguments: TArray<string>:= ['form-remove-container', '--db', Path('app.sqlite'), '--library-db', FLibrary, '--form', 'uForm.dfm', '--name', 'Box'];
  for var Argument in pMore do
    Arguments:= Arguments + [Argument];
  var Answer:= TDLEngine.Run(Arguments, FWork);
  Assert.AreEqual(pExit, Integer(Answer.ExitCode), Answer.Both);
  Result:= Answer.StdOut;
end;

{ The container goes and nothing moves; each text of pWanted is in the new file. }
procedure TDLTV316ContainerTest.Stays(const pObjects: string; const pWanted: array of string);
begin
  Make(pObjects, '', '');
  var Before:= PlacesOf(Path(FORM_FILE));
  var Said:= Run(['--apply', '--no-compile-gate'], 0);
  var Text:= TFile.ReadAllText(Path(FORM_FILE));
  Assert.DoesNotContain(Text, ' Box:');
  Assert.AreEqual(Before, PlacesOf(Path(FORM_FILE)), Said + Text);
  for var Wanted in pWanted do
    Assert.Contains(Text.Replace(CRLF, #10), Wanted);
  Assert.AreEqual(0, Integer(TDLEngine.Run(['form-remove-container', '--db', Path('app.sqlite'), '--undo'], FWork).ExitCode));
  Assert.AreEqual(Before, PlacesOf(Path(FORM_FILE)));
end;

procedure TDLTV316ContainerTest.Refused(const pObjects, pReason, pCode, pOther: string);
begin
  Make(pObjects, pCode, pOther);
  var Text:= TFile.ReadAllText(Path(FORM_FILE));
  Assert.Contains(Run(['--apply', '--no-compile-gate'], 2), pReason);
  Assert.AreEqual(Text, TFile.ReadAllText(Path(FORM_FILE)));
end;

procedure TDLTV316ContainerTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  FLibrary:= 'none';
  TDirectory.CreateDirectory(Path('src'));
end;

procedure TDLTV316ContainerTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ Two at the top, one at each other side, the rest in the middle; pEdge = how far the room lies inside the panel of 300 x 200. }
function FiveSides(pEdge: Integer): string;
begin
  var Wide:= 300 - 2 * pEdge;
  Result:= Obj('Filler', 'TMemo', Format('%d %d %d %d', [pEdge + 60, pEdge + 65, Wide - 100, 200 - 2 * pEdge - 90]), 'Align = alClient;TabOrder = 0') +
    Obj('Lower', 'TPanel', Format('%d %d %d 24', [pEdge, pEdge + 41, Wide]), 'Align = alTop;TabOrder = 1') +
    Obj('Upper', 'TPanel', Format('%d %d %d 41', [pEdge, pEdge, Wide]), 'Align = alTop;TabOrder = 2') +
    Obj('Foot', 'TPanel', Format('%d %d %d 25', [pEdge, 175 - pEdge, Wide]), 'Align = alBottom;TabOrder = 3', Obj('Ok', 'TButton', '100 0 60 20', 'Anchors = [akTop, akRight];TabOrder = 0')) +
    Obj('Side', 'TListBox', Format('%d %d 60 %d', [pEdge, pEdge + 65, 200 - 2 * pEdge - 90]), 'Align = alLeft;TabOrder = 4') +
    Obj('Right', 'TPanel', Format('%d %d 40 %d', [260 - pEdge, pEdge + 65, 200 - 2 * pEdge - 90]), 'Align = alRight;TabOrder = 5');
end;

function StatusBar: string;
begin
  Result:= Obj('Bar', 'TPanel', '0 281 400 19', 'Align = alBottom;TabOrder = 0');
end;

procedure TDLTV316ContainerTest.DockedInAFixedPanel;
begin
  Stays(Obj('Box', 'TPanel', '40 48 300 200', PLAIN + ';TabOrder = 0', FiveSides(0)), ['object Filler: TMemo'#10'    Left = 100'#10'    Top = 113'#10'    Width = 200'#10'    Height = 110'#10'    TabOrder']);
end;

procedure TDLTV316ContainerTest.DockedInsideABevel;
begin
  Stays(Obj('Box', 'TPanel', '40 48 300 200', 'BevelInner = bvLowered;BevelOuter = bvRaised;BorderWidth = 3;TabOrder = 0', FiveSides(5)), []);
  Stays(Obj('Box', 'TPanel', '40 48 300 200', PLAIN + ';Padding.Left = 4;Padding.Top = 6;TabOrder = 0',
    Obj('Upper', 'TPanel', '14 9 283 30', 'AlignWithMargins = True;Margins.Left = 10;Align = alTop;TabOrder = 0') +
    Obj('Filler', 'TMemo', '4 42 296 158', 'Align = alClient;TabOrder = 1')), []);
end;

procedure TDLTV316ContainerTest.DockedInAnAnchoredPanel;
begin
  Stays(Obj('Box', 'TPanel', '40 48 300 200', 'Anchors = [akLeft, akTop, akRight, akBottom];' + PLAIN + ';TabOrder = 0', FiveSides(0)),
    ['    Height = 25'#10'    Anchors = [akLeft, akRight, akBottom]'#10, '    Anchors = [akLeft, akTop, akRight, akBottom]'#10]);
end;

procedure TDLTV316ContainerTest.PanelFillsTheRest;
begin
  var Inside:= Obj('Tree', 'TListBox', '0 30 100 251', 'Align = alLeft;TabOrder = 0') + Obj('Bar2', 'TSplitter', '100 30 3 251') +
    Obj('Upper', 'TPanel', '0 0 400 30', 'Align = alTop;TabOrder = 1', Obj('Close', 'TButton', '330 4 60 20', 'Anchors = [akTop, akRight];TabOrder = 0')) +
    Obj('Text', 'TMemo', '103 30 297 251', 'Align = alClient;TabOrder = 2');
  Stays(StatusBar + Obj('Box', 'TPanel', '0 0 400 281', 'Align = alClient;' + PLAIN + ';TabOrder = 1', Inside), ['Align = alLeft', 'Align = alTop', 'Align = alClient']);
end;

procedure TDLTV316ContainerTest.OneControlTakesTheAlign;
begin
  Stays(Obj('Box', 'TPanel', '0 0 400 50', 'Align = alTop;' + PLAIN + ';TabOrder = 0', Obj('Head', 'TMemo', '0 0 400 50', 'Align = alClient;TabOrder = 0')) +
    Obj('Text', 'TMemo', '0 50 400 250', 'Align = alClient;TabOrder = 1'), ['Height = 50'#10'    Align = alTop']);
end;

procedure TDLTV316ContainerTest.AnchorsInADockedPanel;
begin
  Stays(Obj('Box', 'TPanel', '0 0 400 300', 'Align = alClient;TabOrder = 0',
    Obj('Name', 'TEdit', '10 10 380 21', 'Anchors = [akLeft, akTop, akRight];TabOrder = 0') + Obj('Ok', 'TButton', '330 270 60 25', 'Anchors = [akRight, akBottom];TabOrder = 1') +
    Obj('Note', 'TLabel', '10 40 60 13', 'Caption = ''Note''')), ['Anchors = [akLeft, akTop, akRight]', 'Anchors = [akRight, akBottom]']);
  Stays(Obj('Box', 'TPanel', '0 200 400 100', 'Align = alBottom;' + PLAIN + ';TabOrder = 0', Obj('Ok', 'TButton', '330 70 60 25', 'Anchors = [akRight, akBottom];TabOrder = 0') +
    Obj('Left', 'TButton', '10 70 60 25', 'TabOrder = 1')), ['Anchors = [akLeft, akBottom]', 'Anchors = [akRight, akBottom]', 'Top = 270']);
end;

procedure TDLTV316ContainerTest.PanelInTheCorner;
begin
  Stays(Obj('Box', 'TPanel', '200 200 190 90', 'Anchors = [akRight, akBottom];TabOrder = 0', Obj('Ok', 'TButton', '10 60 60 25', 'TabOrder = 0') +
    Obj('Top', 'TPanel', '1 1 188 20', 'Align = alTop;TabOrder = 1')), ['Anchors = [akRight, akBottom]']);
end;

procedure TDLTV316ContainerTest.PanelInAPanel;
begin
  Stays(StatusBar + Obj('Outer', 'TPanel', '0 0 400 281', 'Align = alClient;' + PLAIN + ';TabOrder = 1',
    Obj('Box', 'TPanel', '0 181 400 100', 'Align = alBottom;' + PLAIN + ';TabOrder = 0', Obj('Ok', 'TButton', '330 70 60 25', 'Anchors = [akRight, akBottom];TabOrder = 0'))),
    ['Top = 251', 'Anchors = [akRight, akBottom]']);
end;

procedure TDLTV316ContainerTest.DockedLabel;
begin
  Stays(Obj('Box', 'TPanel', '40 48 300 200', PLAIN + ';TabOrder = 0', Obj('Head', 'TLabel', '0 0 300 15', 'Align = alTop;Alignment = taCenter;Caption = ''Head''')), ['AutoSize = False']);
end;

procedure TDLTV316ContainerTest.MeasurementSeesAWrongForm;
begin
  Make(Obj('Box', 'TPanel', '0 0 400 300', 'Align = alClient;' + PLAIN + ';TabOrder = 0', Obj('Ok', 'TButton', '330 270 60 25', 'Anchors = [akRight, akBottom];TabOrder = 0') +
    Obj('Text', 'TMemo', '0 0 400 60', 'Align = alTop;TabOrder = 1')), '', '');
  var Before:= PlacesOf(Path(FORM_FILE));
  Assert.Contains(Before, 'open Ok: 330,270 60x25');
  Assert.Contains(Before, 'larger Ok: 461,347 60x25');
  Assert.Contains(Before, 'smaller Text: 0,0 360x60');
  Run(['--apply', '--no-compile-gate'], 0);
  var Text:= TFile.ReadAllText(Path(FORM_FILE));
  for var Wrong in [Text.Replace('Align = alTop', 'Align = alNone'), Text.Replace('Anchors = [akRight, akBottom]', 'Anchors = [akRight]')] do
  begin
    Assert.AreNotEqual(Text, Wrong);
    TFile.WriteAllText(Path(FORM_FILE), Wrong);
    Assert.AreNotEqual(Before, PlacesOf(Path(FORM_FILE)));
  end;
end;

procedure TDLTV316ContainerTest.TakesTheRoomIsRefused;
begin
  Refused(Obj('Box', 'TPanel', '0 0 400 50', 'Align = alTop;' + PLAIN + ';TabOrder = 0', Obj('A', 'TButton', '8 8 60 25', 'TabOrder = 0') + Obj('B', 'TButton', '80 8 60 25', 'TabOrder = 1')) +
    Obj('Text', 'TMemo', '0 50 400 250', 'Align = alClient;TabOrder = 1'), 'uForm.dfm:9  the container has Align, and without it the controls docked beside it would take its room');
end;

procedure TDLTV316ContainerTest.MiddleIsRefused;
begin
  Refused(Obj('Box', 'TPanel', '0 200 400 100', 'Align = alBottom;' + PLAIN + ';TabOrder = 0', Obj('A', 'TButton', '170 8 60 25', 'Anchors = [akTop];TabOrder = 0') +
    Obj('B', 'TButton', '8 8 60 25', 'TabOrder = 1')), 'a control of the container keeps to the middle of it');
end;

procedure TDLTV316ContainerTest.SplitterBesideIsRefused;
begin
  Refused(Obj('Tree', 'TListBox', '0 0 100 300', 'Align = alLeft;TabOrder = 0') + Obj('Mover', 'TSplitter', '100 0 3 300') +
    Obj('Box', 'TPanel', '103 0 297 300', 'Align = alClient;' + PLAIN + ';TabOrder = 1', Obj('Ok', 'TButton', '220 270 60 25', 'Anchors = [akRight, akBottom];TabOrder = 0') +
    Obj('B', 'TButton', '8 8 60 25', 'TabOrder = 1')), 'the user moves Mover, and the controls docked beside it follow');
end;

procedure TDLTV316ContainerTest.CodeThatHidesIsRefused;
begin
  var Objects:= Obj('Box', 'TPanel', '40 48 300 200', PLAIN + ';TabOrder = 0', FiveSides(0));
  Refused(Objects, 'uForm.pas:33  the code uses visible of Upper', 'Upper.Visible:= False;');
  Refused(Objects, 'uUser.pas:15  the code uses hide of Upper', '', 'MainForm.Upper.Hide;');
end;

procedure TDLTV316ContainerTest.GroupBoxIsRefused;
begin
  Refused(Obj('Box', 'TGroupBox', '40 48 300 200', 'Caption = ''x'';TabOrder = 0', Obj('A', 'TPanel', '2 15 296 30', 'Align = alTop;TabOrder = 0')),
    'A has Align, and the room for it is not known: the caption line of a group box depends on its font');
end;

procedure TDLTV316ContainerTest.OtherDesignSizeMovesNothing;
begin
  Stays(Obj('Box', 'TPanel', '40 48 300 200', PLAIN + ';TabOrder = 0;DesignSize = (280 200)', Obj('A', 'TButton', '200 15 60 30', 'Anchors = [akTop, akRight];TabOrder = 0')), ['Left = 240']);
end;

procedure TDLTV316ContainerTest.OtherPlaceIsRefused;
begin
  Refused(Obj('Box', 'TPanel', '40 48 300 200', PLAIN + ';TabOrder = 0', Obj('A', 'TPanel', '0 5 300 30', 'Align = alTop;TabOrder = 0')),
    'A has Align, and Delphi puts it at another place than the file says');
end;

procedure TDLTV316ContainerTest.HiddenIsRefused;
begin
  Refused(Obj('Box', 'TPanel', '40 48 300 200', PLAIN + ';TabOrder = 0', Obj('A', 'TPanel', '0 0 300 30', 'Align = alTop;TabOrder = 0;Visible = False')), 'A is hidden and has Align');
end;

procedure TDLTV316ContainerTest.AlignOfTheClassIsSeen;
begin
  Refused(Obj('Box', 'TPanel', '40 48 300 200', PLAIN + ';TabOrder = 0', Obj('A', 'TStatusBar', '0 181 300 19', 'Panels = <>')), 'A: TStatusBar ');
end;

procedure TDLTV316ContainerTest.OwnSizeIsRefused;
begin
  Refused(Obj('Box', 'TPanel', '40 48 300 200', PLAIN + ';TabOrder = 0', Obj('A', 'TPanel', '0 0 300 30', 'Align = alTop;Constraints.MaxHeight = 30;TabOrder = 0')),
    'A has Align and sets Constraints.MaxHeight');
  Refused(Obj('Box', 'TPanel', '40 48 300 200', PLAIN + ';TabOrder = 0', Obj('A', 'TLabel', '0 0 300 13', 'Align = alTop;Caption = ''x'';WordWrap = True')), 'A sets its own size');
end;

{ Two foreign panels as a library index knows them. }
procedure TDLTV316ContainerTest.MakeLibrary;
begin
  TDirectory.CreateDirectory(Path('lib'));
  TFile.WriteAllText(Path('lib\System.Classes.pas'), ('unit System.Classes;'#10'interface'#10'type'#10'  TComponent = class(TObject)'#10'  end;'#10'implementation'#10'end.'#10)
    .Replace(#10, CRLF), TEncoding.ASCII);
  TFile.WriteAllText(Path('lib\Vcl.Controls.pas'), ('unit Vcl.Controls;'#10'interface'#10'uses System.Classes;'#10'type'#10'  TAlign = (alNone, alTop, alBottom, alLeft, alRight, alClient, alCustom);'#10 +
    '  TControl = class(TComponent)'#10'  private'#10'    FAlign: TAlign;'#10'  public'#10'    property Align: TAlign read FAlign write FAlign default alNone;'#10'  end;'#10 +
    '  TWinControl = class(TControl)'#10'  end;'#10'  TCustomControl = class(TWinControl)'#10'  end;'#10'implementation'#10'end.'#10).Replace(#10, CRLF), TEncoding.ASCII);
  TFile.WriteAllText(Path('lib\Vcl.ExtCtrls.pas'), ('unit Vcl.ExtCtrls;'#10'interface'#10'uses Vcl.Controls;'#10'type'#10'  TCustomPanel = class(TCustomControl)'#10'  end;'#10 +
    'implementation'#10'end.'#10).Replace(#10, CRLF), TEncoding.ASCII);
  TFile.WriteAllText(Path('lib\RzPanel.pas'), ('unit RzPanel;'#10'interface'#10'uses Vcl.Controls, Vcl.ExtCtrls;'#10'type'#10'  TFrameStyleEx = (fsNone, fsFlat, fsRaised);'#10 +
    '  TRzCustomPanel = class(TCustomPanel)'#10'  end;'#10'  TRzPanel = class(TRzCustomPanel)'#10'  private'#10'    FOuter: TFrameStyleEx;'#10'  published'#10'    property Align;'#10 +
    '    property Anchors;'#10'    property BorderOuter: TFrameStyleEx read FOuter write FOuter default fsRaised;'#10'    property BorderWidth;'#10'    property Padding;'#10 +
    '    property Color;'#10'    property TabOrder;'#10'  end;'#10'implementation'#10'end.'#10).Replace(#10, CRLF), TEncoding.ASCII);
  TFile.WriteAllText(Path('lib\cxGroupBox.pas'), ('unit cxGroupBox;'#10'interface'#10'uses Vcl.Controls;'#10'type'#10'  TcxGroupBox = class(TCustomControl)'#10'  published'#10 +
    '    property Align;'#10'    property TabOrder;'#10'  end;'#10'implementation'#10'end.'#10).Replace(#10, CRLF), TEncoding.ASCII);
  FLibrary:= Path('lib.sqlite');
  TDLEngine.Run(['index', Path('lib'), '--db', FLibrary], FWork);
end;

procedure TDLTV316ContainerTest.RaizePanelGoes;
begin
  MakeLibrary;
  Make(Obj('Box', 'TRzPanel', '40 48 300 200', 'BorderInner = fsFlat;BorderWidth = 3;Padding.Left = 5;TabOrder = 0',
    Obj('Upper', 'TPanel', '11 6 283 30', 'Align = alTop;TabOrder = 0') + Obj('Filler', 'TMemo', '11 36 283 158', 'Align = alClient;TabOrder = 1')), '', '');
  Run(['--apply', '--no-compile-gate'], 0);
  var Text:= TFile.ReadAllText(Path(FORM_FILE)).Replace(CRLF, #10);
  Assert.Contains(Text, 'object Upper: TPanel'#10'    Left = 51'#10'    Top = 54'#10'    Width = 283'#10'    Height = 30'#10'    TabOrder');
  Assert.Contains(Text, 'object Filler: TMemo'#10'    Left = 51'#10'    Top = 84'#10'    Width = 283'#10'    Height = 158'#10'    TabOrder');
end;

procedure TDLTV316ContainerTest.MissingNumberIsSaidOnce;
begin
  Make('object Box: TPanel'#10'  Left = 40'#10'  Top = 48'#10'  Width = 300'#10'  Height = 200'#10'  TabOrder = 0'#10'  object Head: TLabel'#10'    Left = 8'#10'    Top = 8'#10 +
    '    Height = 13'#10'  end'#10'end'#10, '', '');
  var Said:= Run(['--apply', '--no-compile-gate'], 2);
  Assert.Contains(Said, 'Width of Head is not in the file');
  Assert.DoesNotContain(Said, 'the place of Head is not known');
end;

procedure TDLTV316ContainerTest.SkinnedPanelIsRefused;
begin
  MakeLibrary;
  Refused(Obj('Box', 'TcxGroupBox', '40 48 300 200', 'TabOrder = 0', Obj('Ok', 'TButton', '8 20 60 25', 'TabOrder = 0')), 'the background and the inner margins of a TcxGroupBox come from its skin');
end;

initialization  RegisterClasses([TPanel, TGroupBox, TEdit, TLabel, TButton, TMemo, TListBox, TSplitter, TStatusBar]);
  TDUnitX.RegisterTestFixture(TDLTV316ContainerTest);

end.
