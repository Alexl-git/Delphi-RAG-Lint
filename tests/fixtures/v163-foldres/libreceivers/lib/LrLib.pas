unit LrLib;

interface

type
  T = class
  public
    Name: string;
  end;

  TLrDataSet = class;

  TLrField = class
  public
    AsString: string;
    AsInteger: Integer;
    DataSet: TLrDataSet;
  end;

  TLrFields = class
  private
    function GetField(Index: Integer): TLrField;
  public
    property Fields[Index: Integer]: TLrField read GetField; default;
  end;

  TLrDataSet = class
  private
    FFields: TLrFields;
  public
    Arr: TArray<TLrField>;
    function FieldByName(const AName: string): TLrField;
    property Fields: TLrFields read FFields;
  end;

  TLrParam = class
  public
    Name: string;
    AsString: string;
  end;

  TLrParams = class
  private
    function GetItem(Index: Integer): TLrParam;
  public
    property Items[Index: Integer]: TLrParam read GetItem; default;
  end;

  TLrComponent = class
  private
    function GetComponent(Index: Integer): TLrComponent;
  public
    Name: string;
    property Components[Index: Integer]: TLrComponent read GetComponent;
  end;

  TLrEnum<T> = class
  public
    Current: T;
    Index: Integer;
  end;

  TLrGList<T> = class
  private
    function GetItem(Index: Integer): T;
  public
    Arr: TArray<T>;
    function GetEnumerator: TLrEnum<T>;
    property Items[Index: Integer]: T read GetItem; default;
  end;

implementation

function TLrFields.GetField(Index: Integer): TLrField;
begin
  Result := nil;
end;

function TLrDataSet.FieldByName(const AName: string): TLrField;
begin
  Result := nil;
end;

function TLrParams.GetItem(Index: Integer): TLrParam;
begin
  Result := nil;
end;

function TLrComponent.GetComponent(Index: Integer): TLrComponent;
begin
  Result := nil;
end;

function TLrGList<T>.GetItem(Index: Integer): T;
begin
  Result := Default(T);
end;

function TLrGList<T>.GetEnumerator: TLrEnum<T>;
begin
  Result := nil;
end;

end.
