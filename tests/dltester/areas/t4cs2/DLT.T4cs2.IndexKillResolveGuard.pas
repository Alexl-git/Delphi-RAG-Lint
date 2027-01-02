unit DLT.T4cs2.IndexKillResolveGuard;

/// <summary>Twin of run_index_kill_resolve_guard.ps1 (1.42 FINGERPRINT-STAMP-AFTER-WALK): REAL kills of an `index` run (the whole job terminated, no clean exit) between the first file write and the end of the calls pass never cost a re-parse and never leave a later plain `index` skipping the resolve. K1 incremental edit killed in the calls pass: the next plain run re-derives every edge and ends row-identical to a clean index; K2 control: the resolve-incomplete mark is not sticky; K3 control: an ordinary completed run leaves the stamp set; K4 forced re-parse (fingerprint change) killed in the calls pass: the DB-level fingerprint is still the OLD one, every per-file stamp is current, the next plain run parses ZERO files and ends row-identical; K5 control for K4's instrument: the same re-parse killed DURING THE WALK does parse on the next run; K6 every unit edited, killed in the walk after a batch committed; K7 a run that only PRUNED a deleted unit, killed in the calls pass.</summary>
/// <remarks>19 runner checks -> 19 tests, 1:1 (ids = the runner's Check names). The kills use the engine's own test hooks (DRAGLINT_TEST_CALLS_START_DELAY_MS 20 s, DRAGLINT_TEST_INDEX_FILE_DELAY_MS 3 s) passed in the CHILD's environment block only (DLT.T4cs2.Common TT4Proc, killed through its Job Object, never left running); the kill is issued the moment the log shows the wanted progress line. The "row-identical to a clean index" comparison reads call_edges, member_accesses and refs through spawned `sql` calls. Slow: about 90 s. Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_kill_resolve_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2IndexKillResolveGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1KillResolveCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  System.Diagnostics,
  System.DateUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4cs2.Common;

const
  UNIT_COUNT = 4;
  CALLS_HOLD_ENV = 'DRAGLINT_TEST_CALLS_START_DELAY_MS=20000';
  FILE_DELAY_ENV = 'DRAGLINT_TEST_INDEX_FILE_DELAY_MS=3000';
  KILL_TIMEOUT_MS = 60000;
  POLL_MS = 20;
  CALLED_UNITS_AFTER_BATCH = 3;
  RX_CALLS_RUN = 'stage: calls -- started';
  RX_CALLS_SKIP = 'stage: calls -- skipped';
  RX_NO_STAMP = 'no resolver stamp';
  RX_PARSED = ' -> \d+ symbols';
  MTIME_AHEAD_S = 2;
  ID_K1A = 'K1a the process was alive when killed in the calls pass';
  ID_K1B = 'K1b the next plain run runs the calls pass, it does not skip it';
  ID_K1C = 'K1c ... and ends row-identical to a clean index';
  ID_K2A = 'K2a the resolve-incomplete mark was restamped';
  ID_K2B = 'K2b positive control: one more plain run skips the calls pass';
  ID_K3 = 'K3 positive control: a completed run leaves no mark behind';
  ID_K4A = 'K4a the process was alive when killed in the calls pass';
  ID_K4B = 'K4b the DB-level indexer fingerprint stays end-of-run (still the old one)';
  ID_K4C = 'K4c every parsed file carries the current per-file stamp';
  ID_K4D = 'K4d the next plain run re-parses NOTHING';
  ID_K4E = 'K4e ... runs the calls pass and stamps the new fingerprint';
  ID_K4F = 'K4f ... and ends row-identical to a clean index';
  ID_K5A = 'K5a the process was alive when killed in the walk';
  ID_K5B = 'K5b positive control: a run killed in the walk does parse on the next run';
  ID_K5C = 'K5c ... and ends row-identical to a clean index';
  ID_K6A = 'K6a the process was alive when killed in the walk';
  ID_K6B = 'K6b the next plain run ends row-identical to a clean index';
  ID_K7A = 'K7a the process was alive when killed in the calls pass';
  ID_K7B = 'K7b the next plain run re-derives and ends row-identical to a clean index';

