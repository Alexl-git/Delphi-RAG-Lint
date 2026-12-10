unit DLT.T4fs18.V156Hb4;

/// <summary>Twin of run_v156_HB4.ps1: the verb `happens-before --a &lt;event&gt; --b &lt;event&gt;` (G-56) and its preset `randomize`. The fixture tests\fixtures\v156-hb4 (main: one unit, one routine per case; rnd-yes / rnd-no / rnd-may: one unit each) is indexed into scratch DBs and asked with --json. The cases come in families that differ by ONE construct and must give DIFFERENT verdicts (write / call / site events, the preset, exit codes 0 YES / 1 NO or MAY / 2 usage / 3 unknown flag, the text output and --help).</summary>
/// <remarks>37 checks as the runner (1:1, the preset loop of three expanded). The runner's -BaseExe arm (the engine without the lane must not know the verb) is the SKIP arm "BASE the engine without the lane does not know the verb": it runs only when DLTESTER_V156_BASE_EXE names a base engine, else the test passes with a SKIP note. Every engine call is a spawned process on scratch DBs. Category T4fs18.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.Generics.Collections,
  System.JSON,
  DLT.T2c4.Common;

type
  /// <summary>One `happens-before` answer: exit code, stdout, stderr and the parsed JSON (nil when stdout holds none).</summary>
  /// <remarks>Owns its JSON value.</remarks>
  TH4Ans = class
  strict private
    FRc: Integer;
    FOutText: string;
    FOutCount: Integer;
    FErr: string;
    FJ: TJSONValue;
  public
    /// <summary>Frees the JSON value.</summary>
    destructor Destroy; override;
    /// <summary>Exit code of the verb.</summary>
    property Rc: Integer read FRc write FRc;
    /// <summary>The stdout as PowerShell lines joined with LF.</summary>
    property OutText: string read FOutText write FOutText;
    /// <summary>The number of stdout lines.</summary>
    property OutCount: Integer read FOutCount write FOutCount;
    /// <summary>The raw stderr.</summary>
    property Err: string read FErr write FErr;
    /// <summary>The parsed stdout JSON, or nil.</summary>
    property J: TJSONValue read FJ write FJ;
  end;

  /// <summary>run_v156_HB4.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18V156Hb4Test = class
  strict private
    FRec: TC4Rec;
    FSkipBase: Boolean;
    FFx: TC4Fx;
    FExe: string;
    FHold: TObjectList<TH4Ans>;
    function Ask(const pEngine: string; const pArgs: array of string): TH4Ans;
    procedure CheckVerdict(const pName: string; pAns: TH4Ans; const pVerdict, pReason, pMethod: string);
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S18Hb4Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs18.H3Common;

const
  BaseId = 'BASE the engine without the lane does not know the verb';
  BaseEnv = 'DLTESTER_V156_BASE_EXE';
  RcNo = 1;
  RcUsage = 2;
  RcUnknownFlag = 3;
  FxGroup = 'tests\fixtures\v156-hb4';
  Presets: array[0..2, 0..3] of string = (
    ('rnd-yes', 'YES', '', 'P1 Randomize then Random in one routine'),
    ('rnd-no', 'NO', 'a-never-happens', 'P2 Random without any Randomize'),
    ('rnd-may', 'MAY', 'a-in-other-routine', 'P3 Randomize and Random in two unordered routines'));

destructor TH4Ans.Destroy;
begin
  FJ.Free;
  inherited;
end;

function TDLT4fs18V156Hb4Test.Ask(const pEngine: string; const pArgs: array of string): TH4Ans;
begin
  Result:= TH4Ans.Create;
  FHold.Add(Result);
  var A: TArray<string>:= ['happens-before'];
  for var S: string in pArgs do
    A:= A + [S];
  var R: TDLProcResult:= TH3.Go(FFx, pEngine, A);
  Result.Rc:= R.ExitCode;
  Result.OutText:= TH3.LfJoin(R.StdOut);
  Result.OutCount:= Length(TH3.Lines(R.StdOut));
  Result.Err:= R.StdErr;
  if R.StdOut.Trim <> '' then
    Result.J:= TH3.ParseJson(R.StdOut);
