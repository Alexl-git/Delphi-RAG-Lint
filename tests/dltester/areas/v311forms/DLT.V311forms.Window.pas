unit DLT.V311forms.Window;

/// <summary>dfm-control-outside-parent for a window whose form file stores the outer size: the frame of Windows 10 and 11 takes more room than that of the
/// Windows the form was drawn on.</summary>
/// <remarks>The room is compared with windows the VCL makes, on a desktop of their own. Category v311forms.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The room, and what the rule says.</summary>
  [TestFixture]
  [Category('v311forms')]
  TDLTV311WindowTest = class
  strict private
    FWork, FAll: string;
    procedure AddForm(const pName, pHead, pBody: string);
    function Realign(const pForm: string; const pMore: TArray<string>): string;
  public
    /// <summary>Writes and indexes the forms, then runs the rule once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Six border styles, each with and without a menu: the room the model gives is the client area of the real window. Of a window without a sizing
    /// frame a program of this compiler has 10 x 10 pixels less.</summary>
    [Test] procedure RoomAsTheVcl;
    /// <summary>A button of a form: what is said about it. '' = nothing.</summary>
    /// <param name="pButton">The button. Its name tells the case.</param>
    /// <param name="pSaid">A part of the message.</param>
    [TestCase('InPanel', 'CutInPanel|CutInPanel (TButton) is cut off when the window opens: 6 px past the right edge of LowPanel (TPanel). The file stores the outer size, 640 x 427 px, of which Windows 10 and 11 leave 624 x 388 px inside: 8 px less in width and 12 px less in height than the form was drawn with.', '|')]
    [TestCase('Near', 'NearInPanel|NearInPanel (TButton) is too close to the border when the window opens: 3 px from the right edge of LowPanel', '|')]
    [TestCase('Enough', 'EnoughInPanel|', '|')]
    [TestCase('NotFollowing', 'InLeftPanel|', '|')]
    [TestCase('Moved', 'MovedInCode|', '|')]
    [TestCase('Edit', 'EditInPanel|', '|')]
    [TestCase('Scrolls', 'OnScrolling|OnScrolling (TButton) makes the window open with scroll bars: 6 px past the right edge and 10 px past the bottom edge of ScrollForm', '|')]
    [TestCase('TiedScrolls', 'TiedOnScrolling|TiedOnScrolling (TButton) is cut off when the window opens: 10 px past the bottom edge', '|')]
    [TestCase('OldFile', 'OnOld|OnOld (TButton) is cut off when the window opens, or an old Delphi shows scroll bars: 6 px past the right edge', '|')]
    [TestCase('OldFileSays', 'OnOld|up to 8 px less in width and 12 px less in height than Windows XP left', '|')]
    [TestCase('OldTied', 'TiedOnOld|', '|')]
    [TestCase('OtherDesignSize', 'TiedElsewhere|', '|')]
    [TestCase('Range', 'OnRange|OnRange (TButton) makes the window open with scroll bars: 10 px past the bottom edge', '|')]
    [TestCase('Menu', 'OnMenu|is cut off when the window opens, or an old Delphi shows scroll bars: 7 px past the bottom edge', '|')]
    [TestCase('MenuWithoutItem', 'OnEmptyMenu|', '|')]
    [TestCase('TiedInPage', 'TiedInPage|', '|')]
    [TestCase('InPage', 'InPage|InPage (TButton) is cut off when the window opens: 6 px past the right edge', '|')]
    [TestCase('ClientSize', 'OnClient|', '|')]
    [TestCase('Maximised', 'OnMaximised|', '|')]
    [TestCase('SizedByCode', 'OnSized|', '|')]
    [TestCase('DrawnToday', 'OnToday|', '|')]
    procedure Said(const pButton, pSaid: string);
    /// <summary>The option border_distance: 0 takes away what is only close.</summary>
    [Test] procedure DistanceIsAnOption;
    /// <summary>form-realign gives the window the pixels its frame took: a preview first, then the files; the finding is gone, no control has moved, and
    /// --undo gives the old bytes back.</summary>
    [Test] procedure RealignEnlargesTheWindow;
    /// <summary>A form with a largest size is refused, with the reason.</summary>
    [Test] procedure RealignRefusesALimit;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Menus,
  DLT.OwnStation,
  DLT.Paths,
  DLT.Process,
  DLT.V300FormV1.Classes,
  DLT.WorkDir,
  DRagLint.Report.FormTree,
  DRagLint.Visual.Merge,
  DRagLint.Visual.Model,
  DRagLint.Visual.WindowSize;

