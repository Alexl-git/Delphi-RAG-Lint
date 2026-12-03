unit uAmb1;

interface

uses uDefs;

type
  TAmb = class
  public
    procedure Bar;
  end;

function GDup: TArray<TInner>;

implementation

procedure TAmb.Bar; begin end;
function GDup: TArray<TInner>; begin Result := nil; end;

end.
