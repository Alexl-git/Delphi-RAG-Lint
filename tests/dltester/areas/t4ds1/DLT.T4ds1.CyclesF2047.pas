unit DLT.T4ds1.CyclesF2047;

/// <summary>Twin of run_cycles_f2047.ps1 (N-09): `cycles --f2047 [--unit]` reports only the cycles made entirely of interface uses edges, with the symbols forcing each edge and the next commands.</summary>
/// <remarks>All 12 checks the runner prints (1:1; the runner's "--f2047 json parses" failure branch has no passing form). Fixture written into a scratch folder. Every engine call is a spawned engine (TT3.Go). Category t4ds1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cycles_f2047.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds1')]
  TDLT4ds1CyclesF2047Test = class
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
    procedure T1CyclesF2047Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds1.Common;

/// <summary>The group objects of a cycles --format json output (a top-level array).</summary>
function Groups(const pText: string; out pRoot: TJSONValue): TArray<TJSONValue>;
begin
  Result:= nil;
  pRoot:= TT4.Parse(pText);
  if pRoot is TJSONArray then
    for var G: TJSONValue in TJSONArray(pRoot) do
      Result:= Result + [G]
  else if pRoot is TJSONObject then
    Result:= [pRoot];
end;

/// <summary>The units array of a group, sorted and comma-joined.</summary>
function UnitsOf(pGroup: TJSONValue): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    var A: TJSONValue:= pGroup.FindValue('units');
    if A is TJSONArray then
      for var U: TJSONValue in TJSONArray(A) do
        L.Add(U.Value);
    L.Sort;
    Result:= '';
    for var S: string in L do
      Result:= Result + (if Result = '' then '' else ',') + S;
  finally
    L.Free;
  end;
end;

