unit DRagLint.Explorer.Areas;

{ drag-lint 2.0 -- Project Explorer: groups the units into areas. Pure: no database, no files, integer arithmetic only.

  1. A folder is an area. A folder with fewer than 3 units joins its parent.
  2. A folder with more than 60 units is split; each step takes what the step before it left over:
     a. TOPICS: names that start with the same word. The parts that most names of the folder share (Company.Project.) and a
        lower-case prefix (u, i, frm) are skipped first. In a name in capitals (TOOLADJ) the end of a word cannot be seen; there
        a topic needs 4 letters, or 3 letters in many names.
     b. LINKS: units that use and call each other (Louvain method), without the units that a fifth of the project is linked to.
     c. FAMILIES: names with the same ending (_Word or .Word), else with the same lower-case prefix.
     d. Others.
  Topics come before links: in a flat folder most units are alike (one unit for each table) and have the same few links, so links
  say nothing about them, but their names do. A topic also has a name that a reader understands.
  A family can have more than 60 units: they are all alike, and the area says so. }

interface

uses
  DRagLint.Explorer.Types;

/// <summary>Puts every unit into exactly one area.</summary>
/// <param name="pModel">A loaded model with at least one unit; Areas and Units[].Area are filled, nothing else changes.</param>
/// <remarks>
/// Reads Project, Units (Name, RelPath, Users) and Links. Every tie goes to the lower unit position, for areas to the
/// lower Id. The folder comes from RelPath, so a model without paths gives the same areas. The Rule of an area says why its units
/// belong together.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Explorer.BuildExplorerModel (DRagLint.CLI.Explorer.pas)</para>
/// <para>Calls: DRagLint.Explorer.Areas.TGrouper.Create, DRagLint.Explorer.Areas.TGrouper.Run</para>
/// <seealso cref="DRagLint.Explorer.Areas.TGrouper.Create"/>
/// <seealso cref="DRagLint.Explorer.Areas.TGrouper.Run"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure GroupUnits(var pModel: TExplorerModel);

implementation

uses
  System.SysUtils, System.Classes, System.Math, System.Character, System.Generics.Collections, System.Generics.Defaults;

const
  ROOT_FOLDER = '.';
  FOLDER_LEAST = 3;        { a smaller folder joins its parent }
  FOLDER_MOST = 60;        { a larger folder is split }
  GROUP_LEAST = 3;         { smallest area made from links or from a family }
  TOPIC_LEAST = 6;         { smallest topic, in units }
  TOPIC_NAMES = 3;         { ... and in different names: iX and uX are one }
  TOPIC_LETTERS = 3;       { shortest topic word; a part up to a dot (Charts.Q.) can be shorter }
  CAPITALS_LETTERS = 4;    { ... inside a name in capitals }
  CAPITALS_NAMES = 10;     { ... unless so many names have the 3 letters }
  CHILD_PERCENT = 80;      { a longer word that keeps so many of the units is the better topic }
  SHARED_PERCENT = 80;     { a name part that more units of the folder have is skipped; no topic is larger }
  ENDING_PERCENT = 20;     { an ending _Word that more units have does not make a name different }
  HUB_PERCENT = 20;        { a unit linked to more of the units is a hub }
  HUB_PROJECT = 40;        { ... in a project of at least so many units }
  USES_WEIGHT = 2;
  CALLS_MOST = 8;          { most that the calls of one direction add to a weight }
  MAX_ROUNDS = 50;
  MAX_DEPTH = 3;
  PREFIX_MOST = 3;
  PERCENT = 100;

