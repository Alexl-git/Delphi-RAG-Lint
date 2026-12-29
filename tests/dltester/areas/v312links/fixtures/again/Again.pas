unit Again;

interface

type
  TWhole = Integer;
  TOwnWhole = type Integer;
  TPiece = class
  end;
  TBag<T> = class
    function Drop(const AItem: T): Integer; // @far-drop
    function Code(const AItem: T): Integer; virtual; // @far-code
    function Many(const AItems: array of T): Integer; overload; // @far-many
    function Find(AItem: T): Integer; overload; // @far-find
    function Find(AItem: TObject): Integer; overload; // @far-find-object
    function Pick(AItem: Integer): Integer; overload; // @far-pick
  end;
  TMiddle<K> = class(TBag<K>)
  end;
  TPieces = class(TMiddle<TPiece>)
    function Drop(AItem: TPiece): Integer; overload; // @near-drop
    function Code(const AItem: TPiece): Integer; override; // @near-code
    function Many(const AItems: array of TPiece): Integer; overload; // @near-many
    function Find(AItem: TPiece): Integer; overload; // @near-find
    function Pick(AItem: TWhole): Integer; overload; // @near-pick
    procedure Inside(APiece: TPiece);
  end;
  TPairs<T> = class(TBag<T>)
    function Drop(AItem: T): Integer; overload; // @pair-drop
    procedure Inside(AItem: T);
  end;
  TFirst = class
    function Size(AValue: Longint): Integer; overload; virtual; // @first-size
    function Size(const AValue: string): Integer; overload; virtual; // @first-text
    function Mark(AValue: Integer): Integer; overload; // @first-mark
    function Mark(const AValue: string): Integer; overload; // @first-mark-text
    function Kind(AValue: Integer): Integer; overload; // @first-kind
  end;
  TSecond = class(TFirst)
    function Size(AValue: TWhole): Integer; override; // @second-size
    function Mark(const AValue: Integer): Integer; overload; // @second-mark
    function Kind(AValue: TOwnWhole): Integer; overload; // @second-kind
  end;

function Told(const AText: string): Integer;
procedure Run;

implementation

function Told(const AText: string): Integer;
begin
  Writeln(AText);
  Result:= 0;
end;

function TBag<T>.Drop(const AItem: T): Integer;
begin
  Result:= Told('far-drop');
end;

function TBag<T>.Code(const AItem: T): Integer;
begin
  Result:= Told('far-code');
end;

function TBag<T>.Many(const AItems: array of T): Integer;
begin
  Result:= Told('far-many');
end;

function TBag<T>.Find(AItem: T): Integer;
begin
  Result:= Told('far-find');
end;

function TBag<T>.Find(AItem: TObject): Integer;
begin
  Result:= Told('far-find-object');
end;

function TBag<T>.Pick(AItem: Integer): Integer;
begin
  Result:= Told('far-pick');
end;

function TPieces.Drop(AItem: TPiece): Integer;
begin
  Result:= Told('near-drop');
end;

function TPieces.Code(const AItem: TPiece): Integer;
begin
  Result:= Told('near-code');
end;

function TPieces.Many(const AItems: array of TPiece): Integer;
begin
  Result:= Told('near-many');
end;

function TPieces.Find(AItem: TPiece): Integer;
begin
  Result:= Told('near-find');
end;

function TPieces.Pick(AItem: TWhole): Integer;
begin
  Result:= Told('near-pick');
end;

procedure TPieces.Inside(APiece: TPiece);
begin
  Drop(APiece); // again-inside
  Code(APiece); // again-inside-override
  Self.Drop(APiece); // again-inside-self
end;

function TPairs<T>.Drop(AItem: T): Integer;
begin
  Result:= Told('pair-drop');
end;

procedure TPairs<T>.Inside(AItem: T);
begin
  Drop(AItem); // again-inside-generic
end;

function TFirst.Size(AValue: Longint): Integer;
begin
  Result:= Told('first-size');
end;

function TFirst.Size(const AValue: string): Integer;
begin
  Result:= Told('first-text');
end;

function TFirst.Mark(AValue: Integer): Integer;
begin
  Result:= Told('first-mark');
end;

function TFirst.Mark(const AValue: string): Integer;
begin
  Result:= Told('first-mark-text');
end;

function TFirst.Kind(AValue: Integer): Integer;
begin
  Result:= Told('first-kind');
end;

function TSecond.Size(AValue: TWhole): Integer;
begin
  Result:= Told('second-size');
end;

function TSecond.Mark(const AValue: Integer): Integer;
begin
  Result:= Told('second-mark');
end;

function TSecond.Kind(AValue: TOwnWhole): Integer;
begin
  Result:= Told('second-kind');
end;

procedure Run;
var
  Pieces: TPieces;
  Pairs : TPairs<TPiece>;
  Piece : TPiece;
  Second: TSecond;
  I     : Integer;
  Own   : TOwnWhole;
begin
  Pieces:= TPieces.Create;
  Pairs:= TPairs<TPiece>.Create;
  Piece:= TPiece.Create;
  Second:= TSecond.Create;
  I:= 1;
  Own:= 1;
  Pieces.Inside(Piece);
  Pairs.Inside(Piece);
  Pieces.Drop(Piece); // again-generic
  Pieces.Code(Piece); // again-generic-override
  Pieces.Many([Piece, Piece]); // again-generic-array
  Pieces.Find(Piece); // again-generic-beside-object
  Pieces.Pick(I); // again-other-name
  Pieces.Pick(5); // again-other-name-literal
  Pairs.Drop(Piece); // again-generic-heir
  Second.Size(I); // again-override-other-name
  Second.Size('x'); // again-override-text
  Second.Mark(I); // again-const
  Second.Mark(5); // again-const-literal
  Second.Mark('ab'); // again-const-text
  Second.Kind(I); // open-own-type-integer
  Second.Kind(Own); // open-own-type
end;

end.
