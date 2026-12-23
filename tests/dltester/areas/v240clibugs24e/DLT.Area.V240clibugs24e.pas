unit DLT.Area.V240clibugs24e;

/// <summary>Area manifest "v240clibugs24e": `query find --doc-tag|--doc-contains` honour --kind and --name, and
/// review-marker-reason-unreviewed judges stamp age against ONE reproducible day (DRAGLINT_REVIEW_TODAY).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V240clibugs24e.Cli;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 CLIBUGS24-E: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
