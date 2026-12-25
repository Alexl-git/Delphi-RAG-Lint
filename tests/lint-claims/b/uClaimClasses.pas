unit uClaimClasses;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

uses
  System.Classes,
  System.SysUtils;

type
  TNode = class
  private
    FOwner: TObject;
    FItems: TList;
  protected
    FDepth: Integer;
    FTitle: string;
  public
    constructor Create(pOwner: TObject);
    destructor Destroy; override;
    procedure Load; virtual;
    procedure Save; virtual;
    function Weight(pFactor: Integer): Integer; virtual;
    property Title: string read FTitle write FTitle;
  end;

  TNoInherited = class(TNode)
  private
    FBuffer: TStringList;
  public
    constructor Create(pOwner: TObject);
    destructor Destroy; override;
    procedure Load; override;
    procedure Save; override;
    function Weight(pFactor: Integer): Integer; override;
  end;

  TNoInheritedToo = class(TNode)
  private
    FBuffer: TStringList;
  public
    constructor CreateSized(pOwner: TObject; pSize: Integer);
    destructor Destroy; override;
    procedure Load; override;
    function Weight(pFactor: Integer): Integer; override;
  end;

  TComp = class(TComponent)
  private
    FStream: TStream;
  public
    constructor Create(pOwner: TComponent); override;
    destructor Destroy; override;
  end;

  TGoodNode = class(TNode)
  private
    FBuffer: TStringList;
  public
    constructor Create(pOwner: TObject);
    destructor Destroy; override;
    procedure Load; override;
  end;

  TLostDestroy = class
  private
    FBuffer: TStringList;
  public
    constructor Create;
    destructor Destroy; //~T:dtor-no-override
  end;

  TLostDestroyComp = class(TComponent)
  public
    destructor Destroy; virtual; //~V:dtor-no-override
  end;

  TLostDestroyDeep = class(TNode)
  public
    destructor Destroy; reintroduce; //~V:dtor-no-override
  end;

  TKeptDestroy = class
  public
    class destructor Done; //~N:dtor-no-override
    destructor Destroy; override; //~N:dtor-no-override
  end;

  TShadow = class(TNode)
  private
    FTotal: Integer;
    Size: Integer;
  public
    function Sum: Integer;
    function Named(Size: Integer): Integer;
    function Deep: Integer;
    function Prop: string;
    function Clean: Integer;
  end;

  TAccess = class
  private
    FValue: Integer;
    FText: string;
    function GetValue: Integer;
    procedure SetText(const pText: string);
    function GetSafe: Integer;
    function GetSize: Integer;
  public
    property Value: Integer read GetValue;
    property Text: string read FText write SetText;
    property Safe: Integer read GetSafe;
    property Size: Integer read GetSize;
  end;

  TOpenFields = class
  public
    Total: Integer; //~T:public-field
    FirstName, LastName: string; //~V:public-field
    procedure Clear;
  end;

  TOpenChild = class(TNode)
  private
    FHidden: Integer; //~N:public-field
  public
    Marked: Boolean; //~V:public-field
    procedure Touch;
  end;

implementation

{ TNode }

constructor TNode.Create(pOwner: TObject);
begin
  inherited Create;
  FOwner:= pOwner;
  FItems:= TList.Create;
end;

destructor TNode.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

procedure TNode.Load;
begin
  Inc(FDepth);
end;

procedure TNode.Save;
begin
  Dec(FDepth);
end;

function TNode.Weight(pFactor: Integer): Integer;
begin
  Result:= FDepth * pFactor;
end;

{ TNoInherited }

constructor TNoInherited.Create(pOwner: TObject); //~T:missing-inherited-ctor
begin
  FBuffer:= TStringList.Create;
end;

destructor TNoInherited.Destroy; //~T:missing-inherited-dtor
begin
  FBuffer.Free;
end;

procedure TNoInherited.Load; //~T:override-only-inherited
begin
  inherited;
end;

procedure TNoInherited.Save; //~V:override-only-inherited
begin
  inherited Save;
end;

function TNoInherited.Weight(pFactor: Integer): Integer; //~V:override-only-inherited
begin
  Result:= inherited Weight(pFactor);
end;

{ TNoInheritedToo }

constructor TNoInheritedToo.CreateSized(pOwner: TObject; pSize: Integer); //~V:missing-inherited-ctor
begin
  FDepth:= pSize;
  FBuffer:= TStringList.Create;
end;

destructor TNoInheritedToo.Destroy; //~V:missing-inherited-dtor
begin
  if FDepth > 0 then
    FreeAndNil(FBuffer);
end;

procedure TNoInheritedToo.Load; //~N:override-only-inherited
begin
  inherited;
  FBuffer.Clear;
end;

function TNoInheritedToo.Weight(pFactor: Integer): Integer; //~N:override-only-inherited
begin
  Result:= inherited Weight(pFactor + 1);
end;

{ TComp }

constructor TComp.Create(pOwner: TComponent); //~V:missing-inherited-ctor
begin
  FStream:= TMemoryStream.Create;
end;

destructor TComp.Destroy; //~V:missing-inherited-dtor
begin
  FStream.Free;
end;

{ TGoodNode }

constructor TGoodNode.Create(pOwner: TObject); //~N:missing-inherited-ctor
begin
  FBuffer:= TStringList.Create;
  inherited Create(pOwner);
end;

destructor TGoodNode.Destroy; //~N:missing-inherited-dtor
begin
  try
    FBuffer.Free;
  finally
    inherited;
  end;
end;

procedure TGoodNode.Load;
begin
  inherited Load;
  FBuffer.Clear;
end;

{ TLostDestroy }

constructor TLostDestroy.Create;
begin
  inherited Create;
  FBuffer:= TStringList.Create;
end;

destructor TLostDestroy.Destroy;
begin
  FBuffer.Free;
  inherited;
end;

destructor TLostDestroyComp.Destroy;
begin
  inherited;
end;

destructor TLostDestroyDeep.Destroy;
begin
  inherited;
end;

class destructor TKeptDestroy.Done;
begin
end;

destructor TKeptDestroy.Destroy;
begin
  inherited;
end;

{ TShadow }

function TShadow.Sum: Integer;
var
  FTotal: Integer; //~T:shadows-field
begin
  FTotal:= 3;
  Result:= FTotal;
end;

function TShadow.Named(Size: Integer): Integer; //~V:shadows-field
begin
  Result:= Size * 2;
end;

function TShadow.Deep: Integer;
var
  FDepth: Integer; //~V:shadows-field
begin
  FDepth:= 4;
  Result:= FDepth;
end;

function TShadow.Prop: string;
var
  Title: string; //~G:shadows-field
begin
  Title:= 'x';
  Result:= Title;
end;

function TShadow.Clean: Integer;
var
  Total: Integer; //~N:shadows-field
begin
  Total:= FTotal + Size;
  Result:= Total;
end;

{ TAccess }

function TAccess.GetValue: Integer;
begin
  Result:= Value; //~T:property-recursion
end;

procedure TAccess.SetText(const pText: string);
begin
  if pText <> FText then
    Text:= pText; //~V:property-recursion
end;

function TAccess.GetSize: Integer;
begin
  Result:= Self.Size + 1; //~V:property-recursion
end;

function TAccess.GetSafe: Integer;
begin
  Result:= FValue; //~N:property-recursion
end;

procedure TOpenFields.Clear;
begin
  Total:= 0;
end;

procedure TOpenChild.Touch;
begin
  Marked:= True;
  FHidden:= 1;
end;

end.
