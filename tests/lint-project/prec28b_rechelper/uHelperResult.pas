unit uHelperResult;

{ function-result-not-set: a routine of a record helper called on Result, and a with block over it, set it (PREC28-B). }

interface

uses
  uLibArea;

function ByHelper: TLibArea;
function ByWith: TLibArea;
function Forgotten: TLibArea;

implementation

function ByHelper: TLibArea;
begin
  Result.Init(1, 2);
end;

function ByWith: TLibArea;
begin
  with Result do
  begin
    Left := 1;
    Right:= 2;
  end;
end;

function Forgotten: TLibArea; // HIT
var
  A: TLibArea;
begin
  A.Init(1, 2);
end;

end.