const
  AREA = 'v311window';
  APP = 'app';
  LIBRARY_NAME = 'lib';
  RULE = 'dfm-control-outside-parent';
  EOL = #13#10;
  OUTER = '  Width = 640' + EOL + '  Height = 427' + EOL;
  TODAY = '  Width = 648' + EOL + '  Height = 439' + EOL;
  INNER = '  ClientWidth = 632' + EOL + '  ClientHeight = 400' + EOL;
  WIDTH = 640;
  HEIGHT = 427;

function Control(const pName, pClass: string; pLeft, pTop: Integer; const pMore: string = ''): string;
begin
  Result:= Format('  object %s: %s', [pName, pClass]) + EOL + Format('    Left = %d', [pLeft]) + EOL + Format('    Top = %d', [pTop]) + EOL + '    Width = 75' + EOL + '    Height = 25' + EOL +
    (if pMore = '' then '' else '    ' + pMore + EOL) + '  end' + EOL;
end;

function Panel(const pName, pAlign: string; const pPlace: TRect; const pBody: string): string;
begin
  Result:= Format('  object %s: TPanel', [pName]) + EOL + Format('    Left = %d', [pPlace.Left]) + EOL + Format('    Top = %d', [pPlace.Top]) + EOL + Format('    Width = %d', [pPlace.Width]) + EOL +
    Format('    Height = %d', [pPlace.Height]) + EOL + '    Align = ' + pAlign + EOL + '    BevelOuter = bvNone' + EOL + pBody + '  end' + EOL;
end;

procedure TDLTV311WindowTest.AddForm(const pName, pHead, pBody: string);
begin
  var Path:= TPath.Combine(FWork, APP + '\u' + pName);
  TFile.WriteAllText(Path + '.dfm', Format('object %s: T%0:s', [pName]) + EOL + pHead + '  PixelsPerInch = 96' + EOL + '  TextHeight = 13' + EOL + pBody + 'end' + EOL);
  TFile.WriteAllText(Path + '.pas', Format('unit u%s;', [pName]) + EOL + 'interface' + EOL + 'uses Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;' + EOL + 'type' + EOL +
    Format('  T%s = class(TForm)', [pName]) + EOL + '    MovedInCode: TButton;' + EOL + '    procedure Arrange;' + EOL + '  end;' + EOL + 'implementation' + EOL + Format('procedure T%s.Arrange;', [pName]) + EOL + 'begin' + EOL +
    (if pName = 'SizedForm' then '  Width:= 900;' else '  MovedInCode.Left:= 8;') + EOL + 'end;' + EOL + 'end.' + EOL);
end;

