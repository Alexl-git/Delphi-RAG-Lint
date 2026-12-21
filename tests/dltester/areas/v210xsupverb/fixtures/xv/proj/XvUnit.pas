unit XvUnit;

interface

type
  TAnc = class
  public
    function Hello: Integer; virtual;
  end;

  TGold = class(TAnc)
  protected
    FCount: Integer;
    function Calc: Integer; virtual;
  public
    procedure Keep;
    property Count: Integer read FCount;
  end;

  TReader = class
  protected
    FStay: Integer;
    FMove: Integer;
  public
    function Peek: Integer;
    procedure Lone;
    property Stay: Integer read FStay;
  end;

function RunXv: Integer;

implementation

function TAnc.Hello: Integer;
begin
  Result:= 1;
end;

function TGold.Calc: Integer;
begin
  Result:= FCount + 1;
end;

procedure TGold.Keep;
begin
  FCount:= Calc;
end;

function TReader.Peek: Integer;
begin
  Result:= FStay;
end;

procedure TReader.Lone;
begin
  FMove:= 7;
end;

function RunXv: Integer;
begin
  var G:= TGold.Create;
  try
    G.Keep;
    Result:= G.Count + G.Hello;
  finally
    G.Free;
  end;
end;

end.