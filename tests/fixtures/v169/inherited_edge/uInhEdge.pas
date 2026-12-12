unit uInhEdge;

interface

type
  TIeBase = class
  public
    procedure Foo; virtual;
    procedure Bar; virtual;
  end;

  TIeDerived = class(TIeBase)
  public
    procedure Foo; override;
    procedure Bar; override;
    procedure Baz;
  end;

implementation

procedure TIeBase.Foo;
begin
end;

procedure TIeBase.Bar;
begin
end;

procedure TIeDerived.Foo;
begin
  inherited Foo; { ie-named }
end;

procedure TIeDerived.Bar;
begin
  inherited; { ie-bare }
end;

procedure TIeDerived.Baz;
begin
  Foo; { ie-plain }
end;

end.