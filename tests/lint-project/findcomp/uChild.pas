unit uChild;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, uMain, uPart;

type
  TChildForm = class(TMainForm)
    OkOnlyInChild: TLabel;
    procedure ChildClick(Sender: TObject);
  end;

var
  ChildForm: TChildForm;

implementation

{$R *.dfm}

procedure TChildForm.ChildClick(Sender: TObject);
begin
  FindComponent('OkCaption').Free;
  FindComponent('OkOnlyInChild').Free;
  FindComponent('HitInChild').Free;
  FindComponent(Shared[1]).Free;
end;

end.
