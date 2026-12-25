unit DLT.V270flow28.Flow;

/// <summary>2.7 FLOW28. `drag-lint flow` lists what can run after a routine: calls, window messages by number and window,
/// timers from the form file or code, event properties; each with kind, place, confidence, condition and delay. A target
/// only known at run time gets a line. The project of the fixture has only a .dpr and builds a chain over four units.</summary>
/// <remarks>RED on the base: every row but `keep_index`. Every firing case has a silent one beside it. The binary form file
/// is made at run time from the text one. Category v270flow28.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The verb flow on a neutral project.</summary>
  [TestFixture]
  [Category('v270flow28')]
  TDLTV270flow28Test = class
  strict private
    FRec: TC4Rec;
    procedure CheckLinks(const pFx: TC4Fx; const pDb: string);
    procedure CheckChain(const pFx: TC4Fx; const pDb: string);
    procedure CheckJson(const pFx: TC4Fx; const pDb: string);
    procedure CheckSearch(const pFx: TC4Fx; const pDb: string);
    procedure CheckUsage(const pFx: TC4Fx; const pDb: string);
    procedure CheckMcp(const pFx: TC4Fx; const pDb: string);
    procedure CheckBinary(const pFx: TC4Fx);
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V270flow28Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

type
  { One routine of uLinks: a pattern the answer must have, and one it must not have; '' = no such check. }
  TLinkCase = record
    Id: string;
    From: string;
    Must: string;
    MustNot: string;
  end;

