unit DLT.T2k1.Flow;

/// <summary>Twins of the 1.56 runners run_v156_FIXFLOW, FPS, FIX2A and G24R: flow-graph rules (function-result-not-set, object-leak), the PByte / Variant false-positive fixes (pchar-arithmetic, concat-in-loop), happens-before check-init plus lock-order-inversion, and member-could-be-private tightening.</summary>
/// <remarks>Same expectations as the runners; run_v156_G24R's last control (the v152 ATLB runner) is a separate runner and is not twinned (PARTIAL). The engine runs in-process, stdout only. Category t2k1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_FIXFLOW.ps1 twin.</summary>
  [TestFixture]
  [Category('t2k1')]
  TDLT2k1FixflowTest = class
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
    procedure K1FixflowCheck(const pId: string);
  end;

  /// <summary>run_v156_FPS.ps1 twin.</summary>
  [TestFixture]
  [Category('t2k1')]
  TDLT2k1FpsTest = class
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
    procedure K1FpsCheck(const pId: string);
  end;

  /// <summary>run_v156_FIX2A.ps1 twin.</summary>
  [TestFixture]
  [Category('t2k1')]
  TDLT2k1Fix2aTest = class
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
    procedure K1Fix2aCheck(const pId: string);
  end;

  /// <summary>run_v156_G24R.ps1 twin (the retired run_v152_ATLB.ps1 control is repointed in-process, see T4fs18).</summary>
  [TestFixture]
  [Category('t2k1')]
  TDLT2k1G24rTest = class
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
    procedure K1G24rCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.TwinKit;

const
  HbCases: array[0..8] of string = ('GVarW', 'MAY', 'var argument', 'GOutW', 'MAY', 'out argument', 'GAsgW', 'YES', 'plain assignment (control)');
  PcharFire = '12,13,39,40,42,44';
  PcharByteLines: array[0..4] of Integer = (36, 51, 52, 53, 54);
  TightMsg = 'strict private|strict protected|could be protected';

/// <summary>The sorted start lines of the findings of one rule.</summary>
function LinesOf(const pAll: TArray<TTwinFind>; const pRule: string): TArray<Integer>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if F.Rule = pRule then
      Result:= Result + [F.Line];
  TArray.Sort<Integer>(Result);
end;

/// <summary>Whether a line number is in the list.</summary>
function InList(const pList: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer in pList do
    if L = pLine then
      Exit(True);
end;

/// <summary>Number of entries of the list equal to a line.</summary>
function CountOf(const pList: TArray<Integer>; pLine: Integer): Integer;
begin
  Result:= 0;
  for var L: Integer in pList do
    if L = pLine then
      Inc(Result);
end;

/// <summary>The comma-joined line numbers (the runner's -join ',').</summary>
function JoinLines(const pList: TArray<Integer>): string;
begin
  Result:= '';
  for var L: Integer in pList do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
end;

/// <summary>1-based numbers of the lines of a file that match a case-insensitive pattern.</summary>
function MarkedLines(const pPath, pPattern: string): TArray<Integer>;
begin
  Result:= nil;
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath, TEncoding.ANSI);
  for var N: Integer:= 0 to High(Lines) do
    if C4Rx(Lines[N], pPattern) then
      Result:= Result + [N + 1];
end;

