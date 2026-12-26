unit FUse;

interface

uses
  FLib, FGone;

type
  TPairRec = record
    Value: string;
  end;

  TWork = class
  private
    FQuery : TQuery;
    FMoney : TMoneyField;
    FGone  : TFarThing;
    FList  : TStrings;
  public
    procedure Work(APair: TPairRec; AField: TField);
  end;

implementation

procedure TWork.Work(APair: TPairRec; AField: TField);
var
  P: TPairRec;
begin
  FQuery.SQL.Clear;
  FList.Assign(FQuery.SQL);
  P.Value:= APair.Value;
  AField.Value:= 'a';
  FMoney.AsString:= AField.AsString;
  FMoney.Clear;
  FGone.Clear;
end;

end.