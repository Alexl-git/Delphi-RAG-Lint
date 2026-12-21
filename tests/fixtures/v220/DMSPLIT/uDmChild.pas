unit uDmChild;

{ D04 fixture: an inherited data module (inherited-module). }

interface

uses
  System.Classes, FireDAC.Comp.Client, uDmBase;

type
  TDmChild = class(TDmBase)
    qryChild: TFDQuery;
    qryChild2: TFDQuery;
  end;

var
  DmChild: TDmChild;

implementation

{$R *.dfm}

end.
