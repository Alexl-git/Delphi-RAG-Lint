unit DLT.T4ds3.LintProjectNote;

/// <summary>Twin of run_lint_project_note.ps1: `lint --project App.dpr --rule unit-not-in-dpr` reports its finding (positive control: the rule ran) and its closing stderr note says it was a project-level run instead of claiming "no index covers this file".</summary>
/// <remarks>All 3 checks (1:1). stdout and stderr are read separately, as the runner does. Spawned engine in a scratch folder. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_project_note.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3LintProjectNoteTest = class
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
    procedure T1LintProjectNoteCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  DLT.T4ds3.Common;

procedure TDLT4ds3LintProjectNoteTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds3projnote');
  try
    var Unit1: string:= 'unit uA;' + #13#10 + #13#10 + 'interface' + #13#10 + #13#10 + 'implementation' + #13#10 + #13#10 + 'end.' + #13#10;
    Fx.Put('uA.pas', Unit1.Replace('interface', 'interface' + #13#10 + #13#10 + 'uses uOrphan;')); { 2.8: only a used unit the .dpr leaves out is a finding when there is no .dproj }
    Fx.Put('uOrphan.pas', Unit1.Replace('uA', 'uOrphan'));
    Fx.Put('App.dpr', 'program App;' + #13#10 + #13#10 + 'uses' + #13#10 + '  uA in ''uA.pas'';' + #13#10 + #13#10 + 'begin' + #13#10 + 'end.' + #13#10);
    var R:= TT3.Go(Fx, ['lint', '--project', Fx.P('App.dpr'), '--rule', 'unit-not-in-dpr']);
    FRec.Add('V2 POSITIVE CONTROL the rule ran and reported a unit-not-in-dpr finding', TT43.Rx(R.StdOut, 'unit-not-in-dpr:'), 'stdout=' + R.StdOut.Trim);
    FRec.Add('no false "no index covers this file" claim', not TT43.Rx(R.StdErr, 'checked without an index|does not hold this file'), 'stderr=' + R.StdErr.Trim);
    FRec.Add('the note says it was a project-level run', TT43.Rx(R.StdErr, 'project-level run'), 'stderr=' + R.StdErr.Trim);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds3LintProjectNoteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3LintProjectNoteTest.T1LintProjectNoteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LintProjectNoteCheck', ['V2 POSITIVE CONTROL the rule ran and reported a unit-not-in-dpr finding',
    'no false "no index covers this file" claim', 'the note says it was a project-level run']);
  TDUnitX.RegisterTestFixture(TDLT4ds3LintProjectNoteTest);

end.
