unit MrUser;

interface

uses LibA, MrKinds, MrKindsTwo;

var
  Tone: TTone; // alias_twice
  Moved: TMoved; // alias_moved

procedure Lay(pValue: Int64); overload;
procedure Lay(const pValue: string); overload;
procedure Work(pValue: Int64); overload;
procedure Send(pFirst: Integer; pSecond: Integer = 0; pThird: Integer = 0); overload;
procedure Send(pFirst: Integer; pText: string; pThird: Integer = 0); overload;
procedure Work(const pValue: string); overload;

implementation

procedure Lay(pValue: Int64);
begin
end;

procedure Lay(const pValue: string);
begin
end;

procedure Work(const pValue: string);
begin
  Lay(pValue); // twin_new
end;

procedure Work(pValue: Int64);
begin
  Lay(pValue); // twin_old
end;

procedure Send(pFirst: Integer; pSecond: Integer = 0; pThird: Integer = 0);
begin
end;

procedure Send(pFirst: Integer; pText: string; pThird: Integer = 0);
begin
end;

procedure Posted;
begin
  Send(1, 'x'); // more_arguments
end;

procedure Spread;
var
  Spot: TSpot;
begin
  with Spot do
    Size:= 1; // own_type
end;

end.
