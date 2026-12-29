unit uDerived;

interface

uses
  System.Classes, Vcl.Forms, uParts, uBase;

type
  TDerivedForm = class(TBaseForm)
    Own: TPart;
  end;

var
  DerivedForm: TDerivedForm;

implementation

{$R *.dfm}

end.