end;

procedure TDLT4fs18V156Hb4Test.CheckVerdict(const pName: string; pAns: TH4Ans; const pVerdict, pReason, pMethod: string);
begin
  var V: string:= if pAns.J <> nil then TH3.StrOf(TH3.Get(pAns.J, 'verdict')) else '(no JSON)';
  var WantRc: Integer:= if pVerdict = 'YES' then 0 else RcNo;
  var Ok: Boolean:= TH3.Eq(V, pVerdict) and (pAns.Rc = WantRc);
  if pReason <> '' then
    Ok:= Ok and TH3.ArrContains(TH3.Get(pAns.J, 'reasons'), pReason);
  if pMethod <> '' then
    Ok:= Ok and TH3.ArrContains(TH3.Get(pAns.J, 'methods'), pMethod);
  FRec.Add(pName, Ok, 'verdict=' + V + ' rc=' + IntToStr(pAns.Rc) + ' reasons=[' + TH3.ArrJoin(TH3.Get(pAns.J, 'reasons'), ',') + '] methods=['
    + TH3.ArrJoin(TH3.Get(pAns.J, 'methods'), ',') + '] (want ' + pVerdict + ' rc=' + IntToStr(WantRc) + ' ' + pReason + ' ' + pMethod + ') ' + pAns.Err.Trim);
end;

