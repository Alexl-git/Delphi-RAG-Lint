unit DLT.V290int29.AsciiFiles;

/// <summary>A generated source file is 7-bit ASCII; with another character it is UTF-8 with a byte order mark (2.10; a "?" before), and that is said.</summary>
/// <remarks>Category v290int29.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>WriteGeneratedSource, through the verb repo gen-memtable.</summary>
  [TestFixture]
  [Category('v290int29')]
  TDLAsciiFilesTest = class
  public
    /// <summary>A field name with a character above 127 is written as it is, in UTF-8 with a byte order mark; stderr names the file, the
    /// number of lines and the first line. Control: without one the file is ASCII and stderr is silent.</summary>
    [Test] procedure WideCharacterIsKept;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  LIMIT_MS = 60000;
  SHARP_S = #$00DF;
  BOM_START = $EF;

procedure TDLAsciiFilesTest.WideCharacterIsKept;
const
  NOTICE = 'above 127';
begin
  var Dir: string:= TDLWorkDir.New('v290int29a');
  for var Street: string in ['Weg', 'Stra' + SHARP_S + 'e'] do
  begin
    var Plain: Boolean:= Street = 'Weg';
    TFile.WriteAllText(TPath.Combine(Dir, 'in.csv'), 'FieldName,FieldType,Size,FieldKind' + sLineBreak +
      Street + ',String,20,Data' + sLineBreak, TEncoding.UTF8);
    var Target: string:= TPath.Combine(Dir, 'out.txt');
    var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['repo', 'gen-memtable', '--in', TPath.Combine(Dir, 'in.csv'), '--output', Target], Dir, LIMIT_MS);
    Assert.AreEqual(0, R.ExitCode, R.Both);
    Assert.IsTrue(TFile.Exists(Target), 'premise: the file is written; ' + R.Both);
    Assert.Contains(TFile.ReadAllText(Target, TEncoding.UTF8), Street);
    Assert.AreEqual(Plain, TFile.ReadAllBytes(Target)[0] < BOM_START, 'the byte order mark');
    Assert.AreEqual(not Plain, R.StdErr.Contains(NOTICE) and R.StdErr.Contains('out.txt'), R.Both);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLAsciiFilesTest);

end.
