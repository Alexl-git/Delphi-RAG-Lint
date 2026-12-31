unit uPatients;

{ Persistent fields of a form; the marks are those of uExposed. }

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls, Data.DB, FireDAC.Comp.Client;

type
  TfrmPatients = class(TForm)
    qryPatients: TFDQuery;
    qryPatientsFULL_NAME: TStringField;
    qryPatientsWARD: TStringField;
    lbNames: TListBox;
    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TfrmPatients.FormCreate(Sender: TObject);
begin
  lbNames.Items.Add(qryPatientsFULL_NAME.AsString); // FIRE
  lbNames.Items.Add(qryPatientsWARD.AsString);
  Caption := qryPatientsFULL_NAME.AsString;
end;

end.
