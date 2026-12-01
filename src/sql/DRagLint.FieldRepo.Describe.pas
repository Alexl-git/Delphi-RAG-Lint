unit DRagLint.FieldRepo.Describe;

{ drag-lint 1.62 -- the describe contract of one repository table (FR3 spec 3, `TDLRepoTableDesc`), as JSON text,
  for `repo describe`. Owned by lane FR3-CLI (owner may reshape: FR3-CLI.0 freezes the JSON contract, not the Pascal
  types); lane LOOKUP-SPEC wrote this scaffold (commit 1, contract docs\superpowers\specs\2026-12-01-contracts-162.md
  section 10.1). Uses DRagLint.FieldRepo.CaptionRule.IsDefaultCaption for `source.CAPTION = default` (OQ3). }

interface

uses
  FireDAC.Comp.Client;

type
  /// <summary>Options of one describe run (FR3 spec 2.1).</summary>
  TRepoDescribeOptions = record
    /// <summary>The table to describe.</summary>
    Table: string;
    /// <summary>The form; '' = field defaults only.</summary>
    Form: string;
    /// <summary>The grid view; '' = field defaults only.</summary>
    View: string;
    /// <summary>The field kinds; empty = data, calc, lookup, unbound.</summary>
    Kinds: TArray<string>;
  end;

/// <summary>The describe contract of one table as JSON text.</summary>
/// <param name="pRepo">The open repository; read only.</param>
/// <param name="pOptions">Table, form, view, kinds.</param>
/// <returns>The JSON text. Scaffold: ''.</returns>
/// <remarks>Reads; never writes. Not thread-safe.</remarks>
function RepoDescribeJson(pRepo: TFDConnection; const pOptions: TRepoDescribeOptions): string;

implementation

function RepoDescribeJson(pRepo: TFDConnection; const pOptions: TRepoDescribeOptions): string;  // dl:ok unused-parameter@62ac -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Result:= '';
end;

end.
