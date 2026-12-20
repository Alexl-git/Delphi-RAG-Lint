unit uFiUse;
{ DLTester DLT.CR.ForinEnumeratorRefs: the for-in sites. }
interface
procedure Run;
implementation
uses uFiBag;
procedure Run;
var B: TFiBag; X: Integer; S: string; C: Char;
begin
  B:= TFiBag.Create;
  for X in B do
    if X > 0 then Exit;
  for C in S do
    if C = 'a' then Exit;
end;
end.
