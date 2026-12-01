unit uClumpNeg;

{ Q2RULES negative fixture: nothing here is a data clump.
  * NegA / NegB / NegC share only TWO parameters (pX, pY) -- below the three-parameter threshold.
  * Overloaded is one bare name declared three times with the same three parameters -- one routine name, not three.
  * ShapeA / ShapeB / ShapeC share (pLeft, pTop) but their third parameter differs in TYPE. }

interface

procedure NegA(pX, pY: Integer; pName: string);
procedure NegB(pX, pY: Integer; pFlag: Boolean);
procedure NegC(pX, pY: Integer; pCount: Integer);
procedure Overloaded(pA: Integer; pB: Integer; pC: Integer); overload;
procedure Overloaded(pA: Integer; pB: Integer; pC: Integer; pD: Integer); overload;
procedure Overloaded(pA: Integer; pB: Integer; pC: Integer; pD: string); overload;
procedure ShapeA(pLeft: Integer; pTop: Integer; pSize: Integer);
procedure ShapeB(pLeft: Integer; pTop: Integer; pSize: Double);
procedure ShapeC(pLeft: Integer; pTop: Integer; pSize: string);

implementation

var
  GSink: Integer;

procedure NegA(pX, pY: Integer; pName: string);
begin
  GSink:= pX + pY + Length(pName);
end;

procedure NegB(pX, pY: Integer; pFlag: Boolean);
begin
  if pFlag then GSink:= pX - pY;
end;

procedure NegC(pX, pY: Integer; pCount: Integer);
begin
  GSink:= pX * pY * pCount;
end;

procedure Overloaded(pA: Integer; pB: Integer; pC: Integer);
begin
  GSink:= pA + pB + pC;
end;

procedure Overloaded(pA: Integer; pB: Integer; pC: Integer; pD: Integer);
begin
  GSink:= pA + pB + pC + pD;
end;

procedure Overloaded(pA: Integer; pB: Integer; pC: Integer; pD: string);
begin
  GSink:= pA + pB + pC + Length(pD);
end;

procedure ShapeA(pLeft: Integer; pTop: Integer; pSize: Integer);
begin
  GSink:= pLeft + pTop + pSize;
end;

procedure ShapeB(pLeft: Integer; pTop: Integer; pSize: Double);
begin
  GSink:= pLeft + pTop + Round(pSize);
end;

procedure ShapeC(pLeft: Integer; pTop: Integer; pSize: string);
begin
  GSink:= pLeft + pTop + Length(pSize);
end;

end.
