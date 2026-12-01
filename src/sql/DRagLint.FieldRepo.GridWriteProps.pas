unit DRagLint.FieldRepo.GridWriteProps;

{ drag-lint 1.62 -- PLAN-162 row 18 (owner Q162-5 B extended): the per-column property diff of `repo write-grid
  --columns` and the plugin's tabbed diff -- every property that will change for the SELECTED columns. Owned by lane
  GRIDPROP (owner may reshape: GRIDPROP.0's design note freezes the plan JSON); lane LOOKUP-SPEC wrote this scaffold
  (commit 1, contract docs\superpowers\specs\2026-12-01-contracts-162.md section 10.3). }

interface

uses
  FireDAC.Comp.Client;

type
  /// <summary>One property of one selected column whose DFM value differs from the repository (row 18).</summary>
  TGridPropDiffRow = record
    /// <summary>The column component name.</summary>
    Column: string;
    /// <summary>'Width', 'Caption', 'Properties.DisplayFormat', ...</summary>
    PropertyName: string;
    /// <summary>DFM text value; '' = not stated.</summary>
    Current: string;
    /// <summary>The repository value.</summary>
    Repository: string;
    /// <summary>The repository column the value comes from (DL_GRID_COLUMNS / DL_FIELDS_INFO).</summary>
    Source: string;
  end;

/// <summary>The diff rows for the selected columns of one view.</summary>
/// <param name="pRepo">The open repository; read only.</param>
/// <param name="pDfmFile">The form's DFM.</param>
/// <param name="pView">The grid view.</param>
/// <param name="pColumns">The selected column names.</param>
/// <returns>The rows. Scaffold: nil.</returns>
/// <remarks>Reads; never writes. Not thread-safe.</remarks>
function GridPropDiffRows(pRepo: TFDConnection; const pDfmFile, pView: string;
  const pColumns: TArray<string>): TArray<TGridPropDiffRow>;

implementation

function GridPropDiffRows(pRepo: TFDConnection; const pDfmFile, pView: string;  // dl:ok unused-parameter@d341 -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
  const pColumns: TArray<string>): TArray<TGridPropDiffRow>;  // dl:ok unused-parameter@f2f3 -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Result:= nil;
end;

end.
