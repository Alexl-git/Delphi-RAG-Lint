unit uEditors;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TEditorForm = class(TForm)
    HitEditor: TcxTextEdit;
    HitPlain: TEdit;
    OkEditor: TcxTextEdit;
  end;

implementation

{$R *.dfm}

end.