type
  TNeighbour = TPair<Integer, Int64>;  { number and weight }

  { the links between some units, numbered from 0; each link stands at both ends }
  TGraph = record
    Next: TArray<TArray<TNeighbour>>;
    Loops: TArray<Int64>;              { twice the weight inside a merged node }
  end;

  { a unit name taken apart }
  TNameParts = record
    UnitIndex: Integer;
    Prefix: string;     { the lower-case letters before the first capital }
    Core: string;       { the name without shared parts and prefix }
    Upper: string;      { Core in capitals: the sort key }
    Stem: string;       { Upper without a common ending: iX, uX and uX_CLIENT have one stem }
    function EndsWord(pLength: Integer): Boolean;
    function InCapitals(pLength: Integer): Boolean;
  end;

  TGrouper = class  // dl:ok high-response@6979 -- REVIEWED 2026-12-20 one pass over one model; the steps share the folder state
  private
    FModel: TExplorerModel;
    FAreas: TList<TExplorerArea>;
    FHub: TArray<Boolean>;
    FTaken: TArray<Boolean>;
    { the folder that is split: }
    FFolder: string;
    FFolderUnits: Integer;
    FShared: string;                 { the name parts that PartsOf skipped }
    FNames: TList<TNameParts>;       { its names by Upper }
    procedure FindHubs;
    function ByUsers(const pUnits: TArray<Integer>): TArray<Integer>;
    procedure AddArea(const pIdTail, pName, pRule: string; const pUnits: TArray<Integer>);
    function Rest(const pUnits: TArray<Integer>): TArray<Integer>;
    function GraphOf(const pUnits: TArray<Integer>): TGraph;
    procedure ReadNames(const pUnits: TArray<Integer>);
    procedure FindStems;
    function IsTopic(pFrom, pTo, pLength: Integer): Boolean;
    function TopicLength(pFrom, pTo, pDone: Integer): Integer;
    procedure SearchTopics(pFrom, pTo, pDone: Integer);
    procedure AddTopic(pFrom, pTo, pLength: Integer);
    procedure AddClusters(const pUnits: TArray<Integer>; pDepth: Integer);
    procedure AddCluster(const pAll: TArray<Integer>; const pGraph: TGraph; const pNodes: TArray<Integer>);
    procedure AddFamilies(const pUnits: TArray<Integer>; pEndings: Boolean);
    procedure Split(const pUnits: TArray<Integer>);
    procedure GroupFolders;
    procedure MakeNamesUnique;
  public
    constructor Create(const pModel: TExplorerModel);
    destructor Destroy; override;
    function Run: TArray<TExplorerArea>;
  end;

function ParentFolder(const pFolder: string): string;
begin
  var I:= pFolder.LastIndexOf('/');
  Result:= if I < 0 then ROOT_FOLDER else pFolder.Substring(0, I);
end;

function FolderOf(const pRelPath: string): string;
begin
  Result:= ParentFolder(pRelPath);
end;

{ ---- groups of linked units: the Louvain method }

{ each node moves to the neighbour group with the largest gain until nothing moves; groups are numbered by their first node }
function OneLevel(const pGraph: TGraph; out pGroups: Integer): TArray<Integer>;
begin
  var Count:= Length(pGraph.Next);
  var Group: TArray<Integer>;
  var Degree, Total, Links: TArray<Int64>;
  SetLength(Group, Count);
  SetLength(Degree, Count);
  SetLength(Total, Count);
  SetLength(Links, Count);
  var TwiceAll: Int64:= 0;
  for var V:= 0 to Count - 1 do
  begin
    Group[V]:= V;
    Degree[V]:= pGraph.Loops[V];
    for var N in pGraph.Next[V] do
      Inc(Degree[V], N.Value);
    Total[V]:= Degree[V];
    Inc(TwiceAll, Degree[V]);
  end;
  var Moved:= True;
  var Round:= 0;
  while Moved and (Round < MAX_ROUNDS) do
  begin
    Moved:= False;
    Inc(Round);
    for var V:= 0 to Count - 1 do
    begin
      var Home:= Group[V];
      Dec(Total[Home], Degree[V]);
      for var N in pGraph.Next[V] do
        Inc(Links[Group[N.Key]], N.Value);
      var Best:= Home;
      var Stay:= TwiceAll * Links[Home] - Total[Home] * Degree[V];
      var BestGain:= Stay;
      for var N in pGraph.Next[V] do
      begin
        var G:= Group[N.Key];
        var Gain:= TwiceAll * Links[G] - Total[G] * Degree[V];
        if (Gain > Stay) and ((Gain > BestGain) or ((Gain = BestGain) and (G < Best))) then
        begin
          Best:= G;
          BestGain:= Gain;
        end;
      end;
      for var N in pGraph.Next[V] do
        Links[Group[N.Key]]:= 0;
      Group[V]:= Best;
      Inc(Total[Best], Degree[V]);
      Moved:= Moved or (Best <> Home);
    end;
  end;
  var Number:= TDictionary<Integer, Integer>.Create;
  try
    for var V:= 0 to Count - 1 do
    begin
      Number.TryAdd(Group[V], Number.Count);
      Group[V]:= Number[Group[V]];
    end;
    pGroups:= Number.Count;  // dl:ok assignment-narrows@1c43 -- REVIEWED 2026-12-20 v200 SELFLINT: the number of area groups of one project, far below High(Integer)
  finally
    Number.Free;
  end;
  Result:= Group;
end;

