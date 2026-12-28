unit uResult;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Buttons, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Menus, Vcl.Grids;

type
  TResultForm = class(TForm)
    HitCancel: TButton;
    HitKind: TBitBtn;
    OkCancel: TButton;
    OkClose: TButton;
    OkNo: TButton;
    OkCoded: TButton;
    OkDecides: TButton;
    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TResultForm.FormCreate(Sender: TObject);
begin
  OkCoded.ModalResult := 1;
end;

end.
