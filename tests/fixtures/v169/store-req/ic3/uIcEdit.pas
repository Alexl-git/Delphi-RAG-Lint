unit uIcEdit;

{ STORE-REQ 150-IC-3 fixture: the unit that is EDITED between the two index runs. Every symbol
  here is re-emitted with a new id, so each ON DELETE SET NULL column of another unit's rows that
  points at one of them is nulled and must be re-derived by the scoped calls pass. }

interface

uses
  uIcBase;

type
  TIcAttr = class(TCustomAttribute)
  end;

  TIcThing = class(TIcBase)
  private
    FVal: Integer;
    function GetVal: Integer;
    function GetItem(AIndex: Integer): TIcThing;
  public
    procedure Bump;
    property Val: Integer read GetVal write FVal;
    property Items[AIndex: Integer]: TIcThing read GetItem; default;
  end;

procedure IcTouch;

implementation

function TIcThing.GetVal: Integer;
begin
  Result:= FVal;
end;

function TIcThing.GetItem(AIndex: Integer): TIcThing;
begin
  Result:= Self;
end;

procedure TIcThing.Bump;
begin
end;

procedure IcTouch;
begin
end;

end.
