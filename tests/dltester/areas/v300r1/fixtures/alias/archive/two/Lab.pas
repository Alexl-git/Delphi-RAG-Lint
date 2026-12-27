unit Lab;
interface
uses
  Comp;
type
  TCustomLab = class(TPanelBase)
  public
    procedure Go;
  end;
implementation
procedure TCustomLab.Go;
begin
  Paint;
end;
end.
