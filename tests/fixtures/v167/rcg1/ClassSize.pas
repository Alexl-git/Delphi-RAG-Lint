unit ClassSize;

interface

type
  TBig = class  // FIRE class-too-large
  private
    FX: Integer;
  public
    procedure M1;
    procedure M2;
    procedure M3;
  end;

  TGood = class
  private
    FX: Integer;
  public
    procedure M1;
    procedure M2;
  end;

  TOuter = class
  public
    type
      TInner = class  // FIRE class-too-large
      private
        FX: Integer;
      public
        procedure M1;
        procedure M2;
        procedure M3;
      end;
  public
    procedure Small;
  end;

  { FP-F4 near-miss: 4 Get/Set pairs (36 lines) + 2 methods of 15 lines = 66 > 60, but only 30 non-accessor lines }
  TAccessorHeavy = class
  private
    FX, FA, FB, FC, FD: Integer;
    FChanged: Boolean;
    function GetA: Integer;
    procedure SetA(AValue: Integer);
    function GetB: Integer;
    procedure SetB(AValue: Integer);
    function GetC: Integer;
    procedure SetC(AValue: Integer);
    function GetD: Integer;
    procedure SetD(AValue: Integer);
  public
    procedure Work1;
    procedure Work2;
  end;

  { FP-F4 near-miss: a generated accessor class -- 9 Get/Set pairs and one 65-line method: 18 of 19 methods (95 %) are short accessors }
  TDataObject = class
  private
    FX, FA, FB, FC, FD, FE, FF, FG, FH, FI: Integer;
    FChanged: Boolean;
    function GetA: Integer;
    procedure SetA(AValue: Integer);
    function GetB: Integer;
    procedure SetB(AValue: Integer);
    function GetC: Integer;
    procedure SetC(AValue: Integer);
    function GetD: Integer;
    procedure SetD(AValue: Integer);
    function GetE: Integer;
    procedure SetE(AValue: Integer);
    function GetF: Integer;
    procedure SetF(AValue: Integer);
    function GetG: Integer;
    procedure SetG(AValue: Integer);
    function GetH: Integer;
    procedure SetH(AValue: Integer);
    function GetI: Integer;
    procedure SetI(AValue: Integer);
  public
    procedure Assign;
  end;

  { FP-F4 positive control: 2 Get/Set pairs and 62 non-accessor lines; accessors are 4 of 6 methods (67 %) }
  TMixed = class  // FIRE class-too-large
  private
    FX, FA, FB: Integer;
    FChanged: Boolean;
    function GetA: Integer;
    procedure SetA(AValue: Integer);
    function GetB: Integer;
    procedure SetB(AValue: Integer);
  public
    procedure Work1;
    procedure Work2;
  end;

  { FP-F4 positive control: a Get method of 62 lines is not a short accessor }
  TLongGetter = class  // FIRE class-too-large
  private
    FX: Integer;
  public
    function GetTotal: Integer;
  end;

  TRec = record
    FX: Integer;
    procedure M1;
    procedure M2;
    procedure M3;
  end;

implementation

procedure TBig.M1;
begin
  FX := FX + 0;
  FX := FX + 1;
  FX := FX + 2;
  FX := FX + 3;
  FX := FX + 4;
  FX := FX + 5;
  FX := FX + 6;
  FX := FX + 7;
  FX := FX + 8;
  FX := FX + 9;
  FX := FX + 10;
  FX := FX + 11;
  FX := FX + 12;
  FX := FX + 13;
  FX := FX + 14;
  FX := FX + 15;
  FX := FX + 16;
  FX := FX + 17;
  FX := FX + 18;
  FX := FX + 19;
  FX := FX + 20;
  FX := FX + 21;
end;

procedure TBig.M2;
begin
  FX := FX + 0;
  FX := FX + 1;
  FX := FX + 2;
  FX := FX + 3;
  FX := FX + 4;
  FX := FX + 5;
  FX := FX + 6;
  FX := FX + 7;
  FX := FX + 8;
  FX := FX + 9;
  FX := FX + 10;
  FX := FX + 11;
  FX := FX + 12;
  FX := FX + 13;
  FX := FX + 14;
  FX := FX + 15;
  FX := FX + 16;
  FX := FX + 17;
  FX := FX + 18;
  FX := FX + 19;
  FX := FX + 20;
  FX := FX + 21;
end;

procedure TBig.M3;
begin
  FX := FX + 0;
  FX := FX + 1;
  FX := FX + 2;
  FX := FX + 3;
  FX := FX + 4;
  FX := FX + 5;
  FX := FX + 6;
  FX := FX + 7;
  FX := FX + 8;
  FX := FX + 9;
  FX := FX + 10;
  FX := FX + 11;
  FX := FX + 12;
  FX := FX + 13;
  FX := FX + 14;
  FX := FX + 15;
  FX := FX + 16;
  FX := FX + 17;
  FX := FX + 18;
  FX := FX + 19;
  FX := FX + 20;
  FX := FX + 21;
