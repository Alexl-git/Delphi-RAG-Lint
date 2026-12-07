unit DLT.T4bs2.ObjectLeakOwned;

/// <summary>Twin of run_object_leak_owned.ps1 (DTEST4B slice 2, 1.68): object-leak through check-ast on the objleak-owned fixture: an owner-parented TLabel.Create(Self) is not flagged, an ownerless TStringList and TLabel.Create(nil) are.</summary>
/// <remarks>Spawned engine on a scratch copy of tests\lint-project\objleak-owned (the runner also copied the win64 DLLs beside the exe when missing; the twin does not write into the engine folder). Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_object_leak_owned.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2ObjectLeakOwnedTest = class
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
    procedure T1ObjectLeakOwnedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common;

procedure TDLT4bs2ObjectLeakOwnedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2leakowned');
  try
    Fx.CopyFixture('tests\lint-project\objleak-owned');
    var Db: string:= Fx.P('objleak_owned.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.Work, '--db', Db]);
    FRec.Add('index exits 0', Ix.ExitCode = 0, 'exit ' + IntToStr(Ix.ExitCode));
    FRec.Add('db built', TFile.Exists(Db));
    var Ast: TDLProcResult:= TT3.Go(Fx, ['check-ast', Fx.P('objleakowned.pas'), '--db', Db, '--format', 'json']);
    var Leaks: TArray<TTwinFind>:= TTwinKit.FindsOf(Ast.StdOut);
    var Lines: TArray<Integer>:= TT3.LinesOf(Leaks, 'object-leak');
    FRec.Add('owner-parented lbl (TLabel.Create(Self)) NOT flagged', not TT3.Has(Lines, 35), TT3.Show(Lines));  // dl:ok large-magic-number@e1d4, magic-literal@e1d4 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('genuine leak: TStringList.Create (no owner) IS flagged', TT3.Has(Lines, 45), TT3.Show(Lines));  // dl:ok large-magic-number@1ca1, magic-literal@1ca1 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('genuine leak: TLabel.Create(nil) (explicit nil owner) IS flagged', TT3.Has(Lines, 54), TT3.Show(Lines));  // dl:ok large-magic-number@7b48, magic-literal@7b48 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs2ObjectLeakOwnedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2ObjectLeakOwnedTest.T1ObjectLeakOwnedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1ObjectLeakOwnedCheck', [
    'index exits 0', 'db built', 'owner-parented lbl (TLabel.Create(Self)) NOT flagged', 'genuine leak: TStringList.Create (no owner) IS flagged',
    'genuine leak: TLabel.Create(nil) (explicit nil owner) IS flagged']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2ObjectLeakOwnedTest);

end.
