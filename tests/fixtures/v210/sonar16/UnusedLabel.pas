unit UnusedLabel;

interface

procedure Probe;

implementation

procedure Foo;
begin
end;

procedure Probe;
label
  Used, Never; // FIRE
begin
  Foo;
  goto Used;
Used:
  Foo;
end;

end.
