unit Basic;

interface

implementation

uses
  System.SysUtils;

procedure Run(const A, B: string);
begin
  if CompareStr(A, B) = 1 then Exit;
  if CompareText(A, B) <> -1 then Exit;
  if StrComp(PChar(A), PChar(B)) = -1 then Exit; { a note }
  if CompareStr(A, B) = 0 then Exit;
end;

end.
