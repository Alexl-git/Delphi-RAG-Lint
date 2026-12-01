unit DRagLint.CLI.RepoLookup;

{ drag-lint 1.62 -- `repo lookup-source` (contract docs\superpowers\specs\2026-12-01-contracts-162.md sections 3 and
  4). Owned by lane LOOKUP-RES; lane LOOKUP-SPEC wrote this scaffold (commit 1). DRagLint.CLI.Repo resolves the
  repository path and dispatches here in ONE line. REPO_LOOKUP_SUBS stays '' until LOOKUP-RES sets
  ', lookup-source': until then the verb is not accepted and the docs-sync / feature-registry guards stay green. }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '; '' = the verb is not accepted yet (v162 scaffold).</remarks>
  REPO_LOOKUP_SUBS = '';

/// <summary>True for the sub-verb this unit runs: lookup-source, once REPO_LOOKUP_SUBS names it.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoLookupVerb handles it; always False while REPO_LOOKUP_SUBS is ''.</returns>
function IsRepoLookupSub(const pSub: string): Boolean;

/// <summary>Runs `repo lookup-source` (flags: contract section 3).</summary>
/// <param name="pSub">The sub-verb, for messages.</param>
/// <param name="pPath">The repository file (already resolved from --repo / --project).</param>
/// <param name="pJson">--json: one `lookup-source/1` object instead of text.</param>
/// <returns>1 in this build: the scaffold writes `repo lookup-source: not built yet` to stderr and nothing to
/// stdout.</returns>
/// <remarks>Lane LOOKUP-RES replaces the body and this comment (exit codes 0 / 1 / 2 of contract section 3). Not
/// thread-safe; reads ParamStr.</remarks>
function RunRepoLookupVerb(const pSub, pPath: string; pJson: Boolean): Integer;

implementation

uses
  System.SysUtils;

const
  EXIT_NOT_BUILT = 1;

function IsRepoLookupSub(const pSub: string): Boolean;
begin
  { v162 scaffold: no SUB_NAME literal yet, so featuregen's live harvest does not see the sub-verb before its lane
    registers it; the owning lane switches to SameText(pSub, SUB_NAME) when it sets REPO_LOOKUP_SUBS. }
  Result:= (REPO_LOOKUP_SUBS <> '') and SameText(REPO_LOOKUP_SUBS, ', ' + pSub);
end;

function RunRepoLookupVerb(const pSub, pPath: string; pJson: Boolean): Integer;  // dl:ok unused-parameter@dd4c -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Writeln(ErrOutput, 'repo ', pSub, ': not built yet');
  Result:= EXIT_NOT_BUILT;
end;

end.
