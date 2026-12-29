unit uModelTypes;

/// <summary>Small types shared by customers, orders and price rules.</summary>

interface

type
  /// <summary>Price class of a customer; decides the discount.</summary>
  TCustomerGrade = (cgStandard, cgSilver, cgGold);

  /// <summary>One discount step: from MinAmount on, Percent is taken off.</summary>
  TDiscountRule = record
    MinAmount: Currency;
    Percent: Double;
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

end.
