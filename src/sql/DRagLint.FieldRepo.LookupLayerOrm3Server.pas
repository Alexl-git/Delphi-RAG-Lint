unit DRagLint.FieldRepo.LookupLayerOrm3Server;

{ drag-lint 1.62 -- `repo gen-lookup-layer --impl orm3`, server half: the text of uDLLookupCache_SERVER.PAS (golden =
  the file LOOKUP-ORM3-S.1 committed in ORM3 SERVER) and the printed ORM3 edits (= what LOOKUP-ADOPT applied by hand;
  contract 2026-12-01-contracts-162.md sections 2.5 and 4). Owned by lane LOOKUP-ORM3-S (.2); lane LOOKUP-SPEC wrote
  this scaffold (commit 1). Uses LookupLayer (wire constants) and LookupTables (the preload region) only. }

interface

uses
  System.Classes,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.LookupLayer;

/// <summary>The text of uDLLookupCache_SERVER.PAS for these options.</summary>
/// <param name="pRepo">The open repository (the DL-LOOKUP-TABLES region); read only.</param>
/// <param name="pOptions">Dirs, tables, resolver.</param>
/// <returns>The unit text (CRLF); '' = not generated. Scaffold: ''.</returns>
function Orm3LookupServerUnit(pRepo: TFDConnection; const pOptions: TLookupLayerOptions): string;

/// <summary>The ORM3 edits the tool prints and never applies: the guard + reload-all dispatch in the table-load
/// handler, Preload at server start, one Invalidate per D1 write path, SetDLLookupLayer at client start, the
/// "Reload lookup tables" action, then one `needs COMMON\OBJECTS` owner step per write path inside it.</summary>
/// <param name="pOptions">Dirs, tables.</param>
/// <param name="pSteps">Receives one line per edit; not owned. Scaffold: nothing added.</param>
procedure Orm3LookupOwnerSteps(const pOptions: TLookupLayerOptions; pSteps: TStrings);

implementation

function Orm3LookupServerUnit(pRepo: TFDConnection; const pOptions: TLookupLayerOptions): string;  // dl:ok unused-parameter@18a0 -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Result:= '';
end;

procedure Orm3LookupOwnerSteps(const pOptions: TLookupLayerOptions; pSteps: TStrings);  // dl:ok unused-parameter@cb98 -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  { scaffold: LOOKUP-ORM3-S (.2) adds the printed edits }
end;

end.
