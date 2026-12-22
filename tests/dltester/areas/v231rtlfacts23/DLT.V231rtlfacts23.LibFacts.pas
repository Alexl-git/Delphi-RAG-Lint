unit DLT.V231rtlfacts23.LibFacts;

/// <summary>2.3.1 RTLFACTS23: a library routine's effect verdict is a proof only when its library file carries
/// usage facts (read refs, an index --deep parse); then the purity stage takes it as it is and adds no `?`. A shallow
/// library (calls only, the platform library) proves nothing, so a routine calling it keeps `?` exactly as before.
/// c1 the deep library proves PureLen effect-free and keeps ViaVirt `?`; c2 over the deep library Fetch is `p1` (no
/// gap); c3 side-effect-in-short-circuit is then silent on `AFlag and Fetch(..)` (a fetch: Boolean, only its out
/// parameter written); c4 control: Poke takes the deep library's g and still fires; c5 control: Indirect keeps the
/// deep library's own `?` (virtual dispatch) and still fires; c6 control: over the shallow index of the SAME library
/// Fetch keeps `?` and still fires.</summary>
/// <remarks>6 checks -> 6 tests, 1:1. Both library DBs are scratch indexes of the committed fixture
/// tests\autotest\fixtures\v231-RTLFACTS23\lib, never a real library DB. Spawned engine; the runs happen once in the
/// fixture set-up. Line numbers are found in the fixture text. Category v231rtlfacts23.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Deep library verdicts close the library gap; shallow ones do not.</summary>
  [TestFixture]
  [Category('v231rtlfacts23')]
  TDLTV231rtlfacts23LibFactsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the library twice and the project over each, then runs the rule.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V231rtlfacts23Check(const pId: string);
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
  IDS: array[0..5] of string = ('lib_deep_premise', 'deep_fetch_no_gap', 'deep_fetch_silent', 'deep_effect_fires',
    'deep_unknown_stays_gap', 'shallow_fetch_gap_fires');

/// <summary>The comma-separated summary holds the flag as a whole item.</summary>
function HasFlag(const pSummary, pFlag: string): Boolean;
begin
  Result:= False;
  for var P: string in pSummary.Split([',']) do
    if P = pFlag then
      Exit(True);
end;

/// <summary>1-based line of the first fixture line that contains pText; 0 when none does.</summary>
function LineOf(const pLines: TArray<string>; const pText: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pText) then
      Exit(I + 1);
end;

/// <summary>Qualified name -> effect_summary ('' for NULL) of every routine with a facts row.</summary>
function Summaries(pFx: TC4Fx; const pDb: string): TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  var Q: string:= 'select s.qualified_name, f.effect_summary from symbols s join symbol_facts f on f.symbol_id = s.id';
  var J: TJSONValue:= TJSONObject.ParseJSONValue(S5Go(pFx, pFx.Work, ['sql', '--query', Q, '--db', pDb, '--json']).StdOut);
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

/// <summary>The summary of pKey, or '<none>' when there is no row (so an absent row never reads as effect-free).</summary>
function Get(pD: TDictionary<string, string>; const pKey: string): string;
begin
  if not pD.TryGetValue(pKey, Result) then
    Result:= '<none>';
end;

/// <summary>The lines side-effect-in-short-circuit reports.</summary>
function HitLines(pFx: TC4Fx; const pDb, pLib: string): TArray<Integer>;
begin
  Result:= nil;
  for var F: TTwinFind in TT3.Finds(pFx, ['lint-all', '--db', pDb, '--library-db', pLib, '--rule', RULE]) do
    if SameText(F.Rule, RULE) then
      Result:= Result + [F.Line];
end;

