unit uFields;

interface

uses
  Classes, Forms, Controls, ExtCtrls, Spin, Db, DBTables;

type
  TfrmFields = class(TForm)
    qryItems: TQuery;
    qryItemsAmount: TFloatField;
    qryItemsNote: TStringField;
    qryItemsPlain: TFloatField;
    qryDone: TFDQuery;
    dsItems: TDataSource;
    pnlSide: TPanel;
    pnlPlain: TPanel;
    spnCount: TSpinEdit;
    edtCount: TOvcSimpleField;
    procedure edtCountChange(Sender: TObject);
    procedure SetEdit;
    procedure SaveByKind(AKind: Integer);
    procedure qryItemsBeforePost(DataSet: TDataSet);
    procedure qryItemsAfterPost(DataSet: TDataSet);
    procedure qryItemsBeforeCancel(DataSet: TDataSet);
    procedure qryItemsAmountValidate(Sender: TField);
    procedure qryItemsAmountChange(Sender: TField);
    procedure qryItemsNoteSetText(Sender: TField; const Text: string);
    procedure qryItemsNoteGetText(Sender: TField; var Text: string; DisplayText: Boolean);
    procedure qryItemsNoteChange(Sender: TField);
    procedure qryDoneAfterExecute(DataSet: TDataSet);
    procedure dsItemsDataChange(Sender: TObject; Field: TField);
    procedure FormResize(Sender: TObject);
    procedure pnlSideResize(Sender: TObject);
  public
    procedure CalcItems(DataSet: TDataSet);
    procedure AddWhenBrowsing;
    procedure EditOrAppend(ANew: Boolean);
    procedure AppendOrEdit(AOld: Boolean);
    procedure SetParam;
    procedure CaseEdit(AKind: Integer);
    procedure WriteField;
    procedure WriteValue;
    procedure WriteByName;
    procedure WriteIndexed;
    procedure WriteWith;
    procedure ClearField;
    procedure WritePlain;
    procedure WriteOther;
    procedure WriteSpin;
    procedure ReadField;
    procedure WriteText;
    procedure ReadText;
    procedure WriteAnyName(const AName: string);
    procedure WriteAnySet(ADataSet: TDataSet);
    procedure WriteAnyNone(ADataSet: TDataSet);
    procedure MoveEdited;
    procedure MoveSaved;
    procedure MoveFirst;
    procedure CloseEdited;
    procedure AppendTwo;
    procedure Widen;
    procedure AlignSide;
    procedure BoundSide;
    procedure WidenPlain;
    procedure RunPlain;
    procedure RunDone;
  end;

var
  frmFields: TfrmFields;

implementation

uses
  uLog;

{$R *.DFM}

procedure TfrmFields.qryItemsBeforePost(DataSet: TDataSet);
begin
  LogLine('event');
end;

procedure TfrmFields.qryItemsAfterPost(DataSet: TDataSet);
begin
  LogLine('event');
end;

procedure TfrmFields.qryItemsBeforeCancel(DataSet: TDataSet);
begin
  LogLine('event');
end;

procedure TfrmFields.qryItemsAmountValidate(Sender: TField);
begin
  LogLine('event');
end;

procedure TfrmFields.qryItemsAmountChange(Sender: TField);
begin
  LogLine('event');
end;

procedure TfrmFields.qryItemsNoteSetText(Sender: TField; const Text: string);
begin
  LogLine('event');
end;

procedure TfrmFields.qryItemsNoteGetText(Sender: TField; var Text: string; DisplayText: Boolean);
begin
  LogLine('event');
end;

procedure TfrmFields.qryItemsNoteChange(Sender: TField);
begin
  LogLine('event');
end;

procedure TfrmFields.qryDoneAfterExecute(DataSet: TDataSet);
begin
  LogLine('event');
end;

procedure TfrmFields.dsItemsDataChange(Sender: TObject; Field: TField);
begin
  LogLine('event');
end;

procedure TfrmFields.FormResize(Sender: TObject);
begin
  LogLine('event');
end;

procedure TfrmFields.pnlSideResize(Sender: TObject);
begin
  LogLine('event');
end;

procedure TfrmFields.WriteField;
begin
  qryItemsAmount.AsFloat:= 1;
end;

procedure TfrmFields.WriteValue;
begin
  qryItemsAmount.Value:= 1;
end;

