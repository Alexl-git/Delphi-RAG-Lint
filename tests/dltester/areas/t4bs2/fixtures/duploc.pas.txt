unit duploc;

interface

type
  TAlpha = class
    procedure Ping;
  end;
  TBeta = class
    procedure Ping;
  end;
  THost = class
    FAs: TArray<TAlpha>;
    FBs: TArray<TBeta>;
    procedure TwoLoops;
    procedure OneLoop;
    procedure Late;
  end;

implementation

procedure TAlpha.Ping;
begin
end;

procedure TBeta.Ping;
begin
end;

procedure THost.TwoLoops;
begin
  for var Item: TAlpha in FAs do Item.Ping;
  for var Item: TBeta in FBs do Item.Ping;
end;

procedure THost.OneLoop;
begin
  for var Item: TAlpha in FAs do Item.Ping;
end;

procedure THost.Late;
begin
  Item.Ping;
  for var Item: TAlpha in FAs do Item.Ping;
end;

end.
