unit DLT.T2e2.DuplicateUnitOnSearchPath;

/// <summary>duplicate-unit-on-search-path flags both files that share a unit stem (a dir uDup.pas and b dir uDup.pas, a warning naming the other file) and stays silent on a unique stem.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (7 Checks -> 7 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_duplicate_unit_on_search_path.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fDuplicateUnitOnSearchPathTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>Positive: a-dir uDup.pas flagged.</summary>
    [Test] procedure FirstDuplicateFlagged;
    /// <summary>Positive: b-dir uDup.pas flagged.</summary>
    [Test] procedure SecondDuplicateFlagged;
    /// <summary>The message names the other file.</summary>
    [Test] procedure MessageNamesOtherFile;
    /// <summary>Severity is warning.</summary>
    [Test] procedure SeverityIsWarning;
    /// <summary>Negative: unique stem uUnique.pas not flagged.</summary>
    [Test] procedure UniqueStemNotFlagged;
    /// <summary>Only the two duplicate files are reported.</summary>
    [Test] procedure OnlyTwoDuplicatesReported;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

procedure TDLT2fDuplicateUnitOnSearchPathTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('dupunit');
  var Db: string:= TPath.Combine(FWork, 'fx.sqlite');
  var Fx: string:= TDLPaths.Repo('tests\lint-project\dup-unit');
  var Ix: TDLRunResult:= TT2e.Eng(['index', Fx, '--db', Db]);
  FO.Rec('IndexExitsZero', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
  var Raw: string:= TT2e.Eng(['lint-all', '--db', Db, '--rule', 'duplicate-unit-on-search-path', '--format', 'json']).StdOut;
  var F: TDLFindings:= TDLJson.Findings(Raw);
  var A, B: Integer;
  A:= -1;
  B:= -1;
  var U: Integer:= 0;
  for var I: Integer:= 0 to High(F.Items) do
    begin
      if (F.Items[I].Rule = 'duplicate-unit-on-search-path') and TRegEx.IsMatch(F.Items[I].FilePath, '\\a\\uDup\.pas$') then  // dl:ok hardcoded-absolute-path@b4eb -- REVIEWED 2026-12-03 DTEST2e-B: regex text matching a path suffix, not a filesystem path
        A:= I;
      if (F.Items[I].Rule = 'duplicate-unit-on-search-path') and TRegEx.IsMatch(F.Items[I].FilePath, '\\b\\uDup\.pas$') then  // dl:ok hardcoded-absolute-path@ba43 -- REVIEWED 2026-12-03 DTEST2e-B: regex text matching a path suffix, not a filesystem path
        B:= I;
      if F.Items[I].FilePath.EndsWith('uUnique.pas') then
        Inc(U);
    end;
  FO.Rec('FirstDuplicateFlagged', A >= 0, F.Summary);
  FO.Rec('SecondDuplicateFlagged', B >= 0, F.Summary);
  FO.Rec('MessageNamesOtherFile', (A >= 0) and TRegEx.IsMatch(F.Items[A].Message, 'b\\uDup\.pas'), F.Summary);
  FO.Rec('SeverityIsWarning', (A >= 0) and (F.Items[A].Severity = 'warning'), F.Summary);
  FO.Rec('UniqueStemNotFlagged', U = 0, 'uUnique.pas findings=' + IntToStr(U));
  FO.Rec('OnlyTwoDuplicatesReported', Length(F.Items) = 2, 'findings=' + IntToStr(Length(F.Items)) + ' ' + F.Summary);
end;

procedure TDLT2fDuplicateUnitOnSearchPathTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fDuplicateUnitOnSearchPathTest.IndexExitsZero;
begin
  FO.Expect('IndexExitsZero');
end;

procedure TDLT2fDuplicateUnitOnSearchPathTest.FirstDuplicateFlagged;
begin
  FO.Expect('FirstDuplicateFlagged');
end;

procedure TDLT2fDuplicateUnitOnSearchPathTest.SecondDuplicateFlagged;
begin
  FO.Expect('SecondDuplicateFlagged');
end;

procedure TDLT2fDuplicateUnitOnSearchPathTest.MessageNamesOtherFile;
begin
  FO.Expect('MessageNamesOtherFile');
end;

procedure TDLT2fDuplicateUnitOnSearchPathTest.SeverityIsWarning;
begin
  FO.Expect('SeverityIsWarning');
end;

procedure TDLT2fDuplicateUnitOnSearchPathTest.UniqueStemNotFlagged;
begin
  FO.Expect('UniqueStemNotFlagged');
end;

procedure TDLT2fDuplicateUnitOnSearchPathTest.OnlyTwoDuplicatesReported;
begin
  FO.Expect('OnlyTwoDuplicatesReported');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fDuplicateUnitOnSearchPathTest);

end.
