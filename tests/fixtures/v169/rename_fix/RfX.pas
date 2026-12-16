unit RfX;

interface

uses
  RfMain;

type
  TRfCb = reference to procedure(const CbArg: IRfB);

  TRfX = class
  public
    procedure Multi(const First: IRfB;
      const Second: IRfB;
      Third: TRfB);
    function GetItem(Index: Integer): TRfB;
    property Items[PIdx: Integer]: TRfB read GetItem;
  end;

implementation

procedure TRfX.Multi(const First: IRfB;
  const Second: IRfB;
  Third: TRfB);
begin
  var Inl: TRfB := Third;
  Inl.DoIt;
  var Cb: TRfCb := procedure(const An: IRfB)
    begin
      An.Ping;
    end;
  Cb(Second);
  for var Q: Integer := 0 to 1 do
    First.Ping;
end;

function TRfX.GetItem(Index: Integer): TRfB;
begin
  Result := nil;
end;

end.
