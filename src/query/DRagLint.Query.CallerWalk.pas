unit DRagLint.Query.CallerWalk;

/// <summary>The walk UP the callers of a set of symbols, one hop at a time, and the DUnitX test methods of an index.</summary>
/// <remarks>Shared by the `tested-by` chart and the callers view, so that both name the same tests. Reads call_edges and
/// refs.enclosing_symbol_id only; an interface dispatch, an unresolved call or a call whose target the index is not sure of
/// (confidence ambiguous) is not followed: what the walk names is proved.</remarks>

interface

uses
  System.Generics.Collections,
  FireDAC.Comp.Client;

const
  /// <summary>How many hops above a symbol its tests are looked for.</summary>
  CALLER_WALK_DEPTH = 6;

type
  /// <summary>Says whether the walk stops at a routine it has reached.</summary>
  TCallerWalkLeaf = reference to function(pSymbolId: Int64): Boolean;

/// <summary>Walks the callers breadth first.</summary>
/// <param name="pConn">The open index.</param>
/// <param name="pSeeds">Symbol ids at hop 0.</param>
/// <param name="pDepth">Hops to walk at most.</param>
/// <param name="pMaxNodes">Stop once so many routines are reached; 0 = no limit.</param>
/// <param name="pIsLeaf">True for a routine whose own callers are not wanted; nil = none.</param>
/// <param name="pHops">Receives every symbol reached (the seeds with 0) and its smallest hop count.</param>
/// <returns>True when the walk was complete within pDepth; False when pMaxNodes ended it.</returns>
function WalkCallers(pConn: TFDConnection; const pSeeds: TArray<Int64>; pDepth, pMaxNodes: Integer; const pIsLeaf: TCallerWalkLeaf;
  pHops: TDictionary<Int64, Integer>): Boolean;

/// <summary>Adds the id of every DUnitX test method: the nearest routine at or after a [Test] / [TestCase] attribute in the same
/// file.</summary>
/// <param name="pConn">The open index.</param>
/// <param name="pIds">Receives the ids.</param>
/// <param name="pFileId">Only the tests of this file; 0 = of the whole index.</param>
/// <returns>False when the index (the file) holds no such attribute: it is not the index of a test project.</returns>
function LoadTestMethodIds(pConn: TFDConnection; pIds: TDictionary<Int64, Boolean>; pFileId: Int64 = 0): Boolean;

/// <summary>Whether the index holds a [Test] or [TestCase] attribute at all.</summary>
/// <param name="pConn">The open index.</param>
/// <returns>True when there is one.</returns>
function HasTestAttributes(pConn: TFDConnection): Boolean;

implementation

uses
  System.SysUtils;

const
  IDS_PER_QUERY = 500;
  { the index of the names is NOCASE; without the collation the query reads all references }
  TEST_ATTRIBUTES = 'r.kind = ''attribute'' AND r.name_text COLLATE NOCASE IN (''Test'',''TestCase'')';
  { + keeps SQLite from the index of the names: one file has fewer references than the index has tests }
  TEST_ATTRIBUTES_OF_FILE = 'r.kind = ''attribute'' AND +r.name_text COLLATE NOCASE IN (''Test'',''TestCase'')';

function IdList(const pIds: TArray<Int64>; pFirst, pCount: Integer): string;
begin
  var Parts: TArray<string>;
  SetLength(Parts, pCount);
  for var K:= 0 to pCount - 1 do
    Parts[K]:= IntToStr(pIds[pFirst + K]);
  Result:= string.Join(',', Parts);
end;

function WalkCallers(pConn: TFDConnection; const pSeeds: TArray<Int64>; pDepth, pMaxNodes: Integer; const pIsLeaf: TCallerWalkLeaf;
  pHops: TDictionary<Int64, Integer>): Boolean;
begin
  for var Seed in pSeeds do
    pHops.AddOrSetValue(Seed, 0);
  var Frontier:= pSeeds;
  var Hop:= 1;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= pConn;
    while (Hop <= pDepth) and (Length(Frontier) > 0) do
    begin
      var Next: TArray<Int64>:= nil;
      var First:= 0;
      while First < Length(Frontier) do
      begin
        var Count:= Length(Frontier) - First;
        if Count > IDS_PER_QUERY then
          Count:= IDS_PER_QUERY;
        Q.SQL.Text:= 'SELECT DISTINCT r.enclosing_symbol_id FROM call_edges ce JOIN refs r ON r.id = ce.ref_id WHERE ce.target_symbol_id IN (' +
          IdList(Frontier, First, Count) + ') AND ce.confidence = ''certain'' AND r.enclosing_symbol_id IS NOT NULL ORDER BY r.enclosing_symbol_id';
        Q.Open;  // dl:ok query-in-loop@225d -- REVIEWED 2026-12-25 CALLVIEW28: a walk level by level: each query needs the ids that the one before it found
        while not Q.Eof do
        begin
          var Id:= Q.Fields[0].AsLargeInt;
          if not pHops.ContainsKey(Id) then
          begin
            if (pMaxNodes > 0) and (pHops.Count >= pMaxNodes) then
              Exit(False);
            pHops.Add(Id, Hop);
            if not (Assigned(pIsLeaf) and pIsLeaf(Id)) then
              Next:= Next + [Id];
          end;
          Q.Next;
        end;
        Q.Close;
        Inc(First, Count);
      end;
      Frontier:= Next;
      Inc(Hop);
    end;
  finally
    Q.Free;
  end;
  Result:= True;
end;

function HasTestAttributes(pConn: TFDConnection): Boolean;
begin
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= pConn;
    Q.SQL.Text:= 'SELECT 1 FROM refs r WHERE ' + TEST_ATTRIBUTES + ' LIMIT 1';
    Q.Open;
    Result:= not Q.Eof;
  finally
    Q.Free;
  end;
end;
function LoadTestMethodIds(pConn: TFDConnection; pIds: TDictionary<Int64, Boolean>; pFileId: Int64 = 0): Boolean;
begin
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= pConn;
    Q.SQL.Text:= 'SELECT DISTINCT (SELECT m.id FROM symbols m WHERE m.file_id = r.file_id AND m.kind IN (''method'',''procedure'',''function'')' +
      ' AND m.start_line >= r.start_line ORDER BY m.start_line LIMIT 1) FROM refs r WHERE ' +
      (if pFileId = 0 then TEST_ATTRIBUTES else 'r.file_id = ' + IntToStr(pFileId) + ' AND ' + TEST_ATTRIBUTES_OF_FILE);
    Q.Open;
    Result:= not Q.Eof;
    while not Q.Eof do
    begin
      if not Q.Fields[0].IsNull then
        pIds.AddOrSetValue(Q.Fields[0].AsLargeInt, True);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

end.
