unit uInputs;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList;

type
  TInputs = class(TForm)
    HitAlone: TEdit;
    NameLabel: TLabel;
    OkBeside: TEdit;
    FromLabel: TLabel;
    OkBelow: TEdit;
    OkUntil: TEdit;
    OkPrompt: TEdit;
    OkFixed: TEdit;
    Box: TGroupBox;
    OkInBox: TEdit;
  end;

var
  Inputs: TInputs;

implementation

{$R *.dfm}

end.