procedure TfrmFields.WriteByName;
begin
  qryItems.FieldByName('Amount').AsFloat:= 1;
end;

procedure TfrmFields.WriteIndexed;
begin
  qryItems['Amount']:= 1;
end;

procedure TfrmFields.WriteWith;
begin
  with qryItems do
    FieldByName('Amount').AsInteger:= 1;
end;

procedure TfrmFields.ClearField;
begin
  qryItemsAmount.Clear;
end;

procedure TfrmFields.WritePlain;
begin
  qryItemsPlain.AsFloat:= 1;
end;

procedure TfrmFields.WriteOther;
begin
  qryItems.FieldByName('Other').AsFloat:= 1;
end;

procedure TfrmFields.WriteSpin;
begin
  spnCount.Value:= 3;
end;

procedure TfrmFields.ReadField;
begin
  if qryItemsAmount.AsFloat > 1 then LogLine('big');
end;

procedure TfrmFields.WriteText;
begin
  qryItemsNote.Text:= 'a';
end;

procedure TfrmFields.ReadText;
begin
  LogLine(qryItemsNote.DisplayText);
end;

procedure TfrmFields.WriteAnyName(const AName: string);
begin
  qryItems.FieldByName(AName).AsFloat:= 1;
end;

procedure TfrmFields.WriteAnySet(ADataSet: TDataSet);
begin
  ADataSet.FieldByName('Amount').AsFloat:= 1;
end;

procedure TfrmFields.WriteAnyNone(ADataSet: TDataSet);
begin
  ADataSet.FieldByName('Nothing').AsFloat:= 1;
end;

procedure TfrmFields.MoveEdited;
begin
  qryItems.Edit;
  qryItemsAmount.AsFloat:= 1;
  qryItems.Next;
end;

procedure TfrmFields.MoveSaved;
begin
  qryItems.Edit;
  qryItems.Post;
  qryItems.Next;
end;

procedure TfrmFields.MoveFirst;
begin
  qryItems.First;
  while not qryItems.EOF do qryItems.Next;
end;

procedure TfrmFields.CloseEdited;
begin
  qryItems.Edit;
  qryItems.Close;
end;

procedure TfrmFields.AppendTwo;
begin
  qryItems.Append;
  qryItems.Append;
end;

procedure TfrmFields.Widen;
begin
  Width:= 300;
end;

procedure TfrmFields.AlignSide;
begin
  pnlSide.Align:= alTop;
end;

procedure TfrmFields.BoundSide;
begin
  pnlSide.SetBounds(0, 0, 10, 10);
end;

procedure TfrmFields.WidenPlain;
begin
  pnlPlain.Width:= 300;
end;

procedure TfrmFields.RunPlain;
begin
  qryItems.ExecSQL;
end;

procedure TfrmFields.RunDone;
begin
  qryDone.ExecSQL;
end;

procedure TfrmFields.CalcItems(DataSet: TDataSet);
begin
  qryItemsPlain.AsFloat:= 2;
  qryItemsAmount.AsFloat:= 2;
end;

procedure TfrmFields.AddWhenBrowsing;
begin
  if qryItems.State = dsBrowse then qryItems.Append;
end;

procedure TfrmFields.EditOrAppend(ANew: Boolean);
begin
  if ANew then qryItems.Append
  else qryItems.Edit;
  qryItemsAmount.AsFloat:= 1;
  qryItems.Post;
end;

procedure TfrmFields.AppendOrEdit(AOld: Boolean);
begin
  if AOld then qryItems.Edit
  else qryItems.Append;
  qryItems.Post;
end;

procedure TfrmFields.SetParam;
begin
  qryItems.Params[0].AsInteger:= 1;
end;

procedure TfrmFields.CaseEdit(AKind: Integer);
begin
  case AKind of
    1: qryItems.Edit;
    2: qryItems.Append;
  end;
  qryItems.Post;
end;

procedure TfrmFields.edtCountChange(Sender: TObject);
begin
  LogLine('event');
end;

procedure TfrmFields.SetEdit;
begin
  edtCount.AsInteger:= 1;
end;

procedure TfrmFields.SaveByKind(AKind: Integer);
begin
  case AKind of
    1:
      begin
        qryItems.Edit;
        qryItems.Post;
      end;
    2:
      begin
        qryItems.Append;
        qryItems.Post;
      end;
  end;
end;

end.
