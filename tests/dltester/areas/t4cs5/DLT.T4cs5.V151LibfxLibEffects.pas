unit DLT.T4cs5.V151LibfxLibEffects;

/// <summary>Twin of run_v151_LIBFX_lib_effects.ps1 (E-BIND-LIB-EFFECTS): the purity stage takes a library routine's stored effect summary for a call whose resolved external_target names it, ON by default from the DB's own external_stores meta (DRAGLINT_LIBRARY_EFFECTS=0 turns it off for one run). c1 OFF: Wrap stays `?` and side-effect-in-short-circuit is silent (the switch, not the fixture, makes c2); c2 ON: Wrap carries g and the rule fires once on the `AFlag and Wrap()` line; c3 SumWrap is effect-free: the fixture library is a folder index, parsed deep, so PlainSum's verdict is a proof (2.3.1 RTLFACTS23; a --shallow library keeps `?`, DLT.V231rtlfacts23.LibFacts); c4 a virtual library member stays `?` without g; c5 FreeWrap takes no h; c6 the stage reports the call refs that took a library summary.</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1. The library DB is a SCRATCH index of the committed fixture lib\LibFxLib.pas, never a real library DB. The env switch is set for the child processes of this run only and restored. Spawned engine. Category t4cs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_LIBFX_lib_effects.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs5')]
  TDLT4cs5V151LibfxLibEffectsTest = class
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
    procedure T1LibEffectsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs5.Common;

const
  SWITCH = 'DRAGLINT_LIBRARY_EFFECTS';
  RULE = 'side-effect-in-short-circuit';
  IDS: array[0..5] of string = ('c1 OFF: Wrap is ? and side-effect-in-short-circuit is silent', 'c2 ON: Wrap carries g, side-effect-in-short-circuit fires once at the AFlag and Wrap() line',
    'c3 ON: SumWrap is effect-free (deep library), CheckPure silent', 'c4 ON: VirtWrap stays ? without g', 'c5 ON: FreeWrap takes no h', 'c6 ON: the stage reports the library call refs it took');

/// <summary>The runner's Has-Flag: the comma-separated summary holds the flag as a whole item.</summary>
function HasFlag(const pSummary, pFlag: string): Boolean;
begin
  Result:= False;
  for var P: string in pSummary.Split([',']) do
    if P = pFlag then
      Exit(True);
end;

procedure TDLT4cs5V151LibfxLibEffectsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Saved: string:= GetEnvironmentVariable(SWITCH);
  var Fx: TC4Fx:= TC4Fx.Create('t4cs5libfx');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v151-LIBFX\lib-effects');
    var Lib: string:= Fx.P('lib.sqlite');
    var DbOff: string:= Fx.P('off.sqlite');
    var DbOn: string:= Fx.P('on.sqlite');
    var Use: string:= Fx.P('proj\LibFxUse.pas');
    var Line: Integer:= 0;
    var Ls: TArray<string>:= TFile.ReadAllLines(Use);
    for var I: Integer:= 0 to High(Ls) do
      if (Line = 0) and Ls[I].Contains('AFlag and Wrap()') then
        Line:= I + 1;
    S5Go(Fx, Fx.Work, ['index', Fx.P('lib'), '--db', Lib]);
    S5SetEnv(SWITCH, '0');
    S5Go(Fx, Fx.Work, ['index', Fx.P('proj'), '--db', DbOff, '--library-db', Lib]);
    S5SetEnv(SWITCH, '');
    var LogOn: string:= S5Go(Fx, Fx.Work, ['index', Fx.P('proj'), '--db', DbOn, '--library-db', Lib]).Both;
    var Summaries: TFunc<string, TDictionary<string, string>>:= function(pDb: string): TDictionary<string, string>
      begin
        Result:= TDictionary<string, string>.Create;
        var Q: string:= 'select s.qualified_name, f.effect_summary from symbols s join symbol_facts f on f.symbol_id = s.id';
        var J: TJSONValue:= TJSONObject.ParseJSONValue(S5Go(Fx, Fx.Work, ['sql', '--query', Q, '--db', pDb, '--json']).StdOut);
        try
          var Rows: TJSONArray:= (if J is TJSONObject then TJSONObject(J).GetValue<TJSONArray>('rows') else nil);
          if Rows <> nil then
            for var K: Integer:= 0 to Rows.Count - 1 do
            begin
              var Row: TJSONArray:= Rows.Items[K] as TJSONArray;
              Result.AddOrSetValue(Row.Items[0].Value, (if Row.Items[1] is TJSONNull then '' else Row.Items[1].Value));
            end;
        finally
          J.Free;
        end;
      end;
    var Off: TDictionary<string, string>:= Summaries(DbOff);
    var On: TDictionary<string, string>:= Summaries(DbOn);
    try
      var Get: TFunc<TDictionary<string, string>, string, string>:= function(pD: TDictionary<string, string>; pK: string): string
        begin
          if not pD.TryGetValue(pK, Result) then
            Result:= '';
        end;
      var FOff: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', DbOff, '--library-db', Lib, '--rule', RULE]);
      var FOn: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', DbOn, '--library-db', Lib, '--rule', RULE]);
      var CntOff: Integer:= 0;
      for var F: TTwinFind in FOff do
        if SameText(F.Rule, RULE) then
          Inc(CntOff);
      var OnHits: TArray<TTwinFind>:= nil;
      for var F: TTwinFind in FOn do
        if SameText(F.Rule, RULE) then
          OnHits:= OnHits + [F];
      FRec.Add(IDS[0], (Get(Off, 'LibFxUse.Wrap') = '?') and (CntOff = 0), 'got ''' + Get(Off, 'LibFxUse.Wrap') + ''' findings ' + IntToStr(CntOff));
      FRec.Add(IDS[1], HasFlag(Get(On, 'LibFxUse.Wrap'), 'g') and (Length(OnHits) = 1) and (OnHits[0].Line = Line), 'got ''' + Get(On, 'LibFxUse.Wrap') + ''' findings ' + IntToStr(Length(OnHits)) + ' line ' + IntToStr(Line));
      var SumHit: Boolean:= False;
      for var F: TTwinFind in OnHits do
        if F.Msg.Contains('SumWrap') then
          SumHit:= True;
      FRec.Add(IDS[2], On.ContainsKey('LibFxUse.SumWrap') and (Get(On, 'LibFxUse.SumWrap') = '') and not SumHit, 'got ''' + Get(On, 'LibFxUse.SumWrap') + '''');
      FRec.Add(IDS[3], not HasFlag(Get(On, 'LibFxUse.VirtWrap'), 'g') and HasFlag(Get(On, 'LibFxUse.VirtWrap'), '?'), 'got ''' + Get(On, 'LibFxUse.VirtWrap') + '''');
      FRec.Add(IDS[4], On.ContainsKey('LibFxUse.FreeWrap') and not HasFlag(Get(On, 'LibFxUse.FreeWrap'), 'h'), 'got ''' + Get(On, 'LibFxUse.FreeWrap') + '''');
      FRec.Add(IDS[5], S5Cx(LogOn, 'purity library effects -- [1-9]\d* call ref\(s\) took a library summary'), '');
    finally
      Off.Free;
      On.Free;
    end;
  finally
    Fx.Free;
    S5RestoreEnv(SWITCH, Saved);
  end;
end;

procedure TDLT4cs5V151LibfxLibEffectsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs5V151LibfxLibEffectsTest.T1LibEffectsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LibEffectsCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4cs5V151LibfxLibEffectsTest);

end.
