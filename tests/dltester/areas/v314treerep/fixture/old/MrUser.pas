unit MrUser;

interface

uses LibA, MrKinds;

var
  Tone: TTone; // alias_twice
  Moved: TMoved; // alias_moved

procedure Lay(pValue: Int64); overload;
procedure Work(pValue: Int64); overload;
procedure Send(pFirst: Integer; pSecond: Integer = 0; pThird: Integer = 0); overload;

implementation

procedure Lay(pValue: Int64);
begin
end;

procedure Work(pValue: Int64);
begin
  Lay(pValue); // twin_old
end;

procedure Send(pFirst: Integer; pSecond: Integer = 0; pThird: Integer = 0);
begin
end;

procedure Posted;
begin
  Send(1); // more_arguments
end;

procedure Spread;
var
  Spot: TSpot;
begin
  with Spot do
    Size:= 1; // own_type
end;

end.
