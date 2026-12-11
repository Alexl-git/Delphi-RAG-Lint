unit uBtUse;
{ EXT169-RES-A close evidence 150-RB1-btn: renaming uBtA.TItem.Name is proved although library-typed receivers
  (B.Name, Btn.Name) use the same member name outside a subscript: they count as another symbol's. }
interface
uses Vcl.StdCtrls, uBtA;
type
  THost = class
  public
    Btn: TButton;
    procedure Run(X: TItem; B: TButton);
  end;
implementation
procedure THost.Run(X: TItem; B: TButton);
begin
  X.Name := 'a'; { btn-item }
  B.Name := 'b'; { btn-param }
  Btn.Name := 'c'; { btn-field }
end;
end.