unit FLib;

interface

type
  TGrid = class
  protected
    function Prot: string;
  strict protected
    function SProt: string;
  private
    function Priv: string;
  protected
    function Over(A: Integer): string; overload;
  public
    function Over(const A: string): string; overload;
  end;

  TOther = class(TGrid)
  end;

implementation

function TGrid.Prot: string;
begin
  Result:= 'FLib.TGrid.Prot';
end;

function TGrid.SProt: string;
begin
  Result:= 'FLib.TGrid.SProt';
end;

function TGrid.Priv: string;
begin
  Result:= 'FLib.TGrid.Priv' + Copy(SProt, 1, 0);
end;

function TGrid.Over(A: Integer): string;
begin
  Result:= 'FLib.TGrid.Over' + Copy(Priv, 1, 0);
end;

function TGrid.Over(const A: string): string;
begin
  Result:= 'FLib.TGrid.Over';
end;

end.