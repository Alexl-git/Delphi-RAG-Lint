unit uStyles;

interface

uses
  System.Classes, cxLabel;

type
  TStyles = class(TDataModule)
    DefaultStyle: TcxDefaultEditStyleController;
  end;

var
  Styles: TStyles;

implementation

{$R *.dfm}

end.
