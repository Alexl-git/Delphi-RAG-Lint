unit DragLint.Plugin.StatusBar;

{ v0.65.1 (R2): the status strip docked along the bottom of the drag-lint dock
  window. It is a pure VIEW: a TTimer polls DragLint.Plugin.JobQueue.GetState
  (no worker->UI callbacks) and renders the running job + live %, the pending
  depth, the last result, and a Cancel button (clears pending). Polling sidesteps
  any dangling-Self/unload-AV hazard from marshalling closures off the worker. }

interface

uses
  System.Classes
  , System.SysUtils
  , Vcl.Controls
  , Vcl.ExtCtrls
  , Vcl.StdCtrls
  , Vcl.ComCtrls
  , System.Generics.Collections   { GBars -- the live strips a note reaches }
  , DragLint.Plugin.JobQueue
  ;

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.StatusBar.pas) ?, DragLint.Plugin.DockForm.TDragLintDockFrame.Create (DragLint.Plugin.DockForm.pas), DragLint.Plugin.StatusBar.SetDragLintNote (DragLint.Plugin.StatusBar.pas) ?</para>
  /// <para>Used in units: DragLint.Plugin.DockForm, DragLint.Plugin.StatusBar</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDragLintStatusBar = class(TPanel)
  private
    FStateLbl: TLabel      ;
    { the running job, NEXT TO the note in FStateLbl (lane 1.54.1 HOVERNOTE) }
    FProgLbl : TLabel      ;
    FBar     : TProgressBar;
    FDepthLbl: TLabel      ;
    FCancel  : TButton     ;
    { 2026-10-23 (spec ide-help-line 3.6): the Now:/Next:/Then: task lines,
      under the one-line strip. Hidden, and the strip one row high, while no
      job waits -- the strip then looks exactly as before. }
    FLinesLbl: TLabel      ;
    FLast    : TQueueState ;
    FHasLast : Boolean     ;
    { Engine-hold announcement. FHoldText is what WE last wrote, so the clear
      can check it is still ours and not stomp a note somebody else set. }
    FHoldTick: Integer     ;
    FHoldText: string      ;
    { 1.40 heartbeat: the running engine job's own status (ProcRunBeatText) as last shown -- a change of it
      alone repaints the strip, so a slow job visibly progresses instead of looking hung. }
    FBeat    : string      ;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.StatusBar.TDragLintStatusBar.HandleTimer (DragLint.Plugin.StatusBar.pas)</para>
    /// <para>Calls: DRagLint.Core.EngineHold.EngineHoldNote, DRagLint.Core.EngineHold.EngineIsHeld, DRagLint.Core.EngineHold.IsEngineHoldNote, DragLint.Plugin.StatusBar.SetDragLintNote</para>
    /// <para>Reads: FHoldTick, FHoldText   Writes: FHoldTick, FHoldText</para>
    /// <para>Catches: Exception (empty)</para>
    /// <seealso cref="DRagLint.Core.EngineHold.EngineHoldNote"/>
    /// <seealso cref="DRagLint.Core.EngineHold.EngineIsHeld"/>
    /// <seealso cref="DRagLint.Core.EngineHold.IsEngineHoldNote"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.SetDragLintNote"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyState"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure PollEngineHold;
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.StatusBar.TDragLintStatusBar.Create (DragLint.Plugin.StatusBar.pas), DragLint.Plugin.StatusBar.TDragLintStatusBar.HandleCancel (DragLint.Plugin.StatusBar.pas)</para>
    /// <para>Calls: DragLint.Plugin.JobQueue.JobQueue, DragLint.Plugin.JobQueue.TDragLintJobQueue.GetState, DragLint.Plugin.ProcRun.ProcRunBeatText, DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyState, DragLint.Plugin.StatusBar.TDragLintStatusBar.PollEngineHold, DragLint.Plugin.StatusBar.TDragLintStatusBar.StatesEqual</para>
    /// <para>Reads: FHasLast, FLast, FBeat   Writes: FBeat, FLast, FHasLast</para>
    /// <seealso cref="DragLint.Plugin.JobQueue.JobQueue"/>
    /// <seealso cref="DragLint.Plugin.JobQueue.TDragLintJobQueue.GetState"/>
    /// <seealso cref="DragLint.Plugin.ProcRun.ProcRunBeatText"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyState"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.PollEngineHold"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure HandleTimer (Sender: TObject);
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.StatusBar.TDragLintStatusBar.Create (DragLint.Plugin.StatusBar.pas)</para>
    /// <para>Calls: DragLint.Plugin.JobQueue.JobQueue, DragLint.Plugin.JobQueue.TDragLintJobQueue.CancelRunning, DragLint.Plugin.JobQueue.TDragLintJobQueue.ClearPending, DragLint.Plugin.StatusBar.TDragLintStatusBar.HandleTimer</para>
    /// <seealso cref="DragLint.Plugin.JobQueue.JobQueue"/>
    /// <seealso cref="DragLint.Plugin.JobQueue.TDragLintJobQueue.CancelRunning"/>
    /// <seealso cref="DragLint.Plugin.JobQueue.TDragLintJobQueue.ClearPending"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.HandleTimer"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyState"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure HandleCancel(Sender: TObject);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyState (DragLint.Plugin.StatusBar.pas), DragLint.Plugin.StatusBar.TDragLintStatusBar.ChangeScale (DragLint.Plugin.StatusBar.pas), DragLint.Plugin.StatusBar.TDragLintStatusBar.Resize (DragLint.Plugin.StatusBar.pas)</para>
    /// <para>Calls: Ceil, DragLint.Plugin.HoverNote.DLStripLayout, DragLint.Plugin.StatusBar.TDragLintStatusBar.Relayout.Place, DragLint.Plugin.StatusBar.TDragLintStatusBar.Relayout.To96, DragLint.Plugin.StatusBar.TDragLintStatusBar.TextPx, Min, ScaleValue</para>
    /// <para>Reads: FCancel, FLinesLbl, FStateLbl, FProgLbl, FDepthLbl, FBar</para>
    /// <seealso cref="DragLint.Plugin.HoverNote.DLStripLayout"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.Relayout.Place"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.Relayout.To96"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.TextPx"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyState"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Relayout;
    { Pixel width of AText in the strip's font; 0 for an empty text. Measured on
      a bitmap: a label canvas needs a parent window the strip may not have yet. }
    function  TextPx(const AText: string): Integer;
    /// <param name="AState"><!-- drag-lint:auto type -->const TQueueState</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.StatusBar.SetDragLintNote (DragLint.Plugin.StatusBar.pas), DragLint.Plugin.StatusBar.TDragLintStatusBar.HandleTimer (DragLint.Plugin.StatusBar.pas)</para>
    /// <para>Calls: DragLint.Plugin.HoverNote.DLStripTexts, DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyTaskLines, DragLint.Plugin.StatusBar.TDragLintStatusBar.Relayout, IntToStr</para>
    /// <para>Reads: FBeat, FStateLbl, FProgLbl, FBar, FDepthLbl, FCancel</para>
    /// <seealso cref="DragLint.Plugin.HoverNote.DLStripTexts"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyTaskLines"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.Relayout"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ChangeScale"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ApplyState(const AState: TQueueState);
    /// <param name="AState"><!-- drag-lint:auto type -->const TQueueState</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyState (DragLint.Plugin.StatusBar.pas)</para>
    /// <para>Calls: DragLint.Plugin.QueueText.DLQueueLines, ScaleValue</para>
    /// <para>Reads: FLinesLbl</para>
    /// <seealso cref="DragLint.Plugin.QueueText.DLQueueLines"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyState"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ChangeScale"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.Create"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ApplyTaskLines(const AState: TQueueState);
    /// <param name="A"><!-- drag-lint:auto type -->const TQueueState</param>
    /// <param name="B"><!-- drag-lint:auto type -->const TQueueState</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (A.Running = B.Running).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.StatusBar.TDragLintStatusBar.HandleTimer (DragLint.Plugin.StatusBar.pas)</para>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyState"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyTaskLines"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ChangeScale"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.Create"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function  StatesEqual(const A, B: TQueueState): Boolean;
  protected
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DragLint.Plugin.StatusBar.TDragLintStatusBar.Relayout</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.Relayout"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyState"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyTaskLines"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.Create"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    /// <summary>Lays out again: the VCL scales the font after the last Resize.</summary>
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
    procedure Resize; override; { lays out once parented/sized (handle-safe) }
  public
    /// <param name="AOwner"><!-- drag-lint:auto type -->TComponent</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.DockForm.TDragLintDockFrame.Create (DragLint.Plugin.DockForm.pas)</para>
    /// <para>constructor</para>
    /// <para>Reads: FStateLbl, FProgLbl, FDepthLbl, FBar, FCancel, FLinesLbl   Writes: FHasLast, FStateLbl, FProgLbl, FDepthLbl, FBar, FCancel, FLinesLbl</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyState"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyTaskLines"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ChangeScale"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.Destroy"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.HandleCancel"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(AOwner: TComponent); override;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyState"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyTaskLines"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ChangeScale"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.Create"/>
    /// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.HandleCancel"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor  Destroy; override;
  end;

