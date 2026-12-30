unit uForm;

interface

uses
  Classes, Forms, StdCtrls, uSizeConsts, uOtherConsts;

type
  TSizesForm = class(TForm)
    HitConst: TLabel;
    HitSum: TLabel;
    HitUnit: TLabel;
    HitHeight: TLabel;
    HitWith: TLabel;
    HitLocal: TLabel;
    OkBig: TLabel;
    OkForeign: TLabel;
    OkTwice: TLabel;
    OkTyped: TLabel;
    OkScaled: TLabel;
    OkReal: TLabel;
    OkInline: TLabel;
    OkMember: TLabel;
    OkProperty: TLabel;
    procedure FormCreate(Sender: TObject);
  private
    FScale: Integer;
    MEMBER_SIZE: Integer;
    function GetSize: Integer;
    property PROPERTY_SIZE: Integer read GetSize;
  end;

var
  SizesForm: TSizesForm;

implementation

{$R *.dfm}

const
  REAL_SIZE = 7.5;
  TYPED_SIZE: Integer = 7;

function TSizesForm.GetSize: Integer;
begin
  Result := 12;
end;

procedure TSizesForm.FormCreate(Sender: TObject);
const
  OWN_SIZE = 7;
begin
  HitConst.Font.Size := SMALL_SIZE; // Hit
  HitSum.Font.Size := BASE_SIZE - 2; // Hit
  HitUnit.Font.Size := uSizeConsts.SMALL_SIZE; // Hit
  HitHeight.Font.Height := -(PIXEL_SIZE); // Hit
  with HitWith.Font do
    Size := SMALL_SIZE; // Hit
  HitLocal.Font.Size := OWN_SIZE; // Hit
  OkBig.Font.Size := BASE_SIZE;
  OkForeign.Font.Size := FOREIGN_SIZE;
  OkTwice.Font.Size := TWICE_SIZE;
  TYPED_SIZE := 12;
  OkTyped.Font.Size := TYPED_SIZE;
  OkScaled.Font.Size := SMALL_SIZE * FScale;
  OkReal.Font.Size := Round(REAL_SIZE);
  var INLINE_SIZE := 10;
  INLINE_SIZE := INLINE_SIZE + 2;
  OkInline.Font.Size := INLINE_SIZE;
  OkMember.Font.Size := MEMBER_SIZE;
  OkProperty.Font.Size := PROPERTY_SIZE;
end;

end.
