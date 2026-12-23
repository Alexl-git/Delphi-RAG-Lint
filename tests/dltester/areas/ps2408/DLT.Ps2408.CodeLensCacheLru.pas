unit DLT.Ps2408.CodeLensCacheLru;

/// <summary>Twin of run_codelens_cache_lru.ps1: builds tests\CodeLensCacheLruTests.dpr with the gated dcc64 and runs it; one test per check line the harness prints, plus the build and the exit-and-summary check.</summary>
/// <remarks>The harness is built by TPs2408.RunNamed (dcc64 -B, -U src\delphi-plugin;src\core) into a scratch folder, never into the tree. A failed build records every check red ("not reached"), as the runner exits 2 there. Build + 26 harness checks + exit = 28 tests. Category ps2408.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_codelens_cache_lru.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2408')]
  TDLPs2408CodeLensCacheLruTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds and runs the harness once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2408CodeLensCacheLruCheck(const pId: string);
  end;

implementation

uses
  DLT.Ps2408.Common;

const
  HARNESS_DPR = 'CodeLensCacheLruTests.dpr';
  FX_TAG = 'ps2408lru';
  ID_BUILD = 'harness builds (dcc64 -B, plugin + core source folders on -U)';
  ID_EXIT = 'harness exit code 0 and a "N passed, 0 failed" summary (PASS)';
  NAMES: array[0..25] of string = (
    'stored entry is retrievable',
    'lookup is case-insensitive',
    'unknown line yields empty',
    'unknown file yields empty',
    'FileCount reflects the store',
    'FileCount never exceeds the cap',
    'MaxFiles reports the cap',
    'newest entry survives cap+n inserts',
    'second-newest also survives',
    'an evicted entry is gone',
    'oldest is readable before the touch',
    'cap still holds',
    'TOUCHED entry survived',
    'untouched LRU was evicted',
    'newcomer is present',
    'invalidated entry is gone',
    'its sibling is untouched',
    'FileCount drops on invalidate',
    'cap holds after an invalidate',
    'newest still readable',
    'Clear empties the cache',
    'cache is usable after Clear',
    'overwrite replaces the value',
    'overwrite does not double-count',
    'cap below 1 is clamped to 1',
    'a clamped cache still stores one entry');

function Ids: TArray<string>;
begin
  Result:= [ID_BUILD];
  for var N: string in NAMES do
    Result:= Result + [N];
  Result:= Result + [ID_EXIT];
end;

procedure TDLPs2408CodeLensCacheLruTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  TPs2408.RunNamed(FRec, ID_BUILD, NAMES, ID_EXIT, HARNESS_DPR, FX_TAG,
    TPs2408.Switches(['src\delphi-plugin', 'src\core']), 'PASS  ');
end;

procedure TDLPs2408CodeLensCacheLruTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2408CodeLensCacheLruTest.TPs2408CodeLensCacheLruCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2408CodeLensCacheLruCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLPs2408CodeLensCacheLruTest);

end.
