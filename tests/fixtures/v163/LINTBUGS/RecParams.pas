unit RecParams;

interface

type
  TRec = record
    Count: Integer;
    Flag: Boolean;
  end;

  TRecWithMethod = record
    Count: Integer;
    procedure Bump;
  end;

  TBox = class
    Count: Integer;
    Flag: Boolean;
  end;

implementation

procedure TakeVar(var B: Boolean);
begin
  B:= True;
end;

procedure TRecWithMethod.Bump;
begin
  Inc(Count);
end;

{ ---- value-param-assigned: record shapes that must fire (a plain field assignment stays silent, FlowParams ValueField) ---- }

procedure IncField(A: TRec);
begin
  Inc(A.Count); // FIRE value-param-assigned
end;

procedure VarArgField(A: TRec);
begin
  TakeVar(A.Flag); // FIRE value-param-assigned
end;

procedure AssignField(A: TRec);
begin
  A.Count:= 1; // silent on purpose, like FlowParams ValueField
end;

{ ---- negative twins: all silent for both rules ---- }

procedure ConstRec(const A: TRec);
begin
  if A.Count > 0 then Exit;
end;

procedure VarRecInc(var A: TRec);
begin
  Inc(A.Count);
end;

procedure ClassParam(A: TBox);
begin
  Inc(A.Count);
  TakeVar(A.Flag);
  A.Count:= 2;
end;

procedure MethodRec(A: TRecWithMethod);
begin
  A.Bump;
  if A.Count > 0 then Exit;
end;

{ ---- missing-const-param: read-only plain record ---- }

procedure ReadOnlyRec(A: TRec); // FIRE missing-const-param
begin
  if A.Count > 0 then Exit;
end;

procedure ReadOnlyFlag(A: TRec); // FIRE missing-const-param
begin
  if (A.Count > 0) and A.Flag then Exit;
end;

end.
