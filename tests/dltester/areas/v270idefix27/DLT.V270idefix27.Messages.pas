unit DLT.V270idefix27.Messages;

/// <summary>What the plugin tells the user when a chart or a report cannot be shown (IDEFIX27, 2.7).</summary>
/// <remarks>The exits of drag-lint-view.exe (contract with lane CONSOLE27: 3 = WebView2 missing, 4 = installed but did not start,
/// its reason in an "error" event) and the report question of a unit that no index covers. No engine run. Category v270idefix27.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Texts of DragLint.Plugin.ChartHost and DragLint.Plugin.ReportText.</summary>
  [TestFixture]
  [Category('v270idefix27')]
  TDLV270Idefix27MessagesTest = class
  public
    /// <summary>Exit 4 is a class of its own, falls back to the browser and showed no page.</summary>
    [Test] procedure ExitFourIsWebViewFailed;
    /// <summary>The text for exit 4 says what happened and what to do, and shows the viewer's reason.</summary>
    [Test] procedure FailedStartSaysCauseAndRemedy;
    /// <summary>The viewer's reason is shown for exit 3 and 4 and for no other exit.</summary>
    [Test] procedure ReasonOnlyWhereItBelongs;
    /// <summary>A viewer that dies after it showed a chart: plain words with the code; exit 0 is only "closed".</summary>
    [Test] procedure EndedAfterShowing;
    /// <summary>The unit is read from the engine's own text, also with a stderr note before it; no other reason matches.</summary>
    [Test] procedure UnindexedFileIsReadFromTheEngineText;
    /// <summary>The engine's text names register-project with --apply.</summary>
    [Test] procedure EngineTextNamesRegisterProject;
    /// <summary>The IDE questions name unit, project and manifest and no command line.</summary>
    [Test] procedure IdeQuestionsNeedNoCommandLine;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Charts.AskVerb,
  DragLint.Plugin.ChartHost,
  DragLint.Plugin.ReportText;

const
  UNIT_FILE = 'C:\Work\My App\Shop.Orders.pas';
  REASON = 'WebView2 131.0 is installed but did not start: 0x800700AA The requested resource is in use.';
  CRASH = $C0000005;

procedure TDLV270Idefix27MessagesTest.ExitFourIsWebViewFailed;
begin
  Assert.AreEqual(Ord(vheWebViewFailed), Ord(ClassifyViewHostExit(VIEW_HOST_EXIT_WEBVIEW_FAILED)));
  Assert.IsTrue(ViewHostExitFallsBack(vheWebViewFailed), 'falls back to the browser');
  Assert.IsTrue(ViewHostShowedNoPage(vheWebViewFailed), '4 showed no page');
  Assert.IsTrue(ViewHostShowedNoPage(vheNoWebView2), '3 showed no page');
  Assert.IsFalse(ViewHostShowedNoPage(vheClosed), 'CONTROL: a closed viewer');
  Assert.IsFalse(ViewHostShowedNoPage(vheOther), 'CONTROL: a crash may come after a page');
end;

procedure TDLV270Idefix27MessagesTest.FailedStartSaysCauseAndRemedy;
begin
  var Text: string:= ViewHostExitMessage(VIEW_HOST_EXIT_WEBVIEW_FAILED, REASON);
  Assert.Contains(Text, 'did not start');
  Assert.Contains(Text, 'ask the question again');
  Assert.Contains(Text, 'browser');
  Assert.Contains(Text, REASON);
  Assert.DoesNotContain(ViewHostExitMessage(VIEW_HOST_EXIT_WEBVIEW_FAILED), 'viewer says', 'no reason, no empty quote');
end;

procedure TDLV270Idefix27MessagesTest.ReasonOnlyWhereItBelongs;
begin
  Assert.Contains(ViewHostExitMessage(VIEW_HOST_EXIT_NO_WEBVIEW2, REASON), REASON);
  Assert.DoesNotContain(ViewHostExitMessage(VIEW_HOST_EXIT_USAGE, REASON), REASON);
  Assert.DoesNotContain(ViewHostExitMessage(CRASH, REASON), REASON);
end;

procedure TDLV270Idefix27MessagesTest.EndedAfterShowing;
begin
  Assert.Contains(ViewHostEndedMessage(VIEW_HOST_EXIT_CLOSED), 'was closed');
  Assert.DoesNotContain(ViewHostEndedMessage(VIEW_HOST_EXIT_CLOSED), 'unexpectedly');
  Assert.Contains(ViewHostEndedMessage(CRASH), 'unexpectedly');
  Assert.Contains(ViewHostEndedMessage(CRASH), 'C0000005');
  Assert.Contains(ViewHostEndedMessage(CRASH), 'Ask the question again');
end;

procedure TDLV270Idefix27MessagesTest.UnindexedFileIsReadFromTheEngineText;
begin
  var Refusal: string:= 'ask-report: ' + UnindexedFileMessage(UNIT_FILE, 0);
  Assert.AreEqual(UNIT_FILE, UnindexedFileOf(Refusal));
  Assert.AreEqual(UNIT_FILE, UnindexedFileOf('drag-lint: note: something else' + sLineBreak + Refusal + sLineBreak));
  Assert.AreEqual('', UnindexedFileOf('ask-report: file not found: ' + UNIT_FILE), 'CONTROL: another setup problem');
  Assert.AreEqual('', UnindexedFileOf('ask-report: 2 indexes cover ' + UNIT_FILE + ': a.sqlite, b.sqlite -- pass --project <x.dproj> to pick one'),
    'CONTROL: several indexes');
  Assert.AreEqual('', UnindexedFileOf(''));
end;

procedure TDLV270Idefix27MessagesTest.EngineTextNamesRegisterProject;
begin
  Assert.Contains(UnindexedFileMessage(UNIT_FILE, 0), 'drag-lint register-project <x.dproj> --apply');
  Assert.Contains(UnindexedFileMessage(UNIT_FILE, 0), '--project <x.dproj>', 'a registered project is still named the old way');
end;

procedure TDLV270Idefix27MessagesTest.IdeQuestionsNeedNoCommandLine;
begin
  for var Text: string in TArray<string>.Create(RegisterProjectQuestion(NoIndexSentence(UNIT_FILE), 'C:\Work\App.dproj', 'C:\dl\drag-lint.json'),
    NotInProjectIndexQuestion(UNIT_FILE, 'C:\Work\App.dproj')) do
  begin
    Assert.Contains(Text, 'Shop.Orders.pas');
    Assert.Contains(Text, 'C:\Work\App.dproj');
    Assert.DoesNotContain(Text, '--');
  end;
  Assert.Contains(RegisterProjectQuestion('', 'C:\Work\App.dproj', 'C:\dl\drag-lint.json'), 'C:\dl\drag-lint.json');
  Assert.Contains(RegisterProjectQuestion('', 'P', 'M'), 'Nothing has been changed yet');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270Idefix27MessagesTest);

end.