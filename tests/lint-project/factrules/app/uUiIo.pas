unit uUiIo;

{ io-in-frequent-ui-event: a line marked HIT carries the finding, every other line none. }

interface

uses
  System.Classes, System.IOUtils, Vcl.Forms, Data.DB, FireDAC.Comp.Client;

type
  TfrmIo = class(TForm)
    pbxPaint: TPaintBox;
    pbxCached: TPaintBox;
    edtName: TEdit;
    edtKey: TEdit;
    cmbFile: TComboBox;
    tmrPoll: TTimer;
    tmrSlow: TTimer;
    tmrOnce: TTimer;
    tmrAgain: TTimer;
    tmrAsync: TTimer;
    tmrError: TTimer;
    tmrOpen: TTimer;
    tmrTest: TTimer;
    btnLoad: TButton;
    qryRows: TFDQuery;
    qryLoad: TFDQuery;
    procedure pbxPaintPaint(Sender: TObject);
    procedure pbxCachedPaint(Sender: TObject);
    procedure edtNameChange(Sender: TObject);
    procedure edtKeyKeyDown(Sender: TObject);
    procedure cmbFileChange(Sender: TObject);
    procedure tmrPollTimer(Sender: TObject);
    procedure tmrSlowTimer(Sender: TObject);
    procedure tmrOnceTimer(Sender: TObject);
    procedure tmrAgainTimer(Sender: TObject);
    procedure tmrAsyncTimer(Sender: TObject);
    procedure tmrErrorTimer(Sender: TObject);
    procedure tmrOpenTimer(Sender: TObject);
    procedure tmrTestTimer(Sender: TObject);
    procedure btnLoadClick(Sender: TObject);
    procedure qryRowsAfterScroll(DataSet: TDataSet);
    procedure qryLoadAfterScroll(DataSet: TDataSet);
  private
    FText: string;
    FIsRead: Boolean;
    FConnection: TFDConnection;
    procedure ReadText;
    procedure ReadThrough;
    procedure SaveRow;
  end;

implementation

{$R *.dfm}

const
  TEXT_FILE = 'text.txt';

procedure TfrmIo.ReadText;
begin
  FText:= TFile.ReadAllText(TEXT_FILE);
end;

procedure TfrmIo.ReadThrough;
begin
  ReadText;
end;

procedure TfrmIo.SaveRow;
begin
  FConnection.ExecSQL('update ORDERS set SEEN = 1');
end;

procedure TfrmIo.pbxPaintPaint(Sender: TObject);
begin
  ReadThrough;  // HIT
end;

{ Read once, then kept. }
procedure TfrmIo.pbxCachedPaint(Sender: TObject);
begin
  if not FIsRead then
  begin
    FIsRead:= True;
    ReadThrough;
  end;
end;

{ Opened once. }
procedure TfrmIo.tmrOpenTimer(Sender: TObject);
begin
  if not qryLoad.Active then
    qryLoad.Open;
end;

procedure TfrmIo.edtNameChange(Sender: TObject);
begin
  FText:= TFile.ReadAllText(TEXT_FILE);  // HIT
end;

{ One key is one command. }
procedure TfrmIo.edtKeyKeyDown(Sender: TObject);
begin
  ReadText;
end;

{ Loads what was chosen. }
procedure TfrmIo.cmbFileChange(Sender: TObject);
begin
  ReadText;
end;

procedure TfrmIo.tmrPollTimer(Sender: TObject);
begin
  ReadText;  // HIT
end;

{ Once an hour. }
procedure TfrmIo.tmrSlowTimer(Sender: TObject);
begin
  ReadText;
end;

{ A delay: the timer runs once. }
procedure TfrmIo.tmrOnceTimer(Sender: TObject);
begin
  tmrOnce.Enabled := False;
  ReadText;
end;

procedure TfrmIo.tmrAgainTimer(Sender: TObject);
begin
  tmrAgain.Enabled := False;
  try
    ReadText;  // HIT
  finally
    tmrAgain.Enabled := True;
  end;
end;

{ Another thread reads. }
procedure TfrmIo.tmrAsyncTimer(Sender: TObject);
begin
  TThread.Queue(procedure begin ReadText; end);
end;

{ Only after an error. }
procedure TfrmIo.tmrErrorTimer(Sender: TObject);
begin
  try
    FText:= '';
  except
    TFile.AppendAllText('errors.txt', FText);
  end;
end;

{ A plain test. }
procedure TfrmIo.tmrTestTimer(Sender: TObject);
begin
  if TFile.Exists(TEXT_FILE) then FText:= '';
end;

procedure TfrmIo.btnLoadClick(Sender: TObject);
begin
  ReadText;
end;

procedure TfrmIo.qryRowsAfterScroll(DataSet: TDataSet);
begin
  SaveRow;  // HIT
end;

{ Loads what belongs to the row: the purpose of the event. }
procedure TfrmIo.qryLoadAfterScroll(DataSet: TDataSet);
begin
  ReadText;
end;

end.
