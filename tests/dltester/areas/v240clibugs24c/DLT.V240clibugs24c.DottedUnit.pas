unit DLT.V240clibugs24c.DottedUnit;

/// <summary>check-ast undeclared-identifier on a dotted unit name: the segments of the unit header and of the uses clause
/// (`Demo`, `Alpha`, `Beta`, `Zork`, `Quux`) are parts of a unit name, never identifiers, so none is reported. The same file
/// carries a real undeclared identifier (`Zzzundeclaredname`) as the positive control: it is still reported, so the check
/// cannot pass with the rule switched off.</summary>
/// <remarks>Spawned engine: `check-ast Demo.Alpha.Beta.pas --db <index of the fixture> --format json`. Category v240clibugs24c.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Fix.Common;

type
  /// <summary>Dotted unit name checks.</summary>
  [TestFixture]
  [Category('v240clibugs24c')]
  TDLV240clibugs24cDottedUnitTest = class
  strict private
    FWork: string;
    FRows: TFixRows;
    function Reports(const pName: string): Boolean;
  public
    /// <summary>Indexes the fixture and runs check-ast once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The real undeclared identifier is reported (positive control).</summary>
    [Test] procedure RealUndeclaredStillReported;
    /// <summary>Unit header segments are not reported.</summary>
    [Test] procedure UnitHeaderSegmentsSilent;
    /// <summary>Uses clause segments are not reported.</summary>
    [Test] procedure UsesSegmentsSilent;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir,
  DLT.FX;

function TDLV240clibugs24cDottedUnitTest.Reports(const pName: string): Boolean;
begin
  Result:= False;
  for var R: TFixRow in FRows.Items do
  begin
    if SameStr(R.Rule, 'undeclared-identifier') and R.Message.Contains('"' + pName + '"') then
    begin
      Exit(True);
    end;
  end;
end;

procedure TDLV240clibugs24cDottedUnitTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v240c-dotted');
  var Db: string:= TPath.Combine(FWork, 'dotted.sqlite');
  TFX.Index(TFX.Fixture('tests\fixtures\v240\clibugs24c'), Db, FWork);
  FRows:= TFix.Rows(TDLEngine.Run(['check-ast', TFX.Fixture('tests\fixtures\v240\clibugs24c\Demo.Alpha.Beta.pas'), '--db', Db,
    '--format', 'json'], FWork).StdOut);
end;

procedure TDLV240clibugs24cDottedUnitTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV240clibugs24cDottedUnitTest.RealUndeclaredStillReported;
begin
  Assert.IsTrue(FRows.Parsed and Reports('Zzzundeclaredname'), FRows.Summary);
end;

procedure TDLV240clibugs24cDottedUnitTest.UnitHeaderSegmentsSilent;
begin
  Assert.IsTrue(FRows.Parsed and Reports('Zzzundeclaredname'), 'positive control: the file was analysed: ' + FRows.Summary);
  Assert.IsFalse(Reports('Demo') or Reports('Alpha') or Reports('Beta'), FRows.Summary);
end;

procedure TDLV240clibugs24cDottedUnitTest.UsesSegmentsSilent;
begin
  Assert.IsTrue(FRows.Parsed and Reports('Zzzundeclaredname'), 'positive control: the file was analysed: ' + FRows.Summary);
  Assert.IsFalse(Reports('Zork') or Reports('Quux') or Reports('Unit1'), FRows.Summary);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240clibugs24cDottedUnitTest);

end.