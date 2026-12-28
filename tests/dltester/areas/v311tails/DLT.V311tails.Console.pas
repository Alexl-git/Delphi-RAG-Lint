unit DLT.V311tails.Console;

/// <summary>The DL Console started from the Tools menu of an old IDE: the place it works with stands in Line and Column, and a macro the
/// IDE did not replace is named in the bottom line.</summary>
/// <remarks>Reported by a user of Delphi 5 on 2026-12-28: --word "$CURTOKEN" came as that text, and the window said "ready". The four
/// Gui_Start tests are the four starts of the report. Category v311tails.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.GuiDriver;

type
  /// <summary>Raw command lines and one outline, no window.</summary>
  [TestFixture]
  [Category('v311tails')]
  TDLTV311tailsRequestTest = class
  strict private
    procedure Notice(const pTail, pNotice: string);
  public
    /// <summary>What an unreplaced macro says: with quotes, without, several at once.</summary>
    [Test] procedure Notice_Macro;
    /// <summary>No word and no line: said. No word beside a line: nothing is missing.</summary>
    [Test] procedure Notice_EmptyWord;
    /// <summary>Control: a complete line, and one without any place, say nothing.</summary>
    [Test] procedure Notice_ControlNone;
    /// <summary>$C is no number: a line or column that is a macro is 0.</summary>
    [Test] procedure Macro_IsNoNumber;
    /// <summary>Quotes and blanks around a word, a number and a file do not count.</summary>
    [Test] procedure Values_QuotesAndBlanks;
    /// <summary>The notice reaches a window that is already open.</summary>
    [Test] procedure Notice_GoesWithTheMessage;
    /// <summary>The line of a name: the body before the declaration; none and several give 0 and the count.</summary>
    [Test] procedure LineOfName_Cases;
  end;

  /// <summary>The launched console over a small indexed project.</summary>
  [TestFixture]
  [Category('v311tails')]
  TDLTV311tailsConsoleTest = class
  strict private
    FWork: string;
    FExe: string;
    function Scratch(const pFile: string): string;
    procedure Start(const pMore: TArray<string>; const pStatus: string; const pCheck: TProc<TDLGuiApp>);
    class procedure Place(pApp: TDLGuiApp; const pSymbol, pLine, pColumn: string);
  public
    /// <summary>Builds the console and the project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>--word "Total": the routine is found by its name; Line and Column show its body.</summary>
    [Test] procedure Gui_Start_Word;
    /// <summary>Control: --line and --column of the same place.</summary>
    [Test] procedure Gui_Start_LineAndColumn;
    /// <summary>--word "": the bottom line says that no word came.</summary>
    [Test] procedure Gui_Start_EmptyWord;
    /// <summary>--word "$CURTOKEN": the bottom line says that the macro was not replaced.</summary>
    [Test] procedure Gui_Start_BareMacro;
    /// <summary>A line without a column: the column it works with is shown too, and Show asks the same place again.</summary>
    [Test] procedure Gui_LineOnly;
    /// <summary>A symbol asked for by hand is the place from then on.</summary>
    [Test] procedure Gui_AskedSymbolIsThePlace;
    /// <summary>A name the unit declares twice has no one place: Line and Column stay empty and the bottom line says why.</summary>
    [Test] procedure Gui_NameDeclaredTwice;
  end;

implementation

uses
  System.IOUtils,
  Winapi.Windows,
  DRagLint.Console.FileFacts,
  DRagLint.Console.Handover,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.BuiltExes,
  DLT.Temp;

const
  READY = 'uOrders.pas: ready';
  NO_WORD = 'The IDE sent no word';
  NOT_REPLACED = 'The IDE sent no word (macro not replaced: remove the quotes)';
  TOTAL = 'uOrders.TOrder.Total';
  { the body of Total: line 15, the name in column 17 }
  UNIT_TEXT = 'unit uOrders;'#13#10'interface'#13#10'type'#13#10'  TOrder = class'#13#10'    function Total: Integer;'#13#10
    + '    procedure Twice;'#13#10'  end;'#13#10'  TOther = class'#13#10'    procedure Twice;'#13#10'  end;'#13#10'procedure Use(pOrder: TOrder);'#13#10
    + 'implementation'#13#10#13#10#13#10'function TOrder.Total: Integer;'#13#10'begin'#13#10'  Result:= 1;'#13#10'end;'#13#10
    + 'procedure TOrder.Twice;'#13#10'begin'#13#10'end;'#13#10'procedure TOther.Twice;'#13#10'begin'#13#10'end;'#13#10
    + 'procedure Use(pOrder: TOrder);'#13#10'begin'#13#10'  if pOrder.Total > 0 then'#13#10'    pOrder.Twice;'#13#10'end;'#13#10'end.'#13#10;

{ TDLTV311tailsRequestTest }

