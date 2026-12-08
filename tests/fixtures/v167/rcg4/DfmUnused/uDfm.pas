unit uDfm;

{ G4.4 fixture form. qryOld and tmrIdle are non-visual components nothing links, binds, names or looks up: they
  report, and so do alUnused and its only action actDead. Every other object is used (a link in the form file, an
  event, a code reference, FindComponent, a used object nested in it: alMain keeps actGo) or is outside the rule (a
  control, a persistent field, a part of a control: the grid's view, column and level). }

interface

uses
  System.Classes, System.SysUtils, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ImgList, Vcl.Grids,
  Vcl.DBGrids, Vcl.ActnList, Data.DB, FireDAC.Comp.Client, FireDAC.Comp.DataSet, cxGrid, cxGridLevel,
  cxGridDBTableView;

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
    cxGrid1: TcxGrid;
    cxGrid1DBTableView1: TcxGridDBTableView;
    cxGrid1DBTableView1Column1: TcxGridDBColumn;
    cxGrid1Level1: TcxGridLevel;
    alMain: TActionList;
    actGo: TAction;
    alUnused: TActionList; { FIRE }
    actDead: TAction; { FIRE }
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