procedure TDLT4fs18V156Hb4Test.SetupFixture;  // dl:ok cyclomatic-complexity@df30 -- REVIEWED 2026-12-09 DTEST4F: the runner script ported 1:1 (one setup routine, ported check conditions)
begin
  FRec:= TC4Rec.Create;
  var Base: string:= GetEnvironmentVariable(BaseEnv);
  FSkipBase:= (Base = '') or not TFile.Exists(Base);
  FHold:= TObjectList<TH4Ans>.Create(True);
  FFx:= TC4Fx.Create('t4fs18-hb4');
  FExe:= TT3.Exe;
  var LaneIndex: TFunc<string, TArray<string>>:= function(pFolder: string): TArray<string>
    begin
      var Dir: string:= 'fx-' + pFolder;
      FFx.CopyFixture(FxGroup + '\' + pFolder, Dir);
      var Db: string:= FFx.P('hb4-' + pFolder + '.sqlite');
      var Ix: TDLProcResult:= TH3.Index(FFx, FExe, FFx.P(Dir), Db);
      Result:= [IntToStr(Ix.ExitCode), Db, FFx.P(Dir)];
    end;

  // ---- index ----
  var Main: TArray<string>:= LaneIndex('main');
  FRec.Add('I0 the main fixture indexes', (Main[0] = '0') and TFile.Exists(Main[1]), 'rc=' + Main[0]);
  var Db: string:= Main[1];
  var UnitPath: string:= TPath.Combine(Main[2], 'uHb4.pas');

  // ---- V: vacuity ----
  var Ext: TH3Table:= TH3.Table(FFx, FExe, Db, 'SELECT r.kind, r.symbol_id FROM refs r WHERE r.name_text = ''ExtFill''', '1000');
  try
    var Resolved: Integer:= 0;
    for var R: TH3Row in Ext.All do
      if TH3.Cell(R, 'symbol_id') <> H3_NULL then
        Inc(Resolved);
    FRec.Add('V1 the index holds two UNRESOLVED ExtFill refs', (Ext.Count = 2) and (Resolved = 0), 'rows=' + IntToStr(Ext.Count));
  finally
    Ext.Free;
  end;

  var AskVar: TFunc<string, TH4Ans>:= function(pName: string): TH4Ans
    begin
      Result:= Ask(FExe, ['--a', 'write:uHb4.' + pName, '--b', 'read:uHb4.' + pName, '--db', TT4fDb.Guard(Db), '--json']);
    end;
  var AskCall: TFunc<string, string, TH4Ans>:= function(pA, pB: string): TH4Ans
    begin
      Result:= Ask(FExe, ['--a', 'call:uHb4.' + pA, '--b', 'call:uHb4.' + pB, '--db', TT4fDb.Guard(Db), '--json']);
    end;

  // ---- W: write / read ----
  var W1: TH4Ans:= AskVar('GFwd');
  CheckVerdict('W1 write then read in one routine', W1, 'YES', '', 'same-routine');
  FRec.Add('W1 the answer is proven and names both events', (W1.J <> nil) and TH3.IsTrue(TH3.Get(W1.J, 'proven'))  // dl:ok boolean-expression-complexity@f4af -- REVIEWED 2026-12-09 DTEST4F: the runner script ported 1:1 (one setup routine, ported check conditions)
    and TH3.Eq(TH3.StrOf(TH3.Path(W1.J, ['a', 'event'])), 'write:uHb4.GFwd') and TH3.Eq(TH3.StrOf(TH3.Path(W1.J, ['b', 'event'])), 'read:uHb4.GFwd')
    and (TH3.ArrCount(TH3.Path(W1.J, ['a', 'sites'])) = 1) and (TH3.ArrCount(TH3.Path(W1.J, ['b', 'sites'])) = 1));
  CheckVerdict('W2 read then write (reversed)', AskVar('GRev'), 'NO', 'b-first', '');
  var W3: TH4Ans:= AskVar('GUnk');
  CheckVerdict('W3 across an unresolved call', W3, 'MAY', 'a-site-uncertain', '');
  FRec.Add('W3 is not proven', (W3.J <> nil) and TH3.IsFalse(TH3.Get(W3.J, 'proven')));
  CheckVerdict('W4 read, then the unresolved call', AskVar('GUnkAfter'), 'NO', 'b-first', '');
  CheckVerdict('W5 write under a condition', AskVar('GBr'), 'MAY', 'a-not-on-every-path', '');
  CheckVerdict('W6 write inside a callee that always performs it', AskVar('GVia'), 'YES', '', 'callee');
  CheckVerdict('W7 read inside a callee called after the write', AskVar('GCaller'), 'YES', '', 'callers');
  CheckVerdict('W8 nothing writes it', AskVar('GNever'), 'NO', 'a-never-happens', '');
  CheckVerdict('D1 initialization section: answered by the check-init solver', AskVar('GInit'), 'YES', '', 'check-init');

  // ---- C: call ----
  CheckVerdict('C1 Open1 then Work1', AskCall('Open1', 'Work1'), 'YES', '', 'same-routine');
  CheckVerdict('C2 Work2 then Open2 (reversed)', AskCall('Open2', 'Work2'), 'NO', 'b-first', '');
  CheckVerdict('C3 Open3 under a condition', AskCall('Open3', 'Work3'), 'MAY', 'a-not-on-every-path', '');

  // ---- S: site ----
  var Lines: TArray<string>:= TFile.ReadAllLines(UnitPath);
  var First: Integer:= 0;
  var Second: Integer:= 0;
  for var I: Integer:= 0 to High(Lines) do
  begin
    if TH3.Rx(Lines[I], '\{SITE-FIRST\}') then
      First:= I + 1;
    if TH3.Rx(Lines[I], '\{SITE-SECOND\}') then
      Second:= I + 1;
  end;
  FRec.Add('S0 the site markers are in the fixture', (First > 0) and (Second = First + 1), 'first=' + IntToStr(First) + ' second=' + IntToStr(Second));
  CheckVerdict('S1 site first -> second', Ask(FExe, ['--a', 'site:uHb4.pas:' + IntToStr(First), '--b', 'site:uHb4.pas:' + IntToStr(Second), '--db', TT4fDb.Guard(Db), '--json']), 'YES', '', 'same-routine');
  CheckVerdict('S2 site second -> first (reversed)', Ask(FExe, ['--a', 'site:uHb4.pas:' + IntToStr(Second), '--b', 'site:uHb4.pas:' + IntToStr(First), '--db', TT4fDb.Guard(Db), '--json']), 'NO', 'b-first', '');
  CheckVerdict('S3 mixed kinds: write:GFwd before the site of its read', Ask(FExe, ['--a', 'write:uHb4.GFwd', '--b', 'call:uHb4.Sink', '--db', TT4fDb.Guard(Db), '--json']), 'MAY', '', '');

  // ---- P: preset randomize ----

  for var K: Integer:= 0 to High(Presets) do
  begin
    var Ix: TArray<string>:= LaneIndex(Presets[K, 0]);
    var A: TH4Ans:= Ask(FExe, ['--preset', 'randomize', '--db', TT4fDb.Guard(Ix[1]), '--json']);
    CheckVerdict(Presets[K, 3], A, Presets[K, 1], Presets[K, 2], '');
    FRec.Add(Presets[K, 3].Substring(0, 2) + ' the answer names the preset and its two events', (A.J <> nil) and TH3.Eq(TH3.StrOf(TH3.Get(A.J, 'preset')), 'randomize')
      and TH3.Eq(TH3.StrOf(TH3.Path(A.J, ['a', 'event'])), 'extcall:Randomize') and TH3.Eq(TH3.StrOf(TH3.Path(A.J, ['b', 'event'])), 'extcall:Random'));
  end;

  // ---- X: usage and exit codes ----
  var X: TH4Ans:= Ask(FExe, ['--b', 'read:uHb4.GFwd', '--db', TT4fDb.Guard(Db)]);
  FRec.Add('X1 --a missing -> exit 2, nothing on stdout', (X.Rc = RcUsage) and (X.OutCount = 0) and TH3.Rx(X.Err, '--a'), 'rc=' + IntToStr(X.Rc));
  X:= Ask(FExe, ['--a', 'frob:uHb4.GFwd', '--b', 'read:uHb4.GFwd', '--db', TT4fDb.Guard(Db)]);
  FRec.Add('X2 unknown event kind -> exit 2, names the kinds', (X.Rc = RcUsage) and TH3.Rx(X.Err, 'write:') and TH3.Rx(X.Err, 'site:'), 'rc=' + IntToStr(X.Rc));
  X:= Ask(FExe, ['--a', 'write:uHb4.GNoSuch', '--b', 'read:uHb4.GFwd', '--db', TT4fDb.Guard(Db)]);
  FRec.Add('X3 unknown target -> exit 2', (X.Rc = RcUsage) and (X.OutCount = 0), 'rc=' + IntToStr(X.Rc) + ' ' + X.Err.Trim);
  X:= Ask(FExe, ['--preset', 'no-such-preset', '--db', TT4fDb.Guard(Db)]);
  FRec.Add('X4 unknown preset -> exit 2, lists randomize', (X.Rc = RcUsage) and TH3.Rx(X.Err, 'randomize'), 'rc=' + IntToStr(X.Rc));
  X:= Ask(FExe, ['--preset', 'randomize', '--a', 'write:uHb4.GFwd', '--db', TT4fDb.Guard(Db)]);
  FRec.Add('X5 --preset with --a -> exit 2', X.Rc = RcUsage, 'rc=' + IntToStr(X.Rc));
  X:= Ask(FExe, ['--a', 'write:uHb4.GFwd', '--b', 'read:uHb4.GFwd', '--db', TT4fDb.Guard(Db), '--frobnicate']);
  FRec.Add('X6 unknown flag -> exit 3', (X.Rc = RcUnknownFlag) and TH3.Rx(X.Err, 'frobnicate'), 'rc=' + IntToStr(X.Rc));
  X:= Ask(FExe, ['--a', 'write:uHb4.GFwd', '--b', 'read:uHb4.GFwd', '--db', TT4fDb.Guard(FFx.P('missing.sqlite'))]);
  FRec.Add('X7 missing --db file -> exit 2', (X.Rc = RcUsage) and (X.OutCount = 0), 'rc=' + IntToStr(X.Rc));
  X:= Ask(FExe, ['--a', 'call:uHb4.NoSuchRoutine', '--b', 'call:uHb4.Work1', '--db', TT4fDb.Guard(Db)]);
  FRec.Add('X8 call: of a routine the index does not hold -> exit 2, points at extcall:', (X.Rc = RcUsage) and TH3.Rx(X.Err, 'extcall:'), 'rc=' + IntToStr(X.Rc));

  // ---- T: text and help ----
  var T: TH4Ans:= Ask(FExe, ['--a', 'write:uHb4.GFwd', '--b', 'read:uHb4.GFwd', '--db', TT4fDb.Guard(Db)]);
  FRec.Add('T1 text: header, verdict line, one B row', (T.Rc = 0) and TH3.Rx(T.OutText, '(?m)^happens-before\s') and TH3.Rx(T.OutText, '(?m)^verdict\s+YES')
    and TH3.Rx(T.OutText, 'uHb4\.pas:\d+:\d+'));
  T:= Ask(FExe, ['--a', 'write:uHb4.GUnk', '--b', 'read:uHb4.GUnk', '--db', TT4fDb.Guard(Db)]);
  FRec.Add('T2 text of a MAY names the unresolved call site', (T.Rc = RcNo) and TH3.Rx(T.OutText, '(?m)^verdict\s+MAY') and TH3.Rx(T.OutText, 'ExtFill'));
  var H: TH4Ans:= Ask(FExe, ['--help']);
  FRec.Add('T3 --help prints the usage with every event kind and the preset', (H.Rc = 0) and TH3.Rx(H.OutText, '--a') and TH3.Rx(H.OutText, 'extcall:') and TH3.Rx(H.OutText, 'randomize'),
    'rc=' + IntToStr(H.Rc));

  // the runner's -BaseExe arm: the engine without the lane does not know the verb (SKIP arm without a base engine)
  if not FSkipBase then
  begin
    var B: TH4Ans:= Ask(Base, ['--a', 'write:GFwd', '--b', 'read:GFwd', '--db', TT4fDb.Guard(FFx.P('none.sqlite')), '--json']);
    FRec.Add(BaseId, (B.Rc <> 0) and (B.Rc <> RcNo) and (B.J = nil) and TH3.Rx(B.Err, 'not built|[Uu]nknown'), 'rc=' + IntToStr(B.Rc) + ' ' + B.Err.Trim);
  end;
end;

procedure TDLT4fs18V156Hb4Test.TearDownFixture;
begin
  FHold.Free;
  FFx.Free;
  FRec.Free;
end;

procedure TDLT4fs18V156Hb4Test.T1S18Hb4Check(const pId: string);
begin
  if FSkipBase and (pId = BaseId) then
  begin
    Assert.Pass('SKIP ' + BaseId + ' (' + BaseEnv + ' names no base engine: the runner''s -BaseExe arm)');
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18Hb4Check', [BaseId, 'I0 the main fixture indexes', 'V1 the index holds two UNRESOLVED ExtFill refs', 'W1 write then read in one routine',
    'W1 the answer is proven and names both events', 'W2 read then write (reversed)', 'W3 across an unresolved call', 'W3 is not proven', 'W4 read, then the unresolved call',
    'W5 write under a condition', 'W6 write inside a callee that always performs it', 'W7 read inside a callee called after the write', 'W8 nothing writes it',
    'D1 initialization section: answered by the check-init solver', 'C1 Open1 then Work1', 'C2 Work2 then Open2 (reversed)', 'C3 Open3 under a condition',
    'S0 the site markers are in the fixture', 'S1 site first -> second', 'S2 site second -> first (reversed)', 'S3 mixed kinds: write:GFwd before the site of its read',
    'P1 Randomize then Random in one routine', 'P1 the answer names the preset and its two events', 'P2 Random without any Randomize',
    'P2 the answer names the preset and its two events', 'P3 Randomize and Random in two unordered routines', 'P3 the answer names the preset and its two events',
    'X1 --a missing -> exit 2, nothing on stdout', 'X2 unknown event kind -> exit 2, names the kinds', 'X3 unknown target -> exit 2', 'X4 unknown preset -> exit 2, lists randomize',
    'X5 --preset with --a -> exit 2', 'X6 unknown flag -> exit 3', 'X7 missing --db file -> exit 2', 'X8 call: of a routine the index does not hold -> exit 2, points at extcall:',
    'T1 text: header, verdict line, one B row', 'T2 text of a MAY names the unresolved call site', 'T3 --help prints the usage with every event kind and the preset']);
  TDUnitX.RegisterTestFixture(TDLT4fs18V156Hb4Test);

end.
