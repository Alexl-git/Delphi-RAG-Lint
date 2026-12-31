unit EfMakeLib;

interface

type
  TObjs = class
  private
    FCount: Integer;
    FLast : TObject;
  public
    procedure Add(pItem: TObject);
    property Count: Integer read FCount;
  end;

  TOpenObjs = class(TObjs)
  protected
    procedure Insert(pItem: TObject); virtual;
  public
    procedure Append(pItem: TObject); virtual;
    function Has(pItem: TObject): Boolean; virtual;
  end;

  TNotify = procedure(pSender: TObject) of object;

  TBase = class
  protected
    FSize: Integer;
    procedure Init; virtual;
  public
    constructor Create;
    property Size: Integer read FSize;
  end;

  TMiddle = class(TBase)
  private
    FName: string;
  public
    constructor Create;
  end;

  TTwoLevels = class(TMiddle)
  private
    FItems: TObjs;
  public
    constructor Create;
    destructor Destroy; override;
  end;

  TOwned = class
  private
    FOwner: TObjs;
  public
    constructor Create(pOwner: TObjs);
    property Owner: TObjs read FOwner;
  end;

  TOwnedBelow = class(TOwned)
  private
    FTag: Integer;
  public
    constructor Create(pOwner: TObjs);
    property Tag: Integer read FTag;
  end;

  TInList = class
  private
    FSize: Integer;
  public
    constructor Create;
    property Size: Integer read FSize;
  end;

  TInListBelow = class(TInList)
  private
    FMore: Integer;
  public
    constructor Create;
    property More: Integer read FMore;
  end;

  TInClassList = class
  private
    class var FAll: TObjs;
  private
    FSize: Integer;
  public
    constructor Create;
    property Size: Integer read FSize;
  end;

  TCounted = class
  private
    class var FMade: Integer;
  private
    FSize: Integer;
  public
    constructor Create;
    class property Made: Integer read FMade;
    property Size: Integer read FSize;
  end;

  TNamesLast = class
  private
    FSize: Integer;
  public
    constructor Create;
    property Size: Integer read FSize;
  end;

  TGivesSelf = class
  private
    FSize: Integer;
  public
    constructor Create;
    property Size: Integer read FSize;
  end;

  TGivesMethod = class
  private
    FSize: Integer;
    procedure Changed(pSender: TObject);
  public
    constructor Create;
    property Size: Integer read FSize;
  end;

  TInitBelow = class(TBase)
  protected
    procedure Init; override;
  end;

  TAfter = class
  private
    FSize: Integer;
  public
    procedure AfterConstruction; override;
    property Size: Integer read FSize;
  end;

  TMakesOne = class
  private
    FInner: TInList;
  public
    constructor Create;
    property Inner: TInList read FInner;
  end;

  TIntoOther = class
  private
    FSize: Integer;
  public
    constructor Create;
    property Size: Integer read FSize;
  end;

var
  AllObjects: TObjs;
  OpenObjects: TOpenObjs;
  Handler   : TNotify;
  LastSize  : Integer;

procedure KeepObject(pItem: TObject);
procedure KeepHandler(pHandler: TNotify);

implementation

procedure KeepObject(pItem: TObject);
begin
  AllObjects.Add(pItem);
end;

procedure KeepHandler(pHandler: TNotify);
begin
  Handler:= pHandler;
end;

procedure TObjs.Add(pItem: TObject);
begin
  FLast:= pItem;
  FCount:= FCount + 1;
end;

procedure TOpenObjs.Insert(pItem: TObject);
begin
  FLast:= pItem;
end;

procedure TOpenObjs.Append(pItem: TObject);
begin
  Insert(pItem);
end;

function TOpenObjs.Has(pItem: TObject): Boolean;
begin
  Result:= FLast = pItem;
end;

procedure TBase.Init;
begin
  FSize:= 1;
end;

constructor TBase.Create;
begin
  inherited Create;
  Init;
end;

constructor TMiddle.Create;
begin
  inherited Create;
  FName:= 'AllObjects.Add(Self)';  // AllObjects.Add(Self) in a comment
end;

constructor TTwoLevels.Create;
begin
  inherited;
  FItems:= TObjs.Create;
  FItems.Add(nil);
end;

destructor TTwoLevels.Destroy;
begin
  FItems.Free;
  inherited;
end;

constructor TOwned.Create(pOwner: TObjs);
begin
  inherited Create;
  FOwner:= pOwner;
  if pOwner <> nil then pOwner.Add(Self);
end;

constructor TOwnedBelow.Create(pOwner: TObjs);
begin
  inherited Create(pOwner);
  FTag:= 1;
end;

constructor TInList.Create;
begin
  inherited Create;
  FSize:= 1;
  AllObjects.Add(Self);
end;

constructor TInListBelow.Create;
begin
  inherited Create;
  FMore:= 1;
end;

constructor TInClassList.Create;
begin
  inherited Create;
  FSize:= 1;
  FAll.Add(Self);
end;

constructor TCounted.Create;
begin
  inherited Create;
  FSize:= 1;
  FMade:= FMade + 1;
end;

constructor TNamesLast.Create;
begin
  inherited Create;
  FSize:= 1;
  LastSize:= FSize;
end;

constructor TGivesSelf.Create;
begin
  inherited Create;
  FSize:= 1;
  KeepObject(Self);
end;

constructor TGivesMethod.Create;
begin
  inherited Create;
  FSize:= 1;
  KeepHandler(Changed);
end;

procedure TGivesMethod.Changed(pSender: TObject);
begin
  FSize:= FSize + 1;
end;

procedure TInitBelow.Init;
begin
  inherited Init;
  AllObjects.Add(Self);
end;

procedure TAfter.AfterConstruction;
begin
  inherited AfterConstruction;
  FSize:= 1;
  AllObjects.Add(Self);
end;

constructor TMakesOne.Create;
begin
  inherited Create;
  FInner:= TInList.Create;
end;

constructor TIntoOther.Create;
begin
  inherited Create;
  FSize:= 1;
  AllObjects.FCount:= FSize;
end;

end.
