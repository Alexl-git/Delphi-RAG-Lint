unit DLT.V312fmt.Console;

/// <summary>"Format this method" in the DL Console: the preview, Apply and Undo in the launched window, and what the Tools menu of an old IDE
/// hands over.</summary>
/// <remarks>The window runs on a desktop of its own. Backups go to a folder of the test. Category v312fmt.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.GuiDriver;

type
  /// <summary>Command lines, names and answers; no window.</summary>
  [TestFixture]
  [Category('v312fmt')]
  TDLTV312FormatRequestTest = class
  public
    /// <summary>The Parameters line of the Tools menu asks for the preview at the place, also when $SAVE came as text.</summary>
    [Test] procedure ToolsMenuLine;
    /// <summary>The request reaches a window that is open already; one without the switch does not ask for it.</summary>
    [Test] procedure GoesWithTheMessage;
    /// <summary>A line in a declaration stands for the body; a line in a body, or outside, stays.</summary>
    [Test] procedure BodyOfADeclaration;
    /// <summary>A symbol of the index without its unit.</summary>
    [Test] procedure MethodName;
    /// <summary>The file of a repair command; every other command has none.</summary>
    [Test] procedure RepairCommands;
    /// <summary>What the page says for each kind of answer, also when there is none.</summary>
    [Test] procedure Answers;
  end;

  /// <summary>The launched console.</summary>
  [TestFixture]
  [Category('v312fmt')]
  TDLTV312FormatConsoleTest = class
  strict private
    FWork: string;
    FExe: string;
    FEngine: string;
    FOldLocal: string;
    function Scratch(const pFile: string): string;
    procedure Start(const pMore: TArray<string>; const pCheck: TProc<TDLGuiApp>);
    class procedure Says(pApp: TDLGuiApp; const pText: string);
    procedure IsUnit(const pText: string);
  public
    /// <summary>Builds the console and an engine folder that has the formatter.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Gives the environment back.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A fresh unit without a project and without an index.</summary>
    [Setup] procedure Setup;
    /// <summary>Started from the Tools menu: the preview is there and nothing is written; Apply writes; Undo gives every byte back.</summary>
    [Test] procedure Gui_ToolsMenu_PreviewApplyUndo;
    /// <summary>A line typed by hand and the menu command; a line outside a method says in words what to do, and Apply stays grey.</summary>
    [Test] procedure Gui_MenuCommandAndRefusal;
    /// <summary>The file was changed after the preview: Apply writes nothing.</summary>
    [Test] procedure Gui_ApplyAfterAChange;
    /// <summary>Source > Undo the last change after a repair of lint --fix on the Commands tab takes the repair back.</summary>
    [Test] procedure Gui_UndoOfARepair;
    /// <summary>With an index: a method chosen in the structure list by its declaration.</summary>
    [Test] procedure Gui_MethodOfTheList;
  end;

implementation

uses
  System.IOUtils,
  Winapi.Windows,
  DRagLint.Console.FileFacts,
  DRagLint.Console.FormatPage,
  DRagLint.Console.Handover,
  DRagLint.Console.Show,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.BuiltExes,
  DLT.Temp;

const
  MESSAGE_BOX = 'lblFormat';
  BEFORE = 'memFormatBefore';
  AFTER = 'memFormatAfter';
  APPLY = 'btnFormatApply';
  UNDO = 'btnFormatUndo';
  PREVIEW = 'Preview, nothing is written yet.';
  REFUSED = 'Not formatted. There is no method with a body here.';
  MENU_SOURCE = 1;
  ITEM_FORMAT = 0;
  ITEM_UNDO = 1;
  MENU_OPTIONS = 0;
  ITEM_ASK = 0;
  LOCAL = 'DRAGLINT_LAST_CHANGE_DIR';
  PROGRAM_PART = '"C:\drag lint\dl-console.exe" ';
  EOL = #13#10;
  HEAD = 'unit uOrders;' + EOL + 'interface' + EOL + 'type' + EOL + '  TOrder = class' + EOL + '    procedure Send;' + EOL + '  end;' + EOL +
    'implementation' + EOL + EOL;
  SEND = 'procedure TOrder.Send;' + EOL + 'var I:Integer;' + EOL + 'begin' + EOL + 'if I=1 then I := 2;' + EOL + 'end;';
  SEND_LINE = '12';
  SEND_NEW = 'procedure TOrder.Send;' + EOL + 'var' + EOL + '  I:Integer;' + EOL + 'begin' + EOL + '  if I = 1 then' + EOL + '    I := 2;' + EOL + 'end;';
  TAIL = EOL + '   ' + EOL + 'end.' + EOL;

