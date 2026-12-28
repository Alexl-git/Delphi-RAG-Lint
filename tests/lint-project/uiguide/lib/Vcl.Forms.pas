unit Vcl.Forms;

interface

uses
  Vcl.Controls;

type
  TScrollingWinControl = class(TWinControl)
  end;
  TCustomForm = class(TScrollingWinControl)
  public
    procedure Close;
    function ShowModal: Integer; virtual;
    property ModalResult: TModalResult read FModalResult write FModalResult;
  end;
  TForm = class(TCustomForm)
  published
    property Caption;
    property Font;
  end;

implementation

end.
