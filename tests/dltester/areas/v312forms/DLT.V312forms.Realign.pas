unit DLT.V312forms.Realign;

/// <summary>form-realign on forms that store their outer size, as Delphi 5 does for every form with a sizing frame: the room that every
/// Windows leaves is used, and the VCL opens each written form with every control in the planned place and with the scroll bars it had.</summary>
/// <remarks>The forms are written by the test. Label texts need about 160 pixels in Tahoma 8. Category v312forms.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Plan, write, open.</summary>
  [TestFixture]
  [Category('v312forms')]
  TDLTV312RealignTest = class
  strict private
    FWork: string;
    FPlan: string;
    procedure AddForm(const pName, pHead, pBody: string);
    function Realign(const pFolder: string; const pMore: TArray<string>): string;
    procedure Index(const pFolder: string);
  public
    /// <summary>Writes the forms, indexes them once and makes the preview.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>What becomes of the text of each form: `->` with the new number, or the reason.</summary>
    [Test]
    [TestCase('FreeRoom', 'Free|free-room', '|')]
    [TestCase('OldFile', 'Old|free-room', '|')]
    [TestCase('NoFrame', 'Bare|free-room', '|')]
    [TestCase('FixedFrame', 'Fixed|free-room', '|')]
    [TestCase('Maximised', 'Maxi|free-room', '|')]
    [TestCase('AtTheEdge', 'Edge|the form would have to become', '|')]
    [TestCase('UnderTheMenu', 'Menu|the form would have to become 5 px higher', '|')]
    [TestCase('WithoutMenu', 'Plain|free-room', '|')]
    [TestCase('Scrolled', 'Far|free-room', '|')]
    [TestCase('BesideTheBar', 'Beside|the form would have to become', '|')]
    [TestCase('BarMoved', 'Moved|the form would have to become', '|')]
    [TestCase('Range', 'Range|free-room', '|')]
    [TestCase('PanelLosesPixels', 'Inside|the form would have to become', '|')]
    [TestCase('PanelKeepsPixels', 'Kept|free-room', '|')]
    [TestCase('RightPanelComesNearer', 'Right|the form would have to become', '|')]
    [TestCase('SizeFromControls', 'Auto|the form takes its size from its controls', '|')]
    [TestCase('NoHeight', 'High|shift', '|')]
    procedure Said(const pForm, pSaid: string);
    /// <summary>With a limit the outer size of the form grows, and what is tied to the right goes with it.</summary>
    [Test] procedure OuterSizeGrows;
    /// <summary>--apply on every form: the VCL shows each control where the plan says, no scroll bar is new and none is gone.</summary>
    [Test] procedure WrittenFormsOpenAsPlanned;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.Menus,
  Vcl.StdCtrls,
  DLT.OwnStation,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

type
  TOpenForm = class(TForm)
  end;

const
  AREA = 'v312realign';
  APP = 'app';
  LIVE = 'live';
  LIBRARY_NAME = 'lib';
  EOL = #13#10;
  LONG_TEXT = 'Customer number of the last order';
  { 640 x 427 outside: 624 x 388 on Windows 10 and 11, 632 x 400 on Windows XP }
  OUTER = '  Width = 640' + EOL + '  Height = 427' + EOL;
  SCROLLS = '  AutoScroll = True' + EOL;
  TIED = 'Anchors = [akTop, akRight]';
  WIDER: array[0..1] of string = ('--max-client-width', '800');

function Control(const pName, pClass: string; const pPlace: TArray<Integer>; const pMore: string = ''): string;
const
  NAMES: array[0..3] of string = ('Left', 'Top', 'Width', 'Height');
begin
  Result:= Format('  object %s: %s', [pName, pClass]) + EOL;
  for var I:= 0 to High(pPlace) do
    Result:= Result + Format('    %s = %d', [NAMES[I], pPlace[I]]) + EOL;
  Result:= Result + (if pMore = '' then '' else '    ' + pMore + EOL) + '  end' + EOL;
end;

{ A label of 60 pixels whose text needs about 160. }
function CutLabel(pLeft, pTop: Integer): string;
begin
  Result:= Control('HitLabel', 'TLabel', [pLeft, pTop, 60, 13], 'AutoSize = False' + EOL + '    Caption = ''' + LONG_TEXT + '''');
end;

function Panel(const pAlign: string; const pPlace: TArray<Integer>; const pBody: string): string;
begin
  Result:= Control('PanelA', 'TPanel', pPlace, 'Align = ' + pAlign + EOL + '    BevelOuter = bvNone' + EOL + pBody);
end;

procedure TDLTV312RealignTest.AddForm(const pName, pHead, pBody: string);
begin
  var Path:= TPath.Combine(FWork, APP + '\u' + pName);
  TFile.WriteAllText(Path + '.dfm', Format('object %s: T%0:s', [pName]) + EOL + '  Left = 0' + EOL + '  Top = 0' + EOL + pHead + '  Font.Charset = DEFAULT_CHARSET' + EOL + '  Font.Height = -11' + EOL +
    '  Font.Name = ''Tahoma''' + EOL + '  Font.Style = []' + EOL + '  PixelsPerInch = 96' + EOL + '  TextHeight = 13' + EOL + pBody + 'end' + EOL);
  TFile.WriteAllText(Path + '.pas', Format('unit u%s;', [pName]) + EOL + 'interface' + EOL + 'uses Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;' + EOL + 'type' + EOL +
    Format('  T%s = class(TForm)', [pName]) + EOL + '  end;' + EOL + 'implementation' + EOL + 'end.' + EOL);
