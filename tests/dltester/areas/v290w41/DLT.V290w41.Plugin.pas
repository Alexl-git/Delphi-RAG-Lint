unit DLT.V290w41.Plugin;

/// <summary>Plugin units of W4-1 outside the IDE: the text of the caller note and the place of a pop-up beside another window.</summary>
/// <remarks>No window is created. Category v290w41.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>W4-1 checks that need no IDE.</summary>
  [TestFixture]
  [Category('v290w41')]
  TDLV290W41PluginTest = class
  public
    /// <summary>A reply of the server becomes the text behind the routine: a routine without a bound caller names the places
    /// that may call it and the events of its form; a bound count stands alone.</summary>
    [Test]
    [TestCase('bound', '{"line":3,"count":2}|[2 callers]', '|')]
    [TestCase('one', '{"line":3,"count":1}|[1 caller]', '|')]
    [TestCase('none', '{"line":3,"count":0}|[0 callers]', '|')]
    [TestCase('possible', '{"line":3,"count":0,"possible":3}|[0 callers, 3 possible]', '|')]
    [TestCase('event', '{"line":3,"count":0,"events":1}|[0 callers, 1 form event]', '|')]
    [TestCase('both', '{"line":3,"count":0,"possible":12,"events":2}|[0 callers, 12 possible, 2 form events]', '|')]
    procedure NoteOfAReply(const pItem, pNote: string);
    /// <summary>The pop-up goes below the other window, else above, else beside it; without a meeting or without room it stays.
    /// Rectangles are left,top,width,height; the work area is 0,0,1000,800.</summary>
    [Test]
    [TestCase('apart', '10,10,100,50|300,300,100,50|10,10', '|')]
    [TestCase('below', '100,100,200,100|150,150,200,100|100,254', '|')]
    [TestCase('above', '100,650,200,100|150,600,200,150|100,496', '|')]
    [TestCase('right', '100,50,200,700|50,60,200,680|254,50', '|')]
    [TestCase('left', '700,50,200,700|750,60,240,680|546,50', '|')]
    [TestCase('noroom', '0,0,1000,800|400,300,100,100|0,0', '|')]
    procedure PopupMovesOffAnotherWindow(const pPopup, pOther, pPlace: string);
    /// <summary>After ExpireAll a file with notes is asked for once more and shows no note until the answer; when the answer
    /// fails it is asked for at the next occasion. A file whose answer was empty is not asked again, and one that holds no
    /// Pascal code is never asked for.</summary>
    [Test]
    procedure NotesAreAskedAgainAfterAnIndexRun;
    /// <summary>A warning keeps its colour when the theme gives every label the plain text colour, and follows a new theme.</summary>
    [Test]
    procedure WarningKeepsItsColour;
    /// <summary>The Help Insight window of RAD Studio is found by its class: 13 shows THelpInsightWindowImpl.</summary>
    [Test]
    procedure FindsHelpInsight;
    /// <summary>The question for the new font moves to a monitor with another resolution: no text is cut.</summary>
    [Test]
    [TestCase('120', '120')]
    [TestCase('144', '144')]
    [TestCase('168', '168')]
    [TestCase('192', '192')]
    procedure FontQuestionOnAnotherMonitor(pPPI: Integer);
    /// <summary>A question of the menu that compares two indexes asks for the second one.</summary>
    [Test]
    procedure AsksForTheOtherIndex;
    /// <summary>Work that a queued closure gives to the message loop runs after the other closures of the same batch, so it can
    /// wait for a thread that stands in Synchronize.</summary>
    [Test]
    procedure RunsAfterTheQueuedBatch;
    /// <summary>Auto-Document reads the index by project: the engine refuses a folder for the index of a project.</summary>
    [Test]
    procedure AutoDocumentReadsTheProject;
    /// <summary>A JSON run that failed keeps the reason the engine wrote on the error stream, and a message box shows it as text.</summary>
    [Test]
    procedure AFailedJsonRunKeepsItsReason;
    /// <summary>The AI description options page shows its whole texts, also with the larger font of RAD Studio.</summary>
    [Test]
    procedure TheAiPageShowsItsWholeTexts;
    /// <summary>The component a line of a form file belongs to.</summary>
    [Test]
    [TestCase('form', '2,ShopForm')]
    [TestCase('its header', '1,ShopForm')]
    [TestCase('property', '4,Title')]
    [TestCase('behind a child', '9,Panel')]
    [TestCase('inherited', '11,Old')]
    [TestCase('no name', '14,')]
    [TestCase('outside', '99,')]
    procedure ComponentOfALine(pLine: Integer; const pName: string);
  end;

