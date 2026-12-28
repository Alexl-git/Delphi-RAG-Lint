unit DRagLint.Project.Members;

// Pairs each project-owned .pas path with its sibling form file (same base
// name, same directory; .dfm first, else .fmx) when one exists on disk. Read-only: does not parse
// .dpr/.dproj content and does not itself walk a compile closure -- callers
// pass in the closure's file list (e.g. TReconcileResult.ClosureFiles from
// DRagLint.Index.Reconcile). Consumed by the reconcile-project coherence
// checks (Task 3) to know which project members have a visual form
// counterpart.

interface

uses
  System.IOUtils
  ;

type
  /// <summary>One project-owned source file and its optional sibling form file (.dfm or .fmx).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Project.Coherence.pas), declaration (DRagLint.Project.Members.pas), DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), DRagLint.Project.Coherence.ComputeCoherence (DRagLint.Project.Coherence.pas), DRagLint.Project.Members.PairDfmSiblings (DRagLint.Project.Members.pas)</para>
  /// <para>Used in units: DRagLint.CLI.IndexRun, DRagLint.Project.Coherence, DRagLint.Project.Members</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TProjectMember = record
    /// <summary>The .pas path as given (casing preserved).</summary>
    UnitPath: string;
    /// <summary>Absolute path to the sibling form file (.dfm, else .fmx) when HasDfm is True; '' otherwise.</summary>
    DfmPath: string;
    /// <summary>True when a same-base-name .dfm or .fmx exists on disk beside UnitPath.</summary>
    HasDfm: Boolean;
  end;

/// <summary>Pairs each .pas path in AUnitPaths with its sibling form file (same
/// base name, same directory; the .dfm first, else the .fmx -- 1.69 FWREC-3) when it exists on disk. The `.pas`
/// extension check is case-insensitive; non-`.pas` entries pass through
/// unchanged with HasDfm = False. Pure aside from the TFile.Exists disk
/// check.</summary>
/// <param name="AUnitPaths">Paths to pair, typically a project's compile closure.</param>
/// <returns>One TProjectMember per input path, in the same order.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), DRagLint.Refactor.MultiProjectRename.MissingMembers (DRagLint.Refactor.MultiProjectRename.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Touches: file system</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PairDfmSiblings(const AUnitPaths: TArray<string>): TArray<TProjectMember>;

implementation

uses
  System.SysUtils;

function PairDfmSiblings(const AUnitPaths: TArray<string>): TArray<TProjectMember>;
var
  I      : Integer;
  Path   : string ;
  DfmCand: string ;
begin
  SetLength(Result, Length(AUnitPaths));
  for I:= 0 to High(AUnitPaths) do
  begin
    Path:= AUnitPaths[I];
    Result[I].UnitPath:= Path;
    Result[I].DfmPath:= '';
    Result[I].HasDfm:= False;
    if SameText(TPath.GetExtension(Path), '.pas') then
    begin
      DfmCand:= TPath.ChangeExtension(Path, '.dfm');
      if not TFile.Exists(DfmCand) then DfmCand:= TPath.ChangeExtension(Path, '.fmx');
      if TFile.Exists(DfmCand) then
      begin
        Result[I].DfmPath:= DfmCand;
        Result[I].HasDfm:= True;
      end;
    end;
  end; // for
end; // function

end.
