// argument-narrows: 1
unit Main;

{ TTotal is a 64 bit number in Types and a small one in the stranger. }

interface

uses
  Types;

procedure Prepare(pTotal: TTotal);

implementation

procedure Prepare(pTotal: TTotal);
begin
  Reserve(pTotal);
end;

end.
