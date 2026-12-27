unit System.RegularExpressions;

{ A small stand-in for the RTL unit: the test needs the names only. }

interface

type
  TRegEx = record
  public
    constructor Create(const APattern: string);
    function IsMatch(const AInput: string): Boolean; overload;
    class function IsMatch(const AInput, APattern: string): Boolean; overload; static;
    class function Escape(const AText: string): string; static;
  end;

implementation

constructor TRegEx.Create(const APattern: string);
begin
end;

function TRegEx.IsMatch(const AInput: string): Boolean;
begin
  Result:= AInput <> '';
end;

class function TRegEx.IsMatch(const AInput, APattern: string): Boolean;
begin
  Result:= AInput = APattern;
end;

class function TRegEx.Escape(const AText: string): string;
begin
  Result:= AText;
end;

end.
