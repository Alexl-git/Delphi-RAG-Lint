unit DLT.Pipemod.ExportWhole;

/// <summary>The CLI verb export of a data module leaves only whole tables in its folder.</summary>
/// <remarks>RunCli with the fake driver in this process; its switches fail_row_at, crash_row_at and fail_end_read break a read. The table ALLTYPES
/// has 50 rows, NOKEY is read to its end in every test. Category pipemod.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>What is in the export folder after a read that failed.</summary>
  [TestFixture]
  [Category('pipemod')]
  TDLPipemodExportWhole = class
  strict private
    FWork: string;
    FErr: string;
    function ExportAll(const pFaults, pOut: string): Integer;
    class function FilesIn(const pOut: string): string; static;
  public
    /// <summary>A fresh folder for each test.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Without a fault: both files and export.json, exit code 0.</summary>
    [Test]
    procedure WholeTablesStay;
    /// <summary>A module error in the first row, in a later one, or when the read is closed: exit code 2, no CSV of that table, the other table is there.</summary>
    [Test]
    [TestCase('FirstRow', '{"fail_row_at":1}')]
    [TestCase('LaterRow', '{"fail_row_at":30}')]
    [TestCase('AtTheEnd', '{"fail_end_read":true}')]
    procedure RefusedTableLeavesNoFile(const pFaults: string);
    /// <summary>An error that is not a module error ends the export: the half file is gone, and the error text is still that of the driver.</summary>
    [Test]
    procedure AnyOtherErrorLeavesNoFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  DRagLint.PipeMod.ModuleMain,
  PipeMod.FakeDriver,
  DLT.Temp;

const
  BROKEN = 'ALLTYPES';
  WHOLE = 'NOKEY';
  WHOLE_ONLY = 'NOKEY.csv export.json';
  EXIT_FAILED = 2;

procedure TDLPipemodExportWhole.Setup;
begin
  FWork:= TDLTemp.NewTestDir('pipemod', 'exportwhole');
end;

function TDLPipemodExportWhole.ExportAll(const pFaults, pOut: string): Integer;
begin
  var Conn:= TPath.Combine(FWork, 'conn.json');
  TFile.WriteAllText(Conn, '{}', TEncoding.ASCII);
  var Errors:= TStringList.Create;
  try
    Result:= RunCli(FakeDriverFactory(pFaults), ['export', '--conn-file', Conn, '--table', BROKEN, '--table', WHOLE, '--out', pOut, '--batch-rows', '7'],
      procedure(const pLine: string)
      begin
      end,
      procedure(const pLine: string)
      begin
        Errors.Add(pLine);
      end);
    FErr:= Errors.Text;
  finally
    Errors.Free;
  end;
end;

class function TDLPipemodExportWhole.FilesIn(const pOut: string): string;
begin
  var Names:= TList<string>.Create;
  try
    for var Path in TDirectory.GetFiles(pOut) do
      Names.Add(TPath.GetFileName(Path));
    Names.Sort;
    Result:= string.Join(' ', Names.ToArray);
  finally
    Names.Free;
  end;
end;

procedure TDLPipemodExportWhole.WholeTablesStay;
begin
  var Dir:= TPath.Combine(FWork, 'out');
  Assert.AreEqual(0, ExportAll('{}', Dir), FErr);
  Assert.AreEqual(BROKEN + '.csv ' + WHOLE_ONLY, FilesIn(Dir));
end;

procedure TDLPipemodExportWhole.RefusedTableLeavesNoFile(const pFaults: string);
begin
  var Dir:= TPath.Combine(FWork, 'out');
  Assert.AreEqual(EXIT_FAILED, ExportAll(pFaults, Dir), FErr);
  Assert.Contains(FErr, 'REFUSED E_ROW fake ' + BROKEN);
  Assert.AreEqual(WHOLE_ONLY, FilesIn(Dir));
end;

procedure TDLPipemodExportWhole.AnyOtherErrorLeavesNoFile;
begin
  var Dir:= TPath.Combine(FWork, 'out');
  Assert.AreEqual(EXIT_FAILED, ExportAll('{"crash_row_at":30}', Dir));
  Assert.Contains(FErr, 'crash_row_at');
  Assert.AreEqual('', FilesIn(Dir));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLPipemodExportWhole);

end.
