unit DLT.T2c1.ChartFileName;

/// <summary>The files of a chart are named after its target; a name that would not fit into a Windows path is shortened (2.7).</summary>
/// <remarks>3 tests of DRagLint.Charts.Dot.FittingBaseName, in process. Category t2c1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>File base names of charts against the path limit of dot.exe.</summary>
  [TestFixture]
  [Category('t2c1')]
  TDLT2cChartFileNameTest = class
  public
    /// <summary>Control: a name that fits is not touched, so the usual file names stay as they are.</summary>
    [Test] procedure NameThatFitsStays;
    /// <summary>A name that does not fit is cut, every file of the chart fits, and two long names do not become one.</summary>
    [Test] procedure LongNameIsCutAndStaysDistinct;
    /// <summary>When the folder alone leaves no room the name stays, and the message about the path length is given as before.</summary>
    [Test] procedure FolderWithoutRoomIsNotHidden;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DRagLint.Charts.Dot;

const
  LONGEST_SUFFIX = '.try.plain';
  FOLDER_CHARS = 200;
  NAME_CHARS = 80;

function Folder(pChars: Integer): string;
begin
  Result:= 'C:\';
  Result:= Result + StringOfChar('d', pChars - Length(Result));
end;

procedure TDLT2cChartFileNameTest.NameThatFitsStays;
begin
  Assert.AreEqual('boundary_TFoo_Bar', FittingBaseName('C:\out', 'boundary_TFoo_Bar'));
end;

procedure TDLT2cChartFileNameTest.LongNameIsCutAndStaysDistinct;
begin
  var Dir: string:= Folder(FOLDER_CHARS);
  var Long: string:= StringOfChar('n', NAME_CHARS);
  var A: string:= FittingBaseName(Dir, Long + 'A');
  Assert.IsTrue(Length(TPath.Combine(Dir, A + LONGEST_SUFFIX)) <= DOT_MAX_PATH, 'the longest file fits, got ' + A);
  Assert.IsTrue(A.StartsWith('nnn'), 'the start of the name stays, got ' + A);
  Assert.AreNotEqual(A, FittingBaseName(Dir, Long + 'B'), 'names that differ at the end only');
  Assert.AreEqual(A, FittingBaseName(Dir, Long + 'A'), 'the same name each time');
end;

procedure TDLT2cChartFileNameTest.FolderWithoutRoomIsNotHidden;
begin
  Assert.AreEqual('boundary_TFoo_Bar', FittingBaseName(Folder(DOT_MAX_PATH - Length(LONGEST_SUFFIX)), 'boundary_TFoo_Bar'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2cChartFileNameTest);

end.
