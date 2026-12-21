unit DLT.V210f10.NarrowParam;

/// <summary>The Narrow Parameter Type dialog model (2.1 row F10): DragLint.Plugin.NarrowParamModel builds the
/// TRefactorDialogSpec the shared dialog (F02) shows. Pure white-box tests; the IDE glue is not linked.</summary>
/// <remarks>Category v210f10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DragLint.Plugin.RefactorDialogModel;

type
  /// <summary>Candidates from the plan, the dialog fields and the command lines they produce.</summary>
  [TestFixture]
  [Category('v210f10')]
  TDLV210F10NarrowParamTest = class
  strict private
    function Base: TRefactorDialogSpec;
  public
    /// <summary>The combo offers each narrowable parameter once, in plan order; refused ones and notes are ignored.</summary>
    [Test] procedure CandidatesAreTheFixParams;
    /// <summary>A plan with no fixes (or not JSON) has no candidates.</summary>
    [Test] procedure NoFixesNoCandidates;
    /// <summary>Routine mode: routine field required and prefilled, parameter combo starts on 'all parameters'.</summary>
    [Test] procedure RoutineModeFields;
    /// <summary>The preview line carries --routine, --param, --project and ends in --preview-json.</summary>
    [Test] procedure PreviewLineForOneParameter;
    /// <summary>Leaving the combo on 'all parameters' adds no --param.</summary>
    [Test] procedure AllParametersOmitsParam;
    /// <summary>All-in-project mode: --all and --project, no routine field.</summary>
    [Test] procedure AllInProjectMode;
    /// <summary>No active project: refused with the reason (positive control: with a project it is accepted).</summary>
    [Test] procedure NoProjectRefusesApplyPath;
    /// <summary>An emptied routine field is named before any run.</summary>
    [Test] procedure EmptyRoutineIsNamed;
    /// <summary>The plan line that fills the combo.</summary>
    [Test] procedure PlanLine;
  end;

implementation

uses
  System.SysUtils,
  DragLint.Plugin.NarrowParamModel;

const
  PLAN =
    'drag-lint: note: loaded defaults'#10 +
    '{"schema": "narrow-param/1", "applied": false, "already_narrow": 0,' +
    ' "fixes": [{"file": "C:\\w\\U.pas", "line": 10, "routine": "U.TFoo.Bar", "param": "pA", "from": "TBase", "to": "TRoot"},' +
    '{"file": "C:\\w\\U.pas", "line": 10, "routine": "U.TFoo.Bar", "param": "pB", "from": "TBase", "to": "TMid"},' +
    '{"file": "C:\\w\\U.pas", "line": 10, "routine": "U.TFoo.Bar", "param": "pA", "from": "TBase", "to": "TRoot"}],' +
    ' "refused": [{"file": "C:\\w\\U.pas", "line": 10, "routine": "U.TFoo.Bar", "param": "pC", "from": "TBase",' +
    ' "kind": "other-use", "reason": "passed on"}]}'#10;
  PROJECT = 'C:\w\App.dproj';

function TDLV210F10NarrowParamTest.Base: TRefactorDialogSpec;
begin
  Result:= Default(TRefactorDialogSpec);
  Result.Title:= 'drag-lint: Narrow Parameter Type';
  Result.What:= 'Narrow Parameter Type';
  Result.ExePath:= 'C:\e\drag-lint.exe';
  Result.Verb:= 'narrow-param';
  Result.FixedArgs:= ['--db', 'C:\w\_D-RAG\App.sqlite'];
end;

procedure TDLV210F10NarrowParamTest.CandidatesAreTheFixParams;
begin
  var C: TArray<string>:= ParseNarrowCandidates(PLAN);
  Assert.AreEqual<Integer>(2, Length(C), 'pA twice and refused pC: two candidates');
  Assert.AreEqual<string>('pA', C[0]);
  Assert.AreEqual<string>('pB', C[1]);
end;

procedure TDLV210F10NarrowParamTest.NoFixesNoCandidates;
begin
  Assert.AreEqual<Integer>(0, Length(ParseNarrowCandidates('{"schema": "narrow-param/1", "fixes": [], "refused": []}')));
  Assert.AreEqual<Integer>(0, Length(ParseNarrowCandidates('not json')));
  Assert.AreEqual<Integer>(0, Length(ParseNarrowCandidates('')));
end;

procedure TDLV210F10NarrowParamTest.RoutineModeFields;
var
  Spec: TRefactorDialogSpec;
  Why : string;
