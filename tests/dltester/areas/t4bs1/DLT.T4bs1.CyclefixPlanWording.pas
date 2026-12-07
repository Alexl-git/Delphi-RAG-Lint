unit DLT.T4bs1.CyclefixPlanWording;

/// <summary>Twin of run_cyclefix_plan_wording.ps1 (E18 Task 3b): three wording defects of `cycles --plan` -- (c) the `(loaded defaults from ...)` note is a STDERR line (the plan on stdout holds none and ends with its own last line; hard control: the note IS on stderr), (b) a routine that blocks an edge names the pointer unit and is cut by routine-call inversion (R1), (a) a companion type pulled in only by a moved var prints `Used by: only the moved var` instead of no Used-by line (needs the demo after Part A of cycle 1, applied with tools\follow-cycle-plan.ps1, re-indexed and re-planned).</summary>
/// <remarks>Same 11 checks as the runner (the a1 check is always recorded; the runner only runs it when the a0 item is found, and a0 fails then anyway). A copy of circular-demo (all top-level files) is planned with `cycles --edges --causes --plan --format text --library-db none` through DLT.T3s5.Common; an EMPTY .drag-lint.json is written into the scratch cwd so the note of (c) exists. The follower runs in a pwsh child. Category t4bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_plan_wording.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs1')]
  TDLT4bs1CyclefixPlanWordingTest = class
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
    procedure T1CyclefixPlanWordingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.T3s5.Common,
  DLT.T4bs1.Common;

const
  WantB = 'Cut the edge `demoblueprint -> demoblueprint.viewmodel` by **routine-call inversion**: `demoblueprint` takes only the routine ' +
    '`DemoBlueprintViewModelCreate` from `demoblueprint.viewmodel`, and every type of its signature is declared outside this cycle. ' +
    '`demoblueprint` calls it through a procedural variable declared in `DemoBlueprint.Interfaces` instead.';

/// <summary>The planning arguments of the runner's Get-Plan.</summary>
const
  PlanArgs: array[0..6] of string = ('--edges', '--causes', '--plan', '--format', 'text', '--library-db', 'none');

/// <summary>Hash of every .pas of a folder (sorted by name), joined.</summary>
/// <param name="pDir">The folder.</param>
/// <returns>The joined hashes.</returns>
function SourceHashes(const pDir: string): string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(pDir, '*.pas');
  TArray.Sort<string>(Files, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareText(ExtractFileName(pA), ExtractFileName(pB));
    end));
  Result:= '';
  for var F: string in Files do
    Result:= Result + (if Result = '' then '' else ',') + THashSHA2.GetHashStringFromFile(F);
end;

procedure TDLT4bs1CyclefixPlanWordingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs1planword');
  try
    Fx.Put('.drag-lint.json', '{}');
    var Root: string:= TT3s5.Tree(Fx, 'circular-demo', 'circular-demo', False);
    var Db: string:= Fx.P('demo.sqlite');
    var Proj: string:= TPath.Combine(Root, 'CircularDemo.dproj');
    var Ix: Integer:= TT3s5.IndexProject(Fx, Proj, Db);
    FRec.Add('demo indexed', Ix = 0, 'exit=' + IntToStr(Ix));

    var P0: TCfRun:= TT3s5.RunCycles(Fx, Db, 'plan0', PlanArgs);
    FRec.Add('plan exit 0', P0.ExitCode = 0, 'exit=' + IntToStr(P0.ExitCode));
    FRec.Add('c1 stdout has no "(loaded defaults" note', not TT4.Rx(P0.Text, 'loaded defaults'));
    var Ls: TArray<string>:= TT3s5.Split(P0.Text.TrimRight);
    var LastLine: string:= (if Length(Ls) > 0 then Ls[High(Ls)] else '');
    FRec.Add('c2 stdout ends with plan text, not a note', not TT4.Rx(LastLine, '^\('), LastLine);
    var Ctl: TCfRun:= TT3s5.RunCycles(Fx, Db, 'planctl', PlanArgs);
    FRec.Add('c3 control: the note is on stderr (defaults file written by this runner)', TT4.Rx(Ctl.ErrText, 'loaded defaults'), 'stderr=[' + Ctl.ErrText.Trim + ']');

    var Flat: string:= TRegEx.Replace(P0.Text, '\s+', ' ');
    FRec.Add('b1 edge line names the routine and the interface unit', Flat.Contains(WantB));

    var Before: string:= SourceHashes(Root);
    var Fo: TCfFollow:= TT3s5.Follow(Fx, P0.PlanFile, 1, Root);
    var After: string:= SourceHashes(Root);
    FRec.Add('Part A of cycle 1 applied (exit 0)', Fo.ExitCode = 0, 'exit=' + IntToStr(Fo.ExitCode) + ' ' + Fo.Text);
    FRec.Add('Part A changed the demo sources', Before <> After);
    var Ix2: Integer:= TT3s5.IndexProject(Fx, Proj, Db);
    FRec.Add('demo re-indexed', Ix2 = 0, 'exit=' + IntToStr(Ix2));
    var P1: TCfRun:= TT3s5.RunCycles(Fx, Db, 'plan1', PlanArgs);
    var Lines: TArray<string>:= TT3s5.Split(P1.Text);
    var Idx: Integer:= -1;
    for var K: Integer:= 0 to High(Lines) do
      if TRegEx.IsMatch(Lines[K], '^\d+\. `TDemoSettings` -- ') then
      begin
        Idx:= K;
        Break;
      end;
    FRec.Add('a0 Part B item for TDemoSettings found', Idx >= 0);
    var Blk: string:= '';
    var HasUsedBy: Boolean:= False;
    if Idx >= 0 then
    begin
      var K: Integer:= Idx + 1;
      while (K <= High(Lines)) and TRegEx.IsMatch(Lines[K], '^   ') do
      begin
        Blk:= Blk + (if Blk = '' then '' else ' | ') + Lines[K];
        if Lines[K] = '   - Used by: only the moved var `GDemoSettings`' then
          HasUsedBy:= True;
        Inc(K);
      end;
    end;
    FRec.Add('a1 item says "Used by: only the moved var `GDemoSettings`"', HasUsedBy, Blk);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs1CyclefixPlanWordingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs1CyclefixPlanWordingTest.T1CyclefixPlanWordingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CyclefixPlanWordingCheck', ['demo indexed', 'plan exit 0', 'c1 stdout has no "(loaded defaults" note', 'c2 stdout ends with plan text, not a note',
    'c3 control: the note is on stderr (defaults file written by this runner)', 'b1 edge line names the routine and the interface unit',
    'Part A of cycle 1 applied (exit 0)', 'Part A changed the demo sources', 'demo re-indexed', 'a0 Part B item for TDemoSettings found',
    'a1 item says "Used by: only the moved var `GDemoSettings`"']);
  TDUnitX.RegisterTestFixture(TDLT4bs1CyclefixPlanWordingTest);

end.
