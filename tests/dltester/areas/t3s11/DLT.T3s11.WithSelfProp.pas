unit DLT.T3s11.WithSelfProp;

/// <summary>Twin of run_with_self_prop.ps1 (backlog row WITH-SELF-PROP, lane 1.43 withself): `with Target do OwnProp := 1` inside a TMyForm method, where Target's type has an ancestor this index does not hold, stays unbound WITHOUT a library (the ancestor may declare the name); WITH one the resolver binds only when EVERY library type of the ancestor's name has a chain fully inside the library and no member or helper of that name. Asserted on real resolver output (refs.symbol_id / call_edges) per site: no library -> the six fall-through sites unbound and the three complete-surface controls bound; library -> the fall-through sites bind to TMyForm's member (positive control for the silences), and every case the library cannot prove stays unbound (eight sites).</summary>
/// <remarks>30 runner checks -> 30 tests, 1:1 (ids = the runner's Check names). The fixture folder tests\callresolve\fixtures\withself is copied into a scratch folder; the library is the FIXTURE's own lib folder indexed into a scratch DB (no real library DB is touched); every engine call is a SPAWNED engine. The site map is built as the runner's Get-Sites does (key site/name, the last row of a key wins; a key with no row is absent, which fails the checks that need it). Category t3s11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_with_self_prop.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s11')]
  TDLT3s11WithSelfPropTest = class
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
    procedure T1WithSelfCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.T3s1.Common;

type
  /// <summary>One expected binding: site key and the qualified name its ref must bind to.</summary>
  TPair2 = record
    Key: string;
    Want: string;
  end;

const
  ID_LIB_INDEXED = 'library fixture indexed';
  ID_APP_OFF = 'app indexed without a library';
  ID_APP_ON = 'app indexed with the library';
  ID_SHAPE = 'shape: rows came back keyed by site/name';
  // Since 1.47 (B1) a property WRITE binds its setter, as a read binds its getter.
  BINDS: array[0..5] of TPair2 = (
    (Key: 'SiteCall/OwnCall'; Want: 'TMyForm.OwnCall'), (Key: 'SiteWrite/OwnProp'; Want: 'TMyForm.SetOwnProp'),
    (Key: 'SiteRead/OwnProp'; Want: 'TMyForm.GetOwnProp'), (Key: 'SiteField/FOwnField'; Want: 'TMyForm.FOwnField'),
    (Key: 'SiteReceiver/Go'; Want: 'TGoer.Go'), (Key: 'SiteLayer/CompleteProp'; Want: 'TCompleteTarget.CompleteProp'));
  CONTROLS: array[0..2] of TPair2 = (
    (Key: 'SiteDone/OwnProp'; Want: 'TMyForm.SetOwnProp'), (Key: 'SiteSelf/OwnProp'; Want: 'TMyForm.SetOwnProp'),
    (Key: 'SiteTarget/TargetProp'; Want: 'TOpenTarget.TargetProp'));
  SILENT: array[0..7] of string = ('SiteHidden/ShadowProp', 'SiteHiddenRoot/RootShadow', 'SiteLeaves/OwnProp', 'SiteUnknown/OwnProp',
    'SiteHelper/HelperCall', 'SiteTwice/TwiceCall', 'SiteProjHelper/ProjHelperCall', 'SiteFloor/Dispatch');
  SITES_QUERY = 'select e.name as en, r.name_text as nt, r.kind as rk, (select qualified_name from symbols where id = coalesce(ce.target_symbol_id, r.symbol_id)) as qn ' +
    'from refs r join symbols e on e.id = r.enclosing_symbol_id left join call_edges ce on ce.ref_id = r.id ' +
    'where e.name like ''Site%'' and r.kind in (''call'',''read'',''write'') order by r.start_line, r.start_col';

function IdBindNo(const pP: TPair2): string;
begin
  Result:= 'no library: ' + pP.Key + ' stays unbound';
end;

function IdBindLib(const pP: TPair2): string;
begin
  Result:= 'library: ' + pP.Key + ' binds ' + pP.Want;
end;

function IdCtlNo(const pP: TPair2): string;
begin
  Result:= 'control, no library: ' + pP.Key + ' binds';
end;

function IdCtlLib(const pP: TPair2): string;
begin
  Result:= 'control, library: ' + pP.Key + ' binds';
end;

