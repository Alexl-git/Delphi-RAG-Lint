unit DLT.T4e8.RenameDottedSpecifier;

/// <summary>Twin of run_rename_dotted_specifier.ps1 (RF 150): `property Tally: Integer read FRec.Count write FRec.Count` -- the
/// dotted specifier head is typed, so renaming TRec.Count plans clean, passes the engine's compile gate, keeps the program
/// output and leaves the unrelated TOtherRec.Count alone. Fixture tests\fixtures\refactor\rename_dotspec.</summary>
/// <remarks>The lab is built (msbuild) and the apply runs the engine's compile gate, both under one TT4eDcc slot, in the scratch
/// folder. Without rsvars.bat the tests pass with the runner's SKIP text. The runner's 7 checks -> 7 tests. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_dotted_specifier.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8RenameDottedSpecifierTest = class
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
    procedure TT4e8RenameDottedSpecifierCheck(const pId: string);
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
  C_APPLY = 'c1 apply: through the gate, exit 0';
  C_SAME = 'c1 stdout identical to the untouched build';
  C_TAILS = 'c1 both specifier tails renamed';
  C_P1 = 'p1 TOtherRec.Count and its specifier stay';

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_PRINTS, C_PLAN, C_APPLY, C_SAME, C_TAILS, C_P1];
end;

procedure TDLT4e8RenameDottedSpecifierTest.SetupFixture;  // dl:ok duplicate-code@6cee -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat';
    Exit;
  end;
  var Fx: TT4e8Fx:= TT4e8Fx.Create('t4e8dotspec');
  try
    try
      var L: TT4e8RenameLab:= TT4e8RenameLab.Create(Fx, 'tests\fixtures\refactor\rename_dotspec', 'DsRen', 'DsUse.pas');
      try
        L.IndexStubLibrary;
        var Base: TT4e8Lab:= L.NewLab;
        var B: TDLProcResult:= L.BuildLab(Base.Root);
        FRec.Add(C_BUILD, TT4e8.BuildOk(B), TT4e8.Tail(B.StdOut, TAIL_LINES));
        var Expected: string:= L.StdoutOf(Base.Root);
        FRec.Add(C_PRINTS, C4Rx(Expected, 'tally 7') and C4Rx(Expected, 'extra 3'), Expected);
        var P: TT4e8Lab:= L.NewLab;
        var Pl: TC4Res:= L.Plan(P, 'DsTypes.TRec.Count', 'Num');
        FRec.Add(C_PLAN, (Pl.Code = 0) and (Pl.J <> nil) and (TT4e8RenameLab.ArrCount(Pl.J, 'refusals') = 0), Pl.Out);
        var A: TDLProcResult:= L.Apply(P, 'DsTypes.TRec.Count', 'Num');
        FRec.Add(C_APPLY, (A.ExitCode = 0) and C4Rx(A.Both, 'compile gate'), A.Both);
        var After: string:= L.StdoutOf(P.Root);
        FRec.Add(C_SAME, After = Expected, After);
        var T: string:= L.TextOf(TPath.Combine(P.Root, 'DsTypes.pas'));
        FRec.Add(C_TAILS, T.Contains('read FRec.Num write FRec.Num') and T.Contains('    Num: Integer;'), 'DsTypes.pas after apply');
        FRec.Add(C_P1, T.Contains('read FOth.Count write FOth.Count') and
          T.Contains('  TOtherRec = record'#13#10'    Count: Integer;'), 'DsTypes.pas after apply');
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

procedure TDLT4e8RenameDottedSpecifierTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8RenameDottedSpecifierTest.TT4e8RenameDottedSpecifierCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8RenameDottedSpecifierCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8RenameDottedSpecifierTest);

end.
