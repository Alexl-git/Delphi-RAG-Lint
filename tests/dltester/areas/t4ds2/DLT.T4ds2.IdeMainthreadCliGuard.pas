unit DLT.T4ds2.IdeMainthreadCliGuard;

/// <summary>Twin of run_ide_mainthread_cli_guard.ps1 (IDE-MAINTHREAD-CLI): units whose CLI runs were moved off the IDE main thread must not grow a synchronous spawn back. A source guard: each row names a plugin unit and how many synchronous spawns (RunCaptureStdout / RunAndCaptureStdout / RunCaptureStreaming calls, comments stripped) it may still hold; 0 = nothing runs on the main thread. The run also checks itself: a spawn line planted in an in-memory copy of each unit must be counted, so a broken pattern cannot pass by matching nothing.</summary>
/// <remarks>9 tests, one per row of the runner (the runner prints one ok/FAIL line per unit and a verdict line; it has no Check function). Pure file reads of src\delphi-plugin in the tree; no engine, no spawn. Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_ide_mainthread_cli_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2IdeMainthreadCliGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Evaluates every row once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per row of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1MainthreadCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

type
  /// <summary>One guarded unit: name and the number of synchronous spawns it may still hold.</summary>
  TRow = record
    UnitName: string;
    Budget: Integer;
  end;

const
  SPAWN_RX = '\b(RunCaptureStdout|RunAndCaptureStdout|RunCaptureStreaming)\s*\(';
  ROWS: array[0..8] of TRow = (
    (UnitName: 'DragLint.Plugin.SymbolSearchForm'; Budget: 0), (UnitName: 'DragLint.Plugin.SearchForm'; Budget: 0),
    (UnitName: 'DragLint.Plugin.UsagesForm'; Budget: 0), (UnitName: 'DragLint.Plugin.LintOptionsFrame'; Budget: 0),
    (UnitName: 'DragLint.Plugin.UsesDepsFrame'; Budget: 0), (UnitName: 'DragLint.Plugin.Reports'; Budget: 0),
    (UnitName: 'DragLint.Plugin.Diagnose'; Budget: 0), (UnitName: 'DragLint.Plugin.StructureForm'; Budget: 0),
    (UnitName: 'DragLint.Plugin.Editor'; Budget: 14));

/// <summary>The runner's Count-Spawns: spawn calls left after {...} and // comments are stripped.</summary>
function CountSpawns(const pText: string): Integer;
begin
  var T: string:= TRegEx.Replace(pText, '\{[^}]*\}', '');
  T:= TRegEx.Replace(T, '//.*$', '', [roMultiLine]);
  Result:= TRegEx.Matches(T, SPAWN_RX).Count;
end;

function IdRow(const pR: TRow): string;
begin
  Result:= pR.UnitName + ' within its spawn budget (' + IntToStr(pR.Budget) + ')';
end;

procedure TDLT4ds2IdeMainthreadCliGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  for var R: TRow in ROWS do
  begin
    var Path: string:= TDLPaths.Repo('src\delphi-plugin\' + R.UnitName + '.pas');
    if not TFile.Exists(Path) then
    begin
      FRec.Add(IdRow(R), False, 'unit not found at ' + Path);
      Continue;
    end;
    var Src: string:= TFile.ReadAllText(Path);
    var Probe: Integer:= CountSpawns(Src + #13#10'x:= RunCaptureStdout(a, b, 1);'#13#10);
    var N: Integer:= CountSpawns(Src);
    if Probe <> N + 1 then
      FRec.Add(IdRow(R), False, 'the pattern did not count a planted spawn (' + IntToStr(Probe) + ' vs ' + IntToStr(N) + ')')
    else
      FRec.Add(IdRow(R), N <= R.Budget, IntToStr(N) + ' synchronous spawn(s), budget ' + IntToStr(R.Budget));
  end;
end;

procedure TDLT4ds2IdeMainthreadCliGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2IdeMainthreadCliGuardTest.T1MainthreadCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= nil;
  for var R: TRow in ROWS do
    Ids:= Ids + [IdRow(R)];
  TC4Registry.Add('T1MainthreadCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4ds2IdeMainthreadCliGuardTest);

end.
