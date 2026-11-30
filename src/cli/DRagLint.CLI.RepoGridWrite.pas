unit DRagLint.CLI.RepoGridWrite;

{ drag-lint 1.60 -- `repo write-grid`: columns for the data, calculated and lookup fields and the unbound (graphic /
  text) entries of a table into a grid view of a form (PLAN-160 item 6; owner defaults Q160-3 A, Q160-5 A: only
  missing columns are added, nothing is changed or deleted; Q160-6 A). Owned by lane FR-WRITE; lane FRAME wrote this
  scaffold. DRagLint.CLI.Repo resolves the repository path and dispatches here in ONE line; the flags are read from
  the command line (ParseArgs already accepts every flag of the contract: --dfm, --unit, --to, --table, --select,
  --apply, --dry-run, --json). Model: DRagLint.FieldRepo.GridModel; writer: DRagLint.FieldRepo.GridWrite.
  Contract: C:\TEMP\claude\lanes\v160\CONTRACTS.md section 5. }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '.</remarks>
  REPO_GRIDWRITE_SUBS = ', write-grid';

/// <summary>True for the sub-verb this unit runs: write-grid.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoGridWriteVerb handles it.</returns>
function IsRepoGridWriteSub(const pSub: string): Boolean;

/// <summary>Runs `repo write-grid --dfm FILE [--unit FILE] --to VIEW [--table TABLE] [--apply | --select FILE]
/// [--dry-run] [--json]`.</summary>
/// <param name="pSub">The sub-verb, for messages.</param>
/// <param name="pPath">The repository file (already resolved from --repo / --project).</param>
/// <param name="pJson">--json: one JSON object (CONTRACTS.md section 5) instead of text.</param>
/// <returns>1 in this build: the scaffold writes `repo write-grid: not implemented in this build` to stderr and
/// nothing to stdout.</returns>
/// <remarks>Lane FR-WRITE replaces the body and this comment (exit codes 0 / 1 / 2 as repo copy-grid). Not
/// thread-safe; reads ParamStr.</remarks>
function RunRepoGridWriteVerb(const pSub, pPath: string; pJson: Boolean): Integer;

implementation

uses
  System.SysUtils;

const
  SUB_WRITE_GRID = 'write-grid';
  EXIT_NOT_IMPLEMENTED = 1;

function IsRepoGridWriteSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_WRITE_GRID);
end;

function RunRepoGridWriteVerb(const pSub, pPath: string; pJson: Boolean): Integer;
begin
  Writeln(ErrOutput, 'repo ', pSub, ': not implemented in this build');
  Result := EXIT_NOT_IMPLEMENTED;
end;

end.
