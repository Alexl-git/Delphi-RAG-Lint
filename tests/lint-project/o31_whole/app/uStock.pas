unit uStock; // HIT dfm-component-unused @uStock.dfm:4
// OK dfm-component-unused @uStock.dfm:8
// HIT dfm-component-unused @uStock.dfm:12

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
    Twin: TTable; // OK datamodule-component-unused
  end;

  { its Twin is another one: the table of the data module stays unused }
  TShelf = class
    Twin: TTable;
    procedure Clear;
  end;

implementation

{$R *.dfm}

procedure TShelf.Clear;
begin
  Twin:= nil;
end;

end.