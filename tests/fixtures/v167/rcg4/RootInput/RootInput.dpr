program RootInput;

{ 1.67 RC-G4 fixture (PLAN-RULES-167 G4.1 dfm-input-control-on-form-root). The runner indexes a COPY of this
  folder into a scratch DB and lints uRoot.pas / uFrame.pas; the findings are located in the .dfm files. }

uses
  Vcl.Forms,
  uRoot in 'uRoot.pas' {frmRoot},
  uFrame in 'uFrame.pas' {fraRoot: TFrame};

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TfrmRoot, frmRoot);
  Application.Run;
end.
