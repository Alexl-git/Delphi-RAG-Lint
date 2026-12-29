unit uCustomers;

/// <summary>The customer record of the order desk.</summary>

interface

type
  /// <summary>Price class of a customer; decides the discount.</summary>
  TCustomerGrade = (cgStandard, cgSilver, cgGold);

  /// <summary>One customer. Owned by the data store.</summary>
  TCustomer = class
  private
    FId: Integer;
    FName: string;
    FCity: string;
    FEmail: string;
    FGrade: TCustomerGrade;
    FCreditLimit: Currency;
  public
    /// <summary>Name and city in one line, as the customer list shows it.</summary>
    /// <returns>The text.</returns>
    function DisplayName: string;
    /// <summary>The credit limit for the customer dialog and the report.</summary>
    /// <returns>The limit as money text, or "none".</returns>
    function CreditText: string;
    /// <summary>Number of the customer, unique in the store.</summary>
    property Id: Integer read FId write FId;
    /// <summary>Company or person.</summary>
    property Name: string read FName write FName;
    /// <summary>Town of the delivery address.</summary>
    property City: string read FCity write FCity;
    /// <summary>Mail address for the order confirmation.</summary>
    property Email: string read FEmail write FEmail;
    /// <summary>Price class.</summary>
    property Grade: TCustomerGrade read FGrade write FGrade;
    /// <summary>Highest amount that may be open; 0 means no limit.</summary>
    property CreditLimit: Currency read FCreditLimit write FCreditLimit;
  end;

implementation

uses
  System.SysUtils,
  uOrders;

function TCustomer.DisplayName: string;
begin
  if FCity = '' then
    Result := Format('%s', [FName])
  else
    Result := FName + ', ' + FCity;
end;

function TCustomer.CreditText: string;
begin
  if FCreditLimit <= 0 then
    Result := 'none'
  else
    Result := MoneyText(FCreditLimit);
end;

end.
