unit DLT.T4e8.RenameDelegation;

/// <summary>Twin of run_rename_delegation.ps1 (RF 150): `rename` follows an `implements` delegation -- renaming IFoo.Bar also
/// renames TBare.Bar (a delegate class that does not list IFoo), the apply passes the compile gate and keeps the program output;
/// an unrelated TOther.Bar stays out of the group; a delegate class that lacks the member is refused [implements-unindexed].
/// Fixture tests\fixtures\refactor\rename_deleg.</summary>
/// <remarks>The lab is built (msbuild) and the apply runs the engine's compile gate, both under one TT4eDcc slot, in the scratch
/// folder. Without rsvars.bat the tests pass with the runner's SKIP text. The runner's 10 checks -> 10 tests. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_delegation.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8RenameDelegationTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Builds, plans and applies once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e8RenameDelegationCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T4e8.Common,
  DLT.T4e8.RenameLab;

const
  TAIL_LINES = 8;
  C_BUILD = 'fixture compiles untouched';
  C_PRINTS = 'fixture prints';
  C_PLAN = 'c1 plan: no refusal';
  C_GROUP = 'c1 plan: the delegate class member is in the group';
  C_APPLY = 'c1 apply: through the gate, exit 0';
  C_SAME = 'c1 stdout identical to the untouched build';
  C_RENAMED = 'c1 TBare.Bar renamed (declaration and implementation)';
  C_P1PLAN = 'p1 plan: no refusal';
  C_P1GROUP = 'p1 plan: TOther.Bar is not in the group';
  C_P2 = 'p2 plan names [implements-unindexed]';

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_PRINTS, C_PLAN, C_GROUP, C_APPLY, C_SAME, C_RENAMED, C_P1PLAN, C_P1GROUP, C_P2];
end;

function InList(const pList, pItem: string): Boolean;
begin
  Result:= (',' + pList + ',').Contains(',' + pItem + ',');
end;

procedure TDLT4e8RenameDelegationTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat';
    Exit;
  end;
  var Fx: TT4e8Fx:= TT4e8Fx.Create('t4e8deleg');
  try
    try
      var L: TT4e8RenameLab:= TT4e8RenameLab.Create(Fx, 'tests\fixtures\refactor\rename_deleg', 'DelRen', 'DelUse.pas');
      try
        L.IndexStubLibrary;
        var Base: TT4e8Lab:= L.NewLab;
        var B: TDLProcResult:= L.BuildLab(Base.Root);
        FRec.Add(C_BUILD, TT4e8.BuildOk(B), TT4e8.Tail(B.StdOut, TAIL_LINES));
        var Expected: string:= L.StdoutOf(Base.Root);
        FRec.Add(C_PRINTS, C4Rx(Expected, 'bare bar') and C4Rx(Expected, 'full bar'), Expected);
        var P: TT4e8Lab:= L.NewLab;
        var Pl: TC4Res:= L.Plan(P, 'DelTypes.IFoo.Bar', 'Baz');
        FRec.Add(C_PLAN, (Pl.Code = 0) and (Pl.J <> nil) and (TT4e8RenameLab.ArrCount(Pl.J, 'refusals') = 0), Pl.Out);
        FRec.Add(C_GROUP, InList(TT4e8RenameLab.JoinStrings(Pl.J, 'group'), 'DelTypes.TBare.Bar'),
          TT4e8RenameLab.JoinStrings(Pl.J, 'group'));
        var A: TDLProcResult:= L.Apply(P, 'DelTypes.IFoo.Bar', 'Baz');
        FRec.Add(C_APPLY, (A.ExitCode = 0) and C4Rx(A.Both, 'compile gate'), A.Both);
        var After: string:= L.StdoutOf(P.Root);
        FRec.Add(C_SAME, After = Expected, After);
        var T: string:= L.TextOf(TPath.Combine(P.Root, 'DelTypes.pas'));
        FRec.Add(C_RENAMED, T.Contains('procedure Baz;') and T.Contains('procedure TBare.Baz;') and
          not T.Contains('procedure TBare.Bar;'), 'DelTypes.pas after apply');
        var P1: TT4e8Lab:= L.NewLab('DelOther.pas');
        var Pl1: TC4Res:= L.Plan(P1, 'DelTypes.IFoo.Bar', 'Baz');
        FRec.Add(C_P1PLAN, (Pl1.Code = 0) and (TT4e8RenameLab.ArrCount(Pl1.J, 'refusals') = 0), Pl1.Out);
        FRec.Add(C_P1GROUP, not InList(TT4e8RenameLab.JoinStrings(Pl1.J, 'group'), 'DelOther.TOther.Bar'),
          TT4e8RenameLab.JoinStrings(Pl1.J, 'group'));
        var P2: TT4e8Lab:= L.NewLab('DelMiss.pas');
        var Pl2: TC4Res:= L.Plan(P2, 'DelTypes.IFoo.Bar', 'Baz');
        FRec.Add(C_P2, (Pl2.Code = 0) and InList(TT4e8RenameLab.RefusalKinds(Pl2.J), 'implements-unindexed'), Pl2.Out);
      finally
        L.Free;
      end;
    except
      on E: Exception do
        TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8RenameDelegationTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8RenameDelegationTest.TT4e8RenameDelegationCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8RenameDelegationCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8RenameDelegationTest);

end.
