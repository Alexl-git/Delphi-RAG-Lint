unit MSCTYPES;

{ Stub of the ORM3 unit of the same name: the enumerations the fixture tables use. }

interface

type
  TOrderStatus = (osNew, osOpen, osDone);

  TOrderStatusHelper = record helper for TOrderStatus
    function ToByte: Byte;
    class function FromByte(const pValue: Byte): TOrderStatus; static;
  end;

  { 1.65 ORMT-A1: an enumeration stored in a SMALLINT column (FIELD_AS_TYPE AsSmallInt) }
  TOrderKind = (okNone, okRetail, okWholesale);

  TOrderKindHelper = record helper for TOrderKind
    function ToByte: Byte;
    function ToInteger: Integer;
    class function FromByte(const pValue: Byte): TOrderKind; static;
    class function FromInteger(const pValue: Integer): TOrderKind; static;
  end;

implementation

class function TOrderStatusHelper.FromByte(const pValue: Byte): TOrderStatus;
begin
  Result := TOrderStatus(pValue);
end;

function TOrderStatusHelper.ToByte: Byte;
begin
  Result := Ord(Self);
end;

class function TOrderKindHelper.FromByte(const pValue: Byte): TOrderKind;
begin
  Result := TOrderKind(pValue);
end;

class function TOrderKindHelper.FromInteger(const pValue: Integer): TOrderKind;
begin
  Result := TOrderKind(pValue);
end;

function TOrderKindHelper.ToByte: Byte;
begin
  Result := Ord(Self);
end;

function TOrderKindHelper.ToInteger: Integer;
begin
  Result := Ord(Self);
end;

end.