implementation

uses
  System.Classes,
  System.JSON,
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Winapi.Windows,
  DragLint.Plugin.AiOptionsFrame,
  DragLint.Plugin.CodeLensCache,
  DragLint.Plugin.FontReport,
  DragLint.Plugin.IndexJob,
  DragLint.Plugin.MessageLoop,
  DragLint.Plugin.ProcRun,
  DragLint.Plugin.ReportText,
  DragLint.Plugin.ThemeHook,
  DragLint.Plugin.WindowFit;

procedure TDLV290W41PluginTest.NoteOfAReply(const pItem, pNote: string);
begin
  var Lines, Counts, Impls: TArray<Integer>;
  var Excs: TArray<string>;
  var Reply: TJSONValue:= TJSONObject.ParseJSONValue('{"counts":[' + pItem + ']}');
  try
    Assert.IsTrue(ParseCallerCountsReply(Reply, Lines, Counts, Impls, Excs), 'the reply was not read');
    Assert.AreEqual(1, Integer(Length(Lines)), 'one line');
    Assert.AreEqual(3, Lines[0], 'its number');
    Assert.AreEqual(pNote, CallerLensLabel(Counts[0], Impls[0], Excs[0]));
  finally
    Reply.Free;
  end;
end;

{ 'left,top,width,height' }
function RectOf(const pText: string): TRect;
begin
  var N: TArray<string>:= pText.Split([',']);
  Result:= Bounds(N[0].ToInteger, N[1].ToInteger, N[2].ToInteger, N[3].ToInteger);
end;

procedure TDLV290W41PluginTest.PopupMovesOffAnotherWindow(const pPopup, pOther, pPlace: string);
begin
  var Popup: TRect:= RectOf(pPopup);
  var Got: TRect:= MovedOff(Popup, RectOf(pOther), RectOf('0,0,1000,800'), 4);
  Assert.AreEqual(pPlace, Format('%d,%d', [Got.Left, Got.Top]));
  Assert.IsTrue((Got.Width = Popup.Width) and (Got.Height = Popup.Height), 'the size stays');
end;

procedure TDLV290W41PluginTest.NotesAreAskedAgainAfterAnIndexRun;
begin
  var Asked: Integer:= 0;
  var Repaints: Integer:= 0;
  var Answer: TCallerCountsDone:= nil;
  SetCallerCountsHook(
    function(const AFilePath: string; const AOnDone: TCallerCountsDone): Boolean
    begin
      Inc(Asked);
      Answer:= AOnDone;
      Result:= True;
    end);
  var Cache: TDragLintCodeLensCache:= TDragLintCodeLensCache.Create;
  try
    var Populate: TProc<string>:=
      procedure(pFile: string)
      begin
        Cache.PopulateOnce(pFile, 'engine', 'index', procedure begin Inc(Repaints); end);
      end;
    Populate('uA.pas');
    Answer(True, [3], [1], [0], ['']);
    Populate('uEmpty.pas');
    Answer(False, [], [], [], []);
    Populate('uA.pas');
    Assert.AreEqual(2, Asked, 'asked once per file');
    Cache.ExpireAll;
    Populate('uEmpty.pas');
    Assert.AreEqual(2, Asked, 'a file without notes is not asked again');
    Populate('uA.pas');
    Assert.AreEqual(3, Asked, 'a file with notes is');
    Assert.AreEqual('', Cache.GetForLine('uA.pas', 3), 'no note until the answer');
    Repaints:= 0;
    Answer(True, [3], [2], [0], ['']);
    Assert.AreEqual('[2 callers]', Cache.GetForLine('uA.pas', 3));
    Assert.AreEqual(1, Repaints, 'the answer repaints');
    Cache.ExpireAll;
    Populate('uA.pas');
    Answer(False, [], [], [], []);
    Assert.AreEqual('', Cache.GetForLine('uA.pas', 3), 'a failed answer brings no old note back');
    Asked:= 0;
    Populate('uA.pas');
    Assert.AreEqual(1, Asked, 'and the file is asked for again');
    Populate('report.txt');
    Assert.AreEqual(1, Asked, 'a text tab has no routines');
    Populate('Shop.DPR');
    Assert.AreEqual(2, Asked, 'a project file has');
  finally
    SetCallerCountsHook(nil);
    Cache.Free;
  end;
end;

var
  GWarning: TColor = clRed;

