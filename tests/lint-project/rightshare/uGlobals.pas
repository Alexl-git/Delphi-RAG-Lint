unit uGlobals;

{ unused-global: what is marked HIT is left over; the others are used by the linker, kept for callers outside or one of a family. }

interface

const
  OneKilo: Int64 = 1024 deprecated 'old';
  CKilo: Int64 = 1024; // HIT unused-global

  { a list of flags, two of them used }
  FirstPart = $1; MiddlePart = $2; LastPart = $4; WholeText = $8;
  { the same numbers without an order }
  Margin = 7;
  Border = 3; // HIT unused-global
  { twice this is no number any more }
  Endless = 9000000000000000000; // HIT unused-global
  Ending = 1; // HIT unused-global

type
  TOldCount = Integer deprecated 'Use TCount'; // the replacement is named by Decode
  TCount = Integer;
  TLeftCount = Integer; // HIT unused-global
  { a remark is no directive: deprecated }
  TLeftNote = string; // HIT unused-global

function Decode(pLang: TCount): TCount;

implementation

{ an import list: some of it is used }
function zip_open(pName: PAnsiChar): Pointer; cdecl; external 'zip.dll';
function zip_read(pZip: Pointer): Integer; cdecl; external 'zip.dll';
function zip_seek(pZip: Pointer): Integer; cdecl; external 'zip.dll';
function zip_close(pZip: Pointer): Integer; cdecl; external 'zip.dll';
{ the only one of its library }
function tar_open(pName: PAnsiChar): Pointer; cdecl; external 'tar.dll'; // HIT unused-global

{$L codec.o}

const
  { two on one line and a gap: the languages of the format, some of them used }
  IDGerman = 1; IDFrench = 2;

  { the ones of the south }
  IDTamil = 3; IDTsonga = 4;

  { no family: nobody uses one of them }
  lxFirst = 1; // HIT unused-global
  lxSecond = 2; // HIT unused-global
  lxThird = 3; // HIT unused-global

  { a header kept whole: one finding }
  SVC_OPEN = 1; // HIT unused-global
  SVC_CLOSE = 2;
  SVC_READ = 3;
  SVC_WRITE = 4;
  SVC_SEEK = 5;

  CodecTable: Integer = 7;

{ the object file calls it }
function _codec_alloc(pSize: Integer): Pointer; cdecl;
begin
  GetMem(Result, pSize);
end;

{ part of a longer name in the object file only }
function codec_all(pSize: Integer): Pointer; cdecl; // HIT unused-global
begin
  GetMem(Result, pSize);
end;

{ nothing calls it, the object file neither }
procedure Forgotten; // HIT unused-global
begin
  Writeln('nobody comes here');
end;

function Decode(pLang: TCount): TCount;
begin
  Result := FirstPart + LastPart + Margin;
  if (pLang = IDGerman) or (pLang = IDTamil) then Result := zip_read(zip_open(nil));
end;

end.