const
  OUT_HEAD = 2500; { characters of an output shown in a failure message }
  SERVE_MS = 180000;
  NOTHING = '(?m)^  \w';     { any link }

  CASES: array[0..40] of TLinkCase = (
    (Id: 'msg_named'; From: 'SendNamed'; Must: '(?m)^  message posted APP_REFRESH_LOCAL -> uLinks\.TfrmLinks\.AppRefresh  uLinks\.pas:\d+  \[line \d+\](  \.\.)?\r?$'; MustNot: 'low|uOrders'),
    (Id: 'msg_perform'; From: 'SendPerform'; Must: '(?m)^  message sent APP_REFRESH_LOCAL -> uLinks\.TfrmLinks\.AppRefresh '; MustNot: 'low|posted'),
    (Id: 'msg_perform_other'; From: 'SendPerformOther'; Must: 'sent WM_USER \+ 6 -> uOrders\.TfrmOrders\.\w+ '; MustNot: 'uMain|uFolders'),
    (Id: 'msg_by_value'; From: 'SendByValue'; Must: 'sent \$10 -> uLinks\.TfrmLinks\.WMCloseLocal '; MustNot: 'medium|low'),
    (Id: 'msg_inherited'; From: 'SendInherited'; Must: 'sent WM_USER\+20 -> uOrders\.TfrmOrders\.\w+ '; MustNot: 'low'),
    (Id: 'msg_cast_as'; From: 'SendCast'; Must: 'posted WM_USER\+6 -> uOrders\.TfrmOrders\.'; MustNot: 'uMain|uFolders'),
    (Id: 'msg_cast_hard'; From: 'SendCast'; Must: 'posted WM_USER\+20 -> uOrders\.TfrmOrders\.'; MustNot: ''),
    (Id: 'msg_window_unknown'; From: 'SendUnknownWindow'; Must: 'posted WM_USER\+6 -> \?  \[line \d+\]  \(the window is only known at run time: AWnd\)'; MustNot: ''),
    (Id: 'msg_window_candidates'; From: 'SendUnknownWindow'; Must: '(?s)uMain\.TfrmMain\.WMUser6[^\r\n]*  low  \(candidate.*uOrders\.TfrmOrders\.\w+[^\r\n]*  low '; MustNot: 'WMUser8|AppRefresh'),
    (Id: 'msg_number_unknown'; From: 'SendRunTimeNumber'; Must: 'posted FMsg -> \?  \[line \d+\]  \(the message number is only known at run time\)'; MustNot: 'uLinks\.TfrmLinks\.\w+ .*\[line'),
    (Id: 'msg_other_window'; From: 'SendToMemo'; Must: '(?m)^  message WM_CLOSE to TMemo  \(no message method in the project\)'; MustNot: 'WMCloseLocal'),
    (Id: 'msg_dead_code'; From: 'SendDead'; Must: 'uLinks\.TfrmLinks\.SendDead  uLinks'; MustNot: 'WMCloseLocal'),
    (Id: 'msg_no_handler'; From: 'SendNoHandler'; Must: 'WM_USER\+99 to TfrmLinks  \(no message method in the project\)'; MustNot: '->'),
    (Id: 'msg_unknown_none'; From: 'SendUnknownNoHandler'; Must: '(?m)^  message WM_USER\+99 to AWnd  \(no message method in the project\)'; MustNot: '\?|low'),
    (Id: 'msg_control'; From: 'SendToControl'; Must: '(?m)^  message EM_SETSEL to AWnd  \(no message method'; MustNot: '\?'),
    (Id: 'tmr_self_parameter'; From: 'uLinks.StartWith'; Must: 'tmrOff after 2000 ms -> uLinks\.TfrmLinks\.tmrOffTimer '; MustNot: 'low|medium'),
    (Id: 'msg_with'; From: 'SendInWith'; Must: 'posted WM_USER\+6 -> uOrders\.TfrmOrders\.'; MustNot: 'uMain|uFolders'),
    (Id: 'msg_local'; From: 'SendHandleInLocal'; Must: 'posted WM_USER\+6 -> uOrders\.TfrmOrders\.\w+ .*  medium'; MustNot: 'uMain|uFolders'),
    (Id: 'tmr_off'; From: 'TimerOff'; Must: 'uLinks\.TfrmLinks\.TimerOff  uLinks'; MustNot: NOTHING),
    (Id: 'tmr_on'; From: 'TimerOn'; Must: '(?m)^  timer   tmrOff after 2000 ms -> uLinks\.TfrmLinks\.tmrOffTimer  uLinks\.pas:\d+  \[line \d+\](  \.\.)?\r?$'; MustNot: 'tmrOnTimer'),
    (Id: 'tmr_expression'; From: 'TimerOnByExpression'; Must: 'tmrOff after 2000 ms -> uLinks\.TfrmLinks\.tmrOffTimer .*  medium  \(when AOn\)'; MustNot: ''),
    (Id: 'tmr_interval_off'; From: 'TimerIntervalOnly'; Must: 'tmrOff after 700 ms -> uLinks\.TfrmLinks\.tmrOffTimer .*  low  \(sets only the interval; the timer is off'; MustNot: ''),
    (Id: 'tmr_interval_zero'; From: 'TimerIntervalZero'; Must: 'uLinks\.TfrmLinks\.TimerIntervalZero  uLinks'; MustNot: NOTHING),
    (Id: 'tmr_interval_running'; From: 'TimerIntervalRunning'; Must: 'tmrOn after 250 ms -> uLinks\.TfrmLinks\.tmrOnTimer .*  medium '; MustNot: 'tmrOffTimer'),
    (Id: 'tmr_with'; From: 'TimerWith'; Must: 'tmrOff after 300 ms -> uLinks\.TfrmLinks\.tmrOffTimer '; MustNot: 'medium|low'),
    (Id: 'tmr_in_code'; From: 'TimerInCode'; Must: 'FCode after 50 ms -> uLinks\.TfrmLinks\.CodeTimer '; MustNot: 'medium|low'),
    (Id: 'tmr_no_handler'; From: 'TimerWithoutHandler'; Must: 'tmrNoHandler after 1000 ms -> \?  \[line \d+\]  \(no OnTimer handler'; MustNot: 'tmrO'),
    (Id: 'tmr_found_line'; From: 'TimerFound'; Must: 'timer .* -> \?  .*\(the timer is only known at run time'; MustNot: ''),
    (Id: 'tmr_found_candidate'; From: 'TimerFound'; Must: '-> uLinks\.TfrmLinks\.tmrOffTimer .*  low  \(candidate'; MustNot: 'tmrOnTimer'),
    (Id: 'tmr_local'; From: 'TimerLocal'; Must: 'timer   T after 2000 ms -> uLinks\.TfrmLinks\.tmrOffTimer .*  medium'; MustNot: ''),
    (Id: 'evt_field'; From: 'FireEvent'; Must: '(?s)event   FOnDone -> \?  .*event   FOnDone -> uLinks\.TfrmLinks\.DoneHere .*  low '; MustNot: 'tmrOnTimer'),
    (Id: 'evt_component'; From: 'FireEvent'; Must: 'event   tmrOff\.OnTimer -> uLinks\.TfrmLinks\.tmrOffTimer '; MustNot: ''),
    (Id: 'evt_condition'; From: 'FireEvent'; Must: 'FOnDone -> \?  \[line \d+\]  if Assigned\(FOnDone\)'; MustNot: ''),
    (Id: 'call_handler'; From: 'CallHandler'; Must: '(?m)^  call    uLinks\.TfrmLinks\.tmrOffTimer  uLinks\.pas:\d+  \[line \d+\](  \.\.)?\r?$'; MustNot: '(?m)^  timer'),
    (Id: 'evt_own'; From: 'FireOwnEvent'; Must: '(?m)^  event   OnResize -> uLinks\.TfrmLinks\.FormResize  uLinks'; MustNot: '\?|low'),
    (Id: 'cond_while'; From: 'InLoop'; Must: '\]  while FMsg > 0'; MustNot: 'if while'),
    (Id: 'plain_button'; From: 'uMain.TfrmMain.btnPlainClick'; Must: '(?m)^  call    uWork\.LogLine '; MustNot: 'timer|btnPlain\.|if '),
    (Id: 'same_number'; From: 'uMain.TfrmMain.WMUser6'; Must: '(?m)^  call    uWork\.RunDueItems '; MustNot: 'message'),
    (Id: 'any_case'; From: 'umain.tfrmmain.WMUSER8'; Must: 'uWork\.LogLine'; MustNot: ''),
    (Id: 'timer_same_name'; From: 'uMain.TfrmMain.btnStatsClick'; Must: 'uFolders\.TfrmFolders\.Timer1Timer'; MustNot: 'uOrders'),
    (Id: 'library_shown'; From: 'uMain.TfrmMain.btnStatsClick'; Must: '(?m)^  library .*ShowModal'; MustNot: ''));

