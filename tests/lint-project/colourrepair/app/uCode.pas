unit uCode;

interface

uses
  System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Grids;

type
  TCodeForm = class(TForm)
    CodeSet: TEdit;
    CodeMeant: TEdit;
    StayUnknown: TEdit;
    StayWith: TEdit;
    StayCompared: TEdit;
    StayOther: TEdit;
    CodeOnly: TEdit;
    CodeNote: TEdit;
    StayOnly: TEdit;
    procedure Check(pValid: Boolean);
    procedure ShowWarning;
    procedure Other(pColour: TColor);
    procedure Note;
  end;

var
  CodeForm: TCodeForm;

implementation

{$R *.dfm}

procedure TCodeForm.Check(pValid: Boolean);
begin
  if pValid then
    CodeSet.Color:= clWhite
  else
    CodeSet.Color:= clRed;
end;

procedure TCodeForm.ShowWarning;
begin
  CodeMeant.Color:= clWhite;
end;

procedure TCodeForm.Other(pColour: TColor);
begin
  StayUnknown.Color:= pColour;
  with StayWith do
    Color:= clLime;
  if StayCompared.Color = clWhite then
    CodeOnly.Font.Color:= clBlack;
end;

procedure TCodeForm.Note;
begin
  CodeNote.Color:= clYellow;
  StayOnly.Font.Color:= clBlack;
end;

end.
