unit uAmounts;

{ money-as-float: a scale amount is a factor, an amount on an axis or of a colour part is none of money (PREC28-B). }

interface

procedure Resize(const AScaleAmount: Double; ABlurAmount: Single);
procedure Pay(const AInvoiceAmount: Double); // HIT
procedure Mix(AXAmount, ASAmount: Double; AEstimatedCost, ADiffuseAmount: Double);

implementation

procedure Resize(const AScaleAmount: Double; ABlurAmount: Single);
begin
end;

procedure Pay(const AInvoiceAmount: Double); // HIT
begin
end;

procedure Mix(AXAmount, ASAmount: Double; AEstimatedCost, ADiffuseAmount: Double);
begin
end;

end.
