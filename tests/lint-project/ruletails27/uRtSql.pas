unit uRtSql;

{ Fixture of sql-injection-concat (2.7: the callers of a unit-private routine). HIT lines only. }

interface

uses
  FireDAC.Comp.Client;

procedure Shown(Q: TFDQuery; const AWhere: string);
procedure RunAll(Q: TFDQuery; const AUser: string);

implementation

type
  TWork = procedure(Q: TFDQuery; const AWhere: string);

procedure ByConst(Q: TFDQuery; const AWhere: string); forward;

procedure Shown(Q: TFDQuery; const AWhere: string);
begin
  Q.SQL.Text:= 'SELECT ID FROM T' + AWhere; // HIT
end;

procedure ByConst(Q: TFDQuery; const AWhere: string);
begin
  Q.SQL.Text:= 'SELECT ID FROM T' + AWhere + ' ORDER BY ID';
end;

procedure ByUser(Q: TFDQuery; const AWhere: string);
begin
  Q.SQL.Text:= 'SELECT ID FROM T' + AWhere; // HIT
end;

procedure ByAddress(Q: TFDQuery; const AWhere: string);
begin
  Q.SQL.Text:= 'SELECT ID FROM T' + AWhere; // HIT
end;

procedure Rewritten(Q: TFDQuery; AWhere: string);
begin
  AWhere:= AWhere + Q.Name;
  Q.SQL.Text:= 'SELECT ID FROM T' + AWhere; // HIT
end;

procedure Uncalled(Q: TFDQuery; const AWhere: string);
begin
  Q.SQL.Text:= 'SELECT ID FROM T' + AWhere; // HIT
end;

procedure SecondUnsafe(Q: TFDQuery; const AOrder, AWhere: string);
begin
  Q.SQL.Text:= 'SELECT ID FROM T' + AOrder;
  Q.SQL.Text:= 'SELECT ID FROM T' + AWhere; // HIT
end;

procedure RunAll(Q: TFDQuery; const AUser: string);
var
  Work: TWork;
begin
  Shown(Q, ' WHERE A = 1');
  ByConst(Q, '');
  ByConst(Q, ' WHERE A = 1' + ' AND B = 2');
  ByUser(Q, ' WHERE A = 1');
  ByUser(Q, AUser);
  ByAddress(Q, ' WHERE A = 1');
  Work:= @ByAddress;
  Work(Q, AUser);
  Rewritten(Q, ' WHERE A = 1');
  SecondUnsafe(Q, ' ORDER BY ID', AUser);
end;

end.
