unit uTravel;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TfrmTravel = class(TForm)
    edPassportNo: TEdit; // OK dfm-password-edit-unmasked @uTravel.dfm:6
    edPassword: TEdit; // HIT dfm-password-edit-unmasked @uTravel.dfm:13
  end;

implementation

{$R *.dfm}

end.
