unit DLT.T3s3.X4CastLib;

/// <summary>Twin of run_v163_X4_cast_lib.ps1. 1.63 EXT163-RES row X4 (G-79 E6 d): the redundant-cast reader proves `TLibList(L)` (L: TLibList, a class only the library declares) BY NAME from the platform library DB, so no cast-lib fact ships; the runner pins that reader against a stand-in library.</summary>
/// <remarks>Same 5 checks as the runner (I1, I2, D1 line 17 fix, N1 lines 15/16 no fix, L1 --library-db none -> 5 tests). Fixture tests\fixtures\v163\x4-cast-lib: lib\ = the stand-in library (indexed with --library-db none into a scratch DB), uX4.pas = the project; the plans are `lint --fix --fix-rule redundant-cast --format json` of a SPAWNED engine. Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_X4_cast_lib.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3X4CastLibTest = class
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
    procedure T1X4CastLibCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  System.JSON,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T3s2.Common;

type
  /// <summary>The lines of the redundant-cast fixes of one plan.</summary>
  TFixes = record
    Ok: Boolean;
    Lines: TArray<Integer>;
  end;

/// <summary>Spawns `lint --fix --fix-rule redundant-cast` (a plan) against a library and returns the fixed lines (the runner's Plan-Fixes).</summary>
function PlanFixes(pFx: TC4Fx; const pDb, pLib: string): TFixes;  // dl:ok duplicate-code@d530 -- REVIEWED 2026-12-05 DTEST3: each twin unit is one self-contained fixture transcribed check for check from its runner, and a lane edits only its own area folder (tests\dltester\README.md, Slicing); the repeated lines are the runners own scratch / index / lint sequence
begin
  Result.Ok:= False;
  var R: TDLProcResult:= TT3.Go(pFx, ['lint', '--fix', '--fix-rule', 'redundant-cast', '--db', pDb, '--library-db', pLib, '--format', 'json']);
  var J: TJSONValue:= TT3s2.Json(R.StdOut);
  try
    if J = nil then
      Exit;
    Result.Ok:= True;
    for var F: TJSONObject in C4Objs(J, 'fixes') do
      Result.Lines:= Result.Lines + [C4Int(F, 'line')];
  finally
    J.Free;
  end;
end;

procedure TDLT3s3X4CastLibTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3x4castlib');
  try
    const FxRel = 'tests\fixtures\v163\x4-cast-lib\';
    Fx.CopyFixture(FxRel + 'lib', 'lib');
    var Lib: string:= Fx.P('lib.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Lib, '--library-db', 'none']);
    FRec.Add('I1 the stand-in library indexes', Ix.ExitCode = 0, 'exit ' + IntToStr(Ix.ExitCode));
    TDirectory.CreateDirectory(Fx.P('p'));
    TFile.Copy(TDLPaths.Repo(FxRel + 'uX4.pas'), Fx.P('p\uX4.pas'));  // dl:ok duplicate-code@7b81 -- REVIEWED 2026-12-05 DTEST3: each twin unit is one self-contained fixture transcribed check for check from its runner, and a lane edits only its own area folder (tests\dltester\README.md, Slicing); the repeated lines are the runners own scratch / index / lint sequence
    var Db: string:= Fx.P('p.sqlite');
    Ix:= TT3.Go(Fx, ['index', Fx.P('p'), '--db', Db, '--library-db', Lib]);
    FRec.Add('I2 the project indexes', Ix.ExitCode = 0, 'exit ' + IntToStr(Ix.ExitCode));
    var Wth: TFixes:= PlanFixes(Fx, Db, Lib);
    var Non: TFixes:= PlanFixes(Fx, Db, 'none');
    FRec.Add('D1 17 TLibList(L) is a fix with the library', Wth.Ok and TT3.Has(Wth.Lines, 17), 'fixes=' + TT3.Show(Wth.Lines));  // dl:ok large-magic-number@23d4, magic-literal@23d4 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('N1 15/16 TLibList(O) (O: TObject) are no fix', Wth.Ok and not TT3.Has(Wth.Lines, 15) and not TT3.Has(Wth.Lines, 16), 'fixes=' + TT3.Show(Wth.Lines));  // dl:ok magic-literal@e9d1 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('L1 control: --library-db none does not fix 17', Non.Ok and not TT3.Has(Non.Lines, 17), 'fixes=' + TT3.Show(Non.Lines));  // dl:ok large-magic-number@f649, magic-literal@f649 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s3X4CastLibTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3X4CastLibTest.T1X4CastLibCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1X4CastLibCheck', ['I1 the stand-in library indexes', 'I2 the project indexes', 'D1 17 TLibList(L) is a fix with the library',
    'N1 15/16 TLibList(O) (O: TObject) are no fix', 'L1 control: --library-db none does not fix 17']);
  TDUnitX.RegisterTestFixture(TDLT3s3X4CastLibTest);

end.