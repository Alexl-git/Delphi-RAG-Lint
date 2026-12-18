unit DLT.T2d1.CyclefixIncludeRefuse;

/// <summary>`cycles --fix` / `--plan` refuse a cycle whose fix would edit a uses clause that lives in a {$I}
/// include (kind uses-in-include), leave every source byte-identical on --apply, and plan the same cycle
/// mechanically once the include is inlined (control).</summary>
/// <remarks>Twin of tests\autotest\run_cyclefix_include_refuse.ps1 (12 checks -> 12 tests, check for check, same order;
/// each "indexed" check is its own test). Fixture
/// tests\fixtures\cyclefix\includeclause. Category t2d1.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON;

type
  /// <summary>run_cyclefix_include_refuse.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@c2b1 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2d1')]
  TDLT2d1CyclefixIncludeRefuseTest = class
  strict private
    FWork: string;
    FRoot: string;
    FDb: string;
    FDproj: string;
    FIdxCode: Integer;
    FPlanText: string;
    FDump: string;
    FDryRc: Integer;
    FDry: string;
    FRefusals: TArray<TJSONValue>;
    FJson: TJSONValue;
    FApplyRc: Integer;
    FApply: string;
    FBefore: string;
    FAfter: string;
    FInlIdx: Integer;
    FInlText: string;
    FInlDump: string;
    function Hashes(const pRoot: string): string;
    procedure Prepare(const pName: string; pInline: Boolean; out pRoot, pDb, pDproj: string; out pIdx: Integer);
    procedure GetPlan(const pDb, pTag: string; out pText, pDump: string);
  public
    /// <summary>Stages both trees, indexes them and runs every call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the recorder and the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The include fixture indexes (check "include indexed").</summary>
    [Test] procedure IndexedInclude;
    /// <summary>a: --plan prints the uses-in-include refusal text.</summary>
    [Test] procedure A_PlanPrintsRefusal;
    /// <summary>b: the plan verdict is refused.</summary>
    [Test] procedure B_VerdictRefused;
    /// <summary>b: refusal kind uses-in-include in the dump.</summary>
    [Test] procedure B_RefusalKind;
    /// <summary>b: the --fix dry run exits 1.</summary>
    [Test] procedure B_DryRunExit1;
    /// <summary>b: the cycle-fix/1 JSON has one refusal at CfAlpha.pas line 13.</summary>
    [Test] procedure B_JsonRefusal;
    /// <summary>c: --apply exits 1.</summary>
    [Test] procedure C_ApplyExit1;
    /// <summary>c: --apply names uses-in-include.</summary>
    [Test] procedure C_ApplyNamesKind;
    /// <summary>c: every source byte-identical after --apply.</summary>
    [Test] procedure C_SourcesIdentical;
    /// <summary>The inlined control indexes (check "inlined indexed").</summary>
    [Test] procedure IndexedInlined;
    /// <summary>d: control (inlined): verdict mechanical.</summary>
    [Test] procedure D_ControlMechanical;
    /// <summary>d: control (inlined): no uses-in-include.</summary>
    [Test] procedure D_ControlNoRefusal;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.StrUtils,
  System.Generics.Collections,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2d1.Common;

const
  WANT = 'refused: uses-in-include -- ''CfBeta'' is used by CfAlpha.pas through {$I CfAlpha.Uses.inc} (host line 13; entry at ' +
    'CfAlpha.Uses.inc:3). cycles --fix edits only a unit''s own uses clause; edit CfAlpha.Uses.inc by hand, or inline the clause ' +
    'into CfAlpha.pas and reindex.';

function TDLT2d1CyclefixIncludeRefuseTest.Hashes(const pRoot: string): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var F: string in TDirectory.GetFiles(pRoot) do
      if MatchText(ExtractFileExt(F).ToLower, ['.pas', '.inc', '.dpr', '.dproj']) then
        L.Add(TPath.GetFileName(F) + '=' + THashSHA2.GetHashStringFromFile(F));
    L.Sort;
    Result:= string.Join(';', L.ToArray);
  finally
    L.Free;
  end;
end;

procedure TDLT2d1CyclefixIncludeRefuseTest.Prepare(const pName: string; pInline: Boolean; out pRoot, pDb, pDproj: string;
  out pIdx: Integer);
