unit VBase;

interface

type
  TBase = class
  private
    procedure Hide(ALevel: Integer);
  protected
    procedure Show(ALevel: Integer);
  end;

implementation

procedure TBase.Hide(ALevel: Integer);
begin
  Halt(1);
end;

procedure TBase.Show(ALevel: Integer);
begin
  Hide(ALevel);
end;

end.
