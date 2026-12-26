unit uOrderForm;

{ unused-unit-in-uses: the .dfm reads OrderModule.Orders, so the unit is needed (PREC28-B). }

interface

type
  TOrderForm = class
  end;

implementation

{$R *.dfm}

uses
  uOrderModule,
  uSpare; // HIT

end.
