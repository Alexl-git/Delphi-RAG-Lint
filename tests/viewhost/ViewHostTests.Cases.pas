unit ViewHostTests.Cases;

{ G-78 (plan S2): the IDE-free half of the drag-lint Chart panel and its host drag-lint-view.exe
  (DRagLint.Core.ViewHost) plus the panel form of the plugin's ask command line
  (DragLint.Plugin.ReportText.BuildAskCmdLine with an out-root). }

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TViewHostCases = class
  public
    [Test] procedure ParsesEveryFlag;
    [Test] procedure RefusesAnUnknownFlagAndAMissingValue;
    [Test] procedure RefusesANonNumericHwnd;
    [Test] procedure TabPayloadRoundTrips;
    [Test] procedure TabPayloadRefusesATabInTheBundle;
    [Test] procedure OpenFrameMatchesThePipeContract;
    [Test] procedure OpenFrameRefusesBadInput;
    [Test] procedure FindsThePageOfAFileAFolderAndAnOutRoot;
    [Test] procedure RecentreArgsCarryEveryDbAndTheOutRoot;
    [Test] procedure RecentreRefusesAForeignQuestionOrTarget;
    [Test] procedure QuotesLikeCommandLineToArgvW;
    [Test] procedure HostCmdLineNamesParentPidEngineAndDbs;
    [Test] procedure FallbackReasons;
    [Test] procedure FoldersLiveUnderLocalAppData;
    [Test] procedure AskForThePanelWritesAnOutRootAndNoOpen;
    [Test] procedure AskWithoutAnOutRootStillOpensTheBrowser;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.DateUtils,
  DRagLint.Core.ViewHost, DragLint.Plugin.ReportText;

procedure TViewHostCases.ParsesEveryFlag;
begin
  var A:= ParseViewArgs(['--parent-hwnd', '4242', '--parent-pid', '77', '--bundle', 'C:\b\x', '--title', 'who-calls X',
    '--engine', 'C:\e\drag-lint.exe', '--db', 'C:\d\a.sqlite', '--db', 'C:\d\b.sqlite', '--udf', 'C:\u',
    '--open-pipe', '\\.\pipe\t1', '--log', 'C:\l.txt', '--steps', 'C:\s.txt']);
  Assert.AreEqual('', A.Error);
  Assert.AreEqual<NativeUInt>(4242, A.ParentHwnd);
  Assert.AreEqual<Cardinal>(77, A.ParentPid);
  Assert.AreEqual('C:\b\x', A.Bundle);
  Assert.AreEqual('who-calls X', A.Title);
  Assert.AreEqual('C:\e\drag-lint.exe', A.Engine);
  Assert.AreEqual<Integer>(2, Length(A.Dbs));
  Assert.AreEqual('C:\d\b.sqlite', A.Dbs[1]);
  Assert.AreEqual('C:\u', A.UserDataFolder);
  Assert.AreEqual('\\.\pipe\t1', A.OpenPipe);
  Assert.AreEqual('C:\l.txt', A.Log);
  Assert.AreEqual('C:\s.txt', A.Steps);
end;

procedure TViewHostCases.RefusesAnUnknownFlagAndAMissingValue;
begin
  Assert.AreNotEqual('', ParseViewArgs(['--bogus']).Error);
  Assert.AreNotEqual('', ParseViewArgs(['--bundle']).Error);
  Assert.AreEqual('', ParseViewArgs([]).Error, 'no arguments = an empty top-level viewer');
end;

procedure TViewHostCases.RefusesANonNumericHwnd;
begin
  Assert.AreNotEqual('', ParseViewArgs(['--parent-hwnd', 'abc']).Error);
  Assert.AreNotEqual('', ParseViewArgs(['--parent-pid', '-1']).Error);
end;

procedure TViewHostCases.TabPayloadRoundTrips;
var
  B, T: string;
