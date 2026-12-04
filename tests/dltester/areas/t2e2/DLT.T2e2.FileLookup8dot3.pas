unit DLT.T2e2.FileLookup8dot3;

/// <summary>A database indexed through the 8.3 short spelling of a long folder still answers `lint <long path> --db` store-backed, the short spelling works too, and a file the database does not hold is still reported as not covered.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (5 Checks -> 5 tests). On a volume without 8.3 names the outcomes record a pass with a skip note (the runner exits 77 there). A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_file_lookup_8dot3.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fFileLookup8dot3Test = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Seed: index through the short spelling.</summary>
    [Test] procedure SeedIndexThroughShortSpelling;
    /// <summary>1: the database holds the short spelling (premise).</summary>
    [Test] procedure DatabaseHoldsShortSpelling;
    /// <summary>2: lint <long path> --db runs store-backed.</summary>
    [Test] procedure LongPathRunsStoreBacked;
    /// <summary>3: control: lint <short path> --db runs store-backed too.</summary>
    [Test] procedure ShortPathRunsStoreBacked;
    /// <summary>4: control: a file the database does not hold is still not covered.</summary>
    [Test] procedure UnindexedFileNotCovered;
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
  DLT.WorkDir,
  Winapi.Windows;

function ShortOf(const pLong: string): string;
begin
  SetLength(Result, MAX_PATH);
  var N: DWORD:= GetShortPathName(PChar(pLong), PChar(Result), MAX_PATH);
  SetLength(Result, N);
end;

function NoteFor(const pFile, pDb: string): string;
begin
  Result:= TT2e.Eng(['lint', pFile, '--db', pDb]).Both;
end;

procedure TDLT2fFileLookup8dot3Test.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('lk8dot3');
  var LongDir: string:= TPath.Combine(FWork, 'draglint lookup long folder name');
  TDirectory.CreateDirectory(LongDir);
  var ShortDir: string:= ShortOf(LongDir);
  if (ShortDir = '') or SameText(ShortDir, LongDir) or not ShortDir.Contains('~') then
    begin
      for var Id: string in ['SeedIndexThroughShortSpelling', 'DatabaseHoldsShortSpelling', 'LongPathRunsStoreBacked', 'ShortPathRunsStoreBacked', 'UnindexedFileNotCovered'] do
        FO.Rec(Id, True, 'skipped: this volume has no 8.3 short names');
      Exit;
    end;
  TT2e.Put(TPath.Combine(LongDir, 'L.dpr'), '''
    program L;
    uses
      ULook in 'ULook.pas';
    begin
    end.
    ''');
  TT2e.Put(TPath.Combine(LongDir, 'ULook.pas'), '''
    unit ULook;
    interface
    procedure Look;
    implementation
    procedure Look;
    begin
    end;
    end.
    ''');
  var Db: string:= TPath.Combine(LongDir, 'l.sqlite');
  var Seed: TDLRunResult:= TT2e.Eng(['index', '--project', TPath.Combine(ShortDir, 'L.dpr'), '--db', Db]);
  FO.Rec('SeedIndexThroughShortSpelling', Seed.ExitCode = 0, 'exit=' + IntToStr(Seed.ExitCode) + ' ' + Seed.Both);
  var Stored: string:= TT2e.Eng(['sql', '--db', Db, '--query', 'select path from files where path like ''%ULook.pas''']).Both;
  FO.Rec('DatabaseHoldsShortSpelling', Stored.Contains('~'), Stored);
  var LongNote: string:= NoteFor(TPath.Combine(LongDir, 'ULook.pas'), Db);
  FO.Rec('LongPathRunsStoreBacked', LongNote.Contains('project rules ran for this file') and not LongNote.Contains('no index covers this file'), LongNote);
  var ShortNote: string:= NoteFor(TPath.Combine(ShortDir, 'ULook.pas'), Db);
  FO.Rec('ShortPathRunsStoreBacked', ShortNote.Contains('project rules ran for this file'), ShortNote);
  var Other: string:= TPath.Combine(LongDir, 'Unindexed.pas');
  TT2e.Put(Other, 'unit Unindexed;' + #10 + #10 + 'interface' + #10 + #10 + 'implementation' + #10 + #10 + 'end.' + #10);
  var O4: string:= NoteFor(Other, Db);
  FO.Rec('UnindexedFileNotCovered', O4.Contains('no index covers this file'), O4);
end;

procedure TDLT2fFileLookup8dot3Test.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fFileLookup8dot3Test.SeedIndexThroughShortSpelling;
begin
  FO.Expect('SeedIndexThroughShortSpelling');
end;

procedure TDLT2fFileLookup8dot3Test.DatabaseHoldsShortSpelling;
begin
  FO.Expect('DatabaseHoldsShortSpelling');
end;

procedure TDLT2fFileLookup8dot3Test.LongPathRunsStoreBacked;
begin
  FO.Expect('LongPathRunsStoreBacked');
end;

procedure TDLT2fFileLookup8dot3Test.ShortPathRunsStoreBacked;
begin
  FO.Expect('ShortPathRunsStoreBacked');
end;

procedure TDLT2fFileLookup8dot3Test.UnindexedFileNotCovered;
begin
  FO.Expect('UnindexedFileNotCovered');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fFileLookup8dot3Test);

end.
