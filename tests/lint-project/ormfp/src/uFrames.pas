unit uFrames;

interface

uses
  System.SysUtils;

const
  HEAD_SIZE = 4;

function Decode(const pLoad: TBytes; out pData: TBytes): Boolean;
function DecodeWrong(const pLoad: TBytes; out pData: TBytes): Boolean;
function First(const pLoad: TBytes): Byte;

implementation

function Decode(const pLoad: TBytes; out pData: TBytes): Boolean;
begin
  if Length(pLoad) < HEAD_SIZE then Exit(False);
  SetLength(pData, Length(pLoad) - HEAD_SIZE);
  if Length(pData) > 0 then
    Move(pLoad[HEAD_SIZE], pData[0], Length(pData));
  Result:= True;
end;

function DecodeWrong(const pLoad: TBytes; out pData: TBytes): Boolean;
begin
  if Length(pLoad) < HEAD_SIZE then Exit(False); // HIT index-check-admits-count
  SetLength(pData, Length(pLoad));
  if Length(pData) > 0 then
    Move(pLoad[HEAD_SIZE], pData[0], Length(pData));
  Result:= True;
end;

function First(const pLoad: TBytes): Byte;
begin
  if Length(pLoad) < HEAD_SIZE then Exit(0); // HIT index-check-admits-count
  Result:= pLoad[HEAD_SIZE];
end;

end.
