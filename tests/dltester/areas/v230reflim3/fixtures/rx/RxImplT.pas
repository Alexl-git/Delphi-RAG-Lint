unit RxImplT;

interface

uses
  System.Classes;

type
  TRxImplT = class
  public
    function Value: Integer;
  end;

implementation

uses
  System.SysUtils, RxHelp;

function TRxImplT.Value: Integer;
begin
  Result:= HelpInc(Length(IntToStr(1)));
end;

end.
