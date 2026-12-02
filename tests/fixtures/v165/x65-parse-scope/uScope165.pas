unit uScope165;

interface

uses Classes, SysUtils;

type
  TQ = class
    SQL: TStrings;
  end;

  { X7: members named like the unit constant cField below }
  TF = class
  private
    cField: string;
    function cMeth: string;
    property cProp: string read cField;
  public
    procedure Go(Q: TQ);
    procedure GoMeth(Q: TQ);
    procedure GoProp(Q: TQ);
  end;

  TG = class(TF)
  public
    procedure GoInherited(Q: TQ);
  end;

implementation

const
  cField = 'SELECT * FROM UNIT_FIELD';
  cMeth  = 'SELECT * FROM UNIT_METH';
  cProp  = 'SELECT * FROM UNIT_PROP';
  cName  = 'SELECT * FROM UNIT_NAME';

{ ---- X6: anonymous-method locals are the lambda's own scope ---- }
procedure AnonOuter(Q: TQ);
const
  cSQL = 'SELECT * FROM OUTER_T';
var
  P: TProc;
begin
  Q.SQL.Text := cSQL; // X6-OUTER
  P := procedure
    const
      cSQL = 'SELECT * FROM INNER_T';
    begin
      Q.SQL.Text := cSQL; // X6-INNER
    end;
end;

procedure AnonVar(Q: TQ);
var
  P: TProc;
begin
  Q.SQL.Text := cName; // X6-VAR-OUTER
  P := procedure
    var
      cName: string;
    begin
      cName := 'x';
      Q.SQL.Text := cName; // X6-VAR-INNER
    end;
end;

procedure AnonParam(Q: TQ);
var
  F: TProc<string>;
begin
  F := procedure(cName: string)
    begin
      Q.SQL.Text := cName; // X6-PARAM
    end;
  Q.SQL.Text := cName; // X6-PARAM-OUTER
end;

{ ---- X7: a class member hides the unit constant inside the class's methods ---- }
function TF.cMeth: string;
begin
  Result := '';
end;

procedure TF.Go(Q: TQ);
begin
  Q.SQL.Text := cField; // X7-FIELD
end;

procedure TF.GoMeth(Q: TQ);
begin
  Q.SQL.Text := cMeth; // X7-METH
end;

procedure TF.GoProp(Q: TQ);
begin
  Q.SQL.Text := cProp; // X7-PROP
end;

procedure TG.GoInherited(Q: TQ);
begin
  Q.SQL.Text := cField; // X7-INHERITED
end;

procedure FreeGo(Q: TQ);
begin
  Q.SQL.Text := cField; // X7-CONTROL
end;

{ ---- X11 / B2 fixtures: nested routines, typed consts, forward decls, parameter shadowing ---- }
procedure NestOuter(Q: TQ);
const
  cSQL = 'SELECT * FROM NEST_OUTER';

  procedure NestInner;
  const
    cSQL = 'SELECT * FROM NEST_INNER';
  begin
    Q.SQL.Text := cSQL; // B2-NEST-INNER
  end;

  procedure NestPlain;
  begin
    Q.SQL.Text := cSQL; // B2-NEST-PLAIN
  end;

begin
  Q.SQL.Text := cSQL; // B2-NEST-OUTER
end;

procedure TypedC(Q: TQ);
const
  cT: string = 'SELECT * FROM TYPED';
begin
  Q.SQL.Text := cT; // B2-TYPED
end;

procedure Fwd(Q: TQ); forward;

procedure UseFwd(Q: TQ);
begin
  Fwd(Q);
end;

procedure Fwd(Q: TQ);
const
  cSQL = 'SELECT * FROM FWD';
begin
  Q.SQL.Text := cSQL; // B2-FWD
end;

procedure ParamShadow(Q: TQ; cName: string);
begin
  Q.SQL.Text := cName; // B2-PARAM
end;

end.