procedure Judge(const pRec: TC4Rec; const pId, pText, pMust, pMustNot: string);
begin
  pRec.Add(pId, ((pMust = '') or C4Rx(pText, pMust)) and ((pMustNot = '') or not C4Rx(pText, pMustNot)), Copy(pText, 1, OUT_HEAD));
end;

procedure TDLTV270flow28Test.CheckLinks(const pFx: TC4Fx; const pDb: string);
begin
  for var C: TLinkCase in CASES do
  begin
    var From: string:= if C.From.Contains('.') then C.From else 'uLinks.TfrmLinks.' + C.From;
    var R: TC4Res:= pFx.Run(['flow', '--from', From, '--depth', '1', '--db', pDb]);
    Judge(FRec, C.Id, R.Out, C.Must, C.MustNot);
  end;
end;

{ Click -> timer of another form -> posted message -> repeated work in a third unit. }
procedure TDLTV270flow28Test.CheckChain(const pFx: TC4Fx; const pDb: string);
begin
  var R: TC4Res:= pFx.Run(['flow', '--from', 'uMain.TfrmMain.btnStatsClick', '--only-project', '--db', pDb]);
  Judge(FRec, 'chain_timer', R.Out, 'timer   frmFolders\.Timer1 after 1000 ms -> uFolders\.TfrmFolders\.Timer1Timer  uFolders\.pas:\d+  ' +
    '\[line \d+\]  if frmFolders <> nil', 'after 5000');
  Judge(FRec, 'chain_message', R.Out, '(?m)^    message posted wm_User ?\+ ?6 -> uFolders\.TfrmFolders\.WMUser6 ', '');
  Judge(FRec, 'chain_other_form', R.Out, 'posted wm_User ?\+ ?6 -> uMain\.TfrmMain\.WMUser6 ', 'uOrders');
  Judge(FRec, 'chain_repeated', R.Out, 'call    uWork\.RunDueItems  uWork\.pas:\d+  \[line \d+\].*<< repeated \(first in ', '');
  Judge(FRec, 'only_project', R.Out, 'Timer1Timer', 'library|ShowModal');
  Judge(FRec, 'chain_order', R.Out, '(?s)uFolders\.TfrmFolders\.WMUser6 .*uMain\.TfrmMain\.WMUser6 ', '');
end;

