unit DLT.T4ds1.CyclesHub;

/// <summary>Twin of run_cycles_hub.ps1 (hub-SCC P1): `cycles --hub` prints per group the hub units, the edges and reference weights on each side, the spoke-to-hub surface, the hub-to-spoke shapes and the dead uses inside the group, as text and as JSON.</summary>
/// <remarks>All 20 checks the runner prints (1:1). Fixture (star H/S1..S3 and knot A..D) written into a scratch folder. Every engine call is a spawned engine (TT3.Go). Category t4ds1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cycles_hub.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds1')]
  TDLT4ds1CyclesHubTest = class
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
    procedure T1CyclesHubCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds1.Common;

/// <summary>Whether a JSON array under a key holds the given string.</summary>
function ArrHas(pObj: TJSONValue; const pKey, pItem: string): Boolean;
begin
  Result:= False;
  var A: TJSONValue:= pObj.FindValue(pKey);
  if A is TJSONArray then
    for var V: TJSONValue in TJSONArray(A) do
      if V.Value = pItem then
        Exit(True);
end;

/// <summary>Number of items of a JSON array under a key (0 when absent).</summary>
function ArrCount(pObj: TJSONValue; const pKey: string): Integer;
begin
  var A: TJSONValue:= pObj.FindValue(pKey);
  Result:= (if A is TJSONArray then TJSONArray(A).Count else 0);
end;

