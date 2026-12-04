unit DLT.T2a1.AncestorNotInProject;

/// <summary>`ancestor-not-in-project` (lint-all with a project DB and a library DB) flags a dfm-root class whose
/// ancestor is declared in neither, and exempts library ancestors, project ancestors, dfm-less classes and non-root
/// classes.</summary>
/// <remarks>Twin of tests\autotest\run_ancestor_not_in_project.ps1 (12 checks -> 12 tests, same expectations; fixtures
/// tests\lint-project\ancestor-not-in-project\{proj,lib}, the library DB is a fixture-built DB, NOT a platform library).
/// Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_ancestor_not_in_project.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a1')]
  TDLT2a1AncestorNotInProjectTest = class
  strict private
    FWork: string;
    FLibExit, FProjExit: Integer;
    FFs: TArray<TDLFinding>;
    function At(const pLeaf: string): TArray<TDLFinding>;
    function AtLine(const pLeaf: string; pLine: Integer): Integer;
  public
    /// <summary>Stages proj and lib, indexes both, runs lint-all on the rule.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>library index exits 0.</summary>
    [Test] procedure LibraryIndexExitsZero;
    /// <summary>project index exits 0.</summary>
    [Test] procedure ProjectIndexExitsZero;
    /// <summary>positive: TOrphanForm fires at uOrphan.pas:9.</summary>
    [Test] procedure OrphanFormFires;
    /// <summary>positive: TOrphanDM fires at uDM.pas:9.</summary>
    [Test] procedure OrphanDMFires;
    /// <summary>negative: library ancestor TForm exempt.</summary>
    [Test] procedure LibraryAncestorExempt;
    /// <summary>negative: ancestor declared in the project.</summary>
    [Test] procedure ProjectAncestorExempt;
    /// <summary>negative: class without a .dfm.</summary>
    [Test] procedure ClassWithoutDfmExempt;
    /// <summary>negative: non-root class beside a dfm root.</summary>
    [Test] procedure NonRootClassExempt;
    /// <summary>exactly two findings.</summary>
    [Test] procedure ExactlyTwoFindings;
    /// <summary>severity is error.</summary>
    [Test] procedure SeverityIsError;
    /// <summary>message names ancestor and unit hint (uOrphan).</summary>
    [Test] procedure MessageNamesAncestorAndUnit;
    /// <summary>message names the qualifying unit (uDM).</summary>
    [Test] procedure MessageNamesQualifyingUnit;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

function TDLT2a1AncestorNotInProjectTest.At(const pLeaf: string): TArray<TDLFinding>;
begin
  Result:= nil;
  for var F: TDLFinding in FFs do
    if SameText(TPath.GetFileName(F.FilePath), pLeaf) then
      Result:= Result + [F];
end;

