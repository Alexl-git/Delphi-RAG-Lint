unit DLT.T4cs2.IncludeHostInvalidation;

/// <summary>Twin of run_include_host_invalidation.ps1 (N-06 T9): editing ONLY an include file re-parses the host that took a uses clause from it on the next incremental index run. Fixture cyclefix\incuses (IncB.pas takes `uses IncA;` from IncB.Uses.inc): a no-change reindex keeps the IncB -> IncA include row and re-parses nothing (positive control); after rewriting only the .inc to `uses DefA;` (newer mtime) the host has the include row DefA, no stale IncA row, and exactly two files (the .inc and IncB.pas) were re-parsed.</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1 (ids = the runner's Check names). Every engine call is a SPAWNED engine (index --project ... --library-db none, run in the scratch folder as the runner runs from its work dir); the fixture folder is copied into the scratch folder and the .inc is rewritten there. Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_include_host_invalidation.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2IncludeHostInvalidationTest = class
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
    procedure T1IncludeHostCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  ID_SETUP = 'setup: IncB.pas has the include row IncA';
  ID_A_ROW = 'a: positive control: a no-change reindex keeps the IncA include row';
  ID_A_NOOP = 'a: positive control: the no-change reindex re-parses nothing (every file up to date)';
  ID_B_DEFA = 'b: after editing only the .inc, IncB.pas has the include row DefA';
  ID_B_STALE = 'b: and no stale IncA include row';
  ID_B_TWO = 'b: exactly two files re-parsed (the .inc and its host IncB.pas)';
  MTIME_AHEAD_S = 5;
  MTIME_GAP_MS = 1100;

/// <summary>The runner's IncRows: the unit names of IncB.pas's include rows.</summary>
function IncRows(pFx: TC4Fx; const pDb: string): string;
begin
  var R: TTwinRows:= TT3.Sql(pFx, pDb, 'SELECT u.unit_name FROM unit_uses u JOIN files f ON f.id = u.file_id WHERE f.path LIKE ''%IncB.pas'' AND u.origin_path IS NOT NULL');
  Result:= '';
  for var I: Integer:= 0 to R.Count - 1 do
    Result:= Result + (if Result = '' then '' else ',') + R.Cell(I, 'unit_name');
end;

/// <summary>How many of the comma-separated names equal pName (the runner's `@($r | Where-Object { $_ -eq pName }).Count`).</summary>
function NameCount(const pList, pName: string): Integer;
begin
  Result:= 0;
  for var N: string in pList.Split([',']) do
    if SameText(N, pName) then
      Inc(Result);
end;

/// <summary>The "Done." summary line of an index run.</summary>
function DoneLine(const pLog: string): string;
begin
  Result:= '';
  for var L: string in pLog.Split([#10]) do
    if L.StartsWith('Done.') then
      Result:= Result + L.Trim + ' ';
end;

procedure TDLT4cs2IncludeHostInvalidationTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2inchost');
  try
    Fx.CopyFixture('tests\fixtures\cyclefix\incuses', 'incuses');
    var Proj: string:= Fx.P('incuses\IncUses.dproj');
    var Db: string:= Fx.P('i.sqlite');
    TT3.Go(Fx, ['index', '--project', Proj, '--db', Db, '--library-db', 'none']);
    var R0: string:= IncRows(Fx, Db);
    FRec.Add(ID_SETUP, R0 = 'IncA', 'rows=' + R0);
    Sleep(MTIME_GAP_MS);
    var Log1: string:= TT3.Go(Fx, ['index', '--project', Proj, '--db', Db, '--library-db', 'none']).Both;
    var R1: string:= IncRows(Fx, Db);
    FRec.Add(ID_A_ROW, R1 = 'IncA', 'rows=' + R1);
    FRec.Add(ID_A_NOOP, C4Rx(Log1, 'Done\. Files: (\d+),.*skipped \1 up-to-date'), DoneLine(Log1));
    var IncFile: string:= Fx.P('incuses\IncB.Uses.inc');
    TFile.WriteAllText(IncFile, 'uses'#13#10'  DefA;'#13#10, TEncoding.ASCII);
    TFile.SetLastWriteTime(IncFile, Now + MTIME_AHEAD_S / SecsPerDay);
    var Log2: string:= TT3.Go(Fx, ['index', '--project', Proj, '--db', Db, '--library-db', 'none']).Both;
    var R2: string:= IncRows(Fx, Db);
    FRec.Add(ID_B_DEFA, NameCount(R2, 'DefA') = 1, 'rows=' + R2);
    FRec.Add(ID_B_STALE, NameCount(R2, 'IncA') = 0, 'rows=' + R2);
    var M: TMatch:= TRegEx.Match(Log2, 'Done\. Files: (\d+),.*skipped (\d+) up-to-date', [roIgnoreCase]);
    FRec.Add(ID_B_TWO, M.Success and (StrToInt(M.Groups[1].Value) - StrToInt(M.Groups[2].Value) = 2), DoneLine(Log2));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2IncludeHostInvalidationTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2IncludeHostInvalidationTest.T1IncludeHostCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IncludeHostCheck', [ID_SETUP, ID_A_ROW, ID_A_NOOP, ID_B_DEFA, ID_B_STALE, ID_B_TWO]);
  TDUnitX.RegisterTestFixture(TDLT4cs2IncludeHostInvalidationTest);

end.