type
  /// <summary>Raised when the scenario set-up fails (a FATAL of the runner, exit 2): the fixture does not hold, the test fails.</summary>
  EKillSetup = class(Exception);

  /// <summary>The run state of one scenario: the scratch folder, the source folder and the DB.</summary>
  TKillCtx = record
    Fx: TC4Fx;
    Src: string;
    Db: string;
  end;

/// <summary>The runner's Sql-Rows, first column only: `sql --json --limit 1000000`, rows positional.</summary>
function Col0(pFx: TC4Fx; const pDb, pQuery: string): TArray<string>;
begin
  Result:= nil;
  var Txt: string:= TT3.Go(pFx, ['sql', '--db', pDb, '--json', '--limit', '1000000', '--query', pQuery]).StdOut;  // dl:ok duplicate-code@acc4 -- REVIEWED 2026-12-07 LINT168: twin of a runner script: the repeated block is the runner check shape transcribed 1:1, extracting it would break the map to the runner and couple unrelated twins
  var B: Integer:= Txt.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    var Rs: TJSONValue:= (if J <> nil then J.FindValue('rows') else nil);
    if Rs is TJSONArray then
      for var R: TJSONValue in TJSONArray(Rs) do
        if (R is TJSONArray) and (TJSONArray(R).Count > 0) then
          Result:= Result + [(if TJSONArray(R).Items[0] is TJSONNull then '' else TJSONArray(R).Items[0].Value)];
  finally
    J.Free;
  end;
end;

function Scalar(pFx: TC4Fx; const pDb, pQuery: string): string;
begin
  var R: TArray<string>:= Col0(pFx, pDb, pQuery);
  Result:= (if Length(R) > 0 then R[0] else '');
end;

function Meta(pFx: TC4Fx; const pDb, pKey: string): string;
begin
  Result:= Scalar(pFx, pDb, 'SELECT coalesce((SELECT value FROM schema_meta WHERE key=''' + pKey + '''),'''')');  // dl:ok sql-injection-concat@4189 -- REVIEWED 2026-12-06 DTEST4C: the concatenated part is a constant symbol name or key of this twin's own fixture, queried on a scratch DB; no outside input
end;

function EdgeCount(pFx: TC4Fx; const pDb: string): Integer;
begin
  Result:= StrToIntDef(Scalar(pFx, pDb, 'SELECT count(*) FROM call_edges'), -1);
end;

