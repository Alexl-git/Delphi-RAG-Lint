unit DLT.T4as3.StageProgressGuard;

/// <summary>Twin of run_stage_progress_guard.ps1: the stage heartbeat carries a moving counter with a rate (P1) and never a rate above 0 for a counter that stands still (P2), `shutdown --dry-run` shows the running step from outside while the engine carries on to exit 0 (P3), the calls stream reports N of an exact M (P4), and the purity and search stages name their step on the beat line, the search stage held open by the engine seam (P5).</summary>
/// <remarks>Same 6 checks as the runner (P5 has a setup check and the beat check); the engine is SPAWNED with the runner's environment seams. P3 starts the engine live (TT43Live, CreateProcess with a log) and polls `shutdown --all --dry-run` for its pid. BULK_MIN_ROWS is read from src\storage\DRagLint.Storage.SQLite.pas as the runner does. Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_stage_progress_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3StageProgressGuardTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckBeats(pFx: TC4Fx; const pSrc, pDb: string);
    procedure CheckShutdownView(pFx: TC4Fx; const pSrc, pDb: string);
    procedure CheckBigStreams(pFx: TC4Fx);
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1StageProgressCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.UnderLoad,
  DLT.Paths,
  DLT.T4as1.Common,
  DLT.T4as3.Common;

