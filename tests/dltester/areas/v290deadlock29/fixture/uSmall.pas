unit uSmall;

interface

procedure Small;

implementation

uses
  uLocks;

{ No use of a variable: nothing is missing in the index all the same. }
procedure Small;
begin
  SetHandlers;
end;

end.