{ a sum of weights by neighbour, as a list ordered by number }
function SortedNeighbours(const pSums: TDictionary<Integer, Int64>): TArray<TNeighbour>;
begin
  Result:= pSums.ToArray;
  TArray.Sort<TNeighbour>(Result, TComparer<TNeighbour>.Construct(
    function(const pLeft, pRight: TNeighbour): Integer
    begin
      Result:= pLeft.Key - pRight.Key;
    end));
end;

{ each group becomes one node }
function Merged(const pGraph: TGraph; const pGroup: TArray<Integer>; pGroups: Integer): TGraph;
begin
  Result:= Default(TGraph);
  SetLength(Result.Next, pGroups);
  SetLength(Result.Loops, pGroups);
  var Sums:= TObjectList<TDictionary<Integer, Int64>>.Create;
  try
    for var G:= 0 to pGroups - 1 do
      Sums.Add(TDictionary<Integer, Int64>.Create);
    for var V:= 0 to High(pGraph.Next) do
    begin
      var G:= pGroup[V];
      Inc(Result.Loops[G], pGraph.Loops[V]);
      for var N in pGraph.Next[V] do
        if pGroup[N.Key] = G then
          Inc(Result.Loops[G], N.Value)
        else
        begin
          var Sum: Int64:= 0;
          Sums[G].TryGetValue(pGroup[N.Key], Sum);
          Sums[G].AddOrSetValue(pGroup[N.Key], Sum + N.Value);
        end;
    end;
    for var G:= 0 to pGroups - 1 do
      Result.Next[G]:= SortedNeighbours(Sums[G]);
  finally
    Sums.Free;
  end;
end;

{ the group number of every node }
function Communities(const pGraph: TGraph; out pGroups: Integer): TArray<Integer>;
begin
  SetLength(Result, Length(pGraph.Next));
  for var V:= 0 to High(Result) do
    Result[V]:= V;
  var Graph:= pGraph;
  repeat
    var Before:= Length(Graph.Next);
    var Group:= OneLevel(Graph, pGroups);
    for var V:= 0 to High(Result) do
      Result[V]:= Group[Result[V]];
    if pGroups = Before then
      Break;
    Graph:= Merged(Graph, Group, pGroups);
  until False;
end;

function LinkWeight(const pLink: TExplorerLink): Integer;
begin
  Result:= if pLink.UsesCount > 0 then USES_WEIGHT else 0;
  if pLink.Calls = 0 then
    Exit;
  var Bits:= 0; { floor(log2(calls)) + 1 }
  var Calls:= pLink.Calls;
  while (Calls > 0) and (Bits < CALLS_MOST) do
  begin
    Inc(Bits);
    Calls:= Calls shr 1;
  end;
  Inc(Result, Bits);
end;

{ ---- TNameParts }

{ whether a word of the name ends after pLength letters, as capitals, digits and signs show it }
function TNameParts.EndsWord(pLength: Integer): Boolean;
begin
  if pLength >= Length(Core) then
    Exit(True);
  var Last:= Core.Chars[pLength - 1];
  var Next:= Core.Chars[pLength];
  if Last.IsDigit and Next.IsDigit then
    Exit(False);
  if not Next.IsLetter or not Last.IsLetter then
    Exit(True);
  Result:= Next.IsUpper and (Last.IsLower or ((pLength + 1 < Length(Core)) and Core.Chars[pLength + 1].IsLower));
end;

{ whether the first pLength letters and the next one are capitals: a word may end here, the name does not show it }
function TNameParts.InCapitals(pLength: Integer): Boolean;
begin
  for var I:= 0 to pLength do
    if Core.Chars[I].IsLower then
      Exit(False);
  Result:= True;
end;

{ ---- TGrouper }

constructor TGrouper.Create(const pModel: TExplorerModel);
begin
  inherited Create;
  FModel:= pModel;
  FAreas:= TList<TExplorerArea>.Create;
  FNames:= TList<TNameParts>.Create;
  SetLength(FHub, Length(pModel.Units));
  SetLength(FTaken, Length(pModel.Units));
end;

destructor TGrouper.Destroy;
begin
  FNames.Free;
  FAreas.Free;
  inherited;
end;

{ a hub is linked to so many units that it would hold every group together }
procedure TGrouper.FindHubs;
begin
  if Length(FModel.Units) < HUB_PROJECT then
    Exit;
  var Linked:= TObjectList<TDictionary<Integer, Boolean>>.Create;
  try
    for var U:= 0 to High(FModel.Units) do
      Linked.Add(TDictionary<Integer, Boolean>.Create);
    for var Link in FModel.Links do
    begin
      Linked[Link.FromUnit].TryAdd(Link.ToUnit, True);
      Linked[Link.ToUnit].TryAdd(Link.FromUnit, True);
    end;
    for var U:= 0 to High(FHub) do
      FHub[U]:= Linked[U].Count * PERCENT > Length(FModel.Units) * HUB_PERCENT;
  finally
    Linked.Free;
  end;
