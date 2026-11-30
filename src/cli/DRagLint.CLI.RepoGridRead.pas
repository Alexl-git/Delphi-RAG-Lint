unit DRagLint.CLI.RepoGridRead;

{ drag-lint 1.60 -- `repo read-grid`: grid columns of a form into the field repository (PLAN-160 item 5; owner default
  Q160-3 A: TcxGridDBTableView and TDBGrid, unbound columns included). Owned by lane FR-READ; lane FRAME wrote this
  scaffold. DRagLint.CLI.Repo resolves the repository path and dispatches here in ONE line; the flags are read from
  the command line (ParseArgs already accepts every flag of the contract: --dfm, --unit, --from, --select, --apply,
  --dry-run, --json). Model: DRagLint.FieldRepo.GridModel; reader: DRagLint.FieldRepo.GridRead.
  Contract: C:\TEMP\claude\lanes\v160\CONTRACTS.md section 4. }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '.</remarks>
  REPO_GRIDREAD_SUBS = ', read-grid';

/// <summary>True for the sub-verb this unit runs: read-grid.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoGridReadVerb handles it.</returns>
function IsRepoGridReadSub(const pSub: string): Boolean;

/// <summary>Runs `repo read-grid --dfm FILE [--unit FILE] [--from VIEW] [--apply | --select FILE] [--dry-run]
/// [--json]`.</summary>
/// <param name="pSub">The sub-verb, for messages.</param>
/// <param name="pPath">The repository file (already resolved from --repo / --project).</param>
/// <param name="pJson">--json: one JSON object (CONTRACTS.md section 4) instead of text.</param>
/// <returns>1 in this build: the scaffold writes `repo read-grid: not implemented in this build` to stderr and
/// nothing to stdout.</returns>
/// <remarks>Lane FR-READ replaces the body and this comment (exit codes 0 / 1 / 2 as repo copy-grid). Not
/// thread-safe; reads ParamStr.</remarks>
function RunRepoGridReadVerb(const pSub, pPath: string; pJson: Boolean): Integer;

implementation

uses
  System.SysUtils;

const
  SUB_READ_GRID = 'read-grid';
  EXIT_NOT_IMPLEMENTED = 1;

function IsRepoGridReadSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_READ_GRID);
end;

function RunRepoGridReadVerb(const pSub, pPath: string; pJson: Boolean): Integer;
begin
  Writeln(ErrOutput, 'repo ', pSub, ': not implemented in this build');
  Result := EXIT_NOT_IMPLEMENTED;
end;

end.
