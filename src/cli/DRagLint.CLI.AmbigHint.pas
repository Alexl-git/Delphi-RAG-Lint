unit DRagLint.CLI.AmbigHint;

// ---------------------------------------------------------------------------
// 2.5 AMBIGHINT25: the hint a refactor refusal carries when the refusal is probably an artefact of the index. An
// index built WITHOUT the platform library leaves every call into RTL / VCL chains unbound, so change-signature,
// create-overload and move-member refuse "ambiguous-caller" on a call that the library would decide. The same project
// indexed with --library-db plans it. The refusal then says how to re-index.
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.Core.Interfaces;

const
  /// <summary>The key of the hint in a verb's --json refusal document.</summary>
  AMBIG_HINT_FIELD = 'hint';

/// <summary>True for the refusal codes an index without the platform library can cause.</summary>
/// <param name="pCode">The verb's stable refusal code, e.g. 'ambiguous-caller'.</param>
/// <returns>True for ambiguous-caller, ambiguous-call, ambiguous-reference and unresolved-caller.</returns>
function RefusalMayNeedLibrary(const pCode: string): Boolean;

/// <summary>The hint line for a project index, or '' when the index was built with a library.</summary>
/// <param name="pStore">The project index the plan read; not owned.</param>
/// <param name="pProject">The .dproj of the run; '' prints a placeholder.</param>
/// <param name="pLibraryDb">The platform library DB the run resolved; '' prints a placeholder.</param>
/// <returns>'' when schema_meta external_stores names a library (or the store is not SQLite); else
/// 're-index with the platform library: drag-lint index --project ... --library-db ...'.</returns>
/// <remarks>Reads one schema_meta row; never raises.</remarks>
function LibraryHintFor(const pStore: ISymbolStore; const pProject, pLibraryDb: string): string;

/// <summary>The hint to print under one refusal.</summary>
/// <param name="pCode">The refusal code.</param>
/// <param name="pHint">The text LibraryHintFor returned ('' = none).</param>
/// <returns>pHint when the code may need a library, else ''.</returns>
function HintForRefusal(const pCode, pHint: string): string;

implementation

uses
  System.SysUtils,
  DRagLint.Storage.SQLite;

function RefusalMayNeedLibrary(const pCode: string): Boolean;
begin
  Result:= (pCode = 'ambiguous-caller') or (pCode = 'ambiguous-call') or (pCode = 'ambiguous-reference')
    or (pCode = 'unresolved-caller');
end;

function LibraryHintFor(const pStore: ISymbolStore; const pProject, pLibraryDb: string): string;
begin
  Result:= '';
  try
    if pStore is not TSQLiteSymbolStore then Exit;
    if (pStore as TSQLiteSymbolStore).GetMetaValue('external_stores').StartsWith('[{') then Exit;
  except  // dl:ok try-except-swallowed@a25a -- REVIEWED 2026-12-23 AMBIGHINT25: the hint is advice on a refusal already being printed; an unreadable meta row must not replace it
    on Exception do Exit;
  end;
  Result:= Format('re-index with the platform library: drag-lint index --project %s --library-db %s',
    [if pProject <> '' then pProject else '<project.dproj>', if pLibraryDb <> '' then pLibraryDb else '<library db>']);
end;

function HintForRefusal(const pCode, pHint: string): string;
begin
  Result:= if RefusalMayNeedLibrary(pCode) then pHint else '';
end;

end.
