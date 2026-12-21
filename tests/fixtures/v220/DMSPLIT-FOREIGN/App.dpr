program App;

uses
  Vcl.Forms,
  uDmForeign in 'uDmForeign.pas' {DmForeign: TDataModule},
  uDmOwn in 'uDmOwn.pas' {DmOwn: TDataModule},
  uFrmOther in 'uFrmOther.pas' {FrmOther},
  uFrmUser in 'uFrmUser.pas' {FrmUser};

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TDmForeign, DmForeign);
  Application.CreateForm(TDmOwn, DmOwn);
  Application.CreateForm(TFrmOther, FrmOther);
  Application.CreateForm(TFrmUser, FrmUser);
  Application.Run;
end.