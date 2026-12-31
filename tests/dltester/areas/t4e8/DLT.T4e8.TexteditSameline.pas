unit DLT.T4e8.TexteditSameline;

/// <summary>Twin of run_textedit_sameline.ps1: TTextEditApplier.Apply applies two same-line, differing-length replace edits
/// back-to-front (column DESC tiebreak). The runner builds tests\autotest\fixtures\textedit\SameLineHarness.dpr (dcc64 -CC
/// -U core;refactor;preprocess -NS System) and compares the exe's trimmed output with 'FIRST := X;'.</summary>
/// <remarks>FIXDCC: build through TT4e8.BuildRun (gated, exe + dcu in a TC4Fx scratch folder; the runner wrote them into the
/// tree). The runner has no rsvars gate (a missing compiler fails its build check); the twin skips with a SKIP text so a
/// machine without RAD Studio stays green. 2 checks -> 2 tests. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_textedit_sameline.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8TexteditSamelineTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Builds and runs the harness once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e8TexteditSamelineCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e8.Common;

const
  TAIL_LINES = 8;
  EXPECT = 'FIRST := X;';
  C_BUILD = 'SameLineHarness.dpr builds (Win64 Debug)';
  C_SAME = 'Same-line edits apply back-to-front (right edit first)';

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_SAME];
end;

procedure TDLT4e8TexteditSamelineTest.SetupFixture;  // dl:ok duplicate-code@463d -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4e8textedit1');
  try
    try
      var B, R: TDLProcResult;
      var Ok: Boolean:= TT4e8.BuildRun(Fx, TDLPaths.Repo('tests\autotest\fixtures\textedit'), 'SameLineHarness.dpr',
        '-CC -U"' + TDLPaths.Repo('src\core') + ';' + TDLPaths.Repo('src\refactor') + ';' + TDLPaths.Repo('src\preprocess') + ';' + TDLPaths.Repo('src\index') +
        '" -NS"System"', False, [], B, R);
      FRec.Add(C_BUILD, Ok, TT4e8.Tail(B.StdOut, TAIL_LINES));
      if Ok then
        FRec.Add(C_SAME, R.Both.Trim = EXPECT, 'got=''' + R.Both.Trim + ''' expect=''' + EXPECT + '''')
      else
        TT4e8.NotReached(FRec, Ids, FRec.Count, 'harness did not build');
    except
      on E: Exception do
        TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8TexteditSamelineTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8TexteditSamelineTest.TT4e8TexteditSamelineCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8TexteditSamelineCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8TexteditSamelineTest);

end.
