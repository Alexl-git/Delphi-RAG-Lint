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
  LKid   : TKid;
  LLists : TLists;
  LArray : array[0..1] of TItems;
  LMany  : TArray<TItems>;
  LThings: IThings;
  LMore  : IMoreThings;
  LPoints: TPoints;
  LAt    : PPoints;
begin
  LItems:= TItems.Create;
  LKid  := TKid.Create;
  LLists:= TLists.Create;
  try
    LItems.Items[1]:= LItems.Items[2] + LItems.Items['abc'];
    Write(LItems.Items [3], LItems . Items[4], ' ');
    Write(LKid.Items[5], ' ');
    LArray[0]:= LItems;
    LMany:= [LItems];
    Write(LArray[0].Items[6], LMany[0].Items[7], ' ');
    Write(LLists.One.Items[8], LLists.First.Items[9], ' ');
    Write(LLists.Lists[0].Items[10], LLists.Named[0].Items[11], ' ');
    LThings:= TThings.Create;
    LMore:= TThings.Create;
    Write(LThings.Things[1], LMore.Things[2], ' ');
    LPoints.Base:= 40;
    LAt:= @LPoints;
    Write(LPoints.Points[1], LAt^.Points[2], ' ');
    Write(LItems.Items[
      12], ' '); // an open bracket
  finally
    LLists.Free;
    LKid.Free;
    LItems.Free;
  end;
end;

end.
