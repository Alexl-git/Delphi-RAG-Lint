program DataServer;

{$APPTYPE CONSOLE}

uses
  uPartsService in 'uPartsService.pas';

var
  Service: TDataService_PARTS_SERVER;
begin
  Service:= TDataService_PARTS_SERVER.Create(nil);
  try
    Service.LoadParts;
    Service.SaveParts(1, 'Bolt');
  finally
    Service.Free;
  end;
end.
