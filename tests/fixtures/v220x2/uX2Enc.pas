unit uX2Enc;

interface

type
  TX2Enc = class
  public
    function GetBytes(const S: string): Integer; overload;
    function GetBytes(const Chars: array of Char): Integer; overload;
    function GetBytes(const C: Char): Integer; overload;
    function Put(const S: string): Integer; overload;
    function Put(const S: AnsiString): Integer; overload;
    function Take(const S: string): Integer; overload;
    function Take(const V: Variant): Integer; overload;
  end;

implementation

function TX2Enc.GetBytes(const S: string): Integer;
begin
  Result:= 1;
end;

function TX2Enc.GetBytes(const Chars: array of Char): Integer;
begin
  Result:= 2;
end;

function TX2Enc.GetBytes(const C: Char): Integer;
begin
  Result:= 3;
end;

function TX2Enc.Put(const S: string): Integer;
begin
  Result:= 4;
end;

function TX2Enc.Put(const S: AnsiString): Integer;
begin
  Result:= 5;
end;

function TX2Enc.Take(const S: string): Integer;
begin
  Result:= 6;
end;

function TX2Enc.Take(const V: Variant): Integer;
begin
  Result:= 7;
end;

end.
