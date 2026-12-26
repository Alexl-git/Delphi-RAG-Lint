unit DLT.V290ideclose29.Plugin;

/// <summary>Plugin units of IDECLOSE29 outside the IDE: the editor status bar guard, the wait for an index job, the selected
/// row of a tree in both themes, and the wording of three texts.</summary>
/// <remarks>Windows are created but the tests need no input; run with --own-station. Category v290ideclose29.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>IDECLOSE29 checks that need no IDE.</summary>
  [TestFixture]
  [Category('v290ideclose29')]
  TDLV290Ideclose29PluginTest = class
  public
    /// <summary>The colour hooks and the guards of a test do not leak into the next one.</summary>
    [TearDown] procedure TearDown;
    /// <summary>POSITIVE CONTROL: a status bar that is told to recreate its window while it paints loses that window in the
    /// middle of the paint. This is what the IDE does.</summary>
    [Test] procedure UnguardedBarLosesItsWindowInThePaint;
    /// <summary>A guarded bar keeps its window until the paint is over and has a new one afterwards.</summary>
    [Test] procedure GuardedBarRecreatesAfterThePaint;
    /// <summary>A guarded bar recreates at once outside a paint; a bar given back behaves as if never guarded.</summary>
    [Test] procedure GuardLeavesTheRestAlone;
    /// <summary>The switch of the settings, no bar at all, and a bar that its own paint frees.</summary>
    [Test] procedure GuardOffOrWithoutABar;
    /// <summary>No index job open: the command runs inside the call, without a note.</summary>
    [Test] procedure CommandRunsAtOnceWhenTheIndexIsReady;
    /// <summary>An index job is open: a note, no command; after the job the note is cleared and the command runs once.</summary>
    [Test] procedure CommandWaitsForTheIndexJob;
    /// <summary>An index job that never ends holds the command no longer than the limit.</summary>
    [Test] procedure WaitHasALimit;
    /// <summary>The second key press replaces the first; a cancelled wait runs nothing.</summary>
    [Test] procedure OneWaitAtATime;
    /// <summary>A result that is still queued when the application ends is not delivered: its windows are gone.</summary>
    [Test] procedure NoResultForAClosingHost;
    /// <summary>The selected row of a tree without the focus is drawn in the highlight colours of the theme.</summary>
    [Test]
    [TestCase('dark', 'True')]
    [TestCase('light', 'False')]
    procedure SelectedRowIsVisible(pDark: Boolean);
    /// <summary>A verb that ends without a preview: the dialog shows the engine's reason, not a schema name.</summary>
    [Test] procedure PreviewShowsTheEnginesReason;
    /// <summary>Advice about project and platform names no VS Code command in RAD Studio.</summary>
    [Test] procedure HoverAdviceNamesNoVsCodeCommand;
    /// <summary>A first index run that passed its old total does not say "4616 of more than 134".</summary>
    [Test] procedure IndexRunTotalNeverBelowTheCount;
  end;

implementation

uses
  Winapi.Messages,
  Winapi.Windows,
  System.Classes,
  System.SysUtils,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Graphics,
  DRagLint.Core.IndexRunState,
  DRagLint.Core.ThreadJoin,
  DragLint.Plugin.EditorBarGuard,
  DragLint.Plugin.IndexWait,
  DragLint.Plugin.LspNotices,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.ThemeHook,
  DragLint.Plugin.TreeSelection;

const
  PUMP_LIMIT_MS = 5000;
  SHORT_LIMIT_MS = 300;
  DARK_HIGHLIGHT  = $00A05A00;
  LIGHT_HIGHLIGHT = $00D77800;

