unit Fixture;

interface

uses
  System.Classes;

type
  TAnimal = class
    Name: string;
  end;
  TCat = class(TAnimal)
  end;
  TDog = class(TAnimal)
  end;
  IVoice = interface
  end;
  TVoice = class(TInterfacedObject, IVoice)
  end;
  PNumber = ^Integer;
  TBag = class
  private
    FNext: TAnimal;
    function GetAny(AIndex: Integer): Pointer;
  public
    property Any[AIndex: Integer]: Pointer read GetAny;
    property Next: TAnimal read FNext write FNext;
    procedure Fit(C: Boolean; ACat: TCat; ADog: TDog; I: Integer; D: Double; const S: string; Ch: Char);
    procedure Misfit(C: Boolean; ACat: TCat; const V: Variant; const AVoice: IVoice; AObject: TVoice; P: PNumber; Q: Pointer);
  end;

procedure Run;

implementation

const
  LIMIT = 7;
  YES = 'yes';
  NO = 'no';

function TBag.GetAny(AIndex: Integer): Pointer;
begin
  Result:= FNext;
end;

procedure TBag.Fit(C: Boolean; ACat: TCat; ADog: TDog; I: Integer; D: Double; const S: string; Ch: Char);
var
  T: string;
  N: Integer;
  F: Double;
  B: Boolean;
begin
  if C then
    Next:= ACat
  else
    Next:= ADog;
  Writeln(Next.ClassName);
  if C then
    Next:= nil
  else
    Next:= TAnimal(Any[0]);
  if C then
    N:= I + 1
  else
    N:= LIMIT;
  if C then
    F:= I
  else
    F:= D * 2;
  if C then
    T:= S + Ch
  else
    T:= Ch;
  if C then
    B:= I > 3
  else
    B:= not C;
  Writeln(N, F:0:1, T, B);
end;

procedure TBag.Misfit(C: Boolean; ACat: TCat; const V: Variant; const AVoice: IVoice; AObject: TVoice; P: PNumber; Q: Pointer);
var
  N: Integer;
  T: string;
  L: IVoice;
  Z: PChar;
  W: Int64;
begin
  if C then
    Next:= ACat
  else
    Next:= Any[0];
  if C then
    N:= V
  else
    N:= 1;
  if C then
    T:= 'x'
  else
    T:= V;
  if C then
    L:= AVoice
  else
    L:= AObject;
  if C then
    Z:= 'yes'
  else
    Z:= 'no';
  Write(Z);
  W:= N;
  if C then
    Q:= Pointer(W)
  else
    Q:= nil;
  Write(Q = nil);
  if C then
    Z:= YES
  else
    Z:= NO;
  if C then
    Q:= P
  else
    Q:= ACat;
  Writeln(N, T, Z, L <> nil, Q <> nil);
end;

procedure Run;
begin
  var Bag: TBag:= TBag.Create;
  var Cat: TCat:= TCat.Create;
  var Dog: TDog:= TDog.Create;
  var Voice: TVoice:= TVoice.Create;
  var Kept: IVoice:= Voice;
  try
    for var C: Boolean in [False, True] do
    begin
      Bag.Fit(C, Cat, Dog, 4, 0.5, 'ab', 'c');
      Bag.Misfit(C, Cat, 3, Kept, Voice, nil, nil);
    end;
  finally
    Dog.Free;
    Cat.Free;
    Bag.Free;
  end;
end;

end.