begin
  Assert.IsTrue(BuildNarrowParamSpec(Base, 'U.TFoo.Bar', ['pA', 'pB'], False, PROJECT, Spec, Why), Why);
  Assert.AreEqual<Integer>(2, Length(Spec.Fields));
  Assert.AreEqual<string>('--routine', Spec.Fields[0].Flag);
  Assert.AreEqual<string>('U.TFoo.Bar', Spec.Fields[0].Value);
  Assert.IsTrue(Spec.Fields[0].Required);
  Assert.AreEqual<string>('--param', Spec.Fields[1].Flag);
  Assert.IsTrue(Spec.Fields[1].Kind = rfkCombo);
  Assert.AreEqual<Integer>(3, Length(Spec.Fields[1].Items), 'all parameters + 2');
  Assert.AreEqual<string>('', Spec.Fields[1].Items[0]);
  Assert.AreEqual<string>('pB', Spec.Fields[1].Items[2]);
end;

procedure TDLV210F10NarrowParamTest.PreviewLineForOneParameter;
var
  Spec: TRefactorDialogSpec;
  Why : string;
begin
  Assert.IsTrue(BuildNarrowParamSpec(Base, 'U.TFoo.Bar', ['pA', 'pB'], False, PROJECT, Spec, Why), Why);
  var Line: string:= BuildPreviewCmdLine(Spec, ['U.TFoo.Bar', 'pB']);
  Assert.IsTrue(Line.Contains('narrow-param'), Line);
  Assert.IsTrue(Line.Contains('--routine U.TFoo.Bar'), Line);
  Assert.IsTrue(Line.Contains('--param pB'), Line);
  Assert.IsTrue(Line.Contains('--project ' + PROJECT), Line);
  Assert.IsTrue(Line.EndsWith('--preview-json'), Line);
  Assert.IsFalse(Line.Contains('--all'), Line);
end;

procedure TDLV210F10NarrowParamTest.AllParametersOmitsParam;
var
  Spec: TRefactorDialogSpec;
  Why : string;
begin
  Assert.IsTrue(BuildNarrowParamSpec(Base, 'U.TFoo.Bar', ['pA'], False, PROJECT, Spec, Why), Why);
  Assert.IsFalse(BuildPreviewCmdLine(Spec, ['U.TFoo.Bar', '']).Contains('--param'));
end;

procedure TDLV210F10NarrowParamTest.AllInProjectMode;
var
  Spec: TRefactorDialogSpec;
  Why : string;
begin
  Assert.IsTrue(BuildNarrowParamSpec(Base, '', nil, True, PROJECT, Spec, Why), Why);
  Assert.AreEqual<Integer>(0, Length(Spec.Fields), 'no routine, no parameter: the whole project');
  var Line: string:= BuildPreviewCmdLine(Spec, nil);
  Assert.IsTrue(Line.Contains('--all'), Line);
  Assert.IsTrue(Line.Contains('--project ' + PROJECT), Line);
  Assert.IsFalse(Line.Contains('--routine'), Line);
end;

procedure TDLV210F10NarrowParamTest.NoProjectRefusesApplyPath;
var
  Spec: TRefactorDialogSpec;
  Why : string;
begin
  Assert.IsFalse(BuildNarrowParamSpec(Base, 'U.TFoo.Bar', ['pA'], False, '', Spec, Why), 'no project');
  Assert.IsTrue(Why.Contains('project'), Why);
  Assert.IsFalse(BuildNarrowParamSpec(Base, '', nil, True, '', Spec, Why), 'no project, all mode');
  Assert.IsTrue(BuildNarrowParamSpec(Base, 'U.TFoo.Bar', ['pA'], False, PROJECT, Spec, Why), 'positive control');
end;

procedure TDLV210F10NarrowParamTest.EmptyRoutineIsNamed;
var
  Spec: TRefactorDialogSpec;
  Why : string;
begin
  Assert.IsTrue(BuildNarrowParamSpec(Base, '', nil, False, PROJECT, Spec, Why), Why);
  Assert.IsTrue(MissingRequiredField(Spec.Fields, ['', '']).Contains('Routine'));
  Assert.AreEqual<string>('', MissingRequiredField(Spec.Fields, ['U.TFoo.Bar', '']));
end;

procedure TDLV210F10NarrowParamTest.PlanLine;
begin
  var Line: string:= NarrowPlanCmdLine('C:\e x\drag-lint.exe', 'C:\w\a.sqlite', PROJECT, 'U.TFoo.Bar');
  Assert.IsTrue(Line.StartsWith('"C:\e x\drag-lint.exe" narrow-param'), Line);
  Assert.IsTrue(Line.Contains('--routine U.TFoo.Bar'), Line);
  Assert.IsTrue(Line.Contains('--plan'), Line);
  Assert.IsTrue(Line.Contains('--format json'), Line);
  Assert.IsTrue(Line.Contains('--db C:\w\a.sqlite'), Line);
  Assert.IsTrue(Line.Contains('--project ' + PROJECT), Line);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210F10NarrowParamTest);

end.