end;

function TGrouper.ByUsers(const pUnits: TArray<Integer>): TArray<Integer>;
begin
  Result:= Copy(pUnits);
  var Units:= FModel.Units;
  TArray.Sort<Integer>(Result, TComparer<Integer>.Construct(
    function(const pLeft, pRight: Integer): Integer
    begin
      Result:= Units[pRight].Users - Units[pLeft].Users;
      if Result = 0 then
        Result:= pLeft - pRight;
    end));
end;

{ pName '' = the folder itself }
procedure TGrouper.AddArea(const pIdTail, pName, pRule: string; const pUnits: TArray<Integer>);
begin
  var Area:= Default(TExplorerArea);
  Area.Id:= FFolder + pIdTail;
  Area.Name:= pName;
  Area.Rule:= pRule;
  Area.Folder:= FFolder;
  Area.Units:= ByUsers(pUnits);
  FAreas.Add(Area);
  for var U in pUnits do
    FTaken[U]:= True;
end;

function TGrouper.Rest(const pUnits: TArray<Integer>): TArray<Integer>;
begin
  Result:= nil;
  for var U in pUnits do
    if not FTaken[U] then
      Result:= Result + [U];
end;

{ ---- topics }

{ fills FNames and FShared }
procedure TGrouper.ReadNames(const pUnits: TArray<Integer>);
begin
  FNames.Clear;
  FShared:= '';
  var Names: TArray<string>;
  for var U in pUnits do
    Names:= Names + [FModel.Units[U].Name];
  var Skipped: TArray<string>;
  { skip the first part up to a dot as long as most names have the same one }
  repeat
    var Counts:= TDictionary<string, Integer>.Create;
    try
      var Part:= '';
      for var Name in Names do
      begin
        var First:= Name.Substring(0, Name.IndexOf('.') + 1);
        if First = '' then
          Continue;
        var Count:= 0;
        Counts.TryGetValue(LowerCase(First), Count);
        Counts.AddOrSetValue(LowerCase(First), Count + 1);
        if (Count + 1) * PERCENT > Length(Names) * SHARED_PERCENT then
          Part:= First;
      end;
      if Part = '' then
        Break;
      Skipped:= Skipped + [Part];
      for var I:= 0 to High(Names) do
        if Names[I].StartsWith(Part, True) then
          Names[I]:= Names[I].Substring(Length(Part));
    finally
      Counts.Free;
    end;
  until False;
  FShared:= string.Join('', Skipped);
  for var I:= 0 to High(pUnits) do
  begin
    var Parts:= Default(TNameParts);
    Parts.UnitIndex:= pUnits[I];
    Parts.Core:= Names[I];
    var Small:= 0;
    while (Small < Length(Parts.Core)) and Parts.Core.Chars[Small].IsLower do
      Inc(Small);
    if (Small <= PREFIX_MOST) and (Small < Length(Parts.Core)) and Parts.Core.Chars[Small].IsUpper then
    begin
      Parts.Prefix:= Parts.Core.Substring(0, Small);
      Parts.Core:= Parts.Core.Substring(Small);
    end;
    Parts.Upper:= UpperCase(Parts.Core);
    FNames.Add(Parts);
  end;
  FindStems;
  FNames.Sort(TComparer<TNameParts>.Construct(
    function(const pLeft, pRight: TNameParts): Integer
    begin
      Result:= CompareStr(pLeft.Upper, pRight.Upper);
      if Result = 0 then
        Result:= pLeft.UnitIndex - pRight.UnitIndex;
    end));
end;

function EndingOf(const pName: string; const pSigns: array of Char): string;
begin
  var I:= pName.LastIndexOfAny(pSigns);
  Result:= if I > 0 then pName.Substring(I) else '';
end;

procedure TGrouper.FindStems;
begin
  var Counts:= TDictionary<string, Integer>.Create;
  try
    for var Parts in FNames do
    begin
      var Count:= 0;
      Counts.TryGetValue(EndingOf(Parts.Upper, ['_']), Count);
      Counts.AddOrSetValue(EndingOf(Parts.Upper, ['_']), Count + 1);
    end;
    for var I:= 0 to FNames.Count - 1 do
    begin
      var Parts:= FNames[I];
      Parts.Stem:= Parts.Upper;
      var Ending:= EndingOf(Parts.Upper, ['_']);
      if (Ending <> '') and (Counts[Ending] * PERCENT > FNames.Count * ENDING_PERCENT) then
        Parts.Stem:= Parts.Upper.Substring(0, Length(Parts.Upper) - Length(Ending));
      FNames[I]:= Parts;
    end;
  finally
    Counts.Free;
  end;