end;

procedure TDLTV312RealignTest.Index(const pFolder: string);
begin
  Assert.AreEqual(0, Integer(TDLProcess.Run(TDLPaths.EngineExe, ['index', TPath.Combine(FWork, pFolder), '--db', TPath.Combine(FWork, pFolder + '.sqlite')], FWork).ExitCode), 'index ' + pFolder);
end;

function TDLTV312RealignTest.Realign(const pFolder: string; const pMore: TArray<string>): string;
begin
  var Arguments: TArray<string>:= ['form-realign', '--db', TPath.Combine(FWork, pFolder + '.sqlite'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite')];
  var Answer:= TDLProcess.Run(TDLPaths.EngineExe, Arguments + pMore, FWork);
  Assert.AreEqual(0, Integer(Answer.ExitCode), Answer.StdOut + Answer.StdErr);
  Result:= Answer.StdOut;
end;

procedure TDLTV312RealignTest.SetupFixture;
const
  EDGE = 460;  { the text ends at 620 or a little later: inside 632, not inside 624 with a gap }
  MENU = '  object MainMenu1: TMainMenu' + EOL + '    object Item1: TMenuItem' + EOL + '      Caption = ''File''' + EOL + '    end' + EOL + '  end' + EOL;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.CreateDirectory(TPath.Combine(FWork, APP));
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\visualrealign\' + LIBRARY_NAME), TPath.Combine(FWork, LIBRARY_NAME));
  AddForm('Free', SCROLLS + OUTER, CutLabel(8, 8) + Control('BtnFree', 'TButton', [8, 40, 75, 25]));
  AddForm('Old', OUTER, CutLabel(8, 8) + Control('BtnOld', 'TButton', [8, 40, 75, 25]));
  AddForm('Bare', '  BorderStyle = bsNone' + EOL + SCROLLS + OUTER, CutLabel(EDGE + 10, 8));
  AddForm('Fixed', '  BorderStyle = bsDialog' + EOL + SCROLLS + OUTER, CutLabel(8, 8));
  AddForm('Maxi', '  WindowState = wsMaximized' + EOL + SCROLLS + OUTER, CutLabel(8, 8));
  AddForm('Edge', SCROLLS + OUTER, CutLabel(EDGE + 10, 8) + Control('BtnEdge', 'TButton', [500, 40, 75, 25], TIED));
  { a line of 13 pixels in 7: it ends at 369 or 388 }
  AddForm('Menu', '  Menu = MainMenu1' + EOL + SCROLLS + OUTER, Control('HitLabel', 'TLabel', [8, 356, 200, 7], 'AutoSize = False' + EOL + '    Caption = ''Order''') + MENU);
  AddForm('Plain', SCROLLS + OUTER, Control('HitLabel', 'TLabel', [8, 356, 200, 7], 'AutoSize = False' + EOL + '    Caption = ''Order'''));
  AddForm('Far', SCROLLS + OUTER, CutLabel(EDGE + 40, 8) + Control('BtnFar', 'TButton', [900, 40, 75, 25]));
  { the button below brings the bar at the right side: 607 pixels are left }
  AddForm('Beside', SCROLLS + OUTER, CutLabel(EDGE - 12, 8) + Control('BtnBeside', 'TButton', [8, 600, 75, 25]));
  AddForm('Moved', '  HorzScrollBar.Position = 60' + EOL + '  AutoScroll = False' + EOL + '  HorzScrollBar.Range = 600' + EOL + OUTER, CutLabel(EDGE - 40, 8));
  AddForm('Range', '  HorzScrollBar.Range = 900' + EOL + '  AutoScroll = False' + EOL + OUTER, CutLabel(EDGE + 40, 8));
  AddForm('Inside', SCROLLS + OUTER, Panel('alClient', [0, 0, 632, 400], CutLabel(EDGE + 6, 8)));
  AddForm('Kept', SCROLLS + OUTER, Panel('alNone', [0, 0, 620, 400], CutLabel(EDGE - 12, 8)));
  AddForm('Right', SCROLLS + OUTER, Panel('alRight', [532, 0, 100, 400], '') + CutLabel(EDGE - 94, 8));
  AddForm('Auto', '  AutoSize = True' + EOL + OUTER, CutLabel(8, 8));
  AddForm('High', SCROLLS + OUTER, CutLabel(8, 8) + Control('EdHigh', 'TEdit', [100, 8, 80], '') + Control('EdLow', 'TEdit', [8, 80, 80], ''));
  Index(LIBRARY_NAME);
  Index(APP);
  FPlan:= Realign(APP, []);
end;

procedure TDLTV312RealignTest.TearDownFixture;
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

procedure TDLTV312RealignTest.Said(const pForm, pSaid: string);
begin
  Assert.Contains(PartOf(FPlan, pForm), pSaid);
end;

procedure TDLTV312RealignTest.OuterSizeGrows;
begin
  var Plan:= PartOf(Realign(APP, ['--form', 'uEdge.dfm', WIDER[0], WIDER[1]]), 'Edge');
  for var Text in ['form.Width: 640 -> ', 'BtnEdge.Left: 500 -> ', 'HitLabel.Width: 60 -> '] do
    Assert.Contains(Plan, Text);
  Assert.DoesNotContain(Plan, 'ClientWidth');
  Assert.Contains(Realign(APP, ['--form', 'uEdge.dfm', WIDER[0], '630']), 'more than the limit of 630');
end;

{ Every control as `name.left.top.width.height`, and the scroll bars of the form. pMoved: a plan whose numbers are put in first. }
function Opened(const pPath, pPlan: string): string;

  { a docked control is as large as the window makes it, so the difference counts }
  function Planned(const pName, pProp: string; pValue: Integer): Integer;
  begin
    Result:= pValue;
    var Mark:= Format('    %s.%s: ', [pName, pProp]);
    var At:= pPlan.IndexOf(Mark);
    if At < 0 then
      Exit;
    var Numbers:= pPlan.Substring(At + Mark.Length).Split([#13, #10])[0].Split([' -> ']);
    Result:= pValue + StrToInt(Numbers[1]) - StrToInt(Numbers[0]);
  end;

begin
  var Source:= TStringStream.Create(TFile.ReadAllText(pPath), TEncoding.ANSI);
  var Binary:= TMemoryStream.Create;
  var Form:= TOpenForm.CreateNew(nil);
  try
    ObjectTextToBinary(Source, Binary);
    Binary.Position:= 0;
    Binary.ReadComponent(Form);
    Form.Show;
    Application.ProcessMessages;
    var Style:= GetWindowLong(Form.Handle, GWL_STYLE);
    Result:= Format('bars %s %s', [BoolToStr(Style and WS_HSCROLL <> 0, True), BoolToStr(Style and WS_VSCROLL <> 0, True)]);
    for var I:= 0 to Form.ComponentCount - 1 do
      if Form.Components[I] is TControl then
      begin
        var One:= TControl(Form.Components[I]);
        Result:= Result + Format(' %s.%d.%d.%d.%d', [One.Name, Planned(One.Name, 'Left', One.Left), Planned(One.Name, 'Top', One.Top), Planned(One.Name, 'Width', One.Width),
          Planned(One.Name, 'Height', One.Height)]);
      end;
  finally
    Form.Free;
    Binary.Free;
    Source.Free;
  end;
end;

procedure TDLTV312RealignTest.WrittenFormsOpenAsPlanned;
begin
  if TDLOwnStation.Delegated('DLT.V312forms.Realign.TDLTV312RealignTest.WrittenFormsOpenAsPlanned') then
    Exit;
  TDirectory.Copy(TPath.Combine(FWork, APP), TPath.Combine(FWork, LIVE));
  Index(LIVE);
  var Plan:= Realign(LIVE, ['--apply', WIDER[0], WIDER[1]]);
  var Written:= 0;
  for var Path in TDirectory.GetFiles(TPath.Combine(FWork, LIVE), '*.dfm') do
  begin
    var Before:= TPath.Combine(FWork, APP + '\' + ExtractFileName(Path));
    if TFile.ReadAllText(Before) = TFile.ReadAllText(Path) then
      Continue;
    Inc(Written);
    var Part:= PartOf(Plan, TPath.GetFileNameWithoutExtension(Path).Substring(1));
    Assert.AreEqual(Opened(Before, Part), Opened(Path, ''), Path);
    Assert.AreNotEqual(Opened(Before, ''), Opened(Path, ''), 'control: a plan that is left out is seen');
  end;
  Assert.IsTrue(Written >= 12, Format('only %d forms were written', [Written]) + EOL + Plan);
end;

initialization
  System.Classes.RegisterClasses([TLabel, TEdit, TButton, TPanel, TMainMenu, TMenuItem]);
  TDUnitX.RegisterTestFixture(TDLTV312RealignTest);

end.