procedure TDLT4ds1CyclesHubTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1hub');
  var Root1: TJSONValue:= nil;
  var Root2: TJSONValue:= nil;
  try
    Fx.Put('src\H.pas', 'unit H;'#10'interface'#10'type'#10'  TH = class'#10'  public'#10'    F1: Integer;'#10'    F2: Integer;'#10'    procedure M;'#10'  end;'#10 +
      'var'#10'  GH: TH;'#10'procedure Boot;'#10'implementation'#10'uses S1, S2, S3;'#10'procedure TH.M;'#10'begin'#10'  F2 := F1;'#10'end;'#10 +
      'procedure Boot;'#10'begin'#10'  GH := TH.Create;'#10'  GS1 := TS1.Create;'#10'  GS1.Load;'#10'  GS2 := TS2.Create;'#10'  GS2.Load;'#10'  GS3 := TS3.Create;'#10'  GS3.Load;'#10'end;'#10'end.'#10);
    for var N: Integer:= 1 to 3 do  // dl:ok magic-literal@50a1 -- REVIEWED 2026-12-06 DTEST4D: expected fixture count / exit code / line number copied from the runner check
    begin
      var Extra: string:= (if N = 3 then ', S1' else '');  // dl:ok magic-literal@f67a -- REVIEWED 2026-12-06 DTEST4D: expected fixture count / exit code / line number copied from the runner check
      var S: string:= 'S' + IntToStr(N);
      Fx.Put('src\' + S + '.pas', 'unit ' + S + ';'#10'interface'#10'type'#10'  T' + S + ' = class'#10'  public'#10'    procedure Load;'#10'  end;'#10'var'#10'  G' + S + ': T' + S + ';'#10 +
        'implementation'#10'uses H' + Extra + ';'#10'procedure T' + S + '.Load;'#10'begin'#10'  GH.F1 := ' + IntToStr(N) + ';'#10'  GH.M;'#10'end;'#10'end.'#10);
    end;
    Fx.Put('src\A.pas', 'unit A;'#10'interface'#10'procedure PA;'#10'implementation'#10'uses B;'#10'procedure PA;'#10'begin'#10'  PB;'#10'end;'#10'end.'#10);
    Fx.Put('src\B.pas', 'unit B;'#10'interface'#10'procedure PB;'#10'implementation'#10'uses A, C;'#10'procedure PB;'#10'begin'#10'  PA;'#10'  PC;'#10'end;'#10'end.'#10);
    Fx.Put('src\C.pas', 'unit C;'#10'interface'#10'procedure PC;'#10'implementation'#10'uses D;'#10'procedure PC;'#10'begin'#10'  PD;'#10'end;'#10'end.'#10);
    Fx.Put('src\D.pas', 'unit D;'#10'interface'#10'procedure PD;'#10'implementation'#10'uses C, A;'#10'procedure PD;'#10'begin'#10'  PC;'#10'  PA;'#10'end;'#10'end.'#10);

    var Db: string:= Fx.P('hub.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db, '--library-db', 'none']);
    FRec.Add('fixture indexed', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));

    var All: TDLProcResult:= TT3.Go(Fx, ['cycles', '--db', Db, '--library-db', 'none', '--format', 'json']);
    var AllJ: TJSONValue:= TT4.Parse(All.StdOut);
    try
      var NG: Integer:= (if AllJ is TJSONArray then TJSONArray(AllJ).Count else 0);
      FRec.Add('plain cycles reports both groups (star and knot)', NG = 2, 'groups=' + IntToStr(NG));
    finally
      AllJ.Free;
    end;
    var Plain: TDLProcResult:= TT3.Go(Fx, ['cycles', '--db', Db, '--library-db', 'none']);
    FRec.Add('without --hub no hub line is printed', (Plain.ExitCode = 0) and not TRegEx.IsMatch(Plain.StdOut, '(?m)^\s+hub |hubs: none|zero-ref edges'));

    var T: TDLProcResult:= TT3.Go(Fx, ['cycles', '--db', Db, '--library-db', 'none', '--hub']);
    var O: string:= T.StdOut;
    FRec.Add('--hub exits 0', T.ExitCode = 0, 'exit=' + IntToStr(T.ExitCode) + ' err=' + T.StdErr);
    FRec.Add('star: hub h with 3 in / 3 out implementation edges', TRegEx.IsMatch(O, 'hub h: in 3 edges \(3 impl, 0 intf\) \d+ refs, the in-side alone breaks the group: yes; out 3 edges \(3 impl, 0 intf\) \d+ refs, the out-side alone: yes'), O);
    FRec.Add('star: spoke->hub surface is the one global with its member names', TRegEx.IsMatch(O, 'spoke->hub surface: 1 symbols -- var GH \d+ refs in 3 units \(2 member names: (F1 \d+, M \d+|M \d+, F1 \d+)\)'));
    FRec.Add('star: hub->spoke surface counts the constructions and var writes', TRegEx.IsMatch(O, 'hub->spoke surface: 3 constructions, 3 var writes, \d+ var reads, \d+ method calls in 3 units'));
    FRec.Add('star: lighter side is spoke->hub', TRegEx.IsMatch(O, 'lighter side: spoke->hub \(1 hub symbols vs 3 spoke surfaces\)'));
    FRec.Add('star: the dead S3 -> S1 edge is the one zero-ref edge of 7', TRegEx.IsMatch(O, 'zero-ref edges inside the group: 1 of 7'));
    FRec.Add('knot: hubs: none', TRegEx.IsMatch(O, 'hubs: none \(no single unit whose removal leaves the group acyclic\)'));

    var J: TDLProcResult:= TT3.Go(Fx, ['cycles', '--db', Db, '--library-db', 'none', '--hub', '--format', 'json']);
    FRec.Add('--hub json exits 0', J.ExitCode = 0, 'exit=' + IntToStr(J.ExitCode) + ' err=' + J.StdErr);
    Root1:= TT4.Parse(J.StdOut);
    var Star: TJSONValue:= nil;
    var Knot: TJSONValue:= nil;
    var NStar: Integer:= 0;
    var NKnot: Integer:= 0;
    if Root1 is TJSONArray then
      for var G: TJSONValue in TJSONArray(Root1) do
      begin
        if ArrHas(G, 'units', 'h') then
        begin
          Star:= G;
          Inc(NStar);
        end;
        if ArrHas(G, 'units', 'a') then
        begin
          Knot:= G;
          Inc(NKnot);
        end;
      end;
    FRec.Add('json: both groups present', (NStar = 1) and (NKnot = 1), 'star=' + IntToStr(NStar) + ' knot=' + IntToStr(NKnot));
    var OneHub: Boolean:= False;
    var EdgesOk: Boolean:= False;
    var S2hOk: Boolean:= False;
    var H2sOk: Boolean:= False;
    var LightOk: Boolean:= False;
    if (NStar = 1) and (ArrCount(Star, 'hubs') = 1) then
    begin
      var H: TJSONValue:= TJSONArray(Star.FindValue('hubs')).Items[0];
      OneHub:= TT4.Js(H, 'unit') = 'h';
      EdgesOk:= (TT4.Js(H, 'in.edges') = '3') and (TT4.Js(H, 'out.edges') = '3') and (TT4.Js(H, 'in.breaks_alone') = 'true') and
        (TT4.Js(H, 'out.breaks_alone') = 'true') and (TT4.Js(H, 'in.intf_edges') = '0');
      var S2h: TJSONValue:= H.FindValue('spoke_to_hub');
      if (S2h is TJSONArray) and (TJSONArray(S2h).Count = 1) then
      begin
        var S0: TJSONValue:= TJSONArray(S2h).Items[0];
        var Mem: TJSONValue:= S0.FindValue('members');
        var HasF1: Boolean:= False;
        var HasM: Boolean:= False;
        var NMem: Integer:= 0;
        if Mem is TJSONArray then
        begin
          NMem:= TJSONArray(Mem).Count;
          for var Mm: TJSONValue in TJSONArray(Mem) do
          begin
            if TT4.Js(Mm, 'name') = 'F1' then
              HasF1:= True;
            if TT4.Js(Mm, 'name') = 'M' then
              HasM:= True;
          end;
        end;
        S2hOk:= (TT4.Js(S0, 'kind') = 'var') and (TT4.Js(S0, 'name') = 'GH') and (TT4.Js(S0, 'units') = '3') and HasF1 and HasM and (NMem = 2);  // dl:ok boolean-expression-complexity@c971 -- REVIEWED 2026-12-06 DTEST4D: predicate transcribed one to one from the runner check; splitting it would hide the correspondence
      end;
      H2sOk:= (TT4.Js(H, 'hub_to_spoke.construction') = '3') and (TT4.Js(H, 'hub_to_spoke.var_write') = '3') and (TT4.Js(H, 'hub_to_spoke.units') = '3');
      LightOk:= TT4.Js(H, 'lighter_side') = 'spoke->hub';
    end;
    FRec.Add('json star: exactly one hub, h', OneHub, J.StdOut);
    FRec.Add('json star: in/out edges 3/3, both sides break alone', EdgesOk);
    FRec.Add('json star: spoke_to_hub = var GH with members F1 and M', S2hOk);
    FRec.Add('json star: hub_to_spoke construction 3, var_write 3, units 3', H2sOk);
    FRec.Add('json star: lighter_side spoke->hub', LightOk);
    FRec.Add('json star: zero_ref_edges 1', (NStar = 1) and (TT4.Js(Star, 'zero_ref_edges') = '1'), 'zero=' + TT4.Js(Star, 'zero_ref_edges'));
    FRec.Add('json knot: no hubs', (NKnot = 1) and (ArrCount(Knot, 'hubs') = 0));
    FRec.Add('json knot: zero_ref_edges 0 (every edge carries a call)', (NKnot = 1) and (TT4.Js(Knot, 'zero_ref_edges') = '0'), 'zero=' + TT4.Js(Knot, 'zero_ref_edges'));
    Root2:= nil;
  finally
    Root1.Free;
    Root2.Free;
    Fx.Free;
  end;
end;

procedure TDLT4ds1CyclesHubTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1CyclesHubTest.T1CyclesHubCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CyclesHubCheck', ['fixture indexed', 'plain cycles reports both groups (star and knot)', 'without --hub no hub line is printed', '--hub exits 0',
    'star: hub h with 3 in / 3 out implementation edges', 'star: spoke->hub surface is the one global with its member names',
    'star: hub->spoke surface counts the constructions and var writes', 'star: lighter side is spoke->hub',
    'star: the dead S3 -> S1 edge is the one zero-ref edge of 7', 'knot: hubs: none', '--hub json exits 0', 'json: both groups present',
    'json star: exactly one hub, h', 'json star: in/out edges 3/3, both sides break alone', 'json star: spoke_to_hub = var GH with members F1 and M',
    'json star: hub_to_spoke construction 3, var_write 3, units 3', 'json star: lighter_side spoke->hub', 'json star: zero_ref_edges 1', 'json knot: no hubs',
    'json knot: zero_ref_edges 0 (every edge carries a call)']);
  TDUnitX.RegisterTestFixture(TDLT4ds1CyclesHubTest);

end.
