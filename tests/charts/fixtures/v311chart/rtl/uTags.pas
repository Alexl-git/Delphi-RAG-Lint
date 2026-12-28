unit uTags;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.DBCtrls, Data.DB, FireDAC.Comp.Client, FireDAC.Comp.DataSet;

type
  TfrmTags = class(TForm)
    edtTag: TDBEdit;
    cnnTags: TFDConnection;
    qryTags: TFDQuery;
    qryLog: TFDQuery;
    dsTags: TDataSource;
    procedure FormCreate(Sender: TObject);
    procedure qryTagsAfterPost(DataSet: TDataSet);
  private
    FMode: string;
    function Marked(const pText: string): string;
    procedure WriteTag(const pText: string);
  end;

var
  frmTags: TfrmTags;

implementation

{$R *.dfm}

uses
  System.SysUtils;

procedure TfrmTags.FormCreate(Sender: TObject);
begin
  qryTags.Open;
end;

function TfrmTags.Marked(const pText: string): string;
begin
  Result:= pText;
  if FMode = 'mark' then
    Result:= '*' + Result;
end;

procedure TfrmTags.WriteTag(const pText: string);
begin
  Caption:= Marked(UpperCase(pText));
  qryTags.ApplyUpdates;
  RunNow(qryLog);
end;

procedure TfrmTags.qryTagsAfterPost(DataSet: TDataSet);
begin
  if SameText(Trim(FMode), 'off') then
    Exit;
  WriteTag(Format('%s-%s', [FMode, 'tag']));
end;

end.
