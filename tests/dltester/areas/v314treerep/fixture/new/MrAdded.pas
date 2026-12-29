unit MrAdded;

interface

procedure Go;

implementation

uses
  LibA, LibC;

procedure Go;
begin
  Weigh(1); // added_unit
end;

end.
