unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

function Limit: Integer;
begin
  Writeln('limit');
  Result:= 9;
end;

procedure One(I: Integer; S: Single; W: Int64; C: Cardinal; Hi: Integer);
begin
  Writeln((I >= 1) and (I <= Hi), (S >= 0.1) and (S <= 0.7), (W >= 0) and (W <= 5000000000), (C >= 1) and (C <= 4294967295));
  Writeln((I >= 1) and (I <= Limit));
end;

procedure Run;
begin
  One(0, 0.1, 0, 0, 5);
  One(5, 0.7, 5000000000, 4294967295, 5);
  One(MaxInt, 0.70001, 5000000001, 1, Low(Integer));
end;

end.
