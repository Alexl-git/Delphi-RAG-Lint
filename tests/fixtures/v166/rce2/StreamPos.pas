unit StreamPos;

interface

uses
  System.SysUtils, System.Classes, Vcl.Graphics;

procedure Fill(const pB: TBytes; pImg: TBitmap; pDest: TStream);

implementation

procedure Fill(const pB: TBytes; pImg: TBitmap; pDest: TStream);
var
  S: TMemoryStream;
begin
  S := TMemoryStream.Create;
  try
    S.WriteBuffer(pB[0], Length(pB));
    pImg.LoadFromStream(S);  // FIRE stream-position-not-reset
    S.WriteBuffer(pB[0], Length(pB));
    S.Position := 0;
    pImg.LoadFromStream(S);
    S.Clear;
    pImg.SaveToStream(S);
    pDest.CopyFrom(S, 0);
    S.SaveToFile('x.bin');
    S.WriteBuffer(pB[0], Length(pB));
    S.Read(pB[0], 1);  // FIRE stream-position-not-reset
    if pB = nil then
    begin
      S.WriteBuffer(pB[0], 1);
    end
    else
    begin
      pImg.LoadFromStream(S);
    end;
  finally
    S.Free;
  end;
end;

end.
