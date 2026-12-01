unit DRagLint.FieldRepo.LookupLocal;

{ drag-lint 1.62 -- lookup fallback tiers 1 / 2: the plan of a generated TFDTable / TFDQuery that holds a lookup table
  (spec docs\superpowers\specs\2026-12-01-fieldrepo-lookup-source-design.md section 5.2; contract
  2026-12-01-contracts-162.md section 2.5). Owned by lane LOOKUP-LOCAL; lane LOOKUP-SPEC wrote this scaffold (commit 1).
  DRagLint.CLI.RepoDfmWrite hands the two callbacks to the planner when fieldrepo.lookup.tier is 1 or 2. }

interface

uses
  DRagLint.FieldRepo.LookupTier,
  DRagLint.FieldRepo.LookupFacts,
  DRagLint.FieldRepo.LookupSource;

/// <summary>The tier 1 / 2 probe: can a generated or reused local dataset supply the table to the form?</summary>
/// <param name="pSettings">The project's lookup settings (component kind, module).</param>
/// <param name="pFacts">The index facts.</param>
/// <returns>The probe. Scaffold: answers Available = False, Reason 'not built yet'.</returns>
/// <remarks>The probe never writes.</remarks>
function LookupLocalProbe(const pSettings: TLookupSettings; const pFacts: ILookupFacts): TLookupFallbackProbe;

/// <summary>The tier 1 / 2 plan: the file changes that add the local dataset.</summary>
/// <param name="pSettings">The project's lookup settings.</param>
/// <param name="pFacts">The index facts.</param>
/// <returns>The plan callback. Scaffold: returns nil changes and pWireLine ''.</returns>
function LookupLocalPlan(const pSettings: TLookupSettings; const pFacts: ILookupFacts): TLookupFallbackPlan;

implementation

uses
  DRagLint.FieldRepo.OrmGen;

const
  NOT_BUILT = 'not built yet';

function LookupLocalProbe(const pSettings: TLookupSettings; const pFacts: ILookupFacts): TLookupFallbackProbe;  // dl:ok unused-parameter@009d -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
var
  Tier: Integer;
begin
  Tier:= pSettings.Tier;
  Result:=
    function(const pRequest: TLookupRequest): TLookupFallback
    begin
      Result:= Default(TLookupFallback);
      Result.Tier:= Tier;
      Result.Kind:= 'none';
      Result.Available:= False;
      Result.Reason:= NOT_BUILT;
    end;
end;

function LookupLocalPlan(const pSettings: TLookupSettings; const pFacts: ILookupFacts): TLookupFallbackPlan;  // dl:ok unused-parameter@325f -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Result:=
    function(const pRequest: TLookupRequest; const pFallback: TLookupFallback; out pWireLine: string):
      TArray<TOrmFileChange>
    begin
      pWireLine:= '';
      Result:= nil;
    end;
end;

end.
