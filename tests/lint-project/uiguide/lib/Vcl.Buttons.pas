unit Vcl.Buttons;

interface

uses
  Vcl.Controls, Vcl.StdCtrls;

type
  TCustomSpeedButton = class(TGraphicControl)
  end;
  TSpeedButton = class(TCustomSpeedButton)
  published
    property Caption;
    property Font;
  end;
  TBitBtnKind = (bkCustom, bkOK, bkCancel);
  TBitBtn = class(TCustomButton)
  private
    FKind: TBitBtnKind;
  published
    property Kind: TBitBtnKind read FKind write FKind;
    property Cancel;
    property Caption;
    property Default;
    property ModalResult;
  end;

implementation

end.
