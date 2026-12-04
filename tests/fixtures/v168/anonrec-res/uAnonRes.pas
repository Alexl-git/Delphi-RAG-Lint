unit uAnonRes;

interface

type
  THolder = class
  public
    FData: record
      DA: Integer;
      DB: string;
    end;
    procedure Fill;
  end;

procedure UseIt(pH: THolder);

implementation

procedure THolder.Fill;
begin
  FData.DA := 1;
end;

procedure UseIt(pH: THolder);
var
  vLoc: packed record
    LA: Integer;
  end;
begin
  pH.FData.DB := 'x';
  vLoc.LA := 2;
end;

end.