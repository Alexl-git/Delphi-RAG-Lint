unit DLT.T2l1.Hb;

/// <summary>Twins of the 1.56 happens-before runners run_v156_HB4, HB5 and HB6: fixture folders are indexed into private DBs and `happens-before --json` is asked; every family of twin cases must give its own verdict, reason and method code.</summary>
/// <remarks>Same expectations as the runners. Stdout and stderr are kept apart (TDLEngine returns both). Partial: the -BaseExe arms (the RED of the original lanes against an older engine) have no twin. Category t2l1.</remarks>

interface

uses
  System.Generics.Collections,
  System.JSON,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The answer of one happens-before call.</summary>
  THbAns = record
    /// <summary>Exit code.</summary>
    Rc: Integer;
    /// <summary>Everything written to stdout.</summary>
    Out: string;
    /// <summary>Everything written to stderr.</summary>
    Err: string;
    /// <summary>The parsed stdout JSON; nil when stdout is no JSON. Owned by the THbCtx that made it.</summary>
    J: TJSONValue;
  end;

  /// <summary>One fixture folder indexed into its own DB.</summary>
  THbIdx = record
    /// <summary>Exit code of the index run.</summary>
    Rc: Integer;
    /// <summary>The DB file.</summary>
    Db: string;
    /// <summary>The copied source folder.</summary>
    Dir: string;
  end;

  /// <summary>Runs fixture indexing and happens-before questions for one twin and records verdict checks.</summary>
  /// <remarks>Owns every parsed answer; the scratch folder belongs to the TC4Fx passed in, which the caller frees after the context.</remarks>
  THbCtx = class
  strict private
    FFx: TC4Fx;
    FRec: TC4Rec;
    FKeep: TObjectList<TJSONValue>;
  public
    /// <summary>Creates a context over a scratch folder and a recorder.</summary>
    /// <param name="pFx">The scratch fixture folder; not owned.</param>
    /// <param name="pRec">The recorder the checks go to; not owned.</param>
    constructor Create(pFx: TC4Fx; pRec: TC4Rec);
    /// <summary>Frees the parsed answers.</summary>
    destructor Destroy; override;
    /// <summary>Copies a fixture folder and indexes it.</summary>
    /// <param name="pFixtureRel">Repo-relative fixture root.</param>
    /// <param name="pFolder">Sub folder of the fixture root.</param>
    /// <returns>Index exit code, DB and folder.</returns>
    function Index(const pFixtureRel, pFolder: string): THbIdx;
    /// <summary>Runs `happens-before` with the arguments.</summary>
    /// <param name="pArgs">Arguments after the verb.</param>
    /// <returns>Exit code, stdout, stderr and the parsed JSON.</returns>
    function Ask(const pArgs: array of string): THbAns;
    /// <summary>Records one verdict check: verdict, exit code, optional reason / method code and question.</summary>
    /// <param name="pId">Check id.</param>
    /// <param name="pAns">The answer.</param>
    /// <param name="pVerdict">YES, NO or MAY; the exit code must be 0 for YES, else 1.</param>
    /// <param name="pReason">Wanted reason code, or empty.</param>
    /// <param name="pMethod">Wanted method code, or empty.</param>
    /// <param name="pQuestion">Wanted question key, or empty for any.</param>
    procedure Verdict(const pId: string; const pAns: THbAns; const pVerdict: string; const pReason: string = ''; const pMethod: string = ''; const pQuestion: string = '');
  end;

  /// <summary>run_v156_HB4.ps1 twin: write / call / site events and the randomize preset, exit codes, text and help.</summary>
  [TestFixture]
  [Category('t2l1')]
  TDLT2l1Hb4Test = class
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
    procedure L1Hb4Check(const pId: string);
  end;

  /// <summary>run_v156_HB5.ps1 twin: program order, the before-app-run and format-settings presets, the call-graph pre-check.</summary>
  [TestFixture]
  [Category('t2l1')]
  TDLT2l1Hb5Test = class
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
    procedure L1Hb5Check(const pId: string);
  end;

  /// <summary>run_v156_HB6.ps1 twin: the in-force question and the use-after-free, lock-held-when and finalization presets.</summary>
  [TestFixture]
  [Category('t2l1')]
  TDLT2l1Hb6Test = class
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
    procedure L1Hb6Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.TwinKit;

const
  ExitUsage = 2;
  ExitUnknownFlag = 3;
  ExitNotYes = 1;

