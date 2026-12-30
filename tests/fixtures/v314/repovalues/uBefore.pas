unit uBefore;

{ schema-required-set-null: a BeforePost handler of the unit fills the field, so Clear must stay silent. }

interface

uses
  Data.DB, FireDAC.Comp.Client;

type
  TKeeper = class
  private
    FQuery: TFDQuery;
    procedure QueryBeforePost(DataSet: TDataSet);
  public
    procedure Save;
  end;

implementation

procedure TKeeper.QueryBeforePost(DataSet: TDataSet);
begin
  if DataSet.FieldByName('OWNER').IsNull then
    DataSet.FieldByName('OWNER').AsString := 'nobody';
end;

procedure TKeeper.Save;
begin
  FQuery := TFDQuery.Create(nil);
  FQuery.SQL.Text := 'SELECT * FROM ORDERS';
  FQuery.BeforePost := QueryBeforePost;
  FQuery.Open;
  FQuery.Edit;
  FQuery.FieldByName('OWNER').Clear;
  FQuery.Post;
end;

end.