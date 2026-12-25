unit uClaimLayerUi;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

uses
  uClaimLayerData; //~T*:forbidden-import

procedure ShowRows;

implementation

procedure ShowRows;
begin
  Writeln(StoredRows);
end;

end.
