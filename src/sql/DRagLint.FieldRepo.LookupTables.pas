unit DRagLint.FieldRepo.LookupTables;

{ drag-lint 1.62 -- the DESTTABLE list reader (contract 2026-12-01-contracts-162.md section 2.6, errata E5): the ORM3
  preload list and `repo lookup-source --tables`. Owned by lane LOOKUP-ORM3-S (.2); lane LOOKUP-SPEC wrote this
  scaffold (commit 1). Uses LookupTier + the repository schema only -- never LookupSource. }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.LookupTier;

type
  /// <summary>A lookup table of the repository: the ORM3 preload list and `repo lookup-source --tables`.</summary>
  TLookupTableInfo = record
    /// <summary>The table name.</summary>
    Table: string;
    /// <summary>DESTKEY when every lookup row into Table agrees, else the repository PK of Table, else ''.</summary>
    KeyColumn: string;
    /// <summary>Lookup rows into Table; 0 = added by fieldrepo.lookup.layer.tables only.</summary>
    LookupFields: Integer;
    /// <summary>True when fieldrepo.lookup.layer.tables added it.</summary>
    FromSettings: Boolean;
    /// <summary>Rows in the database; -1 = no database connection given.</summary>
    RowCount: Int64;
  end;

/// <summary>Every DESTTABLE of the repository's lookup rows, plus Settings.LayerTables, minus
/// Settings.LayerTablesExclude, sorted by name, case-insensitive distinct.</summary>
/// <param name="pRepo">The open repository connection; read only.</param>
/// <param name="pSettings">The project's lookup settings.</param>
/// <param name="pDb">The application database for row counts; nil = RowCount -1.</param>
/// <returns>The tables. Scaffold: nil.</returns>
/// <remarks>Reads; never writes. No size cap (E1).</remarks>
function LookupTables(pRepo: TFDConnection; const pSettings: TLookupSettings;
  pDb: TFDConnection = nil): TArray<TLookupTableInfo>;

implementation

function LookupTables(pRepo: TFDConnection; const pSettings: TLookupSettings;  // dl:ok unused-parameter@84af -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
  pDb: TFDConnection): TArray<TLookupTableInfo>;  // dl:ok unused-parameter@b54a -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Result:= nil;
end;

end.
