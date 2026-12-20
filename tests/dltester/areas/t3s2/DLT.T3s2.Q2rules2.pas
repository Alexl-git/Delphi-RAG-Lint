unit DLT.T3s2.Q2rules2;

/// <summary>Twin of run_v163_q2rules2.ps1 (1.63 lane Q2RULES2): the smell rules replace-temp-with-query, primitive-obsession and derived-variable (hint, OFF by default; "// FIRE rule" markers in SmellPos.pas / SmellNeg.pas) and the opt-in `metrics --halstead` figures (Halstead volume / difficulty / effort, maintainability index; HalUnit.pas counted by hand).</summary>
/// <remarks>Same 29 checks as the runner (3 rules x controls / per-FIRE-line fires / silent elsewhere = 13, --enable, default off, 3 catalog rows, then the metrics checks M1-M10 -> 29 tests). The runner's per-line "fires" check is registered per FIRE line of the fixture as it stands; the "firing controls" tests also fail when the fixture's FIRE lines differ from the registered ones. Fixture tests\fixtures\v163\q2rules2 is copied into a scratch folder; every engine call is SPAWNED (index, lint-all, rules, metrics). Category t3s2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_q2rules2.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s2')]
  TDLT3s2Q2rules2Test = class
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
    procedure T1Q2rules2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T3s2.Common;

const
  Rules: array[0..2] of string = ('replace-temp-with-query', 'primitive-obsession', 'derived-variable');
  /// <summary>The FIRE keys of the fixture as registered (the runner's per-line checks).</summary>
  Registered: array[0..2] of string = ('SmellPos.pas:58 replace-temp-with-query|SmellPos.pas:67 replace-temp-with-query',
    'SmellNeg.pas:12 primitive-obsession|SmellPos.pas:22 primitive-obsession|SmellPos.pas:25 primitive-obsession|SmellPos.pas:29 primitive-obsession', 'SmellPos.pas:14 derived-variable');
  HalKeys: array[0..5] of string = ('halstead_routines', 'halstead_volume', 'halstead_difficulty', 'halstead_effort', 'maintainability', 'maintainability_min');

/// <summary>Reads a numeric member; False when the member is missing or null (the runner's -eq $null).</summary>
function NumOf(pO: TJSONValue; const pKey: string; out pVal: Double): Boolean;
begin
  pVal:= 0;
  Result:= False;
  if pO is not TJSONObject then
    Exit;
  var V: TJSONValue:= TJSONObject(pO).GetValue(pKey);
  if (V = nil) or (V is TJSONNull) then
    Exit;
  if V is TJSONNumber then
  begin
    pVal:= TJSONNumber(V).AsDouble;
    Exit(True);
  end;
  Result:= TryStrToFloat(V.Value, pVal, TFormatSettings.Invariant);
end;

/// <summary>The runner's Near: the member exists and is within the tolerance of the wanted value.</summary>
function Near(pO: TJSONValue; const pKey: string; pWant: Double; pTol: Double = 0.011): Boolean;
begin
  var V: Double;
  Result:= NumOf(pO, pKey, V) and (Abs(V - pWant) <= pTol);
end;

/// <summary>Value of a numeric member, 0 when missing.</summary>
function NumZ(pO: TJSONValue; const pKey: string): Double;
begin
  if not NumOf(pO, pKey, Result) then
    Result:= 0;
end;

/// <summary>Whether an object has a member (null counts, as PSObject.Properties does).</summary>
function HasKey(pO: TJSONValue; const pKey: string): Boolean;
begin
  Result:= (pO is TJSONObject) and (TJSONObject(pO).GetValue(pKey) <> nil);
end;

/// <summary>The first object of an array path whose name equals pName; nil when none.</summary>
function ByName(pJ: TJSONValue; const pPath, pName: string): TJSONObject;
begin
  Result:= nil;
  for var O: TJSONObject in C4Objs(pJ, pPath) do
    if SameText(C4Str(O, 'name'), pName) then
      Exit(O);
end;

/// <summary>The runner's MaintIdx: max(0, (171 - 5.2 ln V - 0.23 CC - 16.2 ln LOC) * 100 / 171).</summary>
function MaintIdx(pV, pCc, pLoc: Double): Double;
begin
  Result:= Max(0.0, (171 - 5.2 * Ln(Max(pV, 1.0)) - 0.23 * pCc - 16.2 * Ln(Max(pLoc, 1.0))) * 100 / 171);  // dl:ok large-magic-number@8436, magic-literal@8436 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