type
  { Asks for a new window in the middle of WM_PAINT, as the IDE's status bar does through ValidateSizeGrip. }
  TRecreatingBar = class(TStatusBar)
  private
    procedure WMPaint(var pMessage: TWMPaint); message WM_PAINT;
  public
    Before: HWND;
    Within: HWND;
  end;

  TNotes = class
    Text: string;
    Runs: Integer;
    Open: Boolean;
    function IsOpen: TFunc<Boolean>;
    function Note: TProc<string>;
    function Command: TProc;
    procedure Pump(pMs: Cardinal; pUntilRun: Boolean = False);
    procedure PumpUntilRun(pLimitMs: Cardinal);
  end;

procedure TRecreatingBar.WMPaint(var pMessage: TWMPaint); // dl:ok message-handler-without-inherited@b94d -- the paint itself is not wanted: only what happens inside it
begin
  Before:= WindowHandle;
  Perform(CM_RECREATEWND, 0, 0);
  Within:= WindowHandle;
  if WindowHandle <> 0 then ValidateRect(WindowHandle, nil);
end;

function TNotes.IsOpen: TFunc<Boolean>;
begin
  Result:= function: Boolean
    begin
      Result:= Open;
    end;
end;

function TNotes.Note: TProc<string>;
begin
  Result:= procedure(pText: string)
    begin
      Text:= pText;
    end;
end;

function TNotes.Command: TProc;
begin
  Result:= procedure
    begin
      Inc(Runs);
    end;
end;

procedure TNotes.Pump(pMs: Cardinal; pUntilRun: Boolean);
begin
  var Stop: UInt64:= GetTickCount64 + pMs;
  while (GetTickCount64 < Stop) and not (pUntilRun and (Runs > 0)) do
  begin
    Application.ProcessMessages; // dl:ok processmessages-in-loop@6635 -- a test has no message loop of its own; the timer under test needs one
    Sleep(5); // dl:ok sleep-in-vcl@365e -- no user interface: gives the timer time without a full core
  end;
end;

procedure TNotes.PumpUntilRun(pLimitMs: Cardinal);
begin
  Pump(pLimitMs, {pUntilRun=}True);
end;

function NewBar(pForm: TForm): TRecreatingBar;
begin
  Result:= TRecreatingBar.Create(pForm);
  Result.Parent:= pForm;
  Result.HandleNeeded;
end;

procedure TDLV290Ideclose29PluginTest.TearDown;
begin
  CancelIndexWait;
  UnguardEditorBars;
  SetThemeHooks(Default(TThemeHooks));
  GHostIsClosing:= nil;
end;

procedure TDLV290Ideclose29PluginTest.UnguardedBarLosesItsWindowInThePaint;
begin
  var Form: TForm:= TForm.CreateNew(nil);
  try
    var Bar: TRecreatingBar:= NewBar(Form);
    Bar.Perform(WM_PAINT, 0, 0);
    Assert.AreNotEqual(Bar.Before, Bar.Within, 'the window survived a recreate inside the paint: this test shows nothing');
  finally
    Form.Free;
  end;
end;

procedure TDLV290Ideclose29PluginTest.GuardedBarRecreatesAfterThePaint;
begin
  var Form: TForm:= TForm.CreateNew(nil);
  try
    var Bar: TRecreatingBar:= NewBar(Form);
    GuardEditorBar(Bar, True);
    var Count: Integer:= EditorBarRecreatesDeferred;
    Bar.Perform(WM_PAINT, 0, 0);
    Assert.AreEqual(Bar.Before, Bar.Within, 'the window went away during the paint');
    Assert.AreEqual(Count + 1, EditorBarRecreatesDeferred, 'deferred recreates');
    Assert.AreNotEqual(Bar.Before, Bar.Handle, 'the recreate that was asked for never came');
  finally
    Form.Free;
  end;
end;

type
  { frees itself while it paints, after it asked for a new window }
  TVanishingBar = class(TStatusBar)
  protected
    procedure WndProc(var pMessage: TMessage); override;
  end;

procedure TVanishingBar.WndProc(var pMessage: TMessage);
begin
  if pMessage.Msg <> WM_PAINT then inherited
  else
  begin
    Perform(CM_RECREATEWND, 0, 0);
    Free;
  end;
end;

procedure TDLV290Ideclose29PluginTest.GuardOffOrWithoutABar;
begin
  GuardEditorBar(nil, True);
  var Form: TForm:= TForm.CreateNew(nil);
  try
    var Bar: TRecreatingBar:= NewBar(Form);
    GuardEditorBar(Bar, False);
    Bar.Perform(WM_PAINT, 0, 0);
    Assert.AreNotEqual(Bar.Before, Bar.Within, 'guarded although it is switched off');
    var Gone: TVanishingBar:= TVanishingBar.Create(Form);
    Gone.Parent:= Form;
    Gone.HandleNeeded;
    GuardEditorBar(Gone, True);
    var Count: Integer:= EditorBarRecreatesDeferred;
    var Paint: TMessage:= Default(TMessage);
    Paint.Msg:= WM_PAINT;
    Gone.WindowProc(Paint);
    Assert.AreEqual(Count, EditorBarRecreatesDeferred, 'a window was asked for a bar that is gone');
  finally
    Form.Free;
  end;
end;
procedure TDLV290Ideclose29PluginTest.GuardLeavesTheRestAlone;
begin
  var Form: TForm:= TForm.CreateNew(nil);
  try
    var Bar: TRecreatingBar:= NewBar(Form);
    GuardEditorBar(Bar, True);
    var Count: Integer:= EditorBarRecreatesDeferred;
    var Old: HWND:= Bar.Handle;
    Bar.Perform(CM_RECREATEWND, 0, 0);
    Assert.AreNotEqual(Old, Bar.Handle, 'a recreate outside a paint was held back');
    Assert.AreEqual(Count, EditorBarRecreatesDeferred, 'and it was counted as deferred');
    UnguardEditorBars;
    Bar.Perform(WM_PAINT, 0, 0);
    Assert.AreNotEqual(Bar.Before, Bar.Within, 'the bar is still guarded after UnguardEditorBars');
  finally
    Form.Free;
  end;
end;

procedure TDLV290Ideclose29PluginTest.CommandRunsAtOnceWhenTheIndexIsReady;
begin
  var Notes: TNotes:= TNotes.Create;
  try
    WhenIndexReady('Rename Symbol', Notes.IsOpen(), Notes.Note(), Notes.Command());
    Assert.AreEqual(1, Notes.Runs, 'runs');
    Assert.AreEqual('', Notes.Text, 'note');
  finally
    Notes.Free;
  end;
end;

procedure TDLV290Ideclose29PluginTest.CommandWaitsForTheIndexJob;
begin
  var Notes: TNotes:= TNotes.Create;
  try
    Notes.Open:= True;
    WhenIndexReady('Rename Symbol', Notes.IsOpen(), Notes.Note(), Notes.Command());
    Notes.PumpUntilRun(SHORT_LIMIT_MS * 2);
    Assert.AreEqual(0, Notes.Runs, 'ran while the index job was open');
    Assert.Contains(Notes.Text, 'Rename Symbol waits', 'the note says what waits');
    Notes.Open:= False;
    Notes.PumpUntilRun(PUMP_LIMIT_MS);
    Assert.AreEqual(1, Notes.Runs, 'runs after the job');
    Assert.AreEqual('', Notes.Text, 'the note is still there');
    Notes.Pump(SHORT_LIMIT_MS);
    Assert.AreEqual(1, Notes.Runs, 'it ran again');
  finally
    CancelIndexWait;
    Notes.Free;
  end;
end;

procedure TDLV290Ideclose29PluginTest.WaitHasALimit;
begin
  var Notes: TNotes:= TNotes.Create;
  try
    Notes.Open:= True;
    WhenIndexReady('Rename Symbol', Notes.IsOpen(), Notes.Note(), Notes.Command(), SHORT_LIMIT_MS);
    Notes.PumpUntilRun(PUMP_LIMIT_MS);
    Assert.AreEqual(1, Notes.Runs, 'the command never came');
  finally
    CancelIndexWait;
    Notes.Free;
  end;
end;

procedure TDLV290Ideclose29PluginTest.OneWaitAtATime;
begin
  var Notes: TNotes:= TNotes.Create;
  try
    Notes.Open:= True;
    WhenIndexReady('Rename Symbol', Notes.IsOpen(), Notes.Note(), Notes.Command());
    WhenIndexReady('Rename Symbol', Notes.IsOpen(), Notes.Note(), Notes.Command());
    Notes.Open:= False;
    Notes.PumpUntilRun(PUMP_LIMIT_MS);
    Notes.Pump(SHORT_LIMIT_MS);
    Assert.AreEqual(1, Notes.Runs, 'two key presses, one dialog');
    Notes.Open:= True;
    WhenIndexReady('Rename Symbol', Notes.IsOpen(), Notes.Note(), Notes.Command());
    CancelIndexWait;
    Notes.Open:= False;
    Notes.PumpUntilRun(SHORT_LIMIT_MS * 2);
    Assert.AreEqual(1, Notes.Runs, 'a cancelled wait ran its command');
  finally
    CancelIndexWait;
    Notes.Free;
  end;
end;

procedure TDLV290Ideclose29PluginTest.NoResultForAClosingHost;
begin
  var Runs: Integer:= 0;
  var Closing: Boolean:= False;
  GHostIsClosing:= function: Boolean
    begin
      Result:= Closing;
    end;
  ForceQueueOwned(procedure begin Inc(Runs); end);
  CheckSynchronize;
  Assert.AreEqual(1, Runs, 'a running host gets its result');
  Closing:= True;
  ForceQueueOwned(procedure begin Inc(Runs); end);
  CheckSynchronize;
  Assert.AreEqual(1, Runs, 'a closing host got a result');
end;

function DarkColors(pColor: TColor): TColor;
begin
  Result:= if pColor = clWindow then clBlack else if pColor = clHighlight then DARK_HIGHLIGHT else if pColor = clHighlightText then clWhite else pColor;
end;

function LightColors(pColor: TColor): TColor;
begin
  Result:= if pColor = clWindow then clWhite else if pColor = clHighlight then LIGHT_HIGHLIGHT else if pColor = clHighlightText then clWhite else pColor;
end;

procedure TDLV290Ideclose29PluginTest.SelectedRowIsVisible(pDark: Boolean);
begin
  var Hooks: TThemeHooks:= Default(TThemeHooks);
  if pDark then Hooks.Color:= DarkColors else Hooks.Color:= LightColors;  // dl:ok ifthen-to-if-expression@d59d -- both sides are routine names; in an if expression they would be called
  SetThemeHooks(Hooks);
  var Form: TForm:= TForm.CreateNew(nil);
  try
    var Tree: TTreeView:= TTreeView.Create(Form);
    Tree.Parent:= Form;
    var Node: TTreeNode:= Tree.Items.Add(nil, 'Unit1.pas(12) unused-variable');
    ShowSelectionInThemeColors(Tree);
    Tree.HandleNeeded;
    var Drawn: Boolean:= True;
    var Images: Boolean:= True;
    Tree.Canvas.Brush.Color:= clGray;
    Tree.OnAdvancedCustomDrawItem(Tree, Node, [], cdPostPaint, Images, Drawn);
    Assert.AreEqual<TColor>(clGray, Tree.Canvas.Brush.Color, 'a row that is not selected keeps its colour');
    { selected, no cdsFocused: the user types in the editor }
    Tree.OnAdvancedCustomDrawItem(Tree, Node, [cdsSelected], cdPrePaint, Images, Drawn);
    Assert.AreEqual<TColor>(clGray, Tree.Canvas.Brush.Color, 'nothing is drawn before the control has drawn');
    Tree.OnAdvancedCustomDrawItem(Tree, Node, [cdsSelected], cdPostPaint, Images, Drawn);
    Assert.AreEqual<TColor>(if pDark then DARK_HIGHLIGHT else LIGHT_HIGHLIGHT, Tree.Canvas.Brush.Color, 'background');
    Assert.AreEqual<TColor>(clWhite, Tree.Canvas.Font.Color, 'text');
    Assert.IsTrue(Drawn, 'the tree still draws icons and lines itself');
  finally
    Form.Free;
  end;
end;
procedure TDLV290Ideclose29PluginTest.PreviewShowsTheEnginesReason;
begin
  var Doc: TRefactorPreviewDoc:= ParseRefactorPreview('{"schema":"drag-lint/cli-result/1","verb":"rename","exit":1,'
    + '"lines":["No edits computed for TFoo.Bar","(symbol may not exist)"]}');
  Assert.IsFalse(Doc.Valid);
  Assert.Contains(Doc.ParseError, 'No edits computed for TFoo.Bar (symbol may not exist)');
  Assert.DoesNotContain(Doc.ParseError, 'refactor-preview/1');
  Doc:= ParseRefactorPreview('{"schema":"something-else"}');
  Assert.Contains(Doc.ParseError, 'refactor-preview/1', 'another schema is still named');
end;

procedure TDLV290Ideclose29PluginTest.HoverAdviceNamesNoVsCodeCommand;
begin
  var Text: string:= LspPaneText('no project is known for A.pas. ' + LSP_PICK_PROJECT_VSCODE
    + ' no platform is known for A.pas. ' + LSP_PICK_PLATFORM_VSCODE);
  Assert.DoesNotContain(Text, 'dragLint.select');
  Assert.DoesNotContain(Text, 'VS Code');
  Assert.Contains(Text, LSP_PICK_PROJECT_IDE);
end;

procedure TDLV290Ideclose29PluginTest.IndexRunTotalNeverBelowTheCount;

  function Reason(pDone, pTotal: Integer): string;
  begin
    var Mark: TIndexRunMark:= Default(TIndexRunMark);
    Mark.FilesDone := pDone;
    Mark.FilesTotal:= pTotal;
    Mark.TotalIsMin:= True;
    Result:= IndexRunReason([Mark]);
  end;

begin
  Assert.DoesNotContain(Reason(4616, 134), '134');
  Assert.Contains(Reason(4616, 134), 'at least 4616 file(s)');
  Assert.Contains(Reason(12, 134), 'at least 12 of more than 134 file(s)', 'a total that still says something stays');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290Ideclose29PluginTest);

end.
