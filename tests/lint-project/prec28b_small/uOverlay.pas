unit uOverlay;

{ unused-private-member: a class without a routine, cast over a foreign object, names memory it does not own (PREC28-B). }

interface

uses
  System.Classes;

type
  TNamesOnly = class(TPersistent)
  private
    FOwner: TPersistent;
    FCount: Integer;
  end;

  TOwnState = class
  private
    FForgotten: Integer; // HIT
  public
    function CountOf(AItem: TPersistent): Integer;
  end;

implementation

function TOwnState.CountOf(AItem: TPersistent): Integer;
begin
  Result := TNamesOnly(AItem).FCount;
end;

end.