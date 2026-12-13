program FormsReach2;

uses
  Vcl.Forms,
  FR2.Main in 'FR2.Main.pas' {frmMain},
  FR2.Openers in 'FR2.Openers.pas',
  FR2.Sole in 'FR2.Sole.pas' {frmSole},
  FR2.Multi in 'FR2.Multi.pas' {frmMulti},
  FR2.Abs in 'FR2.Abs.pas' {frmAbs},
  FR2.Meta in 'FR2.Meta.pas' {frmMeta2},
  FR2.Var in 'FR2.Var.pas' {frmVar},
  FR2.Cond in 'FR2.Cond.pas' {frmCond},
  FR2.Field in 'FR2.Field.pas' {frmField};

begin
  Application.Initialize;
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.