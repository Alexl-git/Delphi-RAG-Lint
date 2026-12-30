unit MrFunc;

interface

procedure Go;

implementation

uses
  LibA, MrTools;

procedure Go;
begin
  Pick(1); // new_function
  Twice(2); // same_function
end;

end.
