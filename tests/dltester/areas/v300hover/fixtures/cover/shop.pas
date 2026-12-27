unit shop;

{ HOVER300: what the tests of shopcases.pas and logtest.pas call. }

interface

type
  TCart = class
  strict private
    FSum: Integer;
  public
    procedure Add(pItem: Integer);
    function Total: Integer;
    procedure Untouched;
  end;

  { the only routine called Stamp }
  TLog = class
  public
    procedure Stamp(pNumber: Integer);
  end;

  { four routines called Clear }
  TOne = class
  public
    procedure Clear;
  end;

  TTwo = class
  public
    procedure Clear;
  end;

  TThree = class
  public
    procedure Clear;
  end;

  TFour = class
  public
    procedure Clear;
  end;

implementation

procedure TCart.Add(pItem: Integer);
begin
  FSum:= FSum + pItem;
end;

function TCart.Total: Integer;
begin
  Result:= FSum;
end;

procedure TCart.Untouched;
begin
  FSum:= 0;
end;

procedure TLog.Stamp(pNumber: Integer);
begin
  Writeln(pNumber);
end;

procedure TOne.Clear;
begin
  Writeln(1);
end;

procedure TTwo.Clear;
begin
  Writeln(2);
end;

procedure TThree.Clear;
begin
  Writeln(3);
end;

procedure TFour.Clear;
begin
  Writeln(4);
end;

end.
