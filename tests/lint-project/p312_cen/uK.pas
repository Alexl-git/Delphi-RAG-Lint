unit uK;

interface

const
  K_ONE = 1;
  K_TWO = 2;

type
  TColourOfK = (ckRed, ckGreen);

  TThingOfK = class
  public
    procedure RunThing;
  end;

  TTextHelperOfK = record helper for string
    function TwiceOfK: string;
  end;

var
  GStateOfK: Integer;

procedure DoItOfK;

implementation

procedure TThingOfK.RunThing;
begin
  GStateOfK := K_TWO;
end;

function TTextHelperOfK.TwiceOfK: string;
begin
  Result := Self + Self;
end;

procedure DoItOfK;
begin
  GStateOfK := K_ONE;
end;

end.