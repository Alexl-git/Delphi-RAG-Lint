unit uBase;

{ First in the program and a user of the four others: it initializes last and is finalized first. }

interface

var
  GItems: TObject;
  GEnded: Boolean = False;

function CountItems: Integer;
function HasEnded: Boolean;

implementation

uses
  System.SysUtils, uPartA, uPartB, uPartC, uPartD;

function CountItems: Integer;
begin
  Result:= GItems.GetHashCode;
end;

function HasEnded: Boolean;
begin
  Result:= GEnded;
end;

initialization

finalization
  GEnded:= True;
  FreeAndNil(GItems);
end.
