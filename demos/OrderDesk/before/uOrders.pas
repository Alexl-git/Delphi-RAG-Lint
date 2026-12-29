unit uOrders;

/// <summary>Orders and their items.</summary>

interface

uses
  System.Generics.Collections,
  uPricing;

type
  /// <summary>One line of an order.</summary>
  TOrderItem = class
  private
    FProduct: string;
    FQuantity: Integer;
    FPrice: Currency;
  public
    /// <summary>Quantity times price.</summary>
    /// <returns>The amount of the line.</returns>
    function LineTotal: Currency;
    /// <summary>Name of the article.</summary>
    property Product: string read FProduct write FProduct;
    /// <summary>Number of pieces.</summary>
    property Quantity: Integer read FQuantity write FQuantity;
    /// <summary>Price of one piece.</summary>
    property Price: Currency read FPrice write FPrice;
  end;

  /// <summary>One order of one customer. Owns its items.</summary>
  TOrder = class
  private
    FId: Integer;
    FCustomerId: Integer;
    FOrderDate: TDateTime;
    FPaid: Boolean;
    FItems: TObjectList<TOrderItem>;
  public
    /// <summary>Constructor of an empty, unpaid order.</summary>
    constructor Create;
    /// <summary>Frees the items.</summary>
    destructor Destroy; override;
    /// <summary>Adds a line.</summary>
    /// <param name="AProduct">Article name.</param>
    /// <param name="AQuantity">Number of pieces.</param>
    /// <param name="APrice">Price of one piece.</param>
    procedure AddItem(const AProduct: string; AQuantity: Integer; APrice: Currency);
    /// <summary>Copies all values and items of another order.</summary>
    /// <param name="ASource">The order to copy; not changed.</param>
    procedure Assign(ASource: TOrder);
    /// <summary>Sum of the lines before discount.</summary>
    /// <returns>The amount.</returns>
    function NetTotal: Currency;
    /// <summary>Sum after a discount step.</summary>
    /// <param name="ARule">The step that applies to this order.</param>
    /// <returns>The amount to pay without tax.</returns>
    function DiscountedTotal(const ARule: TDiscountRule): Currency;
    /// <summary>Number of the order, unique in the store.</summary>
    property Id: Integer read FId write FId;
    /// <summary>Id of the customer who ordered.</summary>
    property CustomerId: Integer read FCustomerId write FCustomerId;
    /// <summary>Day of the order.</summary>
    property OrderDate: TDateTime read FOrderDate write FOrderDate;
    /// <summary>True when the invoice is settled.</summary>
    property Paid: Boolean read FPaid write FPaid;
    /// <summary>The lines.</summary>
    property Items: TObjectList<TOrderItem> read FItems;
  end;

/// <summary>An amount of money as the program shows it, with two decimals.</summary>
/// <param name="AValue">The amount.</param>
/// <returns>The formatted text.</returns>
function MoneyText(AValue: Currency): string;

implementation

uses
  System.SysUtils;

function MoneyText(AValue: Currency): string;
begin
  Result := FormatFloat('#,##0.00', AValue);
end;

function TOrderItem.LineTotal: Currency;
begin
  Result := FQuantity * FPrice;
end;

constructor TOrder.Create;
begin
  inherited Create;
  FItems := TObjectList<TOrderItem>.Create(True);
end;

destructor TOrder.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

procedure TOrder.AddItem(const AProduct: string; AQuantity: Integer; APrice: Currency);
var
  Item: TOrderItem;
begin
  Item := TOrderItem.Create;
  Item.Product := AProduct;
  Item.Quantity := AQuantity;
  Item.Price := APrice;
  FItems.Add(Item);
end;

procedure TOrder.Assign(ASource: TOrder);
begin
  FId := ASource.Id;
  FCustomerId := ASource.CustomerId;
  FOrderDate := ASource.OrderDate;
  FPaid := ASource.Paid;
  FItems.Clear;
  for var Item in ASource.Items do
    AddItem(Item.Product, Item.Quantity, Item.Price);
end;

function TOrder.NetTotal: Currency;
begin
  Result := 0;
  for var Item in FItems do
    Result := Result + Item.LineTotal;
end;

function TOrder.DiscountedTotal(const ARule: TDiscountRule): Currency;
begin
  Result := ApplyDiscount(ARule, NetTotal);
end;

end.
