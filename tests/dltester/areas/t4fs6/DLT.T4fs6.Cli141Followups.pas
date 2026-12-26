unit DLT.T4fs6.Cli141Followups;

/// <summary>Twin of run_cli141_followups.ps1 (1.41 lane cli): five small CLI defects, one RED/GREEN check each. DST-LOGSTAMP: the index log's
/// `stage: X -- started HH:MM:SS` is the real local clock. REVCT-OUTPUT: reverse-calltree --output F writes F and stdout names F without the tree
/// (control: without --output the tree is on stdout). LOCK-TEXT: a lock refusal names the refused verb (purge-locals, exit 2), the control
/// `index` still says `ERROR: index:`. WARM-TMP: warm-rule-cache deletes the .tmp-pid cache file of a DEAD writer and keeps a live one's.
/// SERVE-ALLDBS: `serve` with no --db and several manifest databases says once which it uses and no longer lists the others as ignored.</summary>
/// <remarks>16 tests, 1:1 with the runner's Check lines. Spawned private engine on a scratch fixture; the rule cache dir (DRAGLINT_RULE_CACHE_DIR)
/// and the manifest of the serve case live in the fixture folder. The dead pid is a real child that exited; the live pid is the tester process.
/// Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cli141_followups.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6Cli141FollowupsTest = class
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
    procedure T1Cli141FollowupsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.DateUtils,
  System.Math,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common,
  DLT.T4fs6.Common;

const
  ID_D1 = 'index log has a "started HH:MM:SS" line';
  ID_D2 = 'stamp is within 5 min of the real local clock';
  ID_R1 = 'exit 0';
  ID_R2 = '--output file exists';
  ID_R3 = 'file holds the tree root';
  ID_R4 = 'stdout names the file and does not carry the tree';
  ID_R5 = 'POSITIVE CONTROL: without --output the tree is on stdout';
  ID_L1 = 'purge-locals refused (exit 2)';
  ID_L2 = 'refusal names purge-locals';
  ID_L3 = 'POSITIVE CONTROL: index still says "ERROR: index:"';
  ID_W1 = 'warm-rule-cache wrote its cache file';
  ID_W2 = 'dead writer''s .tmp file is gone';
  ID_W3 = 'POSITIVE CONTROL: a live pid''s .tmp file is kept';
  ID_S1 = 'fixture: three databases built';
  ID_S2 = 'serve names the database it uses';
  ID_S3 = 'serve does not list the other databases as ignored';
  SECS_PER_HOUR = 3600;
  SECS_PER_DAY = 86400;
  STAMP_TOLERANCE_S = 300;
  HALF_DAY_S = 12 * SECS_PER_HOUR;
  SERVE_MS = 30000;
  EXIT_USAGE = 2;
  DB_COUNT = 3;
  MANIFEST = '{ "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },' +
    ' "indexes": { "outDir": "out", "sections": [' +
    ' { "name": "SecAlpha", "db": "alpha.sqlite", "include": ["alpha"] },' +
    ' { "name": "SecBeta", "db": "beta.sqlite", "include": ["beta"] },' +
    ' { "name": "SecGamma", "db": "gamma.sqlite", "include": ["gamma"] } ] } }';

/// <summary>Stdout and stderr of a run joined (the runners' 2>&1).</summary>
function Both(pFx: TC4Fx; const pArgs: array of string; out pExit: Integer): string;
begin
  var R: TDLProcResult:= TS2.Go(pFx, pArgs);
  pExit:= R.ExitCode;
  Result:= R.StdOut + R.StdErr;
end;

/// <summary>Seconds between the stamp (today's date + the log's HH:MM:SS) and the nearest of pBefore / pAfter, folded across midnight like the runner.</summary>
function StampOffset(const pLog: string; pBefore, pAfter: TDateTime): Double;
begin
  var M: TMatch:= TRegEx.Match(pLog, 'stage: \S+ -- started (\d\d):(\d\d):(\d\d)');
  var Stamp: TDateTime:= DateOf(pBefore) + EncodeTime(StrToInt(M.Groups[1].Value), StrToInt(M.Groups[2].Value), StrToInt(M.Groups[3].Value), 0);
  Result:= Min(Abs(SecondSpan(Stamp, pBefore)), Abs(SecondSpan(Stamp, pAfter)));
  if Result > HALF_DAY_S then
    Result:= SECS_PER_DAY - Result;
end;

/// <summary>Starts and waits out a short-lived child so its pid is certainly dead afterwards.</summary>
function DeadPid(pFx: TC4Fx): Cardinal;
begin
  var C: TS4Proc:= TS4Proc.Create(TPath.Combine(GetEnvironmentVariable('WINDIR'), 'System32\cmd.exe'), ['/c', 'exit'], pFx.Work, False);
  try
    Result:= C.Pid;
    C.WaitExit(SERVE_MS);
  finally
    C.Free;
  end;
  TS4Proc.WaitGone(Result, SERVE_MS);
end;

