unit DLT.V210fixgate2.RetryWithoutBadFile;

/// <summary>The compile gate of a multi-file `lint --fix --apply` (2.1 N32): when the after-build fails on ONE rewritten file,
/// the gate retries once without that file's edits, writes the others, and names the left-out file with its compiler
/// error. Before 2.1 the whole pass was refused and nothing was written.</summary>
/// <remarks>No test seam: fixture tests\fixtures\v210\fixgate2 is a 3-unit program; the pos-arguments-swapped fix compiles in
/// FgA and FgB (Pos(pText, ';') -> Pos(';', pText)) and breaks FgC, whose EndsStr is a local (Integer; string) function
/// (E2010). Positive control: good\FgC.pas (a fix that compiles) -- all 3 files are written after ONE gated attempt. The
/// --json arm checks the per-finding `applied` flag of a left-out file. Every call compiles and holds one TT4eDcc slot.
/// Category v210fixgate2.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T4e7.Common;

type
  /// <summary>Retry of the multi-file fix compile gate without the one file that does not compile.</summary>
  [TestFixture]
  [Category('v210fixgate2')]
  TDLV210Fixgate2RetryTest = class
  strict private
    FFx: TT4e7Fx;
    procedure Stage(pGoodC: Boolean);
    function Fix(const pExtra: array of string): TDLProcResult;
    function Swapped(const pUnit: string): Boolean;
  public
    /// <summary>Creates the scratch folder; skips the test when RAD Studio is missing.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>One bad file: FgA and FgB are written, FgC is byte-identical and named with E2010, exit 1 (0 before 2.16).</summary>
    [Test] procedure OneBadFileIsLeftOut;
    /// <summary>--json: the FgC finding reports applied=false, the FgA and FgB findings applied=true.</summary>
    [Test] procedure OneBadFileJsonFlags;
    /// <summary>Positive control: every fix compiles -- all 3 files written after one gated attempt, nothing left out.</summary>
    [Test] procedure AllGoodAppliesAllInOneAttempt;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4e.Dcc;

const
  SUB = 'fg';
  RULE = 'pos-arguments-swapped';
  FIXED_POS = 'Pos('';'', pText)';
  LEFT_OUT = 'LEFT OUT (compile-error)';
  AFTER_BUILD = 'build after the edit -- started';
  FIXES_IN_A_AND_B = 6; // three pos-arguments-swapped findings in FgA and three in FgB

function SameBytes(const pLeft, pRight: TBytes): Boolean;
begin
  Result:= (Length(pLeft) = Length(pRight)) and CompareMem(Pointer(pLeft), Pointer(pRight), Length(pLeft));
end;

procedure TDLV210Fixgate2RetryTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210fixgate2');
  if not TT4eDcc.Available then
    Assert.Pass('SKIP: no rsvars.bat (' + T4E_RSVARS + ')');
end;

procedure TDLV210Fixgate2RetryTest.TearDown;
begin
  FreeAndNil(FFx);
end;

{ The 3-unit program with its index; pGoodC puts the variant of FgC whose fix compiles in place. }
procedure TDLV210Fixgate2RetryTest.Stage(pGoodC: Boolean);
begin
  FFx.CopyFixture('tests\fixtures\v210\fixgate2', SUB);
  var Good: string:= FFx.P(SUB + '\good');
  if pGoodC then
    TFile.Copy(TPath.Combine(Good, 'FgC.pas'), FFx.P(SUB + '\FgC.pas'), True);
  TDirectory.Delete(Good, True);
  Assert.AreEqual(0, FFx.IndexProj(FFx.P(SUB + '\FgDemo.dproj'), FFx.P('fg.sqlite'), ['--library-db', 'none']).Code,
    'index of the project');
end;

function TDLV210Fixgate2RetryTest.Fix(const pExtra: array of string): TDLProcResult;
begin
  var Args: TArray<string>:= ['lint', FFx.P(SUB), '--db', FFx.P('fg.sqlite'), '--library-db', 'none', '--enable', RULE, '--fix',
    '--fix-rule', RULE, '--apply', '--no-backup', '--rsvars', T4E_RSVARS, '--project', FFx.P(SUB + '\FgDemo.dproj')];
  for var Arg: string in pExtra do
    Args:= Args + [Arg];
  Result:= TT4eDcc.GatedRun(TDLPaths.EngineExe, Args, FFx.Work);
end;

function TDLV210Fixgate2RetryTest.Swapped(const pUnit: string): Boolean;
begin
  Result:= TFile.ReadAllText(FFx.P(SUB + '\' + pUnit)).Contains(FIXED_POS);
end;

procedure TDLV210Fixgate2RetryTest.OneBadFileIsLeftOut;
begin
  Stage(False);
  var BeforeC: TBytes:= TFile.ReadAllBytes(FFx.P(SUB + '\FgC.pas'));
  var Run: TDLProcResult:= Fix([]);
  Assert.AreEqual(1, Run.ExitCode, 'the other two files are written, one is left out: ' + Run.Both);
  Assert.IsTrue(Swapped('FgA.pas'), 'FgA.pas is fixed');
  Assert.IsTrue(Swapped('FgB.pas'), 'FgB.pas is fixed');
  Assert.IsTrue(SameBytes(BeforeC, TFile.ReadAllBytes(FFx.P(SUB + '\FgC.pas'))), 'FgC.pas is byte-identical');
  Assert.IsTrue(TRegEx.IsMatch(Run.Both, TRegEx.Escape(LEFT_OUT) + '[^\r\n]*FgC\.pas[^\r\n]*E2010'),
    'the left-out file is named with its compiler error: ' + Run.Both);
  Assert.Contains(Run.Both, 'autofix: applied 6 edit(s) across 2 file(s)');
end;

procedure TDLV210Fixgate2RetryTest.OneBadFileJsonFlags;
begin
  Stage(False);
  var Run: TDLProcResult:= Fix(['--json']);
  Assert.AreEqual(1, Run.ExitCode, Run.Both);
  Assert.AreEqual(FIXES_IN_A_AND_B, TRegEx.Matches(Run.StdOut, '"applied":\s*true').Count, 'six findings of FgA and FgB applied: ' + Run.StdOut);
  Assert.IsTrue(TRegEx.IsMatch(Run.StdOut, 'FgC\.pas"[^}]*"applied":\s*false'), 'the FgC finding is not applied: ' + Run.StdOut);
end;

procedure TDLV210Fixgate2RetryTest.AllGoodAppliesAllInOneAttempt;
begin
  Stage(True);
  var Run: TDLProcResult:= Fix([]);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.IsTrue(Swapped('FgA.pas') and Swapped('FgB.pas') and Swapped('FgC.pas'), 'all three files are fixed');
  Assert.AreEqual(1, TRegEx.Matches(Run.Both, TRegEx.Escape(AFTER_BUILD)).Count, 'one gated attempt: ' + Run.Both);
  Assert.DoesNotContain(Run.Both, LEFT_OUT);
  Assert.Contains(Run.Both, 'autofix: applied 9 edit(s) across 3 file(s)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210Fixgate2RetryTest);

end.
