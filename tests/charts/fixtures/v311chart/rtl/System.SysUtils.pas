unit System.SysUtils;

{ stands for the unit of the RTL when its sources are in the index; it is never compiled }

interface

uses
  FireDAC.Comp.Client;

function Format(const pText: string; const pArgs: array of const): string;
function SameText(const pA, pB: string): Boolean;
function Trim(const pText: string): string;
function UpperCase(const pText: string): string;
procedure RunNow(const pQuery: TFDQuery);

implementation

function UpperCase(const pText: string): string;
begin
  Result:= pText;
  if Result = '' then
    Exit;
  Result[1]:= UpCase(Result[1]);
end;

function Trim(const pText: string): string;
begin
  if pText = '' then
    Exit('');
  Result:= Copy(pText, 1, Length(pText));
end;

function SameText(const pA, pB: string): Boolean;
begin
  Result:= False;
  if Length(pA) <> Length(pB) then
    Exit;
  Result:= UpperCase(pA) = UpperCase(pB);
end;

function Format(const pText: string; const pArgs: array of const): string;
begin
  if Length(pArgs) = 0 then
    Exit(Trim(pText));
  Result:= pText;
end;

procedure RunNow(const pQuery: TFDQuery);
begin
  if pQuery.Active then
    pQuery.Close;
  pQuery.ExecSQL;
end;

end.
