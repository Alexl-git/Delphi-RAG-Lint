unit DLT.V320flow.Links;

/// <summary>2.20 FLOW320. `drag-lint flow` starts at a component event, goes backward from a routine with `--to` alone, shows
/// the timers a form file has on, the callback of SetTimer, and the receiver of a message whose window is held in a field or
/// whose number is held in a local variable.</summary>
/// <remarks>RED on the base: every row but the keep_ ones. What is only known at run time stays a `?` with low candidates: a
/// window that comes in as a parameter, a number that is a parameter, a window procedure that does not name the message.
/// Category v320flow.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The verb flow on timers, windows and the way back.</summary>
  [TestFixture]
  [Category('v320flow')]
  TDLTV320flowLinksTest = class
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
    procedure V320flowLinksCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths;

type
  { One question: a pattern the answer must have, and one it must not have; '' = no such check. }
  TLinkCase = record
    Id: string;
    Flag: string;
    Name: string;
    Depth: string;
    Must: string;
    MustNot: string;
  end;

const
  FIXTURE = 'tests\dltester\areas\v320flow\fixture\links';
  OUT_HEAD = 2500; { characters of an output shown in a failure message }
  P = 'uPump.';
  M = 'uMain.TfrmMain.';
  F_FROM = '--from';
  F_TO = '--to';

  CASES: array[0..37] of TLinkCase = (
    { SetTimer with a callback: one line, sure }
    (Id: 'callback'; Flag: F_FROM; Name: P + 'StartTick'; Depth: '1'; Must: '(?m)^  timer   SetTimer after 250 ms -> uPump\.TickProc  uPump\.pas:\d+  \[line \d+\](  \.\.)?\r?$'; MustNot: '\?|passed as a callback'),
    (Id: 'callback_plain'; Flag: F_FROM; Name: P + 'StartTickNamed'; Depth: '1'; Must: 'timer   SetTimer after 250 ms -> uPump\.TickProc '; MustNot: '\?|passed as a callback'),
    { a window of its own, held in a field }
    (Id: 'own_window'; Flag: F_FROM; Name: P + 'TPump.Ask'; Depth: '1'; Must: 'message posted WM_TICK -> uPump\.TPump\.PumpProc .*\(the window procedure names this message\)'; MustNot: 'TfrmMain|\?|medium|low'),
    (Id: 'own_window_silent'; Flag: F_FROM; Name: P + 'TPump.AskAlone'; Depth: '1'; Must: '(?s)candidates, not sure:.*uPump\.TPump\.PumpProc .*  low  \(candidate: the window procedure does not name this message\)'; MustNot: 'medium'),
    (Id: 'own_dispatch'; Flag: F_FROM; Name: P + 'TRelay.Tell'; Depth: '1'; Must: '(?m)^  message posted WM_DONE -> uPump\.TRelay\.WMDone '; MustNot: '\?|low|medium'),
    (Id: 'two_windows'; Flag: F_FROM; Name: P + 'TSwap.Tell'; Depth: '1'; Must: '(?s)uPump\.TSwap\.ProcA .*  medium  \(one of 2 windows FWnd can hold\).*uPump\.TSwap\.ProcB .*  medium'; MustNot: 'TfrmMain|\?'),
    (Id: 'keep_lost_window'; Flag: F_FROM; Name: P + 'TLost.Tell'; Depth: '1'; Must: '(?s)message posted WM_DONE -> \?  .*the window is only known at run time: FWnd.*candidates, not sure:.*TRelay\.WMDone .*  low'; MustNot: 'medium'),
    (Id: 'peer_window'; Flag: F_FROM; Name: M + 'TellPeer'; Depth: '1'; Must: '(?m)^  message posted WM_TICK -> uMain\.TfrmMain\.WMTick .*  medium'; MustNot: '\?|low'),
    (Id: 'found_window'; Flag: F_FROM; Name: M + 'PostFound'; Depth: '1'; Must: '(?m)^  message posted WM_TICK -> uMain\.TfrmMain\.WMTick .*  medium'; MustNot: '\?|low'),
    (Id: 'keep_active_form'; Flag: F_FROM; Name: M + 'PostActive'; Depth: '1'; Must: '(?s)-> \?  .*only known at run time: Screen\.ActiveForm\.Handle.*  low'; MustNot: 'medium'),
    { the number }
    (Id: 'keep_library_number'; Flag: F_FROM; Name: M + 'SendTab'; Depth: '1'; Must: 'message sent TCM_ADJUSTRECT -> uMain\.TfrmMain\.TabRect '; MustNot: 'medium|low|\?'),
    (Id: 'number_local'; Flag: F_FROM; Name: M + 'PostLocal'; Depth: '1'; Must: 'message posted LMsg -> uMain\.TfrmMain\.WMTick .*  medium  \(the number comes from LMsg\)'; MustNot: '\?|WMStop'),
    (Id: 'number_either'; Flag: F_FROM; Name: M + 'PostEither'; Depth: '1'; Must: '(?s)TfrmMain\.WMTick .*  medium  \(one of 2 numbers LMsg can hold\).*TfrmMain\.WMStop .*  medium'; MustNot: '\?'),
    (Id: 'keep_number_changed'; Flag: F_FROM; Name: M + 'PostChanged'; Depth: '1'; Must: '-> \?  .*\(the message number is only known at run time\)'; MustNot: 'medium|WMTick'),
    (Id: 'keep_number_param'; Flag: F_FROM; Name: M + 'PostParam'; Depth: '1'; Must: '-> \?  .*\(the message number is only known at run time\)'; MustNot: 'medium|WMTick'),
    { a timer that is on in the form file }
    (Id: 'form_timer'; Flag: F_FROM; Name: 'uMain.OpenMain'; Depth: '1'; Must: '(?m)^  timer   Create / tmrAuto after 500 ms -> uMain\.TfrmMain\.tmrAutoTimer .*  medium  \(on in the form file'; MustNot: 'tmrOff|\?'),
    (Id: 'form_timer_held'; Flag: F_FROM; Name: 'uMain.OpenMain'; Depth: '1'; Must: '(?s)candidates, not sure:.*tmrHeldTimer .*  low  \(on in the form file, but the form switches it off when it is made\)'; MustNot: 'tmrHeldTimer .*medium'),
    (Id: 'program_timer'; Flag: F_FROM; Name: 'LinksDemo'; Depth: '1'; Must: 'timer   CreateForm / tmrAuto after 500 ms -> uMain\.TfrmMain\.tmrAutoTimer '; MustNot: 'tmrOff'),
    { a component event as the start }
    (Id: 'from_component'; Flag: F_FROM; Name: 'tmrAuto'; Depth: '6'; Must: '(?s)^timer   TfrmMain\.tmrAuto\.OnTimer after 500 ms  uMain\.dfm:\d+  \(on in the form file\) runs\r?\nuMain\.TfrmMain\.tmrAutoTimer .*WMTick .*tmrOffTimer .*TfrmMain\.LastStep '; MustNot: 'not found'),
    (Id: 'from_class'; Flag: F_FROM; Name: 'tfrmmain.tmrauto'; Depth: '1'; Must: 'uMain\.TfrmMain\.tmrAutoTimer '; MustNot: 'not found'),
    (Id: 'from_event'; Flag: F_FROM; Name: 'uMain.TfrmMain.btnGo.OnClick'; Depth: '1'; Must: '(?s)^event   TfrmMain\.btnGo\.OnClick  uMain\.dfm:\d+ runs\r?\n.*btnGoClick '; MustNot: 'not found'),
    (Id: 'from_form_event'; Flag: F_FROM; Name: 'TfrmMain.OnShow'; Depth: '1'; Must: 'uMain\.TfrmMain\.FormShow '; MustNot: 'not found'),
    (Id: 'keep_from_nothing'; Flag: F_FROM; Name: 'tmrNone'; Depth: '1'; Must: 'routine not found: tmrNone'; MustNot: ''),
    (Id: 'keep_event_alone'; Flag: F_FROM; Name: 'OnTimer'; Depth: '1'; Must: 'routine not found: OnTimer'; MustNot: 'Usage'),
    { backward }
    (Id: 'back_call'; Flag: F_TO; Name: M + 'LastStep'; Depth: '6'; Must: '(?m)^uMain\.TfrmMain\.LastStep  uMain\.pas:\d+  is started by\r?$'; MustNot: 'Usage'),
    (Id: 'back_click'; Flag: F_TO; Name: M + 'LastStep'; Depth: '6'; Must: '(?m)^  call    <- uMain\.TfrmMain\.btnGoClick .*\r?\n    event   TfrmMain\.btnGo\.OnClick  uMain\.dfm:\d+\r?$'; MustNot: 'Usage'),
    (Id: 'back_chain'; Flag: F_TO; Name: M + 'LastStep'; Depth: '6'; Must: '(?s)  call    <- uMain\.TfrmMain\.tmrOffTimer .*  timer   tmrOff after 1000 ms <- uMain\.TfrmMain\.WMTick .*  message posted WM_TICK <- uMain\.TfrmMain\.tmrAutoTimer .*    timer   TfrmMain\.tmrAuto\.OnTimer after 500 ms  uMain\.dfm'; MustNot: 'Usage'),
    (Id: 'back_off'; Flag: F_TO; Name: M + 'tmrOffTimer'; Depth: '1'; Must: 'timer   TfrmMain\.tmrOff\.OnTimer after 1000 ms  uMain\.dfm:\d+  \(off in the form file\)'; MustNot: 'Usage'),
    (Id: 'back_guess'; Flag: F_TO; Name: P + 'TRelay.WMDone'; Depth: '2'; Must: '(?s)message posted WM_DONE <- uPump\.TRelay\.Tell .*candidates, not sure:\r?\n    message posted WM_DONE <- uPump\.TLost\.Tell .*  low'; MustNot: 'no sender'),
    (Id: 'back_windows'; Flag: F_TO; Name: 'uPump.TLost.WMSize'; Depth: '1'; Must: 'message WM_SIZE  \(sent by Windows\)'; MustNot: 'nothing in the project'),
    (Id: 'back_no_sender'; Flag: F_TO; Name: 'uPump.TLost.WMAlone2'; Depth: '1'; Must: 'message WM_USER \+ 40  \(no sender found in the project\)'; MustNot: 'nothing in the project'),
    (Id: 'back_component'; Flag: F_TO; Name: 'tmrOff'; Depth: '1'; Must: 'uMain\.TfrmMain\.tmrOffTimer .*  is started by'; MustNot: 'not found'),
    (Id: 'back_none'; Flag: F_TO; Name: M + 'Unused'; Depth: '3'; Must: '\(nothing in the project starts it\)'; MustNot: '<-'),
    (Id: 'back_depth'; Flag: F_TO; Name: M + 'LastStep'; Depth: '1'; Must: '<- uMain\.TfrmMain\.tmrOffTimer .*  \.\.'; MustNot: 'WMTick'),
    (Id: 'back_callback'; Flag: F_TO; Name: P + 'TickProc'; Depth: '1'; Must: 'timer   SetTimer after 250 ms <- uPump\.StartTick '; MustNot: 'library'),
    (Id: 'class_is_known'; Flag: F_FROM; Name: 'uMain.OpenMain'; Depth: '1'; Must: 'OpenMain  uMain'; MustNot: 'the class of TfrmMain is only known'),
    (Id: 'keep_forward'; Flag: F_FROM; Name: M + 'tmrAutoTimer'; Depth: '6'; Must: '(?s)^uMain\.TfrmMain\.tmrAutoTimer .*message posted WM_TICK -> uMain\.TfrmMain\.WMTick .*timer   tmrOff after 1000 ms -> .*LastStep '; MustNot: '<-|runs\r?$'),
    (Id: 'keep_stop'; Flag: F_FROM; Name: M + 'WMStop'; Depth: '1'; Must: 'WMStop  uMain'; MustNot: '->'));

