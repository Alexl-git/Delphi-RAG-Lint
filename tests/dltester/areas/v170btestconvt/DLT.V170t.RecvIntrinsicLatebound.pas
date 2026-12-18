unit DLT.V170t.RecvIntrinsicLatebound;

/// <summary>Twin of run_recv_intrinsic_latebound.ps1 (spec 2026-11-06-recv-undecidable, classes D08 and D10, owner ruling 2026-11-08): BIND both, marked.
/// D08 a dynamic-array constructor (`TBytes.Create(1, 2)`, `TArray&lt;Integer&gt;.Create(1)`) is a compiler intrinsic bound to the synthetic name
/// System.@intrinsic.DynArray.Create with external_kind 'intrinsic'; D10 a call through an event property or procedural field (`B.OnClick(nil)`) is bound
/// to the PROPERTY (field) by name with external_kind 'indirect', never an edge to a routine. The resolve line `calls receivers:` counts them as
/// intrinsic / late-bound, find-callers lists the firing site with mode event, `context` labels the built-in and the event.</summary>
/// <remarks>19 checks of the runner -> 19 tests, conditions as the runner's (-ceq targets compare case-sensitively; receiver / name / kind
/// case-insensitively as -eq). The resolve line is read from the merged output of the app index run; find-callers and context read stdout only
/// (the runner's `2&gt;$null`). The sources are tests\dltester\areas\v170btestconvt\fixtures\int_*.fix. Not thread-safe. Category v170btestconvt.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.V170t.Recv;

type
  /// <summary>run_recv_intrinsic_latebound.ps1 twin.</summary>
  [TestFixture]
  [Category('v170btestconvt')]
  TDLV170tRecvIntrinsicLateboundTest = class
  strict private
    FRec: TC4Rec;
    FRx: TRecvFx;
    procedure Bound(const pId, pRcv, pName, pWant, pXk: string);
    procedure None(const pId, pRcv, pName: string);
  public
    /// <summary>Indexes the fixture and records every check once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V170tIntrinsicCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  System.StrUtils;

const
  EXPECT_INTRINSIC = 4;   // D08: TBytes.Create, TArray<Integer>.Create, TArray<string>.Create, the SysUtils.TBytes site
  EXPECT_LATE = 2;        // D10: B.OnClick property, B.FOnPing field
  MIN_SITES = 8;          // the runner's `$rows.Count -ge 8
  SHAPE_INTRINSIC = 3;    // TRecvFx.ReadSites shape of this runner's query
  DETAIL_LEN = 400;       // the runner shows the first 400 characters of find-callers
  ID_LIB = 'V library index built';
  ID_APP = 'V app index built';
  ID_LINE = 'V the resolve receivers line was printed';
  ID_D08 = 'D08 intrinsic = 4 (TBytes.Create, TArray<Integer>.Create, TArray<string>.Create beside a non-generic TArray class, TBytes = SysUtils.TBytes in a used unit; not TBytes.Nothing, not TNope.Create)';
  ID_D10 = 'D10 late-bound = 2 (B.OnClick property, B.FOnPing field)';
  ID_SITES = 'V the sites were read';
  ID_D08D = 'D08d TBytes.Create in uGo2 (Spring-style TBytes = SysUtils.TBytes visible) is intrinsic too -- 2 sites';
  ID_C5 = 'C5 CONTROL B.OnClick member-access twin keeps the plain property binding';
  ID_F1 = 'F1 find-callers --name OnClick lists the firing site with mode event';
  ID_F2 = 'F2 context labels the built-in and the event';

/// <summary>The label of a Bound row.</summary>
function BoundLabel(const pId, pRcv, pName, pWant, pXk: string): string;
begin
  Result:= Format('%s %s.%s -> external %s, kind ''%s''', [pId, pRcv, pName, pWant, pXk]);
end;

/// <summary>The label of a None row.</summary>
function NoneLabel(const pId, pRcv, pName: string): string;
begin
  Result:= Format('%s CONTROL %s.%s stays unbound', [pId, pRcv, pName]);
end;

procedure TDLV170tRecvIntrinsicLateboundTest.Bound(const pId, pRcv, pName, pWant, pXk: string);
begin
  var S: TRecvSite:= FRx.Site('', pRcv, pName, 'call');
  FRec.Add(BoundLabel(pId, pRcv, pName, pWant, pXk), S.Found and (S.Ext = pWant) and SameText(S.XK, pXk) and (S.Edge = ''),
    Format('ext=''%s'' kind=''%s'' edge=''%s''', [S.Ext, S.XK, S.Edge]));
end;

procedure TDLV170tRecvIntrinsicLateboundTest.None(const pId, pRcv, pName: string);
begin
  var S: TRecvSite:= FRx.Site('', pRcv, pName, 'call');
  FRec.Add(NoneLabel(pId, pRcv, pName), S.Found and (S.Ext = '') and (S.XK = '') and (S.Edge = ''), Format('ext=''%s'' kind=''%s''', [S.Ext, S.XK]));
end;

