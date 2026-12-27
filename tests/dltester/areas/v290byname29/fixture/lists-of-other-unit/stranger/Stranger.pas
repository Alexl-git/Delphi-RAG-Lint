unit Stranger;

interface

uses
  System.Generics.Collections, Types;

function GroupsOf(const AParts: TArray<TPart>): TArray<TGroup>;

implementation

function GroupsOf(const AParts: TArray<TPart>): TArray<TGroup>;
var
  Found: TList<Integer>;
  I: Integer;
  Group: TGroup;
begin
  Result:= nil;
  Found:= TList<Integer>.Create;
  try
    for I:= 0 to High(AParts) do
      Found.Add(I + 1);
    Group.Items:= Found.ToArray;
    Result:= Result + [Group];
  finally
    Found.Free;
  end;
end;

end.
