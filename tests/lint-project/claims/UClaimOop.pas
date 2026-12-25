unit UClaimOop;

interface

uses
  System.Classes;

type
  TOopReader = class
  private
    FWidth: Integer;
    FName: string;
    function GetWidth: Integer;
    procedure SetWidth(pValue: Integer);
    function GetName: string;
    procedure SetName(const pValue: string);
    function GetSize: Integer;
  public
    property Width: Integer read GetWidth write SetWidth;
    property Name: string read GetName write SetName;
    property Size: Integer read GetSize;
  end;

  TOopBase = class
  private
    FList: TStringList;
  protected
    FState: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Paint; virtual;
    procedure Fixed;
    procedure Resize; virtual;
    procedure Hidden; virtual;
  end;

  TOopNoInherited = class(TOopBase)
  private
    FOwn: TStringList;
  public
    constructor Create; // OK ctor-dtor-no-inherited
    destructor Destroy; override;
    procedure Paint; override;
  end;

  TOopComponent = class(TComponent)
  private
    FOwn: TStringList;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

  TOopGood = class(TOopBase)
  private
    FOwn: TStringList;
  public
    constructor Create;
    destructor Destroy; override; // OK destructor-no-override
  end;

  TOopPlainDtor = class
  public
    destructor Destroy; // HIT destructor-no-override destructor-without-override
  end;

  TOopPlainDtorChild = class(TOopBase)
  public
    destructor Destroy; // HIT destructor-no-override destructor-without-override
  end;

  TOopReintroducedDtor = class(TComponent)
  public
    destructor Destroy; reintroduce; // HIT destructor-no-override destructor-without-override
  end;

  TOopHides = class(TOopBase)
  protected
    FState: Integer; // HITX redeclares-ancestor-member member-hides-ancestor-member
  public
    procedure Fixed; // HITX redeclares-ancestor-member member-hides-ancestor-member
    procedure Resize; // HIT redeclares-ancestor-member hides-ancestor-virtual
    procedure Paint; override; // OK redeclares-ancestor-member
  end;

  TOopAbstract = class
  public
    procedure Load; virtual; abstract;
    function Total: Integer; virtual; abstract;
  end;

  TOopHalf = class(TOopAbstract) // SILENT abstract-left-open abstract-method-not-overridden
  public
    procedure Load; override;
  end;

  TOopNone = class(TOopAbstract) // HITX abstract-left-open abstract-method-not-overridden
  public
    procedure Other;
  end;

  TOopQuarter = class(TOopHalf) // HITX abstract-left-open abstract-method-not-overridden
  public
    procedure Load; override;
  end;

  TOopWhole = class(TOopHalf) // OK abstract-left-open
  public
    function Total: Integer; override;
  end;

  TOopInit = class
  private
    FCount: Integer;
    FText: string;
    FItem: TObject;
    FReady: Boolean;
    FStart: Integer;
  public
    constructor Create;
    function Sum: Integer;
  end;

  TOopNeverOver = class
  public
    procedure Alone; virtual; // HITX virtual-not-overridden virtual-never-overridden
    procedure AloneDynamic; dynamic; // HITX virtual-not-overridden virtual-never-overridden
    function AloneFunc: Integer; virtual; // HITX virtual-not-overridden virtual-never-overridden
    procedure Used; virtual; // OK virtual-not-overridden
  end;

  TOopOver = class(TOopNeverOver)
  public
    procedure Used; override;
  end;

  TOopStringsHelper = class helper for TStrings
  public
    procedure AddOnce(const pText: string);
    procedure Clear; // SILENT redeclares-ancestor-member member-hides-ancestor-member
  end;

procedure MakeAbstract;

implementation

{ TOopReader }

function TOopReader.GetWidth: Integer;
begin
  Result := Width; // HIT property-in-own-accessor property-references-itself
end;

procedure TOopReader.SetWidth(pValue: Integer);
begin
  if pValue <> FWidth then
    Width := pValue; // HIT property-in-own-accessor property-references-itself
end;

function TOopReader.GetName: string;
begin
  Result := Self.Name; // HIT property-in-own-accessor property-references-itself
end;

procedure TOopReader.SetName(const pValue: string);
begin
  FName := pValue; // OK property-in-own-accessor
end;

function TOopReader.GetSize: Integer;
begin
  Result := Width * 2; // OK property-in-own-accessor
end;

{ TOopBase }

constructor TOopBase.Create;
begin
  inherited Create;
  FList := TStringList.Create;
end;

