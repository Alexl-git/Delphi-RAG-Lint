unit SqlAdd;

// Fixture for sql-add-without-clear. Every line that must report ends in a FIRE marker comment.

interface

uses
  FireDAC.Comp.Client;

type
  TFormA = class
  private
    Q: TFDQuery;
  public
    procedure BadAdd;
    procedure GoodClear;
    procedure GoodText;
    procedure GoodSelfClear;
    procedure NearLocal;
    procedure NearWith;
    procedure NearNoRun;
    procedure NearComment;
  end;

procedure NearParam(AQ: TFDQuery);

implementation

procedure TFormA.BadAdd;
begin
  Q.SQL.Add('select * from T'); // FIRE sql-add-without-clear
  Q.SQL.Add('where A = 1');
  Q.Open;
end;

procedure TFormA.GoodClear;
begin
  Q.SQL.Clear;
  Q.SQL.Add('select * from T');
  Q.Open;
end;

procedure TFormA.GoodText;
begin
  Q.SQL.Text := 'select * from T';
  Q.SQL.Add('where A = 1');
  Q.Open;
end;

procedure TFormA.GoodSelfClear;
begin
  Self.Q.SQL.Clear;
  Q.SQL.Add('select * from T');
  Q.ExecSQL;
end;

procedure TFormA.NearLocal;
var
  L: TFDQuery;
begin
  L := TFDQuery.Create(nil);
  try
    L.SQL.Add('select * from T');
    L.Open;
  finally
    L.Free;
  end;
end;

procedure TFormA.NearWith;
begin
  with Q do
  begin
    SQL.Add('select * from T');
    Open;
  end;
end;

procedure TFormA.NearNoRun;
begin
  Q.SQL.Add('select * from T');
end;

procedure TFormA.NearComment;
begin
  // Q.SQL.Add('x'); Q.Open;
  Q.SQL.Clear;
end;

procedure NearParam(AQ: TFDQuery);
begin
  AQ.SQL.Add('select * from T');
  AQ.Open;
end;

end.
