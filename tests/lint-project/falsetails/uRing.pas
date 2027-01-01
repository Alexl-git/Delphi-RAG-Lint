unit uRing;

{ 2.18, interface-reference-cycle: two objects can hold each other only when one of them gets its reference after both exist, and
  a ring has a name only when the interface tells the class behind it. }

interface

uses
  uInjected;

type
  IDuck = interface
    ['{5B1E0B0A-6C1B-4B1E-9E6E-2C7E0C6B1A01}']
    procedure Quack;
  end;

  ITurkey = interface
    ['{5B1E0B0A-6C1B-4B1E-9E6E-2C7E0C6B1A02}']
    procedure Gobble;
  end;

  { each wraps an object that was there before it }
  TDuckAdapter = class(TInterfacedObject, IDuck)
  private
    FTurkey: ITurkey;
  public
    constructor Create(const ATurkey: ITurkey);
    function Copy: IDuck;
    procedure Quack;
  end;

  TTurkeyAdapter = class(TInterfacedObject, ITurkey)
  private
    FDuck: IDuck;
  public
    constructor Create(const ADuck: IDuck);
    destructor Destroy; override;
    procedure Gobble;
  end;

  IParent = interface
    ['{5B1E0B0A-6C1B-4B1E-9E6E-2C7E0C6B1A03}']
    procedure Add;
  end;

  IChild = interface
    ['{5B1E0B0A-6C1B-4B1E-9E6E-2C7E0C6B1A04}']
    procedure Grow;
  end;

  TChild = class(TInterfacedObject, IChild) // HIT interface-reference-cycle
  private
    FParent: IParent;
  public
    constructor Create(const AParent: IParent);
    procedure Grow;
  end;

  { makes the child that holds it }
  TParent = class(TInterfacedObject, IParent)
  private
    FChild: IChild;
  public
    procedure Add;
  end;

  IDoor = interface
    ['{5B1E0B0A-6C1B-4B1E-9E6E-2C7E0C6B1A05}']
    procedure Open;
  end;

  ILock = interface
    ['{5B1E0B0A-6C1B-4B1E-9E6E-2C7E0C6B1A06}']
    procedure Turn;
  end;

  TDoor = class(TInterfacedObject, IDoor) // HIT interface-reference-cycle
  private
    FLock: ILock;
  public
    constructor Create(const ALock: ILock);
    procedure Open;
  end;

  { the property can be set later }
  TLock = class(TInterfacedObject, ILock)
  private
    FDoor: IDoor;
  public
    constructor Create(const ADoor: IDoor);
    procedure Turn;
    property Door: IDoor read FDoor write FDoor;
  end;

  ISwan = interface
    ['{5B1E0B0A-6C1B-4B1E-9E6E-2C7E0C6B1A08}']
    procedure Swim;
  end;

  INest = interface
    ['{5B1E0B0A-6C1B-4B1E-9E6E-2C7E0C6B1A09}']
    procedure Build;
  end;

  { nothing ever sets its field }
  TSwan = class(TInterfacedObject, ISwan)
  private
    FNest: INest;
  public
    procedure Swim;
  end;

  TNest = class(TInterfacedObject, INest)
  private
    FSwan: ISwan;
  public
    constructor Create(const ASwan: ISwan);
    procedure Build;
  end;

  ICat = interface
    ['{5B1E0B0A-6C1B-4B1E-9E6E-2C7E0C6B1A0A}']
    procedure Purr;
  end;

  IDog = interface
    ['{5B1E0B0A-6C1B-4B1E-9E6E-2C7E0C6B1A0B}']
    procedure Bark;
  end;

  { a container sets both fields }
  TCat = class(TInterfacedObject, ICat) // HIT interface-reference-cycle
  private
    [Inject]
    FDog: IDog;
  public
    procedure Purr;
  end;

  TDog = class(TInterfacedObject, IDog)
  private
    [Inject]
    FCat: ICat;
  public
    procedure Bark;
  end;

  IText = interface
    ['{5B1E0B0A-6C1B-4B1E-9E6E-2C7E0C6B1A07}']
    function Value: string;
  end;

  { four classes are an IText: who stands behind Next nobody can tell }
  TPlain = class(TInterfacedObject, IText)
  public
    Next: IText;
    function Value: string;
  end;

  TUpper = class(TInterfacedObject, IText)
  public
    Next: IText;
    function Value: string;
  end;

  TLower = class(TInterfacedObject, IText)
  public
    Next: IText;
    function Value: string;
  end;

  TQuoted = class(TInterfacedObject, IText)
  public
    Next: IText;
    function Value: string;
  end;

implementation

uses
  System.SysUtils;

function TPlain.Value: string;
begin
  Result:= Next.Value;
end;

function TUpper.Value: string;
begin
  Result:= UpperCase(Next.Value);
end;

function TLower.Value: string;
begin
  Result:= LowerCase(Next.Value);
end;

function TQuoted.Value: string;
begin
  Result:= QuotedStr(Next.Value);
end;

procedure TSwan.Swim;
begin
  if FNest <> nil then FNest.Build;
end;

constructor TNest.Create(const ASwan: ISwan);
begin
  inherited Create;
  FSwan:= ASwan;
end;

procedure TNest.Build;
begin
  FSwan.Swim;
end;

procedure TCat.Purr;
begin
  FDog.Bark;
end;

procedure TDog.Bark;
begin
  FCat.Purr;
end;

{ a constructor only reads the field it is given }
function TDuckAdapter.Copy: IDuck;
begin
  Result:= TDuckAdapter.Create(FTurkey);
end;

constructor TDuckAdapter.Create(const ATurkey: ITurkey);
begin
  inherited Create;
  FTurkey:= ATurkey;
end;

procedure TDuckAdapter.Quack;
begin
  FTurkey.Gobble;
end;

constructor TTurkeyAdapter.Create(const ADuck: IDuck);
begin
  inherited Create;
  Self.FDuck:= ADuck;
end;

destructor TTurkeyAdapter.Destroy;
begin
  FDuck:= nil;
  inherited;
end;

procedure TTurkeyAdapter.Gobble;
begin
  FDuck.Quack;
end;

constructor TChild.Create(const AParent: IParent);
begin
  inherited Create;
  FParent:= AParent;
end;

procedure TChild.Grow;
begin
  FParent.Add;
end;

procedure TParent.Add;
begin
  FChild:= TChild.Create(Self);
end;

constructor TDoor.Create(const ALock: ILock);
begin
  inherited Create;
  FLock:= ALock;
end;

procedure TDoor.Open;
begin
  FLock.Turn;
end;

constructor TLock.Create(const ADoor: IDoor);
begin
  inherited Create;
  FDoor:= ADoor;
end;

procedure TLock.Turn;
begin
  FDoor.Open;
end;

end.