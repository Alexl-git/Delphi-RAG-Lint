unit DLT.T2c2.ContextTypeSurface;

/// <summary>`context` on a TYPE target (class or record) emits that type's own Class surface (it used to emit none), the
/// method path still emits its owner's surface, and a top-level routine gets NO class surface.</summary>
/// <remarks>Twin of tests\autotest\run_context_type_surface.ps1 (7 checks -> 7 tests, same expectations; the
/// fixture is the repo file tests\autotest\fixtures\contexttype\uCtxType.pas, staged by TFX). Category t2c2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_context_type_surface.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c2')]
  TDLT2c2ContextTypeSurfaceTest = class
  strict private
    FClass: string;
    FMethod: string;
    FRecord: string;
    FRoutine: string;
    FDir: string;
    function HasSection(const pBundle, pHead: string): Boolean;
  public
    /// <summary>Stages and indexes the fixture and builds the four bundles.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A class target emits a Class surface section.</summary>
    [Test] procedure ClassTargetEmitsSurface;
    /// <summary>... and the surface is the class's own members.</summary>
    [Test] procedure SurfaceIsOwnMembers;
    /// <summary>CONTROL an invented member is not in the surface.</summary>
    [Test] procedure InventedMemberAbsent;
    /// <summary>CONTROL the rest of the bundle is still built (Impl slice present).</summary>
    [Test] procedure ImplSliceStillBuilt;
    /// <summary>CONTROL a method target still gets its owner's surface.</summary>
    [Test] procedure MethodTargetKeepsOwnerSurface;
    /// <summary>A record target emits its own surface too.</summary>
    [Test] procedure RecordTargetEmitsSurface;
    /// <summary>CONTROL a unit-level routine gets no class surface.</summary>
    [Test] procedure RoutineGetsNoSurface;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.FX,
  DLT.WorkDir,
  DLT.T2c2.Common;

const
  FIXTURE = 'tests\autotest\fixtures\contexttype\uCtxType.pas';

function TDLT2c2ContextTypeSurfaceTest.HasSection(const pBundle, pHead: string): Boolean;
begin
  Result:= TC2.Has(pBundle, '(?m)^## ' + pHead + '\s*$');
end;

procedure TDLT2c2ContextTypeSurfaceTest.SetupFixture;
begin
  var Src: string;
  FDir:= TFX.Stage('ContextTypeSurface', [FIXTURE], Src);
  var Dir: string:= FDir;
  var Db: string:= TPath.Combine(Dir, 'ctxtype.sqlite');
  TFX.Index(Src, Db, Dir);
  FClass:= TC2.Ctx(Db, 'modify uCtxType.TWidget', [], Dir).StdOut;
  FMethod:= TC2.Ctx(Db, 'modify uCtxType.TWidget.Spin', [], Dir).StdOut;
  FRecord:= TC2.Ctx(Db, 'modify uCtxType.TPayload', [], Dir).StdOut;
  FRoutine:= TC2.Ctx(Db, 'modify uCtxType.Helper', [], Dir).StdOut;
end;

procedure TDLT2c2ContextTypeSurfaceTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLT2c2ContextTypeSurfaceTest.ClassTargetEmitsSurface;
begin
  Assert.IsTrue(HasSection(FClass, 'Class surface'), TC2.Flat(FClass));
end;

procedure TDLT2c2ContextTypeSurfaceTest.SurfaceIsOwnMembers;
begin
  var S: string:= TC2.Section(FClass, 'Class surface');
  Assert.IsTrue(TC2.Has(S, 'Spin') and TC2.Has(S, 'Measure'), TC2.Flat(S));
end;

procedure TDLT2c2ContextTypeSurfaceTest.InventedMemberAbsent;
begin
  Assert.IsFalse(TC2.Has(TC2.Section(FClass, 'Class surface'), 'ZzNotAMember'), 'the match is not vacuous');
end;

procedure TDLT2c2ContextTypeSurfaceTest.ImplSliceStillBuilt;
begin
  Assert.IsTrue(HasSection(FClass, 'Impl slice'), TC2.Flat(FClass));
end;

procedure TDLT2c2ContextTypeSurfaceTest.MethodTargetKeepsOwnerSurface;
begin
  Assert.IsTrue(HasSection(FMethod, 'Class surface') and TC2.Has(TC2.Section(FMethod, 'Class surface'), 'Measure'), TC2.Flat(FMethod));
end;

procedure TDLT2c2ContextTypeSurfaceTest.RecordTargetEmitsSurface;
begin
  Assert.IsTrue(HasSection(FRecord, 'Class surface') and TC2.Has(TC2.Section(FRecord, 'Class surface'), 'Describe'), TC2.Flat(FRecord));
end;

procedure TDLT2c2ContextTypeSurfaceTest.RoutineGetsNoSurface;
begin
  Assert.AreEqual('', TC2.Section(FRoutine, 'Class surface').Trim, 'surface of a unit-level routine');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c2ContextTypeSurfaceTest);

end.
