unit DRagLint.CLI.RepoCalcGen;

{ drag-lint 1.61 -- `repo gen-calc` (PLAN-161 section 2.2). Owned by lane FR2-CALC; lane FRAME2 wrote this scaffold.
  DRagLint.CLI.Repo resolves the repository path and dispatches here in ONE line; the flags are read from the command
  line (ParseArgs already accepts every flag of the contract). Generator: DRagLint.FieldRepo.CalcGen.
  Contract: C:\TEMP\claude\lanes\v161\CONTRACTS-161.md section 4. }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '.</remarks>
  REPO_CALCGEN_SUBS = ', gen-calc';

/// <summary>True for the sub-verb this unit runs: gen-calc.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoCalcGenVerb handles it.</returns>
function IsRepoCalcGenSub(const pSub: string): Boolean;

/// <summary>Runs `repo gen-calc --dfm FILE [--unit FILE] [--dataset NAME] [--apply | --select FILE] [--dry-run] [--json]`.</summary>
/// <param name="pSub">The sub-verb, for messages.</param>
/// <param name="pPath">The repository file (already resolved from --repo / --project).</param>
/// <param name="pJson">--json: one JSON object (CONTRACTS-161.md section 4) instead of text.</param>
/// <returns>1 in this build: the scaffold writes `repo gen-calc: not implemented in this build` to stderr and nothing
/// to stdout.</returns>
/// <remarks>Lane FR2-CALC replaces the body and this comment (exit codes 0 / 1 / 2 as repo write-grid). Not thread-safe;
/// reads ParamStr.</remarks>
function RunRepoCalcGenVerb(const pSub, pPath: string; pJson: Boolean): Integer;

implementation

uses
  System.SysUtils;

const
  SUB_NAME = 'gen-calc';
  EXIT_NOT_IMPLEMENTED = 1;

function IsRepoCalcGenSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_NAME);
end;

function RunRepoCalcGenVerb(const pSub, pPath: string; pJson: Boolean): Integer;  // dl:ok unused-parameter@abc8 -- REVIEWED 2026-11-30 v161 FRAME2: scaffold; the owning lane replaces the body and this marker
begin
  Writeln(ErrOutput, 'repo ', pSub, ': not implemented in this build');
  Result := EXIT_NOT_IMPLEMENTED;
end;

end.
