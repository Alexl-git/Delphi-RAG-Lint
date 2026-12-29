unit Helpers;

interface

type
  TArray = class
    class function Join(const AText: string): string; static;
  end;

implementation

class function TArray.Join(const AText: string): string;
begin
  Result:= AText;
end;

end.