{ TDLTV312FormatRequestTest }

procedure TDLTV312FormatRequestTest.ToolsMenuLine;
begin
  for var Order: string in ['', '$SAVE ', '$save '] do
  begin
    var Request: TDLRequest := RequestOfLine(PROGRAM_PART + Order + '--format-method --file C:\d\uOrders.pas --line 72 --column 17');
    Assert.IsTrue(Request.Format, Order);
    Assert.AreEqual('C:\d\uOrders.pas', Request.FileName);
    Assert.AreEqual(72, Request.Line);
    Assert.AreEqual('', Request.Notice);
  end;
  Assert.StartsWith('$SAVE --format-method --file $EDNAME --line $ROW', TOOLS_MENU_FORMAT_PARAMETERS);
end;

procedure TDLTV312FormatRequestTest.GoesWithTheMessage;
begin
  for var Switch: string in ['', '--format-method '] do
  begin
    var Wire: string := PackRequest(RequestOfLine(PROGRAM_PART + Switch + '--file C:\d\uOrders.pas --line 72'));
    var Data: TCopyDataStruct;
    Data.dwData := HANDOVER_ID;
    Data.cbData := Length(Wire) * SizeOf(Char);
    Data.lpData := PChar(Wire);
    var Arrived: TDLRequest;
    Assert.IsTrue(UnpackRequest(Data, Arrived));
    Assert.AreEqual(Switch <> '', Arrived.Format);
    Assert.AreEqual(72, Arrived.Line);
  end;
end;

procedure TDLTV312FormatRequestTest.BodyOfADeclaration;
const
  OUTLINE = '[{"kind":"unit","name":"U","qname":"U","line":1,"end_line":99},{"kind":"class","name":"T","qname":"U.T","line":4,"end_line":9},' +
    '{"kind":"method","name":"A","qname":"U.T.A","line":5,"end_line":5,"impl_start_line":72,"impl_end_line":80},' +
    '{"kind":"method","name":"B","qname":"U.T.B","line":6,"end_line":6}]';
begin
  Assert.AreEqual(72, BodyLineOf(OUTLINE, 5));
  Assert.AreEqual(6, BodyLineOf(OUTLINE, 6), 'an abstract method has no body');
  Assert.AreEqual(4, BodyLineOf(OUTLINE, 4), 'the class itself');
  Assert.AreEqual(75, BodyLineOf(OUTLINE, 75), 'inside the body');
  Assert.AreEqual(5, BodyLineOf('', 5), 'no index');
end;

procedure TDLTV312FormatRequestTest.MethodName;
begin
  Assert.AreEqual('TOrder.Send', MethodNameIn('uorders.TOrder.Send', 'C:\d\uOrders.pas'));
  Assert.AreEqual('TOrder.Send', MethodNameIn('A.B.TOrder.Send', 'C:\d\A.B.pas'));
  Assert.AreEqual('Send', MethodNameIn('Send', 'C:\d\uOrders.pas'));
end;

procedure TDLTV312FormatRequestTest.RepairCommands;
begin
  Assert.AreEqual('C:\a b\U.pas', RepairedFile('drag-lint lint --in "C:\a b\U.pas" --fix --apply'));
  Assert.AreEqual('U.pas', RepairedFile('lint U.pas --db x.sqlite --fix --apply'));
  Assert.AreEqual('', RepairedFile('lint U.pas --fix'), 'nothing was written');
  Assert.AreEqual('', RepairedFile('lint-all --db x.sqlite --fix --apply'), 'many files');
  Assert.AreEqual('', RepairedFile(''));
end;

