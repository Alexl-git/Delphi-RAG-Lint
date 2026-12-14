unit OpqB;

interface

uses
  LibStr;

type
  TFoo = class
  public
    procedure Bar;
  end;

  TFooArr = array of TFoo;

  TWork = class
  private
    FCount: Integer;
    FFoo: TFoo;
    procedure Tick(N: Integer);
  public
    function Make: TJObj;
    procedure Run(const pText: string; const L: TFooArr);
    procedure Outer;
  end;

function NewDoc: TJObj;
function MakeFoo: TFoo;
function FooList: TFooArr;
function NewDoc2(N: Integer): TJObj;

implementation

procedure TFoo.Bar;
begin
end;

function NewDoc: TJObj;
begin
  Result := TJObj.Create;
end;

function MakeFoo: TFoo;
begin
  Result := TFoo.Create;
end;

function FooList: TFooArr;
begin
  Result := nil;
end;

procedure TWork.Tick(N: Integer);
begin
end;

function TWork.Make: TJObj;
begin
  Result := nil;
end;

procedure TWork.Run(const pText: string; const L: TFooArr);
var
  S0: string;
  D0: TJObj;
  G2: TFoo;
begin
  S0 := pText;
  S0.StartsWith('a');
  D0 := NewDoc;
  D0.AddPair('a', 'b');
  var H := MakeFoo();
  H.Bar;
  var X := TFoo.Create;
  X.Bar;
  for var Y in L do
    Y.Bar;
  var F := MakeFoo;
  F.Bar;
  var Doc := NewDoc;
  Doc.AddPair('c', 'd');
  var S := pText;
  S.StartsWith('e');
  var T := pText.Trim;
  T.StartsWith('f');
  for var Part in pText.Split(',') do
    Part.StartsWith('g');
  var W := Make;
  W.AddPair('h', 'i');
  for var G in FooList do
    G.Bar;
  for G2 in FooList do
    G2.Bar;
  var Doc2 := NewDoc2(1);
  Doc2.AddPair('j', 'k');
end;

procedure TWork.Outer;

  procedure Inner;

    procedure Deeper;
    begin
      Tick(3);
    end;

  begin
    Tick(1);
    FCount := FCount + 1;
    Self.Tick(2);
    FFoo.Bar;
    Deeper;
  end;

begin
  Inner;
  Tick(0);
  Self.Tick(5);
  FFoo.Bar;
end;

function NewDoc2(N: Integer): TJObj;
begin
  Result := nil;
end;

end.
