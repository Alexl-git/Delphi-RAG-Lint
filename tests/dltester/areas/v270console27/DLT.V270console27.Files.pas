unit DLT.V270console27.Files;

/// <summary>The Current file tab: the pure readers (DRagLint.Console.FileFacts) and the launched dl-console.exe.</summary>
/// <remarks>Every window opens on a desktop of its own; the editor is replaced by --open-log.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Pure cases, no window.</summary>
  [TestFixture]
  [Category('v270console27')]
  TDLTV270Console27FactsTest = class
  public
    /// <summary>The innermost routine around the line is the symbol: in its body, and on its declaration.</summary>
    [Test] procedure Line_InnermostSymbol;
    /// <summary>A line that only the unit itself holds has no symbol.</summary>
    [Test] procedure Line_OutsideEverySymbol;
    /// <summary>The structure rows open the file at the declaration and name the symbol in full.</summary>
    [Test] procedure Outline_Rows;
    /// <summary>sql rows are positional; start_line is the line a row opens, null is an empty cell.</summary>
    [Test] procedure Sql_Rows;
    /// <summary>A path with an apostrophe stays one literal in the query.</summary>
    [Test] procedure Uses_QuotesThePath;
    /// <summary>bound of a usages answer; '' when there is none.</summary>
    [Test] procedure Bound_Symbol;
    /// <summary>The first whole word counts, in any case.</summary>
    [Test] procedure Word_Column;
    /// <summary>The nearest index above a file is used; two in one folder are no answer.</summary>
    [Test] procedure Near_OneIndexOrNone;
    /// <summary>The wait of these tests reads a log that a program is writing, and one that is closed to everybody for a moment.</summary>
    [Test] procedure Log_ReadWhileWritten;
  end;

  /// <summary>The launched console, Current file tab.</summary>
  [TestFixture]
  [Category('v270console27')]
  TDLTV270Console27FileTest = class
  strict private
    FWork: string;
    FExe: string;
    function Scratch(const pFile: string): string;
  public
    /// <summary>Builds the console and a small indexed project in a folder with a blank.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>--show "outline --in U" opens the tab: structure, uses and findings; picking a routine fills callers and callees, and
    /// rows open in the editor, also a callee, whose place is asked from the index.</summary>
    [Test] procedure Gui_UnitAndSymbol;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  Winapi.Windows,
  DLT.GuiDriver,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.BuiltExes,
  DLT.Temp,
  DLT.UnderLoad,
  DLT.WorkDir,
  DRagLint.Console.FileFacts,
  DRagLint.Console.Results;

const
  OUTLINE = '[ {"kind": "unit", "name": "U", "qname": "U", "line": 1, "end_line": 40},'
    + ' {"kind": "class", "name": "TShape", "qname": "U.TShape", "line": 4, "end_line": 7},'
    + ' {"kind": "method", "name": "Draw", "qname": "U.TShape.Draw", "line": 5, "end_line": 5, "impl_start_line": 10, "impl_end_line": 13} ]';
  DB_FILE = '_D-RAG\Small.sqlite';
  WAIT_MS = 60000;
  STEP_MS = 100;

{ The console may write the log at the same moment: a file that cannot be opened now is looked at again. }
function WaitLog(const pFile, pPart: string): Boolean;
begin
  Result := TDLUnderLoad.WaitUntil('log of DL Console',
    function: Boolean
    begin
      try
        Result := TDLWorkDir.ReadShared(pFile).Contains(pPart);
      except
        on EStreamError do Result := False;
      end;
    end, WAIT_MS, STEP_MS);
end;

{ TDLTV270Console27FactsTest }

procedure TDLTV270Console27FactsTest.Line_InnermostSymbol;
begin
  Assert.AreEqual('U.TShape.Draw', SymbolAtLine(OUTLINE, 12), 'body');
  Assert.AreEqual('U.TShape.Draw', SymbolAtLine(OUTLINE, 5), 'declaration, inside the class');
  Assert.AreEqual('U.TShape', SymbolAtLine(OUTLINE, 6), 'the class around it');
end;

procedure TDLTV270Console27FactsTest.Line_OutsideEverySymbol;
begin
  Assert.AreEqual('', SymbolAtLine(OUTLINE, 30));
  Assert.AreEqual('', SymbolAtLine(OUTLINE, 0));
end;

procedure TDLTV270Console27FactsTest.Log_ReadWhileWritten;
const
  LINE: RawByteString = 'uSmall.pas:22';
  CLOSED_MS = 500;
  SHARES: array[0..1] of Word = (fmShareDenyNone, fmShareExclusive);
