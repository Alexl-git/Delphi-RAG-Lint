unit uStrip;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Dialogs, Vcl.Menus, Vcl.ActnList;

type
  TStrip = class(TFrame)
    HitColour: TButton;
  end;

var
  Strip: TStrip;

implementation

{$R *.dfm}

end.
