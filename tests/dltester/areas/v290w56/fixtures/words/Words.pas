unit Words;
interface
uses System.SysUtils;
var
  GCount: Integer;
function EPlain(A: Boolean): string;
function EFalse(A: Boolean): string;
function MWords(A: Boolean): string;
function MAsked(A, AWords: Boolean): string;
function MCaller(A: Boolean): string;
function GAlso(A: Boolean): string;
procedure GOwnList;
implementation
function EPlain(A: Boolean): string;
begin
  Result:= BoolToStr(A);
end;
function EFalse(A: Boolean): string;
begin
  Result:= BoolToStr(A, False);
end;
function MWords(A: Boolean): string;
begin
  Result:= BoolToStr(A, True);
end;
function MAsked(A, AWords: Boolean): string;
begin
  Result:= BoolToStr(A, AWords);
end;
function MCaller(A: Boolean): string;
begin
  Result:= MWords(not A);
end;
function GAlso(A: Boolean): string;
begin
  GCount:= GCount + 1;
  Result:= BoolToStr(A, True);
end;
procedure GOwnList;
begin
  TrueBoolStrs:= ['yes'];
end;
end.
