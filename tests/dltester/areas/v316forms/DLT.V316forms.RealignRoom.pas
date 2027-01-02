unit DLT.V316forms.RealignRoom;

/// <summary>form-realign makes a container larger when controls in it end outside (dfm-control-outside-parent, dfm-control-cut-at-open) and there is room around it; the VCL
/// then shows every control the finding was about.</summary>
/// <remarks>The forms are written by the test. A control whose name starts with Hit ends outside its parent before the repair. Category v316forms.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Plan, write, open, undo.</summary>
  [TestFixture]
  [Category('v316forms')]
  TDLTV316RealignRoomTest = class
  strict private
    FWork: string;
    FPlan: string;
    procedure AddForm(const pName, pHead, pBody: string; const pCode: string = '');
    function Realign(const pFolder: string; const pMore: TArray<string>): string;
    procedure Index(const pFolder: string);
  public
    /// <summary>Writes the forms, indexes them once and makes the preview.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The numbers of each container that has room around it.</summary>
    [Test]
    [TestCase('Stack', 'Stack|Table.Height: 100 -> 120', '|')]
    [TestCase('FromBelow', 'Below|Table.Height: 100 -> 120', '|')]
    [TestCase('FillGivesHeight', 'Fill|Table.Height: 100 -> 120', '|')]
    [TestCase('FillMoves', 'Fill|Memo.Height: 300 -> 280', '|')]
    [TestCase('NextOneMoves', 'Next|After.Top: 104 -> 124', '|')]
    [TestCase('Wider', 'Wide|Box.Width: 200 -> 220', '|')]
    [TestCase('TwoInOne', 'Two|Box.Height: 100 -> 120', '|')]
    [TestCase('TheOneAroundToo', 'Nested|Outer.Height: 110 -> 119', '|')]
    [TestCase('BehindALabelWithoutHeight', 'Label|Table.Height: 100 -> 136', '|')]
    [TestCase('OneMoreUnderIt', 'Under|Table.Height: 100 -> 120', '|')]
    [TestCase('CodeSetsTheOtherAxis', 'Wider|Table.Height: 100 -> 120', '|')]
    [TestCase('Splitted', 'Both|Table.Height: 100 -> 120', '|')]
    [TestCase('PageOfAPageControl', 'Page|Pages.Height: 200 -> 243', '|')]
    [TestCase('FillOfTheOtherPage', 'Page|Notes.Height: 172 -> 215', '|')]
    [TestCase('TiedOnTheOtherPage', 'Page|Last.Top: 140 -> 183', '|')]
    [TestCase('NextToThePageControl', 'Page|After.Top: 204 -> 247', '|')]
    [TestCase('PanelOnAPage', 'Inner|Pages.Height: 200 -> 224', '|')]
    [TestCase('PageWithDesignSize', 'Design|Pages.Height: 200 -> 243', '|')]
    [TestCase('TheDesignSizeToo', 'Design|Sheet.DesignSize (height): 172 -> 215', '|')]
    [TestCase('BothNumbersOfIt', 'Corner|Sheet.DesignSize (width): 292 -> 305', '|')]
    [TestCase('ThatOfTheOtherPage', 'Corner|Other.DesignSize (height): 172 -> 215', '|')]
    [TestCase('TiedToTheBottom', 'Tied|HitButton.Top: 90 -> 75', '|')]
    [TestCase('TiedIsTheMoveInside', 'Tied|repaired: inside', '|')]
    [TestCase('TiedToTheRight', 'Right|HitButton.Left: 145 -> 125', '|')]
    [TestCase('TiedToBothEdges', 'Shrinks|HitPanel.Height: 100 -> 92', '|')]
    [TestCase('WhatIsInItFollows', 'Shrinks|Foot.Top: 76 -> 68', '|')]
    [TestCase('MoreThanAQuarter', 'Quarter|Box.Height: 100 -> 148', '|')]
    [TestCase('NoRoomInside', 'Beside|Box.Height: 100 -> 115', '|')]
    [TestCase('PanelWithDesignSize', 'Framed|Box.DesignSize (height): 100 -> 115', '|')]
    [TestCase('TiedInsideFollows', 'Framed|Low.Top: 70 -> 85', '|')]
    [TestCase('DockedText', 'Head|Title.Height: 13 -> ', '|')]
    [TestCase('TheFillGives', 'Head|Memo.Top: 13 -> ', '|')]
    [TestCase('TextInADockedPanel', 'Bar|Title.Height: 13 -> ', '|')]
    [TestCase('FillWithAFillInIt', 'Filled|Inner.Height: 300 -> 280', '|')]
    [TestCase('TheFillGivesAPart', 'Partly|Rest.Top: 100 -> 120', '|')]
    [TestCase('AndBecomesSmallerByThatPart', 'Partly|Rest.Height: 40 -> 30', '|')]
    [TestCase('TheParentGrowsForTheRest', 'Partly|Within.Height: 140 -> 150', '|')]
    [TestCase('DockedIntoFreeRoom', 'Lone|Title.Width: 60 -> ', '|')]
    [TestCase('CustomAlignOnAPage', 'Custom|Pages.Height: 200 -> 243', '|')]
    procedure Grows(const pForm, pSaid: string);
    /// <summary>What is not repaired, with the reason: a fill that would lose more than a quarter or whose own controls would be cut, a control that is tied to the side or starts
    /// before the left edge, a page whose tabs can change their rows, the form without a limit, and a stack with a control of unknown size whose stored places are not those of the stack.</summary>
    [Test]
    [TestCase('FillTooSmall', 'Small|not repaired: the form would have to become', '|')]
    [TestCase('FillWouldCut', 'Cuts|not repaired: the change would make a new finding', '|')]
    [TestCase('PlacesOfAnOtherStack', 'Odd|not repaired: the size of a control of the stack is not known', '|')]
    [TestCase('CodeSetsThisAxis', 'Higher|not repaired: the code of uHigher.pas decides', '|')]
    [TestCase('FormTooSmallForAll', 'Drawn|not repaired: the form would have to become 54 px higher, and no limit', '|')]
    [TestCase('ALabelWithTheSizeOfItsTextFills', 'Words|Rest fills the rest of Within', '|')]
    [TestCase('CustomAlignWithItsEvent', 'Event|how HitLow (TPanel) is docked is not known', '|')]
    [TestCase('Left', 'Left|not repaired: it is tied to the left edge', '|')]
    [TestCase('PageWithRowsOfTabs', 'Rows|can put its tabs in other rows', '|')]
    [TestCase('PageControlFillsTheForm', 'Whole|not repaired: the form would have to become', '|')]
    [TestCase('Form', 'Open|not repaired: the form would have to become 13 px wider, and no limit', '|')]
    procedure Refuses(const pForm, pSaid: string);
    /// <summary>A container that code sizes has no finding, and a container with room for all none either.</summary>
    [Test] procedure SilentForms;
    /// <summary>With a limit the form grows.</summary>
    [Test] procedure FormGrowsUpToTheLimit;
    /// <summary>A form that was drawn larger than it is: with a limit it grows to the last control, and no control moves.</summary>
    [Test] procedure FormGrowsToWhatWasDrawn;
    /// <summary>--apply: the VCL shows every Hit control inside its parent; before it did not. --undo gives each form its old bytes.</summary>
    [Test] procedure WrittenFormsShowTheControls;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  DLT.OwnStation,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

