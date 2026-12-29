unit uPricing;

/// <summary>Discount rules of the order desk.</summary>

interface

uses
  uModelTypes;

/// <summary>The discount step that applies to an order.</summary>
/// <param name="AGrade">Price class of the customer.</param>
/// <param name="ANet">Sum of the items before discount.</param>
/// <returns>The step; Percent is 0 when the amount is too small.</returns>
function DiscountFor(AGrade: TCustomerGrade; ANet: Currency): TDiscountRule;

/// <summary>Takes a discount step off an amount.</summary>
/// <param name="ARule">The step.</param>
/// <param name="ANet">Sum of the items.</param>
/// <returns>The amount after discount.</returns>
function ApplyDiscount(const ARule: TDiscountRule; ANet: Currency): Currency;

implementation

const
  SilverFrom = 500;
  GoldFrom = 250;
  SilverPercent = 3;
  GoldPercent = 7;

function DiscountFor(AGrade: TCustomerGrade; ANet: Currency): TDiscountRule;
begin
  Result.MinAmount := 0;
  Result.Percent := 0;
  case AGrade of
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

end.
