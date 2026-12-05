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

end.
