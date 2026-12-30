unit DLT.V314ormcont.Container;

/// <summary>form-remove-container on tests\lint-project\removecontainer: the panel Box leaves the form and its controls stay where they stand.
/// The place of the controls is measured on the loaded form. Each refusal is the good project with one line changed.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>The verb form-remove-container.</summary>
  [TestFixture]
  [Category('v314ormcont')]
  TDLTV314ContainerTest = class
  strict private
    FWork: string;
    function Path(const pName: string): string;
    procedure Change(const pFile, pOld, pNew: string);
    procedure MakeIndex;
    function Run(const pMore: array of string; pExit: Integer): string;
    procedure RefusedWith(const pReason: string);
    function ApplyWithBuild(pExit: Integer): string;
  public
    /// <summary>Copies the project.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Removes the copy.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>The preview names the changes and writes nothing.</summary>
    [Test]
    procedure PreviewWritesNothing;
    /// <summary>The form file is the expected one, the unit lost its one line, and nothing else changed.</summary>
    [Test]
    procedure ObjectAndFieldGo;
    /// <summary>Each control of the loaded form is where it was, also after the form became larger; tab order and fonts are the same. Positive control:
    /// without the new numbers the controls are somewhere else.</summary>
    [Test]
    procedure ControlsStandWhereTheyStood;
    /// <summary>--undo gives both files their old bytes.</summary>
    [Test]
    procedure UndoGivesTheOldBytes;
    /// <summary>--undo writes nothing when a file was changed after the run.</summary>
    [Test]
    procedure UndoAfterAChangeIsRefused;
    /// <summary>With --project the program is built before and after the change, and both files are written when it still compiles.</summary>
    [Test]
    procedure ProjectIsBuilt;
    /// <summary>A unit whose use of the container the index does not know: the build fails, and both files have their old bytes.</summary>
    [Test]
    procedure FailedBuildWritesNothing;
    /// <summary>A file with bare line feeds and one with a byte order mark keep them.</summary>
    [Test]
    [TestCase('LineFeeds', 'True')]
    [TestCase('ByteOrderMark', 'False')]
    procedure BytesOutsideStay(pLineFeeds: Boolean);
    /// <summary>A panel without controls goes, and the tab order closes up.</summary>
    [Test]
    procedure EmptyPanelGoes;
    /// <summary>The controls of a group box in a panel go to the panel.</summary>
    [Test]
    procedure InnerContainerGoes;
    /// <summary>The JSON answer names the refusal with file and line, and --apply writes nothing then.</summary>
    [Test]
    procedure JsonNamesFileAndLine;
    /// <summary>Flags that do not fit together are a usage error.</summary>
    [Test]
    procedure WrongFlags;
    /// <summary>Without --name every container is judged.</summary>
    [Test]
    procedure ListOfAllContainers;
    /// <summary>A change of the unit that is no reason: the container still goes.</summary>
    /// <param name="pOld">Text of uMain.pas.</param>
    /// <param name="pNew">What stands there instead.</param>
    [Test]
    [TestCase('Comment', 'Lines.Clear;|Lines.Clear; // Box', '|')]
    [TestCase('OtherMember', 'Lines.Clear;|Lines.Visible:= Code.Enabled;', '|')]
    [TestCase('Compared', 'if Sender = Save then|if (Sender <> Save) and (Code = Sender) then', '|')]
    [TestCase('Self', 'Lines.Clear;|TTimer.Create(Self);', '|')]
    [TestCase('OwnPlace', 'Lines.Clear;|Left:= 3; Self.Top:= 5;', '|')]
    [TestCase('RectangleLeft', 'begin' + #13#10 + '  { the Box|var R: TRect;' + #13#10 + 'begin' + #13#10 + '  R.Left:= 1;' + #13#10 + '  { the Box', '|')]
    [TestCase('FormPlace', 'Lines.Clear;|var F: TForm:= Pick; F.Left:= Screen.Width - F.Width;', '|')]
    [TestCase('OtherColour', 'Lines.Clear;|Code.Color:= clRed; Tag:= Canvas.TextWidth(Caption);', '|')]
    [TestCase('NewControl', 'Lines.Clear;|TButton.Create(Self).Parent:= Self;', '|')]
    [TestCase('SelectNext', 'Lines.Clear;|SelectNext(ActiveControl, True, True);', '|')]
    procedure CodeThatDoesNotMatter(const pOld, pNew: string);
    /// <summary>A line of the unit that uses the container, or may.</summary>
    /// <param name="pNew">Stands in place of `Lines.Clear;`, line 38.</param>
    /// <param name="pReason">Part of the answer.</param>
    [Test]
    [TestCase('Container', 'Box.Hide;|uMain.pas:38  the code uses the container', '|')]
    [TestCase('Name', 'FindComponent(''Box'').Free;|uMain.pas:38  box stands in a string', '|')]
    [TestCase('Loop', 'Controls[0].Hide;|uMain.pas:38  the code goes through controls', '|')]
    [TestCase('Count', 'Tag:= ControlCount;|uMain.pas:38  the code uses controlcount', '|')]
    [TestCase('ChildPlace', 'Code.Left:= 3;|uMain.pas:38  the code uses left of code', '|')]
    [TestCase('ChildBounds', 'Self.Code.SetBounds(1, 2, 3, 4);|uMain.pas:38  the code uses setbounds of code', '|')]
    [TestCase('ChildParent', 'Code.Parent:= Self;|uMain.pas:38  the code uses parent of code', '|')]
    [TestCase('ChildHanded', 'FreeAndNil(Code);|uMain.pas:38  the code hands on code', '|')]
    [TestCase('ChildWith', 'with Code do Clear;|uMain.pas:38  the code hands on code', '|')]
    [TestCase('BareInWith', 'with TButton(Sender) do Left:= 4;|uMain.pas:38  the code uses left without a name', '|')]
    [TestCase('SenderPlace', '(Sender as TControl).Top:= 4;|uMain.pas:38  the code uses top of an object without a name', '|')]
    [TestCase('BaseClassPlace', 'var B: TButtonControl:= Pick; B.Left:= 3;|uMain.pas:38  the code uses left of b', '|')]
    [TestCase('FormColour', 'Color:= clRed;|uMain.pas:38  the code sets the colour around the container', '|')]
    [TestCase('Drawing', 'Self.Canvas.MoveTo(1, 2);|uMain.pas:38  the form draws on itself', '|')]
    [TestCase('ParentRead', 'Tag:= Before.Parent.Tag;|uMain.pas:38  the code asks for the Parent', '|')]
    [TestCase('FormHanded', 'Translate(Self);|uMain.pas:38  the form is handed to translate', '|')]
    [TestCase('ClassAsked', 'if Sender is TPanel then Exit;|uMain.pas:38  the code asks for the class tpanel', '|')]
    [TestCase('TabOrder', 'After.TabOrder:= 0;|uMain.pas:38  the code uses taborder', '|')]
    [TestCase('SelectNext', 'SelectNext(Code, True, False);|uMain.pas:38  the code uses SelectNext', '|')]
    [TestCase('Scaled', 'ScaleBy(5, 4);|uMain.pas:38  the code scales controls', '|')]
    [TestCase('Include', '{$I uMissing.inc}|uMain.pas:38  the include file uMissing.inc was not found', '|')]
    [TestCase('OtherBranch', '{$IFDEF NEVER}Box.Hide;{$ENDIF}|uMain.pas:38  the code uses the container', '|')]
    procedure CodeRefuses(const pNew, pReason: string);
    /// <summary>A line in another unit.</summary>
    /// <param name="pNew">Stands in place of `MainForm.Show;`, line 15 of uOther.pas.</param>
    /// <param name="pReason">Part of the answer.</param>
    [Test]
    [TestCase('Container', 'MainForm.Box.Hide;|uOther.pas:15  the code uses the container', '|')]
    [TestCase('ChildPlace', 'MainForm.Code.Left:= 1;|uOther.pas:15  the code uses left of code', '|')]
    [TestCase('Components', 'MainForm.Components[0].Free;|uOther.pas:15  the code uses components of the form', '|')]
    [TestCase('FormColour', 'MainForm.Color:= clRed;|uOther.pas:15  the code sets the colour around', '|')]
    [TestCase('With', 'with MainForm do Show;|uOther.pas:15  a with statement names the form', '|')]
    [TestCase('Heir', 'end; type THeir = class(TMainForm) end; begin|uOther.pas:15  a class inherits', '|')]
    procedure OtherUnitRefuses(const pNew, pReason: string);
    /// <summary>A new line among the properties of the container, line 22 of the form file.</summary>
    /// <param name="pLine">The line.</param>
    /// <param name="pReason">Part of the answer.</param>
    [Test]
    [TestCase('Align', 'Align = alTop|uMain.dfm:27  the container sets Align', '|')]
    [TestCase('Anchors', 'Anchors = [akTop, akRight]|uMain.dfm:27  the container sets Anchors', '|')]
    [TestCase('Event', 'OnClick = SaveClick|uMain.dfm:27  the container has an event', '|')]
    [TestCase('Hidden', 'Visible = False|uMain.dfm:27  the container sets Visible', '|')]
    [TestCase('Disabled', 'Enabled = False|uMain.dfm:27  the container sets Enabled', '|')]
    [TestCase('Hint', 'Hint = ''x''|uMain.dfm:27  the container sets Hint', '|')]
    [TestCase('ShowHint', 'ShowHint = True|uMain.dfm:27  the container sets ShowHint', '|')]
    [TestCase('Border', 'BorderStyle = bsSingle|uMain.dfm:27  the container sets BorderStyle', '|')]
    [TestCase('Kind', 'BevelKind = bkTile|uMain.dfm:27  the container sets BevelKind', '|')]
    [TestCase('TabStop', 'TabStop = True|uMain.dfm:27  the container sets TabStop', '|')]
    [TestCase('Cursor', 'Cursor = crHandPoint|uMain.dfm:27  the container sets Cursor', '|')]
    [TestCase('Tag', 'Tag = 3|uMain.dfm:27  the container sets Tag', '|')]
    [TestCase('Colour', 'Color = clWhite|uMain.dfm:27  the container has the colour clWhite', '|')]
    procedure PropertyRefuses(const pLine, pReason: string);
    /// <summary>A change elsewhere in the form file.</summary>
    /// <param name="pOld">Text of uMain.dfm; `+` stands for a new line and the blanks before a property inside the container.</param>
    /// <param name="pNew">What stands there instead.</param>
    /// <param name="pReason">Part of the answer.</param>
    [Test]
    [TestCase('Scale', 'PixelsPerInch = 96|PixelsPerInch = 120|uMain.dfm:13  the form was saved at 120', '|')]
    [TestCase('Mirror', 'PixelsPerInch = 96|BiDiMode = bdRightToLeft|uMain.dfm:13  the form sets BiDiMode', '|')]
    [TestCase('Scrolls', 'PixelsPerInch = 96|AutoScroll = True|uMain.dfm:13  the form sets AutoScroll', '|')]
    [TestCase('Paints', 'PixelsPerInch = 96|OnPaint = SaveClick|uMain.dfm:13  the form sets OnPaint', '|')]
    [TestCase('Clicks', 'PixelsPerInch = 96|OnClick = SaveClick|uMain.dfm:13  the form has OnClick', '|')]
    [TestCase('Link', 'PixelsPerInch = 96|ActiveControl = Box|uMain.dfm:13  MainForm.ActiveControl names the container', '|')]
    [TestCase('Stored', 'Interval = 9|Names.Strings = (''Box.Width'')|a string of Ticker.Names.Strings can stand for the container', '|')]
    [TestCase('Inherited', 'object MainForm|inherited MainForm|the form inherits from another form', '|')]
    [TestCase('ChildAlign', 'Width = 49+|Width = 49+Align = alTop+|uMain.dfm:40  Title gets its place from Align', '|')]
    [TestCase('ChildOutside', 'Left = 270|Left = 281|uMain.dfm:56  Dot reaches over the edge of the container', '|')]
    [TestCase('Group', 'object Dot: TShape+|object Dot: TSpeedButton+GroupIndex = 1+|uMain.dfm:57  Dot has a GroupIndex', '|')]
    [TestCase('Unknown', 'object Dot: TShape|object Dot: TStrange|uMain.dfm:56  the class TStrange of Dot is not known', '|')]
    [TestCase('Overlap', 'Top = 48|Top = 20|Before and the container overlap', '|')]
    [TestCase('TabTwice', 'TabOrder = 3|TabOrder = 2|the tab order inside the container is not clear', '|')]
    [TestCase('TabTwiceBeside', 'TabOrder = 0|TabOrder = 1|the tab order beside the container is not clear', '|')]
    [TestCase('HalfAFont', 'Font.Color = clMaroon|Font.Quality = fqDraft|the font of the container is not written in full', '|')]
    [TestCase('AtTheEdge', 'Left = 40|Left = 240|uMain.dfm:22  the container reaches over the edge of its parent', '|')]
    procedure FormRefuses(const pOld, pNew, pReason: string);
    /// <summary>A radio button takes its group from its parent.</summary>
    [Test]
    procedure RadioButtonRefuses;
    /// <summary>A form that inherits this one is named.</summary>
    [Test]
    procedure HeirRefuses;
    /// <summary>A project with a class TPanel of its own.</summary>
    [Test]
    procedure OwnPanelClassRefuses;
    /// <summary>A binary form file is refused.</summary>
    [Test]
    procedure BinaryRefuses;
    /// <summary>A file that is newer than the index is refused.</summary>
    [Test]
    procedure OldIndexRefuses;
    /// <summary>The field shares its line with another one.</summary>
    [Test]
    procedure SharedFieldRefuses;
    /// <summary>A comment on the line of the field would go with it.</summary>
    [Test]
    procedure CommentOfTheFieldRefuses;
    /// <summary>Another panel has no field, so Delphi finds TPanel only through the field that would go.</summary>
    [Test]
    procedure LastFieldOfTheClassRefuses;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.SysUtils,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v314ormcont';
  FORM_FILE = 'src\uMain.dfm';
  UNIT_FILE = 'src\uMain.pas';
  OTHER_FILE = 'src\uOther.pas';
  PROJECT_FILE = 'src\RemoveContainer.dproj';
  PROJECT_DB = 'src\_D-RAG\RemoveContainer.sqlite';
  CAN_GO = 'CAN GO';
  FIELD = '    Box: TPanel;'#13#10;
  INSIDE = #13#10'      ';

type
  TNoEvents = class
    procedure Find(pReader: TReader; const pName: string; var pAddress: Pointer; var pError: Boolean);
  end;

  TOpenControl = class(TControl);

procedure TNoEvents.Find(pReader: TReader; const pName: string; var pAddress: Pointer; var pError: Boolean);
begin
  pAddress:= nil;
  pError:= False;
end;

procedure AddPlaces(pForm: TForm; pParent: TWinControl; const pStage: string; pLines: TStrings);
begin
  for var I:= 0 to pParent.ControlCount - 1 do
  begin
    var Control:= pParent.Controls[I];
    var Place:= pParent.ClientToScreen(Point(Control.Left, Control.Top)) - pForm.ClientToScreen(Point(0, 0));
    var Font:= TOpenControl(Control).Font;
    var Text:= '';
    if not (Control is TShape) then { a shape draws no text, and its font cannot be written in a form file }
      Text:= Format(' %s %d %d %d', [Font.Name, Font.Height, Font.Color, Byte(Font.Style)]);
    if Control.Name <> 'Box' then
      pLines.Add(Format('%s %s: %d,%d %dx%d%s', [pStage, Control.Name, Place.X, Place.Y, Control.Width, Control.Height, Text]));
    if Control is TWinControl then
      AddPlaces(pForm, TWinControl(Control), pStage, pLines);
  end;
end;

{ Where the controls of a form file stand once Delphi has loaded it: as it opens, and made larger. }
function PlacesOf(const pFile: string): string;
begin
  var Lines:= TStringList.Create;
  var Text:= TBytesStream.Create(TFile.ReadAllBytes(pFile));
  var Binary:= TMemoryStream.Create;
  var Events:= TNoEvents.Create;
  var Form:= TForm.CreateNew(nil);
  try
    ObjectTextToBinary(Text, Binary);
    Binary.Position:= 0;
    var Reader:= TReader.Create(Binary, 4096);
    try
      Reader.OnFindMethod:= Events.Find;
      Reader.ReadRootComponent(Form);
    finally
      Reader.Free;
    end;
    Form.HandleNeeded;
    AddPlaces(Form, Form, 'open', Lines);
    var Order:= TList.Create;
    try
      Form.GetTabOrderList(Order);
      var Stop:= 0;
      for var Item in Order do
        if TControl(Item).Name <> 'Box' then
        begin
          Inc(Stop); { the lines are sorted }
          Lines.Add(Format('tab %.2d %s', [Stop, TControl(Item).Name]));
        end;
    finally
      Order.Free;
    end;
    Form.ClientWidth:= Form.ClientWidth + 100;
    Form.ClientHeight:= Form.ClientHeight + 60;
    AddPlaces(Form, Form, 'larger', Lines);
    Lines.Sort;
    Result:= Lines.Text;
  finally
    Form.Free;
    Events.Free;
    Binary.Free;
    Text.Free;
    Lines.Free;
  end;
end;

{ One character per byte, so a byte order mark and line ends count. }
function BytesOf(const pFile: string): string;
begin
  var Bytes:= TFile.ReadAllBytes(pFile);
  SetLength(Result, Length(Bytes));
  for var I:= 0 to High(Bytes) do
    Result[I + 1]:= Char(Bytes[I]);
end;

function TDLTV314ContainerTest.Path(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

{ The text must be there once at least: a case that changes nothing would prove nothing. Only the first place changes. }
procedure TDLTV314ContainerTest.Change(const pFile, pOld, pNew: string);
begin
  var Text:= TFile.ReadAllText(Path(pFile));
  Assert.Contains(Text, pOld);
  TFile.WriteAllText(Path(pFile), StringReplace(Text, pOld, pNew, []), TEncoding.ASCII);
end;

procedure TDLTV314ContainerTest.MakeIndex;
begin
  TDLEngine.Run(['index', Path('src'), '--db', Path('app.sqlite')], FWork);
end;

{ Box of uMain. }
function TDLTV314ContainerTest.Run(const pMore: array of string; pExit: Integer): string;
begin
  var Arguments: TArray<string>:= ['form-remove-container', '--db', Path('app.sqlite'), '--library-db', 'none', '--form', 'uMain.dfm', '--name', 'Box'];
  for var Argument in pMore do
    Arguments:= Arguments + [Argument];
  var Answer:= TDLEngine.Run(Arguments, FWork);
  Assert.AreEqual(pExit, Integer(Answer.ExitCode), Answer.Both);
  Result:= Answer.StdOut;
end;

procedure TDLTV314ContainerTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\removecontainer'), FWork);
  Change(FORM_FILE, '  object Ticker: TTimer', '  object Ticker: TTimer'#13#10'    Interval = 9');
  Change('expected\uMain.dfm', '  object Ticker: TTimer', '  object Ticker: TTimer'#13#10'    Interval = 9');
end;

procedure TDLTV314ContainerTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV314ContainerTest.PreviewWritesNothing;
begin
  MakeIndex;
  var Form:= TFile.ReadAllText(Path(FORM_FILE));
  var Source:= TFile.ReadAllText(Path(UNIT_FILE));
  var Said:= Run([], 0);
  Assert.Contains(Said, 'Box: TPanel in the form, 7 control(s) inside  ' + CAN_GO);
  Assert.Contains(Said, 'line 63  Code.Left: 80 -> 120');
  Assert.Contains(Said, 'Code.Anchors: [akLeft,akTop,akRight] goes, the default stays');
  Assert.Contains(Said, 'After.TabOrder: 2 -> 5');
  Assert.Contains(Said, 'Title.Font.Height: new, -19');
  Assert.Contains(Said, 'its caption goes with it');
  Assert.Contains(Said, 'preview: nothing written');
  Said:= Run(['--preview-json'], 0);
  Assert.Contains(Said, 'refactor-preview/1');
  Assert.Contains(Said, 'uMain.pas');
  Assert.AreEqual(Form, TFile.ReadAllText(Path(FORM_FILE)));
  Assert.AreEqual(Source, TFile.ReadAllText(Path(UNIT_FILE)));
end;

procedure TDLTV314ContainerTest.ObjectAndFieldGo;
begin
  MakeIndex;
  var Source:= TFile.ReadAllText(Path(UNIT_FILE));
  Run(['--apply', '--no-compile-gate'], 0);
  Assert.AreEqual(TFile.ReadAllText(Path('expected\uMain.dfm')), TFile.ReadAllText(Path(FORM_FILE)));
  Assert.AreEqual(Source.Replace(FIELD, ''), TFile.ReadAllText(Path(UNIT_FILE)));
end;

procedure TDLTV314ContainerTest.ControlsStandWhereTheyStood;
begin
  MakeIndex;
  var Before:= PlacesOf(Path(FORM_FILE));
  Assert.Contains(Before, 'open Code: 120,84 200x31 Tahoma -19');
  Assert.Contains(Before, 'larger Code: 120,84 200x31');
  Run(['--apply', '--no-compile-gate'], 0);
  Assert.AreEqual(Before, PlacesOf(Path(FORM_FILE)));
  Change(FORM_FILE, 'Left = 120', 'Left = 80');
  Assert.AreNotEqual(Before, PlacesOf(Path(FORM_FILE)), 'control: the measurement sees a wrong number');
end;

procedure TDLTV314ContainerTest.UndoGivesTheOldBytes;
begin
  MakeIndex;
  var Form:= TFile.ReadAllText(Path(FORM_FILE));
  var Source:= TFile.ReadAllText(Path(UNIT_FILE));
  Run(['--apply', '--no-compile-gate'], 0);
  Assert.AreNotEqual(Form, TFile.ReadAllText(Path(FORM_FILE)));
  var Answer:= TDLEngine.Run(['form-remove-container', '--db', Path('app.sqlite'), '--undo'], FWork);
  Assert.AreEqual(0, Integer(Answer.ExitCode), Answer.Both);
  Assert.AreEqual(Form, TFile.ReadAllText(Path(FORM_FILE)));
  Assert.AreEqual(Source, TFile.ReadAllText(Path(UNIT_FILE)));
  Answer:= TDLEngine.Run(['form-remove-container', '--db', Path('app.sqlite'), '--undo'], FWork);
  Assert.AreEqual(1, Integer(Answer.ExitCode), 'only once');
end;

procedure TDLTV314ContainerTest.UndoAfterAChangeIsRefused;
begin
  MakeIndex;
  Run(['--apply', '--no-compile-gate'], 0);
  Change(UNIT_FILE, 'unit uMain;', 'unit uMain; ');
  var Form:= TFile.ReadAllText(Path(FORM_FILE));
  var Answer:= TDLEngine.Run(['form-remove-container', '--db', Path('app.sqlite'), '--undo'], FWork);
  Assert.AreEqual(1, Integer(Answer.ExitCode), Answer.Both);
  Assert.Contains(Answer.StdErr, 'was changed after the run');
  Assert.AreEqual(Form, TFile.ReadAllText(Path(FORM_FILE)), 'no half undo');
end;

{ On the project of the copy, with its own index. }
function TDLTV314ContainerTest.ApplyWithBuild(pExit: Integer): string;
begin
  var Answer:= TDLEngine.Run(['form-remove-container', '--project', Path(PROJECT_FILE), '--library-db', 'none', '--form', 'uMain.dfm', '--name', 'Box', '--apply'], FWork);
  Assert.AreEqual(pExit, Integer(Answer.ExitCode), Answer.Both);
  Result:= Answer.Both;
end;

procedure TDLTV314ContainerTest.ProjectIsBuilt;
begin
  TDirectory.CreateDirectory(Path('src\_D-RAG'));
  TDLEngine.Run(['index', '--project', Path(PROJECT_FILE), '--db', Path(PROJECT_DB), '--library-db', 'none'], FWork);
  Assert.Contains(ApplyWithBuild(0), 'compile gate: build');
  Assert.AreEqual(TFile.ReadAllText(Path('expected\uMain.dfm')), TFile.ReadAllText(Path(FORM_FILE)));
end;

procedure TDLTV314ContainerTest.FailedBuildWritesNothing;
const
  HIDDEN_FILE = 'more\uHidden.pas';
begin
  Change(OTHER_FILE, '  uMain;', '  uMain, uHidden;');
  var Hidden:= TFile.ReadAllText(Path(HIDDEN_FILE));
  TFile.Delete(Path(HIDDEN_FILE)); { the index never sees it }
  TDirectory.CreateDirectory(Path('src\_D-RAG'));
  TDLEngine.Run(['index', '--project', Path(PROJECT_FILE), '--db', Path(PROJECT_DB), '--library-db', 'none'], FWork);
  TFile.WriteAllText(Path(HIDDEN_FILE), Hidden, TEncoding.ASCII);
  var Form:= BytesOf(Path(FORM_FILE));
  var Source:= BytesOf(Path(UNIT_FILE));
  Assert.Contains(ApplyWithBuild(1), 'REFUSED (');
  Assert.AreEqual(Form, BytesOf(Path(FORM_FILE)));
  Assert.AreEqual(Source, BytesOf(Path(UNIT_FILE)));
end;

procedure TDLTV314ContainerTest.BytesOutsideStay(pLineFeeds: Boolean);
begin
  for var Name in [FORM_FILE, UNIT_FILE, 'expected\uMain.dfm'] do
  begin
    var Text:= TFile.ReadAllText(Path(Name));
    if pLineFeeds then
      TFile.WriteAllBytes(Path(Name), TEncoding.ASCII.GetBytes(Text.Replace(#13#10, #10)))
    else
      TFile.WriteAllText(Path(Name), Text.Replace('Caption = ''Title''', 'Caption = ''T'#$00EF'tle''').Replace('Lines.Clear;', 'Lines.Text:= '''#$00EF''';'), TEncoding.UTF8);
  end;
  MakeIndex;
  Run(['--apply', '--no-compile-gate'], 0);
  Assert.AreEqual(BytesOf(Path('expected\uMain.dfm')), BytesOf(Path(FORM_FILE)));
end;

procedure TDLTV314ContainerTest.EmptyPanelGoes;
const
  EMPTY = '  object Rule: TPanel'#13#10'    Left = 400'#13#10'    Top = 280'#13#10'    Width = 60'#13#10'    Height = 2'#13#10'    TabOrder = 0'#13#10'  end'#13#10;
begin
  Change(FORM_FILE, 'TabOrder = 0', 'TabOrder = 3');
  Change(FORM_FILE, '  object Before: TEdit', EMPTY + '  object Before: TEdit');
  Change(UNIT_FILE, '    Before: TEdit;', '    Rule: TPanel;'#13#10'    Before: TEdit;');
  MakeIndex;
  var Answer:= TDLEngine.Run(['form-remove-container', '--db', Path('app.sqlite'), '--library-db', 'none', '--form', 'uMain', '--name', 'Rule', '--apply', '--no-compile-gate'], FWork);
  Assert.AreEqual(0, Integer(Answer.ExitCode), Answer.Both);
  Assert.Contains(Answer.StdOut, 'Before.TabOrder: 3 -> 2');
  Assert.Contains(Answer.StdOut, 'Box.TabOrder: 1 -> 0');
  Assert.DoesNotContain(TFile.ReadAllText(Path(FORM_FILE)), 'object Rule:');
end;

procedure TDLTV314ContainerTest.InnerContainerGoes;
begin
  MakeIndex;
  var Before:= PlacesOf(Path(FORM_FILE));
  var Answer:= TDLEngine.Run(['form-remove-container', '--db', Path('app.sqlite'), '--library-db', 'none', '--form', 'uMain', '--name', 'Inner', '--apply', '--no-compile-gate'], FWork);
  Assert.AreEqual(0, Integer(Answer.ExitCode), Answer.Both);
  Assert.Contains(Answer.StdOut, 'Flag.Left: 16 -> 24');
  Assert.Contains(Answer.StdOut, 'Flag.Anchors: [akTop,akRight] goes');
  var After:= PlacesOf(Path(FORM_FILE));
  for var Line in Before.Split([#13#10]) do
    if (Line <> '') and not Line.StartsWith('tab') and not Line.Contains('Inner') then
      Assert.Contains(After, Line);
end;

procedure TDLTV314ContainerTest.JsonNamesFileAndLine;
begin
  Change(UNIT_FILE, 'Lines.Clear;', 'Box.Hide;');
  MakeIndex;
  var Form:= TFile.ReadAllText(Path(FORM_FILE));
  var Root:= TJSONObject.ParseJSONValue(Run(['--apply', '--no-compile-gate', '--json'], 2));
  try
    Assert.AreEqual('form-remove-container/1', Root.GetValue<string>('schema'));
    Assert.IsFalse(Root.GetValue<Boolean>('applied'));
    Assert.AreEqual(38, Root.GetValue<Integer>('containers[0].reasons[0].line'));
    Assert.EndsWith('uMain.pas', Root.GetValue<string>('containers[0].reasons[0].file'));
  finally
    Root.Free;
  end;
  Assert.AreEqual(Form, TFile.ReadAllText(Path(FORM_FILE)));
end;

procedure TDLTV314ContainerTest.WrongFlags;
begin
  MakeIndex;
  Run(['--apply'], 2); { no project to build, and no word that it need not be built }
  Run(['--apply', '--undo'], 2);
  Run(['--apply', '--preview-json'], 2);
  Run(['--no-compile-gate'], 2);
  Run(['--colour', 'red'], 3);
  Assert.AreEqual(2, Integer(TDLEngine.Run(['form-remove-container', '--db', Path('app.sqlite'), '--apply', '--no-compile-gate'], FWork).ExitCode));
end;

procedure TDLTV314ContainerTest.ListOfAllContainers;
begin
  Change(UNIT_FILE, 'Lines.Clear;', 'Inner.Hide;');
  MakeIndex;
  var Answer:= TDLEngine.Run(['form-remove-container', '--db', Path('app.sqlite'), '--library-db', 'none'], FWork);
  Assert.AreEqual(0, Integer(Answer.ExitCode), Answer.Both);
  Assert.Contains(Answer.StdOut, 'containers: 2, 1 can go, 1 refused');
end;

procedure TDLTV314ContainerTest.CodeThatDoesNotMatter(const pOld, pNew: string);
begin
  Change(UNIT_FILE, pOld, pNew);
  MakeIndex;
  Assert.Contains(Run([], 0), CAN_GO);
end;

procedure TDLTV314ContainerTest.RefusedWith(const pReason: string);
begin
  MakeIndex;
  var Form:= TFile.ReadAllBytes(Path(FORM_FILE));
  var Source:= TFile.ReadAllText(Path(UNIT_FILE));
  Assert.Contains(Run(['--apply', '--no-compile-gate'], 2), pReason);
  Assert.AreEqual(TEncoding.ANSI.GetString(Form), TEncoding.ANSI.GetString(TFile.ReadAllBytes(Path(FORM_FILE))));
  Assert.AreEqual(Source, TFile.ReadAllText(Path(UNIT_FILE)));
end;

procedure TDLTV314ContainerTest.CodeRefuses(const pNew, pReason: string);
begin
  Change(UNIT_FILE, 'Lines.Clear;', pNew);
  RefusedWith(pReason);
end;

procedure TDLTV314ContainerTest.OtherUnitRefuses(const pNew, pReason: string);
begin
  Change(OTHER_FILE, 'MainForm.Show;', pNew);
  RefusedWith(pReason);
end;

procedure TDLTV314ContainerTest.PropertyRefuses(const pLine, pReason: string);
begin
  Change(FORM_FILE, '    BevelOuter = bvLowered', '    ' + pLine);
  RefusedWith(pReason);
end;

procedure TDLTV314ContainerTest.FormRefuses(const pOld, pNew, pReason: string);
begin
  Change(FORM_FILE, pOld.Replace('+', INSIDE), pNew.Replace('+', INSIDE));
  RefusedWith(pReason);
end;

procedure TDLTV314ContainerTest.RadioButtonRefuses;
begin
  Change(FORM_FILE, 'object Save: TButton', 'object Save: TRadioButton');
  Change(UNIT_FILE, 'Save: TButton', 'Save: TRadioButton');
  RefusedWith('Save is a radio button');
end;

procedure TDLTV314ContainerTest.HeirRefuses;
begin
  TFile.WriteAllText(Path('src\uHeir.pas'), 'unit uHeir;'#13#10'interface'#13#10'uses uMain;'#13#10'type'#13#10'  THeirForm = class(TMainForm)'#13#10'  end;'#13#10 +
    'implementation'#13#10'{$R *.dfm}'#13#10'end.'#13#10);
  TFile.WriteAllText(Path('src\uHeir.dfm'), 'inherited HeirForm: THeirForm'#13#10'  Caption = ''Heir'''#13#10'end'#13#10);
  RefusedWith('uHeir.dfm inherits this form or holds it as a frame');
end;

procedure TDLTV314ContainerTest.OwnPanelClassRefuses;
begin
  Change(OTHER_FILE, 'procedure ShowMain;', 'type'#13#10'  TPanel = class(TObject)'#13#10'  end;'#13#10#13#10'procedure ShowMain;');
  RefusedWith('uOther.pas of the project declares a TPanel of its own');
end;

procedure TDLTV314ContainerTest.BinaryRefuses;
begin
  var Text:= TBytesStream.Create(TFile.ReadAllBytes(Path(FORM_FILE)));
  var Binary:= TFileStream.Create(Path(FORM_FILE), fmCreate);
  try
    ObjectTextToResource(Text, Binary);
  finally
    Binary.Free;
    Text.Free;
  end;
  RefusedWith('uMain.dfm: a binary DFM is not written');
end;

procedure TDLTV314ContainerTest.OldIndexRefuses;
begin
  MakeIndex;
  Change(OTHER_FILE, 'MainForm.Show;', 'MainForm.Hide;  ');
  Assert.Contains(Run(['--apply', '--no-compile-gate'], 2), 'uOther.pas:1  the file is newer than the index');
end;

procedure TDLTV314ContainerTest.SharedFieldRefuses;
begin
  Change(UNIT_FILE, FIELD, '    Box, Second: TPanel;'#13#10);
  RefusedWith('shares its type with other fields');
end;

procedure TDLTV314ContainerTest.CommentOfTheFieldRefuses;
begin
  Change(UNIT_FILE, FIELD, FIELD.Replace(#13#10, ' // the frame'#13#10));
  RefusedWith('shares its line with other text');
end;

procedure TDLTV314ContainerTest.LastFieldOfTheClassRefuses;
begin
  Change(FORM_FILE, 'object Inner: TGroupBox', 'object Inner: TPanel');
  Change(UNIT_FILE, '    Inner: TGroupBox;'#13#10, '');
  RefusedWith('Inner has no field, and Delphi finds its class through the field of the container');
end;

initialization
  RegisterClasses([TPanel, TGroupBox, TEdit, TLabel, TButton, TShape, TMemo, TCheckBox, TTimer]);
  TDUnitX.RegisterTestFixture(TDLTV314ContainerTest);

end.
