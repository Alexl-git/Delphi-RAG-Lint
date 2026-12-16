unit RfMain;

interface

uses
  RfOther;

type
  IRfB = interface
    ['{5E0B7E0A-55C1-4D0C-9D0B-3C3B0E1B2A01}']
    procedure Ping;
  end;

  TRfA = class
  private
    FLink: TRfOther;
    FCount: Integer;
  public
    procedure DoIt;
    procedure Over(X: Integer); overload;
    procedure Over(X: string); overload;
    property Count: Integer read FCount write FCount;
  end;

  TRfB = class
  private
    FLink: TRfA;
    FCount: Integer;
  public
    procedure DoIt;
    procedure Use;
    property Count: Integer read FCount write FCount;
  end;

procedure Take(const A: IRfB);
procedure Take2(const A: IRfB; B: TRfB);

implementation

procedure Take(const A: IRfB);
begin
  A.Ping;
end;

procedure Take2(const A: IRfB; B: TRfB);
begin
  A.Ping;
  B.DoIt;
  B.Count := 2;
end;

procedure TRfA.DoIt;
begin
  FCount := 1;
end;

procedure TRfA.Over(X: Integer);
begin
  FCount := X;
end;

procedure TRfA.Over(X: string);
begin
  FCount := Length(X);
end;

procedure TRfB.DoIt;
begin
  FCount := 2;
end;

procedure TRfB.Use;
var
  Local: TRfA;
begin
  FLink.DoIt;
  Self.DoIt;
  DoIt;
  Local := FLink;
  Local.DoIt;
  Missing.DoIt;
  FCount := Count;
end;

end.
