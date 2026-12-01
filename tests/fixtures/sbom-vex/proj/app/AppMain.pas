unit AppMain;

{ Fixture: first-party. Calls AcmeParse.ParseSafe and TParser.Load; never names ParseUnsafe, Recurse,
  TParser.Dump or AcmeUnused. NoSrcVuln has no source anywhere. }

interface

uses
  AcmeParse, NoSrcVuln;

procedure RunApp;

implementation

procedure RunApp;
var
  LParser: TParser;
  LBag: TBag;
  LItem: Integer;
begin
  ParseSafe('x');
  LParser:= TParser.Create;
  try
    LParser.Load('y');
  finally
    LParser.Free;
  end;
  LBag:= TBag.Create;
  try
    for LItem in LBag do
      WriteLn(LItem);
  finally
    LBag.Free;
  end;
end;

end.