const
  /// <summary>Appended to a note whose answer is LATE (fix/late-results, owner
  /// ruling 2026-11-01): the engine is still working and the result will be
  /// shown when it arrives -- never "timed out", which read as "lost".</summary>
  DL_NOTE_LATE_SUFFIX = ' is late -- engine busy; it will show when it arrives';
  /// <summary>The note a late hover shows until its answer arrives.</summary>
  DL_NOTE_HOVER_LATE = 'drag-lint: hover' + DL_NOTE_LATE_SUFFIX;

/// <summary>Shows a short transient note on every live drag-lint status
/// strip -- e.g. 'drag-lint: hover WindowState'.</summary>
/// <param name="AText">The note. An empty string clears it.</param>
/// <remarks>
/// <para>WHY IT LIVES HERE, and not in a status-bar unit of its own. It did
/// have one -- DragLint.Plugin.StatusLine appended a panel to
/// INTAEditWindow.StatusBar -- written without noticing that a working
/// drag-lint status strip already existed and was the one the owner watches
/// (it is where 'Reindex ...' appears). Two status bars is how a note gets
/// written correctly and still never seen. There is now one.</para>
/// <para>A note and a running job are shown TOGETHER (2026-11-25): the note
/// first, the job next to it -- for an index job as 'reindexing... 42% phase'.
/// In a narrow strip the note is ellipsised first and the progress stays
/// (DragLint.Plugin.HoverNote.DLStripLayout).</para>
/// <para>STATED PLAINLY: the strip is docked in the drag-lint dock window, so
/// the note is visible when that window is. Main thread only; guarded.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.DoCompletion (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.EnsureLspClient (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeGoToDefinition (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeHover (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeHoverPlain (DragLint.Plugin.Editor.pas) (+22 more)</para>
/// <para>Calls: DragLint.Plugin.JobQueue.JobQueue, DragLint.Plugin.JobQueue.TDragLintJobQueue.GetState, DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyState</para>
/// <para>Catches: Exception (empty)</para>
/// <seealso cref="DragLint.Plugin.JobQueue.JobQueue"/>
/// <seealso cref="DragLint.Plugin.JobQueue.TDragLintJobQueue.GetState"/>
/// <seealso cref="DragLint.Plugin.StatusBar.TDragLintStatusBar.ApplyState"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure SetDragLintNote(const AText: string);

