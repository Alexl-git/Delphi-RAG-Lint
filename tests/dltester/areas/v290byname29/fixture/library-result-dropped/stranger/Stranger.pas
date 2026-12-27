unit Stranger;

interface

function Format(const AText: string): Boolean;

implementation

function Format(const AText: string): Boolean;
begin
  Result:= AText = '';
end;

end.
