unit uMemberHides;

{ member-hides-ancestor-member: a HIT line declares a member that hides a visible one of an ancestor. }

interface

uses
  uHidesBase;

type
  IRun = interface
    procedure Go;
  end;

  TItem = class(TItemBase)
  end;

  TFormChild = class(TFormBase)
    FLabel: TItemBase; // HIT
    procedure FormCreate(Sender: TObject);
  end;

  TMid = class(TFar)
  end;

  TChild = class(TMid)
  private
    FHidden: Integer;
    FState: Integer; // HIT
    FSeen: string; // HIT
    FOwn: Integer;
    function GetTyped: TItem;
  protected
    procedure Virt;
  public
    procedure Touch; // HIT
    procedure Multi(pValue: string);
    function Add: TItem;
    property Color;
    property Item: TItem read GetTyped;
    property Mode: Integer read FOwn; // HIT
  end;

  TQuiet = class(TFar)
  private
    function GetMany(pIndex: Integer): Integer;
  public
    Tag: Integer;
    property Many[pIndex: Integer]: Integer read GetMany;
    procedure Touch; reintroduce;
    procedure Multi(pValue: string); overload;
  end;

  TNear = class
  private
    FNear: Integer;
  strict private
    FStrict: Integer;
  public
    constructor Create;
    procedure Go;
  end;

  TNearChild = class(TNear, IRun)
  private
    FNear: Integer; // HIT
    FStrict: Integer;
  public
    constructor Create;
    procedure Go;
  end;

  TNotify = class(TNear, IMissing)
  public
    procedure Go;
  end;

  TNearEdit = class(TNear)
  private
    FCount: Integer;
  protected
    function GetCount: Integer; virtual;
  public
    procedure Take(pA, pB: Integer);
    property Count: Integer read GetCount;
  end;

  TNearMemo = class(TNearEdit)
  protected
    function GetCount: Integer; override;
  public
    procedure Take(const pText: string);
    property Count: Integer read GetCount;
  end;

  TNearImpl = class(TNear)
  public
    procedure Go; virtual; abstract;
  end;

  TNearHelper = class helper for TNear
    procedure Go; // HIT
    procedure Other;
  end;

implementation

procedure TFormChild.FormCreate(Sender: TObject);
begin
end;

function TChild.GetTyped: TItem;
begin
  Result:= nil;
end;

procedure TChild.Virt;
begin
end;

procedure TChild.Touch;
begin
  FHidden:= FState;
end;

procedure TChild.Multi(pValue: string);
begin
  FSeen:= pValue;
end;

function TChild.Add: TItem;
begin
  Result:= nil;
end;

function TQuiet.GetMany(pIndex: Integer): Integer;
begin
  Result:= pIndex;
end;

procedure TQuiet.Touch;
begin
end;

procedure TQuiet.Multi(pValue: string);
begin
end;

constructor TNear.Create;
begin
  FStrict:= 1;
end;

procedure TNear.Go;
begin
  FNear:= FStrict;
end;

constructor TNearChild.Create;
begin
  FStrict:= 2;
end;

procedure TNearChild.Go;
begin
  FNear:= FStrict;
end;

procedure TNotify.Go;
begin
end;

function TNearEdit.GetCount: Integer;
begin
  Result:= FCount;
end;

procedure TNearEdit.Take(pA, pB: Integer);
begin
  FCount:= pA + pB;
end;

function TNearMemo.GetCount: Integer;
begin
  Result:= 1;
end;

procedure TNearMemo.Take(const pText: string);
begin
end;

procedure TNearHelper.Go;
begin
end;

procedure TNearHelper.Other;
begin
end;

end.
