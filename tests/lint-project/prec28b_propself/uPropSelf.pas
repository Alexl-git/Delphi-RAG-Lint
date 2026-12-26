unit uPropSelf;

{ property-references-itself: a field of a record field and a local variable spelled like the property (PREC28-B). }

interface

type
  TStamp = record
    Hour: Word;
  end;
  TClock = class
  private
    FStamp: TStamp;
    function GetMask: Integer;
    procedure SetMask(const AValue: Integer);
    function GetRate: Integer;
  public
    property Hour: Word read FStamp.Hour write FStamp.Hour;
    property Mask: Integer read GetMask write SetMask;
    property Rate: Integer read GetRate;
  end;

implementation

function TClock.GetMask: Integer;
var
  Mask: Integer;
begin
  Mask:= FStamp.Hour;
  Result:= Mask and 7;
end;

procedure TClock.SetMask(const AValue: Integer);
var
  Mask: Integer;
begin
  Mask:= AValue and 7;
  FStamp.Hour:= Mask;
end;

function TClock.GetRate: Integer;
begin
  Result:= Rate + 1; // HIT
end;

end.