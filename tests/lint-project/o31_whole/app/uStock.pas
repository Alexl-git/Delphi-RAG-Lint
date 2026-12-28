unit uStock; // HIT dfm-component-unused @uStock.dfm:4
// OK dfm-component-unused @uStock.dfm:8

interface

uses
  Classes;

type
  TDataModule = class(TComponent)
  end;

  TDataSet = class(TComponent)
  end;

  TTable = class(TDataSet)
  end;

  TStyle = class(TComponent)
  end;

  TStock = class(TDataModule)
    LostStyle: TStyle;
    LostTable: TTable; // HIT datamodule-component-unused
  end;

implementation

{$R *.dfm}

end.