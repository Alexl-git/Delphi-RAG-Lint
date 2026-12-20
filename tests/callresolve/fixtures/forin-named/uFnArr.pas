unit uFnArr;
{ DLTester DLT.CR.ForinNamedIterable: arrays whose names are the three implied members. The
  compiler enumerates an array itself, so all nine implied refs bind the intrinsic. }
interface
type
  TFnArrHost = class
    Current: TArray<Integer>;
    MoveNext: TArray<Integer>;
    GetEnumerator: TArray<Integer>;
    procedure Walk;
  end;
procedure RunArr;
implementation
procedure TFnArrHost.Walk;
var X: Integer;
begin
  for X in Current do
    if X > 0 then Exit;
  for X in MoveNext do
    if X > 0 then Exit;
  for X in GetEnumerator do
    if X > 0 then Exit;
end;
procedure RunArr;
begin
  TFnArrHost.Create.Walk;
end;
end.
