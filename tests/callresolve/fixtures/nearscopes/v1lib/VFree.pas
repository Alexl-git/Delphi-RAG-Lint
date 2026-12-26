unit VFree;

interface

procedure Hide(ALevel: Integer);

const
  Zed = 33;

var
  GLevel: Integer;

implementation

procedure Hide(ALevel: Integer);
begin
  GLevel:= ALevel;
end;

end.
