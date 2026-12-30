unit Vcl.DBCGrids;

interface

uses
  Vcl.Controls;

type
  TDBCtrlGrid = class(TWinControl)
  published
    property ColCount: Integer read FCols write FCols;
    property RowCount: Integer read FRows write FRows default 3;
    property PanelWidth: Integer read FWidth write FWidth;
    property PanelHeight: Integer read FHeight write FHeight;
    property Font;
  end;

implementation

end.
