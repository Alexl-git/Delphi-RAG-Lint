unit uHost;

{ A frame that is placed smaller than its content on a dialog. }

interface

uses
  Vcl.Controls, Vcl.Forms, FireDAC.VCLUI.Controls, uWide;

type
  THostForm = class(TForm)
    HitPart: TWidePart;
    OkPart: TWidePart;
    OkCodePart: TWidePart;
    Tree: TFDGUIxFormsPanelTree;
    OkTreePart: TWidePart;
    procedure FormCreate(Sender: TObject);
  end;

var
  HostForm: THostForm;

implementation

{$R *.dfm}

procedure THostForm.FormCreate(Sender: TObject);
begin
  OkCodePart.Width:= 300;
end;

end.
