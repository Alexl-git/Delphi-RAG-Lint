unit DLT.T3s2.P1GuardDrift;

/// <summary>Twin of run_v163_P1_guard_drift.ps1 (1.63 EXT163-PREP P1, CONTRACTS-163 rule R4): proves the DRIFT check of the extractor version guard CAN fail. Case A (positive control): an unmodified scratch copy of src\ and the baseline passes "no storage writer is outside the emit list"; case B: a top-level `procedure TSQLiteSymbolStore.PutV163Foo;` appended to the copy of DRagLint.Storage.SQLite.pas fails it, naming PutV163Foo.</summary>
/// <remarks>Same 2 checks as the runner (case A, case B -> 2 tests). The guard is native since 2.6 PS26-06A: ExtractorGuardStage copies what it reads, ExtractorGuardRun judges the copy; only the drift check is looked at. The twin makes ONE copy and edits it for case B after case A has run. The real tree is never written. Category t3s2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_P1_guard_drift.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s2')]
  TDLT3s2P1GuardDriftTest = class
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
    procedure T1P1GuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T4fs1.ExtractorVersionGuard;

/// <summary>The red checks of the guard on a scratch tree; an unread surface is reported as such, so it cannot pass for "no drift".</summary>
function GuardFailures(const pRoot: string): string;
begin
  var V, H: string;
  ExtractorGuardRun(pRoot, V, H, Result);
  if H = '' then
    Result:= EXTRACTOR_GUARD_DRIFT + ': the guard read no surface | ' + Result;
end;
procedure TDLT3s2P1GuardDriftTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s2p1');
  try
    ExtractorGuardStage(Fx.P('a'));
    var LA: string:= GuardFailures(Fx.P('a'));
    FRec.Add('case A (positive control): unmodified copy PASSes the drift check', not LA.Contains(EXTRACTOR_GUARD_DRIFT), LA);
    var Sp: string:= Fx.P('a\src\storage\DRagLint.Storage.SQLite.pas');
    var T: string:= TFile.ReadAllText(Sp, TEncoding.ASCII);
    var K: Integer:= T.LastIndexOf(#13#10'end.');
    T:= T.Substring(0, K) + #13#10'procedure TSQLiteSymbolStore.PutV163Foo;'#13#10'begin'#13#10'end;'#13#10 + T.Substring(K);
    TFile.WriteAllText(Sp, T, TEncoding.ASCII);
    var LB: string:= GuardFailures(Fx.P('a'));
    FRec.Add('case B: an unlisted PutV163Foo writer FAILs the drift check', LB.Contains(EXTRACTOR_GUARD_DRIFT + ': PutV163Foo'), LB);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s2P1GuardDriftTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s2P1GuardDriftTest.T1P1GuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1P1GuardCheck', ['case A (positive control): unmodified copy PASSes the drift check', 'case B: an unlisted PutV163Foo writer FAILs the drift check']);
  TDUnitX.RegisterTestFixture(TDLT3s2P1GuardDriftTest);

end.
