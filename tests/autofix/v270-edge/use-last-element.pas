unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils, System.Generics.Collections;

type
  TBox = class
  private
    FItems: TList<Integer>;
    function GetItems: TList<Integer>;
  public
    property Items: TList<Integer> read GetItems;
    procedure Show;
  end;

function TBox.GetItems: TList<Integer>;
begin
  Writeln('getter');
  Result:= FItems;
end;

procedure TBox.Show;
begin
  Writeln(Items[Items.Count - 1]);
end;

procedure One(L: TList<Integer>);
var
  B: TBox;
begin
  B:= TBox.Create;
  try
    B.FItems:= L;
    try
      Writeln(L[L.Count - 1]);
    except
      on E: Exception do Writeln(E.ClassName);
    end;
    try
      B.Show;
    except
      on E: Exception do Writeln(E.ClassName);
    end;
  finally
    B.Free;
  end;
end;

procedure Run;
var
  L: TList<Integer>;
begin
  L:= TList<Integer>.Create;
  try
    One(L);
    L.Add(1);
    One(L);
    L.Add(2);
    One(L);
  finally
    L.Free;
  end;
end;

end.
