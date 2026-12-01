unit DRagLint.CLI.RepoDescribe;

{ drag-lint 1.62 -- `repo describe` (FR3 spec 2.1; contract docs\superpowers\specs\2026-12-01-contracts-162.md
  section 10.1). Owned by lane FR3-CLI; lane LOOKUP-SPEC wrote this scaffold (commit 1). DRagLint.CLI.Repo resolves
  the repository path and dispatches here in ONE line. REPO_DESCRIBE_SUBS stays '' until FR3-CLI sets ', describe'.
  Builder: DRagLint.FieldRepo.Describe. }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '; '' = the verb is not accepted yet (v162 scaffold).</remarks>
  REPO_DESCRIBE_SUBS = '';

/// <summary>True for the sub-verb this unit runs: describe, once REPO_DESCRIBE_SUBS names it.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoDescribeVerb handles it; always False while REPO_DESCRIBE_SUBS is ''.</returns>
function IsRepoDescribeSub(const pSub: string): Boolean;

/// <summary>Runs `repo describe` (flags: FR3 spec 2.1).</summary>
/// <param name="pSub">The sub-verb, for messages.</param>
/// <param name="pPath">The repository file (already resolved from --repo / --project).</param>
/// <param name="pJson">--json: the describe contract as JSON instead of text.</param>
/// <returns>1 in this build: the scaffold writes `repo describe: not built yet` to stderr and nothing to
/// stdout.</returns>
/// <remarks>Lane FR3-CLI replaces the body and this comment (exit codes: FR3 spec 2.1). Not thread-safe; reads
/// ParamStr.</remarks>
function RunRepoDescribeVerb(const pSub, pPath: string; pJson: Boolean): Integer;

implementation

uses
  System.SysUtils;

const
  EXIT_NOT_BUILT = 1;

function IsRepoDescribeSub(const pSub: string): Boolean;
begin
  { v162 scaffold: no SUB_NAME literal yet, so featuregen's live harvest does not see the sub-verb before its lane
    registers it; the owning lane switches to SameText(pSub, SUB_NAME) when it sets REPO_DESCRIBE_SUBS. }
  Result:= (REPO_DESCRIBE_SUBS <> '') and SameText(REPO_DESCRIBE_SUBS, ', ' + pSub);
end;

function RunRepoDescribeVerb(const pSub, pPath: string; pJson: Boolean): Integer;  // dl:ok unused-parameter@9fe6 -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Writeln(ErrOutput, 'repo ', pSub, ': not built yet');
  Result:= EXIT_NOT_BUILT;
end;

end.
