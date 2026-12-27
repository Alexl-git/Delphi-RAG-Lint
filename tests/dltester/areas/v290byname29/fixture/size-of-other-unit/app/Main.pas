// index-possibly-out-of-range: 0
unit Main;

{ LockOf makes one element per line in Types and none in the stranger }

interface

uses
  System.Classes, Types;

procedure Show(ALines: TStringList);

implementation

procedure Show(ALines: TStringList);
var
  Locks: TArray<Boolean>;
  I: Integer;
begin
  Locks:= LockOf(ALines);
  for I:= 0 to ALines.Count - 1 do Writeln(Locks[I]);
end;

end.