const
  PROGRAM_PART = '"C:\drag lint\dl-console.exe" ';
  ANY_FILE = '--file C:\d\uOrders.pas ';

procedure TDLTV311tailsRequestTest.Notice(const pTail, pNotice: string);
begin
  Assert.AreEqual(pNotice, RequestOfLine(PROGRAM_PART + pTail).Notice, pTail);
end;

procedure TDLTV311tailsRequestTest.Notice_Macro;
begin
  Notice(ANY_FILE + '--word "$CURTOKEN"', NOT_REPLACED);
  Notice(ANY_FILE + '--word $CURTOKEN', 'The IDE sent no word (macro not replaced: this IDE does not know $CURTOKEN, see its list of macros)');
  Notice(ANY_FILE + '--line "$ROW" --column "$COL"', 'The IDE sent no line, no column (macro not replaced: remove the quotes)');
  Notice('--file "$EDNAME" --line 72 --column 17', 'The IDE sent no file (macro not replaced: remove the quotes)');
end;

procedure TDLTV311tailsRequestTest.Notice_EmptyWord;
begin
  Assert.StartsWith(NO_WORD, RequestOfLine(PROGRAM_PART + ANY_FILE + '--word ""').Notice);
  Assert.StartsWith(NO_WORD, RequestOfLine(PROGRAM_PART + ANY_FILE + '--word').Notice, 'an empty macro without quotes');
  Notice(ANY_FILE + '--line 72 --word ""', '');
end;

procedure TDLTV311tailsRequestTest.Notice_ControlNone;
begin
  Notice(ANY_FILE + '--word "Total"', '');
  Notice(ANY_FILE + '--line 72 --column 17', '');
  Notice(ANY_FILE, '');
end;

procedure TDLTV311tailsRequestTest.Macro_IsNoNumber;
begin
  var R: TDLRequest := RequestOfLine(PROGRAM_PART + ANY_FILE + '--line "$A" --column "$C"');
  Assert.AreEqual(0, R.Line);
  Assert.AreEqual(0, R.Column);
end;

procedure TDLTV311tailsRequestTest.Values_QuotesAndBlanks;
begin
  var R: TDLRequest := RequestOfLine(PROGRAM_PART + ANY_FILE + '--word " Total " --line " 72 " --column "''17''"');
  Assert.AreEqual('Total', R.Word);
  Assert.AreEqual(72, R.Line);
  Assert.AreEqual(17, R.Column);
  Assert.AreEqual('Total', RequestFrom(['--word', '"Total"']).Word);
  Assert.AreEqual('C:\d\uOrders.pas', RequestFrom(['--file', ' "C:\d\uOrders.pas" ']).FileName);
  Assert.AreEqual('query --text "a b"', RequestFrom(['--show', 'query --text "a b"']).Show, 'control: a command keeps its quotes');
end;

procedure TDLTV311tailsRequestTest.Notice_GoesWithTheMessage;
begin
  var Wire: string := PackRequest(RequestOfLine(PROGRAM_PART + ANY_FILE + '--word "$CURTOKEN"'));
  var Data: TCopyDataStruct;
  Data.dwData := HANDOVER_ID;
  Data.cbData := Length(Wire) * SizeOf(Char);
  Data.lpData := PChar(Wire);
  var Arrived: TDLRequest;
  Assert.IsTrue(UnpackRequest(Data, Arrived));
  Assert.AreEqual(NOT_REPLACED, Arrived.Notice);
end;

procedure TDLTV311tailsRequestTest.LineOfName_Cases;
const
  OUTLINE = '[{"kind":"class","name":"TOrder","qname":"U.TOrder","line":4},' +
    '{"kind":"method","name":"Total","qname":"U.TOrder.Total","line":5,"impl_start_line":72},' +
    '{"kind":"method","name":"Twice","qname":"U.TOrder.Twice","line":6},{"kind":"method","name":"Twice","qname":"U.TOther.Twice","line":9}]';
begin
  var Count: Integer;
  Assert.AreEqual(72, LineOfName(OUTLINE, 'total', Count), 'the body');
  Assert.AreEqual(4, LineOfName(OUTLINE, 'TOrder', Count), 'no body: the declaration');
  Assert.AreEqual(9, LineOfName(OUTLINE, 'U.TOther.Twice', Count), 'the full name is one symbol');
  Assert.AreEqual(1, Count);
  Assert.AreEqual(0, LineOfName(OUTLINE, 'Twice', Count));
  Assert.AreEqual(2, Count);
  Assert.AreEqual(0, LineOfName(OUTLINE, 'Nobody', Count));
  Assert.AreEqual(0, Count);
end;

{ TDLTV311tailsConsoleTest }

function TDLTV311tailsConsoleTest.Scratch(const pFile: string): string;
begin
  Result := TPath.Combine(FWork, pFile);
