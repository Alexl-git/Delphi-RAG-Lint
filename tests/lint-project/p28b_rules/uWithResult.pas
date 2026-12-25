unit uWithResult;

interface

uses
  Winapi.CommCtrl;

function MakeSpan(pFrom, pTo: Integer): TTVItem;
function Forgotten(pFrom: Integer): Integer;

implementation

function MakeSpan(pFrom, pTo: Integer): TTVItem;
begin
  with Result do
  begin
    mask := pFrom;
    state := pTo;
  end;
end;

function Forgotten(pFrom: Integer): Integer; // HIT
begin
  if pFrom > 3 then
    Writeln(pFrom);
end;

end.
