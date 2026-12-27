unit UseText;
interface
uses
  System.SysUtils;
function Head(const S: string): string;
implementation
function Head(const S: string): string;
begin
  Result:= S.Substring(1);
  Result:= Result.Substring(1, 2);
end;
end.
