unit uStaticMembers;

{ member-hides-ancestor-member: a line with the mark HIT is reported, every other line is not. Class variables, constants, class methods
  and class properties, and the words that say a member is meant to be new. }

interface

type
  TStock = class
  strict private
    class var FSecret: Integer;
  private
    class var FTotal: Integer;
  protected
    FCount: Integer;
  public
    class var Shared, Second: Integer;
    const Limit = 5;
    const Name: string = 'stock';
    class function Total: Integer; static;
    class function Make: TStock; virtual;
    class procedure Reset;
    procedure Load;
    procedure Save; virtual;
    procedure Print(const pText: string); overload;
    procedure Clear; dynamic;
    class property Sum: Integer read FTotal;
  end;

  TShop = class(TStock)
  strict private
    class var FSecret: Integer;
  public
    class var Shared: Integer; // HIT
    class var Third, Second: Integer; // HIT
    const Limit = 7; // HIT
    const Name: string = 'shop'; // HIT
    const Other = Limit;
    class function Total: Integer; static; // HIT
    class function Make: TStock; override;
    class procedure Reset; // HIT
    procedure Load; // HIT
    procedure Save; override;
    procedure Print(pNumber: Integer); overload;
    procedure Clear; override;
    class property Sum: Integer read FSecret; // HIT
  end;

  TMarket = class(TStock)
  public
    [Weak] var FCount: Integer; // HIT
    procedure Save; reintroduce;
    procedure Load; reintroduce;
    procedure Clear; reintroduce; virtual;
    class procedure Reset; reintroduce;
  end;

  TLonely = class
  public
    class var Shared: Integer;
    const Limit = 1;
    procedure Load;
  end;

  TKiosk = class(TStock)
  public
    const Limit = TStock.Limit;
    const Name: string = TStock.Name; { as in a base }
  end;

implementation

class function TStock.Total: Integer;
begin
  Result := FTotal + FSecret;
end;

class function TStock.Make: TStock;
begin
  Result := TStock.Create;
end;

class procedure TStock.Reset;
begin
  FTotal := 0;
end;

procedure TStock.Load;
begin
  FCount := 1;
end;

procedure TStock.Save;
begin
  FCount := 2;
end;

procedure TStock.Print(const pText: string);
begin
  Writeln(pText);
end;

procedure TStock.Clear;
begin
  FCount := 0;
end;

class function TShop.Total: Integer;
begin
  Result := FSecret;
end;

class function TShop.Make: TStock;
begin
  Result := TShop.Create;
end;

class procedure TShop.Reset;
begin
  FSecret := 0;
end;

procedure TShop.Load;
begin
  Writeln('shop');
end;

procedure TShop.Save;
begin
  Writeln('shop');
end;

procedure TShop.Print(pNumber: Integer);
begin
  Writeln(pNumber);
end;

procedure TShop.Clear;
begin
  Writeln('shop');
end;

procedure TMarket.Save;
begin
  Writeln('market');
end;

procedure TMarket.Load;
begin
  Writeln('market');
end;

procedure TMarket.Clear;
begin
  Writeln('market');
end;

class procedure TMarket.Reset;
begin
  Writeln('market');
end;

procedure TLonely.Load;
begin
  Writeln(Shared);
end;

end.
