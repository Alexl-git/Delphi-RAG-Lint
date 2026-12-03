unit DLT.T2a1.AbsoluteAliasing;

/// <summary>`Overlay: cardinal absolute InVal;` binds the alias to its target's storage for the flow rules.</summary>
/// <remarks>Twin of tests\autotest\run_absolute_aliasing.ps1 (9 checks -> 9 tests, same expectations):
/// A1/A2 no used-before-assignment in either direction, A3/A4 the MStreams shape is no dead store, A5 no
/// write-only-local on the target, C1-C3 positive controls (no `absolute`, genuine dead store, genuinely
/// write-only local still fire), VACUITY (the linter produced findings). Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_absolute_aliasing.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a1')]
  TDLT2a1AbsoluteAliasingTest = class
  strict private
    FWork: string;
    FLines: TArray<string>;
    FFs: TDLFindings;
  public
    /// <summary>Writes the fixture and lints it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A1 assign target, read alias.</summary>
    [Test] procedure A1AssignTargetReadAlias;
    /// <summary>A2 assign alias, read target.</summary>
    [Test] procedure A2AssignAliasReadTarget;
    /// <summary>A3 MStreams shape is no dead store.</summary>
    [Test] procedure A3MStreamsNoDeadStore;
    /// <summary>A4 MStreams shape has no used-before-assignment.</summary>
    [Test] procedure A4MStreamsNoUsedBeforeAssignment;
    /// <summary>C1 control without absolute still reported.</summary>
    [Test] procedure C1NoAbsoluteStillReported;
    /// <summary>C2 control a genuine dead store still reported.</summary>
    [Test] procedure C2GenuineDeadStoreStillReported;
    /// <summary>A5 no write-only-local on the target.</summary>
    [Test] procedure A5NoWriteOnlyLocalOnTarget;
    /// <summary>C3 control a write-only local still reported.</summary>
    [Test] procedure C3WriteOnlyLocalStillReported;
    /// <summary>VACUITY the linter produced findings at all.</summary>
    [Test] procedure VacuityLinterProducedFindings;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.T2a1;

const
  FIXTURE = '''
unit uAbsolute;

interface

function AssignTargetReadAlias(V: single): cardinal;
function AssignAliasReadTarget(V: cardinal): single;
function MStreamsShape(const Value: single): single;
function NoAbsoluteControl(V: single): cardinal;
function GenuineDeadStoreControl(V: cardinal): cardinal;

implementation

function AssignTargetReadAlias(V: single): cardinal;
var
  InVal  : single                 ;
  Overlay: cardinal absolute InVal;
begin
  InVal  := V;
  Result := Overlay;
end;

function AssignAliasReadTarget(V: cardinal): single;
var
  InVal  : single                 ;
  Overlay: cardinal absolute InVal;
begin
  Overlay := V;
  Result  := InVal;
end;

function MStreamsShape(const Value: single): single;
var
  InVal  : single                 ;
  Overlay: cardinal absolute InVal;
begin
  InVal   := Value;
  Overlay := Overlay + 1;
  Result  := InVal;
end;

function NoAbsoluteControl(V: single): cardinal;
var
  InVal  : single ;
  Overlay: cardinal;
begin
  InVal  := V;
  Result := Overlay;
end;

function GenuineDeadStoreControl(V: cardinal): cardinal;
var
  Tmp: cardinal;
begin
  Tmp    := 1;
  Tmp    := V;
  Result := Tmp;
end;

end.
''';

procedure TDLT2a1AbsoluteAliasingTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a1abs');
  var Pas: string:= TPath.Combine(FWork, 'uAbsolute.pas');
  TT2a1.Put(Pas, FIXTURE);
  FLines:= TT2a1.GetLines(Pas);
  FFs:= TT2a1.LintJson(Pas, FWork, []);
end;

procedure TDLT2a1AbsoluteAliasingTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1AbsoluteAliasingTest.A1AssignTargetReadAlias;
begin
  Assert.IsFalse(TT2a1.HasIn(FFs, FLines, 'AssignTargetReadAlias', 'used-before-assignment'), 'Overlay reported despite InVal being assigned');
end;

procedure TDLT2a1AbsoluteAliasingTest.A2AssignAliasReadTarget;
begin
  Assert.IsFalse(TT2a1.HasIn(FFs, FLines, 'AssignAliasReadTarget', 'used-before-assignment'), 'InVal reported despite Overlay being assigned');
end;

procedure TDLT2a1AbsoluteAliasingTest.A3MStreamsNoDeadStore;
begin
  Assert.IsFalse(TT2a1.HasIn(FFs, FLines, 'MStreamsShape', 'overwrite-before-read'), 'the store through the alias is read via the target -- not a dead store');
end;

procedure TDLT2a1AbsoluteAliasingTest.A4MStreamsNoUsedBeforeAssignment;
begin
  Assert.IsFalse(TT2a1.HasIn(FFs, FLines, 'MStreamsShape', 'used-before-assignment'), 'Overlay is assigned through InVal');
end;

procedure TDLT2a1AbsoluteAliasingTest.C1NoAbsoluteStillReported;
begin
  Assert.IsTrue(TT2a1.HasIn(FFs, FLines, 'NoAbsoluteControl', 'used-before-assignment'), 'the control stopped firing: the fix is over-broad, not alias-aware');
end;

procedure TDLT2a1AbsoluteAliasingTest.C2GenuineDeadStoreStillReported;
begin
  Assert.IsTrue(TT2a1.HasIn(FFs, FLines, 'GenuineDeadStoreControl', 'overwrite-before-read'), 'overwrite-before-read stopped firing entirely');
end;

procedure TDLT2a1AbsoluteAliasingTest.A5NoWriteOnlyLocalOnTarget;
begin
  Assert.IsFalse(TT2a1.HasIn(FFs, FLines, 'AssignTargetReadAlias', 'write-only-local'), 'InVal is read through Overlay');
end;

procedure TDLT2a1AbsoluteAliasingTest.C3WriteOnlyLocalStillReported;
begin
  Assert.IsTrue(TT2a1.HasIn(FFs, FLines, 'NoAbsoluteControl', 'write-only-local'), 'write-only-local stopped firing entirely');
end;

procedure TDLT2a1AbsoluteAliasingTest.VacuityLinterProducedFindings;
begin
  Assert.IsTrue(Length(FFs.Items) > 0, 'no findings whatsoever -- the fixture is measuring nothing');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1AbsoluteAliasingTest);

end.
