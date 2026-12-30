unit DLT.V314flow.Painting;

/// <summary>2.14 FLOW314. `drag-lint flow` follows Invalidate, Repaint, Refresh and Update to the Paint and the OnPaint
/// handler of that control, and posted or fetched messages to Application.OnMessage and TApplicationEvents.OnMessage. A
/// control that is only known at run time gives a line that says so.</summary>
/// <remarks>RED on the base: every row but the keep_ ones. Every firing case has a silent one beside it: a paint box without
/// a handler, a memo, a dataset, a class that is no control, an OnMessage of another component. Category v314flow.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The verb flow on painting and on the message loop.</summary>
  [TestFixture]
  [Category('v314flow')]
  TDLTV314flowPaintingTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V314flowPaintingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths;

type
  { One routine: a pattern the answer must have, and one it must not have; '' = no such check. }
  TLinkCase = record
    Id: string;
    From: string;
    Must: string;
    MustNot: string;
  end;

const
  FIXTURE = 'tests\dltester\areas\v314flow\fixture\paint';
  OUT_HEAD = 2500; { characters of an output shown in a failure message }
  C = 'uCanvas.TfrmCanvas.';
  A = 'uApp.TfrmApp.';
  NO_LINK = '->';

  CASES: array[0..41] of TLinkCase = (
    (Id: 'box_invalidate'; From: C + 'BoxInvalidate'; Must: '(?m)^  event   Invalidate / OnPaint -> uCanvas\.TfrmCanvas\.pbViewPaint .*  medium  \(after the current messages, when it is visible\)'; MustNot: 'FormPaint|pbSide|CodePaint|\?'),
    (Id: 'box_repaint'; From: C + 'BoxRepaint'; Must: 'Repaint / OnPaint -> uCanvas\.TfrmCanvas\.pbViewPaint .*  medium  \(when it is visible\)'; MustNot: 'FormPaint|after the current'),
    (Id: 'box_refresh'; From: C + 'BoxRefresh'; Must: 'Refresh / OnPaint -> uCanvas\.TfrmCanvas\.pbViewPaint .*\(when it is visible\)'; MustNot: 'after the current'),
    (Id: 'box_update'; From: C + 'BoxUpdate'; Must: 'Update / OnPaint -> uCanvas\.TfrmCanvas\.pbViewPaint .*\(when it is waiting to be painted\)'; MustNot: 'FormPaint'),
    (Id: 'box_with'; From: C + 'BoxWith'; Must: 'Invalidate / OnPaint -> uCanvas\.TfrmCanvas\.pbViewPaint '; MustNot: 'FormPaint'),
    (Id: 'keep_box_plain'; From: C + 'BoxPlain'; Must: 'BoxPlain  uCanvas'; MustNot: NO_LINK),
    (Id: 'box_code'; From: C + 'BoxCode'; Must: 'Invalidate / OnPaint -> uCanvas\.TfrmCanvas\.CodePaint '; MustNot: 'pbView|FormPaint'),
    (Id: 'box_local'; From: C + 'BoxLocal'; Must: 'Invalidate / OnPaint -> uCanvas\.TfrmCanvas\.pbViewPaint .*  medium'; MustNot: 'FormPaint'),
    (Id: 'form_invalidate'; From: C + 'FormInvalidate'; Must: '(?m)^  form    Invalidate / OnPaint -> uCanvas\.TfrmCanvas\.FormPaint .*  medium'; MustNot: 'CodePaint'),
    (Id: 'form_draws_box'; From: C + 'FormInvalidate'; Must: 'Invalidate / pbView\.OnPaint -> uCanvas\.TfrmCanvas\.pbViewPaint .*\(stands on it: when both are visible\)'; MustNot: 'pbSidePaint'),
    (Id: 'form_draws_gauge'; From: C + 'FormInvalidate'; Must: 'Invalidate / Paint -> uGauge\.TGauge\.Paint .*\(stands on it'; MustNot: 'TWideGauge'),
    (Id: 'form_repaint'; From: C + 'FormRepaint'; Must: 'Repaint / OnPaint -> uCanvas\.TfrmCanvas\.FormPaint .*\(when it is visible\)'; MustNot: 'pbSidePaint'),
    (Id: 'side_draws_box'; From: C + 'SideInvalidate'; Must: 'Invalidate / pbSide\.OnPaint -> uCanvas\.TfrmCanvas\.pbSidePaint '; MustNot: 'FormPaint|pbViewPaint'),
    (Id: 'gauge_component'; From: C + 'GaugeInvalidate'; Must: 'Invalidate / Paint -> uGauge\.TGauge\.Paint .*  medium'; MustNot: 'TWideGauge|low|\?'),
    (Id: 'gauge_any'; From: C + 'GaugeAny'; Must: '(?s)Repaint / Paint -> uGauge\.TGauge\.Paint .*candidates, not sure:.*uGauge\.TWideGauge\.Paint .*  low'; MustNot: '\?'),
    (Id: 'gauge_self'; From: 'uGauge.TGauge.SetValue'; Must: 'Invalidate / Paint -> uGauge\.TGauge\.Paint .*  medium'; MustNot: '\?'),
    (Id: 'gauge_wm_paint'; From: 'uGauge.TWinGauge.Mark'; Must: 'Invalidate / WM_PAINT -> uGauge\.TWinGauge\.WMPaint '; MustNot: '\?'),
    (Id: 'own_invalidate'; From: 'uGauge.TLazyGauge.Mark'; Must: '(?m)^  call    uGauge\.TLazyGauge\.Invalidate '; MustNot: 'Paint'),
    (Id: 'own_inherited'; From: 'uGauge.TLazyGauge.Invalidate'; Must: 'Invalidate / Paint -> uGauge\.TLazyGauge\.Paint .*  if Visible .*medium'; MustNot: '\?'),
    (Id: 'inherited_paint'; From: 'uGauge.TWideGauge.Paint'; Must: '(?m)^  call    inherited -> uGauge\.TGauge\.Paint |^  call    uGauge\.TGauge\.Paint '; MustNot: '\?'),
    (Id: 'below_only'; From: C + 'BaseAny'; Must: '(?s)candidates, not sure:.*Invalidate / Paint -> uGauge\.TNeedle\.Paint .*  low  \(candidate: only when the control is of this class\)'; MustNot: 'medium'),
    (Id: 'class_handlers'; From: 'uGauge.TPlate.Mark'; Must: '(?s)candidates, not sure:.*Invalidate / OnPaint -> uCanvas\.TfrmCanvas\.plaMainPaint .*  low  \(candidate: the handler of plaMain, which is of this class\)'; MustNot: 'pbView'),
    (Id: 'keep_no_control'; From: 'uGauge.TLedger.Mark'; Must: 'TLedger\.Mark  uGauge'; MustNot: NO_LINK),
    (Id: 'keep_memo'; From: C + 'MemoInvalidate'; Must: 'MemoInvalidate  uCanvas'; MustNot: NO_LINK),
    (Id: 'keep_dataset'; From: C + 'DataRefresh'; Must: 'DataRefresh  uCanvas'; MustNot: NO_LINK),
    (Id: 'any_control'; From: C + 'AnyInvalidate'; Must: 'event   Invalidate -> \?  \[line \d+\]  \(the control is only known at run time: AControl\)'; MustNot: 'pbViewPaint .*medium'),
    (Id: 'any_window'; From: C + 'AnyUpdate'; Must: 'event   Update -> \?  \[line \d+\]  \(the control is only known at run time: AControl\)'; MustNot: 'medium'),
    (Id: 'any_index'; From: C + 'ByIndex'; Must: 'Repaint -> \?  \[line \d+\]  \(the control is only known at run time: Controls\[AIndex\]\)'; MustNot: 'medium'),
    (Id: 'keep_unclear'; From: C + 'Unclear'; Must: 'Unclear  uCanvas'; MustNot: NO_LINK),
    (Id: 'own_paint_only'; From: A + 'Redraw'; Must: 'form    Invalidate / Paint -> uApp\.TfrmApp\.Paint '; MustNot: 'FormPaint'),
    (Id: 'keep_form_plain'; From: 'uQuiet.TfrmQuiet.Redraw'; Must: 'Redraw  uQuiet'; MustNot: NO_LINK),
    (Id: 'post_application'; From: A + 'PostWork'; Must: 'event   PostMessage / Application\.OnMessage -> uApp\.TfrmApp\.SeeMessage .*  medium  \(sees the posted message first, when assigned at that time\)'; MustNot: 'socMain'),
    (Id: 'post_events'; From: A + 'PostWork'; Must: 'PostMessage / aevMain\.OnMessage -> uApp\.TfrmApp\.aevMainMessage .*  medium'; MustNot: 'socMain'),
    (Id: 'keep_post_target'; From: A + 'PostWork'; Must: 'message posted WM_WORK -> uApp\.TfrmApp\.WMWork '; MustNot: ''),
    (Id: 'send_unseen'; From: A + 'SendWork'; Must: 'message .*WM_WORK -> uApp\.TfrmApp\.WMWork '; MustNot: 'OnMessage'),
    (Id: 'post_thread'; From: A + 'PostToThread'; Must: '(?s)candidates, not sure:.*PostThreadMessage / Application\.OnMessage -> uApp\.TfrmApp\.SeeMessage .*  low  \(a guess: only when it is posted to the main thread\)'; MustNot: 'medium'),
    (Id: 'pump'; From: A + 'Pump'; Must: 'event   ProcessMessages / Application\.OnMessage -> uApp\.TfrmApp\.SeeMessage .*  medium  \(for each message it takes, when assigned at that time\)'; MustNot: 'socMain'),
    (Id: 'pump_events'; From: A + 'Pump'; Must: 'ProcessMessages / aevMain\.OnMessage -> uApp\.TfrmApp\.aevMainMessage '; MustNot: 'high'),
    (Id: 'pump_one'; From: A + 'PumpOne'; Must: 'HandleMessage / Application\.OnMessage -> uApp\.TfrmApp\.SeeMessage '; MustNot: ''),
    (Id: 'modal_loop'; From: A + 'ShowQuiet'; Must: 'ShowModal / Application\.OnMessage -> uApp\.TfrmApp\.SeeMessage .*\(for each message while it is open'; MustNot: 'socMain'),
    (Id: 'keep_assign'; From: A + 'FormCreate'; Must: 'FormCreate  uApp'; MustNot: NO_LINK),
    (Id: 'box_both'; From: C + 'BoxInvalidateUpdate'; Must: '(?s)Update / OnPaint -> .*Invalidate / OnPaint -> '; MustNot: ''));

