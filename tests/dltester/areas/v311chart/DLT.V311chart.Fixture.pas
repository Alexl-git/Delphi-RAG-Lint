unit DLT.V311chart.Fixture;

/// <summary>The small programs of tests\charts\fixtures\v311chart, indexed, and the questions asked about them.</summary>

interface

type
  /// <summary>A private copy of the programs with their indexes.</summary>
  TTripFx = record
  strict private
    procedure Index(const pArgs: TArray<string>; const pDb: string);
  public
    /// <summary>The folder of the copy; Drop deletes it.</summary>
    Work: string;
    /// <summary>Copies the programs without indexing them.</summary>
    /// <param name="pTag">Names the work folder.</param>
    /// <returns>The copy. The caller calls Drop.</returns>
    class function Bare(const pTag: string): TTripFx; static;
    /// <summary>Copies the programs and indexes them: one.sqlite, sql.sqlite, client.sqlite, server.sqlite.</summary>
    /// <param name="pTag">Names the work folder.</param>
    /// <returns>The copy. The caller calls Drop.</returns>
    class function Make(const pTag: string): TTripFx; static;
    /// <summary>Deletes the copy.</summary>
    procedure Drop;
    /// <summary>The path of a file of the copy.</summary>
    /// <param name="pName">Relative to Work.</param>
    /// <returns>The full path.</returns>
    function At(const pName: string): string;
    /// <summary>Asks `round-trip` about the program that talks to the database itself, with its one index.</summary>
    /// <param name="pTarget">The control.</param>
    /// <param name="pMore">Further arguments.</param>
    /// <returns>The text of the answer.</returns>
    function One(const pTarget: string; const pMore: TArray<string> = nil): string;
    /// <summary>Asks `round-trip` about the client, with the three indexes.</summary>
    /// <param name="pTarget">The control.</param>
    /// <param name="pMore">Further arguments.</param>
    /// <returns>The text of the answer.</returns>
    function Three(const pTarget: string; const pMore: TArray<string> = nil): string;
    /// <summary>Indexes the client, the server and the scripts of fixtures\v311chart\branch.</summary>
    procedure IndexBranch;
    /// <summary>Asks `round-trip` about the client of the program with conditional steps.</summary>
    /// <param name="pTarget">The control.</param>
    /// <param name="pMore">Further arguments.</param>
    /// <returns>The text of the answer.</returns>
    function Branch(const pTarget: string; const pMore: TArray<string> = nil): string;
    /// <summary>Runs the engine and checks its exit code.</summary>
    /// <param name="pArgs">The arguments.</param>
    /// <param name="pExit">The expected exit code.</param>
    /// <returns>Both output streams.</returns>
    function Run(const pArgs: TArray<string>; pExit: Integer = 0): string;
    /// <summary>The text of the newest file of that name below out\.</summary>
    /// <param name="pName">The file name.</param>
    /// <returns>Its content.</returns>
    function FileOf(const pName: string): string;
  end;

/// <summary>The step of an answer that starts with a text: its line and the lines that belong to it.</summary>
/// <param name="pAnswer">The answer.</param>
/// <param name="pStart">What follows the step number.</param>
/// <returns>The lines, or '' when there is no such step.</returns>
function StepOf(const pAnswer, pStart: string): string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

function StepOf(const pAnswer, pStart: string): string;
begin
  var M: TMatch:= TRegEx.Match(pAnswer.Replace(#13, ''), '(?m)^\[\d+\] (?:[A-Z]+ )?' + TRegEx.Escape(pStart) + '[^\n]*(?:\n       [^\n]*)*');
  Result:= if M.Success then M.Value else '';
end;

procedure TTripFx.Index(const pArgs: TArray<string>; const pDb: string);
begin
  Run(['index'] + pArgs + ['--db', At(pDb)]);
end;

class function TTripFx.Bare(const pTag: string): TTripFx;
begin
  Result.Work:= TDLWorkDir.New(pTag);
  TDirectory.Copy(TDLPaths.Repo('tests\charts\fixtures\v311chart'), Result.Work);
end;

class function TTripFx.Make(const pTag: string): TTripFx;
begin
  Result:= Bare(pTag);
  Result.Index(['--project', Result.At('one\OrderBook.dpr')], 'one.sqlite');
  Result.Index([Result.At('one\sql\schema.sql')], 'sql.sqlite');
  Result.Index(['--project', Result.At('cs\client\OrderClient.dpr')], 'client.sqlite');
  Result.Index(['--project', Result.At('cs\server\OrderServer.dpr')], 'server.sqlite');
end;

procedure TTripFx.IndexBranch;
begin
  Index(['--project', At('branch\client\StockClient.dpr')], 'bclient.sqlite');
  Index(['--project', At('branch\server\StockServer.dpr')], 'bserver.sqlite');
  Index([At('branch\sql\schema.sql')], 'bsql.sqlite');
end;

function TTripFx.Branch(const pTarget: string; const pMore: TArray<string>): string;
begin
  Result:= Run(['ask', 'round-trip', '--target', pTarget, '--db', At('bclient.sqlite'), '--server-db', At('bserver.sqlite'), '--sql-db', At('bsql.sqlite'),
    '--plain', '--out-root', At('out')] + pMore);
end;

procedure TTripFx.Drop;
begin
  TDLWorkDir.Drop(Work);
end;

function TTripFx.At(const pName: string): string;
begin
  Result:= TPath.Combine(Work, pName);
end;

function TTripFx.Run(const pArgs: TArray<string>; pExit: Integer): string;
begin
  var Answer: TDLRunResult:= TDLEngine.Run(pArgs, Work);
  Assert.AreEqual(pExit, Answer.ExitCode, Answer.Both);
  Result:= Answer.Both;
end;

function TTripFx.One(const pTarget: string; const pMore: TArray<string>): string;
begin
  Result:= Run(['ask', 'round-trip', '--target', pTarget, '--db', At('one.sqlite'), '--plain', '--out-root', At('out')] + pMore);
end;

function TTripFx.Three(const pTarget: string; const pMore: TArray<string>): string;
begin
  Result:= Run(['ask', 'round-trip', '--target', pTarget, '--db', At('client.sqlite'), '--server-db', At('server.sqlite'), '--sql-db', At('sql.sqlite'),
    '--plain', '--out-root', At('out')] + pMore);
end;

function TTripFx.FileOf(const pName: string): string;
begin
  var Found: TArray<string>:= TDirectory.GetFiles(At('out'), pName, TSearchOption.soAllDirectories);
  Assert.IsTrue(Length(Found) > 0, 'no ' + pName);
  var Newest: string:= Found[0];
  for var F: string in Found do
    if TFile.GetLastWriteTimeUtc(F) > TFile.GetLastWriteTimeUtc(Newest) then
      Newest:= F;
  Result:= TFile.ReadAllText(Newest, TEncoding.UTF8);
end;

end.