end;

{ whether the first pLength letters of the names pFrom..pTo - 1, which they share, are a topic word }
function TGrouper.IsTopic(pFrom, pTo, pLength: Integer): Boolean;
begin
  var Word:= FNames[pFrom].Upper;
  if not Word.Chars[0].IsLetter or ((pLength < TOPIC_LETTERS) and (Word.Chars[pLength - 1] <> '.')) then
    Exit(False);
  { the word with its dot or _ is no other topic than the word }
  if not Word.Chars[pLength - 1].IsLetterOrDigit and (pLength > 1) and IsTopic(pFrom, pTo, pLength - 1) then
    Exit(False);
  var Stems:= TDictionary<string, Boolean>.Create;
  var Capitals:= TDictionary<string, Boolean>.Create;
  try
    var Broken:= False; { the word goes on in small letters: Stats is no STAT }
    for var I:= pFrom to pTo - 1 do
      if FNames[I].EndsWord(pLength) then
        Stems.AddOrSetValue(FNames[I].Stem, True)
      else if FNames[I].InCapitals(pLength) then
      begin
        Stems.AddOrSetValue(FNames[I].Stem, True);
        Capitals.AddOrSetValue(FNames[I].Stem, True);
      end
      else
        Broken:= True;
    { three names in capitals make the word, whatever the others do }
    var WordEnds:= not Broken or (Capitals.Count >= TOPIC_NAMES);
    var LongEnough:= (Capitals.Count = 0) or (pLength >= CAPITALS_LETTERS);
    var InManyNames:= not Broken and (Stems.Count >= CAPITALS_NAMES);
    Result:= (Stems.Count >= TOPIC_NAMES) and WordEnds and (LongEnough or InManyNames);
  finally
    Capitals.Free;
    Stems.Free;
  end;
end;

{ how many letters two names share; for the first and the last of a sorted range: how many all of them share }
function SharedLength(const pFirst, pLast: string): Integer;
begin
  Result:= 0;
  while (Result < Length(pFirst)) and (Result < Length(pLast)) and (pFirst.Chars[Result] = pLast.Chars[Result]) do
    Inc(Result);
end;

{ the longest topic word of more than pDone letters that all the names share; 0 = none }
function TGrouper.TopicLength(pFrom, pTo, pDone: Integer): Integer;
begin
  if InRange(pTo - pFrom, TOPIC_LEAST, FOLDER_MOST) and ((pTo - pFrom) * PERCENT <= FFolderUnits * SHARED_PERCENT) then
    for var Len:= SharedLength(FNames[pFrom].Upper, FNames[pTo - 1].Upper) downto pDone + 1 do
      if IsTopic(pFrom, pTo, Len) then
        Exit(Len);
  Result:= 0;
end;

{ pDone = letters already looked at: the names pFrom..pTo - 1 share them }
procedure TGrouper.SearchTopics(pFrom, pTo, pDone: Integer);
begin
  if pTo - pFrom < TOPIC_LEAST then
    Exit;
  var Shared:= SharedLength(FNames[pFrom].Upper, FNames[pTo - 1].Upper);
  { the parts of the range by the next letter }
  var Starts: TArray<Integer>:= [pFrom];
  for var I:= pFrom + 1 to pTo - 1 do
    if FNames[I].Upper.Substring(Shared, 1) <> FNames[I - 1].Upper.Substring(Shared, 1) then
      Starts:= Starts + [I];
  if Length(Starts) = 1 then { the names are equal }
    Exit;
  Starts:= Starts + [pTo];
  var Len:= TopicLength(pFrom, pTo, pDone);
  if Len > 0 then
  begin
    var Better:= False;
    for var I:= 0 to High(Starts) - 1 do
      Better:= Better or (((Starts[I + 1] - Starts[I]) * PERCENT >= (pTo - pFrom) * CHILD_PERCENT) and
        (TopicLength(Starts[I], Starts[I + 1], Shared) > 0));
    if not Better then
    begin
      AddTopic(pFrom, pTo, Len);
      Exit;
    end;
  end;
  for var I:= 0 to High(Starts) - 1 do
    SearchTopics(Starts[I], Starts[I + 1], Shared);
