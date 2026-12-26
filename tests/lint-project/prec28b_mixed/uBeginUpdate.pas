unit uBeginUpdate;

{ missing-begin-update: Items of a model object repaints nothing (PREC28-B). }

interface

uses
  System.Generics.Collections, Vcl.StdCtrls;

type
  TReportSection = class
  public
    Items: TList<string>;
  end;

procedure Fill(ASection: TReportSection; ABox: TListBox; ACount: Integer);

implementation

procedure Fill(ASection: TReportSection; ABox: TListBox; ACount: Integer);
var
  I: Integer;
begin
  for I:= 1 to ACount do
  begin
    ASection.Items.Add('a');
    ABox.Items.Add('a'); // HIT
  end;
end;

end.