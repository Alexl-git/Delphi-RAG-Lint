unit uPropFields;

{ property-reads-other-field: HIT lines read one field and write a field of another property. }

interface

type
  TBox = class
  private
    FWidth: Integer;
    FHeight: Integer;
    FDepth: Integer;
    FPending: Integer;
    FShown: Integer;
    FLeft: Integer;
    FTop: Integer;
    procedure SetDepth(const pValue: Integer);
    function GetDepth: Integer;
  public
    property Width: Integer read FWidth write FHeight; // HIT
    property Height: Integer read FHeight write FHeight;
    property Depth: Integer read FDepth write SetDepth;
    property DepthBy: Integer read GetDepth write FDepth;
    property Shown: Integer read FShown write FPending;
    property OnlyRead: Integer read FWidth;
    property Left: Integer read FTop write FLeft; // HIT
    property Top: Integer read FTop write FTop;
  end;

  TPair = class
  private
    FA: Integer;
    FB: Integer;
  public
    property A1: Integer read FA write FB;
    property A2: Integer read FA write FB;
  end;

implementation

procedure TBox.SetDepth(const pValue: Integer);
begin
  FDepth:= pValue;
end;

function TBox.GetDepth: Integer;
begin
  Result:= FDepth;
end;

end.
