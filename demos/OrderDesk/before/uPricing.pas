unit uPricing;

/// <summary>Discount rules of the order desk.</summary>

interface

uses
  uCustomers;

type
  /// <summary>One discount step: from MinAmount on, Percent is taken off.</summary>
  TDiscountRule = record
    MinAmount: Currency;
    Percent: Double;
  end;

/// <summary>The discount step that applies to an order.</summary>
/// <param name="ACustomer">Who ordered.</param>
/// <param name="ANet">Sum of the items before discount.</param>
/// <returns>The step; Percent is 0 when the amount is too small.</returns>
function DiscountFor(ACustomer: TCustomer; ANet: Currency): TDiscountRule;

/// <summary>Takes a discount step off an amount.</summary>
/// <param name="ARule">The step.</param>
/// <param name="ANet">Sum of the items.</param>
/// <returns>The amount after discount.</returns>
function ApplyDiscount(const ARule: TDiscountRule; ANet: Currency): Currency;

/// <summary>A discount step as a short text for the order form.</summary>
/// <param name="ARule">The step.</param>
/// <returns>The percentage, or an empty text.</returns>
function DiscountText(const ARule: TDiscountRule): string;

implementation

uses
  System.SysUtils;

const
  SilverFrom = 500;
  GoldFrom = 250;
  SilverPercent = 3;
  GoldPercent = 7;

function DiscountFor(ACustomer: TCustomer; ANet: Currency): TDiscountRule;
begin
  Result.MinAmount := 0;
  Result.Percent := 0;
  case ACustomer.Grade of
    cgSilver:
      if ANet >= SilverFrom then
      begin
        Result.MinAmount := SilverFrom;
        Result.Percent := SilverPercent;
      end;
    cgGold:
      if ANet >= GoldFrom then
      begin
        Result.MinAmount := GoldFrom;
        Result.Percent := GoldPercent;
      end;
  end;
end;

function ApplyDiscount(const ARule: TDiscountRule; ANet: Currency): Currency;
const
  Whole = 100;
begin
  Result := ANet - ANet * ARule.Percent / Whole;
end;

function DiscountText(const ARule: TDiscountRule): string;
begin
  if ARule.Percent > 0 then
    Result := FloatToStr(ARule.Percent) + ' % off'
  else
    Result := '';
end;

end.