begin
  var Work: string := TDLWorkDir.New('v270log');
  try
    for var Share: Word in SHARES do
    begin
      var Log: string := TPath.Combine(Work, Share.ToString + '.log');
      TFile.WriteAllText(Log, '');
      var Writer: TFileStream := TFileStream.Create(Log, fmOpenWrite or Share);
      var Closes: TThread := nil;
      try
        Writer.WriteBuffer(LINE[1], Length(LINE));
        if Share = fmShareExclusive then
        begin
          Closes := TThread.CreateAnonymousThread(procedure  // dl:ok exception-escapes-thread@0ecc -- closing a file; a writer left open shows in the assert on WaitLog (INT37)
            begin
              Sleep(CLOSED_MS);
              FreeAndNil(Writer);
            end);
          Closes.FreeOnTerminate := False;
          Closes.Start;
        end;
        Assert.IsTrue(WaitLog(Log, string(LINE)), 'share mode ' + Share.ToString);
      finally
        Closes.Free;
        Writer.Free;
      end;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV270Console27FactsTest.Outline_Rows;
var
  Rows: TDLResultSet;
begin
  Assert.IsTrue(OutlineRows('NOTE: x'#10 + OUTLINE, 'C:\w\U.pas', Rows));
  Assert.AreEqual(3, Integer(Length(Rows.Rows)));
  Assert.AreEqual('U.TShape.Draw', Rows.Rows[2].Cells[OUTLINE_QNAME_CELL]);
  Assert.AreEqual('C:\w\U.pas', Rows.Rows[2].FileName);
  Assert.AreEqual(5, Rows.Rows[2].Line);
  Assert.IsFalse(OutlineRows('ERROR: file not found', 'C:\w\U.pas', Rows), 'an error is no structure');
end;

procedure TDLTV270Console27FactsTest.Sql_Rows;
var
  Rows: TDLResultSet;
begin
  Assert.IsTrue(SqlRows('{ "schema": "sql/1", "columns": [ {"name": "unit_name"}, {"name": "start_line"}, {"name": "path"} ],'
    + ' "rows": [ ["SysUtils", 7, null], ["V", 8, "C:\\w\\V.pas"] ], "row_count": 2 }', 'C:\w\U.pas', Rows));
  Assert.AreEqual(2, Integer(Length(Rows.Rows)));
  Assert.AreEqual('SysUtils', Rows.Rows[0].Cells[0]);
  Assert.AreEqual('', Rows.Rows[0].Cells[2]);
  Assert.AreEqual(8, Rows.Rows[1].Line);
  Assert.AreEqual('C:\w\U.pas', Rows.Rows[1].FileName, 'the uses clause, not the used unit');
end;

procedure TDLTV270Console27FactsTest.Uses_QuotesThePath;
begin
  Assert.Contains(UsesQuery('C:\it''s\U.pas'), '(''C:\it''''s\U.pas'')');
end;

procedure TDLTV270Console27FactsTest.Bound_Symbol;
begin
  Assert.AreEqual('U.TShape.Draw', BoundSymbol('{ "name": "Draw", "bound": "U.TShape.Draw" }'));
  Assert.AreEqual('', BoundSymbol('{ "name": "Draw" }'));
  Assert.AreEqual('', BoundSymbol('ERROR: no such file'));
end;

procedure TDLTV270Console27FactsTest.Word_Column;
begin
  Assert.AreEqual(10, ColumnOfWord('  Moved; move(X);', 'Move'), 'not inside Moved');
  Assert.AreEqual(1, ColumnOfWord('Move', 'Move'), 'the whole line');
  Assert.AreEqual(0, ColumnOfWord('  Moved;', 'Move'));
  Assert.AreEqual(0, ColumnOfWord('  X;', ''));
end;

procedure TDLTV270Console27FactsTest.Near_OneIndexOrNone;
var
  Root: string;
begin
  Root := TDLTemp.NewTestDir('V270Console27', 'near');
  TDirectory.CreateDirectory(TPath.Combine(Root, 'src\deep'));
  TDirectory.CreateDirectory(TPath.Combine(Root, '_D-RAG'));
  TFile.WriteAllText(TPath.Combine(Root, '_D-RAG\App.sqlite'), '');
  Assert.AreEqual('', DbNear(TPath.Combine(Root, 'src\deep\U.pas')), 'an index without a project is not taken');
  TFile.WriteAllText(TPath.Combine(Root, 'App.dpr'), '');
  Assert.AreEqual(TPath.Combine(Root, '_D-RAG\App.sqlite'), DbNear(TPath.Combine(Root, 'src\deep\U.pas')));
  Assert.AreEqual(TPath.Combine(Root, 'App.dpr'), ProjectOfDb(TPath.Combine(Root, '_D-RAG\App.sqlite')));
  TFile.WriteAllText(TPath.Combine(Root, '_D-RAG\Two.sqlite'), '');
  TFile.WriteAllText(TPath.Combine(Root, 'Two.dpr'), '');
  Assert.AreEqual('', DbNear(TPath.Combine(Root, 'src\deep\U.pas')), 'two projects: no guess');
end;

{ TDLTV270Console27FileTest }

function TDLTV270Console27FileTest.Scratch(const pFile: string): string;
begin
  Result := TPath.Combine(FWork, pFile);
end;

procedure TDLTV270Console27FileTest.SetupFixture;
var
  R: TDLProcResult;
begin
  FExe := DlConsoleExe;
  FWork := TPath.Combine(TDLTemp.NewTestDir('V270Console27', 'file'), 'a b');
  TDirectory.CreateDirectory(FWork);
  TFile.WriteAllText(Scratch('Small.dpr'), 'program Small;'#13#10'uses uSmall in ''uSmall.pas'', uSpare in ''uSpare.pas'';'#13#10'begin'#13#10'  SmallHello;'#13#10'end.'#13#10);
  TFile.WriteAllText(Scratch('uSpare.pas'), 'unit uSpare;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  TFile.WriteAllText(Scratch('uSmall.pas'), 'unit uSmall;'#13#10'interface'#13#10'uses SysUtils, uSpare;'#13#10'type'#13#10'  TShape = class'#13#10
    + '    procedure Draw;'#13#10'    procedure Move;'#13#10'  end;'#13#10'procedure SmallHello;'#13#10'implementation'#13#10
    + 'procedure TShape.Draw;'#13#10'begin'#13#10'  Move;'#13#10'end;'#13#10'procedure TShape.Move;'#13#10'begin'#13#10'end;'#13#10
    + 'procedure SmallHello;'#13#10'var S: TShape;'#13#10'begin'#13#10'  S := TShape.Create;'#13#10'  S.Draw;'#13#10'end;'#13#10'end.'#13#10);
  { two findings are wanted, and empty-procedure-body is OFF by default since 2.9; the console runs the engine itself, so the project switches it on }
  TFile.WriteAllText(Scratch('drag-lint-lint.json'), '{"enabled":["object-leak","empty-procedure-body"]}');
  R := TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', Scratch('Small.dpr'), '--db', Scratch(DB_FILE)], FWork);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

procedure TDLTV270Console27FileTest.Gui_UnitAndSymbol;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', Scratch('unit.json'), '--project',
        Scratch('Small.dpr'), '--open-log', Scratch('unit.log'), '--show', 'outline --in "' + Scratch('uSmall.pas') + '"']);
      try
        Assert.IsTrue(App.WaitText('lblStatus', 'uSmall.pas: ready'), App.Text('lblStatus'));
        Assert.IsTrue(App.Shown('pnlFile'), 'the Current file tab is in front');
        Assert.AreEqual(2, App.ViewCount('lvFileUses'), 'SysUtils and uSpare');
        Assert.AreEqual(1, App.ViewCount('lvFileUsesAudit'), 'uSpare is not needed');
        Assert.IsTrue(App.ViewCount('lvFileStructure') >= 5, 'unit, class, two methods, a routine');
        Assert.IsTrue(App.ViewCount('lvFileFindings') > 1, 'the object is never freed');
        App.SetText('edtFileFilter', 'no such text');
        Assert.AreEqual(0, App.ViewCount('lvFileFindings'), 'filtered away');
        Assert.AreEqual(0, App.ViewCount('lvFileUses'), 'in every list');
        App.SetText('edtFileFilter', 'SYSUTILS');
        Assert.AreEqual(1, App.ViewCount('lvFileUses'), 'found in any case');
        App.SetText('edtFileFilter', '');
        Assert.IsTrue(App.ViewCount('lvFileFindings') > 1, 'all rows are back');
        App.SetText('edtFileSymbol', 'uSmall.TShape.Draw');
        App.Click('btnFileSymbol');
        Assert.IsTrue(App.WaitTreeCount('tvCallView', 7), 'five branches, SmallHello calls it, it calls Move');
        Assert.IsTrue(App.WaitViewCount('lvFileUsages', 2), 'its declaration and one call, not ' + App.ViewCount('lvFileUsages').ToString);
        App.SelectPage('pcFile', 1);
        App.DoubleClickRow('lvFileUsages', 1);
        Assert.IsTrue(WaitLog(Scratch('unit.log'), 'uSmall.pas:22'), 'the call opens in the editor');
        App.SetText('edtFileLine', '13');
        App.Click('btnFileShow');
        Assert.IsTrue(App.WaitText('lblStatus', 'uSmall.pas: ready'), App.Text('lblStatus'));
        Assert.AreEqual('uSmall.TShape.Draw', App.Text('edtFileSymbol'), 'the routine around line 13');
        App.SetText('edtFileLine', '22');
        App.SetText('edtFileColumn', '3');
        App.Click('btnFileShow');
        Assert.IsTrue(App.WaitText('lblStatus', 'uSmall.pas: ready'), App.Text('lblStatus'));
        Assert.IsTrue(App.Text('edtFileSymbol') <> 'uSmall.TShape.Draw', 'column 3 is the variable S: ' + App.Text('edtFileSymbol'));
        App.SetText('edtFileColumn', '5');
        App.Click('btnFileShow');
        Assert.IsTrue(App.WaitText('lblStatus', 'uSmall.pas: ready'), App.Text('lblStatus'));
        Assert.AreEqual('uSmall.TShape.Draw', App.Text('edtFileSymbol'), 'the symbol at the cursor');
      finally
        App.Free;
      end;
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV270Console27FactsTest);
  TDUnitX.RegisterTestFixture(TDLTV270Console27FileTest);

end.
