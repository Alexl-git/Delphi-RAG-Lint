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

  { v166 ORMGEN6: the further MSCTYPES enumerations the Micronite repository tables name (S8 acceptance set); ORM3
    declares them in COMMON\MSCTYPES.PAS. Only the names and the ToByte / FromByte helpers the generated units call
    are real: the members are placeholders. Without them the S8 lint read MSCTYPES as a dead import (8 i-units). }
  TTktVerd = (tvNone, tvOther);

  TTktVerdHelper = record helper for TTktVerd
    function ToByte: Byte;
    class function FromByte(const pValue: Byte): TTktVerd; static;
  end;

  TInspID = (iiNone, iiOther);

  TInspIDHelper = record helper for TInspID
    function ToByte: Byte;
    class function FromByte(const pValue: Byte): TInspID; static;
  end;

  TFtrType = (fyNone, fyOther);

  TFtrTypeHelper = record helper for TFtrType
    function ToByte: Byte;
    class function FromByte(const pValue: Byte): TFtrType; static;
  end;

  TInspLevel = (ilNone, ilOther);

  TInspLevelHelper = record helper for TInspLevel
    function ToByte: Byte;
    class function FromByte(const pValue: Byte): TInspLevel; static;
  end;

  TInspMode = (imNone, imOther);

  TInspModeHelper = record helper for TInspMode
    function ToByte: Byte;
    class function FromByte(const pValue: Byte): TInspMode; static;
  end;

  TSpecType = (stNone, stOther);

  TSpecTypeHelper = record helper for TSpecType
    function ToByte: Byte;
    class function FromByte(const pValue: Byte): TSpecType; static;
  end;

  TCharClass = (ccNone, ccOther);

  TCharClassHelper = record helper for TCharClass
    function ToByte: Byte;
    class function FromByte(const pValue: Byte): TCharClass; static;
  end;

  TCharMClass = (cmNone, cmOther);

  TCharMClassHelper = record helper for TCharMClass
    function ToByte: Byte;
    class function FromByte(const pValue: Byte): TCharMClass; static;
  end;

  TCharQClass = (cqNone, cqOther);

  TCharQClassHelper = record helper for TCharQClass
    function ToByte: Byte;
    class function FromByte(const pValue: Byte): TCharQClass; static;
  end;

  TSpecNotation = (snNone, snOther);

  TSpecNotationHelper = record helper for TSpecNotation
    function ToByte: Byte;
    class function FromByte(const pValue: Byte): TSpecNotation; static;
  end;

  TStationType = (syNone, syOther);

  TStationTypeHelper = record helper for TStationType
    function ToByte: Byte;
    class function FromByte(const pValue: Byte): TStationType; static;
  end;

  TCodeLetter = (ceNone, ceOther);

  TCodeLetterHelper = record helper for TCodeLetter
    function ToByte: Byte;
    class function FromByte(const pValue: Byte): TCodeLetter; static;
  end;

  TContrMode = (cnNone, cnOther);

  TContrModeHelper = record helper for TContrMode
    function ToByte: Byte;
    class function FromByte(const pValue: Byte): TContrMode; static;
  end;

  TPlanType = (ptNone, ptOther);

  TPlanTypeHelper = record helper for TPlanType
    function ToByte: Byte;
    class function FromByte(const pValue: Byte): TPlanType; static;
  end;

  TStationTypeSet = set of TStationType;

  TStationTypeSetHelper = record helper for TStationTypeSet
    function ToByte: Byte;
    class function FromByte(const pValue: Byte): TStationTypeSet; static;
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

class function TTktVerdHelper.FromByte(const pValue: Byte): TTktVerd;
begin
  Result := TTktVerd(pValue);
end;

function TTktVerdHelper.ToByte: Byte;
begin
  Result := Ord(Self);
end;

class function TInspIDHelper.FromByte(const pValue: Byte): TInspID;
begin
  Result := TInspID(pValue);
end;

function TInspIDHelper.ToByte: Byte;
begin
  Result := Ord(Self);
end;

class function TFtrTypeHelper.FromByte(const pValue: Byte): TFtrType;
begin
  Result := TFtrType(pValue);
end;

function TFtrTypeHelper.ToByte: Byte;
begin
  Result := Ord(Self);
end;

class function TInspLevelHelper.FromByte(const pValue: Byte): TInspLevel;
begin
  Result := TInspLevel(pValue);
end;

function TInspLevelHelper.ToByte: Byte;
begin
  Result := Ord(Self);
end;

class function TInspModeHelper.FromByte(const pValue: Byte): TInspMode;
begin
  Result := TInspMode(pValue);
end;

function TInspModeHelper.ToByte: Byte;
begin
  Result := Ord(Self);
end;

class function TSpecTypeHelper.FromByte(const pValue: Byte): TSpecType;
begin
  Result := TSpecType(pValue);
end;

function TSpecTypeHelper.ToByte: Byte;
begin
  Result := Ord(Self);
end;

class function TCharClassHelper.FromByte(const pValue: Byte): TCharClass;
begin
  Result := TCharClass(pValue);
end;

function TCharClassHelper.ToByte: Byte;
begin
  Result := Ord(Self);
end;

class function TCharMClassHelper.FromByte(const pValue: Byte): TCharMClass;
begin
  Result := TCharMClass(pValue);
end;

function TCharMClassHelper.ToByte: Byte;
begin
  Result := Ord(Self);
end;

class function TCharQClassHelper.FromByte(const pValue: Byte): TCharQClass;
begin
  Result := TCharQClass(pValue);
end;

function TCharQClassHelper.ToByte: Byte;
begin
  Result := Ord(Self);
end;

class function TSpecNotationHelper.FromByte(const pValue: Byte): TSpecNotation;
begin
  Result := TSpecNotation(pValue);
end;

function TSpecNotationHelper.ToByte: Byte;
begin
  Result := Ord(Self);
end;

class function TStationTypeHelper.FromByte(const pValue: Byte): TStationType;
begin
  Result := TStationType(pValue);
end;

function TStationTypeHelper.ToByte: Byte;
begin
  Result := Ord(Self);
end;

class function TCodeLetterHelper.FromByte(const pValue: Byte): TCodeLetter;
begin
  Result := TCodeLetter(pValue);
end;

function TCodeLetterHelper.ToByte: Byte;
begin
  Result := Ord(Self);
end;

class function TContrModeHelper.FromByte(const pValue: Byte): TContrMode;
begin
  Result := TContrMode(pValue);
end;

function TContrModeHelper.ToByte: Byte;
begin
  Result := Ord(Self);
end;

class function TPlanTypeHelper.FromByte(const pValue: Byte): TPlanType;
begin
  Result := TPlanType(pValue);
end;

function TPlanTypeHelper.ToByte: Byte;
begin
  Result := Ord(Self);
end;

class function TStationTypeSetHelper.FromByte(const pValue: Byte): TStationTypeSet;
begin
  Result := TStationTypeSet(pValue);
end;

function TStationTypeSetHelper.ToByte: Byte;
begin
  Result := Byte(Self);
end;

end.