procedure TDLTV320flowLinksTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v320flow');
  try
    TDirectory.CreateDirectory(Fx.P('src'));
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE)) do TFile.Copy(F, Fx.P('src\' + ExtractFileName(F)));
    var Db: string:= Fx.P('links.sqlite');
    var R: TC4Res:= Fx.Run(['index', '--project', Fx.P('src\LinksDemo.dpr'), '--db', Db, '--library-db', 'none']);
    FRec.Add('keep_index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    for var L: TLinkCase in CASES do
    begin
      R:= Fx.Run(['flow', L.Flag, L.Name, '--depth', L.Depth, '--db', Db]);
      FRec.Add(L.Id, ((L.Must = '') or C4Rx(R.Out, L.Must)) and ((L.MustNot = '') or not C4Rx(R.Out, L.MustNot)), Copy(R.Out, 1, OUT_HEAD));
    end;
    R:= Fx.Run(['flow', '--to', M + 'Unused', '--db', Db]);
    FRec.Add('code_none', R.Code = 1, 'exit=' + IntToStr(R.Code));
    R:= Fx.Run(['flow', '--to', M + 'LastStep', '--db', Db]);
    FRec.Add('code_back', R.Code = 0, 'exit=' + IntToStr(R.Code));
    R:= Fx.Run(['flow', '--db', Db]);
    FRec.Add('keep_usage', (R.Code = 2) and C4Rx(R.Out, 'Usage: drag-lint flow'), R.Out);
    R:= Fx.Run(['flow', '--from', 'tmrAuto', '--to', M + 'LastStep', '--db', Db]);
    FRec.Add('way_from_component', (R.Code = 0) and C4Rx(R.Out, '(?s)tmrAutoTimer .*WMTick .*tmrOffTimer .*LastStep '), R.Out);
    R:= Fx.Run(['flow', '--to', M + 'LastStep', '--json', '--db', Db]);
    FRec.Add('json_back', C4Rx(R.Out, '(?s)"schema"\s*:\s*"flow/1".*"to"\s*:') and C4Rx(R.Out, '"source"\s*:') and
      C4Rx(R.Out, '(?s)"starts"\s*:.*"TfrmMain\.tmrAuto\.OnTimer"') and not C4Rx(R.Out, '"target"\s*:'), Copy(R.Out, 1, OUT_HEAD));
    R:= Fx.Run(['flow', '--from', 'tmrAuto', '--json', '--db', Db]);
    FRec.Add('json_start', C4Rx(R.Out, '(?s)"start"\s*:\s*\{.*"delay_ms"\s*:\s*500'), Copy(R.Out, 1, OUT_HEAD));
    R:= Fx.Run(['flow', '--to', P + 'TRelay.WMDone', '--min-confidence', 'medium', '--db', Db]);
    FRec.Add('back_sure_only', C4Rx(R.Out, '<- uPump\.TRelay\.Tell ') and C4Rx(R.Out, 'of lower confidence left out') and not C4Rx(R.Out, 'TLost'), R.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV320flowLinksTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV320flowLinksTest.V320flowLinksCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CheckIds: TArray<string>;
begin
  Result:= ['keep_index', 'code_none', 'code_back', 'keep_usage', 'way_from_component', 'json_back', 'json_start', 'back_sure_only'];
  for var L: TLinkCase in CASES do Result:= Result + [L.Id];
end;

initialization
  TC4Registry.Add('V320flowLinksCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV320flowLinksTest);

end.
