unit uNumNan;

interface

implementation

uses
  System.SysUtils, System.Math;

procedure Bad(X: Double);
begin
  if X = NaN then Exit;                { equal-bad }
  if X <> System.Math.NaN then Exit;   { unequal-bad }
  if Double.NaN > X then Exit;         { less-bad }
  if SameValue(X, NaN) then Exit;      { samevalue-bad }
  if (X > 1) and (X = -NaN) then Exit; { sign-bad }
end;

procedure Good(X: Double);
begin
  X := NaN;
  if IsNan(X) then Exit;
  if X = Infinity then Exit;
  if Double.IsNan(X) then Exit;
end;

procedure Own(X: Double);
const
  NanText = 'nan';
begin
  if X.ToString = NanText then Exit;
end;

end.