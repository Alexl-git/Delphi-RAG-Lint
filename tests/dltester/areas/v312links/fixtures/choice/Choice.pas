unit Choice;

{ v312links choice: one overload is proven by the types of the arguments. Each expected target was taken from the compiler. }

interface

type
  TBase = class
  end;

  TDerived = class(TBase)
  end;

  IFirst = interface
  end;

  ISecond = interface
  end;

  TBoth = class(TInterfacedObject, IFirst, ISecond)
  end;

  TColour = (coRed, coGreen);
  TColours = set of TColour;
  TNames = array of string;

  TSink = class
    procedure Put(const V: string); overload;
    procedure Put(V: Integer); overload;
    procedure Put(V: Int64); overload;
    procedure Put(V: Double); overload;
    procedure Put(V: Boolean); overload;
    procedure Put(V: Char); overload;
    procedure Put(V: TBase); overload;
    procedure Put(V: TColour); overload;
    procedure Put(V: TColours); overload;
    procedure Take(V: IFirst); overload;
    procedure Take(V: ISecond); overload;
    procedure Pair(const N: string; V: TBase); overload;
    procedure Pair(const N: string; const V: string); overload;
    procedure Pair(const N: string; V: Integer); overload;
    procedure Pair(V: TBase); overload;
    procedure Gen(V: Integer); overload;
    procedure Gen<T>(const V: T); overload;
    procedure Gen<T>(const V, W: T); overload;
  end;

  TBag<T> = class
    procedure Add(const V: T); overload;
    procedure Add(const V: array of T); overload;
    procedure Add(const V: TBag<T>); overload;
  end;

  TNameBag = class(TBag<string>)
  end;

const
  MARK = '#';
  WORDS = 'two words';

procedure Run(ASink: TSink; ABag: TBag<Integer>; ANames: TNameBag; AUnknown: TNotDeclared);

implementation

procedure TSink.Put(const V: string); begin end;
procedure TSink.Put(V: Integer); begin end;
procedure TSink.Put(V: Int64); begin end;
procedure TSink.Put(V: Double); begin end;
procedure TSink.Put(V: Boolean); begin end;
procedure TSink.Put(V: Char); begin end;
procedure TSink.Put(V: TBase); begin end;
procedure TSink.Put(V: TColour); begin end;
procedure TSink.Put(V: TColours); begin end;
procedure TSink.Take(V: IFirst); begin end;
procedure TSink.Take(V: ISecond); begin end;
procedure TSink.Pair(const N: string; V: TBase); begin end;
procedure TSink.Pair(const N: string; const V: string); begin end;
procedure TSink.Pair(const N: string; V: Integer); begin end;
procedure TSink.Pair(V: TBase); begin end;
procedure TSink.Gen(V: Integer); begin end;
procedure TSink.Gen<T>(const V: T); begin end;
procedure TSink.Gen<T>(const V, W: T); begin end;
procedure TBag<T>.Add(const V: T); begin end;
procedure TBag<T>.Add(const V: array of T); begin end;
procedure TBag<T>.Add(const V: TBag<T>); begin end;

procedure Run(ASink: TSink; ABag: TBag<Integer>; ANames: TNameBag; AUnknown: TNotDeclared);
var
  Text : string;
  Count: Integer;
  Child: TDerived;
  Both : TBoth;
  List : TNames;
begin
  ASink.Put(Text + 'x');
  ASink.Put(Length(Text));
  ASink.Put(MARK);
  ASink.Put(WORDS);
  ASink.Put(Count > 1);
  ASink.Put(Child);
  ASink.Put(coGreen);
  ASink.Put([coRed, coGreen]);
  ASink.Put(if Count > 1 then 'more' else Text);
  ASink.Put(Length(List));
  ASink.Put(AUnknown);
  ASink.Take(Both);
  ASink.Pair('child', Child);
  ASink.Pair('count', Count);
  ASink.Pair('unknown', AUnknown);
  ASink.Gen(Count);
  ASink.Gen(Text);
  ASink.Gen<Integer>(Count);
  ASink.Gen<string>(Text, Text);
  ABag.Add(Count);
  ABag.Add(ABag);
  ANames.Add(Text);
  ANames.Add(List);
end;

end.
