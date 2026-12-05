unit DmRes;

{ DATAMOD-2 fixture: a UI resource module (an image list, no data component). Its UI units are its job:
  datamodule-ui-unit-in-uses stays silent (near miss of DmSmall). }

interface

uses
  System.Classes, Vcl.Controls, Vcl.ImgList, Vcl.Forms, Vcl.Dialogs;

type
  TdmRes = class(TDataModule)
    ilMain: TImageList;
  public
    procedure Ask;
  end;

var
  dmRes: TdmRes;

implementation

{$R *.dfm}

procedure TdmRes.Ask;
begin
  ilMain.Clear;
  ShowMessage('cleared');
end;

end.
