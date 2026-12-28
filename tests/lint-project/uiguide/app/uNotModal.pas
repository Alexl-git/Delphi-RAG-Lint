unit uNotModal;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList;

type
  TNotModal = class(TForm)
    OkOk: TButton;
    OkCancel: TButton;
    OkName: TEdit;
  end;

var
  NotModal: TNotModal;

implementation

{$R *.dfm}

end.
