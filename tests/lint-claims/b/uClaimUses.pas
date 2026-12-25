unit uClaimUses;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

uses
  System.Classes, //~N:movable-use
  uClaimLayerData, //~T*:movable-use
  uClaimLayerLogic, //~V*:movable-use
  uClaimOldInit; //~T*:unused-use

type
  TUser = class(TPersistent)
  public
    procedure Run;
  end;

implementation

uses
  uClaimNewInit, //~V*:unused-use
  System.Math, //~V#:unused-use
  System.SysUtils; //~N:unused-use

procedure TUser.Run;
begin
  if StoredRows > RowsLeft then
    raise EArgumentException.Create('rows');
end;

end.
