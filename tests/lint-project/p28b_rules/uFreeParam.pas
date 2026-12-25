unit uFreeParam;

interface

type
  TItem = class
  end;

  TStore = class
  private
    FOwnsObjects: Boolean;
  public
    procedure Drop(pItem: TItem);
    procedure Notify(pItem: TItem);
    procedure Print(pItem: TItem);
  end;

procedure FactoryFree(pItem: TItem);

implementation

procedure TStore.Drop(pItem: TItem);
begin
  if FOwnsObjects then
    pItem.Free;
end;

procedure TStore.Notify(pItem: TItem);
begin
  pItem.Free;
end;

procedure TStore.Print(pItem: TItem);
begin
  Writeln(pItem.ToString);
  pItem.Free; // HIT
end;

procedure FactoryFree(pItem: TItem);
begin
  pItem.Free;
end;

end.
