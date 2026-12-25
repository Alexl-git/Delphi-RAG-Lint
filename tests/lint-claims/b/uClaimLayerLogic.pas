unit uClaimLayerLogic;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

function RowsLeft: Integer;

implementation

uses
  uClaimLayerData; //~N:forbidden-import

function RowsLeft: Integer;
begin
  Result:= StoredRows - 1;
end;

end.
