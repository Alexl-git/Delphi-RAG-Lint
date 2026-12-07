unit DLT.T5as5.StackedRegion;

/// <summary>Twin of tests\autodoc\run_doc_stacked_region_preserves_prose.ps1: `document --apply` keeps the authored prose of BOTH
/// of two contiguous doc blocks above one declaration and still writes its "Called from:" fact; the one-block control writes too.</summary>
/// <remarks>8 checks -> 8 tests. The runner's "_D-RAG" is a folder it makes in its own scratch (the shared-root project layout
/// a\_D-RAG\drag-lint-project.json), not a real index: the twin builds the same layout in a TDLWorkDir folder. The runner's copy of
/// third_party\dll-win64\*.dll beside the exe is a no-op for the lane engine (its DLLs are there) and is not twinned. Every engine
/// call is a spawned lane engine (the project json is read per process). Fixture texts: fx\stk-*.txt. Category t5as5.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX / FireDAC are not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.T2c4.Common;

type
  /// <summary>run_doc_stacked_region_preserves_prose.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as5')]
  TDLT5as5StackedRegionTest = class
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
    procedure StackedRegionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.T5as5.Common;

type
  TArm = record
    Db: string;
    Pas: string;
  end;

function NewArm(const pWork, pName, pStkFx: string): TArm;
begin
  var Root: string:= TPath.Combine(pWork, pName);
  TDirectory.CreateDirectory(Root + '\shared');
  TDirectory.CreateDirectory(Root + '\a\_D-RAG');
  T5S5.PutFx(pStkFx, Root + '\shared\Stk.pas');
  T5S5.PutFx('stk-AOnly.pas.txt', Root + '\a\AOnly.pas');
  T5S5.Put(Root + '\a\_D-RAG\drag-lint-project.json', '{ "ownRoots": [".", "../shared"] }');
  Result.Db:= Root + '\a\_D-RAG\A.sqlite';
  Result.Pas:= Root + '\shared\Stk.pas';
  var Cwd: string:= TPath.Combine(pWork, 'cwd');
  T5S5.Eng(['index', Root + '\shared', '--db', Result.Db], Cwd);
  T5S5.Eng(['index', Root + '\a', '--db', Result.Db], Cwd);
end;

function Has(const pText, pRx: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pRx, [roIgnoreCase]);
end;

procedure TDLT5as5StackedRegionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Work: string:= TDLWorkDir.New('t5as5stk');
  try
    var Cwd: string:= TPath.Combine(Work, 'cwd');
    TDirectory.CreateDirectory(Cwd);
    { STACKED }
    var Arm: TArm:= NewArm(Work, 'stacked', 'stk-stacked.pas.txt');
    var Dry: string:= T5S5.Eng(['document', '--unit', Arm.Pas, '--db', Arm.Db], Cwd).Both;
    T5S5.Eng(['document', '--unit', Arm.Pas, '--db', Arm.Db, '--apply', '--no-backup'], Cwd);
    var After: string:= TFile.ReadAllText(Arm.Pas);
    FRec.Add('the FIRST block''s authored summary survives', Has(After, 'FIRST BLOCK PROSE THAT MUST SURVIVE'), '<-- this is the 128-line data loss');
    FRec.Add('the FIRST block''s authored remark survives', Has(After, 'FIRST BLOCK REMARK THAT MUST SURVIVE'));
    FRec.Add('the SECOND block''s authored summary survives', Has(After, 'SECOND BLOCK PROSE THAT MUST SURVIVE'));
    FRec.Add('the SECOND block''s authored remark survives', Has(After, 'SECOND BLOCK REMARK THAT MUST SURVIVE'));
    FRec.Add('and the engine STILL writes its facts for this declaration', Has(After, 'Called from: AOnly\.CallFromA'), 'dry said: ' + Dry);
    { CONTROL }
    var Ctl: TArm:= NewArm(Work, 'single', 'stk-single.pas.txt');
    var CtlDry: string:= T5S5.Eng(['document', '--unit', Ctl.Pas, '--db', Ctl.Db], Cwd).Both;
    T5S5.Eng(['document', '--unit', Ctl.Pas, '--db', Ctl.Db, '--apply', '--no-backup'], Cwd);
    var CtlAfter: string:= TFile.ReadAllText(Ctl.Pas);
    FRec.Add('the ordinary merge wants to write', Has(CtlDry, 'edit\(s\)'), 'said: ' + CtlDry);
    FRec.Add('the ordinary merge preserves authored prose', Has(CtlAfter, 'SECOND BLOCK PROSE THAT MUST SURVIVE'));
    FRec.Add('the ordinary merge writes the fact', Has(CtlAfter, 'Called from: AOnly\.CallFromA'));
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT5as5StackedRegionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as5StackedRegionTest.StackedRegionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('StackedRegionCheck', [
    'the FIRST block''s authored summary survives', 'the FIRST block''s authored remark survives',
    'the SECOND block''s authored summary survives', 'the SECOND block''s authored remark survives',
    'and the engine STILL writes its facts for this declaration',
    'the ordinary merge wants to write', 'the ordinary merge preserves authored prose', 'the ordinary merge writes the fact']);
  TDUnitX.RegisterTestFixture(TDLT5as5StackedRegionTest);

end.
