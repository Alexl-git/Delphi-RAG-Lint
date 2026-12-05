unit uDfm;

{ G4.4 fixture form. qryOld and tmrIdle are non-visual components nothing links, binds, names or looks up: they
  report. Every other object is used (a link in the form file, an event, a code reference, FindComponent) or is
  outside the rule (a control, a persistent field). }

interface

uses
  System.Classes, System.SysUtils, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ImgList, Vcl.Grids,
  Vcl.DBGrids, Data.DB, FireDAC.Comp.Client, FireDAC.Comp.DataSet;

type
  TfrmDfm = class(TForm)
    Edit1: TEdit;
    Button1: TButton;
    DBGrid1: TDBGrid;
    conMain: TFDConnection;
    qryOld: TFDQuery; { FIRE }
    qryOldID: TIntegerField;
    qryUsed: TFDQuery;
    qryLinked: TFDQuery;
    dsMain: TDataSource;
    tmrPoll: TTimer;
    ilIcons: TImageList;
    qryDyn: TFDQuery;
    tmrIdle: TTimer; { FIRE }
    dsShared: TDataSource;
    procedure FormCreate(Sender: TObject);
    procedure tmrPollTimer(Sender: TObject);
  end;

var
  frmDfm: TfrmDfm;

implementation

{$R *.dfm}

procedure TfrmDfm.FormCreate(Sender: TObject);
begin
  qryUsed.Open;
  dsShared.Enabled := True;
  (FindComponent('qryDyn') as TFDQuery).Open;
end;

procedure TfrmDfm.tmrPollTimer(Sender: TObject);
begin
  Caption := TimeToStr(Now);
end;

end.
