unit DLT.T2e1.FileIncludesNoReader;

/// <summary>The file_includes table has exactly one engine reader (GetIncludeSites): ISymbolStore and TSQLiteSymbolStore declare no GetFileIncludes, the table is still created and written, Schema.pas names the right reader, and an index run still fills it.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (6 Checks -> 6 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_file_includes_no_reader.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e1')]
  TDLT2eFileIncludesNoReaderTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>R1: ISymbolStore declares no GetFileIncludes.</summary>
    [Test] procedure R1InterfaceNoGetFileIncludes;
    /// <summary>R2: TSQLiteSymbolStore has no GetFileIncludes.</summary>
    [Test] procedure R2StoreNoGetFileIncludes;
    /// <summary>K1: the file_includes table is still created.</summary>
    [Test] procedure K1TableStillCreated;
    /// <summary>K2: file_includes is still written.</summary>
    [Test] procedure K2TableStillWritten;
    /// <summary>K3: Schema.pas names GetIncludeSites as the reader, not 'no engine reader'.</summary>
    [Test] procedure K3SchemaNamesGetIncludeSites;
    /// <summary>K4: an index run still fills file_includes.</summary>
    [Test] procedure K4IndexFillsTable;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

procedure TDLT2eFileIncludesNoReaderTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('fileinc');
  var Intf: string:= TFile.ReadAllText(TDLPaths.Repo('src\core\DRagLint.Core.Interfaces.pas'));
  var Store: string:= TFile.ReadAllText(TDLPaths.Repo('src\storage\DRagLint.Storage.SQLite.pas'));
  var Schema: string:= TFile.ReadAllText(TDLPaths.Repo('src\storage\DRagLint.Storage.Schema.pas'));
  FO.Rec('R1InterfaceNoGetFileIncludes', not TRegEx.IsMatch(Intf, '(?m)^\s*function\s+GetFileIncludes\b'), 'interface declares GetFileIncludes');
  FO.Rec('R2StoreNoGetFileIncludes', not TRegEx.IsMatch(Store, '(?m)^\s*function\s+(TSQLiteSymbolStore\.)?GetFileIncludes\b'), 'store has GetFileIncludes');
  FO.Rec('K1TableStillCreated', Store.Contains('CREATE TABLE IF NOT EXISTS file_includes'), 'no CREATE TABLE');
  FO.Rec('K2TableStillWritten', Store.Contains('INSERT INTO file_includes('), 'no INSERT');
  FO.Rec('K3SchemaNamesGetIncludeSites', Schema.Contains('file_includes is read by ISymbolStore.GetIncludeSites') and not Schema.Contains('file_includes has no engine reader'), 'Schema.pas comment');
  var Db: string:= TPath.Combine(FWork, 'ff.sqlite');
  TT2e.Idx(TDLPaths.Repo('tests\fixtures\file-facts-149\facts'), Db);
  var N: TDLSqlResult:= TT2e.Sql(Db, 'SELECT count(*) FROM file_includes');
  FO.Rec('K4IndexFillsTable', N.Parsed and (N.RowCount = 1) and (StrToIntDef(N.Rows[0][0], -1) > 0), 'parsed=' + BoolToStr(N.Parsed, True));
end;

procedure TDLT2eFileIncludesNoReaderTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2eFileIncludesNoReaderTest.R1InterfaceNoGetFileIncludes;
begin
  FO.Expect('R1InterfaceNoGetFileIncludes');
end;

procedure TDLT2eFileIncludesNoReaderTest.R2StoreNoGetFileIncludes;
begin
  FO.Expect('R2StoreNoGetFileIncludes');
end;

procedure TDLT2eFileIncludesNoReaderTest.K1TableStillCreated;
begin
  FO.Expect('K1TableStillCreated');
end;

procedure TDLT2eFileIncludesNoReaderTest.K2TableStillWritten;
begin
  FO.Expect('K2TableStillWritten');
end;

procedure TDLT2eFileIncludesNoReaderTest.K3SchemaNamesGetIncludeSites;
begin
  FO.Expect('K3SchemaNamesGetIncludeSites');
end;

procedure TDLT2eFileIncludesNoReaderTest.K4IndexFillsTable;
begin
  FO.Expect('K4IndexFillsTable');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2eFileIncludesNoReaderTest);

end.
