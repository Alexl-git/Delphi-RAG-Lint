unit DRagLint.CLI.RepoEventGen;

{ drag-lint 1.61 -- `repo gen-events` (PLAN-161 section 2.2). Owned by lane FR2-EVENTS; lane FRAME2 wrote this scaffold.
  DRagLint.CLI.Repo resolves the repository path and dispatches here in ONE line; the flags are read from the command
  line (ParseArgs already accepts every flag of the contract). Generator: DRagLint.FieldRepo.EventGen.
  Contract: C:\TEMP\claude\lanes\v161\CONTRACTS-161.md section 5. }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '.</remarks>
  REPO_EVENTGEN_SUBS = ', gen-events';

/// <summary>True for the sub-verb this unit runs: gen-events.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoEventGenVerb handles it.</returns>
function IsRepoEventGenSub(const pSub: string): Boolean;

/// <summary>Runs `repo gen-events --dfm FILE [--unit FILE] --to VIEW [--table TABLE] [--apply | --select FILE] [--dry-run] [--json]`.</summary>
/// <param name="pSub">The sub-verb, for messages.</param>
/// <param name="pPath">The repository file (already resolved from --repo / --project).</param>
/// <param name="pJson">--json: one JSON object (CONTRACTS-161.md section 5) instead of text.</param>
/// <returns>1 in this build: the scaffold writes `repo gen-events: not implemented in this build` to stderr and nothing
/// to stdout.</returns>
/// <remarks>Lane FR2-EVENTS replaces the body and this comment (exit codes 0 / 1 / 2 as repo write-grid). Not thread-safe;
/// reads ParamStr.</remarks>
function RunRepoEventGenVerb(const pSub, pPath: string; pJson: Boolean): Integer;

implementation

uses
  System.SysUtils;

const
  SUB_NAME = 'gen-events';
  EXIT_NOT_IMPLEMENTED = 1;

function IsRepoEventGenSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_NAME);
end;

function RunRepoEventGenVerb(const pSub, pPath: string; pJson: Boolean): Integer;  // dl:ok unused-parameter@c9e6 -- REVIEWED 2026-11-30 v161 FRAME2: scaffold; the owning lane replaces the body and this marker
begin
  Writeln(ErrOutput, 'repo ', pSub, ': not implemented in this build');
  Result := EXIT_NOT_IMPLEMENTED;
end;

end.
