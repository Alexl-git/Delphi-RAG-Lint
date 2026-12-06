unit DLT.T3s2.P1GuardDrift;

/// <summary>Twin of run_v163_P1_guard_drift.ps1 (1.63 EXT163-PREP P1, CONTRACTS-163 rule R4): proves the DRIFT check of run_extractor_version_guard.ps1 CAN fail. Case A (positive control): an unmodified scratch copy of src\ + the guard + its baselines prints "[PASS] no storage writer is outside the emit list"; case B: a top-level `procedure TSQLiteSymbolStore.PutV163Foo;` appended to the copy of DRagLint.Storage.SQLite.pas prints "[FAIL] no storage writer is outside the emit list -- PutV163Foo ...".</summary>
/// <remarks>Same 2 checks as the runner (case A, case B -> 2 tests). The scratch copy holds every src\**\*.pas, the guard and tests\*.baseline / resolver-surface.txt; the guard runs through `pwsh -File` with a non-existent -Exe (its exe-freshness arm is not under test) and only the one drift line is judged. The twin makes ONE copy and edits it for case B after case A has run (the runner makes two copies; the guard reads the same files either way). The real tree is never written. Category t3s2.</remarks>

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
  DLT.Process,
  DLT.Paths;

const
  DriftPhrase = 'no storage writer is outside the emit list';

/// <summary>Copies the pieces of the repo the guard reads into a scratch tree (src\**\*.pas, the guard, the baselines, the resolver surface).</summary>
procedure CopyRepo(pFx: TC4Fx; const pDest: string);
begin
  var Src: string:= TDLPaths.Repo('src');
  for var F: string in TDirectory.GetFiles(Src, '*.pas', TSearchOption.soAllDirectories) do
  begin
    var Dst: string:= TPath.Combine(pFx.P(pDest + '\src'), F.Substring(Src.Length + 1));
    TDirectory.CreateDirectory(ExtractFileDir(Dst));
    TFile.Copy(F, Dst, True);
  end;
  TDirectory.CreateDirectory(pFx.P(pDest + '\tests\autotest'));
  TFile.Copy(TDLPaths.Repo('tests\autotest\run_extractor_version_guard.ps1'), pFx.P(pDest + '\tests\autotest\run_extractor_version_guard.ps1'), True);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests'), '*.baseline') do
    TFile.Copy(F, pFx.P(pDest + '\tests\' + ExtractFileName(F)), True);
  if TFile.Exists(TDLPaths.Repo('tests\resolver-surface.txt')) then
    TFile.Copy(TDLPaths.Repo('tests\resolver-surface.txt'), pFx.P(pDest + '\tests\resolver-surface.txt'), True);
end;

/// <summary>Runs the guard of a scratch tree and returns its drift line(s) joined by a space.</summary>
function GuardLine(pFx: TC4Fx; const pDest: string): string;
begin
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', pFx.P(pDest + '\tests\autotest\run_extractor_version_guard.ps1'), '-Exe', 'C:\none\drag-lint.exe'], '', 600000);  // dl:ok hardcoded-absolute-path@92ad, large-magic-number@92ad -- REVIEWED 2026-12-05 DTEST3: an engine path that deliberately does not exist, as the runner (the guard exe-freshness arm is not under test); REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  var Lines: TArray<string>:= nil;
  for var L: string in R.Both.Replace(#13#10, #10).Split([#10]) do
    if L.Contains(DriftPhrase) then
      Lines:= Lines + [L];
  Result:= string.Join(' ', Lines);
end;

procedure TDLT3s2P1GuardDriftTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s2p1');
  try
    CopyRepo(Fx, 'a');
    var LA: string:= GuardLine(Fx, 'a');
    FRec.Add('case A (positive control): unmodified copy PASSes the drift check', LA.StartsWith('[PASS]'), LA);
    var Sp: string:= Fx.P('a\src\storage\DRagLint.Storage.SQLite.pas');
    var T: string:= TFile.ReadAllText(Sp, TEncoding.ASCII);
    var K: Integer:= T.LastIndexOf(#13#10'end.');
    T:= T.Substring(0, K) + #13#10'procedure TSQLiteSymbolStore.PutV163Foo;'#13#10'begin'#13#10'end;'#13#10 + T.Substring(K);
    TFile.WriteAllText(Sp, T, TEncoding.ASCII);
    var LB: string:= GuardLine(Fx, 'a');
    FRec.Add('case B: an unlisted PutV163Foo writer FAILs the drift check', LB.StartsWith('[FAIL]') and LB.Contains('PutV163Foo'), LB);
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
