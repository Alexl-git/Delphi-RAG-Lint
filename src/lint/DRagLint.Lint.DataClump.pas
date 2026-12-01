unit DRagLint.Lint.DataClump;

{ drag-lint 1.62 -- rule `data-clump` (G-58, promoted from the metrics section of DRagLint.Query.Metrics): the same group of parameters travels together through several routines.
  Owned by lane Q2RULES; lane LOOKUP-SPEC wrote this scaffold (commit 1, contract
  docs\superpowers\specs\2026-12-01-contracts-162.md section 10.4). OFF by default; the owning lane adds the lint-all
  call in DRagLint.CLI.pas, the rules\ metadata, fixtures, runner and registry entry. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>The rule id, as `rules --json`, `--rule` and dl:ok markers spell it.</summary>
  DATA_CLUMP_RULE = 'data-clump';

/// <summary>Runs the rule over a project index.</summary>
/// <param name="AStore">The project index; nil yields no findings.</param>
/// <returns>One finding per parameter group that recurs across routines. Scaffold: nil.</returns>
/// <remarks>Project-wide (lint-all and lint --project). Not thread-safe.</remarks>
function CollectDataClump(const AStore: ISymbolStore): TArray<TLintFinding>;

implementation

function CollectDataClump(const AStore: ISymbolStore): TArray<TLintFinding>;  // dl:ok unused-parameter@d71c -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Result:= nil;
end;

end.