procedure TDLTV270flow28Test.CheckJson(const pFx: TC4Fx; const pDb: string);
begin
  var R: TC4Res:= pFx.Run(['flow', '--from', 'uMain.TfrmMain.btnStatsClick', '--json', '--db', pDb]);
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.Out);
  try
    var Ok: Boolean:= False;
    if J <> nil then
      for var L: TJSONObject in C4Objs(J, 'links') do
        if C4Str(L, 'kind') = 'timer' then
          Ok:= (C4Int(L, 'delay_ms') = 1000) and (C4Str(L, 'confidence') = 'high') and (C4Str(L, 'runs') = 'delayed') and
            (C4Str(L, 'condition') = 'frmFolders <> nil') and (C4Str(L.GetValue('target'), 'name') = 'uFolders.TfrmFolders.Timer1Timer') and
            (C4Len(L, 'links') > 0);
    FRec.Add('json_timer', Ok and (C4Str(J, 'schema') = 'flow/1'), Copy(R.Out, 1, OUT_HEAD));
  finally
    J.Free;
  end;
end;

procedure TDLTV270flow28Test.CheckSearch(const pFx: TC4Fx; const pDb: string);
begin
  var R: TC4Res:= pFx.Run(['flow', '--from', 'uMain.TfrmMain.btnStatsClick', '--to', 'uMain.TfrmMain.WMUser6', '--db', pDb]);
  Judge(FRec, 'to_found', R.Out + ' exit=' + IntToStr(R.Code), '(?s)timer .*\n    message posted .*uMain\.TfrmMain\.WMUser6.* exit=0', 'RunDataDisplay');
  R:= pFx.Run(['flow', '--from', 'uMain.TfrmMain.btnPlainClick', '--to', 'uMain.TfrmMain.WMUser6', '--db', pDb]);
  Judge(FRec, 'to_none', R.Out + ' exit=' + IntToStr(R.Code), '(?s)no way from .* exit=1', 'run time');
  R:= pFx.Run(['flow', '--from', 'uLinks.TfrmLinks.SendUnknownWindow', '--to', 'uMain.TfrmMain.WMUser6', '--db', pDb]);
  Judge(FRec, 'to_low', R.Out + ' exit=' + IntToStr(R.Code), '(?s)uMain\.TfrmMain\.WMUser6 .*  low .* exit=0', '');
  R:= pFx.Run(['flow', '--from', 'uLinks.TfrmLinks.SendRunTimeNumber', '--to', 'uWork.LogLine', '--db', pDb]);
  Judge(FRec, 'to_run_time', R.Out + ' exit=' + IntToStr(R.Code), '(?s)no way from .*run time:.*FMsg.* exit=1', '');
end;

procedure TDLTV270flow28Test.CheckUsage(const pFx: TC4Fx; const pDb: string);
begin
  var R: TC4Res:= pFx.Run(['flow', '--db', pDb]);
  Judge(FRec, 'use_no_from', R.Out + ' exit=' + IntToStr(R.Code), '(?s)Usage: drag-lint flow .*--from.* exit=2', '');
  R:= pFx.Run(['flow', '--from', 'NoSuchRoutine', '--db', pDb]);
  Judge(FRec, 'use_unknown', R.Out + ' exit=' + IntToStr(R.Code), '(?s)routine not found: NoSuchRoutine.* exit=2', '');
  R:= pFx.Run(['flow', '--from', 'WMUser6', '--db', pDb]);
  Judge(FRec, 'use_several', R.Out + ' exit=' + IntToStr(R.Code), '(?s)uMain\.TfrmMain\.WMUser6.* exit=2', '->');
  R:= pFx.Run(['flow', '--from', 'btnStatsClick', '--depth', '0', '--db', pDb]);
  Judge(FRec, 'use_depth', R.Out + ' exit=' + IntToStr(R.Code), '(?s)Usage: .* exit=2', '');
  R:= pFx.Run(['flow', '--from', 'btnStatsClick', '--depth', '1', '--db', pDb]);
  Judge(FRec, 'use_open_mark', R.Out + ' exit=' + IntToStr(R.Code), '(?s)Timer1Timer .*  \.\.\r?\n.* exit=0', '');
end;

