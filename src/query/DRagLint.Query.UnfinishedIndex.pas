unit DRagLint.Query.UnfinishedIndex;

{ An index no run has completed answers for the files it has and says nothing of the rest. Every answer over several indexes asks here. }

interface

uses
  DRagLint.Core.Interfaces;

/// <summary>Why an index holds a part of its files only.</summary>
/// <param name="pStore">The open index.</param>
/// <param name="pDbPath">Its full path; tells whether a run is writing it now.</param>
/// <returns>'' when a run has completed it.</returns>
/// <remarks>The version stamp is the last thing a complete run writes: without it nobody knows how far the first run came.</remarks>
function UnfinishedReason(const pStore: ISymbolStore; const pDbPath: string): string;

/// <summary>The same for an index that is not open.</summary>
/// <param name="pDbPath">Full path of the index.</param>
/// <returns>'' also when it is not there or cannot be read: the caller finds that when it asks the index.</returns>
function UnfinishedIndexReason(const pDbPath: string): string;

implementation

uses
  System.SysUtils,
  DRagLint.Core.IndexRunState,  // dl:unit DRagLint.Core.IndexRunState accepted -- the key of the run mark is the indexer's, one declaration
  DRagLint.Core.Versions,  // dl:unit DRagLint.Core.Versions accepted -- the key of the index fingerprint is the engine's, one declaration
  DRagLint.Storage.Schema,  // dl:unit DRagLint.Storage.Schema accepted -- the oldest schema the engine reads is declared there
  DRagLint.Storage.SQLite;

function UnfinishedReason(const pStore: ISymbolStore; const pDbPath: string): string;
begin
  if IndexRunIsLive(pDbPath) then
    Exit('an index run is writing it now');
  Result:= IndexRunReason(ParseIndexRunMarks(pStore.GetMetaValue(INDEX_RUN_STATE_META_KEY)));
  if Result = '' then
    Result:= if pStore.GetMetaValue(REBUILD_IN_PROGRESS_META_KEY) = '1' then 'a --rebuild of it did not finish'
      else if pStore.GetMetaValue(INDEXER_FINGERPRINT_META_KEY) = '' then 'no index run has ever completed it' else '';
end;

function UnfinishedIndexReason(const pDbPath: string): string;
begin
  Result:= '';
  if not FileExists(pDbPath) then
    Exit;
  try
    var Store: ISymbolStore:= TSQLiteSymbolStore.Create(pDbPath, {AReadOnly=}True) as ISymbolStore;
    var Schema, Expected: Integer;
    Store.IsSchemaCurrent(Schema, Expected);
    if IsSchemaReadable(Schema) then
      Result:= UnfinishedReason(Store, pDbPath);
  except
    on E: Exception do
      Result:= ''; { the question to this index fails too, and the scope says NOT READ }
  end;
end;

end.