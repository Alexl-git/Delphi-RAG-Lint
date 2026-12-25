unit uCrefOrders;

interface

uses
  LibBase;

type
  TOrderState = (osNew, osPosted);

  TOrder = class(TLibBase)
  private
    FTotal: Currency;
  public
    procedure Post;
    {$IFDEF NEVER_DEFINED}
    procedure Rollback;
    {$ENDIF}
    property Total: Currency read FTotal;
  end;

  TInvoice = class
  public
    procedure Post;
  end;

  TBigOrder = class(TOrder)
  end;

  TOrphan = class(TNowhereBase)
  end;

  TOrderAlias = TOrder;

  TBox<T> = class
  public
    function Item: T;
  end;

implementation

procedure TOrder.Post;
begin
end;

{$IFDEF NEVER_DEFINED}
procedure TOrder.Rollback;
begin
end;
{$ENDIF}

procedure TInvoice.Post;
begin
end;

function TBox<T>.Item: T;
begin
  Result:= Default(T);
end;

end.