begin
  pRoot:= TPath.Combine(FWork, pName);
  TDirectory.CreateDirectory(pRoot);
  var Fix: string:= TDLPaths.Repo('tests\fixtures\cyclefix\includeclause');
  for var F: string in TDirectory.GetFiles(Fix) do
    TFile.Copy(F, TPath.Combine(pRoot, TPath.GetFileName(F)), True);
  if pInline then
  begin
    var A: string:= TPath.Combine(pRoot, 'CfAlpha.pas');
    TDA.Write(A, TDA.Text(A).Replace('{$I CfAlpha.Uses.inc}', TDA.Text(TPath.Combine(pRoot, 'CfAlpha.Uses.inc')).TrimRight([#13, #10])));
  end;
  pDb:= TPath.Combine(FWork, pName + '.sqlite');
  pDproj:= TPath.Combine(pRoot, 'IncludeClause.dproj');
  pIdx:= TDA.Run(['index', '--project', pDproj, '--db', pDb, '--library-db', 'none'], FWork).ExitCode;
end;

procedure TDLT2d1CyclefixIncludeRefuseTest.GetPlan(const pDb, pTag: string; out pText, pDump: string);
begin
  var Dump: string:= TPath.Combine(FWork, pTag + '-dump.txt');
  TDA.Env('DRAGLINT_TEST_DUMP_PLAN', Dump);
  try
    pText:= TDA.Run(['cycles', '--db', pDb, '--edges', '--causes', '--plan', '--format', 'text', '--library-db', 'none'], FWork).Both;
  finally
    TDA.Env('DRAGLINT_TEST_DUMP_PLAN', '');
  end;
  pDump:= '';
  if TFile.Exists(Dump) then
    pDump:= TDA.Text(Dump);
end;

procedure TDLT2d1CyclefixIncludeRefuseTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d1-cfincref');
  Prepare('include', False, FRoot, FDb, FDproj, FIdxCode);
  GetPlan(FDb, 'include', FPlanText, FDump);
  var R:= TDA.Run(['cycles', '--fix', '--project', FDproj, '--db', FDb, '--unit', 'cfalpha', '--no-compile', '--format', 'json',
    '--library-db', 'none'], FWork);
  FDryRc:= R.ExitCode;
  FDry:= R.Both;
  FJson:= TDA.Json(FDry);
  var Cycles: TJSONArray:= TDA.Node(FJson, 'cycles') as TJSONArray;
  if Cycles <> nil then
    for var C: TJSONValue in Cycles do
    begin
      var Rf: TJSONArray:= TDA.Node(C, 'refusals') as TJSONArray;
      if Rf <> nil then
        for var X: TJSONValue in Rf do
          if TDA.Str(X, 'kind') = 'uses-in-include' then
            FRefusals:= FRefusals + [X];
    end;
  FBefore:= Hashes(FRoot);
  var A:= TDA.Run(['cycles', '--fix', '--project', FDproj, '--db', FDb, '--unit', 'cfalpha', '--apply', '--library-db', 'none'], FWork);
  FApplyRc:= A.ExitCode;
  FApply:= A.Both;
  FAfter:= Hashes(FRoot);
  var IRoot, IDb, IDproj: string;
  Prepare('inlined', True, IRoot, IDb, IDproj, FInlIdx);
  GetPlan(IDb, 'inlined', FInlText, FInlDump);
end;

procedure TDLT2d1CyclefixIncludeRefuseTest.TearDownFixture;
begin
  FJson.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d1CyclefixIncludeRefuseTest.IndexedInclude;
begin
  Assert.AreEqual(0, FIdxCode, 'include indexed');
end;

procedure TDLT2d1CyclefixIncludeRefuseTest.IndexedInlined;
begin
  Assert.AreEqual(0, FInlIdx, 'inlined indexed');
end;

procedure TDLT2d1CyclefixIncludeRefuseTest.A_PlanPrintsRefusal;
begin
  Assert.IsTrue(FPlanText.Contains(WANT), FPlanText);
end;

procedure TDLT2d1CyclefixIncludeRefuseTest.B_VerdictRefused;
begin
  Assert.IsTrue(TDA.Rx(FDump, 'verdict=refused'), FDump);
end;

procedure TDLT2d1CyclefixIncludeRefuseTest.B_RefusalKind;
begin
  Assert.IsTrue(TDA.Rx(FDump, 'refusals=[^\t]*\buses-in-include\b'), FDump);
end;

procedure TDLT2d1CyclefixIncludeRefuseTest.B_DryRunExit1;
begin
  Assert.AreEqual(1, FDryRc, FDry);
end;

procedure TDLT2d1CyclefixIncludeRefuseTest.B_JsonRefusal;
begin
  Assert.AreEqual(1, Integer(Length(FRefusals)), 'n refusals: ' + FDry);
  Assert.AreEqual('13', TDA.Str(FRefusals[0], 'line'), 'line');
  Assert.IsTrue(TDA.Str(FRefusals[0], 'file').EndsWith('CfAlpha.pas'), 'file');
end;

procedure TDLT2d1CyclefixIncludeRefuseTest.C_ApplyExit1;
begin
  Assert.AreEqual(1, FApplyRc, FApply);
end;

procedure TDLT2d1CyclefixIncludeRefuseTest.C_ApplyNamesKind;
begin
  Assert.IsTrue(TDA.Rx(FApply, 'uses-in-include'), FApply);
end;

procedure TDLT2d1CyclefixIncludeRefuseTest.C_SourcesIdentical;
begin
  Assert.AreEqual(FBefore, FAfter, 'source hashes');
end;

procedure TDLT2d1CyclefixIncludeRefuseTest.D_ControlMechanical;
begin
  Assert.IsTrue(TDA.Rx(FInlDump, 'verdict=mechanical'), FInlDump);
end;

procedure TDLT2d1CyclefixIncludeRefuseTest.D_ControlNoRefusal;
begin
  Assert.IsFalse(TDA.Rx(FInlText, 'uses-in-include'), 'inlined plan must not mention uses-in-include');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d1CyclefixIncludeRefuseTest);

end.
