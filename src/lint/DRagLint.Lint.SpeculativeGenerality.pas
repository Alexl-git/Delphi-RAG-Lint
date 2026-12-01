unit DRagLint.Lint.SpeculativeGenerality;

{ drag-lint 1.62 -- rule `speculative-generality` (G-59): an abstraction (abstract class, interface, parameter) that nothing needs.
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
  SPECULATIVE_GENERALITY_RULE = 'speculative-generality';

/// <summary>Runs the rule over a project index.</summary>
/// <param name="AStore">The project index; nil yields no findings.</param>
/// <returns>One finding per abstraction with a single or no user. Scaffold: nil.</returns>
/// <remarks>Project-wide (lint-all and lint --project). Not thread-safe.</remarks>
function CollectSpeculativeGenerality(const AStore: ISymbolStore): TArray<TLintFinding>;

implementation

function CollectSpeculativeGenerality(const AStore: ISymbolStore): TArray<TLintFinding>;  // dl:ok unused-parameter@0e68 -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Result:= nil;
end;

end.