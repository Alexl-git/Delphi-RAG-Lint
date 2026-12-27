// index-possibly-out-of-range: 0
unit Main;

{ GroupsOf collects valid indexes in Types; that of the stranger goes one too far }

interface

uses
  Types;

procedure Show(const AParts: TArray<TPart>);

implementation

procedure Show(const AParts: TArray<TPart>);
var
  Group: TGroup;
  I: Integer;
begin
  for Group in GroupsOf(AParts) do
    for I in Group.Items do
      Writeln(AParts[I].Title);
end;

end.
