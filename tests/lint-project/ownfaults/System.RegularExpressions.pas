unit System.RegularExpressions;

{ A small stand-in for the RTL unit: the test needs the names only. }

interface

type
  TRegEx = record
  public
    class function IsMatch(const AInput, APattern: string): Boolean; static;
    class function Escape(const AText: string): string; static;
  end;

implementation

class function TRegEx.IsMatch(const AInput, APattern: string): Boolean;
begin
  Result:= AInput = APattern;
end;

class function TRegEx.Escape(const AText: string): string;
begin
  Result:= AText;
end;

end.
