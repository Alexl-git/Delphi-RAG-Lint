unit uSizes;

{ A control whose name starts with Hit has a finding, one that starts with Ok has none. The line of a finding in code ends in Hit. }

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

type
  TSizesForm = class(TForm)
    HitCalibri: TLabel;
    OkInCode: TLabel;
    OkEight: TLabel;
    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TSizesForm.FormCreate(Sender: TObject);
begin
  OkInCode.Font.Size := 7; // Hit: Tahoma, from the form file
  OkInCode.Font.Height := -12;
  with OkEight.Font do
  begin
    Name := 'Calibri';
    Size := 8; // Hit: the name two lines above
  end;
  Canvas.Font.Size := 5;
end;

end.