unit DLT.V170bReports.CompileCount;

/// <summary>1.70 lane REPORTS: one compile error is counted once. COMPILE-COUNT: `compile-check` on a program whose
/// used unit has one undeclared identifier reported "2 errors" -- the E2003 and dcc's consequential
/// F2063 "Could not compile used unit" -- so the IDE's Compile &amp; Diagnose said "2 error(s)". Row (c): every
/// `compile-check --db` APPENDED its findings to compiler_findings, so `query hints` listed the same E2003 once per
/// compile.</summary>
/// <remarks>Fixture: Fo.dpr names FoUnit.pas (in-clause); FoUnit.P assigns an undeclared identifier. The real dcc
/// runs (RAD Studio), as in t4fS10's compile-check twin. Engine calls are in-process (TDLEngine.Run).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>COMPILE-COUNT and row (c).</summary>
  [TestFixture]
  [Category('v170breports')]
  TDLV170bCompileCountTest = class
  strict private
    FWork: string;
    FDpr: string;
  public
    /// <summary>Writes the fixture.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>compile-check --format json: exactly one Error finding, the E2003; the F2063 cascade on the
    /// program is not a second error. Exit 1 (an error is still an error).</summary>
    [Test] procedure OneErrorCountedOnce;
    /// <summary>Text format: the summary line says "1 errors".</summary>
    [Test] procedure TextSummaryCountsOne;
    /// <summary>Three `compile-check --db` runs, then `query hints`: the E2003 is listed once ("1 finding(s)").</summary>
    [Test] procedure QueryHintsNoRepeat;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir;

const
  ERROR_SEVERITY = '"severity":"Error"';
  COMPILES = 3;

function CountOf(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, TRegEx.Escape(pPattern)).Count;
end;

procedure TDLV170bCompileCountTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v170b-compilecount');
  FDpr:= TPath.Combine(FWork, 'Fo.dpr');
  TDLWorkDir.WriteAsciiCrlf(FDpr, '''
      program Fo;

      {$APPTYPE CONSOLE}

      uses
        FoUnit in 'FoUnit.pas';

      begin
      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'FoUnit.pas'), '''
      unit FoUnit;

      interface

      procedure P;

      implementation

      procedure P;
      begin
        UndeclaredOne:= 1;
      end;

      end.
      ''');
end;

procedure TDLV170bCompileCountTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV170bCompileCountTest.OneErrorCountedOnce;
begin
  var R:= TDLEngine.Run(['compile-check', FDpr, '--format', 'json'], FWork);
  Assert.AreEqual(1, R.ExitCode, 'an error run exits 1: ' + R.Both);
  Assert.IsTrue(R.StdOut.Contains('"code":"E2003"'), 'positive control, the real error: ' + R.Both);
  Assert.AreEqual(1, CountOf(R.StdOut, ERROR_SEVERITY), 'one error, not the F2063 cascade too: ' + R.Both);
  Assert.IsFalse(R.StdOut.Contains('F2063'), R.Both);
end;

procedure TDLV170bCompileCountTest.TextSummaryCountsOne;
begin
  var R:= TDLEngine.Run(['compile-check', FDpr], FWork);
  Assert.IsTrue(R.StdOut.Contains('Findings: 1 errors,'), R.Both);
end;

procedure TDLV170bCompileCountTest.QueryHintsNoRepeat;
var
  I: Integer;
begin
  var Db:= TPath.Combine(FWork, 'hints.sqlite');
  TDLEngine.Run(['index', FWork, '--db', Db, '--library-db', 'none', '--quiet'], FWork);
  for I:= 1 to COMPILES do
    TDLEngine.Run(['compile-check', FDpr, '--db', Db, '--format', 'json'], FWork);
  var R:= TDLEngine.Run(['query', 'hints', '--db', Db], FWork);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.AreEqual(1, CountOf(R.StdOut, 'E2003'), 'the same E2003 once, not once per compile: ' + R.Both);
  Assert.IsTrue(R.StdOut.Contains('1 finding(s)'), R.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170bCompileCountTest);

end.
