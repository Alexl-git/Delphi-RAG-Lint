unit cxControls;

interface

uses
  System.Classes, Vcl.Controls;

type
  TcxCustomEdit = class(TCustomControl)
  protected
    property AutoSize: Boolean read FAutoSize write FAutoSize default True;
  end;
  TcxCustomTextEdit = class(TcxCustomEdit)
  end;
  TcxTextEdit = class(TcxCustomTextEdit)
  published
    property AutoSize;
    property Text: string read FText write FText;
  end;
  TcxCustomLabel = class(TcxCustomEdit)
  end;
  TcxLabel = class(TcxCustomLabel)
  published
    property AutoSize;
    property Caption;
  end;

implementation

end.