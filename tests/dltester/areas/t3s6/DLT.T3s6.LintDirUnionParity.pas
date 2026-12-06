unit DLT.T3s6.LintDirUnionParity;

/// <summary>Twin of run_lint_dir_union_parity.ps1: `lint &lt;dir&gt;` must report the UNION of what `lint &lt;file&gt;` reports for every file the walk scanned, with the same flags. Case 1 (no --rule): the (file, rule, line) tuples of the directory run equal those of the per-file runs (nothing missing, nothing extra, same total); case 2 (--rule per built-in id): directory count = sum of the file counts and that sum is &gt; 0 (positive control).</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1. The fixture directory is built at run time from five tests\lint\*.pas copies, as the runner does. Every engine call is a SPAWNED engine (lint verbs depend on fresh-process rule loading). Category t3s6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_dir_union_parity.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s6')]
  TDLT3s6LintDirUnionParityTest = class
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
    procedure T1DirUnionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  Names: array[0..4] of string = ('raise-in-destructor', 'nil-check-after-dereference', 'try-except-swallowed', 'exception-escapes-thread', 'weak-hash-for-secret');

/// <summary>The (file|rule|line) tuples of one lint run, in output order.</summary>
function Tuples(pFx: TC4Fx; const pPath: string; const pExtra: array of string): TArray<string>;
begin
  var A: TArray<string>:= ['lint', pPath];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= nil;
  for var F: TTwinFind in TT3.Finds(pFx, A) do
    Result:= Result + [F.FileName + '|' + F.Rule + '|' + IntToStr(F.Line)];
end;

procedure TDLT3s6LintDirUnionParityTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s6dirunion');
  try
    var Dir: string:= Fx.P('fx');
    TDirectory.CreateDirectory(Dir);
    for var N: string in Names do
      TFile.Copy(TDLPaths.Repo('tests\lint\' + N + '.pas'), TPath.Combine(Dir, N + '.pas'), True);

    // Case 1: no --rule.
    var Dr: TArray<string>:= Tuples(Fx, Dir, []);
    var Per: TArray<string>:= nil;
    for var N: string in Names do
      Per:= Per + Tuples(Fx, TPath.Combine(Dir, N + '.pas'), []);
    var Missing: TArray<string>:= TTwinKit.Minus(Per, Dr);
    var Extra: TArray<string>:= TTwinKit.Minus(Dr, Per);
    FRec.Add('dir run has every per-file finding', Length(Missing) = 0, 'missing ' + IntToStr(Length(Missing)) + ': ' + TTwinKit.Join(Copy(Missing, 0, 5)));  // dl:ok magic-literal@f86f -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('dir run adds nothing the per-file runs lack', Length(Extra) = 0, 'extra ' + IntToStr(Length(Extra)) + ': ' + TTwinKit.Join(Copy(Extra, 0, 5)));  // dl:ok magic-literal@37f6 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('dir total = per-file total', Length(Dr) = Length(Per), 'dir ' + IntToStr(Length(Dr)) + ' per-file ' + IntToStr(Length(Per)));

    // Case 2: --rule <id>.
    for var R: string in Names do
    begin
      var D: Integer:= Length(Tuples(Fx, Dir, ['--rule', R]));
      var F: Integer:= 0;
      for var N: string in Names do
        Inc(F, Length(Tuples(Fx, TPath.Combine(Dir, N + '.pas'), ['--rule', R])));
      FRec.Add('--rule ' + R + ' : dir = per-file sum (> 0)', (F > 0) and (D = F), 'dir ' + IntToStr(D) + ' per-file sum ' + IntToStr(F));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s6LintDirUnionParityTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s6LintDirUnionParityTest.T1DirUnionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REG: --rule raise-in-destructor : dir = per-file sum (> 0)
  //REG: --rule nil-check-after-dereference : dir = per-file sum (> 0)
  //REG: --rule try-except-swallowed : dir = per-file sum (> 0)
  //REG: --rule exception-escapes-thread : dir = per-file sum (> 0)
  //REG: --rule weak-hash-for-secret : dir = per-file sum (> 0)
  //REGISTRY-BEGIN
  TC4Registry.Add('T1DirUnionCheck', [
    'dir run has every per-file finding', 'dir run adds nothing the per-file runs lack', 'dir total = per-file total',
    '--rule raise-in-destructor : dir = per-file sum (> 0)', '--rule nil-check-after-dereference : dir = per-file sum (> 0)',
    '--rule try-except-swallowed : dir = per-file sum (> 0)', '--rule exception-escapes-thread : dir = per-file sum (> 0)',
    '--rule weak-hash-for-secret : dir = per-file sum (> 0)']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s6LintDirUnionParityTest);

end.
