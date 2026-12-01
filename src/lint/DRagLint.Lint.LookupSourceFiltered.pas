unit DRagLint.Lint.LookupSourceFiltered;

{ drag-lint 1.62 -- rule `lookup-source-filtered`: a lookup field whose chosen / current / stored holder may not hold every row of its table (spec 4; lpRanked / lpFiltered; lpAccepted is what the marker suppresses).
  Owned by lane LOOKUP-LINT; lane LOOKUP-SPEC wrote this scaffold (commit 1, contract
  docs\superpowers\specs\2026-12-01-contracts-162.md section 3). OFF by default; the owning lane adds the lint-all
  call in DRagLint.CLI.pas, the rules\ metadata, fixtures, runner and registry entry. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>The rule id, as `rules --json`, `--rule` and dl:ok markers spell it.</summary>
  LOOKUP_SOURCE_FILTERED_RULE = 'lookup-source-filtered';

/// <summary>Runs the rule over a project index.</summary>
/// <param name="AStore">The project index; nil yields no findings.</param>
/// <returns>One warning per lookup field whose holder is ranked or filtered, anchored at the field's declaration line. Scaffold: nil.</returns>
/// <remarks>Project-wide (lint-all and lint --project). Not thread-safe.</remarks>
function CollectLookupSourceFiltered(const AStore: ISymbolStore): TArray<TLintFinding>;

implementation

function CollectLookupSourceFiltered(const AStore: ISymbolStore): TArray<TLintFinding>;  // dl:ok unused-parameter@d11c -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Result:= nil;
end;

end.