end;

procedure TGood.M1;
begin
  FX := FX + 0;
  FX := FX + 1;
  FX := FX + 2;
  FX := FX + 3;
  FX := FX + 4;
  FX := FX + 5;
  FX := FX + 6;
  FX := FX + 7;
  FX := FX + 8;
  FX := FX + 9;
  FX := FX + 10;
  FX := FX + 11;
  FX := FX + 12;
  FX := FX + 13;
  FX := FX + 14;
  FX := FX + 15;
  FX := FX + 16;
  FX := FX + 17;
  FX := FX + 18;
  FX := FX + 19;
  FX := FX + 20;
  FX := FX + 21;
end;

procedure TGood.M2;
begin
  FX := FX + 0;
  FX := FX + 1;
  FX := FX + 2;
  FX := FX + 3;
  FX := FX + 4;
  FX := FX + 5;
  FX := FX + 6;
  FX := FX + 7;
  FX := FX + 8;
  FX := FX + 9;
  FX := FX + 10;
  FX := FX + 11;
  FX := FX + 12;
  FX := FX + 13;
  FX := FX + 14;
  FX := FX + 15;
  FX := FX + 16;
  FX := FX + 17;
  FX := FX + 18;
  FX := FX + 19;
  FX := FX + 20;
  FX := FX + 21;
end;

procedure TOuter.TInner.M1;
begin
  FX := FX + 0;
  FX := FX + 1;
  FX := FX + 2;
  FX := FX + 3;
  FX := FX + 4;
  FX := FX + 5;
  FX := FX + 6;
  FX := FX + 7;
  FX := FX + 8;
  FX := FX + 9;
  FX := FX + 10;
  FX := FX + 11;
  FX := FX + 12;
  FX := FX + 13;
  FX := FX + 14;
  FX := FX + 15;
  FX := FX + 16;
  FX := FX + 17;
  FX := FX + 18;
  FX := FX + 19;
  FX := FX + 20;
  FX := FX + 21;
end;

procedure TOuter.TInner.M2;
begin
  FX := FX + 0;
  FX := FX + 1;
  FX := FX + 2;
  FX := FX + 3;
  FX := FX + 4;
  FX := FX + 5;
  FX := FX + 6;
  FX := FX + 7;
  FX := FX + 8;
  FX := FX + 9;
  FX := FX + 10;
  FX := FX + 11;
  FX := FX + 12;
  FX := FX + 13;
  FX := FX + 14;
  FX := FX + 15;
  FX := FX + 16;
  FX := FX + 17;
  FX := FX + 18;
  FX := FX + 19;
  FX := FX + 20;
  FX := FX + 21;
end;

procedure TOuter.TInner.M3;
begin
  FX := FX + 0;
  FX := FX + 1;
  FX := FX + 2;
  FX := FX + 3;
  FX := FX + 4;
  FX := FX + 5;
  FX := FX + 6;
  FX := FX + 7;
  FX := FX + 8;
  FX := FX + 9;
  FX := FX + 10;
  FX := FX + 11;
  FX := FX + 12;
  FX := FX + 13;
  FX := FX + 14;
  FX := FX + 15;
  FX := FX + 16;
  FX := FX + 17;
  FX := FX + 18;
  FX := FX + 19;
  FX := FX + 20;
  FX := FX + 21;
end;

procedure TOuter.Small;
begin
end;

procedure TRec.M1;
begin
  FX := FX + 0;
  FX := FX + 1;
  FX := FX + 2;
  FX := FX + 3;
  FX := FX + 4;
  FX := FX + 5;
  FX := FX + 6;
  FX := FX + 7;
  FX := FX + 8;
  FX := FX + 9;
  FX := FX + 10;
  FX := FX + 11;
  FX := FX + 12;
  FX := FX + 13;
  FX := FX + 14;
  FX := FX + 15;
  FX := FX + 16;
  FX := FX + 17;
  FX := FX + 18;
  FX := FX + 19;
  FX := FX + 20;
  FX := FX + 21;
end;

procedure TRec.M2;
begin
  FX := FX + 0;
  FX := FX + 1;
  FX := FX + 2;
  FX := FX + 3;
  FX := FX + 4;
  FX := FX + 5;
  FX := FX + 6;
  FX := FX + 7;
  FX := FX + 8;
  FX := FX + 9;
  FX := FX + 10;
  FX := FX + 11;
  FX := FX + 12;
  FX := FX + 13;
  FX := FX + 14;
  FX := FX + 15;
  FX := FX + 16;
  FX := FX + 17;
  FX := FX + 18;
  FX := FX + 19;
  FX := FX + 20;
  FX := FX + 21;
end;

