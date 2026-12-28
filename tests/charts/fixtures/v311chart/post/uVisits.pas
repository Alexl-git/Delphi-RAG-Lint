unit uVisits;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Data.DB, FireDAC.Comp.Client;

type
  TfrmVisits = class(TForm)
    btnSave: TButton;
    qryVisits: TFDQuery;
    procedure FormCreate(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
    procedure qryVisitsAfterPost(DataSet: TDataSet);
  private
    FNotes: TFDQuery;
    procedure NotesAfterPost(DataSet: TDataSet);
    procedure SaveNotes;
    procedure DropEdits;
  end;

var
  frmVisits: TfrmVisits;

implementation

{$R *.dfm}

procedure TfrmVisits.FormCreate(Sender: TObject);
begin
  FNotes:= TFDQuery.Create(Self);
  FNotes.AfterPost:= NotesAfterPost;
end;

procedure TfrmVisits.btnSaveClick(Sender: TObject);
begin
  qryVisits.Post;
  SaveNotes;
  DropEdits;
end;

procedure TfrmVisits.SaveNotes;
begin
  if FNotes.State in dsEditModes then
    FNotes.Post;
end;

procedure TfrmVisits.DropEdits;
begin
  qryVisits.Cancel;
  FNotes.Cancel;
end;

procedure TfrmVisits.qryVisitsAfterPost(DataSet: TDataSet);
begin
  Caption:= 'Saved';
end;

procedure TfrmVisits.NotesAfterPost(DataSet: TDataSet);
begin
  Caption:= 'Notes saved';
end;

end.
