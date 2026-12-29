unit uUse;
interface
uses uCol;
function Show(const c: TCol): Integer;
implementation
function Show(const c: TCol): Integer;
begin
  Result := 0;
  if c.Len.HasValue then
    Result := c.Len.Value + c.Len.GetValueOrDefault(0);
  if c.Plain.Go then
    Inc(Result);
end;
end.
