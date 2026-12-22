unit ExtCases;

{ SQLLIKE23. The literal of an external clause is a library or entry name the API fixes: never repeated-string-literal. }

interface

function ApiOne: Integer; stdcall;
function ApiTwo: Integer; stdcall;
function ApiThree: Integer; stdcall;
function ApiFour: Integer; stdcall;
function ApiFive: Integer; stdcall;
procedure Typed;

implementation

function ApiOne: Integer; stdcall; external 'kernel32.dll' name 'GetTickCount';
function ApiTwo: Integer; stdcall; external 'kernel32.dll' name 'GetTickCount';
function ApiThree: Integer; stdcall; external 'kernel32.dll' name 'GetTickCount';
function ApiFour: Integer; stdcall; external 'kernel32.dll'
  name 'GetTickCount';
function ApiFive: Integer; stdcall; external
  'kernel32.dll' name 'GetTickCount';

procedure Typed;
var
  S: string;
begin
  S:= 'plain repeated text';
  S:= 'plain repeated text';
  S:= 'plain repeated text';
  S:= 'plain repeated text';
  S:= 'plain repeated text';
end;

end.