end;

{ 'i, u' : the different lower-case prefixes of some names }
function PrefixList(const pNames: TList<TNameParts>; pFrom, pTo: Integer): string;
begin
  var List:= TStringList.Create(TDuplicates.dupIgnore, True, True);
  try
    for var I:= pFrom to pTo - 1 do
      if pNames[I].Prefix <> '' then
        List.Add(pNames[I].Prefix);
    Result:= string.Join(', ', List.ToStringArray);
  finally
    List.Free;
  end;
end;

procedure TGrouper.AddTopic(pFrom, pTo, pLength: Integer);
begin
  var Units: TArray<Integer>;
  var Word:= FNames[pFrom].Core.Substring(0, pLength);
  for var I:= pFrom to pTo - 1 do
  begin
    Units:= Units + [FNames[I].UnitIndex];
    if (Word = UpperCase(Word)) and FNames[I].EndsWord(pLength) then
      Word:= FNames[I].Core.Substring(0, pLength); { Tool reads better than TOOL }
  end;
  TArray.Sort<Integer>(Units);
  var Skipped:= PrefixList(FNames, pFrom, pTo);
  if Skipped <> '' then
    Skipped:= ' after the prefix ' + Skipped;
  if (FShared <> '') and FModel.Units[Units[0]].Name.StartsWith(FShared, True) then
    Skipped:= Skipped + ' after ' + FShared.TrimRight(['.']);
  AddArea('~' + UpperCase(Word) + '*', Word + '* units', Format('Split from folder %s (%d units) by name: the %d units whose ' +
    'name starts with %s%s.', [FFolder, FFolderUnits, Length(Units), Word, Skipped]), Units);
end;

{ ---- links }

function TGrouper.GraphOf(const pUnits: TArray<Integer>): TGraph;
begin
  Result:= Default(TGraph);
  SetLength(Result.Next, Length(pUnits));
  SetLength(Result.Loops, Length(pUnits));
  var Node:= TDictionary<Integer, Integer>.Create;
  var Sums:= TObjectList<TDictionary<Integer, Int64>>.Create;
  try
    for var U in pUnits do
    begin
      Node.Add(U, Node.Count);
      Sums.Add(TDictionary<Integer, Int64>.Create);
    end;
    for var Link in FModel.Links do
    begin
      var F, T: Integer;
      if not (Node.TryGetValue(Link.FromUnit, F) and Node.TryGetValue(Link.ToUnit, T)) then
        Continue;
      var Sum: Int64:= 0;
      Sums[F].TryGetValue(T, Sum);
      Inc(Sum, LinkWeight(Link));
      Sums[F].AddOrSetValue(T, Sum);
      Sums[T].AddOrSetValue(F, Sum);
    end;
    for var V:= 0 to High(pUnits) do
      Result.Next[V]:= SortedNeighbours(Sums[V]);
  finally
    Sums.Free;
    Node.Free;
  end;
end;

{ one group: pNodes are its numbers in pGraph, pAll holds the unit of each number }
procedure TGrouper.AddCluster(const pAll: TArray<Integer>; const pGraph: TGraph; const pNodes: TArray<Integer>);
begin
  var Units: TArray<Integer>;
  var Centre:= 0;
  var Most:= -1;
  for var Node in pNodes do
  begin
    Units:= Units + [pAll[Node]];
    var Inside:= 0;
    for var N in pGraph.Next[Node] do
      if TArray.IndexOf<Integer>(pNodes, N.Key) >= 0 then
        Inc(Inside);
    if Inside > Most then
    begin
      Most:= Inside;
      Centre:= pAll[Node];
    end;
  end;
  var Inner:= 0;
  var All:= 0;
  for var Link in FModel.Links do
  begin
    var F:= TArray.IndexOf<Integer>(Units, Link.FromUnit) >= 0;
    var T:= TArray.IndexOf<Integer>(Units, Link.ToUnit) >= 0;
    if F or T then
      Inc(All);
    if F and T then
      Inc(Inner);
  end;
  var Name:= FModel.Units[Centre].Name;
  AddArea('#' + Name, 'around ' + (if Name.StartsWith(FShared, True) then Name.Substring(Length(FShared)) else Name),
    Format('Split from folder %s (%d units) by uses and calls: %d units that are linked to each other; most linked unit: %s; ' +
    '%d %% of their links stay inside.', [FFolder, FFolderUnits, Length(Units), Name, Inner * PERCENT div All]), Units);
end;