/// <summary>The text of a JSON value at a dotted path; empty when it is missing.</summary>
function JText(pJ: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  if pJ = nil then
    Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if V <> nil then
    Result:= V.Value;
end;

/// <summary>Whether the array at a path holds a string item.</summary>
function ArrHas(pJ: TJSONValue; const pPath, pItem: string): Boolean;
begin
  Result:= False;
  if pJ = nil then
    Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if E.Value = pItem then
        Exit(True);
end;

/// <summary>Number of items of the array at a path; 0 when it is missing.</summary>
function ArrLen(pJ: TJSONValue; const pPath: string): Integer;
begin
  Result:= 0;
  if pJ = nil then
    Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if V is TJSONArray then
    Result:= TJSONArray(V).Count;
end;

/// <summary>The judged entries that carry proven = true.</summary>
function ProvenJudged(pJ: TJSONValue): TArray<TJSONValue>;
begin
  Result:= nil;
  if pJ = nil then
    Exit;
  var V: TJSONValue:= pJ.FindValue('judged');
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if JText(E, 'proven') = 'true' then
        Result:= Result + [E];
end;

/// <summary>Number of judged entries whose "why" matches a pattern.</summary>
function JudgedWhy(pJ: TJSONValue; const pPattern: string): Integer;
begin
  Result:= 0;
  if pJ = nil then
    Exit;
  var V: TJSONValue:= pJ.FindValue('judged');
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if TRegEx.IsMatch(JText(E, 'why'), pPattern) then
        Inc(Result);
end;

/// <summary>Whether every flag is true.</summary>
function AllOf(const pFlags: array of Boolean): Boolean;
begin
  Result:= True;
  for var F: Boolean in pFlags do
    Result:= Result and F;
end;

/// <summary>Whether the text matches a pattern on any line.</summary>
function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roMultiLine]);
end;

