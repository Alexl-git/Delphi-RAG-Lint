unit RxUnit;

interface

uses
  System.SysUtils, RxAnc;

type
  TMover = class(TRxAnc)
  protected
    FCount: Integer;
    function Calc: Integer; virtual;
  public
    procedure Keep;
    property Count: Integer read FCount;
  end;

function RunRx: Integer;

implementation

uses
  RxHelp;

function TMover.Calc: Integer;
begin
  Result:= HelpInc(FCount) + Length(IntToStr(FCount));
end;

procedure TMover.Keep;
begin
  FCount:= Calc;
end;

function RunRx: Integer;
var
  M: TMover;
begin
  M:= TMover.Create;
  try
    M.Keep;
    Result:= M.Count + M.Hello;
  finally
    M.Free;
  end;
end;

end.
