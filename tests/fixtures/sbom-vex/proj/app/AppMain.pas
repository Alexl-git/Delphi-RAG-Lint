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
begin
  ParseSafe('x');
  LParser:= TParser.Create;
  try
    LParser.Load('y');
  finally
    LParser.Free;
  end;
end;

end.