end;

/// <summary>Compact text of one JSON member for a failure detail.</summary>
function Show(pO: TJSONValue): string;
begin
  Result:= (if pO = nil then '<none>' else pO.ToJSON);
end;

/// <summary>The three FIRE comparisons of one rule (the runner's Compare-Rule).</summary>
procedure CompareRule(pRec: TC4Rec; pFx: TC4Fx; const pDb, pCfg: string; pRule: Integer);
begin
  var Want: TArray<string>:= TTwinKit.Wanted(pFx.P('src'), Rules[pRule]);
  var Got: TArray<string>:= TT3s2.FireKeys(pFx, pDb, pCfg, Rules[pRule]);
  var Reg: TArray<string>:= Registered[pRule].Split(['|']);
  pRec.Add(Rules[pRule] + ' has firing controls', (Length(Want) > 0) and (TTwinKit.Join(Want) = TTwinKit.Join(Reg)), 'want=' + TTwinKit.Join(Want) + ' registered=' + TTwinKit.Join(Reg));  // dl:ok duplicate-code@b252 -- REVIEWED 2026-12-05 DTEST3: each twin unit is one self-contained fixture transcribed check for check from its runner, and a lane edits only its own area folder (tests\dltester\README.md, Slicing); the repeated lines are the runners own scratch / index / lint sequence
  for var W: string in Reg do
    pRec.Add('fires ' + W, TTwinKit.Has(Got, W), 'got=' + TTwinKit.Join(Got));
  var Extra: TArray<string>:= TTwinKit.Minus(Got, Want);
  pRec.Add(Rules[pRule] + ' is silent elsewhere (SmellNeg near misses included)', Length(Extra) = 0, TTwinKit.Join(Extra));
end;

/// <summary>Whether a finding key is one of the three smell rules.</summary>
function IsSmell(const pKey: string): Boolean;
begin
  Result:= False;
  for var R: string in Rules do
    if pKey.EndsWith(' ' + R) then
      Exit(True);
end;

/// <summary>THE RULES, ENABLE ALL THREE AT ONCE and DEFAULT OFF of the runner.</summary>
procedure CheckSmellRules(pRec: TC4Rec; pFx: TC4Fx; const pDb, pCfg: string);
begin
  for var R: Integer:= 0 to High(Rules) do
    CompareRule(pRec, pFx, pDb, pCfg, R);

  var Want: TArray<string>:= nil;
  for var R: string in Rules do
    Want:= Want + TTwinKit.Wanted(pFx.P('src'), R);
  var GotAll: TArray<string>:= TTwinKit.Keys(TT3.Finds(pFx, ['lint-all', '--db', pDb, '--config', pCfg, '--enable', string.Join(',', Rules)]));
  var Got: TArray<string>:= nil;
  for var K: string in GotAll do
    if IsSmell(K) then
      Got:= Got + [K];
  pRec.Add('--enable reports exactly the FIRE lines of the three rules', (Length(Got) = Length(Want)) and (Length(TTwinKit.Minus(Want, Got)) = 0),
    Format('(want %d, got %d: %s)', [Length(Want), Length(Got), TTwinKit.Join(Got)]));

  var All: TArray<string>:= TTwinKit.Keys(TT3.Finds(pFx, ['lint-all', '--db', pDb, '--config', pCfg]));
  var Leak: TArray<string>:= nil;
  for var K: string in All do
    if IsSmell(K) then
      Leak:= Leak + [K];
  pRec.Add('no smell rule fires without --rule / --enable (the plain run did report other rules)', (Length(Leak) = 0) and (Length(All) > 0),
    Format('(%d findings) %s', [Length(All), TTwinKit.Join(Leak)]));
end;

/// <summary>THE CATALOG of the runner: `rules --json` lists each smell rule as a refactoring hint, OFF by default.</summary>
procedure CheckCatalog(pRec: TC4Rec; pFx: TC4Fx);
begin
  var Cat: TJSONValue:= TT3s2.Json(TT3.Go(pFx, ['rules', '--json']).StdOut);
  try
    for var R: string in Rules do
    begin
      var Row: TJSONObject:= nil;
      var N: Integer:= 0;
      for var O: TJSONObject in C4Objs(Cat, 'rules') do
        if SameText(C4Str(O, 'id'), R) then
        begin
          Inc(N);
          Row:= O;
        end;
      pRec.Add('rules lists ' + R + ' as a refactoring hint, OFF by default',
        (N = 1) and (C4Str(Row, 'category') = 'refactoring') and (C4Str(Row, 'default_severity') = 'hint') and (C4Str(Row, 'default_enabled') = 'false'), '(' + Show(Row) + ')');
    end;
  finally
    Cat.Free;
  end;
