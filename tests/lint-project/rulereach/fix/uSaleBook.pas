unit uSaleBook;

interface

type
  TBook = class
    procedure StartTransaction;
    procedure Commit;
    procedure Post(ACount: Integer);
  end;

procedure Sell(ABook: TBook);

implementation

procedure TBook.StartTransaction; begin end;
procedure TBook.Commit; begin end;
procedure TBook.Post(ACount: Integer); begin end;

procedure Sell(ABook: TBook);
begin
  ABook.StartTransaction;
  ABook.Post(1);
  ABook.Post(2);
  ABook.Commit;
end;

end.