procedure TDLT4fs6Cli141FollowupsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs6c1');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  TDirectory.CreateDirectory(Fx.P('cache'));
  var OldCacheDir: string:= GetEnvironmentVariable('DRAGLINT_RULE_CACHE_DIR');
  TS4.SetEnv('DRAGLINT_RULE_CACHE_DIR', Fx.P('cache'));
  try
    Fx.Put('src\ua.pas', 'unit ua;'#10'interface'#10'procedure Pa;'#10'implementation'#10'procedure Pa; begin end;'#10'end.'#10);
    var Src: string:= Fx.P('src');
    var Db: string:= TT4fDb.Guard(Fx.P('p.sqlite'));
    var Code: Integer;
    // DST-LOGSTAMP (also builds the index)
    var Before: TDateTime:= Now;
    var Log: string:= Both(Fx, ['index', Src, '--db', Db], Code);
    var After: TDateTime:= Now;
    var Hit: Boolean:= TS6.Has(Log, 'stage: \S+ -- started \d\d:\d\d:\d\d');
    FRec.Add(ID_D1, Hit, Log);
    if Hit then
    begin
      var Off: Double:= StampOffset(Log, Before, After);
      FRec.Add(ID_D2, Off < STAMP_TOLERANCE_S, Format('off by %.0f s', [Off]));
    end;
    // REVCT-OUTPUT
    var Tree: string:= Fx.P('tree.txt');
    var Out1: string:= Both(Fx, ['reverse-calltree', '--qname', 'Pa', '--db', Db, '--output', Tree], Code);
    FRec.Add(ID_R1, Code = 0, 'exit=' + IntToStr(Code) + ' stdout=[' + Out1.Trim + ']');
    FRec.Add(ID_R2, TFile.Exists(Tree));
    var FileText: string:= (if TFile.Exists(Tree) then TFile.ReadAllText(Tree) else '');
    FRec.Add(ID_R3, FileText.Contains('Pa'), FileText);
    FRec.Add(ID_R4, Out1.Contains(Tree) and not TS6.Has(Out1, '(?m)^ua\.Pa'), Out1);
    FRec.Add(ID_R5, Both(Fx, ['reverse-calltree', '--qname', 'Pa', '--db', Db], Code).Contains('Pa'));
    // LOCK-TEXT
    var Lock: TFileStream:= TFileStream.Create(Db + '.indexing.lock', fmCreate or fmShareExclusive);
    try
      var E1: string:= Both(Fx, ['purge-locals', '--db', Db], Code);
      FRec.Add(ID_L1, Code = EXIT_USAGE, 'exit=' + IntToStr(Code));
      FRec.Add(ID_L2, E1.Contains('ERROR: purge-locals:'), E1.Trim);
      var E2: string:= Both(Fx, ['index', Src, '--db', Db], Code);
      FRec.Add(ID_L3, E2.Contains('ERROR: index:'), E2.Trim);
    finally
      Lock.Free;
    end;
    // WARM-TMP
    Both(Fx, ['warm-rule-cache', '--db', Db], Code);
    var Cached: TArray<string>:= TDirectory.GetFiles(Fx.P('cache'), 'rules-*.json');
    FRec.Add(ID_W1, Length(Cached) > 0);
    if Length(Cached) > 0 then
    begin
      var DeadTmp: string:= Cached[0] + '.tmp-' + IntToStr(DeadPid(Fx));
      var LiveTmp: string:= Cached[0] + '.tmp-' + IntToStr(GetCurrentProcessId);
      TFile.WriteAllText(DeadTmp, 'x');
      TFile.WriteAllText(LiveTmp, 'x');
      Both(Fx, ['warm-rule-cache', '--db', Db], Code);
      FRec.Add(ID_W2, not TFile.Exists(DeadTmp));
      FRec.Add(ID_W3, TFile.Exists(LiveTmp));
    end;
    // SERVE-ALLDBS
    for var N: string in ['alpha', 'beta', 'gamma'] do
      Fx.Put('serve\' + N + '\u' + N + '.pas', 'unit u' + N + ';'#10'interface'#10'implementation'#10'end.'#10);
    Fx.Put('serve\.drag-lint.json', MANIFEST);
    var Sw: string:= Fx.P('serve');
    TDLProcess.Run(TS2.Exe, ['index', '--all', '--config', Sw + '\.drag-lint.json', '--jobs', '1'], Sw, SERVE_MS * 6);  // dl:ok magic-literal@db6e -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var Built: TArray<string>:= (if TDirectory.Exists(Sw + '\out') then TDirectory.GetFiles(Sw + '\out', '*.sqlite') else nil);
    FRec.Add(ID_S1, Length(Built) = DB_COUNT, 'built=' + IntToStr(Length(Built)));
    var Sv: TDLProcResult:= TT4fRpc.RunText(TS2.Exe, ['serve'], '', Sw, SERVE_MS);
    var Se: string:= Sv.StdErr;
    FRec.Add(ID_S2, TS6.Has(Se, '(?s)NOTE -- no --db given.*FIRST'), Se);
    FRec.Add(ID_S3, not Se.Contains('ignored:'), Se);
  finally
    TS4.SetEnv('DRAGLINT_RULE_CACHE_DIR', OldCacheDir);
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs6Cli141FollowupsTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6Cli141FollowupsTest.T1Cli141FollowupsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1Cli141FollowupsCheck', [ID_D1, ID_D2, ID_R1, ID_R2, ID_R3, ID_R4, ID_R5, ID_L1, ID_L2, ID_L3, ID_W1, ID_W2, ID_W3, ID_S1, ID_S2, ID_S3]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6Cli141FollowupsTest);

end.
