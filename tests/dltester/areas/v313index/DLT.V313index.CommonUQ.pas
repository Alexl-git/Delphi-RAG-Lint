unit DLT.V313index.CommonUQ;

/// <summary>Base of the fixtures of lane INDEX313UQ: a scratch folder, an index in it, and the engine.</summary>
/// <remarks>Every file is written by the test. No library is opened. Not thread-safe.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.Json;

type
  /// <summary>Writes sources, indexes them into idx.sqlite, asks the engine.</summary>
  TIndexUQTest = class
  strict private
    FDir: string;
    FHome: string;
  strict protected
    /// <summary>A path in the scratch folder.</summary>
    /// <param name="pName">Relative.</param>
    /// <returns>The full path.</returns>
    function Path(const pName: string): string;
    /// <summary>Writes an ASCII file.</summary>
    /// <param name="pName">Relative path; its folder is made.</param>
    /// <param name="pText">The text; | stands for a new line.</param>
    procedure Write(const pName, pText: string);
    /// <summary>Runs the engine in the scratch folder.</summary>
    /// <param name="pArgs">The arguments.</param>
    /// <returns>Exit code and both outputs.</returns>
    function Run(const pArgs: array of string): TDLRunResult;
    /// <summary>index of a folder or a project file into idx.sqlite; must end with 0.</summary>
    /// <param name="pWhat">'' = the whole scratch folder, else a project file below it.</param>
    /// <returns>Both outputs.</returns>
    function Index(const pWhat: string = ''): string;
    /// <summary>One query on idx.sqlite.</summary>
    /// <param name="pQuery">The SELECT.</param>
    /// <returns>The rows.</returns>
    function Sql(const pQuery: string): TDLSqlResult;
    /// <summary>The first column of every row, joined by a comma.</summary>
    /// <param name="pQuery">A SELECT whose first column is named v.</param>
    /// <returns>'' without a row.</returns>
    function Values(const pQuery: string): string;
  public
    /// <summary>Makes the folder.</summary>
    [Setup] procedure Setup; virtual;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Paths,
  DLT.Temp;

function TIndexUQTest.Path(const pName: string): string;
begin
  Result:= TPath.Combine(FDir, pName);
end;

procedure TIndexUQTest.Write(const pName, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFilePath(Path(pName)));
  TFile.WriteAllText(Path(pName), pText.Replace('|', #13#10) + #13#10, TEncoding.ASCII);
end;

function TIndexUQTest.Run(const pArgs: array of string): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, FDir);
end;

function TIndexUQTest.Index(const pWhat: string): string;
begin
  var Answer: TDLRunResult:= if pWhat = '' then Run(['index', Path('src'), '--db', Path('idx.sqlite'), '--library-db', 'none'])
    else Run(['index', '--project', Path('src\' + pWhat), '--db', Path('idx.sqlite'), '--library-db', 'none']);
  Result:= Answer.StdOut + Answer.StdErr;
  Assert.AreEqual(0, Answer.ExitCode, Result);
end;

function TIndexUQTest.Sql(const pQuery: string): TDLSqlResult;
begin
  var Answer: TDLRunResult:= Run(['sql', '--db', Path('idx.sqlite'), '--json', '--limit', '500', '--query', pQuery]);
  Assert.AreEqual(0, Answer.ExitCode, Answer.StdOut + Answer.StdErr);
  Result:= TDLJson.Sql(Answer.StdOut.Substring(Answer.StdOut.IndexOf('{')));
end;

function TIndexUQTest.Values(const pQuery: string): string;
begin
  var Rows: TDLSqlResult:= Sql(pQuery);
  var Cells: TArray<string>:= nil;
  for var I: Integer:= 0 to Rows.RowCount - 1 do
    Cells:= Cells + [Rows.Cell(I, 'v')];
  Result:= string.Join(',', Cells);
end;

procedure TIndexUQTest.Setup;
begin
  FDir:= TDLTemp.NewTestDir('v313index', ClassName);
  FHome:= TDLEngine.EngineHome;
  TDLEngine.SetEngineHome(TDLPaths.EngineExe);
end;

procedure TIndexUQTest.TearDown;
begin
  TDLEngine.SetEngineHome(FHome);
  if TDirectory.Exists(FDir) then TDirectory.Delete(FDir, True);
end;

end.