procedure TDLT2k1FixflowTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2kfixflow');
  try
    Fx.CopyFixture('tests\fixtures\v156\FIXFLOW', 'src');
    Fx.Put('cfg.json', '{}');
    var Rc: Integer:= TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]).ExitCode;
    FRec.Add('index', Rc = 0, 'index exit code ' + IntToStr(Rc));
    var Got: TArray<string>:= nil;
    for var R: string in ['function-result-not-set', 'object-leak'] do
      Got:= Got + TTwinKit.Keys(TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--config', Fx.P('cfg.json'), '--rule', R]));
    var Want: TArray<string>:= nil;
    var Lines: TArray<string>:= TFile.ReadAllLines(Fx.P('src\uFf.pas'), TEncoding.ANSI);
    for var N: Integer:= 0 to High(Lines) do
    begin
      var M: TMatch:= TRegEx.Match(Lines[N], '// FIRE (\S+)');
      if M.Success then
        Want:= Want + ['uFf.pas:' + IntToStr(N + 1) + ' ' + M.Groups[1].Value];
    end;
    FRec.Add('control', Length(Want) = 1, 'the fixture must have one firing control, has ' + IntToStr(Length(Want)));  // dl:ok duplicate-code@e89c -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
    var Missed: TArray<string>:= TTwinKit.Minus(Want, Got);
    FRec.Add('fires', Length(Missed) = 0, 'a real missing Result is not reported: ' + TTwinKit.Join(Missed) + ' got: ' + TTwinKit.Join(Got));
    var Extra: TArray<string>:= TTwinKit.Minus(Got, Want);
    FRec.Add('silent', Length(Extra) = 0, 'false findings (cross-unit noreturn / THashSHA2.Create): ' + TTwinKit.Join(Extra));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2k1FixflowTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2k1FixflowTest.K1FixflowCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT2k1FpsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2kfps');
  try
    TTwinKit.CopyOne(Fx, 'tests\fixtures\v156\OOB2\VarFix.pas', 'src');
    TTwinKit.CopyOne(Fx, 'tests\lint\pchar-arithmetic.pas', 'src');
    TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var Pc: TArray<Integer>:= LinesOf(TTwinKit.Lint(Fx, ['lint', Fx.P('src\pchar-arithmetic.pas'), '--db', Fx.Db]), 'pchar-arithmetic');
    var OnByte: Boolean:= False;
    for var L: Integer in PcharByteLines do
      if InList(Pc, L) then
        OnByte:= True;
    FRec.Add('pbyte-silent', not OnByte, 'a finding on a PByte line: ' + JoinLines(Pc));
    FRec.Add('pchar-fires', JoinLines(Pc) = PcharFire, 'PChar lines must be ' + PcharFire + ', got ' + JoinLines(Pc));
    var Cl: TArray<Integer>:= LinesOf(TTwinKit.Lint(Fx, ['lint', Fx.P('src\VarFix.pas'), '--db', Fx.Db]), 'concat-in-loop');
    var Vr: TArray<Integer>:= MarkedLines(Fx.P('src\VarFix.pas'), '// FIRE variant-in-loop');
    FRec.Add('variant-lines', Length(Vr) = 4, 'the fixture must have 4 variant-in-loop lines: ' + JoinLines(Vr));  // dl:ok magic-literal@54af -- REVIEWED 2026-12-03 DTEST2k: the literal is the runner expected count of its fixture, kept as written for 1:1 comparison with the .ps1
    var OnVar: Boolean:= False;
    for var L: Integer in Vr do
      if InList(Cl, L) then
        OnVar:= True;
    FRec.Add('variant-silent', not OnVar, 'concat-in-loop on a variant-in-loop line: ' + JoinLines(Cl));
    var Unk: TArray<Integer>:= MarkedLines(Fx.P('src\VarFix.pas'), 'UnknownThing:= UnknownThing');
    var Hits: Integer:= 0;
    for var L: Integer in Unk do
      Hits:= Hits + CountOf(Cl, L);
    FRec.Add('unproven-fires', Hits = 1, 'concat-in-loop must fire once on the unproven target: ' + JoinLines(Cl));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2k1FpsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2k1FpsTest.K1FpsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT2k1Fix2aTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2kfix2a');
  try
    Fx.CopyFixture('tests\fixtures\v156\FIX2-A\hb', 'fx-hb');
    Fx.CopyFixture('tests\fixtures\v156\FIX2-A\thr', 'fx-thr');
    var HbDb: string:= Fx.P('hb.sqlite');
    var ThrDb: string:= Fx.P('thr.sqlite');
    TTwinKit.Eng(Fx, ['index', Fx.P('fx-hb'), '--db', HbDb]);
    for var K: Integer:= 0 to 2 do
    begin
      var Name: string:= HbCases[K * 3];
      var Want: string:= HbCases[K * 3 + 1];
      var R: TDLRunResult:= TTwinKit.Eng(Fx, ['happens-before', '--a', 'write:uFix2Hb.' + Name, '--b', 'read:uFix2Hb.' + Name, '--db', HbDb, '--json']);
      var B: Integer:= R.StdOut.IndexOf('{');
      var J: TJSONValue:= nil;
      if B >= 0 then
        J:= TJSONObject.ParseJSONValue(R.StdOut.Substring(B));
      try
        var Verdict: string:= (if J = nil then '(no JSON)' else C4Str(J, 'verdict'));
        var Ok: Boolean:= Verdict = Want;
        if Ok and (Want = 'MAY') then
          Ok:= (R.ExitCode = 1) and TTwinKit.Has(C4Strs(J, 'reasons'), 'a-site-uncertain') and (J.FindValue('proven') <> nil) and not C4IsTrue(J, 'proven');
        if Ok and (Want = 'YES') then
          Ok:= (R.ExitCode = 0) and TTwinKit.Has(C4Strs(J, 'methods'), 'check-init');
        FRec.Add('F2 ' + Name, Ok, HbCases[K * 3 + 2] + ': verdict ' + Verdict + ' rc ' + IntToStr(R.ExitCode) + ' want ' + Want);
      finally
        J.Free;
      end;
    end;
    TTwinKit.Eng(Fx, ['index', Fx.P('fx-thr'), '--db', ThrDb]);
    var Lines: TArray<Integer>:= LinesOf(TTwinKit.Lint(Fx, ['lint-all', '--db', ThrDb]), 'lock-order-inversion');
    var Hit: Integer:= 0;
    var Quiet: Integer:= 0;
    var Src: TArray<string>:= TFile.ReadAllLines(Fx.P('fx-thr\thrGate2.pas'), TEncoding.ANSI);
    for var N: Integer:= 0 to High(Src) do
    begin
      var Mt: TMatch:= TRegEx.Match(Src[N], '//\s*(HIT|QUIET)-([A-Z0-9-]+)\s*$');
      if not Mt.Success then
        Continue;
      var Fires: Integer:= CountOf(Lines, N + 1);
      if Mt.Groups[1].Value = 'HIT' then
      begin
        Inc(Hit);
        FRec.Add('F8 hit ' + Mt.Groups[2].Value, Fires = 1, 'HIT line ' + IntToStr(N + 1) + ' must be reported exactly once, got ' + JoinLines(Lines));
      end
      else
      begin
        Inc(Quiet);
        FRec.Add('F8 quiet ' + Mt.Groups[2].Value, Fires = 0, 'QUIET line ' + IntToStr(N + 1) + ' reported, got ' + JoinLines(Lines));
      end;
    end;
    FRec.Add('F8 nothing but the HIT line', (Hit > 0) and (Quiet > 0) and (Length(Lines) = Hit), 'findings ' + JoinLines(Lines) + ' vs ' + IntToStr(Hit) + ' HIT lines and ' + IntToStr(Quiet) + ' QUIET lines');  finally
    Fx.Free;
  end;
end;

procedure TDLT2k1Fix2aTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2k1Fix2aTest.K1Fix2aCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT2k1G24rTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2kg24r');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v156-G24R', 'src');
    var Rule: string:= 'member-could-be-private';
    var Rc: Integer:= TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]).ExitCode;
    FRec.Add('indexed', (Rc = 0) and FileExists(Fx.Db), 'index exit code ' + IntToStr(Rc));
    var Rows: TArray<TTwinFind>:= nil;
    Fx.Put('cfg.json', '{"params":{"member-could-be-private":{"suggest-strict":true}}}');  // MEMBERPRIV23: the strict forms (G-24) are opt-in
    for var F: TTwinFind in TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--config', Fx.P('cfg.json'), '--rule', Rule]) do
      if (F.Rule = Rule) and SameText(F.FileName, 'UTight.pas') then
        Rows:= Rows + [F];
    var Tight: TArray<Integer>:= nil;
    for var F: TTwinFind in Rows do
      if C4Rx(F.Msg, TightMsg) then
        Tight:= Tight + [F.Line];
    var Plus: TArray<Integer>:= MarkedLines(Fx.P('src\UTight.pas'), '\{ \(\+\) \}\s*$');
    var Minus: TArray<Integer>:= MarkedLines(Fx.P('src\UTight.pas'), '\{ \(-\) \}\s*$');
    var Lost: string:= '';
    for var L: Integer in Plus do
      if not InList(Tight, L) then
        Lost:= Lost + ' ' + IntToStr(L);
    FRec.Add('plus fires', (Length(Plus) > 0) and (Lost = ''), 'tightening missing at lines:' + Lost + ' got ' + JoinLines(Tight));
    var Noise: string:= '';
    for var L: Integer in Minus do
      if InList(Tight, L) then
        Noise:= Noise + ' ' + IntToStr(L);
    FRec.Add('minus silent', Noise = '', 'tightening at lines:' + Noise);
    var All: TArray<string>:= TFile.ReadAllLines(Fx.P('src\UTight.pas'), TEncoding.ANSI);
    var LineOf: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
    try
      for var N: Integer:= 0 to High(All) do
      begin
        var M: TMatch:= TRegEx.Match(All[N], '^\s+(?:procedure )?(\w+)[:;].*\{ \(\+\) \}');
        if M.Success then
          LineOf.AddOrSetValue(M.Groups[1].Value, N + 1);
      end;
      var Cases: TArray<string>:= ['FOnlyOwn', 'OwnProc', 'OnlyOwnProt', 'ForKids', 'ForKidsPublic'];
      var Want: TArray<string>:= ['strict private', 'strict private', 'strict private', 'strict protected', 'could be protected'];
      for var K: Integer:= 0 to High(Cases) do
      begin
        var Msg: string:= '<no finding>';
        var At: Integer:= 0;
        LineOf.TryGetValue(Cases[K], At);
        for var F: TTwinFind in Rows do
          if (F.Line = At) and C4Rx(F.Msg, TightMsg) then
          begin
            Msg:= F.Msg;
            Break;
          end;
        FRec.Add('target ' + Cases[K], C4Rx(Msg, Want[K]), Cases[K] + ' must propose ' + Want[K] + ', got ' + Msg);
      end;
      var Ofp: Integer:= 0;
      for var N: Integer:= 0 to High(All) do
        if C4Rx(All[N], 'procedure OwnFilePublic;') then
        begin
          Ofp:= N + 1;
          Break;
        end;
      var Old: TArray<TTwinFind>:= nil;
      for var F: TTwinFind in Rows do
        if F.Line = Ofp then
          Old:= Old + [F];
      FRec.Add('old finding', (Length(Old) = 1) and C4Rx(Old[0].Msg, 'Public member .* it could be private$'), 'OwnFilePublic must keep the old could-be-private finding (line ' + IntToStr(Ofp) + ')');
      var Dup: Boolean:= False;
      for var F: TTwinFind in Rows do
        for var G: TTwinFind in Rows do
          if (F.Line = G.Line) and (F.Msg <> G.Msg) then
            Dup:= True;
      FRec.Add('no dup', not Dup, 'a member got two findings');
      var Off: Integer:= 0;
      for var F: TTwinFind in TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db]) do
        if F.Rule = Rule then
          Inc(Off);
      FRec.Add('default off', Off = 0, 'findings without --rule: ' + IntToStr(Off));
      TFile.Delete(Fx.P('src\UKid.pas'));
      var Db2: string:= Fx.P('b.sqlite');
      TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Db2]);
      var T2: TArray<Integer>:= nil;
      for var F: TTwinFind in TTwinKit.Lint(Fx, ['lint-all', '--db', Db2, '--config', Fx.P('cfg.json'), '--rule', Rule]) do
        if (F.Rule = Rule) and SameText(F.FileName, 'UTight.pas') then
          T2:= T2 + [F.Line];
      var Ll: Integer:= 0;
      LineOf.TryGetValue('ForKids', Ll);
      FRec.Add('no kid ForKids', not InList(T2, Ll), 'ForKids must be silent once UKid.pas is gone');
      LineOf.TryGetValue('ForKidsPublic', Ll);
      FRec.Add('no kid ForKidsPublic', not InList(T2, Ll), 'ForKidsPublic must be silent once UKid.pas is gone');
      LineOf.TryGetValue('FOnlyOwn', Ll);
      FRec.Add('no kid FOnlyOwn', InList(T2, Ll), 'FOnlyOwn must still be reported (no dependence on UKid)');
    finally
      LineOf.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT2k1G24rTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2k1G24rTest.K1G24rCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('K1FixflowCheck', ['index', 'control', 'fires', 'silent']);
  TC4Registry.Add('K1FpsCheck', ['pbyte-silent', 'pchar-fires', 'variant-lines', 'variant-silent', 'unproven-fires']);
  TC4Registry.Add('K1Fix2aCheck', ['F2 GVarW', 'F2 GOutW', 'F2 GAsgW', 'F8 hit PLAIN', 'F8 hit PLAIN2', 'F8 quiet TRYGATE1', 'F8 quiet TRYGATE2', 'F8 quiet INEXGATE1', 'F8 quiet INEXGATE2', 'F8 nothing but the HIT line']);
  TC4Registry.Add('K1G24rCheck', ['indexed', 'plus fires', 'minus silent', 'target FOnlyOwn', 'target OwnProc', 'target OnlyOwnProt', 'target ForKids', 'target ForKidsPublic', 'old finding', 'no dup', 'default off', 'no kid ForKids', 'no kid ForKidsPublic', 'no kid FOnlyOwn']);
  TDUnitX.RegisterTestFixture(TDLT2k1FixflowTest);
  TDUnitX.RegisterTestFixture(TDLT2k1FpsTest);
  TDUnitX.RegisterTestFixture(TDLT2k1Fix2aTest);
  TDUnitX.RegisterTestFixture(TDLT2k1G24rTest);

end.