function Has(const pLines: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer in pLines do
    if L = pLine then
      Exit(True);
end;

function Show(const pLines: TArray<Integer>): string;
begin
  var Parts: TArray<string>;
  SetLength(Parts, Length(pLines));
  for var I: Integer:= 0 to High(pLines) do
    Parts[I]:= IntToStr(pLines[I]);
  Result:= string.Join(',', Parts);
end;

procedure TDLTV231rtlfacts23LibFactsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Saved: string:= GetEnvironmentVariable(SWITCH);
  var Fx: TC4Fx:= TC4Fx.Create('v231rtlfacts23');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v231-RTLFACTS23');
    var LibDeep: string:= Fx.P('libdeep.sqlite');
    var LibShallow: string:= Fx.P('libshallow.sqlite');
    var DbDeep: string:= Fx.P('pdeep.sqlite');
    var DbShallow: string:= Fx.P('pshallow.sqlite');
    var Ls: TArray<string>:= TFile.ReadAllLines(Fx.P('proj\RfUse.pas'));
    var LFetch: Integer:= LineOf(Ls, 'AFlag and Fetch(');
    var LPoke: Integer:= LineOf(Ls, 'AFlag and Poke(');
    var LIndirect: Integer:= LineOf(Ls, 'AFlag and Indirect(');
    { The library store comes from each DB's own external_stores meta, as in a real run. }
    S5SetEnv(SWITCH, '');
    S5Go(Fx, Fx.Work, ['index', Fx.P('lib'), '--deep', '--db', LibDeep]);
    S5Go(Fx, Fx.Work, ['index', Fx.P('lib'), '--shallow', '--db', LibShallow]);
    S5Go(Fx, Fx.Work, ['index', Fx.P('proj'), '--db', DbDeep, '--library-db', LibDeep]);
    S5Go(Fx, Fx.Work, ['index', Fx.P('proj'), '--db', DbShallow, '--library-db', LibShallow]);
    var SLib: TDictionary<string, string>:= Summaries(Fx, LibDeep);
    var SDeep: TDictionary<string, string>:= Summaries(Fx, DbDeep);
    var SShallow: TDictionary<string, string>:= Summaries(Fx, DbShallow);
    try
      var HDeep: TArray<Integer>:= HitLines(Fx, DbDeep, LibDeep);
      var HShallow: TArray<Integer>:= HitLines(Fx, DbShallow, LibShallow);
      FRec.Add(IDS[0], (Get(SLib, 'RfLib.PureLen') = '') and HasFlag(Get(SLib, 'RfLib.ViaVirt'), '?'),
        'PureLen ''' + Get(SLib, 'RfLib.PureLen') + ''' ViaVirt ''' + Get(SLib, 'RfLib.ViaVirt') + '''');
      FRec.Add(IDS[1], Get(SDeep, 'RfUse.Fetch') = 'p1', 'Fetch ''' + Get(SDeep, 'RfUse.Fetch') + '''');
      FRec.Add(IDS[2], (LFetch > 0) and not Has(HDeep, LFetch), 'line ' + IntToStr(LFetch) + ' hits ' + Show(HDeep));
      FRec.Add(IDS[3], HasFlag(Get(SDeep, 'RfUse.Poke'), 'g') and (LPoke > 0) and Has(HDeep, LPoke),
        'Poke ''' + Get(SDeep, 'RfUse.Poke') + ''' line ' + IntToStr(LPoke) + ' hits ' + Show(HDeep));
      FRec.Add(IDS[4], HasFlag(Get(SDeep, 'RfUse.Indirect'), '?') and (LIndirect > 0) and Has(HDeep, LIndirect),
        'Indirect ''' + Get(SDeep, 'RfUse.Indirect') + ''' line ' + IntToStr(LIndirect) + ' hits ' + Show(HDeep));
      FRec.Add(IDS[5], HasFlag(Get(SShallow, 'RfUse.Fetch'), '?') and (LFetch > 0) and Has(HShallow, LFetch),
        'Fetch ''' + Get(SShallow, 'RfUse.Fetch') + ''' line ' + IntToStr(LFetch) + ' hits ' + Show(HShallow));
    finally
      SLib.Free;
      SDeep.Free;
      SShallow.Free;
    end;
  finally
    Fx.Free;
    S5RestoreEnv(SWITCH, Saved);
  end;
end;

procedure TDLTV231rtlfacts23LibFactsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV231rtlfacts23LibFactsTest.V231rtlfacts23Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V231rtlfacts23Check', IDS);
  TDUnitX.RegisterTestFixture(TDLTV231rtlfacts23LibFactsTest);

end.