procedure TDLTV312FormatRequestTest.Answers;
begin
  var Answer: TDLMethodAnswer := MethodAnswerOf(0, 'note'#13#10'{"result":"change","applied":false,"line_start":3,"before":"a\nb","after":"c"}'#13#10);
  Assert.AreEqual('change', Answer.Outcome);
  Assert.AreEqual('a' + EOL + 'b', Answer.Before);
  Assert.AreEqual(3, Answer.LineStart);
  Assert.StartsWith(PREVIEW, Answer.Text);
  Assert.Contains(MethodAnswerOf(0, '{"result":"change","applied":true,"backup":"C:\\b\\1.pas"}').Text, 'C:\b\1.pas');
  Assert.AreEqual('Not formatted. Compile it.', MethodAnswerOf(1, '{"result":"refused","reason":"x","message":"Compile it."}').Text);
  Assert.AreEqual('Not done. no disk', MethodAnswerOf(1, '{"result":"failed","message":"no disk"}ERROR: format-method: no disk').Text);
  Assert.Contains(MethodAnswerOf(0, '{"result":"same","line_start":9}').Text, 'nothing to change');
  Assert.StartsWith('Taken back.', MethodAnswerOf(0, '{"result":"undone","backup":"x"}').Text);
  Assert.AreEqual('The engine gave no answer (exit 3). Unknown verb', MethodAnswerOf(3, 'Unknown verb').Text);
end;

{ TDLTV312FormatConsoleTest }

function TDLTV312FormatConsoleTest.Scratch(const pFile: string): string;
begin
  Result := TPath.Combine(FWork, pFile);
end;

procedure TDLTV312FormatConsoleTest.SetupFixture;
begin
  FExe := DlConsoleExe;
  FWork := TPath.Combine(TDLTemp.NewTestDir('v312fmt', 'Console'), 'order desk');
  TDirectory.CreateDirectory(FWork);
  FEngine := TDLPaths.EngineExe;
  FOldLocal := GetEnvironmentVariable(LOCAL);
  Assert.IsTrue(FileExists(TPath.Combine(ExtractFilePath(FEngine), 'yadf2\YADF2.exe')), 'the engine folder has the formatter');
  Win32Check(SetEnvironmentVariable(LOCAL, PChar(Scratch('local'))));
  { a yadf.ini beside the unit goes before the YADF profile of whoever runs the tests }
  TFile.Copy(TPath.Combine(ExtractFilePath(FEngine), 'yadf2\method-defaults.ini'), Scratch('yadf.ini'));
end;

procedure TDLTV312FormatConsoleTest.TearDownFixture;
begin
  SetEnvironmentVariable(LOCAL, PChar(FOldLocal));
end;

procedure TDLTV312FormatConsoleTest.Setup;
begin
  TFile.WriteAllText(Scratch('uOrders.pas'), HEAD + SEND + TAIL);
end;

procedure TDLTV312FormatConsoleTest.Start(const pMore: TArray<string>; const pCheck: TProc<TDLGuiApp>);
begin
  var Args: TArray<string> := ['--test-names', '--engine', FEngine, '--state', Scratch('state.json'), '--file', Scratch('uOrders.pas')] + pMore;
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App: TDLGuiApp := TDLGuiApp.Create(FExe, Args);
      try
        pCheck(App);
      finally
        App.Free;
      end;
    end);
end;

class procedure TDLTV312FormatConsoleTest.Says(pApp: TDLGuiApp; const pText: string);
begin
  Assert.IsTrue(pApp.WaitText(MESSAGE_BOX, pText), Format('expected "%s", the page says: %s', [pText, pApp.Text(MESSAGE_BOX)]));
end;

procedure TDLTV312FormatConsoleTest.IsUnit(const pText: string);
begin
  Assert.AreEqual(HEAD + pText + TAIL, TFile.ReadAllText(Scratch('uOrders.pas')));
end;

procedure TDLTV312FormatConsoleTest.Gui_ToolsMenu_PreviewApplyUndo;
begin
  Start(['--format-method', '--line', SEND_LINE, '--column', '1'],
    procedure(pApp: TDLGuiApp)
    begin
      Says(pApp, PREVIEW);
      Assert.IsTrue(pApp.Shown(AFTER), 'the page is in front');
      Assert.AreEqual(SEND, pApp.Text(BEFORE));
      Assert.AreEqual(SEND_NEW, pApp.Text(AFTER));
      IsUnit(SEND);
      Assert.IsTrue(pApp.WaitNoChildren);
      pApp.Click(APPLY);
      Says(pApp, 'Written.');
      IsUnit(SEND_NEW);
      Assert.Contains(pApp.Text(MESSAGE_BOX), Scratch('local'), 'the backup is named');
      Assert.IsFalse(pApp.Enabled(APPLY), 'nothing is left to write');
      Assert.IsTrue(pApp.WaitNoChildren);
      pApp.Click(UNDO);
      Says(pApp, 'Taken back.');
      IsUnit(SEND);
    end);
end;