procedure TDLTV314flowPaintingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v314flow');
  try
    TDirectory.CreateDirectory(Fx.P('src'));
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE)) do TFile.Copy(F, Fx.P('src\' + ExtractFileName(F)));
    var Db: string:= Fx.P('paint.sqlite');
    var R: TC4Res:= Fx.Run(['index', '--project', Fx.P('src\PaintDemo.dpr'), '--db', Db, '--library-db', 'none']);
    FRec.Add('keep_index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    for var L: TLinkCase in CASES do
    begin
      R:= Fx.Run(['flow', '--from', L.From, '--depth', '1', '--db', Db]);
      FRec.Add(L.Id, ((L.Must = '') or C4Rx(R.Out, L.Must)) and ((L.MustNot = '') or not C4Rx(R.Out, L.MustNot)), Copy(R.Out, 1, OUT_HEAD));
    end;
    { the call graph takes the same links }
    R:= Fx.Run(['call-path', '--from', C + 'BoxInvalidate', '--to', C + 'pbViewPaint', '--db', Db]);
    FRec.Add('keep_path_without', C4Rx(R.Out, 'no path from'), R.Out);
    R:= Fx.Run(['call-path', '--from', C + 'BoxInvalidate', '--to', C + 'pbViewPaint', '--run-time', '--db', Db]);
    FRec.Add('path_with', C4Rx(R.Out, 'BoxInvalidate -> uCanvas\.TfrmCanvas\.pbViewPaint'), R.Out);
    R:= Fx.Run(['flow', '--from', C + 'BoxInvalidate', '--min-confidence', 'high', '--db', Db]);
    FRec.Add('never_high', C4Rx(R.Out, 'of lower confidence left out') and not C4Rx(R.Out, 'pbViewPaint'), R.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV314flowPaintingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV314flowPaintingTest.V314flowPaintingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CheckIds: TArray<string>;
begin
  Result:= ['keep_index', 'keep_path_without', 'path_with', 'never_high'];
  for var L: TLinkCase in CASES do Result:= Result + [L.Id];
end;

initialization
  TC4Registry.Add('V314flowPaintingCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV314flowPaintingTest);

end.
