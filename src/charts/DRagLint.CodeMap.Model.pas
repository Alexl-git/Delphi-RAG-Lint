unit DRagLint.CodeMap.Model;

{ drag-lint 2.9 -- a code map: the units, types, routines and fields a person put together, with groups and notes. Pure: no
  file, no index. What is NOT here on purpose: links (they are read from the index at every show) and paths. }

interface

uses
  System.SysUtils;

type
  /// <summary>A request on a code map that cannot be done; the message is for the person who asked.</summary>
  ECodeMap = class(Exception);
  /// <summary>A name that does not stand for exactly one node or one symbol.</summary>
  ECodeMapName = class(ECodeMap);

  /// <summary>One entry of a map.</summary>
  TCodeMapNode = record
    /// <summary>The qualified name; an overload carries its parameter types: `Unit.Class.Method(Integer)`.</summary>
    Name: string;
    /// <summary>The kind the index gave when the node was added: unit, class, method ...</summary>
    Kind: string;
    /// <summary>The group; '' = in none.</summary>
    Group: string;
    /// <summary>A note of the person; '' = none.</summary>
    Note: string;
    /// <summary>True when X and Y hold a position.</summary>
    Placed: Boolean;
    /// <summary>The left edge on the page, in page units.</summary>
    X: Integer;
    /// <summary>The top edge on the page, in page units.</summary>
    Y: Integer;
  end;

  /// <summary>A map held in memory.</summary>
  /// <remarks>The nodes are always in the order of their names, so a stored map does not depend on the order of the work
  /// and two versions of it compare well. Not thread-safe.</remarks>
  TCodeMap = class
  strict private
    FNodes: TArray<TCodeMapNode>;
    FNote: string;
    function IndexOf(const pName: string): Integer;
    procedure SortNodes;
  public
    /// <summary>The nodes by name.</summary>
    property Nodes: TArray<TCodeMapNode> read FNodes;
    /// <summary>The note on the whole map; '' = none.</summary>
    property Note: string read FNote write FNote;
    /// <summary>Adds a node.</summary>
    /// <param name="pNode">The node; its Name must not be empty.</param>
    /// <returns>False when a node of that name (any case) is there already; the map is then unchanged.</returns>
    function Add(const pNode: TCodeMapNode): Boolean;
    /// <summary>Whether a node of exactly that name (any case) is on the map.</summary>
    /// <param name="pName">The full name of a node.</param>
    /// <returns>True when it is.</returns>
    function Has(const pName: string): Boolean;
    /// <summary>The node a typed name means.</summary>
    /// <param name="pTyped">The full name, the name without its parameter types, or the last parts of it (`Class.Method`).</param>
    /// <returns>The full name of the node.</returns>
    /// <exception cref="ECodeMapName">No node, or more than one, fits; the message lists the choices.</exception>
    function NodeNamed(const pTyped: string): string;
    /// <summary>Takes a node off the map.</summary>
    /// <param name="pName">Its full name; nothing happens when it is not there.</param>
    procedure Remove(const pName: string);
    /// <summary>Puts a node into a group.</summary>
    /// <param name="pName">Its full name; nothing happens when it is not there.</param>
    /// <param name="pGroup">The group; '' takes the node out of its group.</param>
    procedure SetGroup(const pName, pGroup: string);
    /// <summary>Writes the note of a node.</summary>
    /// <param name="pName">Its full name; nothing happens when it is not there.</param>
    /// <param name="pNote">The text; '' removes the note.</param>
    procedure SetNote(const pName, pNote: string);
    /// <summary>The groups that have a node.</summary>
    /// <returns>Their names in order; a name that differs in case only is a group of its own.</returns>
    function Groups: TArray<string>;
  end;

/// <summary>The order of names in maps and answers: by the text without case, then by the text.</summary>
/// <param name="pA">One name.</param>
/// <param name="pB">The other name.</param>
/// <returns>Below 0, 0 or above 0, as CompareStr. It does not depend on the language of Windows.</returns>
function CompareNames(const pA, pB: string): Integer;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults;

function CompareNames(const pA, pB: string): Integer;
begin
  Result:= CompareStr(pA.ToLowerInvariant, pB.ToLowerInvariant);
  if Result = 0 then Result:= CompareStr(pA, pB);
end;

function WithoutParams(const pName: string): string;
begin
  Result:= pName.Split(['('])[0];
end;

function TCodeMap.IndexOf(const pName: string): Integer;
begin
  for var I: Integer:= 0 to High(FNodes) do
    if SameText(FNodes[I].Name, pName) then Exit(I);
  Result:= -1;
end;

procedure TCodeMap.SortNodes;
begin
  TArray.Sort<TCodeMapNode>(FNodes, TComparer<TCodeMapNode>.Construct(
    function(const pA, pB: TCodeMapNode): Integer
    begin
      Result:= CompareNames(pA.Name, pB.Name);
    end));
end;

function TCodeMap.Add(const pNode: TCodeMapNode): Boolean;
begin
  Result:= IndexOf(pNode.Name) < 0;
  if not Result then Exit;
  FNodes:= FNodes + [pNode];
  SortNodes;
end;

function TCodeMap.Has(const pName: string): Boolean;
begin
  Result:= IndexOf(pName) >= 0;
end;

function TCodeMap.NodeNamed(const pTyped: string): string;
begin
  var At: Integer:= IndexOf(pTyped);
  if At >= 0 then Exit(FNodes[At].Name);
  var Fits: TArray<string>:= nil;
  for var Node: TCodeMapNode in FNodes do
    if SameText(WithoutParams(Node.Name), pTyped) then Fits:= Fits + [Node.Name];
  if Fits = nil then
    for var Node: TCodeMapNode in FNodes do
      if Node.Name.EndsWith('.' + pTyped, {IgnoreCase=}True) or WithoutParams(Node.Name).EndsWith('.' + pTyped, {IgnoreCase=}True) then
        Fits:= Fits + [Node.Name];
  if Fits = nil then raise ECodeMapName.Create('not on the map: ' + pTyped);
  if Length(Fits) > 1 then raise ECodeMapName.CreateFmt('%s fits %d nodes; name one: %s', [pTyped, Length(Fits), string.Join('; ', Fits)]);
  Result:= Fits[0];
end;

procedure TCodeMap.Remove(const pName: string);
begin
  var At: Integer:= IndexOf(pName);
  if At >= 0 then Delete(FNodes, At, 1);
end;

procedure TCodeMap.SetGroup(const pName, pGroup: string);
begin
  var At: Integer:= IndexOf(pName);
  if At >= 0 then FNodes[At].Group:= pGroup;
end;

procedure TCodeMap.SetNote(const pName, pNote: string);
begin
  var At: Integer:= IndexOf(pName);
  if At >= 0 then FNodes[At].Note:= pNote;
end;

function TCodeMap.Groups: TArray<string>;
begin
  Result:= nil;
  for var Node: TCodeMapNode in FNodes do
    if (Node.Group <> '') and not TArray.Contains<string>(Result, Node.Group) then Result:= Result + [Node.Group];
  TArray.Sort<string>(Result, TComparer<string>.Construct(CompareNames));
end;

end.