procedure TDLTV270flow28Test.CheckMcp(const pFx: TC4Fx; const pDb: string);
begin
  var Lines: TArray<string>:= [
    '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}',
    '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"flow","arguments":{"from":"uLinks.TfrmLinks.TimerOn"}}}',
    '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"flow","arguments":{"from":"uLinks.TfrmLinks.TimerOn","to":"uWork.LogLine","depth":5,"only_project":true}}}',
    '{"jsonrpc":"2.0","id":3,"method":"tools/list"}'];
  var R: TT4fRpcResult:= TT4fRpc.McpSession(TS2.Exe, pFx.Work, TT4fDb.Guard(pDb), Lines, [], SERVE_MS);
  var V: TJSONValue:= R.ResultOf(1);
  Judge(FRec, 'mcp_tree', if V = nil then '' else V.ToJSON, 'delay_ms.*2000', 'isError":true');
  V:= R.ResultOf(2);
  Judge(FRec, 'mcp_to', if V = nil then '' else V.ToJSON, 'found.*true.*uWork\.LogLine', 'isError":true');
  V:= R.ResultOf(3);
  Judge(FRec, 'mcp_listed', if V = nil then '' else V.ToJSON, '"name":"flow"', '');
end;

{ The same project with a binary uFolders.dfm: the timer handler and its delay come from there. }
procedure TDLTV270flow28Test.CheckBinary(const pFx: TC4Fx);
begin
  var Form: string:= pFx.P('src\uLinks.dfm');
  var Source: TStringStream:= TStringStream.Create(TFile.ReadAllText(Form, TEncoding.ASCII), TEncoding.ASCII);
  var Target: TFileStream:= TFileStream.Create(Form, fmCreate);
  try
    ObjectTextToResource(Source, Target);
  finally
    Target.Free;
    Source.Free;
  end;
  var Db: string:= pFx.P('bin.sqlite');
  var R: TC4Res:= pFx.Run(['index', '--project', pFx.P('src\FlowDemo.dpr'), '--db', Db, '--library-db', 'none']);
  FRec.Add('keep_binary_is_binary', (R.Code = 0) and (TFile.ReadAllBytes(Form)[0] = $FF), R.Out);
  R:= pFx.Run(['flow', '--from', 'uLinks.TfrmLinks.TimerOn', '--db', Db]);
  Judge(FRec, 'binary_form', R.Out, 'tmrOff after 2000 ms -> uLinks\.TfrmLinks\.tmrOffTimer ', 'medium|low');
  R:= pFx.Run(['flow', '--from', 'uLinks.TfrmLinks.TimerIntervalOnly', '--db', Db]);
  Judge(FRec, 'binary_state', R.Out, 'tmrOffTimer .*  low  \(sets only the interval; the timer is off', '');
end;

procedure TDLTV270flow28Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v270flow28');
  try
    var From: string:= TDLPaths.Repo('tests\dltester\areas\v270flow28\fixture');
    TDirectory.CreateDirectory(Fx.P('src'));
    for var F: string in TDirectory.GetFiles(From) do TFile.Copy(F, Fx.P('src\' + ExtractFileName(F)));
    var Db: string:= Fx.P('flow.sqlite');
    var R: TC4Res:= Fx.Run(['index', '--project', Fx.P('src\FlowDemo.dpr'), '--db', Db, '--library-db', 'none']);
    FRec.Add('keep_index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    CheckLinks(Fx, Db);
    CheckChain(Fx, Db);
    CheckJson(Fx, Db);
    CheckSearch(Fx, Db);
    CheckUsage(Fx, Db);
    CheckMcp(Fx, Db);
    CheckBinary(Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV270flow28Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV270flow28Test.V270flow28Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CheckIds: TArray<string>;
begin
  Result:= ['keep_index', 'chain_timer', 'chain_message', 'chain_other_form', 'chain_repeated', 'only_project', 'chain_order',
    'json_timer', 'to_found', 'to_none', 'to_low', 'to_run_time', 'use_no_from', 'use_unknown', 'use_several', 'use_depth',
    'use_open_mark', 'mcp_tree', 'mcp_to', 'mcp_listed', 'keep_binary_is_binary', 'binary_form', 'binary_state'];
  for var C: TLinkCase in CASES do Result:= Result + [C.Id];
end;

initialization
  TC4Registry.Add('V270flow28Check', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV270flow28Test);

end.
