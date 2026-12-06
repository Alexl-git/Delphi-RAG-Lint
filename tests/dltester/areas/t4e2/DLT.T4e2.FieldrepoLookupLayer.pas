unit DLT.T4e2.FieldrepoLookupLayer;

/// <summary>Twin of run_fieldrepo_lookup_layer.ps1 : LookupLayerTests.exe (tier 3 lookup layer) plus the seven repo gen-lookup-layer verb checks (dry run, apply, golden byte-equal, json, refusals); 16 checks -> 16 tests.</summary>
/// <remarks>Port of run_fieldrepo_lookup_layer.ps1 (DTEST4E slice 2): the build goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a later check after a failed fatal one is red with "not reached". Category t4e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_lookup_layer.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e2')]
  TDLT4e2FieldrepoLookupLayerTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e2FieldrepoLookupLayerCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  System.JSON,
  DLT.T4e2.Common;

const
  CHECKS: array[0..15] of string = (
    'the test runner builds (gated dcc)', 'the test exe exists', 'no SKIP line', 'a SUMMARY line (the runner crashed)', 'exit 0 and fail=0',
    'the engine exists', 'V1 dry run exit 0', 'V1 dry run lists the new unit, the project line, the owner step, the summary',
    'V1 dry run writes nothing', 'V2 --apply exit 0, 1 written', 'V2 the written unit is byte-equal to the golden fixture',
    'V3 second run: unchanged', 'V4 --json: one object with summary.unchanged = 1 and the owner step',
    'V5 --impl orm3 in COMMON\OBJECTS: exit 1 naming the folder', 'V6 no --client-dir: exit 1', 'V7 the sub-verb list names gen-lookup-layer');

procedure Run(pSeq: TT4e2Seq; const pWork: string);
begin
  var Exe: string:= TDLPaths.Repo('tests\fieldrepo\LookupLayerTests.exe');
  if not TT4e2.Build(pSeq, 'build\_build_fieldrepo_lookuplayer_tests_local.bat', [], '\[dcc\w*\] Error|: error ', Exe) then
    Exit;
  if not TT4e2.ExeThere(pSeq, Exe) then
    Exit;
  TT4e2.CopyEngineDlls(Exe);
  var Orm3: string:= 'C:\Projects\DB\ORM3\CLIENT\DLLookupLayerIntf.pas'; // dl:ok hardcoded-absolute-path@7804 -- REVIEWED 2026-12-06 DTEST4E: the runner's read-only parity target, used only when present
  var R: TDLProcResult;
  if TFile.Exists(Orm3) then
    R:= TT4e2.RunExe(Exe, [Orm3], pWork)
  else
    R:= TT4e2.RunExe(Exe, [], pWork);
  TT4e2.Verdict(pSeq, R, skNone, '', False, '^SUMMARY ');
  if pSeq.Stopped then
    Exit;
  if not pSeq.Add(TDLPaths.EngineExe <> '', 'drag-lint.exe not found', True) then
    Exit;
  var RepoFile: string:= TPath.Combine(pWork, 'r.dlrepo');
  var CDir: string:= TPath.Combine(pWork, 'client');
  var Golden: string:= TDLPaths.Repo('tests\fieldrepo\fixtures\lookupsrc\tier3-interface\DLLookupLayerIntf.pas');
  TDirectory.CreateDirectory(CDir);
  TT4e2.Eng(['repo', 'init', '--repo', RepoFile], pWork);
  var UnitFile: string:= TPath.Combine(CDir, 'DLLookupLayerIntf.pas');
  var O: TDLProcResult:= TT4e2.Eng(['repo', 'gen-lookup-layer', '--repo', RepoFile, '--client-dir', CDir], pWork);
  pSeq.Add(O.ExitCode = 0, O.StdOut);
  pSeq.Add(TT4e2.Rx(O.StdOut, '(?m)^new .*DLLookupLayerIntf\.pas') and TT4e2.Rx(O.StdOut, 'add to project: ')
    and TT4e2.Rx(O.StdOut, 'owner step: register an IDLLookupLayer implementation')
    and TT4e2.Rx(O.StdOut, '1 new, 0 changed, 0 unchanged; 1 owner steps; dry run'), O.StdOut);
  pSeq.Add(not TFile.Exists(UnitFile), 'the dry run wrote the unit');
  O:= TT4e2.Eng(['repo', 'gen-lookup-layer', '--repo', RepoFile, '--client-dir', CDir, '--apply'], pWork);
  pSeq.Add((O.ExitCode = 0) and TT4e2.Rx(O.StdOut, '1 written'), O.StdOut);
  var Same: Boolean:= TFile.Exists(UnitFile) and (Length(TFile.ReadAllBytes(UnitFile)) > 0) and TFile.Exists(Golden);
  if Same then
  begin
    var A: TBytes:= TFile.ReadAllBytes(UnitFile);
    var B: TBytes:= TFile.ReadAllBytes(Golden);
    Same:= (Length(A) = Length(B)) and CompareMem(@A[0], @B[0], Length(A));
  end;
  pSeq.Add(Same, 'the written unit differs from the golden fixture');
  O:= TT4e2.Eng(['repo', 'gen-lookup-layer', '--repo', RepoFile, '--client-dir', CDir], pWork);
  pSeq.Add((O.ExitCode = 0) and TT4e2.Rx(O.StdOut, '0 new, 0 changed, 1 unchanged'), O.StdOut);
  O:= TT4e2.Eng(['repo', 'gen-lookup-layer', '--repo', RepoFile, '--client-dir', CDir, '--json'], pWork);
  var J: TJSONObject:= TT4e2.JsonObj(O.StdOut);
  try
    var Steps: TJSONValue:= nil;
    if J <> nil then
      Steps:= J.FindValue('ownerSteps');
    pSeq.Add((J <> nil) and (TT4e2.JsonStr(J, 'summary.unchanged') = '1') and (TT4e2.JsonStr(J, 'verb') = 'gen-lookup-layer')
      and (Steps is TJSONArray) and (TJSONArray(Steps).Count = 1), O.StdOut);
  finally
    J.Free;
  end;
  O:= TT4e2.Eng(['repo', 'gen-lookup-layer', '--repo', RepoFile, '--client-dir', TPath.Combine(pWork, 'proj\COMMON\OBJECTS'), '--impl', 'orm3'], pWork);
  pSeq.Add((O.ExitCode = 1) and TT4e2.Rx(O.StdOut, 'COMMON.OBJECTS'), O.StdOut);
  O:= TT4e2.Eng(['repo', 'gen-lookup-layer', '--repo', RepoFile], pWork);
  pSeq.Add((O.ExitCode = 1) and TT4e2.Rx(O.StdOut, 'client-dir'), O.StdOut);
  O:= TT4e2.Eng(['repo', 'no-such-verb', '--repo', RepoFile], pWork);
  pSeq.Add(TT4e2.Rx(O.StdOut, 'gen-lookup-layer'), O.StdOut);
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e2lookuplayer');
  var Seq: TT4e2Seq:= TT4e2Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e2FieldrepoLookupLayerTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e2FieldrepoLookupLayerTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e2FieldrepoLookupLayerTest.T4e2FieldrepoLookupLayerCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e2FieldrepoLookupLayerCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e2FieldrepoLookupLayerTest);

end.