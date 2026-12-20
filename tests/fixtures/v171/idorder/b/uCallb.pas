unit uCallb;

interface

procedure Callb;

implementation

procedure Shared; forward;

procedure Shared;
begin
end;

procedure Callb;
begin
  Shared;
end;

end.
