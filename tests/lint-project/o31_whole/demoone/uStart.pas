unit uStart; // OK duplicate-unit-on-search-path

interface

procedure Start;

implementation

procedure Start;
begin
  Halt(3);
end;

end.
