unit XrfStr;

{ Plays the RTL string helper: same-arity overloads told apart by parameter type only. }

interface

type
  TXrfText = class
  public
    class function Join(const Separator: string; const Values: array of const): string; overload; static;
    class function Join(const Separator: string; const Values: array of string): string; overload; static;
    class function Join(const Separator: string; const Values: IEnumerable<string>): string; overload; static;
    function IndexOf(Value: Char): Integer; overload;
    function IndexOf(const Value: string): Integer; overload;
  end;

implementation

class function TXrfText.Join(const Separator: string; const Values: array of const): string;
begin
  Result:= Separator;
end;

class function TXrfText.Join(const Separator: string; const Values: array of string): string;
begin
  Result:= Separator;
end;

class function TXrfText.Join(const Separator: string; const Values: IEnumerable<string>): string;
begin
  Result:= Separator;
end;

function TXrfText.IndexOf(Value: Char): Integer;
begin
  Result:= Ord(Value);
end;

function TXrfText.IndexOf(const Value: string): Integer;
begin
  Result:= Length(Value);
end;

end.