end;

/// <summary>M3 of the runner: maintainability follows the formula on both routines, lies in 0..100, and Twice is the more complex.</summary>
function MaintainabilityHolds(pAdd, pTw: TJSONObject; pVt: Double): Boolean;
begin
  Result:= (pAdd <> nil) and (pTw <> nil);
  if not Result then
    Exit;
  var AddOk: Boolean:= Near(pAdd, 'maintainability', MaintIdx(24, NumZ(pAdd, 'cyclomatic'), NumZ(pAdd, 'body_loc')));  // dl:ok magic-literal@9604 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  var TwOk: Boolean:= Near(pTw, 'maintainability', MaintIdx(pVt, NumZ(pTw, 'cyclomatic'), NumZ(pTw, 'body_loc')));
  var InRange: Boolean:= (NumZ(pAdd, 'maintainability') > 0) and (NumZ(pAdd, 'maintainability') <= 100);  // dl:ok magic-literal@1fe1 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  Result:= AddOk and TwOk and InRange and (NumZ(pTw, 'cyclomatic') > NumZ(pAdd, 'cyclomatic'));
end;

/// <summary>M4 of the runner: the unit row rolls the two routines up (volume sum, difficulty max, maintainability mean, lowest).</summary>
function UnitRollupHolds(pU, pAdd, pTw: TJSONObject): Boolean;
begin
  Result:= (pU <> nil) and (pAdd <> nil) and (pTw <> nil);
  if not Result then
    Exit;
  var Sum: Boolean:= Near(pU, 'halstead_routines', 2, 0) and Near(pU, 'halstead_volume', NumZ(pAdd, 'halstead_volume') + NumZ(pTw, 'halstead_volume'), 0.02);
  var Diff: Boolean:= Near(pU, 'halstead_difficulty', Max(NumZ(pAdd, 'halstead_difficulty'), NumZ(pTw, 'halstead_difficulty')));
  var Maint: Boolean:= Near(pU, 'maintainability', (NumZ(pAdd, 'maintainability') + NumZ(pTw, 'maintainability')) / 2, 0.02) and
    Near(pU, 'maintainability_min', Min(NumZ(pAdd, 'maintainability'), NumZ(pTw, 'maintainability')));
  Result:= Sum and Diff and Maint;
end;

