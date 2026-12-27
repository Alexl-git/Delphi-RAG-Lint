unit uRegex;

interface

function CountNumbers(const ALines: array of string): Integer;
function CountNames(const ALines: array of string; const AName: string): Integer;
function IsVersion(const AText: string): Boolean;
function CheckVersion(const AText: string): Boolean;

implementation

uses
  System.RegularExpressions;

function IsNumber(const AText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(AText, '^\d+$'); // HIT
end;

function HasName(const AText, AName: string): Boolean;
begin
  Result:= TRegEx.IsMatch(AText, '\b' + TRegEx.Escape(AName) + '\b');
end;

function IsVersion(const AText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(AText, '^\d+\.\d+$');
end;

function CheckVersion(const AText: string): Boolean;
begin
  Result:= IsVersion(AText);
end;

function CountNumbers(const ALines: array of string): Integer;
begin
  Result:= 0;
  for var LLine: string in ALines do
    if IsNumber(LLine) then Inc(Result);
end;

function CountNames(const ALines: array of string; const AName: string): Integer;
begin
  Result:= 0;
  for var LLine: string in ALines do
    if HasName(LLine, AName) then Inc(Result);
end;

end.