procedure TGrouper.AddClusters(const pUnits: TArray<Integer>; pDepth: Integer);
begin
  var Graph:= GraphOf(pUnits);
  var Count: Integer;
  var Group:= Communities(Graph, Count);
  for var G:= 0 to Count - 1 do
  begin
    var Nodes, Units: TArray<Integer>;
    for var V:= 0 to High(pUnits) do
      if Group[V] = G then
      begin
        Nodes:= Nodes + [V];
        Units:= Units + [pUnits[V]];
      end;
    if Length(Units) < GROUP_LEAST then
      Continue;
    if (Length(Units) > FOLDER_MOST) and (pDepth < MAX_DEPTH) and (Count > 1) then
      AddClusters(Units, pDepth + 1)
    else
      AddCluster(pUnits, Graph, Nodes);
  end;
end;

{ ---- families }

procedure TGrouper.AddFamilies(const pUnits: TArray<Integer>; pEndings: Boolean);
begin
  var Keys:= TList<string>.Create;
  var Families:= TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  try
    for var Parts in FNames do
    begin
      if TArray.IndexOf<Integer>(pUnits, Parts.UnitIndex) < 0 then
        Continue;
      var Key:= if pEndings then EndingOf(Parts.Core, ['_', '.']) else Parts.Prefix;
      if Key = '' then
        Continue;
      var List: TList<Integer>;
      if not Families.TryGetValue(LowerCase(Key), List) then
      begin
        List:= TList<Integer>.Create;
        Families.Add(LowerCase(Key), List);
        Keys.Add(Key);
      end;
      List.Add(Parts.UnitIndex);
    end;
    for var Key in Keys do
    begin
      var Units:= Families[LowerCase(Key)].ToArray;
      if Length(Units) < GROUP_LEAST then
        Continue;
      TArray.Sort<Integer>(Units);
      var Pattern:= if pEndings then '*' + Key else Key + '*';
      AddArea('~' + Pattern, Pattern + ' units', Format('Split from folder %s (%d units) by name: %d units whose name %s with ' +
        '%s and that have no closer group.', [FFolder, FFolderUnits, Length(Units), if pEndings then 'ends' else 'starts', Key]),
        Units);
    end;
  finally
    Families.Free;
    Keys.Free;
  end;
end;

{ ---- folders }

procedure TGrouper.Split(const pUnits: TArray<Integer>);
begin
  FFolderUnits:= Length(pUnits);
  var Before:= FAreas.Count;
  ReadNames(pUnits);
  SearchTopics(0, FNames.Count, 0);  // dl:ok argument-narrows@2978 -- REVIEWED 2026-12-20 v200 SELFLINT: a name count of one project folder, far below High(Integer)
  var Linked: TArray<Integer>;
  for var U in Rest(pUnits) do
    if not FHub[U] then
      Linked:= Linked + [U];
  AddClusters(Linked, 1);
  AddFamilies(Rest(pUnits), True);
  AddFamilies(Rest(pUnits), False);
  var Others:= Rest(pUnits);
  if (FAreas.Count = Before) or ((FAreas.Count = Before + 1) and (Others = nil)) then
  begin
    { nothing found, or one group that holds them all }
    FAreas.Count:= Before;
    AddArea('', '', Format('All %d units of folder %s: neither names nor links divide them.', [Length(pUnits), FFolder]), pUnits);
  end
  else if Others <> nil then
    AddArea('~others', 'other units', Format('Split from folder %s (%d units): %s in no group of at least 3 by name or by links.',
      [FFolder, FFolderUnits, if Length(Others) = 1 then 'the one unit that is' else 'the ' + IntToStr(Length(Others)) +
      ' units that are']), Others);
end;