/// <summary>METRICS (G-53, opt-in --halstead): the checks M1 to M6 of the runner.</summary>
procedure CheckHalstead(pRec: TC4Rec; pFx: TC4Fx; const pDb: string);
begin
  var M: TJSONValue:= TT3s2.Json(TT3.Go(pFx, ['metrics', '--db', pDb, '--json', '--halstead']).StdOut);
  try
    pRec.Add('metrics --json answers', M <> nil, '');
    if M <> nil then
    begin
      var Add: TJSONObject:= ByName(M, 'routines', 'HalUnit.Add');
      var Tw: TJSONObject:= ByName(M, 'routines', 'HalUnit.Twice');
      pRec.Add('M1 Add: halstead_routines 1, volume 24, difficulty 2.5, effort 60 (positive control: not null)',
        (Add <> nil) and Near(Add, 'halstead_routines', 1, 0) and Near(Add, 'halstead_volume', 24) and Near(Add, 'halstead_difficulty', 2.5) and Near(Add, 'halstead_effort', 60), '(' + Show(Add) + ')');
      var Vt: Double:= 17 * Log2(13);  // dl:ok large-magic-number@cb5a, magic-literal@cb5a -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      pRec.Add('M2 Twice: volume 17*log2(13), difficulty 7.875, effort D*V',
        (Tw <> nil) and Near(Tw, 'halstead_volume', Vt) and Near(Tw, 'halstead_difficulty', 7.875, 0.006) and Near(Tw, 'halstead_effort', 7.875 * Vt, 0.02), '(' + Show(Tw) + ')');  // dl:ok magic-literal@f4d6 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      pRec.Add('M3 maintainability = max(0, (171 - 5.2 ln V - 0.23 CC - 16.2 ln LOC) * 100 / 171), in 0..100', MaintainabilityHolds(Add, Tw, Vt), '(add ' + Show(Add) + '; twice ' + Show(Tw) + ')');
      pRec.Add('M4 unit row: volume sum, difficulty max, maintainability mean, maintainability_min lowest', UnitRollupHolds(ByName(M, 'units', 'HalUnit'), Add, Tw), '(' + Show(ByName(M, 'units', 'HalUnit')) + ')');
      var Measured: Integer:= 0;
      for var O: TJSONObject in C4Objs(M, 'routines') do
        if Round(NumZ(O, 'halstead_routines')) = 1 then
          Inc(Measured);
      pRec.Add('M5 total row counts every measured routine', (Round(NumZ(M.FindValue('total'), 'halstead_routines')) = Measured) and (Measured >= 2),
        Format('(total %s, routines measured %d)', [Show(M.FindValue('total')), Measured]));
    end;
  finally
    M.Free;
  end;
  var Txt: string:= TT3.Go(pFx, ['metrics', '--db', pDb, '--top', '0', '--halstead']).StdOut;
  pRec.Add('M6 text: the maintainability line and the mi column', TRegEx.IsMatch(Txt, 'maintainability index \(0\.\.100\): mean \d+\.\d, lowest \d+\.\d over \d+ measured routine') and
    TRegEx.IsMatch(Txt, 'fan_out\s+mi\s+name'), '');
end;

/// <summary>Whether a member is missing or null (the runner's `$null -eq $x.member`).</summary>
function IsNullMember(pO: TJSONObject; const pKey: string): Boolean;
begin
  Result:= (pO <> nil) and ((pO.GetValue(pKey) = nil) or (pO.GetValue(pKey) is TJSONNull));
end;