/// <summary>The runner's Derived: every resolved edge / member access / ref as one sorted text.</summary>
function Derived(pFx: TC4Fx; const pDb: string): string;
begin
  const At = 'f.path||'':''||r.start_line||'':''||r.start_col||'':''||r.name_text';
  var All: TArray<string>:= nil;
  All:= All + Col0(pFx, pDb, 'SELECT ''ce ''||' + At + '||''>''||t.qualified_name||''|''||ce.confidence FROM call_edges ce JOIN refs r ON r.id=ce.ref_id JOIN files f ON f.id=r.file_id JOIN symbols t ON t.id=ce.target_symbol_id');
  All:= All + Col0(pFx, pDb, 'SELECT ''ma ''||' + At + '||''>''||t.qualified_name||''|''||ma.mode FROM member_accesses ma JOIN refs r ON r.id=ma.ref_id JOIN files f ON f.id=r.file_id JOIN symbols t ON t.id=ma.member_symbol_id');
  All:= All + Col0(pFx, pDb, 'SELECT ''rf ''||' + At + '||'':''||r.kind||''>''||coalesce(t.qualified_name,'''') FROM refs r JOIN files f ON f.id=r.file_id LEFT JOIN symbols t ON t.id=r.symbol_id');
  TArray.Sort<string>(All);
  Result:= string.Join(#10, All);
end;

/// <summary>The runner's Same-As-Clean: a clean index of the source ends with the same derived rows (and not an empty set).</summary>
function SameAsClean(const pCtx: TKillCtx): Boolean;
begin
  var Clean: string:= pCtx.Fx.P('clean-' + TGUID.NewGuid.ToString.Substring(1, 8) + '.sqlite');  // dl:ok magic-literal@ee8f -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
  var R: TDLProcResult:= TT3.Go(pCtx.Fx, ['index', pCtx.Src, '--db', Clean]);
  if R.ExitCode <> 0 then
    raise EKillSetup.Create('clean index failed: ' + R.Both);
  var A: string:= Derived(pCtx.Fx, pCtx.Db);
  var B: string:= Derived(pCtx.Fx, Clean);
  Result:= (A = B) and (A.Length > 0);
end;

procedure WriteUnit(const pSrc: string; pIndex: Integer);
begin
  var J: Integer:= (if pIndex < UNIT_COUNT then pIndex + 1 else 1);
  var N: string:= IntToStr(pIndex);
  var Js: string:= IntToStr(J);
  TFile.WriteAllText(TPath.Combine(pSrc, 'KillUnit' + N + '.pas'),
    'unit KillUnit' + N + ';'#13#10#13#10'interface'#13#10#13#10'procedure Work' + N + '(A: Integer);'#13#10#13#10'implementation'#13#10#13#10'uses KillUnit' + Js + ';'#13#10#13#10 +
    'procedure Work' + N + '(A: Integer);'#13#10'begin'#13#10'  if A > 0 then begin Work' + N + '(A - 1); Work' + Js + '(A - 1); end;'#13#10'end;'#13#10#13#10'end.'#13#10, TEncoding.ASCII);
end;

/// <summary>The runner's New-Fixture: four mutually calling units in their own source folder and a DB path.</summary>
function NewFixture(pFx: TC4Fx; const pName: string): TKillCtx;
begin
  Result.Fx:= pFx;
  Result.Src:= pFx.P('src-' + pName);
  Result.Db:= pFx.P(pName + '.sqlite');
  TDirectory.CreateDirectory(Result.Src);
  for var I: Integer:= 1 to UNIT_COUNT do
    WriteUnit(Result.Src, I);
end;

procedure EditUnit(const pCtx: TKillCtx; pIndex: Integer);
begin
  var P: string:= TPath.Combine(pCtx.Src, 'KillUnit' + IntToStr(pIndex) + '.pas');
  TFile.AppendAllText(P, '{ edited ' + IntToStr(TStopwatch.GetTimeStamp) + ' }'#13#10, TEncoding.ASCII);
  TFile.SetLastWriteTimeUtc(P, IncSecond(TTimeZone.Local.ToUniversalTime(Now), MTIME_AHEAD_S));
end;

function PlainIndex(const pCtx: TKillCtx; const pExtra: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['index', pCtx.Src, '--db', pCtx.Db];
  for var E: string in pExtra do
    A:= A + [E];
  Result:= TT3.Go(pCtx.Fx, A);
end;

/// <summary>The runner's Index-AndKill: start `index` with a hook, kill the whole job once the log holds the pattern pTimes times.</summary>
/// <returns>True when the pattern was seen while the process was still alive (a real mid-run kill).</returns>
function IndexAndKill(const pCtx: TKillCtx; const pPattern: string; pTimes: Integer; const pEnv: string): Boolean;
begin
  var Log: string:= pCtx.Fx.P('kill.log');
  DeleteFile(Log);  // dl:ok ignored-must-use-result@e6b0 -- REVIEWED 2026-12-06 DTEST4C: DeleteFile of a log that may not exist yet; both outcomes are fine (the runner's [IO.File]::Delete)
  var P: TT4Proc:= TT4Proc.Create(TT3.Exe, ['index', pCtx.Src, '--db', pCtx.Db], pCtx.Fx.Work, Log, Log + '.err', [pEnv]);
  try
    var Hit: Boolean:= False;
    var Waited: Integer:= 0;
    while (not P.HasExited) and (Waited < KILL_TIMEOUT_MS) do
    begin
      var Text: string:= TEncoding.UTF8.GetString(T4ReadShared(Log));
      if TRegEx.Matches(Text, pPattern).Count >= pTimes then
      begin
        Hit:= True;
        Break;
      end;
      Sleep(POLL_MS);
      Inc(Waited, POLL_MS);
    end;
    var Alive: Boolean:= not P.HasExited;
    if Alive then
      P.Kill;
    Result:= Hit and Alive;
  finally
    P.Free;
  end;
end;

function Parsed(const pText: string): Integer;
begin
  Result:= TRegEx.Matches(pText, RX_PARSED).Count;
end;

procedure TDLT4cs2IndexKillResolveGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2killres');
  try
    // K1/K2: incremental edit, killed in the calls pass
    var C: TKillCtx:= NewFixture(Fx, 'k1');
    var First: TDLProcResult:= PlainIndex(C, []);
    if (First.ExitCode <> 0) or (EdgeCount(Fx, C.Db) <= 0) then
      raise EKillSetup.Create('FATAL: setup index failed or resolved no edges: ' + First.Both);
    EditUnit(C, 1);
    FRec.Add(ID_K1A, IndexAndKill(C, RX_CALLS_RUN, 1, CALLS_HOLD_ENV), '');
    var Next: TDLProcResult:= PlainIndex(C, []);
    FRec.Add(ID_K1B, (Next.ExitCode = 0) and C4Rx(Next.Both, RX_CALLS_RUN) and not C4Rx(Next.Both, RX_CALLS_SKIP), 'exit=' + IntToStr(Next.ExitCode));
    FRec.Add(ID_K1C, SameAsClean(C), 'edges=' + IntToStr(EdgeCount(Fx, C.Db)));
    FRec.Add(ID_K2A, Meta(Fx, C.Db, 'resolver_fingerprint') <> '', Meta(Fx, C.Db, 'resolver_fingerprint'));
    var Again: TDLProcResult:= PlainIndex(C, []);
    FRec.Add(ID_K2B, (Again.ExitCode = 0) and C4Rx(Again.Both, RX_CALLS_SKIP), 'exit=' + IntToStr(Again.ExitCode));

    // K3: a completed incremental run leaves the stamp set
    C:= NewFixture(Fx, 'k3');
    PlainIndex(C, []);
    EditUnit(C, 2);
    var Done: TDLProcResult:= PlainIndex(C, []);
    var After: TDLProcResult:= PlainIndex(C, []);
    FRec.Add(ID_K3, (Done.ExitCode = 0) and C4Rx(Done.Both, RX_CALLS_RUN) and C4Rx(After.Both, RX_CALLS_SKIP) and not C4Rx(After.Both, RX_NO_STAMP) and
      (Meta(Fx, C.Db, 'resolver_fingerprint') <> ''), 'exit=' + IntToStr(Done.ExitCode));

    // K4: forced re-parse (fingerprint change), killed in the calls pass
    C:= NewFixture(Fx, 'k4');
    PlainIndex(C, ['--no-preprocess']);
    var FpBefore: string:= Meta(Fx, C.Db, 'indexer_fingerprint');
    FRec.Add(ID_K4A, IndexAndKill(C, RX_CALLS_RUN, 1, CALLS_HOLD_ENV), '');
    FRec.Add(ID_K4B, Meta(Fx, C.Db, 'indexer_fingerprint') = FpBefore, FpBefore);
    var Stamped: Integer:= StrToIntDef(Scalar(Fx, C.Db, 'SELECT count(*) FROM files WHERE indexed_at_fingerprint LIKE ''%pp=1%'''), -1);
    FRec.Add(ID_K4C, Stamped = UNIT_COUNT, 'stamped=' + IntToStr(Stamped));
    Next:= PlainIndex(C, []);
    var Reparsed: Integer:= Parsed(Next.Both);
    FRec.Add(ID_K4D, (Next.ExitCode = 0) and (Reparsed = 0) and C4Rx(Next.Both, 'skipped ' + IntToStr(UNIT_COUNT) + ' up-to-date'), 'parsed=' + IntToStr(Reparsed));
    FRec.Add(ID_K4E, C4Rx(Next.Both, RX_CALLS_RUN) and (Meta(Fx, C.Db, 'indexer_fingerprint') <> FpBefore), Meta(Fx, C.Db, 'indexer_fingerprint'));
    FRec.Add(ID_K4F, SameAsClean(C), 'edges=' + IntToStr(EdgeCount(Fx, C.Db)));

    // K5: positive control for K4's instrument: the same re-parse killed DURING THE WALK
    C:= NewFixture(Fx, 'k5');
    PlainIndex(C, ['--no-preprocess']);
    FRec.Add(ID_K5A, IndexAndKill(C, RX_PARSED, 1, FILE_DELAY_ENV), '');
    Next:= PlainIndex(C, []);
    Reparsed:= Parsed(Next.Both);
    FRec.Add(ID_K5B, (Next.ExitCode = 0) and (Reparsed > 0), 'parsed=' + IntToStr(Reparsed));
    FRec.Add(ID_K5C, SameAsClean(C), 'edges=' + IntToStr(EdgeCount(Fx, C.Db)));

    // K6: every unit edited, killed in the walk after a batch committed
    // 2.20: a unit that calls another file's routine is read again after a stop (its facts wait for the whole walk), so a
    // unit that waits for nothing shows that the batch before the kill was kept
    C:= NewFixture(Fx, 'k6');
    TFile.WriteAllText(TPath.Combine(C.Src, 'KillUnit0.pas'), 'unit KillUnit0;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  ZERO = 0;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10, TEncoding.ASCII);
    PlainIndex(C, []);
    EditUnit(C, 0);
    for var I: Integer:= 1 to UNIT_COUNT do
      EditUnit(C, I);
    FRec.Add(ID_K6A, IndexAndKill(C, RX_PARSED, CALLED_UNITS_AFTER_BATCH, FILE_DELAY_ENV), '');
    Next:= PlainIndex(C, []);
    FRec.Add(ID_K6B, (Next.ExitCode = 0) and C4Rx(Next.Both, 'skipped \d+ up-to-date') and SameAsClean(C), 'exit=' + IntToStr(Next.ExitCode) + ' edges=' + IntToStr(EdgeCount(Fx, C.Db)));

    // K7: a run that only PRUNED a deleted unit, killed in the calls pass
    C:= NewFixture(Fx, 'k7');
    PlainIndex(C, []);
    TFile.Delete(TPath.Combine(C.Src, 'KillUnit' + IntToStr(UNIT_COUNT) + '.pas'));
    FRec.Add(ID_K7A, IndexAndKill(C, RX_CALLS_RUN, 1, CALLS_HOLD_ENV), '');
    Next:= PlainIndex(C, []);
    FRec.Add(ID_K7B, (Next.ExitCode = 0) and C4Rx(Next.Both, RX_CALLS_RUN) and SameAsClean(C), 'exit=' + IntToStr(Next.ExitCode) + ' edges=' + IntToStr(EdgeCount(Fx, C.Db)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2IndexKillResolveGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2IndexKillResolveGuardTest.T1KillResolveCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1KillResolveCheck', [ID_K1A, ID_K1B, ID_K1C, ID_K2A, ID_K2B, ID_K3, ID_K4A, ID_K4B, ID_K4C, ID_K4D, ID_K4E, ID_K4F,
    ID_K5A, ID_K5B, ID_K5C, ID_K6A, ID_K6B, ID_K7A, ID_K7B]);
  TDUnitX.RegisterTestFixture(TDLT4cs2IndexKillResolveGuardTest);

end.
