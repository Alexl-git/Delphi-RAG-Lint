unit RdApp;

interface

uses
  RdLib;

type
  TShelf = class
  private
    FWeight: Integer;
    function GetWeight: Integer;
  public
    function Width: Integer;
    function Height: Integer;
    property Weight: Integer read GetWeight;
  end;

  TIntFn = function: Integer;

  { response set 5: Sum, and what it calls: Width, Height, LibCount, LibTicks. Weight is a property, Taken no call. }
  TResponder = class
  private
    FShelf: TShelf;
    FSource: TLibSource;
    FTaken: TIntFn;
  public
    procedure Sum;
  end;

var
  Last: Integer;

function Taken: Integer;
function Stamp: Integer;

implementation

function TShelf.GetWeight: Integer;
begin
  Result:= FWeight;
end;

function TShelf.Width: Integer;
begin
  Result:= FWeight;
end;

function TShelf.Height: Integer;
begin
  Result:= FWeight;
end;

procedure TResponder.Sum;
var
  N: Integer;
begin
  N:= FShelf.Width;
  N:= N + FShelf.Height();
  N:= N + FShelf.Weight;
  N:= N + FSource.LibCount;
  N:= N + LibTicks;
  FTaken:= Taken;
  if N > 0 then
    FTaken:= nil;
end;

function Taken: Integer;
begin
  Result:= 1;
end;

function Stamp: Integer;
begin
  Result:= LibTicks;
  Last:= LibSize(Result);
end;

end.
