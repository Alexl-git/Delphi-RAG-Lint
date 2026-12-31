unit DLT.V315reporest.ReadGrid;

/// <summary>2.15: `repo read-grid --apply` skips a column that names a table field its dataset has no persistent field for,
/// and stores the rest of the form. `repo write-grid` does not take DISPLAY_WIDTH (characters) as a pixel width.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V315reporest.Base;

type
  /// <summary>read-grid and write-grid over the TDBGrid form uRest.</summary>
  [TestFixture]
  [Category('v315reporest')]
  TDLV315GridTest = class(TDLV315RestBase)
  public
    /// <summary>NOTE is skipped with a message; LOT and the unbound entry EXTRA are stored.</summary>
    [Test] procedure ColumnWithoutPersistentFieldIsSkipped;
    /// <summary>A data field's DISPLAY_WIDTH is in characters: the new column states no Width. The width of an unbound entry is
    /// in pixels and stays.</summary>
    [Test] procedure CharactersAreNoPixels;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine;

const
  COLUMNS_SQL = 'SELECT COALESCE(GROUP_CONCAT("FIELD_NAME", '',''), '''') FROM (SELECT "FIELD_NAME" FROM "DL_GRID_COLUMNS" ' +
    'WHERE "VIEW_NAME" = ''grdParts'' ORDER BY "COLUMN_INDEX")';

procedure TDLV315GridTest.ColumnWithoutPersistentFieldIsSkipped;
var
  VR: TDLRunResult;
begin
  VR := RunRepo(['read-grid', '--dfm', 'uRest.dfm', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'no persistent field NOTE');
  Assert.AreEqual('LOT,EXTRA', Scalar(COLUMNS_SQL));
  Assert.AreEqual('40', Scalar('SELECT "DISPLAY_WIDTH" FROM "DL_FIELDS_INFO" WHERE "FIELD_NAME" = ''EXTRA'''), 'control');
end;

procedure TDLV315GridTest.CharactersAreNoPixels;
var
  VR: TDLRunResult;
  VDfm: string;
begin
  VR := RunRepo(['read-grid', '--dfm', 'uRest.dfm', '--view', 'grdParts', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Exec('UPDATE "DL_FIELDS_INFO" SET "DISPLAY_WIDTH" = 12 WHERE "TABLE_NAME" = ''PARTS'' AND "FIELD_NAME" = ''COLOR''');
  VR := RunRepo(['write-grid', '--dfm', 'uRest.dfm', '--to', 'grdNew', '--table', 'PARTS', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VDfm := TFile.ReadAllText(TPath.Combine(FDir, 'uRest.dfm'));
  Assert.Contains(VDfm, 'FieldName = ''COLOR''', 'control: the column was added');
  Assert.DoesNotContain(VDfm, 'Width = 12');
  VR := RunRepo(['write-grid', '--dfm', 'uRest.dfm', '--to', 'vwCx', '--table', 'PARTS', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VDfm := TFile.ReadAllText(TPath.Combine(FDir, 'uRest.dfm'));
  Assert.Contains(VDfm, 'Width = 40', 'control: pixels of the unbound entry');
  Assert.DoesNotContain(VDfm, 'Width = 12');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV315GridTest);

end.
