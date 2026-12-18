unit DLT.V170bReports.HintsReplace;

/// <summary>1.70 lane HINTS: `query hints` shows what the last build said. Row 1: `compile-check --db` never cleared
/// the compiler rows stored before it, so an E2003 stayed listed after the unit was fixed and compiled clean.
/// Row 2: `import-log` of the same build log twice stored every message twice.</summary>
/// <remarks>Fixture: Fh.dpr names FhWarn.pas (a hint, H2164) and FhUnit.pas (an E2003). The real dcc runs
/// (RAD Studio), as in the COMPILE-COUNT fixture. Engine calls go through TDLEngine.Run.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>compile-check replaces the stored findings of the units it compiled; import-log is idempotent.</summary>
  [TestFixture]
  [Category('v170breports')]
  TDLV170bHintsReplaceTest = class
  strict private
    FWork: string;
    FDpr: string;
    FUnit: string;
    procedure WriteFixture(pBroken: Boolean);
  public
    /// <summary>Creates the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>compile-check --db with FhUnit broken stores its E2003 (positive control); FhUnit fixed and
    /// compiled again, `query hints` no longer lists the E2003 while FhWarn's H2164 (a unit the second Make
    /// did not have to recompile) is kept.</summary>
    [Test] procedure FixedErrorLeavesHints;
    /// <summary>import-log of one log twice: `query hints` lists its E2003 once, and the second run says it
    /// imported 0.</summary>
    [Test] procedure ImportLogTwiceNoRepeat;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir;

const
  UNIT_BROKEN = '''
      unit FhUnit;

      interface

      procedure P;

      implementation

      procedure P;
      begin
        UndeclaredOne:= 1;
      end;

      end.
      ''';
  UNIT_FIXED = '''
      unit FhUnit;

      interface

      procedure P;

      implementation

      procedure P;
      begin
      end;

      end.
      ''';

function CountOf(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, TRegEx.Escape(pPattern)).Count;
end;

procedure TDLV170bHintsReplaceTest.WriteFixture(pBroken: Boolean);
begin
  TDLWorkDir.WriteAsciiCrlf(FUnit, if pBroken then UNIT_BROKEN else UNIT_FIXED);
end;

procedure TDLV170bHintsReplaceTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v170b-hintsreplace');
  FDpr:= TPath.Combine(FWork, 'Fh.dpr');
  FUnit:= TPath.Combine(FWork, 'FhUnit.pas');
  TDLWorkDir.WriteAsciiCrlf(FDpr, '''
      program Fh;

      {$APPTYPE CONSOLE}

      uses
        FhWarn in 'FhWarn.pas',
        FhUnit in 'FhUnit.pas';

      begin
      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'FhWarn.pas'), '''
      unit FhWarn;

      interface

      procedure Q;

      implementation

      procedure Q;
      var
        NeverUsed: Integer;
      begin
      end;

      end.
      ''');
end;

procedure TDLV170bHintsReplaceTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV170bHintsReplaceTest.FixedErrorLeavesHints;
begin
  var Db:= TPath.Combine(FWork, 'replace.sqlite');
  WriteFixture({pBroken=}True);
  TDLEngine.Run(['index', FWork, '--db', Db, '--library-db', 'none', '--quiet'], FWork);
  var C1:= TDLEngine.Run(['compile-check', FDpr, '--db', Db, '--format', 'json'], FWork);
  var Before:= TDLEngine.Run(['query', 'hints', '--db', Db], FWork);
  Assert.AreEqual(1, CountOf(Before.StdOut, 'E2003'), 'positive control, the broken unit is stored: ' + C1.Both + Before.Both);
  Assert.AreEqual(1, CountOf(Before.StdOut, 'H2164'), 'positive control, the hint is stored: ' + C1.Both + Before.Both);

  WriteFixture({pBroken=}False);
  var C2:= TDLEngine.Run(['compile-check', FDpr, '--db', Db, '--format', 'json'], FWork);
  Assert.AreEqual(0, C2.ExitCode, 'the fixed project compiles clean: ' + C2.Both);
  var After:= TDLEngine.Run(['query', 'hints', '--db', Db], FWork);
  Assert.AreEqual(0, After.ExitCode, After.Both);
  Assert.AreEqual(0, CountOf(After.StdOut, 'E2003'), 'the fixed error is gone: ' + C2.Both + After.Both);
  Assert.AreEqual(1, CountOf(After.StdOut, 'H2164'), 'the hint of the unit not recompiled is kept: ' + C2.Both + After.Both);
end;

procedure TDLV170bHintsReplaceTest.ImportLogTwiceNoRepeat;
begin
  var Db:= TPath.Combine(FWork, 'import.sqlite');
  var Log:= TPath.Combine(FWork, 'build.log');
  TDLWorkDir.WriteAsciiCrlf(Log, 'FhUnit.pas(11): error E2003: Undeclared identifier: ''UndeclaredOne'' [Fh.dproj]');
  TDLEngine.Run(['index', FWork, '--db', Db, '--library-db', 'none', '--quiet'], FWork);
  var I1:= TDLEngine.Run(['import-log', Log, '--db', Db], FWork);
  Assert.IsTrue(I1.StdOut.Contains('Imported 1 compiler finding'), 'positive control, first import: ' + I1.Both);
  var I2:= TDLEngine.Run(['import-log', Log, '--db', Db], FWork);
  Assert.IsTrue(I2.StdOut.Contains('Imported 0 compiler finding'), 'second import adds nothing: ' + I2.Both);
  var R:= TDLEngine.Run(['query', 'hints', '--db', Db], FWork);
  Assert.AreEqual(1, CountOf(R.StdOut, 'E2003'), 'the E2003 once, not once per import: ' + I2.Both + R.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170bHintsReplaceTest);

end.
