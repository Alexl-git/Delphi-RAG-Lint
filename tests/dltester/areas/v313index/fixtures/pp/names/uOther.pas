unit uOther;
interface
uses uK;
function Third: string;
implementation
const
  TEXT_OF: string =
{$I cond.inc}
function Third: string;
begin
  Result := TEXT_OF;
end;
end.