function Lines(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pText.Split([#10]) do
    Result:= Result + [L.TrimRight([#13])];
end;

function CountLinesMatching(const pText, pPattern: string; out pLast: string): Integer;
begin
  Result:= 0;
  pLast:= '';
  for var L: string in Lines(pText) do
    if TT43.Rx(L, pPattern) then
    begin
      Inc(Result);
      pLast:= L;
    end;
end;

function UnitText(const pUnit: string; pDeclCount: Integer; const pPrefix: string; pBody: Boolean): string;  // dl:ok boolean-flag-parameter@0879 -- REVIEWED 2026-12-06 DTEST4A: private fixture-text builder of this one twin, called twice with literal flags; splitting it would duplicate the builder
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  try
    B.Append('unit ').Append(pUnit).Append(';'#13#10#13#10'interface'#13#10#13#10'procedure Work;'#13#10);
    if pPrefix <> '' then
    begin
      for var I: Integer:= 1 to pDeclCount do
        B.Append('procedure ').Append(pPrefix).Append(IntToStr(I)).Append(';'#13#10);
      B.Append(#13#10'implementation'#13#10#13#10'procedure Work;'#13#10'begin'#13#10'end;'#13#10#13#10);
      for var I: Integer:= 1 to pDeclCount do
        B.Append('procedure ').Append(pPrefix).Append(IntToStr(I)).Append(';'#13#10'begin'#13#10'  Work;'#13#10'end;'#13#10#13#10);
    end;
    if pBody then
      B.Append('procedure Many;'#13#10'begin'#13#10);
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;

procedure TDLT4as3StageProgressGuardTest.CheckBeats(pFx: TC4Fx; const pSrc, pDb: string);
begin
  var Beat: TArray<string>:= ['DRAGLINT_STAGE_HEARTBEAT_MS=200', 'DRAGLINT_TEST_RESOLVE_DELAY_MS=1500'];
  var V: TDLProcResult:= TT43.GoEnv(pFx, ['index', pSrc, '--db', pDb, '--resolve-only'], Beat + ['DRAGLINT_TEST_BEAT_MOVES=1']);
  var Last: string;
  var N: Integer:= CountLinesMatching(V.Both, 'stage: calls -- still running, \d+m\d{2}s elapsed, calls \d+', Last);
  FRec.Add('P1 a moving counter is on the beat line, with a rate', TT43.Rx(Last, 'still running, \d+m\d{2}s elapsed, calls \d+, \d+/s$'), 'beats=' + IntToStr(N) + ' last=''' + Last + '''');
  var S: TDLProcResult:= TT43.GoEnv(pFx, ['index', pSrc, '--db', pDb, '--resolve-only'], Beat);
  var Moved: string;
  var Beats: Integer:= CountLinesMatching(S.Both, 'stage: calls -- still running', Moved);
  var Moving: Integer:= CountLinesMatching(S.Both, 'stage: calls -- still running.*, [1-9]\d*/s$', Moved);
  FRec.Add('P2 control: a held stage whose counter stands still never reports a rate above 0', (Beats > 0) and (Moving = 0), 'beats=' + IntToStr(Beats) + ' moving=' + IntToStr(Moving));
end;

procedure TDLT4as3StageProgressGuardTest.CheckShutdownView(pFx: TC4Fx; const pSrc, pDb: string);
const
  FIRST_HOLD_MS = 6000;
  LOOK_GAP_MS = 300;
  EXIT_LIMIT_MS = 120000;
begin
  var Seen: string:= '';
  var Code: Integer:= -1;
  { looks at the live engine until it shows its step or has ended; when no look came in time the step is held longer }
  HoldUntilSeen(FIRST_HOLD_MS,  // dl:ok function-result-ignored@0000 -- REVIEWED 2026-12-27 TESTS311: P3 asserts what was seen
    function(pHoldMs: Integer): Boolean
    begin
      SetEnvironmentVariable('DRAGLINT_TEST_RESOLVE_DELAY_MS', PChar(IntToStr(pHoldMs)));
      SetEnvironmentVariable('DRAGLINT_TEST_BEAT_MOVES', '1');
      var Live: TT43Live:= TT43Live.Create(TT4.Exe, ['index', pSrc, '--db', pDb, '--resolve-only'], pFx.Work, pFx.P(Format('live%d.log', [pHoldMs])), []);
      try
        SetEnvironmentVariable('DRAGLINT_TEST_RESOLVE_DELAY_MS', nil);
        SetEnvironmentVariable('DRAGLINT_TEST_BEAT_MOVES', nil);
        var Pat: string:= 'pid ' + IntToStr(Live.Pid) + ' beat: index: calls \d+';
        repeat
          for var L: string in Lines(TT4.Go(pFx, ['shutdown', '--all', '--dry-run']).Both) do
            if TT43.Rx(L, Pat) then
            begin
              Seen:= L.Trim;
              Break;
            end;
        until (Seen <> '') or Live.Ended(LOOK_GAP_MS);
        Code:= Live.WaitExit(pHoldMs + EXIT_LIMIT_MS);
      finally
        Live.Free;
      end;
      Result:= (Seen <> '') or (Code <> 0);
    end);
  FRec.Add('P3 shutdown --dry-run shows the step from outside, and the engine carries on to exit 0', (Seen <> '') and (Code = 0), 'exit=' + IntToStr(Code) + ' ''' + Seen + '''');
end;

procedure TDLT4as3StageProgressGuardTest.CheckBigStreams(pFx: TC4Fx);
const
  FIRST_CALLS = 1500;
begin
  var B: TDLProcResult;
  var Counted: Integer:= 0;
  var First: string:= '';
  { the heartbeat thread gets no processor in a short stage on a full machine: then the stage gets more work }
  HoldUntilSeen(FIRST_CALLS,  // dl:ok function-result-ignored@0000 -- REVIEWED 2026-12-27 TESTS311: P4 asserts what was seen
  function(CALLS: Integer): Boolean
  begin
  var Body: TStringBuilder:= TStringBuilder.Create;
  try
    for var I: Integer:= 1 to CALLS do
      Body.Append('  Work;'#13#10);
    pFx.Put('big\ProgBig.pas', UnitText('ProgBig', 300, 'Extra', True) + Body.ToString + 'end;'#13#10#13#10'end.'#13#10);  // dl:ok large-magic-number@a2b8 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
  finally
    Body.Free;
  end;
  B:= TT43.GoEnv(pFx, ['index', pFx.P('big'), '--db', pFx.P('big.sqlite')], ['DRAGLINT_STAGE_HEARTBEAT_MS=1']);
  for var L: string in Lines(B.Both) do
  begin
    var M: TMatch:= TRegEx.Match(L, 'resolve calls (\d+) of (\d+)', [roIgnoreCase]);
    if M.Success and (StrToIntDef(M.Groups[2].Value, 0) >= CALLS) then
    begin
      Inc(Counted);
      if First = '' then
        First:= L.Trim;
    end;
  end;
  Result:= (B.ExitCode <> 0) or (Counted > 0);
  end);
  FRec.Add('P4 the calls stream reports N of an exact M', (B.ExitCode = 0) and (Counted > 0), 'exit=' + IntToStr(B.ExitCode) + ' lines=' + IntToStr(Counted) + ' first=''' + First + '''');
  var SqlPas: string:= TDLPaths.Repo('src\storage\DRagLint.Storage.SQLite.pas');
  var Bulk: TMatch:= TRegEx.Match((if TFile.Exists(SqlPas) then TFile.ReadAllText(SqlPas) else ''), 'BULK_MIN_ROWS\s*=\s*(\d+)', [roIgnoreCase]);
  FRec.Add('P5 setup: BULK_MIN_ROWS read from the store source', Bulk.Success, SqlPas);
  var BulkN: Integer:= (if Bulk.Success then StrToInt(Bulk.Groups[1].Value) + 100 else 1100);  // dl:ok large-magic-number@0acf, magic-literal@0acf -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
  var K: TDLProcResult;
  var Pur: Integer:= 0;
  var Sea: Integer:= 0;
  HoldUntilSeen(BulkN,  // dl:ok function-result-ignored@0000 -- REVIEWED 2026-12-27 TESTS311: P5 asserts what was seen
  function(pRows: Integer): Boolean
  begin
  pFx.Put('bulk\ProgBulk.pas', UnitText('ProgBulk', pRows, 'Bulk', False) + 'end.'#13#10);
  K:= TT43.GoEnv(pFx, ['index', pFx.P('bulk'), '--db', pFx.P('bulk.sqlite')], ['DRAGLINT_STAGE_HEARTBEAT_MS=1', 'DRAGLINT_TEST_SEARCH_HOLD_MS=600']);
  var Tail: string;
  Pur:= CountLinesMatching(K.Both, 'stage: purity -- still running.*purity \w+', Tail);
  Sea:= CountLinesMatching(K.Both, 'stage: search -- still running.*search fts rebuild', Tail);
  Result:= (K.ExitCode <> 0) or ((Pur > 0) and (Sea > 0));
  end);
  FRec.Add('P5 purity and search name their step on the beat line (search held open by its seam)', (K.ExitCode = 0) and (Pur > 0) and (Sea > 0),
    'exit=' + IntToStr(K.ExitCode) + ' purity=' + IntToStr(Pur) + ' search-fts-rebuild=' + IntToStr(Sea));
end;

procedure TDLT4as3StageProgressGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3progress');
  try
    for var I: Integer:= 1 to 3 do  // dl:ok magic-literal@e71a -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    begin
      var J: Integer:= (if I < 3 then I + 1 else 1);  // dl:ok magic-literal@9147 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
      Fx.Put('src\ProgUnit' + IntToStr(I) + '.pas', TT4.Ln(['unit ProgUnit' + IntToStr(I) + ';', '', 'interface', '', 'procedure Work' + IntToStr(I) + '(A: Integer);', '',
        'implementation', '', 'uses ProgUnit' + IntToStr(J) + ';', '', 'procedure Work' + IntToStr(I) + '(A: Integer);', 'begin',
        '  if A > 0 then begin Work' + IntToStr(I) + '(A - 1); Work' + IntToStr(J) + '(A - 1); end;', 'end;', '', 'end.']));
    end;
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('prog.sqlite');
    TT4.Go(Fx, ['index', Src, '--db', Db]);
    CheckBeats(Fx, Src, Db);
    CheckShutdownView(Fx, Src, Db);
    CheckBigStreams(Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3StageProgressGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3StageProgressGuardTest.T1StageProgressCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1StageProgressCheck', ['P1 a moving counter is on the beat line, with a rate', 'P2 control: a held stage whose counter stands still never reports a rate above 0',
    'P3 shutdown --dry-run shows the step from outside, and the engine carries on to exit 0', 'P4 the calls stream reports N of an exact M', 'P5 setup: BULK_MIN_ROWS read from the store source',
    'P5 purity and search name their step on the beat line (search held open by its seam)']);
  TDUnitX.RegisterTestFixture(TDLT4as3StageProgressGuardTest);

end.
