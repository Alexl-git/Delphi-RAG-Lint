unit DLT.T2m1.ThrR;

/// <summary>Twin of run_v156_THR-R.ps1: lock-order-inversion (G-05): HIT and QUIET markers of tests\fixtures\v156\THR-R, the catalogue row, the AB and CALL messages and the --rule run.</summary>
/// <remarks>Same expectations as the runner. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Category t2m1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_THR-R.ps1 twin.</summary>
  [TestFixture]
  [Category('t2m1')]
  TDLT2m1ThrRTest = class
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
    procedure M1ThrRCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections;

const
  Rule = 'lock-order-inversion';
  ExpectedHits = 10;

procedure TDLT2m1ThrRTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2mthrr');
  try
    Fx.CopyFixture('tests\fixtures\v156\THR-R', 'src');
    TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var Enabled: Boolean:= False;
    var Cat: TJSONValue:= TJSONObject.ParseJSONValue(TTwinKit.Eng(Fx, ['rules', '--json']).StdOut);
    try
      if Cat <> nil then
        for var R: TJSONValue in Cat.GetValue<TJSONArray>('rules') do
          if R.GetValue<string>('id', '') = Rule then
            Enabled:= R.GetValue<Boolean>('default_enabled', False);
    finally
      Cat.Free;
    end;
    FRec.Add('c0 the rule is in the catalog and ON by default', Enabled, 'missing or default off');
    // markers: 'file:line' -> name
    var Hit: TDictionary<string, string>:= TDictionary<string, string>.Create;
    var Quiet: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      var Files: TArray<string>:= TDirectory.GetFiles(Fx.P('src'), '*.pas');
      for var F: string in Files do
      begin
        var Lines: TArray<string>:= TFile.ReadAllLines(F);
        for var N: Integer:= 0 to High(Lines) do
        begin
          var M: TMatch:= TRegEx.Match(Lines[N], '//\s*(HIT|QUIET)-([A-Z0-9-]+)\s*$', [roIgnoreCase]);
          if M.Success then
            (if SameText(M.Groups[1].Value, 'HIT') then Hit else Quiet).AddOrSetValue(TPath.GetFileName(F) + ':' + IntToStr(N + 1), M.Groups[2].Value);
        end;
      end;
      var All: TArray<TTwinFind>:= nil;
      for var F: TTwinFind in TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db]) do
        if F.Rule = Rule then
          All:= All + [F];
      FRec.Add('c1 lint-all reports the rule', Length(All) >= 1, 'got ' + IntToStr(Length(All)));
      var At: TDictionary<string, TTwinFind>:= TDictionary<string, TTwinFind>.Create;
      var Cnt: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
      try
        for var F: TTwinFind in All do
        begin
          var K: string:= F.FileName + ':' + IntToStr(F.Line);
          var C: Integer:= 0;
          Cnt.TryGetValue(K, C);
          Cnt.AddOrSetValue(K, C + 1);
          if not At.ContainsKey(K) then
            At.Add(K, F);
        end;
        for var Pair: TPair<string, string> in Hit do
        begin
          var C: Integer:= 0;
          Cnt.TryGetValue(Pair.Key, C);
          FRec.Add('hit ' + Pair.Value + ' fires once', C = 1, Pair.Key + ' got ' + IntToStr(C));
        end;
        for var Pair: TPair<string, string> in Quiet do
          FRec.Add('quiet ' + Pair.Value + ' is silent', not Cnt.ContainsKey(Pair.Key), Pair.Key);
        var Extra: TArray<string>:= nil;
        for var K: string in Cnt.Keys do
          if not Hit.ContainsKey(K) then
            Extra:= Extra + [K];
        FRec.Add('c2 the findings are exactly the HIT lines', (Length(Extra) = 0) and (Cnt.Count = Hit.Count) and (Hit.Count = ExpectedHits), 'extra: ' + TTwinKit.Join(Extra) + '; lines ' + IntToStr(Cnt.Count) + ' of ' + IntToStr(Hit.Count));
        var MAb: string:= '';
        var MCall: string:= '';
        for var Pair: TPair<string, string> in Hit do
        begin
          var Hitf: TTwinFind;
          if At.TryGetValue(Pair.Key, Hitf) then
          begin
            if Pair.Value = 'AB' then
              MAb:= Hitf.Msg;
            if Pair.Value = 'CALL' then
              MCall:= Hitf.Msg;
          end;
        end;
        FRec.Add('c3 the AB message names both locks and the other routine', MAb.Contains('FLockA', True) and MAb.Contains('FLockB', True) and MAb.Contains('BThenA', True), MAb);
        FRec.Add('c4 the CALL message names the called routine', MCall.Contains('TakeF', True) and MCall.Contains('FLockF', True) and MCall.Contains('Reverse', True), MCall);
        var Nar: TArray<string>:= nil;
        for var F: TTwinFind in TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--rule', Rule]) do
          if F.Rule = Rule then
            Nar:= Nar + [F.FileName + ':' + IntToStr(F.Line)];
        var Want: TArray<string>:= Hit.Keys.ToArray;
        TArray.Sort<string>(Nar);
        TArray.Sort<string>(Want);
        FRec.Add('c5 --rule gives the same lines', (Length(Nar) > 0) and (string.Join(' ', Nar) = string.Join(' ', Want)), 'got ' + string.Join(' ', Nar));
      finally
        Cnt.Free;
        At.Free;
      end;
    finally
      Quiet.Free;
      Hit.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT2m1ThrRTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2m1ThrRTest.M1ThrRCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// Rule-fixture positive control (run_rule_fixture_positive_control.ps1 OwnRunner map): this twin owns the fixtures of these rules since its PS runner run_v156_THR-R.ps1 was retired (1.71 POSCTLRETIRE).
// positive-control: lock-order-inversion

initialization
  TC4Registry.Add('M1ThrRCheck', ['c0 the rule is in the catalog and ON by default', 'c1 lint-all reports the rule', 'hit AB fires once', 'hit BA fires once', 'hit CALL fires once', 'hit CALL-REV fires once', 'hit CALL2 fires once', 'hit CALL2-REV fires once', 'hit RW-WRITE fires once', 'hit RW-READ fires once', 'hit GLOBAL-XY fires once', 'hit GLOBAL-YX fires once', 'quiet SAME1 is silent', 'quiet SAME2 is silent', 'quiet PARAM1 is silent', 'quiet PARAM2 is silent', 'quiet LOCAL1 is silent', 'quiet LOCAL2 is silent', 'quiet CALL-NOLOCK is silent', 'quiet CALL-AFTER is silent', 'quiet GATE1 is silent', 'quiet GATE2 is silent', 'quiet TRY1 is silent', 'quiet TRY2 is silent', 'quiet RW1 is silent', 'quiet RW2 is silent', 'quiet RE1 is silent', 'quiet RE2 is silent', 'quiet REENTER is silent', 'quiet SEQ is silent', 'c2 the findings are exactly the HIT lines', 'c3 the AB message names both locks and the other routine', 'c4 the CALL message names the called routine', 'c5 --rule gives the same lines']);
  TDUnitX.RegisterTestFixture(TDLT2m1ThrRTest);

end.