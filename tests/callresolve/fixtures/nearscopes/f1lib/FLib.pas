unit FLib;

{ What stands for the data library: a field class, a list, a query. }

interface

type
  TField = class
  private
    FText: string;
    FName: string;
  public
    procedure Clear;
    property FieldName: string read FName;
    property AsString: string read FText write FText;
    property Value: string read FText write FText;
  end;

  TMoneyField = class(TField)
  end;

  TStrings = class
  public
    procedure Clear;
    procedure Assign(ASource: TStrings);
  end;

  TQuery = class
  private
    FSql: TStrings;
  public
    property SQL: TStrings read FSql;
  end;

implementation

procedure TField.Clear;
begin
  FText:= '';
end;

procedure TStrings.Clear;
begin
end;

procedure TStrings.Assign(ASource: TStrings);
begin
end;

end.