implementation

uses
  DragLint.Plugin.QueueText { DLQueueLines -- the pure task-line formatter }
  , DRagLint.Core.EngineHold { EngineIsHeld -- announced from the tick below }
  , DragLint.Plugin.ProcRun { ProcRunBeatText -- 1.40: the running engine child's own status }
  , DragLint.Plugin.HoverNote { DLStripTexts / DLStripLayout -- what the row says and where }
  , Vcl.Graphics
  , System.Math
  ;

const
  { All in pixels at 96 dpi. The strip's one-line row: the state label, bar, depth and Cancel live here. }
  STRIP_ROW_HEIGHT = 26;
  { Left inset of the task lines. }
  LABEL_INSET = 6;
  { A label needs a few pixels more than its text measures. }
  TEXT_PAD = 4;
  CANCEL_HEIGHT = 22;
  BAR_HEIGHT    = 14;
  { Extra pixels per task line above the font's own height. }
  TASK_LINE_LEADING = 4;

var
  { Every live strip, so a note reaches all of them; and the note itself, so a
    strip created AFTER the note was set still shows it. Both unit-level rather
    than fields: the callers (the hover dwell timer, the editor) have no handle
    on any particular strip and must not need one. }
  GBars: TList<TDragLintStatusBar> = nil;
  GNote: string = '';

procedure SetDragLintNote(const AText: string);
var
  B: TDragLintStatusBar;
begin
  try
    if GNote = AText then Exit;   { a 200 ms dwell timer calls this repeatedly }
    GNote:= AText;
    if GBars = nil then Exit;
    for B in GBars do
      { Repaint from the LAST KNOWN state rather than re-polling: HandleTimer
        skips ApplyState when the queue state has not changed, so without this
        a note set between ticks would not appear until something else did. }
      if B.FHasLast then B.ApplyState(B.FLast)
      else               B.ApplyState(JobQueue.GetState);
  except
    { Called from a dwell timer, where an escaping exception surfaces as an IDE
      crash. A missing note is not worth that. }
  end;
end;

constructor TDragLintStatusBar.Create(AOwner: TComponent);
var
  Timer: TTimer;
begin
  inherited Create(AOwner);
  if GBars = nil then GBars:= TList<TDragLintStatusBar>.Create;
  GBars.Add(Self);
  Align     := alBottom;
  Height    := STRIP_ROW_HEIGHT;
  BevelOuter:= bvNone;
  Caption   := '';
  FHasLast  := False;

  FStateLbl:= TLabel.Create(Self);
  FStateLbl.Parent     := Self;
  FStateLbl.AutoSize   := False;
  FStateLbl.Transparent:= True;
  FStateLbl.Layout     := tlCenter;
  FStateLbl.ShowAccelChar:= False; { a token may contain an ampersand }
  FStateLbl.EllipsisPosition:= epEndEllipsis;
  FStateLbl.Caption    := 'drag-lint: idle';

  FProgLbl:= TLabel.Create(Self);
  FProgLbl.Parent     := Self;
  FProgLbl.AutoSize   := False;
  FProgLbl.Transparent:= True;
  FProgLbl.Layout     := tlCenter;
  FProgLbl.ShowAccelChar:= False;
  FProgLbl.EllipsisPosition:= epEndEllipsis;
  FProgLbl.Caption    := '';

  FDepthLbl:= TLabel.Create(Self);
  FDepthLbl.Parent     := Self;
  FDepthLbl.AutoSize   := False;
  FDepthLbl.Transparent:= True;
  FDepthLbl.Layout     := tlCenter;
  FDepthLbl.Alignment  := taRightJustify;
  FDepthLbl.Caption    := '';

  FBar:= TProgressBar.Create(Self);
  FBar.Parent  := Self;
  FBar.Min     := 0;
  FBar.Max     := 100;
  FBar.Visible := False;

  FCancel:= TButton.Create(Self);
  FCancel.Parent  := Self;
  FCancel.Caption := 'Cancel';
  FCancel.Enabled := False;
  FCancel.OnClick := HandleCancel;

  FLinesLbl:= TLabel.Create(Self);
  FLinesLbl.Parent     := Self;
  FLinesLbl.AutoSize   := False;
  FLinesLbl.WordWrap   := False; { one task per line, via sLineBreak }
  FLinesLbl.Transparent:= True;
  FLinesLbl.Layout     := tlTop;
  FLinesLbl.Caption    := '';
  FLinesLbl.Visible    := False;

  { NB: do NOT lay out here -- reading ClientHeight/Width (or any handle-bound
    property) in the ctor forces handle creation while the panel still has no
    parent -> "control has no parent window". Layout happens in Resize, which the
    VCL calls after the dock frame parents + aligns us. }
  Timer:= TTimer.Create(Self);
  Timer.Interval:= 200;
  Timer.OnTimer := HandleTimer;
  Timer.Enabled := True;
end;

destructor TDragLintStatusBar.Destroy;
begin
  { Without this the list keeps a dangling strip and the next note writes
    through it. The dock window is closed and reopened routinely, so this is
    the normal path, not an edge case. }
  if GBars <> nil then GBars.Remove(Self);
  inherited;
end;

function TDragLintStatusBar.TextPx(const AText: string): Integer;
var
  Bmp: TBitmap;
begin
  if AText = '' then Exit(0);
  Bmp:= TBitmap.Create;
  try
    Bmp.Canvas.Font:= FStateLbl.Font;
    Result:= Bmp.Canvas.TextWidth(AText) + ScaleValue(TEXT_PAD);
  finally
    Bmp.Free;
  end;
end;

procedure TDragLintStatusBar.Relayout;
var
  L: TDLStripLayout;

  { DLStripLayout works in pixels at 96 dpi; rounded up, so that no text loses its last letter. }
  function To96(pPixels: Integer): Integer;
  begin
    Result:= Ceil(pPixels / ScaleFactor);
  end;

  procedure Place(pControl: TControl; pLeft, pTop, pWidth, pHeight: Integer);
  begin
    pControl.SetBounds(ScaleValue(pLeft), ScaleValue(pTop), ScaleValue(pWidth), ScaleValue(pHeight));
  end;

begin
  { Guard: Resize can fire during construction (Align/Height set) before the
    child controls exist; and use Height/Width (field reads) not ClientHeight/
    ClientWidth (which force a window handle). }
  if (FCancel = nil) or (FLinesLbl = nil) then Exit;
  { The controls keep to the first row; task lines (ApplyTaskLines) fill the
    rest of the height below it. }
  L:= DLStripLayout(Trunc(Width / ScaleFactor), To96(TextPx(FStateLbl.Caption)), To96(TextPx(FProgLbl.Caption)), FDepthLbl.Caption <> '');
  Place(FCancel, L.CancelLeft, (STRIP_ROW_HEIGHT - CANCEL_HEIGHT) div 2, L.CancelWidth, CANCEL_HEIGHT);
  Place(FBar, L.BarLeft, (STRIP_ROW_HEIGHT - BAR_HEIGHT) div 2, L.BarWidth, BAR_HEIGHT);
  FBar     .Visible:= L.BarWidth > 0;
  { the strip itself was scaled by the VCL, which rounds down }
  var RowH: Integer:= Min(Height, ScaleValue(STRIP_ROW_HEIGHT));
  FDepthLbl.SetBounds(ScaleValue(L.DepthLeft), 0, ScaleValue(L.DepthWidth), RowH);
  FStateLbl.SetBounds(ScaleValue(L.NoteLeft), 0, ScaleValue(L.NoteWidth), RowH);
  FProgLbl .SetBounds(ScaleValue(L.ProgressLeft), 0, ScaleValue(L.ProgressWidth), RowH);
  FLinesLbl.SetBounds(ScaleValue(LABEL_INSET), RowH, Width - 2 * ScaleValue(LABEL_INSET), Height - RowH);
end;

procedure TDragLintStatusBar.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited;
  Relayout;
end;

procedure TDragLintStatusBar.Resize;
begin
  inherited;
  Relayout;
end;

procedure TDragLintStatusBar.HandleCancel(Sender: TObject);
begin
  JobQueue.ClearPending;
  { and the running job, when it takes a cancel: its engine stands down (rolls
    back, exits); the tree is killed only after the job's grace }
  JobQueue.CancelRunning;
  { reflect immediately; the timer would catch it within 200ms anyway }
  HandleTimer(nil);
end;

function TDragLintStatusBar.StatesEqual(const A, B: TQueueState): Boolean;
begin
  Result:= (A.Running = B.Running)
       and (A.Percent = B.Percent)
       { Phase is compared for the same reason every other field is: ApplyState
         only runs when the state DIFFERS, so a field left out of this test is a
         field that never reaches the screen. Percent alone is not enough --
         within one percent the phase can change, and those are precisely the
         slow tail phases the label exists to name. }
       and (A.Phase = B.Phase)
       and (A.QueueDepth = B.QueueDepth)
       and (A.CurrentTitle = B.CurrentTitle)
       and (A.LastResult = B.LastResult)
       and (A.CanCancelRunning = B.CanCancelRunning) { the Cancel button's state }
       { The Next:/Then: lines: a coalesced re-enqueue can reorder the waiting
         jobs without changing QueueDepth. }
       and (string.Join(#10, A.PendingTitles) = string.Join(#10, B.PendingTitles));
end;

procedure TDragLintStatusBar.PollEngineHold;
const
  { 200 ms tick; every fifth is once a second, which is the resolution the
    countdown is printed at anyway. }
  HOLD_POLL_TICKS = 5;
var
  Secs: Integer;
  Txt : string ;
begin
  { WHY THIS IS ON A TIMER, AND WHY THAT IS NOT THE THING THE NO-TIMER RULE
    FORBIDS.
    ------------------------------------------------------------------------
    EnsureLspClient already announces the hold, but only when something ASKS
    for the client. That is correct for the no-spawn rule and useless for the
    person who is not currently interacting: a build takes the engine away, the
    IDE goes quiet, and nothing on screen says why.

    The rule recorded on GLspRetryAfter objects to "a second uninvited source
    of PROCESS SPAWNS". This spawns nothing -- it stats one file, five times
    slower than the tick it rides on. It also must NOT grow into the respawn
    path: stopping and restarting the client stays lazy, exactly where it is.
    Announcing is not the same act as acting.

    BOUND, stated rather than discovered later: this strip lives in the
    drag-lint dock window. With that window closed there is nowhere to show
    this. Adding a second status surface to the IDE was tried before and
    removed -- see SetDragLintNote's own remarks. }
  Inc(FHoldTick);
  if (FHoldTick mod HOLD_POLL_TICKS) <> 0 then Exit;
  try
    if EngineIsHeld(Secs) then
    begin
      Txt:= EngineHoldNote(Secs);
      SetDragLintNote(Txt);
      FHoldText:= Txt;
    end
    else
    begin
      { Clear ONLY a hold note. Between two ticks a hover can set its own
        note, and clearing that would make the hover look like it never ran --
        the very symptom this strip spent a session fixing. A hold note this
        strip did not write is cleared too (1.70): EnsureLspClient writes one
        while the drag-lint panel may be closed, and a strip created after the
        hold ended showed "released (60s left)" with no hold. }
      if (GNote <> '') and ((GNote = FHoldText) or IsEngineHoldNote(GNote)) then SetDragLintNote('');
      FHoldText:= '';
    end;
  except
    { A status strip must never take the IDE down over a missing sentinel. }
  end;
end;

procedure TDragLintStatusBar.HandleTimer(Sender: TObject);
var
  S: TQueueState;
begin
  { BEFORE the unchanged-state early exit below. The queue is idle for the
    whole duration of a hold, so anything downstream of that Exit would never
    run -- which is exactly how a correct announcement ends up never appearing. }
  PollEngineHold;

  S:= JobQueue.GetState;
  var Beat: string:= if S.Running then ProcRunBeatText else '';
  if FHasLast and StatesEqual(S, FLast) and (Beat = FBeat) then Exit;
  FBeat   := Beat;
  FLast   := S;
  FHasLast:= True;
  ApplyState(S);
end;

procedure TDragLintStatusBar.ApplyTaskLines(const AState: TQueueState);
var
  Lines : TArray<string>;
  NewH  : Integer;
begin
  Lines:= DLQueueLines(AState);
  FLinesLbl.Caption:= string.Join(sLineBreak, Lines);
  FLinesLbl.Visible:= Length(Lines) > 0;
  { Font.Height, not Canvas.TextHeight: no handle is forced (see Create). With
    no lines this is exactly STRIP_ROW_HEIGHT -- the strip as it always was. }
  NewH:= ScaleValue(STRIP_ROW_HEIGHT) + Length(Lines) * (Abs(Font.Height) + ScaleValue(TASK_LINE_LEADING));
  if Height <> NewH then Height:= NewH; { Resize -> Relayout places the label }
end;

procedure TDragLintStatusBar.ApplyState(const AState: TQueueState);
var
  Job     : TDLStripJob;
  Note    : string     ;
  Progress: string     ;
begin
  Job.Running:= AState.Running;
  Job.IsIndex:= AState.CurrentKind = jkReindex;
  Job.Title  := AState.CurrentTitle;
  Job.Percent:= AState.Percent;
  Job.Phase  := AState.Phase;
  Job.Beat   := FBeat;
  DLStripTexts(Job, GNote, 'drag-lint: idle' + (if AState.LastResult <> '' then '   (' + AState.LastResult + ')' else ''),
    Note, Progress);
  FStateLbl.Caption:= Note;
  FProgLbl .Caption:= Progress;
  if AState.Running then
  begin
    if AState.Percent < 0 then
      FBar.Style:= pbstMarquee
    else
    begin
      FBar.Style   := pbstNormal;
      FBar.Position:= AState.Percent;
    end;
  end;
  if AState.QueueDepth > 0 then
    FDepthLbl.Caption:= IntToStr(AState.QueueDepth) + ' queued'
  else
    FDepthLbl.Caption:= '';
  { lane X-BT: also for a running job that takes a cancel (a cycle-fix run) }
  FCancel.Enabled:= (AState.QueueDepth > 0) or AState.CanCancelRunning;
  ApplyTaskLines(AState);
  Relayout; { the texts decide the widths }

  { PAINT NOW, DO NOT MERELY INVALIDATE.

    Assigning TLabel.Caption invalidates the control and leaves the actual
    drawing to the next pass of the message loop. That is fine for the job
    queue, whose state changes on a timer while the IDE is idle. It is USELESS
    for the hover note, which is the case this strip's note mechanism exists
    for: DragLint.Plugin.HoverTracker sets the note and then BLOCKS THE MAIN
    THREAD in the hover request (its own comment: "all on the main thread while
    a tooltip was trying to appear"), then clears the note as soon as the answer
    arrives. Between the set and the clear the message loop never runs, so the
    invalidation is never serviced and the caption is painted neither time.

    Reported by the owner as "I never saw this message ever" -- which was
    exactly right, and had been true since the note was added on 2026-08-19.
    The logic was correct the whole time; the pixels never happened.

    Update sends WM_PAINT straight to the control rather than posting it, so
    the note is on screen BEFORE the caller blocks. Cheap, and idempotent when
    nothing is invalid. }
  FStateLbl.Update;
  FProgLbl .Update;
  FDepthLbl.Update;
end;

{ `initialization` is REQUIRED here even though it is empty: Delphi rejects a
  bare `finalization` with E2029 ("Declaration expected but FINALIZATION
  found"). Removing it as dead syntax broke the BPL build on 2026-08-19. }
initialization

finalization
  { The strips are owned by their forms and are gone by now; only the list
    itself is ours to release. }
  FreeAndNil(GBars);

end.
