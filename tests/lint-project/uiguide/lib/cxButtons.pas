unit cxButtons;

interface

uses
  Vcl.StdCtrls;

type
  TcxCustomButton = class(TCustomButton)
  end;
  TcxButton = class(TcxCustomButton)
  published
    property Cancel;
    property Caption;
    property Default;
    property ModalResult;
  end;

implementation

end.
