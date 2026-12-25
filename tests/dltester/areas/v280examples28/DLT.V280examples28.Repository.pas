unit DLT.V280examples28.Repository;

/// <summary>Builds the small field repository that an example page of a repository rule shows as its block "Repository.txt".</summary>

interface

const
  REPOSITORY_BLOCK = 'Repository.txt';

/// <summary>Writes Example.dlrepo and the project file _D-RAG\drag-lint-project.json that names it.</summary>
/// <param name="pFolder">Folder of the example project; the block Repository.txt is in it.</param>
/// <returns>False when the folder has no Repository.txt; nothing is written then.</returns>
/// <exception cref="EArgumentException">A line is not "TABLE: COLUMN=value, COLUMN=value".</exception>
/// <remarks>The repository says that its columns were read from a database, otherwise the schema-* rules stay silent.</remarks>
function BuildExampleRepository(const pFolder: string): Boolean;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  FireDAC.Comp.Client,
  FireDAC.Stan.Param,
  DRagLint.FieldRepo.Schema;

const
  REPOSITORY_FILE = 'Example.dlrepo';

/// <summary>Inserts the row of one line.</summary>
procedure InsertRow(pQuery: TFDQuery; const pLine: string);
begin
  var Colon: Integer:= pLine.IndexOf(': ');
  if Colon < 1 then raise EArgumentException.Create(REPOSITORY_BLOCK + ': no table name in "' + pLine + '"');
  var Pairs: TArray<string>:= pLine.Substring(Colon + 1).Trim.Split([', ']);
  var Columns: TArray<string>:= nil;
  var Marks: TArray<string>:= nil;
  for var Pair: string in Pairs do
  begin
    if Pair.IndexOf('=') < 1 then raise EArgumentException.Create(REPOSITORY_BLOCK + ': no value in "' + Pair + '"');
    Columns:= Columns + [Pair.Substring(0, Pair.IndexOf('='))];
    Marks:= Marks + [':P' + Length(Columns).ToString];
  end;
  pQuery.SQL.Text:= Format('insert into %s (%s) values (%s)', [pLine.Substring(0, Colon), string.Join(', ', Columns), string.Join(', ', Marks)]);  // dl:ok sql-injection-format@efba -- REVIEWED 2026-12-25 EXAMPLES28: table and column names stand in an example page of this repository; the values are parameters
  for var I: Integer:= 0 to High(Pairs) do
    pQuery.ParamByName('P' + (I + 1).ToString).AsString:= Pairs[I].Substring(Pairs[I].IndexOf('=') + 1);
  pQuery.ExecSQL;
end;

function BuildExampleRepository(const pFolder: string): Boolean;
begin
  Result:= TFile.Exists(TPath.Combine(pFolder, REPOSITORY_BLOCK));
  if not Result then Exit;
  var FileName: string:= TPath.Combine(pFolder, REPOSITORY_FILE);
  CreateRepository(FileName);
  var Connection: TFDConnection:= OpenRepository(FileName, False);
  try
    SetRepoMeta(Connection, 'schema_database', 'example.fdb');
    SetRepoMeta(Connection, 'schema_read_at_utc', '2026-01-01T00:00:00Z');
    SetRepoMeta(Connection, 'schema_source', 'ddl');
    var Query: TFDQuery:= TFDQuery.Create(nil);
    try
      Query.Connection:= Connection;
      for var Line: string in TFile.ReadAllLines(TPath.Combine(pFolder, REPOSITORY_BLOCK), TEncoding.ASCII) do
        if Line.Trim <> '' then InsertRow(Query, Line);
    finally
      Query.Free;
    end;
  finally
    Connection.Free;
  end;
  TDirectory.CreateDirectory(TPath.Combine(pFolder, '_D-RAG'));
  TFile.WriteAllText(TPath.Combine(pFolder, '_D-RAG\drag-lint-project.json'), '{ "fieldRepository": "' + REPOSITORY_FILE + '" }', TEncoding.ASCII);
end;

end.
