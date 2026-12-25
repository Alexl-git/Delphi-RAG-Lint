unit uHidesBase;

{ The ancestors of uMemberHides, in another unit. }

interface

type
  TItemBase = class
  end;

  TFormBase = class
    FLabel: TItemBase;
    procedure FormCreate(Sender: TObject);
  end;

  TFar = class
  private
    FHidden: Integer;
  strict protected
    FSeen: Integer;
  protected
    FState: Integer;
    FColor: Integer;
    function GetItem: TItemBase;
    procedure Virt; virtual;
  public
    class function Tag: Integer;
    procedure Touch;
    procedure Multi(pValue: Integer); overload;
    function Add: TItemBase;
    property Color: Integer read FColor;
    property Item: TItemBase read GetItem;
    property Mode: Integer read FState;
    property Many: Integer read FState;
  end;

implementation

procedure TFormBase.FormCreate(Sender: TObject);
begin
end;

function TFar.GetItem: TItemBase;
begin
  Result:= nil;
end;

class function TFar.Tag: Integer;
begin
  Result:= 1;
end;

procedure TFar.Virt;
begin
end;

procedure TFar.Touch;
begin
  FHidden:= 1;
end;

procedure TFar.Multi(pValue: Integer);
begin
  FSeen:= pValue;
end;

function TFar.Add: TItemBase;
begin
  Result:= nil;
end;

end.
