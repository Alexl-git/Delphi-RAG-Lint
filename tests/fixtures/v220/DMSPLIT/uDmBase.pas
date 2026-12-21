unit uDmBase;

{ D04 fixture: the base of an inherited data module. }

interface

uses
  System.Classes, FireDAC.Comp.Client;

type
  TDmBase = class(TDataModule)
    conB: TFDConnection;
  end;

implementation

{$R *.dfm}

end.
