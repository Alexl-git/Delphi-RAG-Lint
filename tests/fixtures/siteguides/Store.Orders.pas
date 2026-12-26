/// <summary>Orders of the store.</summary>
unit Store.Orders;

interface

type
  /// <summary>How far an order is.</summary>
  TOrderState = (osOpen, osPacked);

  /// <summary>One line of an order.</summary>
  TOrderLine = record
    Count: Integer;
  end;

  /// <summary>All open orders.</summary>
  TOrderList = class
  private
    FCount: Integer;
  public
    /// <summary>Adds an empty order.</summary>
    procedure Add; overload;
    /// <summary>Adds an order with a name.</summary>
    procedure Add(const pName: string; pCount: Integer); overload;
    /// <summary>Packs the oldest order.</summary>
    procedure PackOldest;
  end;

/// <summary>Opens the store.</summary>
procedure OpenStore;

implementation

procedure OpenStore;
begin
  {$REGION 'Open the store'}
  var Orders:= TOrderList.Create;
  try
    if Orders <> nil then
      Orders.Add('<first> & "best"', 1);
  finally
    Orders.Free;
  end;
  {$ENDREGION}
end;

procedure TOrderList.Add;
begin
  Inc(FCount);
end;

procedure TOrderList.Add(const pName: string; pCount: Integer);
begin
  Inc(FCount, pCount);
end;

procedure TOrderList.PackOldest;
begin
  Dec(FCount);
end;

end.
