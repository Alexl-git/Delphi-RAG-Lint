unit DLT.V250showmsg25.Notices;

/// <summary>2.5 SHOWMSG25: the language server's window/showMessage texts a user can act on reach the IDE Messages pane
/// and the plugin log, once per session per project; the rest is only logged (DragLint.Plugin.LspNotices). Until 2.4
/// the plugin dropped every one but "settings ignored".</summary>
/// <remarks>Category v250showmsg25. The routing runs in-process; one test feeds it a real `lsp` session of the tree
/// engine; two source checks pin the wording to the server and the handler to the router (no IDE here).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Routing, repeats, the real server's messages, and the wiring.</summary>
  [TestFixture]
  [Category('v250showmsg25')]
  TDLV250ShowMsg25Test = class
  public
    /// <summary>"No library index", "no project is known" and "has no index here" go to the pane; so does a warning
    /// this plugin has never heard of.</summary>
    [Test] procedure ActionableMessagesReachThePane;
    /// <summary>The same text shows once per project, whatever the case of the project path; another project shows it
    /// again.</summary>
    [Test] procedure RepeatIsSilentWithinOneProject;
    /// <summary>Info texts without an action and the self-clearing warnings are logged, not shown.</summary>
    [Test] procedure NothingToDoIsLoggedOnly;
    /// <summary>The invalid-target-compiler warning names the opened file; it shows once per project all the same, and again
    /// for another project.</summary>
    [Test] procedure InvalidTargetShowsOncePerProject;
    /// <summary>The pane text of "no project is known" says what to do in RAD Studio and names no VS Code command; control:
    /// every other text is unchanged.</summary>
    [Test] procedure PaneTextHasIdeWording;
    /// <summary>Control: a plain window/logMessage is logged and never makes a pane line, even with the text of a
    /// message that is shown when it comes as window/showMessage; other methods and empty texts give nothing.</summary>
    [Test] procedure ControlLogMessageNeverReachesThePane;
    /// <summary>Control: "settings ignored" goes to the pane every time the server sends it, as in 2.4.</summary>
    [Test] procedure ControlSettingsIgnoredUnchanged;
    /// <summary>A real session without a library index, two files of one folder: the server sends "no library index"
    /// twice; the pane gets it once, and "no project is known" once.</summary>
    [Test] procedure RealServerSessionGivesTwoPaneLines;
    /// <summary>Every text fragment the router looks for is still in the server's source.</summary>
    [Test] procedure FragmentsAreTheServersWording;
    /// <summary>The plugin's notification handler asks the router, shows no dialog box, and the package builds the
    /// unit.</summary>
    [Test] procedure HandlerUsesTheRouter;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DragLint.Plugin.LspNotices,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Engine,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs4.Common;