type
  TOpenForm = class(TForm)
  end;

const
  AREA = 'v316room';
  APP = 'app';
  LIVE = 'live';
  LIBRARY_NAME = 'lib';
  EOL = #13#10;
  NO_BEVEL = 'BevelOuter = bvNone' + EOL;
  { a dialog does not grow: what ends outside is never seen }
  DIALOG = '  BorderStyle = bsDialog' + EOL;
  ALL_SIDES = 'Anchors = [akLeft, akTop, akRight, akBottom]' + EOL;
  SIZE = '  ClientWidth = 640' + EOL + '  ClientHeight = 400' + EOL;

function Control(const pName, pClass: string; const pPlace: TArray<Integer>; const pMore: string = ''): string;
const
  NAMES: array[0..3] of string = ('Left', 'Top', 'Width', 'Height');
begin
  Result:= Format('object %s: %s', [pName, pClass]) + EOL;
  for var I:= 0 to High(pPlace) do
    Result:= Result + Format('  %s = %d', [NAMES[I], pPlace[I]]) + EOL;
  Result:= Result + (if pMore = '' then '' else pMore + EOL) + 'end' + EOL;
end;

function Docked(const pName, pAlign: string; const pPlace: TArray<Integer>; const pBody: string = ''): string;
begin
  Result:= Control(pName, 'TPanel', pPlace, 'Align = ' + pAlign + EOL + NO_BEVEL + pBody);