function TDLT2a1AncestorNotInProjectTest.AtLine(const pLeaf: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TDLFinding in At(pLeaf) do
    if F.StartLine = pLine then
      Inc(Result);
end;

procedure TDLT2a1AncestorNotInProjectTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a1ancnotinproj');
  var Src: string:= TDLPaths.Repo('tests\lint-project\ancestor-not-in-project');
  for var D: string in ['proj', 'lib'] do
  begin
    TDirectory.CreateDirectory(TPath.Combine(FWork, D));
    for var F: string in TDirectory.GetFiles(TPath.Combine(Src, D)) do
      TDLWorkDir.CopyInto(F, TPath.Combine(FWork, D));
  end;
  var Db: string:= TPath.Combine(FWork, 'fx.sqlite');
  var Lib: string:= TPath.Combine(FWork, 'lib.sqlite');
  FLibExit:= TDLEngine.Run(['index', TPath.Combine(FWork, 'lib'), '--db', Lib], FWork).ExitCode;
  FProjExit:= TDLEngine.Run(['index', TPath.Combine(FWork, 'proj'), '--db', Db], FWork).ExitCode;
  var Raw: string:= TDLEngine.Run(['lint-all', '--db', Db, '--db', Lib, '--rule', 'ancestor-not-in-project', '--format', 'json'], FWork).StdOut;
  var B: Integer:= Raw.IndexOf('[');
  FFs:= nil;
  if B >= 0 then
    for var F: TDLFinding in TDLJson.Findings(Raw.Substring(B)).Items do
      if F.Rule = 'ancestor-not-in-project' then
        FFs:= FFs + [F];
end;

procedure TDLT2a1AncestorNotInProjectTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1AncestorNotInProjectTest.LibraryIndexExitsZero;
begin
  Assert.AreEqual(0, FLibExit, 'library index exits 0');
end;

procedure TDLT2a1AncestorNotInProjectTest.ProjectIndexExitsZero;
begin
  Assert.AreEqual(0, FProjExit, 'project index exits 0');
end;

procedure TDLT2a1AncestorNotInProjectTest.OrphanFormFires;
begin
  Assert.AreEqual(1, AtLine('uOrphan.pas', 9), 'positive: TOrphanForm (bare missing ancestor) fires at uOrphan.pas:9');
end;

procedure TDLT2a1AncestorNotInProjectTest.OrphanDMFires;
begin
  Assert.AreEqual(1, AtLine('uDM.pas', 9), 'positive: TOrphanDM (qualified missing ancestor) fires at uDM.pas:9');
end;

procedure TDLT2a1AncestorNotInProjectTest.LibraryAncestorExempt;
begin
  Assert.AreEqual<Integer>(0, Length(At('uBase.pas')), 'negative: library ancestor TForm exempt (uBase.pas)');
end;

procedure TDLT2a1AncestorNotInProjectTest.ProjectAncestorExempt;
begin
  Assert.AreEqual<Integer>(0, Length(At('uChild.pas')), 'negative: ancestor declared in the project (uChild.pas)');
end;

procedure TDLT2a1AncestorNotInProjectTest.ClassWithoutDfmExempt;
begin
  Assert.AreEqual<Integer>(0, Length(At('uPlain.pas')), 'negative: class without a .dfm (uPlain.pas)');
end;

procedure TDLT2a1AncestorNotInProjectTest.NonRootClassExempt;
begin
  Assert.AreEqual<Integer>(0, Length(At('uFrame.pas')), 'negative: non-root class beside a dfm root (uFrame.pas)');
end;

procedure TDLT2a1AncestorNotInProjectTest.ExactlyTwoFindings;
begin
  Assert.AreEqual<Integer>(2, Length(FFs), 'exactly two findings');
end;

procedure TDLT2a1AncestorNotInProjectTest.SeverityIsError;
begin
  var Bad: Integer:= 0;
  for var F: TDLFinding in FFs do
    if F.Severity <> 'error' then
      Inc(Bad);
  Assert.IsTrue((Length(FFs) > 0) and (Bad = 0), 'severity is error (findings=' + IntToStr(Length(FFs)) + ', non-error=' + IntToStr(Bad) + ')');
end;

procedure TDLT2a1AncestorNotInProjectTest.MessageNamesAncestorAndUnit;
begin
  var N: Integer:= 0;
  for var F: TDLFinding in At('uOrphan.pas') do
    if F.Message.Contains('TMissingBaseForm') and F.Message.Contains('uMissingBase') then
      Inc(N);
  Assert.AreEqual(1, N, 'message names ancestor and unit hint (uOrphan)');
end;

procedure TDLT2a1AncestorNotInProjectTest.MessageNamesQualifyingUnit;
begin
  var N: Integer:= 0;
  for var F: TDLFinding in At('uDM.pas') do
    if F.Message.Contains('TMissingBaseDM') and F.Message.Contains('uMissingDM') then
      Inc(N);
  Assert.AreEqual(1, N, 'message names the qualifying unit (uDM)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1AncestorNotInProjectTest);

end.
