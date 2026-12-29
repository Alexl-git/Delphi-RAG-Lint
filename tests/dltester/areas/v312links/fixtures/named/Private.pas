unit Private;

interface

type
  TStore = class
  public type
    TItem = class
    end;
  end;
  TKeeper = class
  private type
    TAny = TStore.TItem;
  public
    procedure Take(AItem: TAny);
  end;

implementation

procedure TKeeper.Take(AItem: TAny);
begin
end;

end.