end;

{ Three rows of 40 pixels in 100, behind pFirst, which is pUsed pixels high. pStep: the distance the file stores between two rows. }
function Table(const pFirst: string = ''; pUsed: Integer = 0; pStep: Integer = 40): string;
begin
  Result:= Docked('Table', 'alTop', [0, 0, 640, 100], pFirst + Docked('Row1', 'alTop', [0, pUsed, 640, 40]) + Docked('Row2', 'alTop', [0, pUsed + pStep, 640, 40]) +
    Docked('Row3', 'alTop', [0, pUsed + pStep + pStep, 640, 40], Control('HitThree', 'TEdit', [8, 8, 100, 30], 'AutoSize = False')));
end;

{ A label at the top without a stored height, as a cxLabel with AutoSize has it. }
function TopLabel: string;
begin
  Result:= Control('Title', 'TLabel', [0, 0], 'Align = alTop' + EOL + 'Caption = ''Rows''');
end;

function Box(const pPlace: TArray<Integer>; const pBody: string; const pName: string = 'Box'): string;
begin
  Result:= Control(pName, 'TPanel', pPlace, NO_BEVEL + pBody);
end;

function Button(const pName: string; pLeft, pTop: Integer; const pMore: string = ''): string;
begin
  Result:= Control(pName, 'TButton', [pLeft, pTop, 75, 25], pMore);
end;

{ A page control with the page Sheet and, with a pOther, a second page. }
function Pages(const pPlace: TArray<Integer>; const pBody: string; const pOther: string = ''; const pMore: string = ''): string;
begin
  Result:= Control('Pages', 'TPageControl', pPlace, 'ActivePage = Sheet' + EOL + pMore + 'object Sheet: TTabSheet' + EOL + '  Caption = ''One''' + EOL + pBody + 'end' + EOL +
    (if pOther = '' then '' else 'object Other: TTabSheet' + EOL + '  Caption = ''Two''' + EOL + pOther + 'end'));
end;

procedure TDLTV316RealignRoomTest.AddForm(const pName, pHead, pBody, pCode: string);
begin
  var Path:= TPath.Combine(FWork, APP + '\u' + pName);
  TFile.WriteAllText(Path + '.dfm', Format('object %s: T%0:s', [pName]) + EOL + '  Left = 0' + EOL + '  Top = 0' + EOL + pHead + SIZE + '  Font.Charset = DEFAULT_CHARSET' + EOL + '  Font.Height = -11' + EOL +
    '  Font.Name = ''Tahoma''' + EOL + '  Font.Style = []' + EOL + '  PixelsPerInch = 96' + EOL + '  TextHeight = 13' + EOL + pBody + 'end' + EOL);
  TFile.WriteAllText(Path + '.pas', Format('unit u%s;', [pName]) + EOL + 'interface' + EOL + 'uses System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;' + EOL + 'type' + EOL +
    Format('  T%s = class(TForm)', [pName]) + EOL + '    Table, Outer: TPanel;' + EOL + '    procedure FormCreate(Sender: TObject);' + EOL + '  end;' + EOL + 'implementation' + EOL +
    Format('procedure T%s.FormCreate(Sender: TObject);', [pName]) + EOL + 'begin' + EOL + pCode + 'end;' + EOL + 'end.' + EOL);
end;

procedure TDLTV316RealignRoomTest.Index(const pFolder: string);
begin
  Assert.AreEqual(0, Integer(TDLProcess.Run(TDLPaths.EngineExe, ['index', TPath.Combine(FWork, pFolder), '--db', TPath.Combine(FWork, pFolder + '.sqlite')], FWork).ExitCode), 'index ' + pFolder);
