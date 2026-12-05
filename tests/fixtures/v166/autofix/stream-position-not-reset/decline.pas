unit AfUnit;

interface

procedure RunAll;

implementation

uses
  System.Classes, System.SysUtils;

procedure Fill(const pB: TBytes; pDest: TStringList);
var
  S: TMemoryStream;
begin
  S:= TMemoryStream.Create;
  try
    S.WriteBuffer(pB[0], Length(pB));
    if pDest <> nil then pDest.LoadFromStream(S);
  finally
    S.Free;
  end;
end;

procedure RunAll;
var
  L: TStringList;
begin
  L:= TStringList.Create;
  try
    Fill(nil, L);
  finally
    L.Free;
  end;
end;

end.
