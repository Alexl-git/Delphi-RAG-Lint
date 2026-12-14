unit uIcBase;

{ STORE-REQ 150-IC-3 fixture: the ancestor. TIcThing (uIcEdit) re-declares Bump and Val; when the
  edit removes those, every reference to them must re-bind HERE -- in the files the edit did not
  re-parse too (uIcFar). }

interface

type
  TIcBase = class
  private
    FBase: Integer;
    function GetBaseVal: Integer;
  public
    procedure Bump;
    property Val: Integer read GetBaseVal write FBase;
  end;

implementation

function TIcBase.GetBaseVal: Integer;
begin
  Result:= FBase;
end;

procedure TIcBase.Bump;
begin
end;

end.