function IdSilent(const pKey: string): string;
begin
  Result:= 'library cannot prove it: ' + pKey + ' stays unbound';
end;

/// <summary>The runner's Get-Sites: site/name -> qualified name bound (empty when unbound); `sql --json --limit 500`, rows positional.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pDb">The index DB.</param>
/// <returns>The map; the caller frees it.</returns>
function GetSites(pFx: TC4Fx; const pDb: string): TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  var Txt: string:= TT3.Go(pFx, ['sql', '--db', pDb, '--json', '--limit', '500', '--query', SITES_QUERY]).StdOut;
  var B: Integer:= Txt.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    var Rs: TJSONValue:= (if J <> nil then J.FindValue('rows') else nil);
    if Rs is TJSONArray then
      for var R: TJSONValue in TJSONArray(Rs) do
        if R is TJSONArray then
        begin
          var Row: TJSONArray:= TJSONArray(R);
          var Qn: string:= (if Row.Items[3] is TJSONNull then '' else Row.Items[3].Value);
          Result.AddOrSetValue(Row.Items[0].Value + '/' + Row.Items[1].Value, Qn);
        end;
  finally
    J.Free;
  end;
end;

/// <summary>The runner's `$map[$k] -like "*$v"`: the key is present and its value ends with the wanted name (case-insensitive).</summary>
function BindsTo(pMap: TDictionary<string, string>; const pP: TPair2): Boolean;
begin
  var V: string;
  Result:= pMap.TryGetValue(pP.Key, V) and EndsText(pP.Want, V);
end;

/// <summary>The runner's `$map.ContainsKey($k) -and $map[$k] -eq ''`.</summary>
function Unbound(pMap: TDictionary<string, string>; const pKey: string): Boolean;
begin
  var V: string;
  Result:= pMap.TryGetValue(pKey, V) and (V = '');
end;

procedure TDLT3s11WithSelfPropTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s11withself');
  try
    Fx.CopyFixture('tests\callresolve\fixtures\withself', 'fix');
    var Lib: string:= Fx.P('lib.sqlite');
    var OffDb: string:= Fx.P('off.sqlite');
    var OnDb: string:= Fx.P('on.sqlite');
    FRec.Add(ID_LIB_INDEXED, TT3.Go(Fx, ['index', Fx.P('fix\lib'), '--db', Lib]).ExitCode = 0, '');
    FRec.Add(ID_APP_OFF, TT3.Go(Fx, ['index', Fx.P('fix\app'), '--db', OffDb]).ExitCode = 0, '');
    var Txt: string:= TT3.Go(Fx, ['index', Fx.P('fix\app'), '--db', OnDb, '--library-db', Lib]).Both;
    FRec.Add(ID_APP_ON, C4Rx(Txt, '\+ library-db'), Txt);

    var NoLib: TDictionary<string, string>:= GetSites(Fx, OffDb);
    var WithLib: TDictionary<string, string>:= GetSites(Fx, OnDb);
    try
      FRec.Add(ID_SHAPE, WithLib.ContainsKey('SiteWrite/OwnProp') and NoLib.ContainsKey('SiteWrite/OwnProp'), 'rows=' + IntToStr(WithLib.Count));
      for var P: TPair2 in BINDS do
      begin
        FRec.Add(IdBindNo(P), Unbound(NoLib, P.Key), '');
        FRec.Add(IdBindLib(P), BindsTo(WithLib, P), '');
      end;
      for var P: TPair2 in CONTROLS do
      begin
        FRec.Add(IdCtlNo(P), BindsTo(NoLib, P), '');
        FRec.Add(IdCtlLib(P), BindsTo(WithLib, P), '');
      end;
      for var K: string in SILENT do
        FRec.Add(IdSilent(K), Unbound(WithLib, K), '');
    finally
      NoLib.Free;
      WithLib.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s11WithSelfPropTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s11WithSelfPropTest.T1WithSelfCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= [ID_LIB_INDEXED, ID_APP_OFF, ID_APP_ON, ID_SHAPE];
  for var P: TPair2 in BINDS do
    Ids:= Ids + [IdBindNo(P), IdBindLib(P)];
  for var P: TPair2 in CONTROLS do
    Ids:= Ids + [IdCtlNo(P), IdCtlLib(P)];
  for var K: string in SILENT do
    Ids:= Ids + [IdSilent(K)];
  TC4Registry.Add('T1WithSelfCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT3s11WithSelfPropTest);

end.
