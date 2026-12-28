unit uParent;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

type
  TParentForm = class(TForm)
    OkPrint: TButton;
    procedure OkPrintClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TParentForm.OkPrintClick(Sender: TObject);
begin
  Close;
end;

end.
