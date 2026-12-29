unit Faces;

interface

type
  IShape = interface
  end;
  IRound = interface(IShape)
  end;
  IBall = interface(IRound)
  end;
  IPrice = interface
  end;
  TBothFar = class(TInterfacedObject, IShape, IRound)
  end;
  TBothNear = class(TInterfacedObject, IRound, IShape)
  end;
  TOne = class(TInterfacedObject, IRound)
  end;
  THeir = class(TOne, IShape)
  end;
  TJump = class(TInterfacedObject, IBall, IShape)
  end;
  TPriced = class(TInterfacedObject, IShape, IPrice)
  end;
  TBase = class
    constructor Create(const AShape: IShape); overload; // @make-shape
    constructor Create(const AShape: IShape; ACount: Integer); overload; // @make-shape-count
  end;
  TNear = class(TBase)
    constructor Create(const AShape: IRound); overload; // @make-round
    constructor Create(const AShape: IRound; ACount: Integer); overload; // @make-round-count
  end;
  TLast = class(TNear)
  end;
  TOwner = class(TInterfacedObject, IShape, IRound)
    procedure Make;
    class procedure Tell;
    class procedure Deep;
    procedure Say;
  end;
  TOwnerClass = class of TOwner;
  TOut = class
    class procedure Put(const AShape: IShape); overload; static; // @shape
    class procedure Put(const ARound: IRound); overload; static; // @round
    class procedure Three(const AShape: IShape); overload; static; // @three-shape
    class procedure Three(const ARound: IRound); overload; static; // @three-round
    class procedure Three(const ABall: IBall); overload; static; // @three-ball
    class procedure Item(AItem: TObject); overload; static; // @item-object
    class procedure Item(AItem: TClass); overload; static; // @item-class
    class procedure Item(const AItem: IShape); overload; static; // @item-shape
    class procedure Own(AItem: TOwner); overload; static; // @own-object
    class procedure Own(AItem: TOwnerClass); overload; static; // @own-class
  end;

procedure Run;

implementation

class procedure TOut.Put(const AShape: IShape);
begin
  Writeln('shape');
end;

class procedure TOut.Put(const ARound: IRound);
begin
  Writeln('round');
end;

class procedure TOut.Three(const AShape: IShape);
begin
  Writeln('three-shape');
end;

class procedure TOut.Three(const ARound: IRound);
begin
  Writeln('three-round');
end;

class procedure TOut.Three(const ABall: IBall);
begin
  Writeln('three-ball');
end;

class procedure TOut.Item(AItem: TObject);
begin
  Writeln('item-object');
end;

class procedure TOut.Item(AItem: TClass);
begin
  Writeln('item-class');
end;

class procedure TOut.Item(const AItem: IShape);
begin
  Writeln('item-shape');
end;

class procedure TOut.Own(AItem: TOwner);
begin
  Writeln('own-object');
end;

class procedure TOut.Own(AItem: TOwnerClass);
begin
  Writeln('own-class');
end;

constructor TBase.Create(const AShape: IShape);
begin
  Writeln('make-shape');
end;

constructor TBase.Create(const AShape: IShape; ACount: Integer);
begin
  Writeln('make-shape-count');
end;

constructor TNear.Create(const AShape: IRound);
begin
  Writeln('make-round');
end;

constructor TNear.Create(const AShape: IRound; ACount: Integer);
begin
  Writeln('make-round-count');
end;

procedure TOwner.Make;
begin
  TLast.Create(Self); // face-self-nearer-class
  TLast.Create(Self, 1); // face-self-nearer-class-two
end;

class procedure TOwner.Tell;
begin
  TOut.Item(Self); // self-of-class-method
  TOut.Own(Self); // self-of-class-method-own
end;

class procedure TOwner.Deep;

  procedure Inner;
  begin
    TOut.Item(Self); // self-of-class-method-nested
  end;

begin
  Inner;
end;

procedure TOwner.Say;
begin
  TOut.Item(Self); // self-of-method
  TOut.Own(Self); // self-of-method-own
end;

procedure Run;
var
  Far: TBothFar;
  Near: TBothNear;
  One: TOne;
  Heir: THeir;
  Jump: TJump;
  Priced: TPriced;
  Owner: TOwner;
begin
  Owner:= TOwner.Create;
  Owner.Make;
  TOwner.Tell;
  TOwner.Deep;
  Owner.Say;
  Far:= TBothFar.Create;
  Near:= TBothNear.Create;
  One:= TOne.Create;
  Heir:= THeir.Create;
  Jump:= TJump.Create;
  Priced:= TPriced.Create;
  TOut.Put(Far); // face-ancestor-listed-first
  TOut.Put(Near); // face-ancestor-listed-last
  TOut.Put(One); // face-one-listed
  TOut.Put(Heir); // face-ancestor-listed-again
  TOut.Put(Jump); // face-only-ancestor-listed
  TOut.Three(Jump); // face-three
  TOut.Put(Priced); // face-other
end;

end.