procedure TDLV170tRecvIntrinsicLateboundTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FRx:= TRecvFx.Create('v170t-int', 'int');
  FRx.IndexBoth;
  FRec.Add(ID_LIB, FRx.LibOk);
  FRec.Add(ID_APP, FRx.AppOk);
  var Line: string:= '';
  for var L: string in FRx.IndexLog.Replace(#13#10, #10).Split([#10]) do
    if C4Rx(L, 'calls\s+receivers:') then
    begin
      Line:= L;
      Break;
    end;
  FRec.Add(ID_LINE, Line <> '');
  var Intr: Integer:= -1;
  var Late: Integer:= -1;
  var M: TMatch:= TRegEx.Match(Line, 'intrinsic (\d+)', [roIgnoreCase]);
  if M.Success then
    Intr:= StrToInt(M.Groups[1].Value);
  M:= TRegEx.Match(Line, 'late-bound (\d+)', [roIgnoreCase]);
  if M.Success then
    Late:= StrToInt(M.Groups[1].Value);
  FRec.Add(ID_D08, Intr = EXPECT_INTRINSIC, Line);
  FRec.Add(ID_D10, Late = EXPECT_LATE, Line);
  FRx.ReadSites(SHAPE_INTRINSIC);
  FRec.Add(ID_SITES, Length(FRx.Rows) >= MIN_SITES, IntToStr(Length(FRx.Rows)));
  Bound('D08a', 'TBytes', 'Create', 'System.@intrinsic.DynArray.Create', 'intrinsic');
  Bound('D08b', 'TArray<Integer>', 'Create', 'System.@intrinsic.DynArray.Create', 'intrinsic');
  Bound('D08c', 'TArray<string>', 'Create', 'System.@intrinsic.DynArray.Create', 'intrinsic');
  var N: Integer:= 0;
  for var S: TRecvSite in FRx.Rows do
    if SameText(S.Rcv, 'TBytes') and SameText(S.Name, 'Create') and SameText(S.Kind, 'call') and SameText(S.XK, 'intrinsic') then
      Inc(N);
  FRec.Add(ID_D08D, N = 2, IntToStr(N));
  Bound('D10a', 'B', 'OnClick', 'Lib.Controls.TButtonX.OnClick', 'indirect');
  Bound('D10b', 'B', 'FOnPing', 'Lib.Controls.TButtonX.FOnPing', 'indirect');
  Bound('C1', 'B', 'Click', 'Lib.Controls.TButtonX.Click', '');
  Bound('C2', 'TStrX', 'Create', 'Lib.Controls.TStrX.Create', '');
  None('C3', 'TNope', 'Create');
  None('C4', 'TBytes', 'Nothing');
  var Mem: TRecvSite:= FRx.Site('', 'B', 'OnClick', 'member-access');
  FRec.Add(ID_C5, Mem.Found and (Mem.Ext = 'Lib.Controls.TButtonX.OnClick') and (Mem.XK = ''), Format('ext=''%s'' kind=''%s''', [Mem.Ext, Mem.XK]));
  FRx.Fx.OutOnly:= True;
  var Fc: string:= FRx.Fx.Run(['query', 'find-callers', '--name', 'OnClick', '--db', FRx.Fx.P('app.sqlite'), '--json']).Out;
  FRec.Add(ID_F1, C4Rx(Fc, '"mode"\s*:\s*"event"'), Copy(Fc, 1, DETAIL_LEN));
  var Cx: string:= FRx.Fx.Run(['context', '--task', 'modify uGo.Go', '--db', FRx.Fx.P('app.sqlite'), '--format', 'markdown']).Out;
  var Lc: string:= '';
  for var L: string in Cx.Replace(#13#10, #10).Split([#10]) do
    if C4Rx(L, '^Library calls:') then
    begin
      Lc:= L;
      Break;
    end;
  FRec.Add(ID_F2, C4Rx(Lc, 'System\.@intrinsic\.DynArray\.Create \(built-in\)') and C4Rx(Lc, 'TButtonX\.OnClick \(event\)') and not C4Rx(Lc, 'TButtonX\.Click \('), Lc);
end;

procedure TDLV170tRecvIntrinsicLateboundTest.TearDownFixture;
begin
  FRec.Free;
  FRx.Free;
end;

procedure TDLV170tRecvIntrinsicLateboundTest.T1V170tIntrinsicCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V170tIntrinsicCheck', [ID_LIB, ID_APP, ID_LINE, ID_D08, ID_D10, ID_SITES,
    BoundLabel('D08a', 'TBytes', 'Create', 'System.@intrinsic.DynArray.Create', 'intrinsic'),
    BoundLabel('D08b', 'TArray<Integer>', 'Create', 'System.@intrinsic.DynArray.Create', 'intrinsic'),
    BoundLabel('D08c', 'TArray<string>', 'Create', 'System.@intrinsic.DynArray.Create', 'intrinsic'), ID_D08D,
    BoundLabel('D10a', 'B', 'OnClick', 'Lib.Controls.TButtonX.OnClick', 'indirect'),
    BoundLabel('D10b', 'B', 'FOnPing', 'Lib.Controls.TButtonX.FOnPing', 'indirect'),
    BoundLabel('C1', 'B', 'Click', 'Lib.Controls.TButtonX.Click', ''),
    BoundLabel('C2', 'TStrX', 'Create', 'Lib.Controls.TStrX.Create', ''),
    NoneLabel('C3', 'TNope', 'Create'), NoneLabel('C4', 'TBytes', 'Nothing'), ID_C5, ID_F1, ID_F2]);
  TDUnitX.RegisterTestFixture(TDLV170tRecvIntrinsicLateboundTest);

end.
