unit uOverrides;

interface

type
  TBaseBox = class
  public
    procedure Changed; virtual;
    procedure Click; virtual;
  end;

  TCheckBox = class(TBaseBox)
  public
    procedure Click; override;
  end;

  TLostBox = class(TBaseBox)
  public
    procedure Click; override;
  end;

implementation

procedure TBaseBox.Changed;
begin
  Writeln(1);
end;

procedure TBaseBox.Click;
begin
  Writeln(2);
end;

procedure TCheckBox.Click;
begin
  inherited Changed;
  inherited Click;
end;

procedure TLostBox.Click;
begin
  inherited Changed; // HIT
end;

end.
