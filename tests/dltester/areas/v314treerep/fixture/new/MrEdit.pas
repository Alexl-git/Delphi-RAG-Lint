unit MrEdit;

interface

procedure Fresh;
procedure Go;

implementation

uses
  LibA, MrTools;

procedure Fresh;
begin
  Pick(9); // new_call
end;

procedure Go;
begin
  Rest;
  Twice(4);
  Pick(1); // moved_line
  Twice(5);
end;

end.
