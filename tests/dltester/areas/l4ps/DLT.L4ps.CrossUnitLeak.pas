unit DLT.L4ps.CrossUnitLeak;

/// <summary>L4-PRODSMALL-167 T3-03: TApp2CrossUnit.Run must free the TAppSrc of a unit it replaces when two files
/// of one run share a unit name.</summary>
/// <remarks>New test (no runner twin). The leak is measured as the growth of the memory manager's allocated block
/// count over many runs; a positive control that leaks on purpose proves the measure can see a leak. Category lint.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Leak check of the unit table of TApp2CrossUnit.Run.</summary>
  [TestFixture]
  [Category('lint')]
  TDLCrossUnitLeakTest = class
  strict private
    FWork: string;
  public
    /// <summary>A fresh scratch folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Two files with the same unit name: repeated runs must not grow the heap.</summary>
    [Test] procedure SameUnitNameTwiceDoesNotLeak;
    /// <summary>Positive control: two distinct unit names do not leak either.</summary>
    [Test] procedure DistinctUnitNamesDoNotLeak;
    /// <summary>Positive control of the measure: a deliberate leak is seen.</summary>
    [Test] procedure MeasureSeesADeliberateLeak;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.V152.APP2.Support,
  DLT.WorkDir;

const
  RUNS       = 200;
  UNIT_BODY  = 'unit %s;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;

type
  TLeakBox = class
    Pad: array[0..15] of Integer;
  end;

/// <summary>Number of live heap blocks (small + medium + large) of the memory manager.</summary>
function LiveBlocks: Int64;
var
  St: TMemoryManagerState;
  I: Integer;
begin
  GetMemoryManagerState(St);
  Result:= St.AllocatedMediumBlockCount + St.AllocatedLargeBlockCount;
  for I:= Low(St.SmallBlockTypeStates) to High(St.SmallBlockTypeStates) do
    Inc(Result, St.SmallBlockTypeStates[I].AllocatedBlockCount);
end;

/// <summary>Writes unit AName into ADir\ASub and returns the path.</summary>
function WriteUnit(const ADir, ASub, AName: string): string;
begin
  TDirectory.CreateDirectory(TPath.Combine(ADir, ASub));
  Result:= TPath.Combine(TPath.Combine(ADir, ASub), AName + '.pas');
  TDLWorkDir.WriteAsciiCrlf(Result, Format(UNIT_BODY, [AName]));
end;

/// <summary>Heap growth in blocks over RUNS calls of Run on AFiles (after one warm-up call).</summary>
function GrowthOver(const AFiles: TArray<string>): Int64;
var
  I: Integer;
  Before: Int64;
begin
  TApp2CrossUnit.Run(AFiles, '', nil, nil, True, False);
  Before:= LiveBlocks;
  for I:= 1 to RUNS do TApp2CrossUnit.Run(AFiles, '', nil, nil, True, False);
  Result:= LiveBlocks - Before;
end;

procedure TDLCrossUnitLeakTest.Setup;
begin
  FWork:= TDLWorkDir.New('l4ps-crossunit');
end;

procedure TDLCrossUnitLeakTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrossUnitLeakTest.SameUnitNameTwiceDoesNotLeak;
var
  Growth: Int64;
begin
  Growth:= GrowthOver([WriteUnit(FWork, 'a', 'DupUnit'), WriteUnit(FWork, 'b', 'DupUnit')]);
  Assert.IsTrue(Growth < RUNS, Format('heap grew by %d blocks over %d runs', [Growth, RUNS]));
end;

procedure TDLCrossUnitLeakTest.DistinctUnitNamesDoNotLeak;
var
  Growth: Int64;
begin
  Growth:= GrowthOver([WriteUnit(FWork, 'a', 'OneUnit'), WriteUnit(FWork, 'b', 'TwoUnit')]);
  Assert.IsTrue(Growth < RUNS, Format('heap grew by %d blocks over %d runs', [Growth, RUNS]));
end;

procedure TDLCrossUnitLeakTest.MeasureSeesADeliberateLeak;
var
  I: Integer;
  Before, Growth: Int64;
  Kept: array of TLeakBox;
begin
  SetLength(Kept, RUNS);
  Before:= LiveBlocks;
  for I:= 0 to RUNS - 1 do Kept[I]:= TLeakBox.Create;
  Growth:= LiveBlocks - Before;
  for I:= 0 to RUNS - 1 do Kept[I].Free;
  Assert.IsTrue(Growth >= RUNS, Format('a deliberate leak of %d objects showed only %d blocks', [RUNS, Growth]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrossUnitLeakTest);

end.