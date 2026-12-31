unit uKeep;

{ 2.16: an object created in the argument of a const interface parameter. The call takes no reference; the callee can. }

interface

type
  IShape = interface
    ['{5B1C8F0E-6C1D-4E4B-9A55-0C7A3C4D1E21}']
    procedure Draw;
  end;

  TShape = class(TInterfacedObject, IShape)
  public
    procedure Draw;
  end;

  TBoard = class
  strict private
    FShape: IShape;
  public
    procedure Take(const pShape: IShape);
    procedure Fill;
  end;

procedure UseAll; // HIT unused-public-symbol

implementation

procedure TShape.Draw;
begin
  Writeln(ClassName);
end;

procedure TBoard.Take(const pShape: IShape);
begin
  FShape := pShape;
  FShape.Draw;
end;

procedure TBoard.Fill;
begin
  Take(TShape.Create);
  {$IFDEF WIRED}
  Refresh; { a method of another build, not the routine of uHead: this unit does not use uHead }
  {$ENDIF}
end;

procedure DrawKept(const pShape: IShape);
var
  Kept: IShape;
begin
  Kept := pShape;
  Kept.Draw;
end;

procedure DrawOnly(const pShape: IShape);
begin
  pShape.Draw;
end;

procedure DrawSometimes(const pShape: IShape; pIsKept: Boolean);
var
  Kept: IShape;
begin
  if pIsKept then Kept := pShape;
  pShape.Draw;
end;

procedure UseAll;
begin
  DrawKept(TShape.Create);
  DrawOnly(TShape.Create); // HIT class-passed-as-interface
  DrawSometimes(TShape.Create, False); // HIT class-passed-as-interface
end;

end.
