unit AfMissing;

interface

uses
  AfUsed, Missing.Kit;

type
  TNode = class
    function Go(const T: WideString; Flags: Integer): Integer;
  end;

function Draw(N: TNode; const T: WideString; Len: Integer; Flags: Integer): Integer; overload;
function Draw(N: TNode; T: PWideChar; Len: Integer; Flags: Integer): Integer; overload;
function Pick(X: Double): Integer; overload;

implementation

function Draw(N: TNode; const T: WideString; Len: Integer; Flags: Integer): Integer;
begin
  Result:= Draw(N, PWideChar(T), Len, Flags and not 4); { PLAINCALL }
end;

function Draw(N: TNode; T: PWideChar; Len: Integer; Flags: Integer): Integer;
begin
  Result:= 26;
end;

function Pick(X: Double): Integer;
begin
  Result:= 3;
end;

function TNode.Go(const T: WideString; Flags: Integer): Integer;
begin
  Result:= Draw(Self, PWideChar(T), 1, Flags and not 4); { METHODCALL }
  Pick(1); { PICKCALL }
end;

end.
