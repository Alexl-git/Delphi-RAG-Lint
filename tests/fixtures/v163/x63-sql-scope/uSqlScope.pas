unit uSqlScope;

interface

uses Classes, SysUtils;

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

{ REV-163c item 10 (B2 order hole): the FIRST declaration of Sql does not fold, a later one does --
  the name must never fold (TA.Go stays complete = 0). }
type
  TOther = class
  const
    X = 'SELECT * FROM OTHER';
  end;

  TA = class
  const
    Sql = TOther.X;
  public
    procedure Go(Q: TQ);
  end;

  TB = class
  const
    Sql = 'SELECT * FROM B_CLASS';
  end;

const
  cUnitFmt = 'SELECT * FROM U WHERE ID = %s';

procedure TA.Go(Q: TQ);
begin
  Q.SQL.Text := Sql; // B2-ORDER
end;

{ REV-163c item 9 (B2 regression): a routine-local format constant still gates Format into
  string_exprs, the same rows as a unit-level one (FmtUnit, positive control). }
procedure FmtLocal(Q: TQ; const AId: string);
const
  cFmt = 'SELECT * FROM T WHERE ID = %s';
begin
  Q.SQL.Text := Format(cFmt, [AId]); // B2-FMT-LOCAL
end;

procedure FmtUnit(Q: TQ; const AId: string);
begin
  Q.SQL.Text := Format(cUnitFmt, [AId]); // B2-FMT-UNIT
end;

end.
