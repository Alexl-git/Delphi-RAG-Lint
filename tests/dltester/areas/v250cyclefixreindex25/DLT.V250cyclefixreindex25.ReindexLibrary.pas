unit DLT.V250cyclefixreindex25.ReindexLibrary;

/// <summary>Tests of lane CYCLEFIXREINDEX25 (2.5): CycleFix.ReindexCmd forwards --library-db only when the project DB was built with a library (schema_meta external_stores names one), the same rule as the unwith after-proof (UNWITHREBIND24).</summary>
/// <remarks>The DB is a scratch SQLite file created with FireDAC, schema_meta only, external_stores set or not; no child process runs, only the command line is read. Category v250cyclefixreindex25.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>ReindexCmd against a DB built without and with a library.</summary>
  [TestFixture]
  [Category('v250cyclefixreindex25')]
  TDLV250CyclefixReindexLibraryTest = class
  strict private
    /// <summary>The ReindexCmd line for a scratch DB whose external_stores meta is pStores ('' = never set).</summary>
    /// <param name="pStores">Value of the external_stores meta row; '' writes no row.</param>
    /// <returns>The re-index command line.</returns>
    function CmdFor(const pStores: string): string;
  public
    /// <summary>A DB built without a library: the re-index line carries no --library-db.</summary>
    [Test] procedure NoLibraryDb_NoLibraryFlag;
    /// <summary>Positive control: a DB built with a library: the line carries the run's --library-db.</summary>
    [Test] procedure LibraryDb_ForwardsLibraryFlag;
  end;

implementation

uses
  System.SysUtils, System.IOUtils,
  FireDAC.Comp.Client, FireDAC.Stan.Def, FireDAC.Stan.Async, FireDAC.Phys.SQLite, FireDAC.DApt,
  DLT.Temp,
  DRagLint.CLI.CycleFix;

function TDLV250CyclefixReindexLibraryTest.CmdFor(const pStores: string): string;
begin
  var Db:= TPath.Combine(TDLTemp.NewTestDir('v250cyclefixreindex25', 'db'), 'cfri25.sqlite');
  try
    var Conn:= TFDConnection.Create(nil);
    try
      Conn.DriverName:= 'SQLite';
      Conn.Params.Database:= Db;
      Conn.Open;
      Conn.ExecSQL('CREATE TABLE schema_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
      if pStores <> '' then Conn.ExecSQL('INSERT INTO schema_meta(key, value) VALUES (''external_stores'', ?)', [pStores]);
    finally
      Conn.Free;
    end;
    var Opts: TCycleFixOptions:= Default(TCycleFixOptions);
    Opts.Db:= Db;
    Opts.LibraryDbs:= ['C:\lib\platform.sqlite'];
    Result:= ReindexCmd('drag-lint.exe', 'P.dproj', Opts);
  finally
    TFile.Delete(Db);
  end;
end;

procedure TDLV250CyclefixReindexLibraryTest.NoLibraryDb_NoLibraryFlag;
begin
  Assert.IsFalse(CmdFor('').Contains('--library-db'), 'a DB built without a library is re-indexed without one');
end;

procedure TDLV250CyclefixReindexLibraryTest.LibraryDb_ForwardsLibraryFlag;
begin
  Assert.IsTrue(CmdFor('[{"path":"x"}]').Contains('--library-db "C:\lib\platform.sqlite"'), 'a DB built with a library keeps it');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250CyclefixReindexLibraryTest);

end.