function WarningOfTheme(pBase: TColor): TColor;
begin
  Result:= GWarning;
end;

{ Whether a picture of the form has a pixel of that colour. }
function Paints(pForm: TForm; pColor: TColor): Boolean;
begin
  Result:= False;
  var Picture: Vcl.Graphics.TBitmap:= Vcl.Graphics.TBitmap.Create;
  try
    Picture.SetSize(pForm.ClientWidth, pForm.ClientHeight);
    pForm.PaintTo(Picture.Canvas, 0, 0);
    for var Y: Integer:= 0 to 40 do
      for var X: Integer:= 0 to 60 do
        if Picture.Canvas.Pixels[X, Y] = pColor then Exit(True);
  finally
    Picture.Free;
  end;
end;

procedure TDLV290W41PluginTest.WarningKeepsItsColour;
begin
  var Hooks: TThemeHooks:= Default(TThemeHooks);
  Hooks.Status:= WarningOfTheme;
  SetThemeHooks(Hooks);
  var Form: TForm:= TForm.CreateNew(nil);
  try
    var Warning: TWarningLabel:= TWarningLabel.Create(Form);
    Warning.Parent:= Form;
    Warning.Caption:= 'slow';
    Assert.IsTrue(Paints(Form, clRed), 'built');
    Assert.IsTrue(Warning.Width > Warning.Height, 'it has the size of its text');
    Warning.Font.Color:= clBlue;
    Assert.IsTrue(Paints(Form, clRed) and not Paints(Form, clBlue), 'after the theme');
    GWarning:= clLime;
    Assert.IsTrue(Paints(Form, clLime) and not Paints(Form, clRed), 'after a change of the theme');
  finally
    Form.Free;
    SetThemeHooks(Default(TThemeHooks));
  end;
end;

procedure TDLV290W41PluginTest.AFailedJsonRunKeepsItsReason;
const
  FAILED = '{"schema":"drag-lint/cli-result/1","command":"repo","exit_code":1,"lines":[]}';
  REASON = 'repo info: not a repository';