procedure TGrouper.GroupFolders;
begin
  var Units:= TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  var Shown:= TDictionary<string, string>.Create;       { folder in small letters -> as written }
  var Joined:= TDictionary<string, string>.Create;      { folder -> names of the small folders it took }
  var Order:= TList<string>.Create;
  try
    { every folder on the way to the root, so that a small folder finds its parent }
    var Touch: TProc<string>:=
      procedure(pFolder: string)
      begin
        while not Units.ContainsKey(LowerCase(pFolder)) do
        begin
          Units.Add(LowerCase(pFolder), TList<Integer>.Create);
          Shown.Add(LowerCase(pFolder), pFolder);
          Order.Add(LowerCase(pFolder));
          pFolder:= ParentFolder(pFolder);
        end;
      end;
    for var U:= 0 to High(FModel.Units) do
    begin
      var Folder:= FolderOf(FModel.Units[U].RelPath);
      Touch(Folder);
      Units[LowerCase(Folder)].Add(U);
    end;
    { deepest first }
    Order.Sort(TComparer<string>.Construct(
      function(const pLeft, pRight: string): Integer
      begin
        Result:= pRight.CountChar('/') - pLeft.CountChar('/');
        if Result = 0 then
          Result:= Ord(pLeft = ROOT_FOLDER) - Ord(pRight = ROOT_FOLDER);
        if Result = 0 then
          Result:= CompareStr(pLeft, pRight);
      end));
    for var Folder in Order do
    begin
      var List:= Units[Folder];
      if (List.Count = 0) or (List.Count >= FOLDER_LEAST) or (Folder = ROOT_FOLDER) then
        Continue;
      var Parent:= ParentFolder(Folder);
      Units[Parent].AddRange(List);
      List.Clear;
      var Names:= '';
      Joined.TryGetValue(Parent, Names);
      Joined.AddOrSetValue(Parent, Names + (if Names = '' then '' else ', ') + Shown[Folder]);
    end;
    for var Folder in Order do
    begin
      var List:= Units[Folder].ToArray;
      if List = nil then
        Continue;
      TArray.Sort<Integer>(List);
      FFolder:= Shown[Folder];
      if Length(List) > FOLDER_MOST then
      begin
        Split(List);
        Continue;
      end;
      var Rule:= if Folder = ROOT_FOLDER then 'The units in the project folder.' else 'The units in folder ' + FFolder + '.';
      var Small:= '';
      if Joined.TryGetValue(Folder, Small) then
        Rule:= Rule + ' With the units of its folders that hold fewer than 3: ' + Small + '.';
      AddArea('', '', Rule, List);
    end;
  finally
    Order.Free;
    Joined.Free;
    Shown.Free;
    Units.Free;
  end;
end;

{ 'sql: Grid* units', and 'sql' for a whole folder. Two folders with one label show one folder more, until the labels differ }
procedure TGrouper.MakeNamesUnique;
const
  ROOT_LABEL = ' (project folder)';
begin
  var Levels:= TDictionary<string, Integer>.Create;  { folder -> how many of its folders the label shows }
  var Owner:= TDictionary<string, string>.Create;    { label in small letters -> folder }
  try
    var RootLabel:= FModel.Project;
    for var Area in FAreas do
      Levels.AddOrSetValue(Area.Folder, 1);
    var LabelOf: TFunc<string, string>:=
      function(pFolder: string): string
      begin
        var Parts:= pFolder.Split(['/']);
        Result:= if pFolder = ROOT_FOLDER then RootLabel
          else string.Join('/', Copy(Parts, Length(Parts) - Levels[pFolder], Levels[pFolder]));
      end;
    var Again: Boolean;
    repeat
      Again:= False;
      Owner.Clear;
      for var Area in FAreas do
      begin
        var Other: string;
        if not Owner.TryGetValue(LowerCase(LabelOf(Area.Folder)), Other) then
          Owner.Add(LowerCase(LabelOf(Area.Folder)), Area.Folder)
        else if Other <> Area.Folder then
        begin
          for var Folder in TArray<string>.Create(Other, Area.Folder) do
            if Folder = ROOT_FOLDER then
              RootLabel:= FModel.Project + ROOT_LABEL
            else if Levels[Folder] <= Folder.CountChar('/') then
              Levels[Folder]:= Levels[Folder] + 1;
          Again:= True;
          Break;
        end;
      end;
    until not Again;
    for var A:= 0 to FAreas.Count - 1 do
    begin
      var Area:= FAreas[A];
      Area.Name:= LabelOf(Area.Folder) + (if Area.Name = '' then '' else ': ' + Area.Name);
      FAreas[A]:= Area;
    end;
  finally
    Owner.Free;
    Levels.Free;
  end;
end;
function TGrouper.Run: TArray<TExplorerArea>;
begin
  FindHubs;
  GroupFolders;
  FAreas.Sort(TComparer<TExplorerArea>.Construct(
    function(const pLeft, pRight: TExplorerArea): Integer
    begin
      Result:= CompareStr(pLeft.Id, pRight.Id);
    end));
  MakeNamesUnique;
  Result:= FAreas.ToArray;
end;

procedure GroupUnits(var pModel: TExplorerModel);
begin
  var Grouper:= TGrouper.Create(pModel);
  try
    pModel.Areas:= Grouper.Run;
  finally
    Grouper.Free;
  end;
  for var A:= 0 to High(pModel.Areas) do
    for var U in pModel.Areas[A].Units do
      pModel.Units[U].Area:= A;
end;

end.