procedure TDLTV312FormatConsoleTest.Gui_MenuCommandAndRefusal;
begin
  Start([],
    procedure(pApp: TDLGuiApp)
    begin
      Assert.IsTrue(pApp.WaitText('edtFile', 'uOrders.pas'));
      Assert.IsTrue(pApp.WaitNoChildren);
      pApp.MenuClick(MENU_SOURCE, ITEM_FORMAT);
      Says(pApp, 'Give a line inside a method');
      pApp.SetText('edtFileLine', '1');
      pApp.MenuClick(MENU_SOURCE, ITEM_FORMAT);
      Says(pApp, REFUSED);
      Assert.IsFalse(pApp.Enabled(APPLY));
      Assert.IsTrue(pApp.WaitNoChildren);
      pApp.SetText('edtFileLine', SEND_LINE);
      pApp.Click('btnFileFormat');
      Says(pApp, PREVIEW);
      Assert.IsTrue(pApp.WaitNoChildren);
      pApp.Click(APPLY);
      Says(pApp, 'Written.');
      Assert.IsTrue(pApp.WaitNoChildren);
      pApp.MenuClick(MENU_SOURCE, ITEM_UNDO);
      Says(pApp, 'Taken back.');
      IsUnit(SEND);
    end);
end;

procedure TDLTV312FormatConsoleTest.Gui_ApplyAfterAChange;
begin
  Start(['--format-method', '--line', SEND_LINE],
    procedure(pApp: TDLGuiApp)
    begin
      Says(pApp, PREVIEW);
      Assert.IsTrue(pApp.WaitNoChildren);
      TFile.WriteAllText(Scratch('uOrders.pas'), HEAD + '// mine' + EOL + SEND + TAIL);
      pApp.Click(APPLY);
      Says(pApp, 'Not written: the file was changed after the preview.');
      IsUnit('// mine' + EOL + SEND);
    end);
end;

procedure TDLTV312FormatConsoleTest.Gui_UndoOfARepair;
const
  OUTPUT = 'memOutput';
begin
  var Broken: string := SEND.Replace('I := 2;', 'I := 2;;');
  TFile.WriteAllText(Scratch('uOrders.pas'), HEAD + Broken + TAIL);
  Start([],
    procedure(pApp: TDLGuiApp)
    begin
      Assert.IsTrue(pApp.WaitText('edtFile', 'uOrders.pas'));
      Assert.IsTrue(pApp.WaitNoChildren);
      pApp.SelectPage('pcMain', 0);
      pApp.MenuClick(MENU_OPTIONS, ITEM_ASK); { no question before a write }
      pApp.SetText('edtCommand', Format('drag-lint lint --in "%s" --fix --apply', [Scratch('uOrders.pas')]));
      pApp.Click('btnRun');
      Assert.IsTrue(pApp.WaitText(OUTPUT, 'autofix: applied'), pApp.Text(OUTPUT));
      { the end of the process is not enough: the window has to know it }
      Assert.IsTrue(pApp.WaitText('lblStatus', 'exit 0'), pApp.Text('lblStatus'));
      IsUnit(SEND);
      pApp.MenuClick(MENU_SOURCE, ITEM_UNDO);
      Assert.IsTrue(pApp.WaitText(OUTPUT, 'taken back: '), pApp.Text(OUTPUT));
      IsUnit(Broken);
    end);
end;

procedure TDLTV312FormatConsoleTest.Gui_MethodOfTheList;
const
  SEND_ROW = 2;  { unit, class, method }
begin
  TFile.WriteAllText(Scratch('Desk.dpr'), 'program Desk;' + EOL + 'uses uOrders in ''uOrders.pas'';' + EOL + 'begin' + EOL + 'end.' + EOL);
  var R: TDLProcResult := TDLProcess.Run(FEngine, ['index', '--project', Scratch('Desk.dpr'), '--db', Scratch('_D-RAG\Desk.sqlite')], FWork);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Start(['--word', 'Send'],
    procedure(pApp: TDLGuiApp)
    begin
      Assert.IsTrue(pApp.WaitText('lblStatus', 'uOrders.pas: ready'), pApp.Text('lblStatus'));
      Assert.IsTrue(pApp.ViewCount('lvFileStructure') > SEND_ROW, 'the structure is shown');
      pApp.Click('btnFileFormat');
      Says(pApp, PREVIEW);
      Assert.AreEqual(SEND_NEW, pApp.Text(AFTER));
      { a refusal between the two, so that the second preview is not the first one }
      pApp.SetText('edtFileLine', '1');
      pApp.Click('btnFileFormat');
      Says(pApp, REFUSED);
      { the line of the declaration, as the list gives it }
      pApp.SetText('edtFileLine', '5');
      pApp.Click('btnFileFormat');
      Says(pApp, PREVIEW);
      Assert.AreEqual(SEND_NEW, pApp.Text(AFTER));
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312FormatRequestTest);
  TDUnitX.RegisterTestFixture(TDLTV312FormatConsoleTest);

end.
