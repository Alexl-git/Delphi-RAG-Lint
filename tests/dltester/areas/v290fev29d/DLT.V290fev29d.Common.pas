unit DLT.V290fev29d.Common;

/// <summary>What the two fixtures of the area v290fev29d share: a repository of the invented table DEMO_ORDER, the engine calls and
/// a scratch Firebird database of the same table.</summary>
/// <remarks>Everything is written below the work folder of the test.</remarks>

interface

uses
  DLT.Engine;

type
  /// <summary>Base of the fixtures.</summary>
  TDLFev29dBase = class
  strict private
    FDir: string;
    FRepo: string;
  strict protected
    /// <summary>Creates the work folder and the repository.</summary>
    procedure Prepare;
    /// <summary>Drops the work folder.</summary>
    procedure Clean;
    /// <summary>Path of a file in the work folder.</summary>
    function PathOf(const pName: string): string;
    /// <summary>Writes an ASCII file with CRLF into the work folder.</summary>
    /// <returns>Its path.</returns>
    function WriteFile(const pName: string; const pLines: array of string): string;
    /// <summary>`repo ... --repo FILE`.</summary>
    function Engine(const pArgs: TArray<string>): TDLRunResult;
    /// <summary>The same, and the exit code has to be 0.</summary>
    function Ok(const pArgs: TArray<string>): TDLRunResult;
    /// <summary>One value of the repository.</summary>
    function Scalar(const pSql: string): string;
    /// <summary>Id of the change whose line matches; '' = none.</summary>
    function IdOf(const pText, pRest: string): string;
    /// <summary>A --select file with these ids.</summary>
    function SelectFile(const pIds: array of string): string;
    /// <summary>`alter-table --dry-run` against a database that has the table as it was first; '' without Firebird 4.</summary>
    function AlterDryRun: string;
    /// <summary>`repo ddl` of the table.</summary>
    function Ddl: string;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  DUnitX.TestFramework,
  DRagLint.FieldRepo.Schema,
  DLT.FbScratch,
  DLT.WorkDir;

procedure TDLFev29dBase.Prepare;
begin
  FDir := TDLWorkDir.New('v290fev29d');
  FRepo := PathOf('demo.dlrepo');
  Ok(['init']);
  Ok(['refresh-schema', '--apply', '--ddl', WriteFile('demo.sql', ['CREATE TABLE DEMO_ORDER (ORDER_ID BIGINT NOT NULL, QTY INTEGER, ' +
    'PRICE NUMERIC(10,2), CUSTOMER VARCHAR(60), FLAG BOOLEAN, CONSTRAINT PK_DEMO_ORDER PRIMARY KEY (ORDER_ID));'])]);
end;

procedure TDLFev29dBase.Clean;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLFev29dBase.PathOf(const pName: string): string;
begin
  Result := TPath.Combine(FDir, pName);
end;

function TDLFev29dBase.WriteFile(const pName: string; const pLines: array of string): string;
begin
  Result := PathOf(pName);
  TFile.WriteAllText(Result, string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
end;

function TDLFev29dBase.Engine(const pArgs: TArray<string>): TDLRunResult;
begin
  Result := TDLEngine.Run(TArray<string>.Create('repo') + pArgs + TArray<string>.Create('--repo', FRepo), FDir);
end;

function TDLFev29dBase.Ok(const pArgs: TArray<string>): TDLRunResult;
begin
  Result := Engine(pArgs);
  Assert.AreEqual<Integer>(0, Result.ExitCode, string.Join(' ', pArgs) + #10 + Result.Both);
end;

function TDLFev29dBase.Scalar(const pSql: string): string;
var
  VConn: TFDConnection;
begin
  VConn := OpenRepository(FRepo, True);
  try
    Result := VConn.ExecSQLScalar('SELECT COALESCE((' + pSql + '), '''')');
  finally
    VConn.Free;
  end;
end;

function TDLFev29dBase.IdOf(const pText, pRest: string): string;
var
  VMatch: TMatch;
begin
  VMatch := TRegEx.Match(pText, '(?m)^\[(\d+)\] ' + pRest);
  Result := if VMatch.Success then VMatch.Groups[1].Value else '';
end;

function TDLFev29dBase.SelectFile(const pIds: array of string): string;
begin
  Result := WriteFile('select.txt', pIds);
end;

function TDLFev29dBase.AlterDryRun: string;
var
  VEmbed, VConnection, VSaved: string;
begin
  VEmbed := TDLFbScratch.Embed(PathOf('fb'));
  if VEmbed = '' then
    Exit('');
  VConnection := TDLFbScratch.CreateDb(VEmbed, PathOf('demo.fdb'), 'tests\fixtures\fieldrepo\addcolumn\demo_order.sql');
  VSaved := TDLFbScratch.UseEmbed(VEmbed);
  try
    Result := Ok(['alter-table', '--table', 'DEMO_ORDER', '--direction', 'repo-to-db', '--connection', VConnection, '--dry-run']).StdOut;
  finally
    TDLFbScratch.RestoreEnv(VSaved);
  end;
end;

function TDLFev29dBase.Ddl: string;
begin
  Ok(['ddl', '--output', PathOf('ddl')]);
  Result := TFile.ReadAllText(PathOf('ddl\ddl-1-tables.sql'));
end;

end.
