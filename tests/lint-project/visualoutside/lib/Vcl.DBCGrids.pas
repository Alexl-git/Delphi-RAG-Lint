unit Vcl.DBCGrids;

interface

uses
  Vcl.Controls;

type
  TDBCtrlGrid = class(TWinControl)
  published
    property Align;
    property PanelHeight: Integer read FPanelHeight write FPanelHeight default 72;
    property PanelWidth: Integer read FPanelWidth write FPanelWidth default 200;
  end;

implementation

end.