end;

function TDLTV316RealignRoomTest.Realign(const pFolder: string; const pMore: TArray<string>): string;
begin
  var Arguments: TArray<string>:= ['form-realign', '--db', TPath.Combine(FWork, pFolder + '.sqlite'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite')];
  var Answer:= TDLProcess.Run(TDLPaths.EngineExe, Arguments + pMore, FWork);
  Assert.AreEqual(0, Integer(Answer.ExitCode), Answer.StdOut + Answer.StdErr);
  Result:= Answer.StdOut;
end;

procedure TDLTV316RealignRoomTest.SetupFixture;
const
  MEMO = 'Align = alClient';
  LONG_TEXT = 'AutoSize = False' + EOL + 'WordWrap = True' + EOL + 'Caption = ''One two three four five six One two three four five six One two three four five six One two three four five six One two three four five six One two three four five six''' + EOL + 'Align = alTop';
  DESIGN = 'DesignSize = (' + EOL + '292' + EOL + '172)' + EOL;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.CreateDirectory(TPath.Combine(FWork, APP));
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\visualrealign\' + LIBRARY_NAME), TPath.Combine(FWork, LIBRARY_NAME));
  AddForm('Stack', DIALOG, Table);
  AddForm('Label', DIALOG, Table(TopLabel, 16));
  AddForm('Odd', DIALOG, Table(TopLabel, 16, 44));
  AddForm('Below', DIALOG, Docked('Table', 'alTop', [0, 0, 640, 100], Docked('Row1', 'alBottom', [0, 60, 640, 40]) + Docked('Row2', 'alBottom', [0, 20, 640, 40]) +
    Docked('Row3', 'alBottom', [0, -20, 640, 40], Control('HitThree', 'TEdit', [8, 8, 100, 30], 'AutoSize = False'))));
  AddForm('Fill', DIALOG, Table + Control('Memo', 'TMemo', [0, 100, 640, 300], MEMO));
  AddForm('Next', DIALOG, Box([0, 0, 300, 100], Button('HitButton', 8, 95)) + Button('After', 8, 104));
  AddForm('Wide', DIALOG, Box([0, 0, 200, 100], Button('HitButton', 145, 8)));
  AddForm('Two', DIALOG, Box([0, 0, 300, 100], Button('HitOne', 8, 85) + Button('HitTwo', 100, 95)));
  AddForm('Nested', DIALOG, Box([0, 0, 320, 110], Box([4, 0, 300, 100], Button('HitButton', 8, 90)), 'Outer'));
  AddForm('Both', DIALOG, Docked('Table', 'alTop', [0, 0, 640, 100], Docked('HitTop', 'alTop', [0, 0, 640, 60], Control('EdTop', 'TEdit', [8, 24, 100, 30], 'AutoSize = False')) +
    Docked('HitLow', 'alBottom', [0, 40, 640, 60], Control('EdLow', 'TEdit', [8, 8, 100, 30], 'AutoSize = False'))));
  AddForm('Small', DIALOG, Docked('Head', 'alTop', [0, 0, 640, 240]) + Docked('Table', 'alTop', [0, 240, 640, 100], Button('HitButton', 8, 125)) + Control('Memo', 'TMemo', [0, 340, 640, 60], MEMO));
  AddForm('Cuts', DIALOG, Table + Docked('Rest', 'alClient', [0, 100, 640, 300], Button('AtTheEnd', 8, 270)));
  AddForm('Tied', DIALOG, Box([0, 0, 300, 100], Button('HitButton', 8, 90, 'Anchors = [akLeft, akBottom]')));
  AddForm('Right', DIALOG, Box([0, 0, 200, 100], Button('HitButton', 145, 8, 'Anchors = [akTop, akRight]')));
  AddForm('Shrinks', DIALOG, Box([0, 0, 300, 100], Box([8, 8, 280, 100], ALL_SIDES + Docked('Foot', 'alBottom', [0, 76, 280, 24]), 'HitPanel')));
  AddForm('Quarter', DIALOG, Box([0, 0, 300, 100], Box([8, 8, 280, 140], ALL_SIDES, 'HitPanel')));
  AddForm('Beside', DIALOG, Box([0, 0, 300, 100], Button('Above', 8, 55) + Button('HitButton', 8, 90, 'Anchors = [akLeft, akBottom]')));
  AddForm('Framed', DIALOG, Box([0, 0, 300, 100], 'DesignSize = (' + EOL + '300' + EOL + '100)' + EOL + Button('HitButton', 8, 90) + Button('Low', 100, 70, 'Anchors = [akLeft, akBottom]')));
  AddForm('Head', DIALOG, Box([0, 0, 640, 200], Control('Title', 'TLabel', [0, 0, 640, 13], LONG_TEXT) + Control('Memo', 'TMemo', [0, 13, 640, 187], MEMO)));
  AddForm('Bar', DIALOG, Box([0, 0, 640, 200], Docked('Head', 'alTop', [0, 0, 640, 13], Control('Title', 'TLabel', [0, 0, 640, 13], LONG_TEXT)) + Control('Memo', 'TMemo', [0, 13, 640, 187], MEMO)));
  AddForm('Filled', DIALOG, Table + Docked('Rest', 'alClient', [0, 100, 640, 300], Control('Inner', 'TMemo', [0, 0, 640, 300], MEMO)));
  AddForm('Partly', DIALOG, Box([0, 0, 640, 140], Table + Docked('Rest', 'alClient', [0, 100, 640, 40], ''), 'Within'));
  AddForm('Words', DIALOG, Box([0, 0, 640, 140], Table + Control('Rest', 'TLabel', [0, 100, 640, 40], 'Align = alClient'), 'Within'));
  AddForm('Lone', DIALOG, Box([0, 0, 300, 40], Control('Title', 'TLabel', [0, 0, 60, 40], 'AutoSize = False' + EOL + 'Caption = ''One two three four five six''' + EOL + 'Align = alLeft')));
  AddForm('Custom', DIALOG, Pages([0, 0, 300, 200], Button('HitButton', 8, 190), Control('Notes', 'TMemo', [0, 24, 200, 140], 'Align = alCustom')));
  AddForm('Event', DIALOG, Box([0, 0, 320, 110], 'OnAlignPosition = PanelAlign' + EOL + Box([0, 0, 100, 40], 'Align = alCustom' + EOL, 'HitLow') + Box([4, 0, 300, 100], Button('HitButton', 8, 90), 'Within'), 'Outer'));
  AddForm('Drawn', DIALOG + '  DesignSize = (' + EOL + '    640' + EOL + '    400)' + EOL, Control('HitMemo', 'TMemo', [8, 8, 500, 412], 'Anchors = [akLeft, akTop, akBottom]') +
    Button('HitAdd', 540, 429, 'Anchors = [akRight, akBottom]') + Button('HitSave', 8, 429, 'Anchors = [akLeft, akBottom]'));
  AddForm('Left', DIALOG, Box([0, 0, 300, 100], Button('HitButton', -20, 8)));
  AddForm('Page', DIALOG, Pages([0, 0, 300, 200], Button('HitButton', 8, 190), Control('Notes', 'TMemo', [0, 0, 200, 172], 'Align = alLeft') +
    Button('Last', 210, 140, 'Anchors = [akLeft, akBottom]')) + Button('After', 8, 204));
  AddForm('Inner', DIALOG, Pages([0, 0, 300, 200], Box([0, 68, 280, 100], Button('HitButton', 8, 99))));
  AddForm('Design', DIALOG, Pages([0, 0, 300, 200], DESIGN + Button('HitButton', 8, 190) + Button('Last', 210, 140, 'Anchors = [akLeft, akBottom]')));
  AddForm('Corner', DIALOG, Pages([0, 0, 300, 200], DESIGN + Button('HitButton', 230, 190), DESIGN + Button('Last', 210, 140, 'Anchors = [akRight, akBottom]')));
  AddForm('Rows', DIALOG, Pages([0, 0, 300, 200], Button('HitButton', 230, 8), '', 'MultiLine = True' + EOL));
  AddForm('Whole', DIALOG, Pages([0, 0, 640, 400], Button('HitButton', 8, 390), '', 'Align = alClient' + EOL));
  AddForm('Open', '', Button('HitButton', 578, 8));
  AddForm('Code', DIALOG + '  OnCreate = FormCreate' + EOL, Table, '  Table.Height:= 200;' + EOL);
  AddForm('Under', DIALOG, Box([400, 0, 50, 90], '', 'Forgotten') + Table);
  AddForm('Wider', DIALOG + '  OnCreate = FormCreate' + EOL, Docked('Outer', 'alLeft', [0, 0, 300, 400], Table), '  Outer.Width:= 200;' + EOL);
  AddForm('Higher', DIALOG + '  OnCreate = FormCreate' + EOL, Docked('Outer', 'alTop', [0, 0, 640, 300], Table), '  Outer.Height:= 200;' + EOL);
  AddForm('Fits', DIALOG, Docked('Table', 'alTop', [0, 0, 640, 100], Docked('Row1', 'alTop', [0, 0, 640, 40]) + Docked('Row2', 'alTop', [0, 40, 640, 60], Button('OkButton', 8, 30))));
  Index(LIBRARY_NAME);
  Index(APP);
  FPlan:= Realign(APP, []);
end;

procedure TDLTV316RealignRoomTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ What a plan says about one form. }
function PartOf(const pPlan, pForm: string): string;
begin
  var At:= pPlan.IndexOf('\u' + pForm + '.dfm');
  Assert.IsTrue(At >= 0, pForm + ' has a finding: ' + pPlan);
  Result:= pPlan.Substring(At + 2);
  var Next:= Result.IndexOf('.dfm', pForm.Length + 5);
  if Next >= 0 then
    Result:= Result.Substring(0, Next);
end;

procedure TDLTV316RealignRoomTest.Grows(const pForm, pSaid: string);
begin
  Assert.Contains(PartOf(FPlan, pForm), pSaid);
end;

procedure TDLTV316RealignRoomTest.Refuses(const pForm, pSaid: string);
begin
  var Part:= PartOf(FPlan, pForm);
  Assert.Contains(Part, pSaid, True);
  Assert.DoesNotContain(Part, ' -> ');
end;

procedure TDLTV316RealignRoomTest.SilentForms;
begin
  for var Name in ['uCode.dfm', 'uFits.dfm'] do
    Assert.DoesNotContain(FPlan, Name);
  Assert.Contains(FPlan, 'uStack.dfm', 'control: the same table without the code');
end;

procedure TDLTV316RealignRoomTest.FormGrowsUpToTheLimit;
begin
  Assert.Contains(Realign(APP, ['--form', 'uOpen.dfm', '--max-client-width', '700']), 'form.ClientWidth: 640 -> 653');
  Assert.Contains(Realign(APP, ['--form', 'uOpen.dfm', '--max-client-width', '650']), 'more than the limit of 650');
end;

{ The Hit controls of a form that the VCL does not show whole: `HitOne HitTwo`. }
function CutOff(const pPath: string): string;

  { a control of the same parent on it counts; one behind it (Forgotten) does not, and neither does a page that is not open }
  function IsCut(const pOne: TControl): Boolean;
  begin
    var Area:= pOne.Parent.ClientRect;
    Result:= (pOne.Left < 0) or (pOne.Top < 0) or (pOne.Left + pOne.Width > Area.Right) or (pOne.Top + pOne.Height > Area.Bottom);
    for var I:= pOne.Parent.ControlCount - 1 downto 0 do
    begin
      var Other:= pOne.Parent.Controls[I];
      if Other = pOne then
        Break;
      Result:= Result or Other.Visible and Other.BoundsRect.IntersectsWith(pOne.BoundsRect);
    end;
    if not Result and (pOne.Parent.Parent <> nil) then
      Result:= IsCut(pOne.Parent);
  end;

begin
  Result:= '';
  var Source:= TStringStream.Create(TFile.ReadAllText(pPath).Replace('  OnCreate = FormCreate' + EOL, ''), TEncoding.ANSI);
  var Binary:= TMemoryStream.Create;
  var Form:= TOpenForm.CreateNew(nil);
  try
    ObjectTextToBinary(Source, Binary);
    Binary.Position:= 0;
    Binary.ReadComponent(Form);
    Form.Show;
    Application.ProcessMessages;
    for var I:= 0 to Form.ComponentCount - 1 do
      if (Form.Components[I] is TControl) and StartsStr('Hit', Form.Components[I].Name) and IsCut(TControl(Form.Components[I])) then
        Result:= (Result + ' ' + Form.Components[I].Name).Trim;
  finally
    Form.Free;
    Binary.Free;
    Source.Free;
  end;
end;

procedure TDLTV316RealignRoomTest.FormGrowsToWhatWasDrawn;
const
  DRAWN = 'drawn';
  FILE_NAME = '\uDrawn.dfm';
begin
  if TDLOwnStation.Delegated('DLT.V316forms.RealignRoom.TDLTV316RealignRoomTest.FormGrowsToWhatWasDrawn') then
    Exit;
  TDirectory.CreateDirectory(TPath.Combine(FWork, DRAWN));
  for var Ending in ['.dfm', '.pas'] do
    TFile.Copy(TPath.Combine(FWork, APP + '\uDrawn' + Ending), TPath.Combine(FWork, DRAWN + '\uDrawn' + Ending));
  Index(DRAWN);
  var Plan:= Realign(DRAWN, ['--apply', '--max-client-height', '500']);
  Assert.Contains(Plan, 'form.ClientHeight: 400 -> 454');
  Assert.Contains(Plan, 'form.DesignSize (height): 400 -> 454');
  for var Name in ['HitMemo.', 'HitAdd.', 'HitSave.'] do
    Assert.DoesNotContain(Plan, Name, 'nothing moves');
  Assert.AreEqual('', CutOff(FWork + '\' + DRAWN + FILE_NAME), Plan);
  Assert.AreEqual('HitMemo HitAdd HitSave', CutOff(FWork + '\' + APP + FILE_NAME), 'control: the form before');
end;

procedure TDLTV316RealignRoomTest.WrittenFormsShowTheControls;
begin
  if TDLOwnStation.Delegated('DLT.V316forms.RealignRoom.TDLTV316RealignRoomTest.WrittenFormsShowTheControls') then
    Exit;
  TDirectory.Copy(TPath.Combine(FWork, APP), TPath.Combine(FWork, LIVE));
  Index(LIVE);
  var Plan:= Realign(LIVE, ['--apply', '--max-client-width', '700']);
  var Written:= '';
  for var Path in TDirectory.GetFiles(TPath.Combine(FWork, LIVE), '*.dfm') do
  begin
    var Before:= TPath.Combine(FWork, APP + '\' + ExtractFileName(Path));
    if TFile.ReadAllText(Before) = TFile.ReadAllText(Path) then
      Continue;
    Written:= Written + ' ' + TPath.GetFileNameWithoutExtension(Path);
    Assert.AreEqual('', CutOff(Path), Path);
    if ContainsText(TFile.ReadAllText(Before), ': Hit') or ContainsText(TFile.ReadAllText(Before), ' Hit') then
      Assert.AreNotEqual('', CutOff(Before), 'control: ' + Before);
  end;
  Assert.AreEqual(' uBar uBelow uBeside uBoth uCorner uCustom uDesign uFill uFilled uFramed uHead uInner uLabel uLone uNested uNext uOpen uPage uPartly uQuarter uRight uShrinks uStack uTied uTwo uUnder uWide uWider', Written, Plan);
  Realign(LIVE, ['--undo']);
  for var Path in TDirectory.GetFiles(TPath.Combine(FWork, LIVE), '*.dfm') do
    Assert.AreEqual(TFile.ReadAllText(TPath.Combine(FWork, APP + '\' + ExtractFileName(Path))), TFile.ReadAllText(Path), Path);
end;

initialization
  System.Classes.RegisterClasses([TEdit, TMemo, TButton, TPanel, TPageControl, TTabSheet]);
  TDUnitX.RegisterTestFixture(TDLTV316RealignRoomTest);

end.
