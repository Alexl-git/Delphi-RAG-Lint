unit uData;

interface

uses
  Classes, Forms, Db, DBTables;

type
  TdmData = class(TDataModule)
    qryOrders: TQuery;
    qryPlain: TQuery;
    qryCode: TQuery;
    dsOrders: TDataSource;
    procedure qryOrdersBeforeOpen(DataSet: TDataSet);
    procedure qryOrdersAfterOpen(DataSet: TDataSet);
    procedure qryOrdersAfterScroll(DataSet: TDataSet);
    procedure qryOrdersNewRecord(DataSet: TDataSet);
    procedure qryOrdersBeforePost(DataSet: TDataSet);
    procedure qryOrdersAfterPost(DataSet: TDataSet);
    procedure dsOrdersDataChange(Sender: TObject; Field: TField);
    procedure DataModuleCreate(Sender: TObject);
  public
    procedure HandlePost(DataSet: TDataSet);
    procedure Bind;
    procedure OpenOrders;
    procedure ActivateOrders;
    procedure CloseOrders;
    procedure PostOrders;
    procedure EditOrders;
    procedure MoveOrders;
    procedure OpenPlain;
    procedure PostCode;
    procedure SaveAny(ADataSet: TDataSet);
    procedure CloseFile(AStream: TFileStream);
  end;

var
  dmData: TdmData;

implementation

uses
  uLog;

{$R *.DFM}

procedure TdmData.qryOrdersBeforeOpen(DataSet: TDataSet);
begin
  LogLine('before open');
end;

procedure TdmData.qryOrdersAfterOpen(DataSet: TDataSet);
begin
  LogLine('after open');
end;

procedure TdmData.qryOrdersAfterScroll(DataSet: TDataSet);
begin
  LogLine('scroll');
end;

procedure TdmData.qryOrdersNewRecord(DataSet: TDataSet);
begin
  LogLine('new');
end;

procedure TdmData.qryOrdersBeforePost(DataSet: TDataSet);
begin
  LogLine('before post');
end;

procedure TdmData.qryOrdersAfterPost(DataSet: TDataSet);
begin
  LogLine('after post');
end;

procedure TdmData.dsOrdersDataChange(Sender: TObject; Field: TField);
begin
  LogLine('change');
end;

procedure TdmData.DataModuleCreate(Sender: TObject);
begin
  LogLine('module');
end;

procedure TdmData.HandlePost(DataSet: TDataSet);
begin
  LogLine('code post');
end;

procedure TdmData.Bind;
begin
  qryCode.AfterPost:= HandlePost;
end;

procedure TdmData.OpenOrders;
begin
  qryOrders.Open;
end;

procedure TdmData.ActivateOrders;
begin
  qryOrders.Active:= True;
end;

procedure TdmData.CloseOrders;
begin
  qryOrders.Active:= False;
  qryOrders.Close;
end;

procedure TdmData.PostOrders;
begin
  if qryOrders.State in [dsEdit, dsInsert] then qryOrders.Post;
end;

procedure TdmData.EditOrders;
begin
  with qryOrders do
  begin
    Append;
    Post;
  end;
end;

procedure TdmData.MoveOrders;
begin
  while not qryOrders.EOF do qryOrders.Next;
end;

procedure TdmData.OpenPlain;
begin
  qryPlain.Open;
  qryPlain.Post;
end;

procedure TdmData.PostCode;
begin
  qryCode.Post;
end;

procedure TdmData.SaveAny(ADataSet: TDataSet);
begin
  ADataSet.Post;
end;

procedure TdmData.CloseFile(AStream: TFileStream);
begin
  AStream.Free;
end;

end.
