unit DLT.V230reflim3.Superclass;

/// <summary>extract-superclass into an EXISTING unit whose IMPLEMENTATION uses already lists a unit that only the pulled
/// bodies need: the plan keeps it in the implementation uses and no longer refuses with "move it to the interface uses
/// first". A unit the pulled DECLARATIONS need is still refused (control), and an interface-needed unit the target lacks
/// still goes to its interface uses.</summary>
/// <remarks>The fixture project (fixtures\rx: RxProj with RxAnc, RxHelp, RxTarget, RxImplT, RxUnit, RxUnit2, RxUnit3,
/// RxBack, RxCyc) is copied into a scratch folder and indexed with `--library-db none`. Category v230reflim3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Interfaces,
  DRagLint.Refactor.ExtractSuperclass;

type
  /// <summary>Which target uses section takes the units the pulled code needs.</summary>
  [TestFixture]
  [Category('v230reflim3')]
  TDLV230reflim3SuperclassTest = class
  strict private
    FDir: string;
    FStore: ISymbolStore;
    function Plan(const pClass: string; const pMembers: TArray<string>; const pBaseUnit: string): TExtractSuperclassPlan;
    function Applied(const pPlan: TExtractSuperclassPlan; const pUnit: string): string;
  public
    /// <summary>Copies and indexes the fixture project (read only).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the store and deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The target lists System.SysUtils and RxHelp in its implementation uses; TMover's declarations need neither
    /// (their bodies do): the plan is made, the target's interface uses gain only RxAnc, its implementation uses are not
    /// duplicated.</summary>
    [Test] procedure ImplUsesOnly_BodyNeeds_Plans;
    /// <summary>Controls: a unit the pulled declarations need still goes to the interface uses of a target that lacks it,
    /// still refuses (unparsed-shape) when the target lists it in its implementation uses only, and the base-unit-cycle
    /// refusal is unchanged.</summary>
    [Test] procedure Controls_StillRefuseAndPlace;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DRagLint.Refactor.TextEdit,
  DRagLint.Storage.SQLite;

const
  SERVE_MS = 180000;

procedure TDLV230reflim3SuperclassTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v230reflim3');
  var Dst:= TPath.Combine(FDir, 'plan');
  TDirectory.Copy(TDLPaths.Repo('tests\dltester\areas\v230reflim3\fixtures\rx'), Dst);
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(Dst, 'RxProj.dproj'),
    '--db', TPath.Combine(Dst, 'rx.sqlite'), '--library-db', 'none'], Dst, SERVE_MS);
  Assert.AreEqual(0, R.ExitCode, 'FATAL: index: ' + R.StdOut + R.StdErr);
  FStore:= TSQLiteSymbolStore.Create(TPath.Combine(Dst, 'rx.sqlite'), True);
end;

procedure TDLV230reflim3SuperclassTest.TearDownFixture;
begin
  FStore:= nil;
  TDLWorkDir.Drop(FDir);
end;

function TDLV230reflim3SuperclassTest.Plan(const pClass: string; const pMembers: TArray<string>;
  const pBaseUnit: string): TExtractSuperclassPlan;
begin
  var Req:= Default(TExtractSuperclassRequest);
  Req.ClassName:= pClass;
  Req.BaseName:= 'TB';
  Req.Members:= pMembers;
  Req.BaseUnit:= pBaseUnit;
  Result:= PlanExtractSuperclass(FStore, Req);
end;

function TDLV230reflim3SuperclassTest.Applied(const pPlan: TExtractSuperclassPlan; const pUnit: string): string;
begin
  var Path:= TPath.Combine(FDir, 'plan\' + pUnit);
  var Mine: TArray<TTextEdit>:= nil;
  for var E in pPlan.Edits do
    if SameText(E.FilePath, Path) then Mine:= Mine + [E];
  Result:= TTextEditApplier.ApplyToText(Path, TFile.ReadAllText(Path, TEncoding.ASCII), Mine);
end;

procedure TDLV230reflim3SuperclassTest.ImplUsesOnly_BodyNeeds_Plans;
begin
  var P:= Plan('RxUnit.TMover', ['FCount', 'Calc', 'Count'], 'RxImplT');
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(P.Refusal), P.Reason);
  var Tgt:= Applied(P, 'RxImplT.pas');
  var IfPart: string:= Copy(Tgt, 1, Pos('implementation', Tgt) - 1);
  Assert.Contains(IfPart, 'RxAnc', 'the ancestor''s unit goes to the interface uses');
  Assert.DoesNotContain(IfPart, 'System.SysUtils', 'SysUtils stays in the implementation uses (only the bodies need it)');
  Assert.DoesNotContain(IfPart, 'RxHelp', 'RxHelp stays in the implementation uses');
  var ImplPart: string:= Copy(Tgt, Pos('implementation', Tgt), MaxInt);
  Assert.AreEqual(2, Integer(Length(ImplPart.Split(['System.SysUtils'], TStringSplitOptions.None))), 'SysUtils is listed once');
  Assert.AreEqual(2, Integer(Length(ImplPart.Split(['RxHelp'], TStringSplitOptions.None))), 'RxHelp is listed once');
  Assert.Contains(Tgt, 'function TB.Calc: Integer;', 'the body moved');
end;

procedure TDLV230reflim3SuperclassTest.Controls_StillRefuseAndPlace;
begin
  { positive control: TMover3's declaration (FErr: Exception) needs SysUtils in the interface }
  var P:= Plan('RxUnit3.TMover3', ['FErr', 'Code'], 'RxTarget');
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(P.Refusal), P.Reason);
  var Tgt:= Applied(P, 'RxTarget.pas');
  Assert.Contains(Copy(Tgt, 1, Pos('implementation', Tgt) - 1), 'System.SysUtils', 'an interface-needed unit goes to the interface uses');
  { the same members into a target that lists SysUtils in its implementation uses only: still refused }
  var R:= Plan('RxUnit3.TMover3', ['FErr', 'Code'], 'RxImplT');
  Assert.AreEqual('unparsed-shape', ExtractSuperclassRefusalCode(R.Refusal), R.Reason);
  Assert.Contains(R.Reason, 'System.SysUtils');
  { the cycle refusal is untouched }
  var C:= Plan('RxUnit2.TMover2', ['FTotal', 'FBack', 'Sum'], 'RxTarget');
  Assert.AreEqual('base-unit-cycle', ExtractSuperclassRefusalCode(C.Refusal), C.Reason);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230reflim3SuperclassTest);

end.