procedure TDLT4ds1CyclesF2047Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1f2047');
  var RootA: TJSONValue:= nil;
  var RootB: TJSONValue:= nil;
  try
    Fx.Put('src\FA.pas', 'unit FA;'#10'interface'#10'uses FB;'#10'type'#10'  TA = class'#10'    FPeer: TB;'#10'  end;'#10'implementation'#10'end.'#10);
    Fx.Put('src\FB.pas', 'unit FB;'#10'interface'#10'uses FA;'#10'type'#10'  TB = class'#10'    FPeer: TA;'#10'  end;'#10'implementation'#10'end.'#10);
    Fx.Put('src\IC.pas', 'unit IC;'#10'interface'#10'uses ID;'#10'type'#10'  TC = class'#10'    FPeer: TD;'#10'  end;'#10'implementation'#10'end.'#10);
    Fx.Put('src\ID.pas', 'unit ID;'#10'interface'#10'type'#10'  TD = class'#10'  end;'#10'implementation'#10'uses IC;'#10'end.'#10);
    var Db: string:= Fx.P('f.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db, '--library-db', 'none']);
    FRec.Add('fixture indexed', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));

    var All: TDLProcResult:= TT3.Go(Fx, ['cycles', '--db', Db, '--library-db', 'none', '--format', 'json']);
    var AllG: TArray<TJSONValue>:= Groups(All.StdOut, RootA);
    FRec.Add('plain cycles reports both groups (FA/FB and IC/ID)', Length(AllG) = 2, 'groups=' + IntToStr(Length(AllG)));  // dl:ok magic-literal@c4a1 -- REVIEWED 2026-12-06 DTEST4D: expected group count copied from the runner check
    var Cau: TDLProcResult:= TT3.Go(Fx, ['cycles', '--db', Db, '--library-db', 'none', '--causes']);
    FRec.Add('--causes text still names the forcing symbol',
      Cau.StdOut.Contains('fa''s INTERFACE needs fb via:') and TRegEx.IsMatch(Cau.StdOut, 'line \d+: TB\s+\['));

    var J: TDLProcResult:= TT3.Go(Fx, ['cycles', '--db', Db, '--library-db', 'none', '--f2047', '--format', 'json']);
    FRec.Add('--f2047 json exits 0', J.ExitCode = 0, 'exit=' + IntToStr(J.ExitCode) + ' err=' + J.StdErr);
    var G: TArray<TJSONValue>:= Groups(J.StdOut, RootB);
    FRec.Add('exactly the interface-only group', (Length(G) = 1) and (UnitsOf(G[0]) = 'fa,fb'), J.StdOut);
    var EdgesOk: Boolean:= False;
    var SymOk: Boolean:= False;
    var CmdOk: Boolean:= False;
    if Length(G) = 1 then
    begin
      var E: TJSONValue:= G[0].FindValue('edges');
      if E is TJSONArray then
      begin
        EdgesOk:= TJSONArray(E).Count = 2;
        for var Ed: TJSONValue in TJSONArray(E) do
          if (TT4.Js(Ed, 'from') = 'fa') and (TT4.Js(Ed, 'to') = 'fb') then
          begin
            var Sy: TJSONValue:= Ed.FindValue('symbols');
            if Sy is TJSONArray then
              for var S: TJSONValue in TJSONArray(Sy) do
                if TT4.Js(S, 'name') = 'TB' then
                  SymOk:= True;
          end;
      end;
      CmdOk:= TT4.Js(G[0], 'plan').Contains('--plan') and TT4.Js(G[0], 'fix').Contains('--fix --project "<X.dproj>" --unit fa');
    end;
    FRec.Add('both interface edges listed', EdgesOk);
    FRec.Add('fa->fb carries symbol TB', SymOk);
    FRec.Add('plan and fix commands present', CmdOk);

    var T: TDLProcResult:= TT3.Go(Fx, ['cycles', '--db', Db, '--library-db', 'none', '--f2047', '--unit', 'FB']);
    FRec.Add('--unit FB (dcc spelling) text lists the group and its fix',
      (T.ExitCode = 0) and (T.StdOut.Contains('fa <-> fb') or T.StdOut.Contains('fb <-> fa')) and T.StdOut.Contains('--unit fb'), T.StdOut);
    FRec.Add('text names the edge symbol', T.StdOut.Contains('INTERFACE uses fb via:') and T.StdOut.Contains('TB'));

    var N: TDLProcResult:= TT3.Go(Fx, ['cycles', '--db', Db, '--library-db', 'none', '--f2047', '--unit', 'IC']);
    FRec.Add('--unit of an implementation-broken cycle: exit 0 + note', (N.ExitCode = 0) and N.StdOut.Contains('IC is in no interface-only cycle'), 'exit=' + IntToStr(N.ExitCode) + ' out=' + N.StdOut);
    var P: TDLProcResult:= TT3.Go(Fx, ['cycles', '--db', Db, '--library-db', 'none', '--f2047', '--plan']);
    FRec.Add('--f2047 with --plan is refused (exit 2)', P.ExitCode = 2, 'exit=' + IntToStr(P.ExitCode));  // dl:ok magic-literal@77d3 -- REVIEWED 2026-12-06 DTEST4D: expected exit code copied from the runner check
  finally
    RootA.Free;
    RootB.Free;
    Fx.Free;
  end;
end;

procedure TDLT4ds1CyclesF2047Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1CyclesF2047Test.T1CyclesF2047Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CyclesF2047Check', ['fixture indexed', 'plain cycles reports both groups (FA/FB and IC/ID)', '--causes text still names the forcing symbol',
    '--f2047 json exits 0', 'exactly the interface-only group', 'both interface edges listed', 'fa->fb carries symbol TB', 'plan and fix commands present',
    '--unit FB (dcc spelling) text lists the group and its fix', 'text names the edge symbol', '--unit of an implementation-broken cycle: exit 0 + note',
    '--f2047 with --plan is refused (exit 2)']);
  TDUnitX.RegisterTestFixture(TDLT4ds1CyclesF2047Test);

end.
