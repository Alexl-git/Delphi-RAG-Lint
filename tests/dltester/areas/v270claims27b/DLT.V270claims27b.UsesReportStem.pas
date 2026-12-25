unit DLT.V270claims27b.UsesReportStem;

/// <summary>uses-report: the name of a file is found behind any number of trailing slashes (2.7 CLAIMS27-B).</summary>
/// <remarks>The loop that strips them left after its first pass, so only one slash went. Found by our own rule
/// loop-executes-at-most-once.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>UsesReportStem, called directly.</summary>
  [TestFixture]
  [Category('v270claims27b')]
  TUsesReportStemTest = class
  public
    /// <summary>The stem of a path.</summary>
    /// <param name="pPath">The path.</param>
    /// <param name="pStem">The stem it must give.</param>
    [Test]
    [TestCase('file', 'C:\Src\MyUnit.pas,myunit')]
    [TestCase('dotted unit', 'C:\Src\My.Unit.pas,my.unit')]
    [TestCase('one slash', 'C:\Src\Folder\,folder')]
    [TestCase('several slashes', 'C:\Src\Folder\\/,folder')]
    [TestCase('slashes only', '\\,')]
    procedure Stem(const pPath, pStem: string);
  end;

implementation

uses
  DRagLint.CLI.UsesReport;

procedure TUsesReportStemTest.Stem(const pPath, pStem: string);
begin
  Assert.AreEqual(pStem, UsesReportStem(pPath));
end;

initialization
  TDUnitX.RegisterTestFixture(TUsesReportStemTest);

end.
