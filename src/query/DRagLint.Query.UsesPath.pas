unit DRagLint.Query.UsesPath;

/// <summary>The shortest unit-level `uses` chain between two indexed units (2.1 G09): why does unit A depend on unit B.
/// One breadth-first walk shared by `drag-lint call-path --uses`.</summary>
/// <remarks>Read-only on the store. Only units whose file is in the index are nodes (a library unit is not in a
/// project DB, so it cannot be an endpoint). Not thread-safe per store.</remarks>

interface

uses
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model;

type
  /// <summary>One hop of a uses chain: AFrom's uses clause names ATo.</summary>
  TUsesHop = record
    /// <summary>The unit that writes the uses entry (file stem, as spelled in the file name).</summary>
    FromUnit: string;
    /// <summary>The unit the entry names (file stem of the resolved file).</summary>
    ToUnit: string;
    /// <summary>The uses section holding the entry.</summary>
    Section: TUnitUseSection;
    /// <summary>The file holding the entry (the host file for an entry written in an include).</summary>
    FilePath: string;
    /// <summary>1-based line of the entry in FilePath.</summary>
    Line: Integer;
  end;

/// <summary>Resolves a unit name to the id of its indexed file.</summary>
/// <param name="AStore">The open store; must not be nil.</param>
/// <param name="AName">A unit name ('ChainA', 'Vcl.Forms') or a file name ('ChainA.pas'); case-insensitive.</param>
/// <returns>files.id, or 0 when no indexed .pas / .dpr / .dpk has that stem.</returns>
function ResolveUsesUnit(const AStore: ISymbolStore; const AName: string): Int64;

/// <summary>The shortest chain of uses entries from unit AFromId to unit AToId; at equal length an interface entry is
/// tried before an implementation one.</summary>
/// <param name="AStore">The open store; must not be nil.</param>
/// <param name="AFromId">files.id of the source unit.</param>
/// <param name="AToId">files.id of the target unit.</param>
/// <param name="AMaxDepth">Hop cap; 0 or less means 20.</param>
/// <param name="AHops">Out: the hops, source first; empty when the units are the same or no chain exists.</param>
/// <returns>True when a chain exists within the cap (AHops empty means AFromId = AToId); False otherwise.</returns>
/// <remarks>Ties are broken by file id order and uses order, so the answer is deterministic per DB. A cycle is walked once.</remarks>
function FindShortestUsesPath(const AStore: ISymbolStore; AFromId, AToId: Int64; AMaxDepth: Integer;
  out AHops: TArray<TUsesHop>): Boolean;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults;

const
  USES_PATH_DEFAULT_DEPTH = 20;

type
  TStemMap = TDictionary<string, Int64>;

function StemOf(const APath: string): string;
begin
  Result:= ChangeFileExt(ExtractFileName(StringReplace(APath, '/', '\', [rfReplaceAll])), '');
end;

function BuildStemMap(const AStore: ISymbolStore): TStemMap;
begin
  Result:= TStemMap.Create;
  for var Id: Int64 in AStore.GetUnitFileIds do
  begin
    var Path: string:= AStore.GetFilePath(Id);
    var Ext: string:= LowerCase(ExtractFileExt(Path));
    if (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dpk') then
      Result.TryAdd(LowerCase(StemOf(Path)), Id);
  end;
end;

function ResolveUsesUnit(const AStore: ISymbolStore; const AName: string): Int64;
begin
  var Map: TStemMap:= BuildStemMap(AStore);
  try
    if not Map.TryGetValue(LowerCase(StemOf(AName)), Result) then Result:= 0;
  finally
    Map.Free;
  end;
end;

function FindShortestUsesPath(const AStore: ISymbolStore; AFromId, AToId: Int64; AMaxDepth: Integer;
  out AHops: TArray<TUsesHop>): Boolean;
var
  Map     : TStemMap;
  Parent  : TDictionary<Int64, Int64>;
  HopOf   : TDictionary<Int64, TUsesHop>;
  Depths  : TDictionary<Int64, Integer>;
  Frontier: TQueue<Int64>;
  Cap     : Integer;
begin
  AHops:= nil;
  Result:= AFromId = AToId;
  if Result then Exit;
  Cap:= if AMaxDepth <= 0 then USES_PATH_DEFAULT_DEPTH else AMaxDepth;
  Map     := BuildStemMap(AStore);
  Parent  := TDictionary<Int64, Int64>.Create;
  HopOf   := TDictionary<Int64, TUsesHop>.Create;
  Depths  := TDictionary<Int64, Integer>.Create;
  Frontier:= TQueue<Int64>.Create;
  try
    Depths.Add(AFromId, 0);
    Frontier.Enqueue(AFromId);
    while (not Result) and (Frontier.Count > 0) do
    begin
      var Cur: Int64:= Frontier.Dequeue;
      if Depths[Cur] >= Cap then Continue;
      var UseList: TArray<TUnitUse>:= AStore.GetUnitUsesForFile(Cur);
      TArray.Sort<TUnitUse>(UseList, TComparer<TUnitUse>.Construct(
        function(const L, R: TUnitUse): Integer
        begin
          Result:= Ord(L.Section) - Ord(R.Section);
          if Result = 0 then Result:= L.StartLine - R.StartLine;
        end)); // stable enough: ties keep a deterministic (section, line) order
      for var U: TUnitUse in UseList do
      begin
        var Next: Int64;
        if not Map.TryGetValue(LowerCase(U.UnitName), Next) then Continue;
        if Depths.ContainsKey(Next) then Continue;
        var Hop: TUsesHop;
        Hop.FromUnit:= StemOf(AStore.GetFilePath(Cur));
        Hop.ToUnit  := StemOf(AStore.GetFilePath(Next));
        Hop.Section := U.Section;
        Hop.FilePath:= AStore.GetFilePath(Cur);
        Hop.Line    := U.HostLine;
        Parent.Add(Next, Cur);
        HopOf.Add(Next, Hop);
        Depths.Add(Next, Depths[Cur] + 1);
        if Next = AToId then
        begin
          Result:= True;
          Break;
        end;
        Frontier.Enqueue(Next);
      end;
    end;
    if not Result then Exit;
    var Rev: TList<TUsesHop>:= TList<TUsesHop>.Create;
    try
      var Walk: Int64:= AToId;
      while Walk <> AFromId do
      begin
        Rev.Add(HopOf[Walk]);
        Walk:= Parent[Walk];
      end;
      Rev.Reverse;
      AHops:= Rev.ToArray;
    finally
      Rev.Free;
    end;
  finally
    Frontier.Free;
    Depths.Free;
    HopOf.Free;
    Parent.Free;
    Map.Free;
  end;
end;

end.