procedure TRec.M3;
begin
  FX := FX + 0;
  FX := FX + 1;
  FX := FX + 2;
  FX := FX + 3;
  FX := FX + 4;
  FX := FX + 5;
  FX := FX + 6;
  FX := FX + 7;
  FX := FX + 8;
  FX := FX + 9;
  FX := FX + 10;
  FX := FX + 11;
  FX := FX + 12;
  FX := FX + 13;
  FX := FX + 14;
  FX := FX + 15;
  FX := FX + 16;
  FX := FX + 17;
  FX := FX + 18;
  FX := FX + 19;
  FX := FX + 20;
  FX := FX + 21;
end;

function TAccessorHeavy.GetA: Integer;
begin
  Result := FA;
end;

procedure TAccessorHeavy.SetA(AValue: Integer);
begin
  FA := AValue;
  FChanged := True;
end;

function TAccessorHeavy.GetB: Integer;
begin
  Result := FB;
end;

procedure TAccessorHeavy.SetB(AValue: Integer);
begin
  FB := AValue;
  FChanged := True;
end;

function TAccessorHeavy.GetC: Integer;
begin
  Result := FC;
end;

procedure TAccessorHeavy.SetC(AValue: Integer);
begin
  FC := AValue;
  FChanged := True;
end;

function TAccessorHeavy.GetD: Integer;
begin
  Result := FD;
end;

procedure TAccessorHeavy.SetD(AValue: Integer);
begin
  FD := AValue;
  FChanged := True;
end;

procedure TAccessorHeavy.Work1;
begin
  FX := FX + 0;
  FX := FX + 1;
  FX := FX + 2;
  FX := FX + 3;
  FX := FX + 4;
  FX := FX + 5;
  FX := FX + 6;
  FX := FX + 7;
  FX := FX + 8;
  FX := FX + 9;
  FX := FX + 10;
  FX := FX + 11;
  FX := FX + 12;
end;

procedure TAccessorHeavy.Work2;
begin
  FX := FX + 0;
  FX := FX + 1;
  FX := FX + 2;
  FX := FX + 3;
  FX := FX + 4;
  FX := FX + 5;
  FX := FX + 6;
  FX := FX + 7;
  FX := FX + 8;
  FX := FX + 9;
  FX := FX + 10;
  FX := FX + 11;
  FX := FX + 12;
end;

function TDataObject.GetA: Integer;
begin
  Result := FA;
end;

procedure TDataObject.SetA(AValue: Integer);
begin
  FA := AValue;
  FChanged := True;
end;

function TDataObject.GetB: Integer;
begin
  Result := FB;
end;

procedure TDataObject.SetB(AValue: Integer);
begin
  FB := AValue;
  FChanged := True;
end;

function TDataObject.GetC: Integer;
begin
  Result := FC;
end;

procedure TDataObject.SetC(AValue: Integer);
begin
  FC := AValue;
  FChanged := True;
end;

function TDataObject.GetD: Integer;
begin
  Result := FD;
end;

procedure TDataObject.SetD(AValue: Integer);
begin
  FD := AValue;
  FChanged := True;
end;

function TDataObject.GetE: Integer;
begin
  Result := FE;
end;

procedure TDataObject.SetE(AValue: Integer);
begin
  FE := AValue;
  FChanged := True;
end;

function TDataObject.GetF: Integer;
begin
  Result := FF;
end;

procedure TDataObject.SetF(AValue: Integer);
begin
  FF := AValue;
  FChanged := True;
end;

function TDataObject.GetG: Integer;
begin
  Result := FG;
end;

procedure TDataObject.SetG(AValue: Integer);
begin
  FG := AValue;
  FChanged := True;
end;

function TDataObject.GetH: Integer;
begin
  Result := FH;
end;

procedure TDataObject.SetH(AValue: Integer);
begin
  FH := AValue;
  FChanged := True;
end;

function TDataObject.GetI: Integer;
begin
  Result := FI;
end;

procedure TDataObject.SetI(AValue: Integer);
begin
  FI := AValue;
  FChanged := True;
end;