destructor TOopBase.Destroy;
begin
  FList.Free;
  inherited Destroy;
end;

procedure TOopBase.Paint;
begin
  Inc(FState);
end;

procedure TOopBase.Fixed;
begin
  Inc(FState);
end;

procedure TOopBase.Resize;
begin
  Inc(FState);
end;

procedure TOopBase.Hidden;
begin
  Inc(FState);
end;

{ TOopNoInherited }

constructor TOopNoInherited.Create; // HIT ctor-dtor-no-inherited missing-inherited-ctor
begin
  FOwn := TStringList.Create;
end;

destructor TOopNoInherited.Destroy; // HIT ctor-dtor-no-inherited missing-inherited-dtor
begin
  FOwn.Free;
end;

procedure TOopNoInherited.Paint;
begin
  inherited;
end;

{ TOopComponent }

constructor TOopComponent.Create(AOwner: TComponent); // HIT ctor-dtor-no-inherited missing-inherited-ctor
begin
  FOwn := TStringList.Create;
end;

destructor TOopComponent.Destroy; // HIT ctor-dtor-no-inherited missing-inherited-dtor
begin
  FOwn.Free;
end;

{ TOopGood }

constructor TOopGood.Create; // OK ctor-dtor-no-inherited
begin
  inherited Create;
  FOwn := TStringList.Create;
end;

destructor TOopGood.Destroy; // OK ctor-dtor-no-inherited
begin
  FOwn.Free;
  inherited;
end;

{ TOopPlainDtor }

destructor TOopPlainDtor.Destroy;
begin
  inherited;
end;

{ TOopPlainDtorChild }

destructor TOopPlainDtorChild.Destroy;
begin
  inherited;
end;

{ TOopReintroducedDtor }

destructor TOopReintroducedDtor.Destroy;
begin
  inherited Destroy;
end;

{ TOopHides }

procedure TOopHides.Fixed;
begin
  Inc(FState);
end;

procedure TOopHides.Resize;
begin
  Inc(FState);
end;

procedure TOopHides.Paint;
begin
  inherited;
  Inc(FState);
end;

{ TOopHalf }

procedure TOopHalf.Load;
begin
end;

{ TOopNone }

procedure TOopNone.Other;
begin
end;

{ TOopQuarter }

procedure TOopQuarter.Load;
begin
  inherited;
end;

{ TOopWhole }

function TOopWhole.Total: Integer;
begin
  Result := 1;
end;

{ TOopInit }

constructor TOopInit.Create;
begin
  inherited Create;
  FCount := 0; // HIT field-set-to-zero redundant-field-init
  FText := ''; // HIT field-set-to-zero redundant-field-init
  FItem := nil; // HIT field-set-to-zero redundant-field-init
  FReady := False; // HIT field-set-to-zero redundant-field-init
  FStart := 1; // OK field-set-to-zero
end;

function TOopInit.Sum: Integer;
begin
  Result := FCount + FStart + Length(FText);
  if FReady and (FItem <> nil) then
    Inc(Result);
end;

{ TOopNeverOver }

procedure TOopNeverOver.Alone;
begin
end;

procedure TOopNeverOver.AloneDynamic;
begin
end;

function TOopNeverOver.AloneFunc: Integer;
begin
  Result := 1;
end;

procedure TOopNeverOver.Used;
begin
end;

{ TOopOver }

procedure TOopOver.Used;
begin
  inherited;
end;

{ TOopStringsHelper }

procedure TOopStringsHelper.AddOnce(const pText: string);
begin
  if IndexOf(pText) < 0 then
    Add(pText);
end;

procedure TOopStringsHelper.Clear;
begin
  BeginUpdate;
  EndUpdate;
end;

procedure UseOne(pItem: TOopAbstract);
begin
  pItem.Load;
end;

procedure MakeAbstract;
var
  Item: TOopAbstract;
  Half: TOopHalf;
  Whole: TOopWhole;
begin
  Item := TOopAbstract.Create; // HITX abstract-class-created abstract-method-instantiation
  try
    Item.Load;
  finally
    Item.Free;
  end;
  Half := TOopHalf.Create; // HITX abstract-class-created abstract-method-instantiation
  try
    Half.Load;
  finally
    Half.Free;
  end;
  UseOne(TOopNone.Create); // HITX abstract-class-created abstract-method-instantiation
  Whole := TOopWhole.Create; // OK abstract-class-created
  try
    Whole.Load;
  finally
    Whole.Free;
  end;
end;

end.
