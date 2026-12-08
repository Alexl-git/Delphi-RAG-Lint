unit DLT.T3s2.T6bRedcastLib;

/// <summary>Twin of run_v163_T6b_redcast_lib.ps1 (1.63 EXT-READERS T6b): redundant-cast proves a cast to a LIBRARY type whose operand is a LIBRARY member (`TLibStrings(FMemo.Lines)`, `TLibComp(Owner)`), reading the member's declared type from the library index; down-casts stay unfixed and `--library-db none` fixes neither library site.</summary>
/// <remarks>Same 9 checks as the runner (I1, I2, PC, D1, D2, N1, N2, N3, L1 -> 9 tests). Fixture tests\fixtures\v163\t6-redcast-lib: lib\ is the stand-in library, indexed into a SCRATCH DB (never a real library DB); uT6Cast.pas is the project. `lint --fix --format json` is a plan (nothing is written) and runs in a SPAWNED engine. Category t3s2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_T6b_redcast_lib.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s2')]
  TDLT3s2T6bRedcastLibTest = class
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
    procedure T1T6bCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T3s2.Common;

type
  /// <summary>The lines of the redundant-cast fixes of one plan.</summary>
  TFixes = record
    Ok: Boolean;
    Lines: TArray<Integer>;
  end;

/// <summary>Spawns `lint --fix --fix-rule redundant-cast` (a plan) against a library and returns the fixed lines.</summary>
function PlanFixes(pFx: TC4Fx; const pDb, pLib: string): TFixes;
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

procedure TDLT3s2T6bRedcastLibTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s2t6b');
  try
    var Src: string:= TDLPaths.Repo('tests\fixtures\v163\t6-redcast-lib');
    TDirectory.CreateDirectory(Fx.P('lib'));
    for var F: string in TDirectory.GetFiles(Src + '\lib') do
      TFile.Copy(F, Fx.P('lib\' + ExtractFileName(F)));
    var Lib: string:= Fx.P('lib.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Lib, '--library-db', 'none']);
    FRec.Add('I1 the stand-in library indexes', Ix.ExitCode = 0, 'exit ' + IntToStr(Ix.ExitCode));
    TDirectory.CreateDirectory(Fx.P('p'));
    TFile.Copy(Src + '\uT6Cast.pas', Fx.P('p\uT6Cast.pas'));
    var Db: string:= Fx.P('p.sqlite');
    Ix:= TT3.Go(Fx, ['index', Fx.P('p'), '--db', Db, '--library-db', Lib]);
    FRec.Add('I2 the project indexes', Ix.ExitCode = 0, 'exit ' + IntToStr(Ix.ExitCode));
    var Wth: TFixes:= PlanFixes(Fx, Db, Lib);
    var Non: TFixes:= PlanFixes(Fx, Db, 'none');
    var Wd: string:= 'fixes=' + TT3.Show(Wth.Lines);
    var Nd: string:= 'fixes=' + TT3.Show(Non.Lines);
    FRec.Add('PC 20 TLibStrings(S) is a fix', Wth.Ok and TT3.Has(Wth.Lines, 20), Wd);  // dl:ok magic-literal@a65c -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('D1 21 TLibStrings(FMemo.Lines) is a fix', Wth.Ok and TT3.Has(Wth.Lines, 21), Wd);  // dl:ok large-magic-number@b75e, magic-literal@b75e -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('D2 22 TLibComp(Owner) is a fix', Wth.Ok and TT3.Has(Wth.Lines, 22), Wd);  // dl:ok large-magic-number@6148, magic-literal@6148 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('N1 23 TLibStringList(FMemo.Lines) (down-cast) is no fix', Wth.Ok and not TT3.Has(Wth.Lines, 23), Wd);  // dl:ok large-magic-number@85e9, magic-literal@85e9 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('N2 24 TLibMemo(FMemo.Owner) is no fix', Wth.Ok and not TT3.Has(Wth.Lines, 24), Wd);  // dl:ok magic-literal@8489 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('N3 25 TLibStrings(FMemo) is no fix', Wth.Ok and not TT3.Has(Wth.Lines, 25), Wd);  // dl:ok large-magic-number@a9ee, magic-literal@a9ee -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('L1 control: --library-db none fixes neither 21 nor 22', Non.Ok and not TT3.Has(Non.Lines, 21) and not TT3.Has(Non.Lines, 22), Nd);  // dl:ok large-magic-number@0331, magic-literal@0331 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s2T6bRedcastLibTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s2T6bRedcastLibTest.T1T6bCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1T6bCheck', ['I1 the stand-in library indexes', 'I2 the project indexes', 'PC 20 TLibStrings(S) is a fix', 'D1 21 TLibStrings(FMemo.Lines) is a fix',
    'D2 22 TLibComp(Owner) is a fix', 'N1 23 TLibStringList(FMemo.Lines) (down-cast) is no fix', 'N2 24 TLibMemo(FMemo.Owner) is no fix',
    'N3 25 TLibStrings(FMemo) is no fix', 'L1 control: --library-db none fixes neither 21 nor 22']);
  TDUnitX.RegisterTestFixture(TDLT3s2T6bRedcastLibTest);

end.
