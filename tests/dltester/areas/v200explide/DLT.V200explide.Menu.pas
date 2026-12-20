unit DLT.V200explide.Menu;

/// <summary>Project Explorer from the IDE: the command lines and messages of DragLint.Plugin.ExplorerPage, checked against the
/// engine; the menu item; the VS Code flow (its own node test).</summary>
/// <remarks>The window itself needs RAD Studio and is checked by hand. Category v200explide.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>What the menu item runs and says.</summary>
  [TestFixture]
  [Category('v200explide')]
  TDLExplorerMenuTest = class
  strict private
    FFx: TT4e7Fx;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The page stands beside the index; the command lines quote every path.</summary>
    [Test] procedure CommandLines;
    /// <summary>The engine's freshness answer: 0 changed files on a fresh index, 1 after one source file changed.</summary>
    [Test] procedure ChangedFilesFromTheEngine;
    /// <summary>A page is kept only while it is newer than the index and the engine.</summary>
    [Test] procedure PageIsMadeAgainWhenOlder;
    /// <summary>Failures name the reason; a usage line is left out; an engine without the verb is called too old.</summary>
    [Test] procedure FailureMessages;
    /// <summary>The item stands under Generate and Export, and its handler asks before it shows an old index.</summary>
    [Test] procedure MenuItemIsWired;
    /// <summary>The VS Code flow: explorer.test.js passes.</summary>
    [Test] procedure VsCodeFlow;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.RegularExpressions,
  DragLint.Plugin.ExplorerPage,
  DLT.Paths,
  DLT.Explframe.Fixture,
  DLT.T4fs6.Common;

const
  DB = 'C:\My Work\_D-RAG\Shop.sqlite';

procedure TDLExplorerMenuTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v200explide');
end;

procedure TDLExplorerMenuTest.TearDown;
begin
  FFx.Free;
end;

procedure TDLExplorerMenuTest.CommandLines;
begin
  Assert.AreEqual('C:\My Work\_D-RAG\Shop.explorer.html', ExplorerPagePath(DB));
  Assert.AreEqual('"C:\e\drag-lint.exe" explorer --db "' + DB + '" --output "C:\My Work\p.tmp"',
    ExplorerCmdLine('C:\e\drag-lint.exe', DB, 'C:\My Work\p.tmp'));
  Assert.AreEqual('"C:\e\drag-lint.exe" sql --query "SELECT 1" --db "' + DB + '" --json', ExplorerFreshnessCmdLine('C:\e\drag-lint.exe', DB));
end;

procedure TDLExplorerMenuTest.ChangedFilesFromTheEngine;
begin
  TExplorerFixture.IndexShop(FFx, FFx.Db);
  var Args: TArray<string>:= ['sql', '--query', 'SELECT 1', '--db', FFx.Db, '--json'];
  Assert.AreEqual(0, ExplorerChangedFiles(FFx.Run(Args).Out), 'fresh index');
  FFx.Put('src\core\Shop.Orders.pas', FFx.Text('src\core\Shop.Orders.pas') + #10'{ changed }'#10);
  Assert.AreEqual(1, ExplorerChangedFiles(FFx.Run(Args).Out), 'one changed file');
  Assert.AreEqual(0, ExplorerChangedFiles('ERROR: cannot open the index'), 'no answer is not "old"');
  Assert.AreEqual(0, ExplorerChangedFiles('{"stale": false, "stale_files": 3}'), 'not proven');
end;

procedure TDLExplorerMenuTest.PageIsMadeAgainWhenOlder;
begin
  FFx.Put('i.sqlite', 'i');
  FFx.Put('e.exe', 'e');
  var Page:= FFx.P('i.explorer.html');
  Assert.IsFalse(IsExplorerPageCurrent(Page, FFx.P('i.sqlite'), FFx.P('e.exe')), 'no page');
  FFx.Put('i.explorer.html', 'p');
  var T:= Now;
  TFile.SetLastWriteTime(Page, T);
  TFile.SetLastWriteTime(FFx.P('i.sqlite'), IncMinute(T, -1));
  TFile.SetLastWriteTime(FFx.P('e.exe'), IncMinute(T, -1));
  Assert.IsTrue(IsExplorerPageCurrent(Page, FFx.P('i.sqlite'), FFx.P('e.exe')), 'newest');
  TFile.SetLastWriteTime(FFx.P('e.exe'), IncMinute(T, 1));
  Assert.IsFalse(IsExplorerPageCurrent(Page, FFx.P('i.sqlite'), FFx.P('e.exe')), 'newer engine');
  TFile.SetLastWriteTime(FFx.P('e.exe'), IncMinute(T, -1));
  TFile.SetLastWriteTime(FFx.P('i.sqlite'), IncMinute(T, 1));
  Assert.IsFalse(IsExplorerPageCurrent(Page, FFx.P('i.sqlite'), FFx.P('e.exe')), 'newer index');
  TFile.SetLastWriteTime(FFx.P('i.sqlite'), IncMinute(T, -1));
  FFx.Put('i.sqlite-wal', 'w');
  TFile.SetLastWriteTime(FFx.P('i.sqlite-wal'), IncMinute(T, 1));
  Assert.IsFalse(IsExplorerPageCurrent(Page, FFx.P('i.sqlite'), FFx.P('e.exe')), 'newer index log');
end;

procedure TDLExplorerMenuTest.FailureMessages;
begin
  var Res:= FFx.Run(['explorer', '--db', FFx.P('none.sqlite')]);
  var Msg:= ExplorerFailureMessage(Res.Code, Res.Out);
  Assert.Contains(Msg, 'no index at ' + FFx.P('none.sqlite'));
  Assert.DoesNotContain(Msg, 'usage:');
  Res:= FFx.Run(['no-such-verb-explorer']);
  Assert.Contains(ExplorerFailureMessage(Res.Code, Res.Out), 'too old');
  Assert.Contains(ExplorerFailureMessage(1, 'ERROR: explorer: disk full'#13#10), 'disk full');
  Assert.Contains(ExplorerFailureMessage(-1, 'CreateProcess failed'), 'CreateProcess failed');
end;

procedure TDLExplorerMenuTest.MenuItemIsWired;
begin
  var Source:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.Editor.pas'), TEncoding.ANSI);
  Assert.IsTrue(TRegEx.IsMatch(Source, 'AddWrappedItem\(SubGen, ''Project Explorer\.\.\.''\s*, InvokeProjectExplorer\)'), 'menu item');
  var Body:= TRegEx.Match(Source, '(?ms)^procedure InvokeProjectExplorer\(.*?^end;').Value;
  Assert.Contains(Body, 'ExplorerFreshnessCmdLine(');
  Assert.Contains(Body, 'OfferExplorerIndex(');
  Assert.IsTrue(Body.IndexOf('FileExists(Db)') < Body.IndexOf('ExplorerFreshnessCmdLine('), 'the missing index comes first');
end;

procedure TDLExplorerMenuTest.VsCodeFlow;
begin
  var Res:= TS6.NodeRun([TDLPaths.Repo('editors\vscode\drag-lint\test\explorer.test.js')]);
  Assert.AreEqual<Integer>(0, Res.ExitCode, Res.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLExplorerMenuTest);

end.
