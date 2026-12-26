unit uLonely; // HIT

{ PREC28-B: a form unit only the program lists; nobody asks for the class it registers. }

interface

uses
  System.Classes, Vcl.Forms;

type
  TLonely = class(TForm)
  end;

implementation

{$R *.dfm}

initialization
  RegisterClass(TLonely);

end.