/// <summary>Halstead is OPT-IN (M8, M9, M10) and a file gone from disk leaves its routines unmeasured (M7).</summary>
procedure CheckHalsteadOptIn(pRec: TC4Rec; pFx: TC4Fx; const pDb: string);
begin
  var M0: TJSONValue:= TT3s2.Json(TT3.Go(pFx, ['metrics', '--db', pDb, '--json']).StdOut);
  try
    var Rows0: TArray<TJSONObject>:= nil;
    if M0 <> nil then
    begin
      if M0.FindValue('total') is TJSONObject then
        Rows0:= Rows0 + [TJSONObject(M0.FindValue('total'))];
      Rows0:= Rows0 + C4Objs(M0, 'units') + C4Objs(M0, 'routines') + C4Objs(M0, 'folders') + C4Objs(M0, 'classes');
    end;
    var LeakRows: Integer:= 0;
    for var O: TJSONObject in Rows0 do
      for var K: string in HalKeys do
        if HasKey(O, K) then
        begin
          Inc(LeakRows);
          Break;
        end;
    var AddPlain: TJSONObject:= nil;
    for var O: TJSONObject in Rows0 do
      if SameText(C4Str(O, 'name'), 'HalUnit.Add') then
      begin
        AddPlain:= O;
        Break;
      end;
    pRec.Add('M8 default --json: no halstead_* / maintainability member on any row (rows present, Add row present)', (Length(Rows0) >= 3) and (AddPlain <> nil) and (LeakRows = 0),  // dl:ok magic-literal@0f6d -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      Format('(rows %d, rows with a Halstead member %d)', [Length(Rows0), LeakRows]));
  finally
    M0.Free;
  end;
  var Txt0: string:= TT3.Go(pFx, ['metrics', '--db', pDb, '--top', '0']).StdOut;
  pRec.Add('M9 default text: fan_out is the last number column, no maintainability line', TRegEx.IsMatch(Txt0, 'fan_out\s+name') and not Txt0.Contains('maintainability index') and
    not TRegEx.IsMatch(Txt0, 'fan_out\s+mi\s'), '');

  var MH: TJSONValue:= TT3s2.Json(TT3.Go(pFx, ['metrics', '--db', pDb, '--json', '--halstead', '--level', 'unit']).StdOut);
  try
    var UH: TJSONObject:= nil;
    var AllKeys: Boolean:= False;
    if MH <> nil then
    begin
      UH:= ByName(MH, 'units', 'HalUnit');
      AllKeys:= UH <> nil;
      for var K: string in HalKeys do
        AllKeys:= AllKeys and HasKey(UH, K) and HasKey(MH.FindValue('total'), K);
    end;
    pRec.Add('M10 --halstead --level unit: every Halstead member on the unit and total rows, unit measured', AllKeys and Near(UH, 'halstead_routines', 2, 0), '(' + Show(UH) + ')');
  finally
    MH.Free;
  end;

  TFile.Delete(pFx.P('src\HalUnit.pas'));
  var M2: TJSONValue:= TT3s2.Json(TT3.Go(pFx, ['metrics', '--db', pDb, '--json', '--halstead']).StdOut);
  try
    var Gone: TJSONObject:= nil;
    if M2 <> nil then
      Gone:= ByName(M2, 'routines', 'HalUnit.Add');
    pRec.Add('M7 a file gone from disk leaves its routines unmeasured (null, halstead_routines 0)',
      (Gone <> nil) and Near(Gone, 'halstead_routines', 0, 0) and IsNullMember(Gone, 'halstead_volume') and IsNullMember(Gone, 'maintainability'), '(' + Show(Gone) + ')');
  finally
    M2.Free;
  end;
end;

procedure TDLT3s2Q2rules2Test.SetupFixture;
begin
  // positive-control: replace-temp-with-query
  // positive-control: primitive-obsession
  // positive-control: derived-variable
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s2q2rules2');
  try
    Fx.CopyFixture('tests\fixtures\v163\q2rules2', 'src');
    var Cfg: string:= Fx.P('cfg.json');
    Fx.Put('cfg.json', '{}');
    var Db: string:= Fx.P('p.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    CheckSmellRules(FRec, Fx, Db, Cfg);
    CheckCatalog(FRec, Fx);
    CheckHalstead(FRec, Fx, Db);
    CheckHalsteadOptIn(FRec, Fx, Db);
  finally
    Fx.Free;
  end;
end;
procedure TDLT3s2Q2rules2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s2Q2rules2Test.T1Q2rules2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: replace-temp-with-query
// positive-control: primitive-obsession
// positive-control: derived-variable

initialization
  TC4Registry.Add('T1Q2rules2Check', ['replace-temp-with-query has firing controls', 'fires SmellPos.pas:58 replace-temp-with-query', 'fires SmellPos.pas:67 replace-temp-with-query',
    'replace-temp-with-query is silent elsewhere (SmellNeg near misses included)', 'primitive-obsession has firing controls', 'fires SmellNeg.pas:12 primitive-obsession',
    'fires SmellPos.pas:22 primitive-obsession', 'fires SmellPos.pas:25 primitive-obsession', 'fires SmellPos.pas:29 primitive-obsession',
    'primitive-obsession is silent elsewhere (SmellNeg near misses included)', 'derived-variable has firing controls', 'fires SmellPos.pas:14 derived-variable',
    'derived-variable is silent elsewhere (SmellNeg near misses included)', '--enable reports exactly the FIRE lines of the three rules',
    'no smell rule fires without --rule / --enable (the plain run did report other rules)',
    'rules lists replace-temp-with-query as a refactoring hint, OFF by default', 'rules lists primitive-obsession as a refactoring hint, OFF by default',
    'rules lists derived-variable as a refactoring hint, OFF by default', 'metrics --json answers',
    'M1 Add: halstead_routines 1, volume 24, difficulty 2.5, effort 60 (positive control: not null)', 'M2 Twice: volume 17*log2(13), difficulty 7.875, effort D*V',
    'M3 maintainability = max(0, (171 - 5.2 ln V - 0.23 CC - 16.2 ln LOC) * 100 / 171), in 0..100', 'M4 unit row: volume sum, difficulty max, maintainability mean, maintainability_min lowest',
    'M5 total row counts every measured routine', 'M6 text: the maintainability line and the mi column',
    'M8 default --json: no halstead_* / maintainability member on any row (rows present, Add row present)', 'M9 default text: fan_out is the last number column, no maintainability line',
    'M10 --halstead --level unit: every Halstead member on the unit and total rows, unit measured', 'M7 a file gone from disk leaves its routines unmeasured (null, halstead_routines 0)']);
  TDUnitX.RegisterTestFixture(TDLT3s2Q2rules2Test);

end.
