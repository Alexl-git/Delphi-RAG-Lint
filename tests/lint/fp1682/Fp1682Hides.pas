unit Fp1682Hides;

{ 1.68.2 FP item 3: hides-ancestor-virtual and a PRIVATE method. A private (or strict private) method is not
  visible to a caller, so it hides nothing for the caller: no finding. A visible method of the same shape, and a
  private method that is not named like an ancestor virtual, are the controls. }

interface

type
  TBase = class
  public
    procedure Render; virtual;
    procedure Draw; virtual;
    procedure Paint; virtual;
  end;

  TKid = class(TBase)
  private
    procedure Render;
  strict private
    procedure Draw;
  public
    procedure Paint;
  end;

implementation

procedure TBase.Render;
begin
end;

procedure TBase.Draw;
begin
end;

procedure TBase.Paint;
begin
end;

procedure TKid.Render;
begin
end;

procedure TKid.Draw;
begin
end;

procedure TKid.Paint;
begin
end;

end.
