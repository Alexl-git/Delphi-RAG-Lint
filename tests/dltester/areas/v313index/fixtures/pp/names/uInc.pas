unit uInc;
interface
uses uK;
function Second: string;
implementation
const
  TEXT_OF: string =
{$I cond.inc}
function Second: string;
begin
  Result := TEXT_OF;
end;
end.
