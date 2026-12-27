unit uData;

interface

uses
  System.Classes
  , Vcl.Forms
  , Data.DB
  , Datasnap.DBClient
  ;

type
  TDataForm = class(TForm)
    Orders: TClientDataSet;
    Items: TClientDataSet;
    Notes: TClientDataSet;
    Parts: TClientDataSet;
    procedure OrdersBeforePost(DataSet: TDataSet);
    procedure OrdersAfterPost(DataSet: TDataSet);
    procedure OrdersAfterScroll(DataSet: TDataSet);
    procedure OrdersCalcFields(DataSet: TDataSet);
    procedure ItemsBeforePost(DataSet: TDataSet);
    procedure ItemsAfterPost(DataSet: TDataSet);
    procedure ItemsAfterScroll(DataSet: TDataSet);
    procedure NotesBeforePost(DataSet: TDataSet);
    procedure NotesAfterPost(DataSet: TDataSet);
    procedure NotesAfterScroll(DataSet: TDataSet);
    procedure NotesCalcFields(DataSet: TDataSet);
    procedure PartsAfterInsert(DataSet: TDataSet);
  private
    FIsBusy: Boolean;
    procedure SaveOrders;
    procedure CountOrders;
  end;

var
  DataForm: TDataForm;

implementation

{$R *.dfm}

procedure TDataForm.SaveOrders;
begin
  Orders.Post;
end;

procedure TDataForm.CountOrders;
begin
  while not Orders.Eof do
    Orders.Next;
end;

procedure TDataForm.OrdersBeforePost(DataSet: TDataSet);
begin
  SaveOrders; // HIT
end;

procedure TDataForm.OrdersAfterPost(DataSet: TDataSet);
begin
  DataSet.Edit;
  DataSet.FieldByName('NOTE').AsString:= 'saved';
  DataSet.Post; // HIT
end;

procedure TDataForm.OrdersAfterScroll(DataSet: TDataSet);
begin
  CountOrders; // HIT
end;

procedure TDataForm.OrdersCalcFields(DataSet: TDataSet);
begin
  if DataSet.Active then
    DataSet.Edit; // HIT
end;

procedure TDataForm.ItemsBeforePost(DataSet: TDataSet);
begin
  Orders.Post;
end;

procedure TDataForm.ItemsAfterPost(DataSet: TDataSet);
begin
  DataSet.Post;
end;

procedure TDataForm.ItemsAfterScroll(DataSet: TDataSet);
begin
  if FIsBusy then Exit;
  FIsBusy:= True;
  try
    Items.First;
  finally
    FIsBusy:= False;
  end;
end;

procedure TDataForm.NotesBeforePost(DataSet: TDataSet);
begin
  if DataSet.State = dsInsert then
    DataSet.Refresh;
end;

procedure TDataForm.NotesAfterPost(DataSet: TDataSet);
begin
  Notes.AfterPost:= nil;
  Notes.Edit;
  Notes.Post;
end;

procedure TDataForm.NotesAfterScroll(DataSet: TDataSet);
begin
  Orders.Next;
end;

procedure TDataForm.NotesCalcFields(DataSet: TDataSet);
begin
  if not (Notes.State in [dsEdit, dsCalcFields]) then
    Notes.Edit;
end;

procedure TDataForm.PartsAfterInsert(DataSet: TDataSet);
begin
  Parts.Post;
end;

end.
