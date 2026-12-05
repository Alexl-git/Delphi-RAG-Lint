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
  Result:= Max(0.0, (171 - 5.2 * Ln(Max(pV, 1.0)) - 0.23 * pCc - 16.2 * Ln(Max(pLoc, 1.0))) * 100 / 171);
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
  pRec.Add(Rules[pRule] + ' has firing controls', (Length(Want) > 0) and (TTwinKit.Join(Want) = TTwinKit.Join(Reg)), 'want=' + TTwinKit.Join(Want) + ' registered=' + TTwinKit.Join(Reg));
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

procedure TDLT3s2Q2rules2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s2q2rules2');
  try
    Fx.CopyFixture('tests\fixtures\v163\q2rules2', 'src');
    var Cfg: string:= Fx.P('cfg.json');
    Fx.Put('cfg.json', '{}');
    var Db: string:= Fx.P('p.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);

    for var R: Integer:= 0 to High(Rules) do
      CompareRule(FRec, Fx, Db, Cfg, R);

    // ENABLE ALL THREE AT ONCE
    var Want: TArray<string>:= nil;
    for var R: string in Rules do
      Want:= Want + TTwinKit.Wanted(Fx.P('src'), R);
    var GotAll: TArray<string>:= TTwinKit.Keys(TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Cfg, '--enable', string.Join(',', Rules)]));
    var Got: TArray<string>:= nil;
    for var K: string in GotAll do
      if IsSmell(K) then
        Got:= Got + [K];
    FRec.Add('--enable reports exactly the FIRE lines of the three rules', (Length(Got) = Length(Want)) and (Length(TTwinKit.Minus(Want, Got)) = 0),
      Format('(want %d, got %d: %s)', [Length(Want), Length(Got), TTwinKit.Join(Got)]));

    // DEFAULT OFF
    var All: TArray<string>:= TTwinKit.Keys(TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Cfg]));
    var Leak: TArray<string>:= nil;
    for var K: string in All do
      if IsSmell(K) then
        Leak:= Leak + [K];
    FRec.Add('no smell rule fires without --rule / --enable (the plain run did report other rules)', (Length(Leak) = 0) and (Length(All) > 0),
      Format('(%d findings) %s', [Length(All), TTwinKit.Join(Leak)]));

    // THE CATALOG
    var Cat: TJSONValue:= TT3s2.Json(TT3.Go(Fx, ['rules', '--json']).StdOut);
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
        FRec.Add('rules lists ' + R + ' as a refactoring hint, OFF by default',
          (N = 1) and (C4Str(Row, 'category') = 'refactoring') and (C4Str(Row, 'default_severity') = 'hint') and (C4Str(Row, 'default_enabled') = 'false'), '(' + Show(Row) + ')');
      end;
    finally
      Cat.Free;
    end;

    // METRICS (G-53, opt-in --halstead)
    var M: TJSONValue:= TT3s2.Json(TT3.Go(Fx, ['metrics', '--db', Db, '--json', '--halstead']).StdOut);
    try
      FRec.Add('metrics --json answers', M <> nil, '');
      if M <> nil then
      begin
        var Add: TJSONObject:= ByName(M, 'routines', 'HalUnit.Add');
        var Tw: TJSONObject:= ByName(M, 'routines', 'HalUnit.Twice');
        FRec.Add('M1 Add: halstead_routines 1, volume 24, difficulty 2.5, effort 60 (positive control: not null)',
          (Add <> nil) and Near(Add, 'halstead_routines', 1, 0) and Near(Add, 'halstead_volume', 24) and Near(Add, 'halstead_difficulty', 2.5) and Near(Add, 'halstead_effort', 60), '(' + Show(Add) + ')');
        var Vt: Double:= 17 * Log2(13);
        FRec.Add('M2 Twice: volume 17*log2(13), difficulty 7.875, effort D*V',
          (Tw <> nil) and Near(Tw, 'halstead_volume', Vt) and Near(Tw, 'halstead_difficulty', 7.875, 0.006) and Near(Tw, 'halstead_effort', 7.875 * Vt, 0.02), '(' + Show(Tw) + ')');
        var Ok: Boolean:= (Add <> nil) and (Tw <> nil) and Near(Add, 'maintainability', MaintIdx(24, NumZ(Add, 'cyclomatic'), NumZ(Add, 'body_loc'))) and
          Near(Tw, 'maintainability', MaintIdx(Vt, NumZ(Tw, 'cyclomatic'), NumZ(Tw, 'body_loc'))) and (NumZ(Add, 'maintainability') > 0) and (NumZ(Add, 'maintainability') <= 100) and
          (NumZ(Tw, 'cyclomatic') > NumZ(Add, 'cyclomatic'));
        FRec.Add('M3 maintainability = max(0, (171 - 5.2 ln V - 0.23 CC - 16.2 ln LOC) * 100 / 171), in 0..100', Ok, '(add ' + Show(Add) + '; twice ' + Show(Tw) + ')');
        var U: TJSONObject:= ByName(M, 'units', 'HalUnit');
        Ok:= (U <> nil) and (Add <> nil) and (Tw <> nil) and Near(U, 'halstead_routines', 2, 0) and Near(U, 'halstead_volume', NumZ(Add, 'halstead_volume') + NumZ(Tw, 'halstead_volume'), 0.02) and
          Near(U, 'halstead_difficulty', Max(NumZ(Add, 'halstead_difficulty'), NumZ(Tw, 'halstead_difficulty'))) and
          Near(U, 'maintainability', (NumZ(Add, 'maintainability') + NumZ(Tw, 'maintainability')) / 2, 0.02) and
          Near(U, 'maintainability_min', Min(NumZ(Add, 'maintainability'), NumZ(Tw, 'maintainability')));
        FRec.Add('M4 unit row: volume sum, difficulty max, maintainability mean, maintainability_min lowest', Ok, '(' + Show(U) + ')');
        var Measured: Integer:= 0;
        for var O: TJSONObject in C4Objs(M, 'routines') do
          if NumZ(O, 'halstead_routines') = 1 then
            Inc(Measured);
        FRec.Add('M5 total row counts every measured routine', (NumZ(M.FindValue('total'), 'halstead_routines') = Measured) and (Measured >= 2),
          Format('(total %s, routines measured %d)', [Show(M.FindValue('total')), Measured]));
      end;
    finally
      M.Free;
    end;
    var Txt: string:= TT3.Go(Fx, ['metrics', '--db', Db, '--top', '0', '--halstead']).StdOut;
    FRec.Add('M6 text: the maintainability line and the mi column', TRegEx.IsMatch(Txt, 'maintainability index \(0\.\.100\): mean \d+\.\d, lowest \d+\.\d over \d+ measured routine') and
      TRegEx.IsMatch(Txt, 'fan_out\s+mi\s+name'), '');

    // M8 / M9: Halstead is OPT-IN
    var M0: TJSONValue:= TT3s2.Json(TT3.Go(Fx, ['metrics', '--db', Db, '--json']).StdOut);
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
      FRec.Add('M8 default --json: no halstead_* / maintainability member on any row (rows present, Add row present)', (Length(Rows0) >= 3) and (AddPlain <> nil) and (LeakRows = 0),
        Format('(rows %d, rows with a Halstead member %d)', [Length(Rows0), LeakRows]));
    finally
      M0.Free;
    end;
    var Txt0: string:= TT3.Go(Fx, ['metrics', '--db', Db, '--top', '0']).StdOut;
    FRec.Add('M9 default text: fan_out is the last number column, no maintainability line', TRegEx.IsMatch(Txt0, 'fan_out\s+name') and not Txt0.Contains('maintainability index') and
      not TRegEx.IsMatch(Txt0, 'fan_out\s+mi\s'), '');

    var MH: TJSONValue:= TT3s2.Json(TT3.Go(Fx, ['metrics', '--db', Db, '--json', '--halstead', '--level', 'unit']).StdOut);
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
      FRec.Add('M10 --halstead --level unit: every Halstead member on the unit and total rows, unit measured', AllKeys and Near(UH, 'halstead_routines', 2, 0), '(' + Show(UH) + ')');
    finally
      MH.Free;
    end;

    TFile.Delete(Fx.P('src\HalUnit.pas'));
    var M2: TJSONValue:= TT3s2.Json(TT3.Go(Fx, ['metrics', '--db', Db, '--json', '--halstead']).StdOut);
    try
      var Gone: TJSONObject:= nil;
      if M2 <> nil then
        Gone:= ByName(M2, 'routines', 'HalUnit.Add');
      var Null1, Null2: Boolean;
      Null1:= (Gone <> nil) and ((TJSONObject(Gone).GetValue('halstead_volume') = nil) or (TJSONObject(Gone).GetValue('halstead_volume') is TJSONNull));
      Null2:= (Gone <> nil) and ((TJSONObject(Gone).GetValue('maintainability') = nil) or (TJSONObject(Gone).GetValue('maintainability') is TJSONNull));
      FRec.Add('M7 a file gone from disk leaves its routines unmeasured (null, halstead_routines 0)', (Gone <> nil) and Near(Gone, 'halstead_routines', 0, 0) and Null1 and Null2, '(' + Show(Gone) + ')');
    finally
      M2.Free;
    end;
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