end;

procedure TDLTV311tailsConsoleTest.SetupFixture;
begin
  FExe := DlConsoleExe;
  FWork := TPath.Combine(TDLTemp.NewTestDir('v311tails', 'Console'), 'order desk');
  TDirectory.CreateDirectory(FWork);
  TFile.WriteAllText(Scratch('Desk.dpr'), 'program Desk;'#13#10'uses uOrders in ''uOrders.pas'';'#13#10'begin'#13#10'  Use(nil);'#13#10'end.'#13#10);
  TFile.WriteAllText(Scratch('uOrders.pas'), UNIT_TEXT);
  var R: TDLProcResult := TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', Scratch('Desk.dpr'), '--db', Scratch('_D-RAG\Desk.sqlite')], FWork);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

{ Opens the console at uOrders.pas on a desktop of its own and waits for the text in the bottom line. }
procedure TDLTV311tailsConsoleTest.Start(const pMore: TArray<string>; const pStatus: string; const pCheck: TProc<TDLGuiApp>);
begin
  var Args: TArray<string> := ['--test-names', '--engine', TDLPaths.EngineExe, '--state', Scratch('state.json'), '--file', Scratch('uOrders.pas')] + pMore;
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App: TDLGuiApp := TDLGuiApp.Create(FExe, Args);
      try
        Assert.IsTrue(App.WaitText('lblStatus', pStatus), 'the bottom line: ' + App.Text('lblStatus'));
        pCheck(App);
      finally
        App.Free;
      end;
    end);
end;

class procedure TDLTV311tailsConsoleTest.Place(pApp: TDLGuiApp; const pSymbol, pLine, pColumn: string);
begin
  Assert.AreEqual(pSymbol, pApp.Text('edtFileSymbol'), 'Symbol');
  Assert.AreEqual(pLine, pApp.Text('edtFileLine'), 'Line');
  Assert.AreEqual(pColumn, pApp.Text('edtFileColumn'), 'Column');
end;

procedure TDLTV311tailsConsoleTest.Gui_Start_Word;
begin
  Start(['--word', 'Total'], READY,
    procedure(pApp: TDLGuiApp)
    begin
      Place(pApp, 'Total', '15', '17');
    end);
end;

procedure TDLTV311tailsConsoleTest.Gui_Start_LineAndColumn;
begin
  Start(['--line', '15', '--column', '17'], READY,
    procedure(pApp: TDLGuiApp)
    begin
      Place(pApp, TOTAL, '15', '17');
    end);
end;

procedure TDLTV311tailsConsoleTest.Gui_Start_EmptyWord;
begin
  Start(['--word', ''], NO_WORD,
    procedure(pApp: TDLGuiApp)
    begin
      Place(pApp, '', '', '');
      Assert.IsTrue(pApp.ViewCount('lvFileStructure') > 1, 'the structure of the unit is there all the same');
    end);
end;

procedure TDLTV311tailsConsoleTest.Gui_Start_BareMacro;
begin
  Start(['--word', '$CURTOKEN'], NO_WORD,
    procedure(pApp: TDLGuiApp)
    begin
      Assert.IsTrue(pApp.WaitNoChildren, 'every question is answered');
      Assert.IsTrue(pApp.Text('lblStatus').StartsWith('The IDE sent no word (macro not replaced: '), 'it stays: ' + pApp.Text('lblStatus'));
      Place(pApp, '', '', '');
    end);
end;

procedure TDLTV311tailsConsoleTest.Gui_LineOnly;
begin
  Start(['--line', '17'], READY,
    procedure(pApp: TDLGuiApp)
    begin
      Place(pApp, TOTAL, '17', '1');
      pApp.Click('btnFileShow');
      Assert.IsTrue(pApp.WaitText('lblStatus', READY), pApp.Text('lblStatus')); { the click itself has set another text }
      Place(pApp, TOTAL, '17', '1');
    end);
end;

procedure TDLTV311tailsConsoleTest.Gui_AskedSymbolIsThePlace;
begin
  Start(['--line', '27', '--column', '13'], READY,
    procedure(pApp: TDLGuiApp)
    begin
      Place(pApp, TOTAL, '27', '13');
      pApp.SetText('edtFileSymbol', 'uOrders.Use');
      pApp.Click('btnFileSymbol');
      Place(pApp, 'uOrders.Use', '25', '11');
    end);
end;

procedure TDLTV311tailsConsoleTest.Gui_NameDeclaredTwice;
begin
  Start(['--word', 'Twice'], 'Twice stands for 2 symbols of this unit',
    procedure(pApp: TDLGuiApp)
    begin
      Place(pApp, 'Twice', '', '');
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311tailsRequestTest);
  TDUnitX.RegisterTestFixture(TDLTV311tailsConsoleTest);

end.
