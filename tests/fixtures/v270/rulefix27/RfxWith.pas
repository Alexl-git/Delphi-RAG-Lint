unit RfxWith;

{ with-hides-outer-symbol fixture (2.7 RULEFIX27). a HIT comment = reported, every other line is not. }

interface

type
  TRec = record
    Title: string;
    Count: Integer;
  end;

  TPart = class
  public
    Title: string;
    Extra: Integer;
  end;

  THost = class
  private
    FRec: TRec;
    Count: Integer;
  public
    procedure FieldHidden(var pRec: TRec);
    procedure OwnField;
  end;

procedure Main;

implementation

var
  Title: string;
  GRec: TRec;
  Extra: Integer;

procedure UnitVarHiddenByRecord;
var
  R: TRec;
begin
  with R do
    Title := 'x'; // HIT
  Writeln(R.Title);
end;

procedure UnitVarHiddenByClass(pPart: TPart);
begin
  with pPart do
    Extra := 1; // HIT
end;

procedure LocalHiddenByRecord(const pRec: TRec);
var
  Count: Integer;
begin
  Count := 1;
  with pRec do
    Writeln(Count); // HIT
  Writeln(Count);
end;

procedure UnitRecordAsTarget;
begin
  with GRec do
    Title := 'y'; // HIT
end;

procedure THost.FieldHidden(var pRec: TRec);
begin
  with pRec do
    Count := 2; // HIT
end;

procedure THost.OwnField;
begin
  with FRec do
    Count := 3; // HIT
end;

procedure NestedRecordsHide(const pA: TRec; const pB: TPart);
begin
  with pA, pB do
    Writeln(Title); // HIT
end;

procedure InnerRoutine;
var
  Count: Integer;

  procedure Inner(const pRec: TRec);
  begin
    with pRec do
      Writeln(Count); // HIT
  end;

begin
  Count := 1;
  Inner(GRec);
  Writeln(Count);
end;

{ ---- nothing below may be reported ---- }

procedure Qualified(var pRec: TRec);
begin
  pRec.Title := 'q';
  with pRec do
    pRec.Title := 'q';
end;

procedure NothingHidden(var pRec: TRec);
begin
  with pRec do
    Count := 4;
end;

procedure NotAMember(var pRec: TRec);
begin
  with pRec do
    Extra := Count;
end;

procedure AfterTheWith(var pRec: TRec);
begin
  with pRec do
    Count := 5;
  Title := 'z';
end;

var
  Late: Integer;

procedure Main;
begin
  Late := 1;
  UnitVarHiddenByRecord; UnitVarHiddenByClass(nil); LocalHiddenByRecord(GRec); UnitRecordAsTarget; NestedRecordsHide(GRec, nil);
  InnerRoutine; Qualified(GRec); NothingHidden(GRec); NotAMember(GRec); AfterTheWith(GRec);
  Writeln(Title, Late);
end;

end.
