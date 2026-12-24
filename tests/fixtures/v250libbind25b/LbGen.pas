unit LbGen;

interface

type
  TBox<T> = class
  public type
    TKeys = class
    public
      function Total(AStep: Integer): Integer;
    end;
  public
    function Total(AFactor: Integer): Integer;
  end;

  TBagA = class
  public type
    TEnumerator = class
    private
      FAt: Integer;
    public
      function MoveNext: Boolean;
      property Current: Integer read FAt;
    end;
  public
    function GetEnumerator: TEnumerator;
  end;

  TBagB = class
  public type
    TEnumerator = class
    private
      FText: string;
    public
      function MoveNext: Boolean;
      property Current: string read FText;
    end;
  public
    function GetEnumerator: TEnumerator;
  end;

  TBoxUser = class
  public
    function Walk(ABag: TBagA): Integer;
    function Sum(AKeys: TBox<string>.TKeys; ABox: TBox<string>): Integer;
  end;

implementation

function TBox<T>.TKeys.Total(AStep: Integer): Integer;
begin
  Result := AStep;
end;

function TBox<T>.Total(AFactor: Integer): Integer;
begin
  Result := AFactor;
end;

function TBagA.TEnumerator.MoveNext: Boolean;
begin
  Inc(FAt);
  Result := FAt < 3;
end;

function TBagA.GetEnumerator: TEnumerator;
begin
  Result := TEnumerator.Create;
end;

function TBagB.TEnumerator.MoveNext: Boolean;
begin
  Result := False;
end;

function TBagB.GetEnumerator: TEnumerator;
begin
  Result := TEnumerator.Create;
end;

function TBoxUser.Walk(ABag: TBagA): Integer;
begin
  Result := 0;
  for var I in ABag do
    Inc(Result, I);
end;

function TBoxUser.Sum(AKeys: TBox<string>.TKeys; ABox: TBox<string>): Integer;
begin
  Result := AKeys.Total(1);
  Inc(Result, ABox.Total(2));
end;

end.
