unit DLT.V312prec.IndexRows;

/// <summary>The rows of the index stay those of 2.11: what this area changed is for the rules only.</summary>
/// <remarks>The flow graph of `with A, B do` holds every target since 2.12. The indexer writes data_flows from the same graph and
/// keeps the old one until a release raises the extractor version, else old and new indexes would differ without a sign.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>What `index` writes for a `with` with several targets.</summary>
  [TestFixture]
  [Category('v312prec')]
  TDLTV312IndexRowsTest = class
  public
    /// <summary>A unit with three such blocks: one row in data_flows, as the engine of 2.11.0 writes it.</summary>
    [Test] procedure WithTargetsLeaveDataFlowsAsTheyWere;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE = 'tests\dltester\areas\v312prec\fixtures\index\uMulti.pas';
  ROWS_OF_211 = '"rows":[[1]]';
  FLOWS = 'SELECT COUNT(*) FROM data_flows';
  SYMBOLS = 'SELECT COUNT(*) FROM symbols WHERE name = ''Two''';

procedure TDLTV312IndexRowsTest.WithTargetsLeaveDataFlowsAsTheyWere;
begin
  var Work: string:= TDLWorkDir.New('v312rows');
  try
    var Db: string:= TPath.Combine(Work, 'rows.sqlite');
    TFile.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(Work, 'uMulti.pas'));
    TDLEngine.Run(['index', Work, '--db', Db, '--library-db', 'none'], Work);
    for var Query: string in [SYMBOLS, FLOWS] do  { the first one is the control: the unit is in the index }
      Assert.Contains(TDLEngine.Run(['sql', '--db', Db, '--json', '--query', Query], Work).StdOut.Replace(' ', '').Replace(#13, '').Replace(#10, ''),
        ROWS_OF_211, Query);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312IndexRowsTest);

end.
