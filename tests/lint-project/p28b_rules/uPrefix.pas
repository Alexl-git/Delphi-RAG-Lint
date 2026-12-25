unit uPrefix;

interface

procedure Convert(pSize: Integer);

implementation

procedure Convert(pSize: Integer);
var
  FCount: Integer; // HIT
  FIELDNAME: string;
  pItem: Integer; // HIT
  pBuff: Pointer;
  pData: PByte;
begin
  FCount := pSize;
  FIELDNAME := '';
  pItem := FCount;
  GetMem(pBuff, pItem);
  pData := pBuff;
  pData^ := Length(FIELDNAME);
  FreeMem(pBuff);
end;

end.
