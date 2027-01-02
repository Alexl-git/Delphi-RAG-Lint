program App320;

{ unit-used-by-no-unit: forms that another form names in its .dfm. }

uses
  Vcl.Forms,
  uStart in 'uStart.pas' {frmStart},
  uOpened in 'uOpened.pas' {frmOpened},
  uListed in 'uListed.pas' {frmListed},
  uByClass in 'uByClass.pas' {frmByClass},
  uLost in 'uLost.pas' {frmLost},
  uForeign in 'uForeign.pas' {frmForeign},
  uTwice in 'uTwice.pas' {frmTwice};

begin
  Application.Initialize;
  Application.CreateForm(TfrmStart, frmStart);
  Application.Run;
end.