const
  { LSP MessageType }
  MT_WARNING = 2;
  MT_INFO    = 3;

  PROJ_A = 'Work\Alpha.dproj';
  PROJ_B = 'Work\Beta.dproj';

  { the server's texts (DRagLint.LSP.Server.pas, ContextNotice) with sample values }
  NO_LIBRARY = 'drag-lint: no library index for platform Win64 -- library answers are refused. Index that library, or set libraries.Win64.libraryDb in C:\x\context-defaults.json.';
  NO_PROJECT = 'drag-lint: no project is known for A.pas -- answering from the Win64 library only. '
    + 'Pick one with dragLint.selectProject (draglint.setContext outside VS Code) or name it in a .dlcontext.json.';
  BAD_TARGET = 'drag-lint: target compiler D99 is not known -- linting %s at the default target D13.';
  NO_INDEX   = 'drag-lint: Alpha.dproj has no index here -- answering from the Win64 library only. Build it with: drag-lint index --project "C:\Work\Alpha.dproj"';
  NO_PLATFORM = 'drag-lint: no platform is known for A.pas -- using the default Win64. Pick one with dragLint.selectPlatform';
  SEVERAL    = 'drag-lint: A.pas belongs to several projects -- using Alpha.dproj, also in Beta.dproj. Pick another with dragLint.selectProject.';
  RUNNING    = 'drag-lint: re-index in progress for Alpha.sqlite -- answers may be incomplete.';
  STALE_CTX  = 'drag-lint: .dlcontext.json is stale (its .dproj changed) -- reading the .dproj instead.';
  FALLBACK   = 'drag-lint: using the Win64 library from context defaults (library-Win64-D13.sqlite) -- no library-Win64 store was listed in dragLint.databases.';
  REINDEX_FAILED = 'drag-lint: re-index of Alpha.sqlite failed (exit 1: x; log C:\x.log) -- answers may be incomplete; not retried.';
  UNHEARD_OF = 'drag-lint: something a later engine reports';
  RENAMED    = 'drag-lint: libraryDb C:\x\library-Win64.sqlite not found; using library-Win64-D13.sqlite (platform library renamed).';
  SETTINGS   = 'drag-lint: settings ignored: C:\Work\_D-RAG\drag-lint-project.json: not valid JSON';

  ENV_DEFAULTS = 'DRAGLINT_CONTEXT_DEFAULTS';

/// <summary>Fails unless pText, sent as pMethod at level pType in PROJ_A, is routed to pWant by a fresh router.</summary>
procedure CheckRoute(pWant: TDLLspMessageRoute; const pMethod: string; pType: Integer; const pText: string);
begin
  var LNotices: TDLLspNotices:= Default(TDLLspNotices);
  Assert.AreEqual<TDLLspMessageRoute>(pWant, LNotices.Route(PROJ_A, pMethod, pType, pText), pMethod + ': ' + pText);
end;

/// <summary>Text of a repository file.</summary>
function Source(const pRelative: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo(pRelative));
end;

procedure TDLV250ShowMsg25Test.ActionableMessagesReachThePane;
begin
  CheckRoute(lmrPane, LSP_METHOD_SHOW_MESSAGE, MT_WARNING, NO_LIBRARY);
  CheckRoute(lmrPane, LSP_METHOD_SHOW_MESSAGE, MT_WARNING, REINDEX_FAILED);
  CheckRoute(lmrPane, LSP_METHOD_SHOW_MESSAGE, MT_WARNING, UNHEARD_OF);
  CheckRoute(lmrPane, LSP_METHOD_SHOW_MESSAGE, MT_INFO, NO_PROJECT);
  CheckRoute(lmrPane, LSP_METHOD_SHOW_MESSAGE, MT_INFO, NO_INDEX);
end;

procedure TDLV250ShowMsg25Test.RepeatIsSilentWithinOneProject;
begin
  var LNotices: TDLLspNotices:= Default(TDLLspNotices);
  Assert.AreEqual<TDLLspMessageRoute>(lmrPane, LNotices.Route(PROJ_A, LSP_METHOD_SHOW_MESSAGE, MT_WARNING, NO_LIBRARY), 'first time');
  Assert.AreEqual<TDLLspMessageRoute>(lmrNone, LNotices.Route(PROJ_A, LSP_METHOD_SHOW_MESSAGE, MT_WARNING, NO_LIBRARY), 'same project again');
  Assert.AreEqual<TDLLspMessageRoute>(lmrNone, LNotices.Route(PROJ_A.ToUpper, LSP_METHOD_SHOW_MESSAGE, MT_WARNING, NO_LIBRARY), 'same project, other case');
  Assert.AreEqual<TDLLspMessageRoute>(lmrPane, LNotices.Route(PROJ_A, LSP_METHOD_SHOW_MESSAGE, MT_INFO, NO_INDEX), 'another text');
  Assert.AreEqual<TDLLspMessageRoute>(lmrPane, LNotices.Route(PROJ_B, LSP_METHOD_SHOW_MESSAGE, MT_WARNING, NO_LIBRARY), 'another project');
  Assert.AreEqual<TDLLspMessageRoute>(lmrNone, LNotices.Route(PROJ_A, LSP_METHOD_SHOW_MESSAGE, MT_WARNING, NO_LIBRARY), 'back to the first project');
end;

procedure TDLV250ShowMsg25Test.NothingToDoIsLoggedOnly;
begin
  CheckRoute(lmrLog, LSP_METHOD_SHOW_MESSAGE, MT_INFO, NO_PLATFORM);
  CheckRoute(lmrLog, LSP_METHOD_SHOW_MESSAGE, MT_INFO, SEVERAL);
  CheckRoute(lmrLog, LSP_METHOD_SHOW_MESSAGE, MT_WARNING, RUNNING);
  CheckRoute(lmrLog, LSP_METHOD_SHOW_MESSAGE, MT_WARNING, STALE_CTX);
  CheckRoute(lmrLog, LSP_METHOD_SHOW_MESSAGE, MT_WARNING, FALLBACK);
end;

procedure TDLV250ShowMsg25Test.InvalidTargetShowsOncePerProject;
begin
  var LNotices: TDLLspNotices:= Default(TDLLspNotices);
  Assert.AreEqual<TDLLspMessageRoute>(lmrPane, LNotices.Route(PROJ_A, LSP_METHOD_SHOW_MESSAGE, MT_WARNING, Format(BAD_TARGET, ['A.pas'])), 'first file');
  Assert.AreEqual<TDLLspMessageRoute>(lmrNone, LNotices.Route(PROJ_A, LSP_METHOD_SHOW_MESSAGE, MT_WARNING, Format(BAD_TARGET, ['B.pas'])), 'second file, same project');
  Assert.AreEqual<TDLLspMessageRoute>(lmrPane, LNotices.Route(PROJ_B, LSP_METHOD_SHOW_MESSAGE, MT_WARNING, Format(BAD_TARGET, ['B.pas'])), 'another project');
end;

procedure TDLV250ShowMsg25Test.PaneTextHasIdeWording;
begin
  var LText: string:= LspPaneText(NO_PROJECT);
  Assert.IsFalse(LText.Contains('dragLint.') or LText.Contains('VS Code') or LText.Contains('draglint.'), 'a VS Code command: ' + LText);
  Assert.IsTrue(LText.StartsWith('drag-lint: no project is known for A.pas'), 'the finding itself stays: ' + LText);
  Assert.IsTrue(LText.Contains('Open the project') and LText.Contains('.dlcontext.json'), 'what to do in RAD Studio: ' + LText);
  Assert.AreEqual(NO_LIBRARY, LspPaneText(NO_LIBRARY), 'control: another text');
end;

procedure TDLV250ShowMsg25Test.ControlLogMessageNeverReachesThePane;
begin
  CheckRoute(lmrLog, LSP_METHOD_LOG_MESSAGE, MT_INFO, RENAMED);
  CheckRoute(lmrLog, LSP_METHOD_LOG_MESSAGE, MT_WARNING, NO_LIBRARY);
  CheckRoute(lmrNone, 'textDocument/publishDiagnostics', MT_WARNING, NO_LIBRARY);
  CheckRoute(lmrNone, LSP_METHOD_SHOW_MESSAGE, MT_WARNING, '');
end;

procedure TDLV250ShowMsg25Test.ControlSettingsIgnoredUnchanged;
begin
  var LNotices: TDLLspNotices:= Default(TDLLspNotices);
  Assert.AreEqual<TDLLspMessageRoute>(lmrPane, LNotices.Route(PROJ_A, LSP_METHOD_SHOW_MESSAGE, MT_WARNING, SETTINGS), 'first');
  Assert.AreEqual<TDLLspMessageRoute>(lmrPane, LNotices.Route(PROJ_A, LSP_METHOD_SHOW_MESSAGE, MT_WARNING, SETTINGS), 'sent again by a new server');
end;

procedure TDLV250ShowMsg25Test.RealServerSessionGivesTwoPaneLines;
begin
  var LDir: string:= TDLWorkDir.New('v250showmsg25');
  try
    var LDefaults: string:= TPath.Combine(LDir, 'defaults.json');
    TFile.WriteAllText(LDefaults, '{}', TEncoding.ASCII);
    var LSrc: string:= TPath.Combine(LDir, 'src');
    TDirectory.CreateDirectory(LSrc);
    var LFrames: TArray<string>:= [TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')),
      TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}'))];
    for var LName: string in ['Aaa', 'Bbb'] do
    begin
      var LText: string:= Format('unit %s;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10, [LName]);
      var LFile: string:= TPath.Combine(LSrc, LName + '.pas');
      TFile.WriteAllText(LFile, LText, TEncoding.ASCII);
      LFrames:= LFrames + [TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(LFile))
        + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(LText) + '}}'))];
    end;
    LFrames:= LFrames + [TT4fRpc.Frame(TT4fRpc.Msg(2, 'shutdown', '{}')), TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'))];
    TS4.SetEnv(ENV_DEFAULTS, LDefaults);
    try
      var LDb: string:= TPath.Combine(LDir, 'src.sqlite');
      var LIndex: TDLRunResult:= TDLEngine.Run(['index', LSrc, '--db', LDb], LDir);
      Assert.AreEqual(0, LIndex.ExitCode, 'index: ' + LIndex.Both);
      var LSession: TT4fRpcResult:= TT4fRpc.Script(TT3.Exe, ['lsp', '--db', TT4fDb.Guard(LDb)], string.Join('', LFrames), LDir, True);
      try
        var LNotices: TDLLspNotices:= Default(TDLLspNotices);
        var LSentNoLibrary: Integer:= 0;
        var LLines: TArray<string>:= nil;
        for var LMsg: TJSONObject in LSession.Notifications(LSP_METHOD_SHOW_MESSAGE) do
        begin
          var LText: string:= LMsg.GetValue<string>('params.message', '');
          if LText.Contains('no library index for platform') then Inc(LSentNoLibrary);
          if LNotices.Route('', LSP_METHOD_SHOW_MESSAGE, LMsg.GetValue<Integer>('params.type', 0), LText) = lmrPane then LLines:= LLines + [LText];
        end;
        Assert.AreEqual(2, LSentNoLibrary, 'control: the server sends "no library index" once per file: ' + LSession.Proc.StdOut);
        var LPane: string:= string.Join(#10, LLines);
        Assert.AreEqual<Integer>(2, Length(LLines), 'pane lines: ' + LPane);
        Assert.IsTrue(LPane.Contains('no library index for platform'), 'no library: ' + LPane);
        Assert.IsTrue(LPane.Contains('no project is known for'), 'no project: ' + LPane);
      finally
        LSession.Free;
      end;
    finally
      TS4.SetEnv(ENV_DEFAULTS, '');
    end;
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

procedure TDLV250ShowMsg25Test.FragmentsAreTheServersWording;
begin
  var LServer: string:= Source('src\lsp\DRagLint.LSP.Server.pas');
  for var LPart: string in LSP_INFO_FOR_PANE do Assert.IsTrue(LServer.Contains(LPart), 'not in the server source: ' + LPart);
  for var LPart: string in LSP_WARNING_FOR_LOG do Assert.IsTrue(LServer.Contains(LPart), 'not in the server source: ' + LPart);
  Assert.IsTrue(LServer.Contains(LSP_PICK_PROJECT_VSCODE), 'not in the server source: ' + LSP_PICK_PROJECT_VSCODE);
  Assert.IsTrue(LServer.Contains(LSP_BAD_TARGET_PART), 'not in the server source: ' + LSP_BAD_TARGET_PART);
  Assert.IsTrue(Source('src\project\DRagLint.Project.Settings.pas').Contains(LSP_SETTINGS_IGNORED_PREFIX), 'settings prefix');
end;

procedure TDLV250ShowMsg25Test.HandlerUsesTheRouter;
begin
  var LEditor: string:= Source('src\delphi-plugin\DragLint.Plugin.Editor.pas');
  var LFrom: Integer:= LEditor.IndexOf('procedure ShowServerMessage(');
  Assert.IsTrue(LFrom >= 0, 'Editor: ShowServerMessage is missing');
  var LBody: string:= LEditor.Substring(LFrom, LEditor.IndexOf('procedure HandleNotification(') - LFrom);
  Assert.IsTrue(LBody.Contains('GServerNotices.Route('), 'the router decides');
  Assert.IsTrue(LBody.Contains('AddTitleMessage(LspPaneText('), 'the Messages pane, in IDE wording');
  Assert.IsFalse(LBody.Contains('IdeShowMessage') or LBody.Contains('MessageDlg') or LBody.Contains('MessageBox'), 'never a dialog box');
  Assert.IsTrue(Source('src\delphi-plugin\dclDragLintWizard.dpk').Contains('DragLint.Plugin.LspNotices in'), 'dpk');
  Assert.IsTrue(Source('src\delphi-plugin\dclDragLintWizard.dproj').Contains('DragLint.Plugin.LspNotices.pas'), 'dproj');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250ShowMsg25Test);

end.
