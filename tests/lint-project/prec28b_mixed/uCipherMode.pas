unit uCipherMode;

{ weak-cipher: declaring the value of an enumeration uses no cipher (PREC28-B). }

interface

type
  TMode = (cmCBC, cmGCM,
    cmECB);

const
  DEFAULT_MODE: TMode = cmECB; // HIT

procedure Choose(out AMode: TMode);

implementation

procedure Choose(out AMode: TMode);
begin
  AMode := cmECB; // HIT
end;

end.
