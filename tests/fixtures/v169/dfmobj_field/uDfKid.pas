unit uDfKid;

{ v169 DFMOBJ-FIELD (EXT169-STORE): an inherited form -- BaseLabel's field is on the ancestor class, KidBtn's on this one. }

interface

uses
  Vcl.StdCtrls, uDfBase;

type
  TDfKid = class(TDfBase)
    KidBtn: TButton;
  end;

implementation

{$R *.dfm}

end.
