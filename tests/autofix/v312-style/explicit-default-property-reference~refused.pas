unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TItems = class
  strict private
    function GetItem(AIndex: Integer): Integer;
    procedure SetItem(AIndex, AValue: Integer);
    function GetName(const AName: string): Integer;
  public
    property Items[AIndex: Integer]: Integer read GetItem write SetItem; default;
    property Items[const AName: string]: Integer read GetName; default;
  end;

  TKid = class(TItems)
  end;

  TLists = class
  strict private
    FOne: TItems;
    function GetList(AIndex: Integer): TItems;
    function GetNamed(AIndex: Integer): TItems;
  public
    constructor Create;
    destructor Destroy; override;
    function First: TItems;
    property Lists[AIndex: Integer]: TItems read GetList; default;
    property Named[AIndex: Integer]: TItems read GetNamed;
    property One: TItems read FOne;
  end;

  IThings = interface
    ['{0E0A4B7C-1D50-4D63-9E55-0C3D1D3B6A11}']
    function GetThing(AIndex: Integer): Integer;
    property Things[AIndex: Integer]: Integer read GetThing; default;
  end;

  IMoreThings = interface(IThings)
    ['{0E0A4B7C-1D50-4D63-9E55-0C3D1D3B6A12}']
  end;

  TThings = class(TInterfacedObject, IThings, IMoreThings)
  strict private
    function GetThing(AIndex: Integer): Integer;
  end;

  TPoints = record
    Base: Integer;
    function GetPoint(AIndex: Integer): Integer;
    property Points[AIndex: Integer]: Integer read GetPoint; default;
  end;

  PPoints = ^TPoints;

  TOther = class(TItems)
  strict private
    function GetOther(AIndex: Integer): Integer;
  public
    property Others[AIndex: Integer]: Integer read GetOther; default;
  end;

  TOtherKid = class(TOther)
  end;

  THelped = class
  strict private
    function GetHelped(AIndex: Integer): Integer;
  public
    property Items[AIndex: Integer]: Integer read GetHelped; default;
  end;

  THelper = class helper for THelped
    function GetExtra(AIndex: Integer): Integer;
    property Extras[AIndex: Integer]: Integer read GetExtra; default;
  end;

  TBox<T: TItems> = class
    Value: T;
    function Get: Integer;
  end;

  THolder = class
    Inner: TItems;
  end;

  TDerived = class(TItems)
    function Sum: Integer;
  end;

function TOther.GetOther(AIndex: Integer): Integer;
begin
  Result:= 200 + AIndex;
end;

function THelped.GetHelped(AIndex: Integer): Integer;
begin
  Result:= 800 + AIndex;
end;

function THelper.GetExtra(AIndex: Integer): Integer;
begin
  Result:= 900 + AIndex;
end;

function TBox<T>.Get: Integer;
begin
  Result:= Value.Items[1];
end;

function TDerived.Sum: Integer;
begin
  Result:= inherited Items[1] + Items[2] + Self.Items[3];
end;

function TItems.GetItem(AIndex: Integer): Integer;
begin
  Write('<', AIndex, '> ');
  Result:= 100 + AIndex;
end;

procedure TItems.SetItem(AIndex, AValue: Integer);
begin
  Write('[', AIndex, ']=', AValue, ' ');
end;

function TItems.GetName(const AName: string): Integer;
begin
  Result:= Length(AName);
end;

constructor TLists.Create;
begin
  inherited Create;
  FOne:= TItems.Create;
end;

destructor TLists.Destroy;
begin
  FOne.Free;
  inherited Destroy;
end;

function TLists.First: TItems;
begin
  Result:= FOne;
end;

function TLists.GetList(AIndex: Integer): TItems;
begin
  Result:= FOne;
end;

function TLists.GetNamed(AIndex: Integer): TItems;
begin
  Write('named ');
  Result:= FOne;
end;

function TThings.GetThing(AIndex: Integer): Integer;
begin
  Result:= 700 + AIndex;
end;

function TPoints.GetPoint(AIndex: Integer): Integer;
begin
  Result:= Base + AIndex;
end;
procedure Run;
var
  LItems : TItems;
  LOther : TOther;
  LKid   : TOtherKid;
  LHelped: THelped;
  LBox   : TBox<TItems>;
  LHolder: THolder;
  LSum   : TDerived;
  LPoints: TPoints;
  LAt    : PPoints;
  LRaw   : ^TItems;
begin
  LItems := TItems.Create;
  LOther := TOther.Create;
  LKid   := TOtherKid.Create;
  LHelped:= THelped.Create;
  LBox   := TBox<TItems>.Create;
  LHolder:= THolder.Create;
  LSum   := TDerived.Create;
  try
    Write(LOther.Items[1], ' ', LKid.Items[2], ' ', LHelped.Items[3], ' ');
    LBox.Value:= LItems;
    Write(LBox.Get, ' ', LSum.Sum, ' ');
    LHolder.Inner:= LItems;
    with LHolder do
      Write(Inner.Items[4], ' ');
    with LItems do
      Write(Items[5], ' ');
    LPoints.Base:= 40;
    LAt:= @LPoints;
    LRaw:= @LItems;
    Write(LAt.Points[2], ' ', LRaw.Items[6], ' ');
    Write(LItems.{ all }Items[7], LItems
      .Items[8], LItems.
      Items[9], LItems.Items{ all }[10], ' ');
  finally
    LSum.Free;
    LHolder.Free;
    LBox.Free;
    LHelped.Free;
    LKid.Free;
    LOther.Free;
    LItems.Free;
  end;
end;

end.