begin
  Assert.AreEqual(REASON, CliResultAsText(JsonRunOutput(FAILED, REASON + #13#10)).Trim);
  var Good: string:= FAILED.Replace('"exit_code":1', '"exit_code":0');
  Assert.AreEqual(Good, JsonRunOutput(Good, 'a note'), 'a run that worked has no reason');
  Assert.AreEqual('{"a":1}', CliResultAsText('{"a":1}'), 'another document stays');
end;

procedure TDLV290W41PluginTest.FindsHelpInsight;
begin
  Assert.IsTrue(IsHelpInsightClass('THelpInsightWindowImpl'), 'RAD Studio 13');
  Assert.IsFalse(IsHelpInsightClass('THintWindow'));
end;

procedure TDLV290W41PluginTest.FontQuestionOnAnotherMonitor(pPPI: Integer);
begin
  var Form: TFontChoiceForm:= TFontChoiceForm.CreateFor('C:\Work\DemoShop.dproj', 'Arial', 96);
  try
    Form.ScaleForPPI(pPPI);
    for var I: Integer:= 0 to Form.ControlCount - 1 do
      if Form.Controls[I] is TLabel then
      begin
        var Text: TLabel:= TLabel(Form.Controls[I]);
        Form.Canvas.Font:= Text.Font;
        var Room: TRect:= Rect(0, 0, Text.Width, 0);
        DrawText(Form.Canvas.Handle, Text.Caption, -1, Room, DT_CALCRECT or DT_WORDBREAK or DT_EXPANDTABS);
        Assert.IsTrue(Room.Height <= Text.Height, Format('%s: %d of %d', [Text.Caption, Text.Height, Room.Height]));
      end;
  finally
    Form.Free;
  end;
end;

procedure TDLV290W41PluginTest.TheAiPageShowsItsWholeTexts;
const
  IDE_FONT_POINTS = 11;
var
  Texts: Integer;
  Below: Integer;

  procedure Look(pParent: TWinControl);
  begin
    for var I: Integer:= 0 to pParent.ControlCount - 1 do
    begin
      var Ctl: TControl:= pParent.Controls[I];
      if Ctl is TWinControl then Look(TWinControl(Ctl));
      if not (Ctl is TLabel) or not TLabel(Ctl).WordWrap or (TLabel(Ctl).Caption = '') then Continue;
      var Text: TLabel:= TLabel(Ctl);
      Text.Canvas.Font:= Text.Font;
      var Room: TRect:= Rect(0, 0, Text.Width, 0);
      DrawText(Text.Canvas.Handle, Text.Caption, -1, Room, DT_CALCRECT or DT_WORDBREAK or DT_EXPANDTABS);
      Assert.IsTrue(Room.Height <= Text.Height, Format('%s: %d of %d', [Text.Caption, Text.Height, Room.Height]));
      var Top: Integer:= Text.ClientToScreen(Point(0, 0)).Y;
      Assert.IsTrue(Top >= Below, 'covers the text above: ' + Text.Caption);
      Below:= Top + Text.Height;
      Inc(Texts);
    end;
  end;

begin
  Texts:= 0;
  Below:= Low(Integer);
  var Form: TForm:= TForm.CreateNew(nil);
  try
    Form.Font.Size:= IDE_FONT_POINTS;
    Application.Handle:= Form.Handle; { a console program has none; a frame without a parent asks for it, as in RAD Studio }
    var Page: TDLAiOptionsFrame:= TDLAiOptionsFrame.Create(Form);
    Page.Parent:= Form;
    Look(Page);
    Assert.AreEqual(2, Texts, 'the key text and the privacy text');
  finally
    Application.Handle:= 0;
    Form.Free;
  end;
end;

procedure TDLV290W41PluginTest.AsksForTheOtherIndex;
begin
  Assert.Contains(OtherIndexQuestion('sent-not-handled needs the other side: give --counterpart-db <index>'), 'two programs');
  Assert.Contains(OtherIndexQuestion('architecture-delta needs the before side: give --counterpart-db <index of the earlier state>'), 'earlier state');
  Assert.AreEqual('', OtherIndexQuestion('3 symbols are named Save'));
  var Asked: string:= BuildAskCmdLine('C:\e\drag-lint.exe', 'sent-not-handled', 'project', 'C:\p\Main.pas', '', False);
  Assert.AreEqual(Asked + ' --counterpart-db "C:\My Server\Server.sqlite"', AskCmdLineWithOtherIndex(Asked, 'C:\My Server\Server.sqlite'));
end;

procedure TDLV290W41PluginTest.RunsAfterTheQueuedBatch;
const
  WAIT_MS = 5000;
var
  Order: string;
begin
  Order:= '';
  var Queued: THandle:= CreateEvent(nil, True, False, nil);
  var Worker: TThread:= TThread.CreateAnonymousThread(
    procedure
    begin
      TThread.Queue(nil,
        procedure
        begin
          Order:= Order + 'queued ';
          RunInMessageLoop(procedure begin Order:= Order + 'opened'; end);
        end);
      TThread.Queue(nil, procedure begin Order:= Order + 'minimap '; end);
      SetEvent(Queued);
    end);
  Worker.Start;
  try
    Assert.AreEqual(Cardinal(WAIT_OBJECT_0), WaitForSingleObject(Queued, WAIT_MS));
    CheckSynchronize;
    Application.ProcessMessages;
    Assert.AreEqual('queued minimap opened', Order);
  finally
    CloseHandle(Queued);
  end;
end;

procedure TDLV290W41PluginTest.AutoDocumentReadsTheProject;
const
  READS = '"C:\e\drag-lint.exe" index --project "C:\p\Shop.dproj" --db "C:\p\_D-RAG\Shop.sqlite" --platform Win64';
begin
  var Lines: TArray<string>:= AutoDocumentBatch('C:\e\drag-lint.exe', 'C:\p\Shop.dproj', 'C:\p\_D-RAG\Shop.sqlite', 'Win64').Split([sLineBreak]);
  Assert.AreEqual(READS + ' || exit /b 1', Lines[1]);
  Assert.AreEqual('"C:\e\drag-lint.exe" document --project "C:\p\Shop.dproj" --apply --db "C:\p\_D-RAG\Shop.sqlite" || exit /b 1', Lines[2]);
  Assert.AreEqual(READS, Lines[3]);
end;

procedure TDLV290W41PluginTest.ComponentOfALine(pLine: Integer; const pName: string);
begin
  Assert.AreEqual(pName, ComponentAtLine(['object ShopForm: TShopForm', '  Caption = ''Shop''', '  object Title: TLabel',
    '    Font.Name = ''Tahoma''', '  end', '  object Panel: TPanel', '    object Inner: TLabel', '    end', '    Font.Name = ''Tahoma''',
    '  inherited Old: TEdit', '    Font.Name = ''Tahoma''', '  end', '  object TTimer', '    Interval = 5', '  end', 'end'], pLine));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290W41PluginTest);

end.