/// <summary>The first line of a text, trimmed.</summary>
function FirstLine(const pText: string): string;
begin
  var P: Integer:= pText.IndexOfAny([#10, #13]);
  Result:= (if P < 0 then pText else pText.Substring(0, P)).Trim;
end;

constructor THbCtx.Create(pFx: TC4Fx; pRec: TC4Rec);
begin
  inherited Create;
  FFx:= pFx;
  FRec:= pRec;
  FKeep:= TObjectList<TJSONValue>.Create(True);
end;

destructor THbCtx.Destroy;
begin
  FKeep.Free;
  inherited Destroy;
end;

function THbCtx.Index(const pFixtureRel, pFolder: string): THbIdx;
begin
  Result.Dir:= FFx.P('fx-' + pFolder);
  Result.Db:= FFx.P('hb-' + pFolder + '.sqlite');
  FFx.CopyFixture(pFixtureRel + '\' + pFolder, 'fx-' + pFolder);
  Result.Rc:= TTwinKit.Eng(FFx, ['index', Result.Dir, '--db', Result.Db]).ExitCode;
end;

function THbCtx.Ask(const pArgs: array of string): THbAns;
begin
  var A: TArray<string>:= ['happens-before'];
  for var S: string in pArgs do
    A:= A + [S];
  var R: TDLRunResult:= TTwinKit.Eng(FFx, A);
  Result.Rc:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.Err:= R.StdErr;
  Result.J:= nil;
  var B: Integer:= R.StdOut.IndexOf('{');
  if B >= 0 then
    Result.J:= TJSONObject.ParseJSONValue(R.StdOut.Substring(B));
  if Result.J <> nil then
    FKeep.Add(Result.J);
end;

procedure THbCtx.Verdict(const pId: string; const pAns: THbAns; const pVerdict, pReason, pMethod, pQuestion: string);
begin
  var V: string:= (if pAns.J <> nil then JText(pAns.J, 'verdict') else '(no JSON)');
  var WantRc: Integer:= (if pVerdict = 'YES' then 0 else ExitNotYes);
  var Ok: Boolean:= (V = pVerdict) and (pAns.Rc = WantRc);
  if pQuestion <> '' then
    Ok:= Ok and (JText(pAns.J, 'question') = pQuestion);
  if pReason <> '' then
    Ok:= Ok and ArrHas(pAns.J, 'reasons', pReason);
  if pMethod <> '' then
    Ok:= Ok and ArrHas(pAns.J, 'methods', pMethod);
  FRec.Add(pId, Ok, Format('verdict=%s rc=%d (want %s rc=%d reason %s method %s) %s', [V, pAns.Rc, pVerdict, WantRc, pReason, pMethod, FirstLine(pAns.Err)]));
end;

procedure TDLT2l1Hb4Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2lhb4');
  var Ctx: THbCtx:= THbCtx.Create(Fx, FRec);
  try
    var Main: THbIdx:= Ctx.Index('tests\fixtures\v156-hb4', 'main');
    FRec.Add('I0', (Main.Rc = 0) and TFile.Exists(Main.Db), 'the main fixture did not index: rc=' + IntToStr(Main.Rc));
    var Db: string:= Main.Db;

    // V: vacuity
    var Ext: TTwinRows:= TTwinKit.Sql(Fx, Db, 'SELECT r.kind, r.symbol_id FROM refs r WHERE r.name_text = ''ExtFill''', '1000');
    FRec.Add('V1', (Ext.Count = 2) and (Ext.CountWhere(['symbol_id', '']) = 2), 'the index must hold two UNRESOLVED ExtFill refs; rows=' + IntToStr(Ext.Count));

    // W: write / read
    var AskVar: TFunc<string, THbAns>:=
      function(pName: string): THbAns
      begin
        Result:= Ctx.Ask(['--a', 'write:uHb4.' + pName, '--b', 'read:uHb4.' + pName, '--db', Db, '--json']);
      end;
    var W1: THbAns:= AskVar('GFwd');
    Ctx.Verdict('W1', W1, 'YES', '', 'same-routine');
    FRec.Add('W1b', (JText(W1.J, 'proven') = 'true') and (JText(W1.J, 'a.event') = 'write:uHb4.GFwd') and (JText(W1.J, 'b.event') = 'read:uHb4.GFwd') and (ArrLen(W1.J, 'a.sites') = 1) and (ArrLen(W1.J, 'b.sites') = 1), 'the answer is not proven or does not name both events');
    Ctx.Verdict('W2', AskVar('GRev'), 'NO', 'b-first');
    var W3: THbAns:= AskVar('GUnk');
    Ctx.Verdict('W3', W3, 'MAY', 'a-site-uncertain');
    FRec.Add('W3b', JText(W3.J, 'proven') = 'false', 'W3 must not be proven');
    Ctx.Verdict('W4', AskVar('GUnkAfter'), 'NO', 'b-first');
    Ctx.Verdict('W5', AskVar('GBr'), 'MAY', 'a-not-on-every-path');
    Ctx.Verdict('W6', AskVar('GVia'), 'YES', '', 'callee');
    Ctx.Verdict('W7', AskVar('GCaller'), 'YES', '', 'callers');
    Ctx.Verdict('W8', AskVar('GNever'), 'NO', 'a-never-happens');
    Ctx.Verdict('D1', AskVar('GInit'), 'YES', '', 'check-init');

    // C: call
    var AskCall: TFunc<string, string, THbAns>:=
      function(pA, pB: string): THbAns
      begin
        Result:= Ctx.Ask(['--a', 'call:uHb4.' + pA, '--b', 'call:uHb4.' + pB, '--db', Db, '--json']);
      end;
    Ctx.Verdict('C1', AskCall('Open1', 'Work1'), 'YES', '', 'same-routine');
    Ctx.Verdict('C2', AskCall('Open2', 'Work2'), 'NO', 'b-first');
    Ctx.Verdict('C3', AskCall('Open3', 'Work3'), 'MAY', 'a-not-on-every-path');

    // S: site
    var Lines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Main.Dir, 'uHb4.pas'));
    var First: Integer:= 0;
    var Second: Integer:= 0;
    for var N: Integer:= 0 to High(Lines) do
    begin
      if Lines[N].Contains('{SITE-FIRST}') then
        First:= N + 1;
      if Lines[N].Contains('{SITE-SECOND}') then
        Second:= N + 1;
    end;
    FRec.Add('S0', (First > 0) and (Second = First + 1), Format('first=%d second=%d', [First, Second]));
    Ctx.Verdict('S1', Ctx.Ask(['--a', 'site:uHb4.pas:' + IntToStr(First), '--b', 'site:uHb4.pas:' + IntToStr(Second), '--db', Db, '--json']), 'YES', '', 'same-routine');
    Ctx.Verdict('S2', Ctx.Ask(['--a', 'site:uHb4.pas:' + IntToStr(Second), '--b', 'site:uHb4.pas:' + IntToStr(First), '--db', Db, '--json']), 'NO', 'b-first');
    Ctx.Verdict('S3', Ctx.Ask(['--a', 'write:uHb4.GFwd', '--b', 'call:uHb4.Sink', '--db', Db, '--json']), 'MAY');

    // P: preset randomize
    var Cases: TArray<TArray<string>>:= [['rnd-yes', 'YES', '', 'P1'], ['rnd-no', 'NO', 'a-never-happens', 'P2'], ['rnd-may', 'MAY', 'a-in-other-routine', 'P3']];
    for var C: TArray<string> in Cases do
    begin
      var Ix: THbIdx:= Ctx.Index('tests\fixtures\v156-hb4', C[0]);
      var A: THbAns:= Ctx.Ask(['--preset', 'randomize', '--db', Ix.Db, '--json']);
      Ctx.Verdict(C[3], A, C[1], C[2]);
      FRec.Add(C[3] + 'b', (JText(A.J, 'preset') = 'randomize') and (JText(A.J, 'a.event') = 'extcall:Randomize') and (JText(A.J, 'b.event') = 'extcall:Random'), 'the answer does not name the preset and its two events');
    end;

    // X: usage and exit codes
    var X: THbAns:= Ctx.Ask(['--b', 'read:uHb4.GFwd', '--db', Db]);
    FRec.Add('X1', (X.Rc = ExitUsage) and (Trim(X.Out) = '') and X.Err.Contains('--a'), 'rc=' + IntToStr(X.Rc));
    X:= Ctx.Ask(['--a', 'frob:uHb4.GFwd', '--b', 'read:uHb4.GFwd', '--db', Db]);
    FRec.Add('X2', (X.Rc = ExitUsage) and X.Err.Contains('write:') and X.Err.Contains('site:'), 'rc=' + IntToStr(X.Rc));
    X:= Ctx.Ask(['--a', 'write:uHb4.GNoSuch', '--b', 'read:uHb4.GFwd', '--db', Db]);
    FRec.Add('X3', (X.Rc = ExitUsage) and (Trim(X.Out) = ''), 'rc=' + IntToStr(X.Rc) + ' ' + X.Err.Trim);
    X:= Ctx.Ask(['--preset', 'no-such-preset', '--db', Db]);
    FRec.Add('X4', (X.Rc = ExitUsage) and X.Err.Contains('randomize'), 'rc=' + IntToStr(X.Rc));
    X:= Ctx.Ask(['--preset', 'randomize', '--a', 'write:uHb4.GFwd', '--db', Db]);
    FRec.Add('X5', X.Rc = ExitUsage, 'rc=' + IntToStr(X.Rc));
    X:= Ctx.Ask(['--a', 'write:uHb4.GFwd', '--b', 'read:uHb4.GFwd', '--db', Db, '--frobnicate']);
    FRec.Add('X6', (X.Rc = ExitUnknownFlag) and X.Err.Contains('frobnicate'), 'rc=' + IntToStr(X.Rc));
    X:= Ctx.Ask(['--a', 'write:uHb4.GFwd', '--b', 'read:uHb4.GFwd', '--db', Fx.P('missing.sqlite')]);
    FRec.Add('X7', (X.Rc = ExitUsage) and (Trim(X.Out) = ''), 'rc=' + IntToStr(X.Rc));
    X:= Ctx.Ask(['--a', 'call:uHb4.NoSuchRoutine', '--b', 'call:uHb4.Work1', '--db', Db]);
    FRec.Add('X8', (X.Rc = ExitUsage) and X.Err.Contains('extcall:'), 'rc=' + IntToStr(X.Rc));

    // T: text and help
    var T: THbAns:= Ctx.Ask(['--a', 'write:uHb4.GFwd', '--b', 'read:uHb4.GFwd', '--db', Db]);
    FRec.Add('T1', (T.Rc = 0) and Rx(T.Out, '^happens-before\s') and Rx(T.Out, '^verdict\s+YES') and Rx(T.Out, 'uHb4\.pas:\d+:\d+'), 'text output shape');
    T:= Ctx.Ask(['--a', 'write:uHb4.GUnk', '--b', 'read:uHb4.GUnk', '--db', Db]);
    FRec.Add('T2', (T.Rc = ExitNotYes) and Rx(T.Out, '^verdict\s+MAY') and T.Out.Contains('ExtFill'), 'a MAY must name the unresolved call site');
    T:= Ctx.Ask(['--help']);
    FRec.Add('T3', (T.Rc = 0) and T.Out.Contains('--a') and T.Out.Contains('extcall:') and T.Out.Contains('randomize'), 'rc=' + IntToStr(T.Rc));
  finally
    Ctx.Free;
    Fx.Free;
  end;
end;

procedure TDLT2l1Hb4Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2l1Hb4Test.L1Hb4Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT2l1Hb5Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2lhb5');
  var Ctx: THbCtx:= THbCtx.Create(Fx, FRec);
  try
    var Root: string:= 'tests\fixtures\v156-hb5';
    var Rnd: TArray<string>:= ['--preset', 'randomize'];
    var Bar: TArray<string>:= ['--preset', 'before-app-run', '--a', 'call:uCfg.LoadConfig'];
    var Fs: TArray<string>:= ['--preset', 'format-settings'];
    var Preset: TFunc<string, TArray<string>, THbAns>:=
      function(pFolder: string; pMore: TArray<string>): THbAns
      begin
        var Ix: THbIdx:= Ctx.Index(Root, pFolder);
        Result:= Ctx.Ask(pMore + ['--db', Ix.Db, '--json']);
      end;

    // O: program order
    var Ix1: THbIdx:= Ctx.Index(Root, 'ord-yes');
    var O1: THbAns:= Ctx.Ask(Rnd + ['--db', Ix1.Db, '--json']);
    var V: TTwinRows:= TTwinKit.Sql(Fx, Ix1.Db, 'SELECT r.name_text, r.enclosing_symbol_id FROM refs r WHERE r.name_text = ''Randomize'' AND r.symbol_id IS NULL', '1000');
    FRec.Add('V1', (V.Count = 1) and (V.Cell(0, 'enclosing_symbol_id') = ''), 'the Randomize ref must sit in the program block; rows=' + IntToStr(V.Count));
    Ctx.Verdict('O1', O1, 'YES', '', 'program-order');
    Ctx.Verdict('O2', Preset('ord-no', Rnd), 'NO', 'b-first', 'program-order');
    Ctx.Verdict('O3', Preset('ord-may', Rnd), 'MAY');
    var Ix4: THbIdx:= Ctx.Index(Root, 'ord-init');
    Ctx.Verdict('O4', Ctx.Ask(Rnd + ['--db', Ix4.Db, '--json']), 'YES', '', 'program-order');
    Ctx.Verdict('O5', Preset('ord-init-late', Rnd), 'NO', 'b-first', 'program-order');
    var Dpr: string:= TPath.Combine(Ix1.Dir, 'OrdYes.dpr');
    Ctx.Verdict('O6', Ctx.Ask(['--a', 'site:' + Dpr + ':10', '--b', 'call:uOrdGame.RunGame', '--db', Ix1.Db, '--json']), 'YES', '', 'program-order');
    Ctx.Verdict('O7', Ctx.Ask(['--a', 'call:uOrdGame.RunGame', '--b', 'site:' + Dpr + ':10', '--db', Ix1.Db, '--json']), 'NO', 'b-first', 'program-order');
    Ctx.Verdict('O8', Ctx.Ask(['--a', 'site:' + TPath.Combine(Ix4.Dir, 'uSeed.pas') + ':10', '--b', 'extcall:Random', '--db', Ix4.Db, '--json']), 'YES', '', 'program-order');

    // R: before-app-run
    var Ixr: THbIdx:= Ctx.Index(Root, 'bar-yes');
    var R1: THbAns:= Ctx.Ask(Bar + ['--db', Ixr.Db, '--json']);
    Ctx.Verdict('R1', R1, 'YES', '', 'program-order');
    FRec.Add('R1b', (JText(R1.J, 'preset') = 'before-app-run') and (JText(R1.J, 'b.event') = 'app-run:*') and (ArrLen(R1.J, 'b.sites') = 1), 'b=' + JText(R1.J, 'b.event'));
    Ctx.Verdict('R2', Preset('bar-no', Bar), 'NO', 'b-first', 'program-order');
    Ctx.Verdict('R3', Preset('bar-may', Bar), 'MAY', 'a-not-on-every-path');
    var X: THbAns:= Ctx.Ask(['--preset', 'before-app-run', '--db', Ixr.Db]);
    FRec.Add('R4', (X.Rc = ExitUsage) and X.Err.Contains('--a'), 'rc=' + IntToStr(X.Rc));
    X:= Ctx.Ask(['--preset', 'before-app-run', '--a', 'call:uCfg.LoadConfig', '--b', 'extcall:Random', '--db', Ixr.Db]);
    FRec.Add('R5', X.Rc = ExitUsage, 'rc=' + IntToStr(X.Rc));
    X:= Ctx.Ask(['--preset', 'randomize', '--a', 'call:uCfg.LoadConfig', '--db', Ixr.Db]);
    FRec.Add('R6', (X.Rc = ExitUsage) and X.Err.Contains('both events'), 'rc=' + IntToStr(X.Rc));
    Ctx.Verdict('R7', Ctx.Ask(['--a', 'call:uCfg.LoadConfig', '--b', 'app-run:BarYes', '--db', Ixr.Db, '--json']), 'YES', '', 'program-order');
    X:= Ctx.Ask(['--a', 'call:uCfg.LoadConfig', '--b', 'app-run:NoSuchProgram', '--db', Ixr.Db]);
    FRec.Add('R8', (X.Rc = ExitUsage) and X.Err.Contains('no program'), 'rc=' + IntToStr(X.Rc));
    Ctx.Verdict('R9', Ctx.Ask(['--preset', 'before-app-run', '--a', 'extcall:Randomize', '--db', Ix1.Db, '--json']), 'MAY', 'no-b-site');

    // F: format-settings
    var Ixf: THbIdx:= Ctx.Index(Root, 'fs-yes');
    var F1: THbAns:= Ctx.Ask(Fs + ['--db', Ixf.Db, '--json']);
    V:= TTwinKit.Sql(Fx, Ixf.Db, 'SELECT r.kind, r.symbol_id FROM refs r WHERE r.name_text = ''FormatSettings'' AND r.kind IN (''write'', ''write-through'')', '1000');
    FRec.Add('V2', (V.Count = 1) and (V.Cell(0, 'symbol_id') = ''), 'the index must hold one UNRESOLVED write ref of FormatSettings; rows=' + IntToStr(V.Count));
    Ctx.Verdict('F1', F1, 'YES', '', 'same-routine');
    FRec.Add('F1b', (JText(F1.J, 'a.event') = 'extwrite:FormatSettings') and ArrHas(F1.J, 'limits', 'matched-by-name'), 'a=' + JText(F1.J, 'a.event'));
    Ctx.Verdict('F2', Preset('fs-no', Fs), 'NO', 'a-never-happens');
    Ctx.Verdict('F3', Preset('fs-may', Fs), 'MAY');
    var F4: THbAns:= Ctx.Ask(['--a', 'extwrite:FormatSettings', '--b', 'extcall:StrToFloat, SysUtils.FloatToStr', '--db', Ixf.Db, '--json']);
    Ctx.Verdict('F4', F4, 'YES', '', 'same-routine');
    FRec.Add('F4b', JText(F4.J, 'b.event') = 'extcall:StrToFloat,FloatToStr', 'b=' + JText(F4.J, 'b.event'));
    Ctx.Verdict('F5', Ctx.Ask(['--a', 'extwrite:FormatSettings', '--b', 'extcall:StrToFloat', '--db', Ixf.Db, '--json']), 'MAY', 'no-b-site');

    // K: pre-check
    var K1: THbAns:= Preset('pre', Rnd);
    Ctx.Verdict('K1', K1, 'MAY', 'a-in-other-routine');
    FRec.Add('K1b', ArrHas(K1.J, 'limits', 'pre-check') and (JText(K1.J, 'budget.routines') = '0') and (JudgedWhy(K1.J, '^pre-check') = 1), 'limits / budget of the pre-check answer');
    var K2: THbAns:= Preset('pre-ctl', Rnd);
    Ctx.Verdict('K2', K2, 'YES');
    FRec.Add('K2b', (K2.J <> nil) and not ArrHas(K2.J, 'limits', 'pre-check'), 'the twin must not carry the pre-check limit');

    // T: help
    var H: THbAns:= Ctx.Ask(['--help']);
    FRec.Add('T1', AllOf([(H.Rc = 0), H.Out.Contains('randomize'), H.Out.Contains('before-app-run'), H.Out.Contains('format-settings'), H.Out.Contains('extwrite:'), H.Out.Contains('app-run:'), H.Out.Contains('program-order')]), 'rc=' + IntToStr(H.Rc));
  finally
    Ctx.Free;
    Fx.Free;
  end;
end;

procedure TDLT2l1Hb5Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2l1Hb5Test.L1Hb5Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT2l1Hb6Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2lhb6');
  var Ctx: THbCtx:= THbCtx.Create(Fx, FRec);
  try
    var Root: string:= 'tests\fixtures\v156-hb6';
    var Uaf: THbIdx:= Ctx.Index(Root, 'uaf');
    var Lock: THbIdx:= Ctx.Index(Root, 'lock');
    var Fin: THbIdx:= Ctx.Index(Root, 'fin');
    FRec.Add('V1', (Uaf.Rc = 0) and (Lock.Rc = 0) and (Fin.Rc = 0), Format('rc=%d,%d,%d', [Uaf.Rc, Lock.Rc, Fin.Rc]));

    // U: use-after-free
    var AskUaf: TFunc<string, THbAns>:=
      function(pVar: string): THbAns
      begin
        Result:= Ctx.Ask(['--preset', 'use-after-free', '--a', pVar, '--db', Uaf.Db, '--json']);
      end;
    var U1: THbAns:= AskUaf('uUaf.GA');
    Ctx.Verdict('U1', U1, 'YES', '', 'in-force', 'in-force');
    Ctx.Verdict('U2', AskUaf('uUaf.GB'), 'NO', 'b-never-after-a', 'reassigned-first', 'in-force');
    Ctx.Verdict('U3', AskUaf('uUaf.GC'), 'MAY', 'b-may-run-after-a', '', 'in-force');
    Ctx.Verdict('U4', AskUaf('uUaf.GD'), 'MAY', 'b-may-run-after-a', '', 'in-force');
    Ctx.Verdict('U5', AskUaf('uUaf.GE'), 'NO', 'a-never-happens', '', 'in-force');
    var U6: THbAns:= AskUaf('uUaf.TBox.FItems');
    Ctx.Verdict('U6', U6, 'YES', '', 'in-force', 'in-force');
    FRec.Add('U6b', ArrHas(U6.J, 'limits', 'instance-insensitive'), 'a field answer must carry the limit instance-insensitive');
    Ctx.Verdict('U7', AskUaf('uUaf.TBox.FOther'), 'MAY', 'b-may-run-after-a', '', 'in-force');
    FRec.Add('U8', (JText(U1.J, 'a.event') = 'free:uUaf.GA') and (JText(U1.J, 'b.event') = 'use:uUaf.GA') and (ArrLen(U1.J, 'a.sites') = 1) and (ArrLen(U1.J, 'b.sites') = 1), 'events free:<var> and use:<var>, one site each');
    FRec.Add('U9', ArrHas(U1.J, 'limits', 'aliases-not-followed'), 'the limit aliases-not-followed is missing');
    var U1t: THbAns:= Ctx.Ask(['--preset', 'use-after-free', '--a', 'uUaf.GA', '--db', Uaf.Db]);
    FRec.Add('U10', Rx(U1t.Out, 'verdict\s+YES') and Rx(U1t.Out, 'B\s+uUaf\.pas:\d+:\d+\s+in uUaf\.UafAfter\s+in-force'), 'text output: verdict line and the judged use');
    Ctx.Verdict('U11', AskUaf('uUaf.GF'), 'MAY', 'b-may-run-after-a', '', 'in-force');
    var U12: THbAns:= AskUaf('uUaf.GG');
    Ctx.Verdict('U12', U12, 'MAY', 'b-may-run-after-a', '', 'in-force');
    var Proven: TArray<TJSONValue>:= ProvenJudged(U12.J);
    FRec.Add('U12b', (Length(Proven) = 1) and (JText(Proven[0], 'method') = 'reassigned-first') and (ArrLen(U12.J, 'judged') = 2), 'proven=' + IntToStr(Length(Proven)));

    // L: lock-held-when
    var AskLock: TFunc<string, THbAns>:=
      function(pN: string): THbAns
      begin
        Result:= Ctx.Ask(['--preset', 'lock-held-when', '--a', 'uLock.TAcct.FLock' + pN, '--b', 'write:uLock.TAcct.FBal' + pN, '--db', Lock.Db, '--json']);
      end;
    Ctx.Verdict('L1', AskLock('1'), 'YES', '', 'in-force', 'in-force');
    Ctx.Verdict('L2', AskLock('2'), 'MAY', 'b-may-run-after-a', '', 'in-force');
    Ctx.Verdict('L3', AskLock('3'), 'MAY', 'b-may-run-after-a', '', 'in-force');
    Ctx.Verdict('L4', AskLock('4'), 'NO', 'a-never-happens', '', 'in-force');
    Ctx.Verdict('L5', AskLock('5'), 'MAY', 'b-may-run-after-a', '', 'in-force');

    // F: finalization
    var AskFin: TFunc<string, THbAns>:=
      function(pVar: string): THbAns
      begin
        Result:= Ctx.Ask(['--preset', 'finalization', '--a', 'uFinRes.' + pVar, '--db', Fin.Db, '--json']);
      end;
    Ctx.Verdict('F1', AskFin('GLog'), 'NO', 'b-never-after-a', 'finalization-order', 'in-force');
    Ctx.Verdict('F2', AskFin('GCache'), 'MAY', 'b-may-run-after-a', '', 'in-force');
    Ctx.Verdict('F3', AskFin('GLate'), 'MAY', 'b-may-run-after-a', '', 'in-force');
    Ctx.Verdict('F4', AskFin('GPlain'), 'NO', 'a-never-happens', '', 'in-force');
    Ctx.Verdict('F5', AskFin('GHelper'), 'MAY', 'a-sites-incomplete', '', 'in-force');
    Ctx.Verdict('F6', AskFin('GOrder1'), 'NO', 'b-never-after-a', 'finalization-order', 'in-force');
    Ctx.Verdict('F7', AskFin('GOrder2'), 'MAY', 'b-may-run-after-a', '', 'in-force');

    // X: usage
    var X: THbAns:= Ctx.Ask(['--preset', 'use-after-free', '--db', Uaf.Db]);
    FRec.Add('X1', (X.Rc = ExitUsage) and X.Err.Contains('use-after-free needs --a'), 'rc=' + IntToStr(X.Rc));
    X:= Ctx.Ask(['--preset', 'finalization', '--a', 'write:uFinRes.GLog', '--db', Fin.Db]);
    FRec.Add('X2', (X.Rc = ExitUsage) and X.Err.Contains('variable'), 'rc=' + IntToStr(X.Rc));
    X:= Ctx.Ask(['--preset', 'lock-held-when', '--a', 'uLock.TAcct.FLock1', '--db', Lock.Db]);
    FRec.Add('X3', (X.Rc = ExitUsage) and X.Err.Contains('--b'), 'rc=' + IntToStr(X.Rc));
    X:= Ctx.Ask(['--preset', 'finalization', '--a', 'uUaf.TBox.FItems', '--db', Uaf.Db]);
    FRec.Add('X4', (X.Rc = ExitUsage) and X.Err.Contains('unit variable'), 'rc=' + IntToStr(X.Rc));
    X:= Ctx.Ask(['--a', 'write:uUaf.GA', '--b', 'read:uUaf.GA', '--db', Uaf.Db, '--json']);
    FRec.Add('X5', (X.J <> nil) and (X.J.FindValue('question') = nil) and (JText(X.J, 'verdict') = 'YES'), 'a plain --a / --b question must stay the happens-before question (no "question" key)');
  finally
    Ctx.Free;
    Fx.Free;
  end;
end;

procedure TDLT2l1Hb6Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2l1Hb6Test.L1Hb6Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('L1Hb4Check', ['I0', 'V1', 'W1', 'W1b', 'W2', 'W3', 'W3b', 'W4', 'W5', 'W6', 'W7', 'W8', 'D1', 'C1', 'C2', 'C3', 'S0', 'S1', 'S2', 'S3', 'P1', 'P1b', 'P2', 'P2b', 'P3', 'P3b', 'X1', 'X2', 'X3', 'X4', 'X5', 'X6', 'X7', 'X8', 'T1', 'T2', 'T3']);
  TC4Registry.Add('L1Hb5Check', ['V1', 'O1', 'O2', 'O3', 'O4', 'O5', 'O6', 'O7', 'O8', 'R1', 'R1b', 'R2', 'R3', 'R4', 'R5', 'R6', 'R7', 'R8', 'R9', 'V2', 'F1', 'F1b', 'F2', 'F3', 'F4', 'F4b', 'F5', 'K1', 'K1b', 'K2', 'K2b', 'T1']);
  TC4Registry.Add('L1Hb6Check', ['V1', 'U1', 'U2', 'U3', 'U4', 'U5', 'U6', 'U6b', 'U7', 'U8', 'U9', 'U10', 'U11', 'U12', 'U12b', 'L1', 'L2', 'L3', 'L4', 'L5', 'F1', 'F2', 'F3', 'F4', 'F5', 'F6', 'F7', 'X1', 'X2', 'X3', 'X4', 'X5']);
  TDUnitX.RegisterTestFixture(TDLT2l1Hb4Test);
  TDUnitX.RegisterTestFixture(TDLT2l1Hb5Test);
  TDUnitX.RegisterTestFixture(TDLT2l1Hb6Test);

end.
