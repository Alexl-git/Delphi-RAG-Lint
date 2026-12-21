unit DLT.T5as4.FixNewrules;

/// <summary>Twin of run_fix_newrules.ps1: `lint --file F --fix --fix-line L --fix-rule R --json --apply` fixes the targeted finding of each new autofix rule (not-not, as-tobject, five boolean-comparison shapes, reserved-word casing, assigned-free, off-by-one) and the neighbouring line stays untouched.</summary>
/// <remarks>31 runner checks -> 31 tests, 1:1 (ids fNNa finding present, fNNb applied=true, fNNc the fixed line; f31 the untouched line 18 of redundant_assigned_free.pas). Each call works on a fresh copy of the fixture from tests\autofix\fixtures. The engine is spawned (lint --fix is fresh-process state). Like the runner the line compare is case-INSENSITIVE (PowerShell -eq), so a casing-only fix (reserved-word-casing) cannot fail it; the twin mirrors that on purpose. Category t5as4.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: the unit is outside the lane index
  DLT.T2c4.Common;

type
  /// <summary>run_fix_newrules.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as4')]
  TDLT5as4FixNewrulesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the ten fix calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('[not-not]: targeted finding present', 'f01a')]
    [TestCase('[not-not]: applied=true', 'f01b')]
    [TestCase('[not-not]: line 12 is the fixed text', 'f01c')]
    [TestCase('[as-tobject]: targeted finding present', 'f02a')]
    [TestCase('[as-tobject]: applied=true', 'f02b')]
    [TestCase('[as-tobject]: line 14 is the fixed text', 'f02c')]
    [TestCase('[bc:=True]: targeted finding present', 'f03a')]
    [TestCase('[bc:=True]: applied=true', 'f03b')]
    [TestCase('[bc:=True]: line 12 is the fixed text', 'f03c')]
    [TestCase('[bc:<>False]: targeted finding present', 'f04a')]
    [TestCase('[bc:<>False]: applied=true', 'f04b')]
    [TestCase('[bc:<>False]: line 13 is the fixed text', 'f04c')]
    [TestCase('[bc:=False]: targeted finding present', 'f05a')]
    [TestCase('[bc:=False]: applied=true', 'f05b')]
    [TestCase('[bc:=False]: line 14 is the fixed text', 'f05c')]
    [TestCase('[bc:<>True]: targeted finding present', 'f06a')]
    [TestCase('[bc:<>True]: applied=true', 'f06b')]
    [TestCase('[bc:<>True]: line 15 is the fixed text', 'f06c')]
    [TestCase('[bc:compound]: targeted finding present', 'f07a')]
    [TestCase('[bc:compound]: applied=true', 'f07b')]
    [TestCase('[bc:compound]: line 16 is the fixed text', 'f07c')]
    [TestCase('[kw-casing]: targeted finding present', 'f08a')]
    [TestCase('[kw-casing]: applied=true', 'f08b')]
    [TestCase('[kw-casing]: line 12 is the fixed text', 'f08c')]
    [TestCase('[assigned-free]: targeted finding present', 'f09a')]
    [TestCase('[assigned-free]: applied=true', 'f09b')]
    [TestCase('[assigned-free]: line 16 is the fixed text', 'f09c')]
    [TestCase('[off-by-one]: targeted finding present', 'f10a')]
    [TestCase('[off-by-one]: applied=true', 'f10b')]
    [TestCase('[off-by-one]: line 14 is the fixed text', 'f10c')]
    [TestCase('[assigned-free] line 18 (Authenticated) untouched', 'f31')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

type
  /// <summary>One Assert-Fix call of the runner.</summary>
  TFixCase = record
    Fixture: string;
    Line: Integer;
    Rule: string;
    Expect: string;
  end;

const
  CASES: array[1..10] of TFixCase = (
    (Fixture: 'redundant_not_not.pas'; Line: 12; Rule: 'redundant-not-not'; Expect: 'B := Flag;'),
    (Fixture: 'redundant_as_tobject.pas'; Line: 14; Rule: 'redundant-as-tobject'; Expect: 'Obj := Sender;'),
    (Fixture: 'boolean_comparison.pas'; Line: 12; Rule: 'boolean-comparison-true'; Expect: 'if Flag then Flag := False;'),
    (Fixture: 'boolean_comparison.pas'; Line: 13; Rule: 'boolean-comparison-true'; Expect: 'if Flag then Flag := False;'),
    (Fixture: 'boolean_comparison.pas'; Line: 14; Rule: 'boolean-comparison-true'; Expect: 'if not Flag then Flag := False;'),
    (Fixture: 'boolean_comparison.pas'; Line: 15; Rule: 'boolean-comparison-true'; Expect: 'if not Flag then Flag := False;'),
    (Fixture: 'boolean_comparison.pas'; Line: 16; Rule: 'boolean-comparison-true'; Expect: 'if not (A and B) then Flag := False;'),
    (Fixture: 'reserved_word_casing.pas'; Line: 12; Rule: 'reserved-word-casing'; Expect: 'if Flag then Flag := False;'),
    (Fixture: 'redundant_assigned_free.pas'; Line: 16; Rule: 'redundant-assigned-free'; Expect: 'Obj.Free;'),
    (Fixture: 'off_by_one.pas'; Line: 14; Rule: 'off-by-one-count'; Expect: 'for I := 0 to List.Count - 1 do'));
  FIXTURE_DIR = 'tests\autofix\fixtures';
  ASSIGNED_FREE_CASE = 9;
  UNTOUCHED_LINE = 18;
  UNTOUCHED_TEXT = 'if Authenticated then Obj := nil;';

/// <summary>Assert-Fix for one case: a fresh fixture copy, the fix command, the three checks; returns the fixed file path.</summary>
function RunCase(pRec: TC4Rec; pIx: Integer): string;
begin
  var C: TFixCase:= CASES[pIx];
  var Work: string:= TDLWorkDir.New('t5newrules');
  Result:= TDLWorkDir.CopyInto(TDLPaths.Repo(TPath.Combine(FIXTURE_DIR, C.Fixture)), Work);
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['lint', '--file', Result, '--fix', '--fix-line', IntToStr(C.Line),
    '--fix-rule', C.Rule, '--json', '--apply'], Work);
  var Found: TJSONObject:= nil;
  var Arr: TJSONValue:= nil;
  var B: Integer:= R.StdOut.IndexOf('[');
  if B >= 0 then
    Arr:= TJSONObject.ParseJSONValue(R.StdOut.Substring(B));
  try
    if Arr is TJSONArray then
      for var V: TJSONValue in TJSONArray(Arr) do
        if (Found = nil) and (V is TJSONObject) and (V.GetValue<string>('rule', '') = C.Rule) then
          Found:= TJSONObject(V);
    var Id: string:= Format('f%.2d', [pIx]);
    pRec.Add(Id + 'a', Found <> nil, R.StdOut);
    if Found <> nil then
      pRec.Add(Id + 'b', Found.GetValue<Boolean>('applied', False), R.StdOut);
  finally
    Arr.Free;
  end;
  var Lines: TArray<string>:= TFile.ReadAllLines(Result, TEncoding.ANSI);
  var Got: string:= '';
  if Length(Lines) >= C.Line then
    Got:= Lines[C.Line - 1].Trim;
  pRec.Add(Format('f%.2dc', [pIx]), SameText(Got, C.Expect), Format('line %d => ''%s'' (got ''%s'')', [C.Line, C.Expect, Got]));
end;

procedure TDLT5as4FixNewrulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var AssignedFree: string:= '';
  for var I: Integer:= 1 to High(CASES) do
  begin
    var Fixed: string:= RunCase(FRec, I);
    if I = ASSIGNED_FREE_CASE then
      AssignedFree:= Fixed;
  end;
  if TFile.Exists(AssignedFree) then
  begin
    var L: string:= TFile.ReadAllLines(AssignedFree, TEncoding.ANSI)[UNTOUCHED_LINE - 1].Trim;
    FRec.Add('f31', SameText(L, UNTOUCHED_TEXT), L);
  end;
end;

procedure TDLT5as4FixNewrulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as4FixNewrulesTest.Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as4FixNewrulesTest);

end.