begin
  var P:= EncodeTabPayload('C:\out\who-calls-X', 'who-calls'#9'X'#13#10);
  Assert.AreEqual('C:\out\who-calls-X'#9'who-calls X  ', P);
  Assert.IsTrue(DecodeTabPayload(P, B, T));
  Assert.AreEqual('C:\out\who-calls-X', B);
  Assert.AreEqual('who-calls X  ', T);
  Assert.IsTrue(DecodeTabPayload('C:\only', B, T), 'a payload with no title still opens');
  Assert.AreEqual('', T);
end;

procedure TViewHostCases.TabPayloadRefusesATabInTheBundle;
var
  B, T: string;
begin
  Assert.AreEqual('', EncodeTabPayload('C:\a'#9'b', 't'));
  Assert.AreEqual('', EncodeTabPayload('', 't'));
  Assert.IsFalse(DecodeTabPayload('', B, T));
  Assert.IsFalse(DecodeTabPayload(#9'title', B, T));
end;

procedure TViewHostCases.OpenFrameMatchesThePipeContract;
begin
  Assert.AreEqual('C:\src\Unit1.pas'#9'42'#10, OpenSourceFrame('C:\src\Unit1.pas', 42));
end;

procedure TViewHostCases.OpenFrameRefusesBadInput;
begin
  Assert.AreEqual('', OpenSourceFrame('', 1));
  Assert.AreEqual('', OpenSourceFrame('C:\a'#9'b.pas', 1));
  Assert.AreEqual('', OpenSourceFrame('C:\a'#10'b.pas', 1));
  Assert.AreEqual('', OpenSourceFrame('C:\a.pas', 0));
end;

procedure TViewHostCases.FindsThePageOfAFileAFolderAndAnOutRoot;
begin
  var Root:= TPath.Combine(TPath.GetTempPath, 'viewhost_' + TGUID.NewGuid.ToString);
  try
    var Bundle:= TPath.Combine(Root, 'who-calls-X');
    TDirectory.CreateDirectory(Bundle);
    var Page:= TPath.Combine(Bundle, 'index.html');
    TFile.WriteAllText(Page, '<html></html>');
    Assert.AreEqual(Page, FindBundlePage(Page), 'the page itself');
    Assert.AreEqual(Page, FindBundlePage(Bundle), 'the bundle folder');
    Assert.AreEqual(Page, FindBundlePage(Root), 'an out-root: the bundle one level down');
    Assert.AreEqual('', FindBundlePage(TPath.Combine(Root, 'nope')), 'nothing there');
    var Older:= TPath.Combine(Root, 'aaa-older');
    TDirectory.CreateDirectory(Older);
    TFile.WriteAllText(TPath.Combine(Older, 'index.html'), '<html></html>');
    TFile.SetLastWriteTime(TPath.Combine(Older, 'index.html'), IncHour(Now, -2));
    Assert.AreEqual(Page, FindBundlePage(Root), 'the newest bundle wins');
  finally
    if TDirectory.Exists(Root) then TDirectory.Delete(Root, True);
  end;
end;

procedure TViewHostCases.RecentreArgsCarryEveryDbAndTheOutRoot;
begin
  var A:= RecentreArgs('butterfly', 'U.TFoo.Bar', ['C:\a.sqlite', 'C:\b.sqlite'], 'C:\out\1');
  Assert.AreEqual('ask|butterfly|--target|U.TFoo.Bar|--db|C:\a.sqlite|--db|C:\b.sqlite|--plain|--out-root|C:\out\1',
    string.Join('|', A));
end;

procedure TViewHostCases.RecentreRefusesAForeignQuestionOrTarget;
begin
  Assert.AreEqual<Integer>(0, Length(RecentreArgs('Butterfly', 'X', [], 'C:\o')), 'upper case is not an id');
  Assert.AreEqual<Integer>(0, Length(RecentreArgs('a b', 'X', [], 'C:\o')));
  Assert.AreEqual<Integer>(0, Length(RecentreArgs('--help', 'X', [], 'C:\o')), 'a flag is not a question');
  Assert.AreEqual<Integer>(0, Length(RecentreArgs('deps', '', [], 'C:\o')));
  Assert.AreEqual<Integer>(0, Length(RecentreArgs('deps', 'X'#10'Y', [], 'C:\o')));
  Assert.IsTrue(IsRecentreQuestion('who-writes'));
end;

procedure TViewHostCases.QuotesLikeCommandLineToArgvW;
begin
  Assert.AreEqual('plain', QuoteViewArg('plain'));
  Assert.AreEqual('"a b"', QuoteViewArg('a b'));
  Assert.AreEqual('""', QuoteViewArg(''));
  Assert.AreEqual('"C:\x y\\"', QuoteViewArg('C:\x y\'));
  Assert.AreEqual('"say \"hi\""', QuoteViewArg('say "hi"'));
  Assert.AreEqual('"C:\p q\drag-lint.exe" ask "x y"', JoinCmdLine('C:\p q\drag-lint.exe', ['ask', 'x y']));
end;

procedure TViewHostCases.HostCmdLineNamesParentPidEngineAndDbs;
begin
  Assert.AreEqual('"C:\b in\drag-lint-view.exe" --parent-hwnd 1234 --parent-pid 99 --engine C:\e\drag-lint.exe --db C:\d.sqlite',
    BuildHostCmdLine('C:\b in\drag-lint-view.exe', 1234, 99, 'C:\e\drag-lint.exe', ['C:\d.sqlite']));
  Assert.AreEqual('C:\v.exe --parent-hwnd 1 --parent-pid 2', BuildHostCmdLine('C:\v.exe', 1, 2, '', []),
    'no engine, no db: neither flag');
end;

procedure TViewHostCases.FallbackReasons;
begin
  Assert.AreEqual('', FallbackReason('', True, '158.0.4370.45'), 'loader + runtime = WebView2');
  Assert.AreEqual('', FallbackReason('0', True, '158.0.4370.45'), '0 does not force');
  Assert.Contains(FallbackReason('1', True, '158.0.4370.45'), ENV_VIEW_NO_WEBVIEW2);
  Assert.Contains(FallbackReason('', False, ''), WEBVIEW2_LOADER_DLL);
  Assert.Contains(FallbackReason('', True, ''), 'runtime');
end;

procedure TViewHostCases.FoldersLiveUnderLocalAppData;
begin
  Assert.AreEqual('C:\L\drag-lint\view-host\WebView2', DefaultUserDataFolder('C:\L'));
  Assert.AreEqual('C:\L\drag-lint\charts\20261129-140506-007',
    ChartOutRoot('C:\L', EncodeDateTime(2026, 11, 29, 14, 5, 6, 7)));
end;

procedure TViewHostCases.AskForThePanelWritesAnOutRootAndNoOpen;
begin
  var C:= BuildAskCmdLine('C:\e\drag-lint.exe', 'butterfly', 'U.Bar', 'C:\s\U.pas', '', 'C:\L\charts\1');
  Assert.IsTrue(C.EndsWith(' --plain --out-root "C:\L\charts\1"'), C);
  Assert.IsFalse(C.Contains('--open'), C);
end;

procedure TViewHostCases.AskWithoutAnOutRootStillOpensTheBrowser;
begin
  var C:= BuildAskCmdLine('C:\e\drag-lint.exe', 'butterfly', 'U.Bar', 'C:\s\U.pas');
  Assert.IsTrue(C.EndsWith(' --plain --open'), C);
end;

initialization
  TDUnitX.RegisterTestFixture(TViewHostCases);

end.
