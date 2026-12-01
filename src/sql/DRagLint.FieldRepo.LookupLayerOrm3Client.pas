unit DRagLint.FieldRepo.LookupLayerOrm3Client;

{ drag-lint 1.62 -- `repo gen-lookup-layer --impl orm3`, client half: the text of uDLLookupLayer_ORM3_CLIENT.PAS
  (golden = the file LOOKUP-ORM3-C.1 committed in ORM3 CLIENT; contract 2026-12-01-contracts-162.md section 2.5).
  Owned by lane LOOKUP-ORM3-C (.2); lane LOOKUP-SPEC wrote this scaffold (commit 1). }

interface

uses
  DRagLint.FieldRepo.LookupLayer;

/// <summary>The text of uDLLookupLayer_ORM3_CLIENT.PAS for these options.</summary>
/// <param name="pOptions">Dirs, tables, resolver.</param>
/// <returns>The unit text (CRLF); '' = not generated. Scaffold: ''.</returns>
function Orm3LookupClientUnit(const pOptions: TLookupLayerOptions): string;

implementation

function Orm3LookupClientUnit(const pOptions: TLookupLayerOptions): string;  // dl:ok unused-parameter@6f45 -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Result:= '';
end;

end.
