unit keep;
{ FPFIX24-1: the rule fires on a LOCAL dataset only (a parameter belongs to the caller), so the decline is
  a local whose Close sits in a nested statement: the fixer cannot move a conditional Close into a finally. }
interface
uses
  Data.DB;
implementation
procedure P;
var
  Q: TDataSet;
begin
  Q:= TDataSet.Create(nil);
  Q.Open;
  Q.First;
  if Q.IsEmpty then Q.Close;
end;
end.
