unit Boxes;

interface

type
  TSpot = record
    X: Integer;
    Y: Integer;
  end;
  TBox = record
    Left: Integer;
    constructor Create(const ASpot: TSpot); overload; // @own-spot
    constructor Create(const A, B, C, D: Integer); overload; // @own-four
    constructor Create(const ABox: TBox; AGrow: Boolean = False); overload; // @own-box
  end;
  TBoxHelper = record helper for TBox
    class function Create(const A, B, C, D: Integer; AGrow: Boolean = False): TBox; overload; static; // @helper-four
    class function Create(const ASpot: TSpot): TBox; overload; static; // @helper-spot
    class function Create(const ASize: Integer): TBox; overload; static; // @helper-size
  end;
  TRoot = class
    constructor Create; virtual; // @root
    procedure Go; virtual; // @root-go
  end;
  TMiddle = class(TRoot)
    constructor Create(ACount: Integer); reintroduce; virtual; // @middle
    procedure Go(ACount: Integer); reintroduce; virtual; // @middle-go
  end;
  TEmpty = class(TMiddle)
  end;
  TOwned = class
    class constructor Create;
    constructor Create(AOwner: TOwned); virtual; // @owned
    destructor Destroy; override; // @owned-destroy
  end;
  TStyled = class(TOwned)
    class destructor Destroy;
  end;
  TPart = class(TStyled)
    constructor Create(AOwner: TOwned); override;
    destructor Destroy; override;
    procedure Lonely;
  end;
  TOther = class(TStyled)
    constructor Create(AOwner: TOwned); override;
    destructor Destroy; override;
  end;
  TText = record
    class procedure Swap(AOld, ANew: Char); overload; static; // @swap-char
    class procedure Swap(const AOld, ANew: string); overload; static; // @swap-text
  end;
  TLeaf = class(TEmpty)
    constructor Create(ACount: Integer); override;
    procedure Go(ACount: Integer); override;
  end;

procedure Run;

implementation

constructor TBox.Create(const ASpot: TSpot);
begin
  Writeln('own-spot');
end;

constructor TBox.Create(const A, B, C, D: Integer);
begin
  Writeln('own-four');
end;

constructor TBox.Create(const ABox: TBox; AGrow: Boolean);
begin
  Writeln('own-box');
end;

class function TBoxHelper.Create(const A, B, C, D: Integer; AGrow: Boolean): TBox;
begin
  Writeln('helper-four');
end;

class function TBoxHelper.Create(const ASpot: TSpot): TBox;
begin
  Writeln('helper-spot');
end;

class function TBoxHelper.Create(const ASize: Integer): TBox;
begin
  Writeln('helper-size');
end;

constructor TRoot.Create;
begin
  Writeln('root');
end;

procedure TRoot.Go;
begin
  Writeln('root-go');
end;

constructor TMiddle.Create(ACount: Integer);
begin
  Writeln('middle');
end;

procedure TMiddle.Go(ACount: Integer);
begin
  Writeln('middle-go');
end;

class constructor TOwned.Create;
begin
end;

constructor TOwned.Create(AOwner: TOwned);
begin
  Writeln('owned');
end;

destructor TOwned.Destroy;
begin
  Writeln('owned-destroy');
  inherited;
end;

class destructor TStyled.Destroy;
begin
end;

constructor TOther.Create(AOwner: TOwned);
begin
  inherited Create(AOwner); // inherited-named-of-constructor
end;

destructor TOther.Destroy;
begin
  inherited Destroy; // inherited-named-beside-class-destructor
end;

class procedure TText.Swap(AOld, ANew: Char);
begin
  Writeln('swap-char');
end;

class procedure TText.Swap(const AOld, ANew: string);
begin
  Writeln('swap-text');
end;

constructor TPart.Create(AOwner: TOwned);
begin
  inherited; // inherited-beside-class-constructor
end;

destructor TPart.Destroy;
begin
  inherited; // inherited-alone-destroy
end;

procedure TPart.Lonely;
begin
  inherited;
end;

constructor TLeaf.Create(ACount: Integer);
begin
  inherited; // inherited-alone-of-constructor
end;

procedure TLeaf.Go(ACount: Integer);
begin
  inherited; // inherited-alone
end;

procedure Run;
var
  Leaf: TLeaf;
  Box: TBox;
  Spot: TSpot;
begin
  TOther.Create(nil).Free;
  TPart.Create(nil).Free;
  Leaf:= TLeaf.Create(1);
  Leaf.Go(1);
  Spot.X:= 1;
  Box:= TBox.Create(0); // helper-of-named-twice
  Box:= TBox.Create(1, 2, 3, 4); // helper-before-own
  Box:= TBox.Create(Spot); // helper-before-own-same
  Box:= TBox.Create(Box); // helper-has-none
  TText.Swap(#9, 'a'); // char-both
  TText.Swap(#9, StringOfChar(' ', 4)); // open-char-beside-unread
end;

end.