procedure TDataObject.Assign;
begin
  FX := FX + 0;
  FX := FX + 1;
  FX := FX + 2;
  FX := FX + 3;
  FX := FX + 4;
  FX := FX + 5;
  FX := FX + 6;
  FX := FX + 7;
  FX := FX + 8;
  FX := FX + 9;
  FX := FX + 10;
  FX := FX + 11;
  FX := FX + 12;
  FX := FX + 13;
  FX := FX + 14;
  FX := FX + 15;
  FX := FX + 16;
  FX := FX + 17;
  FX := FX + 18;
  FX := FX + 19;
  FX := FX + 20;
  FX := FX + 21;
  FX := FX + 22;
  FX := FX + 23;
  FX := FX + 24;
  FX := FX + 25;
  FX := FX + 26;
  FX := FX + 27;
  FX := FX + 28;
  FX := FX + 29;
  FX := FX + 30;
  FX := FX + 31;
  FX := FX + 32;
  FX := FX + 33;
  FX := FX + 34;
  FX := FX + 35;
  FX := FX + 36;
  FX := FX + 37;
  FX := FX + 38;
  FX := FX + 39;
  FX := FX + 40;
  FX := FX + 41;
  FX := FX + 42;
  FX := FX + 43;
  FX := FX + 44;
  FX := FX + 45;
  FX := FX + 46;
  FX := FX + 47;
  FX := FX + 48;
  FX := FX + 49;
  FX := FX + 50;
  FX := FX + 51;
  FX := FX + 52;
  FX := FX + 53;
  FX := FX + 54;
  FX := FX + 55;
  FX := FX + 56;
  FX := FX + 57;
  FX := FX + 58;
  FX := FX + 59;
  FX := FX + 60;
  FX := FX + 61;
  FX := FX + 62;
end;

function TMixed.GetA: Integer;
begin
  Result := FA;
end;

procedure TMixed.SetA(AValue: Integer);
begin
  FA := AValue;
  FChanged := True;
end;

function TMixed.GetB: Integer;
begin
  Result := FB;
end;

procedure TMixed.SetB(AValue: Integer);
begin
  FB := AValue;
  FChanged := True;
end;

procedure TMixed.Work1;
begin
  FX := FX + 0;
  FX := FX + 1;
  FX := FX + 2;
  FX := FX + 3;
  FX := FX + 4;
  FX := FX + 5;
  FX := FX + 6;
  FX := FX + 7;
  FX := FX + 8;
  FX := FX + 9;
  FX := FX + 10;
  FX := FX + 11;
  FX := FX + 12;
  FX := FX + 13;
  FX := FX + 14;
  FX := FX + 15;
  FX := FX + 16;
  FX := FX + 17;
  FX := FX + 18;
  FX := FX + 19;
  FX := FX + 20;
  FX := FX + 21;
  FX := FX + 22;
  FX := FX + 23;
  FX := FX + 24;
  FX := FX + 25;
  FX := FX + 26;
  FX := FX + 27;
  FX := FX + 28;
end;

procedure TMixed.Work2;
begin
  FX := FX + 0;
  FX := FX + 1;
  FX := FX + 2;
  FX := FX + 3;
  FX := FX + 4;
  FX := FX + 5;
  FX := FX + 6;
  FX := FX + 7;
  FX := FX + 8;
  FX := FX + 9;
  FX := FX + 10;
  FX := FX + 11;
  FX := FX + 12;
  FX := FX + 13;
  FX := FX + 14;
  FX := FX + 15;
  FX := FX + 16;
  FX := FX + 17;
  FX := FX + 18;
  FX := FX + 19;
  FX := FX + 20;
  FX := FX + 21;
  FX := FX + 22;
  FX := FX + 23;
  FX := FX + 24;
  FX := FX + 25;
  FX := FX + 26;
  FX := FX + 27;
  FX := FX + 28;
end;

function TLongGetter.GetTotal: Integer;
begin
  Result := 0;
  FX := FX + 0;
  FX := FX + 1;
  FX := FX + 2;
  FX := FX + 3;
  FX := FX + 4;
  FX := FX + 5;
  FX := FX + 6;
  FX := FX + 7;
  FX := FX + 8;
  FX := FX + 9;
  FX := FX + 10;
  FX := FX + 11;
  FX := FX + 12;
  FX := FX + 13;
  FX := FX + 14;
  FX := FX + 15;
  FX := FX + 16;
  FX := FX + 17;
  FX := FX + 18;
  FX := FX + 19;
  FX := FX + 20;
  FX := FX + 21;
  FX := FX + 22;
  FX := FX + 23;
  FX := FX + 24;
  FX := FX + 25;
  FX := FX + 26;
  FX := FX + 27;
  FX := FX + 28;
  FX := FX + 29;
  FX := FX + 30;
  FX := FX + 31;
  FX := FX + 32;
  FX := FX + 33;
  FX := FX + 34;
  FX := FX + 35;
  FX := FX + 36;
  FX := FX + 37;
  FX := FX + 38;
  FX := FX + 39;
  FX := FX + 40;
  FX := FX + 41;
  FX := FX + 42;
  FX := FX + 43;
  FX := FX + 44;
  FX := FX + 45;
  FX := FX + 46;
  FX := FX + 47;
  FX := FX + 48;
  FX := FX + 49;
  FX := FX + 50;
  FX := FX + 51;
  FX := FX + 52;
  FX := FX + 53;
  FX := FX + 54;
  FX := FX + 55;
  FX := FX + 56;
  FX := FX + 57;
  FX := FX + 58;
end;

end.
