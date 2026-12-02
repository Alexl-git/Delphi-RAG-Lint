unit uSqlScope;

interface

uses Classes;

type
  TQ = class
    SQL: TStrings;
  end;

procedure LoadA(Q: TQ);
procedure LoadB(Q: TQ);
procedure Shadowed(Q: TQ);
procedure UnitLevel(Q: TQ);

implementation

const
  cName = 'SELECT * FROM UNITLEVEL';

procedure LoadA(Q: TQ);
const
  cSQL = 'SELECT * FROM A_TABLE';
begin
  Q.SQL.Text := cSQL;
end;

procedure LoadB(Q: TQ);
const
  cSQL = 'SELECT * FROM B_TABLE';
begin
  Q.SQL.Text := cSQL;
end;

procedure Shadowed(Q: TQ);
var
  cName: string;
begin
  cName := 'X';
  Q.SQL.Text := cName;
end;

procedure UnitLevel(Q: TQ);
begin
  Q.SQL.Text := cName;
end;

end.