procedure TDLTV311WindowTest.SetupFixture;
const
  PLAIN_LEFT = 555; { 2 pixels from the right edge of the form as it was drawn }
  PLAIN_TOP = 373;
  NEAR = 546;
  FAR = 545;
  TIED = 'Anchors = [akRight, akBottom]';
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.CreateDirectory(TPath.Combine(FWork, APP));
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\visualoutside\' + LIBRARY_NAME), TPath.Combine(FWork, LIBRARY_NAME));
  AddForm('PanelForm', OUTER, Panel('LowPanel', 'alBottom', Rect(0, 360, 632, 400), Control('CutInPanel', 'TButton', PLAIN_LEFT, 8) + Control('NearInPanel', 'TButton', NEAR, 8) +
    Control('EnoughInPanel', 'TButton', FAR, 8) + Control('MovedInCode', 'TButton', PLAIN_LEFT, 8) + Control('EditInPanel', 'TEdit', PLAIN_LEFT, 8)) +
    Panel('LeftPanel', 'alLeft', Rect(0, 0, 80, 360), Control('InLeftPanel', 'TButton', 4, 8)));
  AddForm('ScrollForm', '  AutoScroll = True' + EOL + OUTER + '  DesignSize = (' + EOL + '    632' + EOL + '    400)' + EOL,
    Control('OnScrolling', 'TButton', PLAIN_LEFT, PLAIN_TOP) + Control('TiedOnScrolling', 'TButton', 475, PLAIN_TOP, TIED));
  { the size of an ancestor: the VCL moves the tied button by the difference }
  AddForm('OtherForm', OUTER, Panel('OtherPanel', 'alBottom', Rect(0, 360, 632, 400), '    DesignSize = (' + EOL + '      700' + EOL + '      40)' + EOL +
    Control('TiedElsewhere', 'TButton', PLAIN_LEFT, 8, 'Anchors = [akTop, akRight]')));
  AddForm('RangeForm', '  AutoScroll = False' + EOL + '  VertScrollBar.Range = 400' + EOL + OUTER, Control('OnRange', 'TButton', 8, PLAIN_TOP));
  AddForm('OldForm', OUTER, Control('OnOld', 'TButton', PLAIN_LEFT, PLAIN_TOP) + Control('TiedOnOld', 'TButton', 475, PLAIN_TOP, TIED));
  AddForm('LimitForm', OUTER + '  Constraints.MaxWidth = 640' + EOL, Control('OnLimit', 'TButton', PLAIN_LEFT, PLAIN_TOP));
  AddForm('MenuForm', OUTER + '  Menu = MainMenu1' + EOL, Control('OnMenu', 'TButton', 8, 350));
  AddForm('EmptyForm', OUTER + '  Menu = MainMenu1' + EOL, Control('OnEmptyMenu', 'TButton', 8, 350) + '  object MainMenu1: TMainMenu' + EOL + '    object Item1: TMenuItem' + EOL + '      Visible = False' + EOL + '    end' + EOL +
    '  end' + EOL);
  AddForm('PageForm', OUTER, '  object Pages: TPageControl' + EOL + '    Left = 0' + EOL + '    Top = 0' + EOL + '    Width = 632' + EOL + '    Height = 400' + EOL + '    ActivePage = Page1' + EOL + '    Align = alClient' + EOL +
    '    object Page1: TTabSheet' + EOL + '      Caption = ''One''' + EOL + Panel('PagePanel', 'alBottom', Rect(0, 332, 624, 372), '    DesignSize = (' + EOL + '      624' + EOL + '      40)' + EOL +
    Control('TiedInPage', 'TButton', 547, 8, 'Anchors = [akTop, akRight]') + Control('InPage', 'TButton', 547, 8)) + '    end' + EOL + '  end' + EOL);
  AddForm('ClientForm', INNER, Control('OnClient', 'TButton', PLAIN_LEFT, PLAIN_TOP));
  AddForm('MaxForm', OUTER + '  WindowState = wsMaximized' + EOL, Control('OnMaximised', 'TButton', PLAIN_LEFT, PLAIN_TOP));
  AddForm('SizedForm', OUTER, Control('OnSized', 'TButton', PLAIN_LEFT, PLAIN_TOP));
  AddForm('TodayForm', TODAY, Panel('TodayPanel', 'alClient', Rect(0, 0, 632, 400), Control('OnToday', 'TButton', PLAIN_LEFT, PLAIN_TOP)));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}');
  TFile.WriteAllText(TPath.Combine(FWork, 'near.json'), '{"params": {"dfm-control-outside-parent": {"border_distance": 0}}}');
  for var Project in TArray<string>.Create(LIBRARY_NAME, APP) do
    TDLProcess.Run(TDLPaths.EngineExe, ['index', TPath.Combine(FWork, Project), '--db', TPath.Combine(FWork, Project + '.sqlite')], FWork);
  FAll:= TDLProcess.Run(TDLPaths.EngineExe, ['lint-all', '--quiet', '--json', '--db', TPath.Combine(FWork, APP + '.sqlite'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite'),
    '--rule', RULE, '--config', TPath.Combine(FWork, 'empty.json')], FWork).StdOut;
end;

procedure TDLTV311WindowTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function MessageOf(const pJson, pButton: string): string;
begin
  Result:= '';
  var Doc:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, pJson);
    for var Item in TJSONArray(Doc) do
      if Item.GetValue<string>('message', '').StartsWith(pButton + ' ') then
        Result:= Result + Item.GetValue<string>('message', '');
  finally
    Doc.Free;
  end;
end;

procedure TDLTV311WindowTest.Said(const pButton, pSaid: string);
begin
  var Text:= MessageOf(FAll, pButton);
  if pSaid = '' then
    Assert.AreEqual('', Text)
  else
    Assert.Contains(Text, pSaid);
end;

