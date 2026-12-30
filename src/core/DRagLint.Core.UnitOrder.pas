unit DRagLint.Core.UnitOrder;

{ drag-lint 2.14 -- lane STARTEND314: THE unit order of a program, in one place. init-order-hazard, finalization-after-dependency,
  happens-before and run-order all ask this walk; they differ only in where the uses clauses come from. }

interface

uses
  System.SysUtils;

type
  /// <summary>One unit at its place in the initialization order.</summary>
  TPlacedUnit = record
    /// <summary>The unit's key, as the caller names it.</summary>
    Key: string;
    /// <summary>The entry of the program's uses clause whose visit placed the unit.</summary>
    Root: string;
  end;

/// <summary>The order in which a program initializes its units: a depth-first walk from the program's uses clause, each unit
/// after the units it uses.</summary>
/// <param name="pRoots">The keys of the program's uses clause, in source order.</param>
/// <param name="pKnown">False for a name that has no place (not in the index, for example); it is left out.</param>
/// <param name="pUsesOf">The keys a unit uses: interface clause first, then implementation clause, each in source order.</param>
/// <returns>First initialized first. Finalization runs in the reverse order.</returns>
/// <remarks>A unit that is being visited already is skipped; that decides the order inside a cycle. Pure; calls both functions on the
/// calling thread. The walk recurses once per level of the uses graph.</remarks>
function UnitRunOrder(const pRoots: TArray<string>; const pKnown: TFunc<string, Boolean>;
  const pUsesOf: TFunc<string, TArray<string>>): TArray<TPlacedUnit>;

implementation

uses
  System.Generics.Collections;

type
  { One walk. }
  TOrderVisitor = class
  strict private
    FKnown: TFunc<string, Boolean>;
    FUsesOf: TFunc<string, TArray<string>>;
    FVisited: TDictionary<string, Boolean>;
    FPlaced: TList<TPlacedUnit>;
    procedure Visit(const pKey, pRoot: string);
  public
    constructor Create(const pKnown: TFunc<string, Boolean>; const pUsesOf: TFunc<string, TArray<string>>);
    destructor Destroy; override;
    function Run(const pRoots: TArray<string>): TArray<TPlacedUnit>;
  end;

constructor TOrderVisitor.Create(const pKnown: TFunc<string, Boolean>; const pUsesOf: TFunc<string, TArray<string>>);
begin
  inherited Create;
  FKnown:= pKnown;
  FUsesOf:= pUsesOf;
  FVisited:= TDictionary<string, Boolean>.Create;
  FPlaced:= TList<TPlacedUnit>.Create;
end;

destructor TOrderVisitor.Destroy;
begin
  FPlaced.Free;
  FVisited.Free;
  inherited Destroy;
end;

procedure TOrderVisitor.Visit(const pKey, pRoot: string);
var
  Placed: TPlacedUnit;
begin
  if FVisited.ContainsKey(pKey) or not FKnown(pKey) then Exit;
  FVisited.Add(pKey, True);
  for var Used: string in FUsesOf(pKey) do Visit(Used, pRoot);
  Placed.Key:= pKey;
  Placed.Root:= pRoot;
  FPlaced.Add(Placed);
end;

function TOrderVisitor.Run(const pRoots: TArray<string>): TArray<TPlacedUnit>;
begin
  for var Root: string in pRoots do Visit(Root, Root);
  Result:= FPlaced.ToArray;
end;

function UnitRunOrder(const pRoots: TArray<string>; const pKnown: TFunc<string, Boolean>;
  const pUsesOf: TFunc<string, TArray<string>>): TArray<TPlacedUnit>;
begin
  var Visitor: TOrderVisitor:= TOrderVisitor.Create(pKnown, pUsesOf);
  try
    Result:= Visitor.Run(pRoots);
  finally
    Visitor.Free;
  end;
end;

end.
