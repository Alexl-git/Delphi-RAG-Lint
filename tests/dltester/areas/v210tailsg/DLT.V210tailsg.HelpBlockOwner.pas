unit DLT.V210tailsg.HelpBlockOwner;

/// <summary>2.1 TAILS21G (N43 tail): `featuregen import-help --blocks` re-seeds the verb reference without
/// changing who owns a block. A surface that already carried a frozen block keeps it; before the fix the first
/// entry in file order that named the same verb took it, the previous owner became "blockless" and its usage
/// line was appended to the generated reference a second time (236 duplicated lines in HelpText.pas).</summary>
/// <remarks>Black box: builds FeatureGenTests.exe (the featuregen unit runner) and reads its PASS/FAIL lines;
/// the two checks live in TestSeedHelpBlocksKeepsOwner (src\tools\featuregen\tests\FeatureGenTests.dpr).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Prior block owner keeps its block on a re-seed.</summary>
  [TestFixture]
  [Category('v210tailsg')]
  TDLV210HelpBlockOwnerTest = class
  strict private
    FOut: string;
  public
    /// <summary>Builds and runs the featuregen unit runner once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>The surface that owned the block still has it after the re-seed.</summary>
    [Test] procedure O1_PriorOwnerKeepsItsBlock;
    /// <summary>The later entry naming the same verb gets no block (no duplicate usage line).</summary>
    [Test] procedure O2_LaterEntryGetsNoBlock;
    /// <summary>Control: the pre-existing claim-order checks still pass in the same run.</summary>
    [Test] procedure C1_ExistingClaimOrderStillGreen;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T2c4.Common,
  DLT.T4e.Dcc,
  DLT.T4e2.Common;

const
  /// <summary>Characters of the runner output quoted in a failure message.</summary>
  OUT_SHOWN = 400;

procedure TDLV210HelpBlockOwnerTest.SetupFixture;
const
  CHECKS: array[0..1] of string = ('builds', 'exe exists');
begin
  var Exe: string:= TDLPaths.Repo('src\tools\featuregen\tests\FeatureGenTests.exe');
  var Rec: TC4Rec:= TC4Rec.Create;
  var Seq: TT4e2Seq:= TT4e2Seq.Create(Rec, CHECKS);
  var Fx: TC4Fx:= TC4Fx.Create('v210tailsg');
  try
    if TT4e2.Build(Seq, 'build\_build_featuregen_tests_local.bat', [], '\[dcc\w*\] Error|: error ', Exe)
      and TT4e2.ExeThere(Seq, Exe) then
      FOut:= TT4e2.RunExe(Exe, [], Fx.Work).StdOut;
  finally
    Fx.Free;
    Seq.Free;
    Rec.Free;
  end;
end;

procedure TDLV210HelpBlockOwnerTest.O1_PriorOwnerKeepsItsBlock;
begin
  Assert.IsTrue(FOut.Contains('PASS Seed.PriorOwnerKeepsItsBlock'), 'runner output: ' + Copy(FOut, 1, OUT_SHOWN));
end;

procedure TDLV210HelpBlockOwnerTest.O2_LaterEntryGetsNoBlock;
begin
  Assert.IsTrue(FOut.Contains('PASS Seed.LaterEntryGetsNoBlock'), 'runner output: ' + Copy(FOut, 1, OUT_SHOWN));
end;

procedure TDLV210HelpBlockOwnerTest.C1_ExistingClaimOrderStillGreen;
begin
  Assert.IsTrue(FOut.Contains('PASS Seed.NamedAfterVerbOwnsTheBlock') and FOut.Contains('PASS Seed.SharedUsageLineGetsNoBlock'),
    'runner output: ' + Copy(FOut, 1, OUT_SHOWN));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210HelpBlockOwnerTest);

end.