procedure TDLTV311WindowTest.DistanceIsAnOption;
begin
  var Text:= TDLProcess.Run(TDLPaths.EngineExe, ['lint-all', '--quiet', '--json', '--db', TPath.Combine(FWork, APP + '.sqlite'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite'),
    '--rule', RULE, '--config', TPath.Combine(FWork, 'near.json')], FWork).StdOut;
  Assert.AreEqual('', MessageOf(Text, 'NearInPanel'));
  Assert.Contains(MessageOf(Text, 'CutInPanel'), 'cut off');
end;

function TDLTV311WindowTest.Realign(const pForm: string; const pMore: TArray<string>): string;
begin
  var Arguments: TArray<string>:= ['form-realign', '--db', TPath.Combine(FWork, APP + '.sqlite'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite')];
  if pForm <> '' then
    Arguments:= Arguments + ['--form', pForm + '.dfm'];
  var Answer:= TDLProcess.Run(TDLPaths.EngineExe, Arguments + pMore, FWork);
  Assert.AreEqual(0, Integer(Answer.ExitCode), Answer.StdOut + Answer.StdErr);
  Result:= Answer.StdOut;
end;

procedure TDLTV311WindowTest.RealignEnlargesTheWindow;
begin
  var Path:= TPath.Combine(FWork, APP + '\uPanelForm.dfm');
  var Before:= TFile.ReadAllText(Path);
  var Plan:= Realign('uPanelForm', []);
  Assert.Contains(Plan, 'form.Width: 640 -> 648');
  Assert.Contains(Plan, 'form.Height: 427 -> 439');
  Assert.AreEqual(Before, TFile.ReadAllText(Path), 'a preview writes nothing');
  Realign('uPanelForm', ['--apply']);
  Assert.AreEqual(Before.Replace('  Width = 640' + EOL + '  Height = 427', '  Width = 648' + EOL + '  Height = 439'), TFile.ReadAllText(Path));
  Assert.Contains(Realign('uPanelForm', []), 'findings: 0');
  Realign('', ['--undo']);
  Assert.AreEqual(Before, TFile.ReadAllText(Path));
end;

procedure TDLTV311WindowTest.RealignRefusesALimit;
begin
  var Plan:= Realign('uLimitForm', []);
  Assert.Contains(Plan, 'the form sets Constraints.MaxWidth');
  Assert.DoesNotContain(Plan, ' -> ');
end;

type
  TWindowHost = class(TForm)
  end;

procedure TDLTV311WindowTest.RoomAsTheVcl;
const
  STYLES: array[TFormBorderStyle] of string = ('bsNone', 'bsSingle', 'bsSizeable', 'bsDialog', 'bsToolWindow', 'bsSizeToolWin');
  FIXED = [bsSingle, bsDialog, bsToolWindow];
  NEWER = 10; { pixels a program of this compiler loses more around a window without a sizing frame }
begin
  if TDLOwnStation.Delegated('DLT.V311forms.Window.TDLTV311WindowTest.RoomAsTheVcl') then
    Exit;
  if not TOSVersion.Check(10) then
    Assert.Pass('SKIP: the frames are those of Windows 10 and 11');
  for var Style:= Low(TFormBorderStyle) to High(TFormBorderStyle) do
    for var WithMenu in [False, True] do
    begin
      var Host:= TWindowHost.CreateNew(nil);
      try
        Host.BorderStyle:= Style;
        if WithMenu then
        begin
          Host.Menu:= TMainMenu.Create(Host);
          Host.Menu.Items.Add(NewItem('File', 0, False, True, nil, 0, 'File1'));
        end;
        Host.SetBounds(0, 0, WIDTH, HEIGHT);
        Host.HandleNeeded;
        var Path:= TPath.Combine(FWork, 'uLive.dfm');
        TFile.WriteAllText(Path, 'object Live: TLive' + EOL + '  BorderStyle = ' + STYLES[Style] + EOL + OUTER + (if WithMenu then '  Menu = MainMenu1' + EOL else '') + '  TextHeight = 13' + EOL + 'end' + EOL);
        var Form:= TVisualForm.Read(Path, TDLVisualTable.Create);
        try
          var Window:= TWindowSize.OfForm(Form);
          var What:= STYLES[Style] + (if WithMenu then ' with a menu' else '');
          Assert.AreEqual(Style <> bsNone, Window.Known, What);
          if not Window.Known then
            Continue;
          var More:= if Style in FIXED then NEWER else 0;
          Assert.AreEqual(Host.ClientWidth, Window.Inside.X - More, What);
          Assert.AreEqual(Host.ClientHeight, Window.Inside.Y - More, What);
        finally
          Form.Free;
        end;
      finally
        Host.Free;
      end;
    end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311WindowTest);

end.
