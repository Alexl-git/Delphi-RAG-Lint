unit uHooks;

{ missing-inherited-dtor / -ctor: BeforeDestruction and AfterConstruction of TObject are empty; a hook of an ancestor is not (PREC28-B). }

interface

uses
  uBase, uLibBase, uNowhere;

type
  TFirst = class(TApi)
  public
    procedure BeforeDestruction; override;
  end;
  TSecond = class(TFirst)
  public
    procedure BeforeDestruction; override;
  end;
  TThird = class(TLibHook)
  public
    procedure BeforeDestruction; override;
  end;
  TFourth = class(TNowhere)
  public
    procedure BeforeDestruction; override;
  end;

implementation

procedure TFirst.BeforeDestruction;
begin
  Writeln('x');
end;

procedure TSecond.BeforeDestruction; // HIT
begin
  Writeln('x');
end;

procedure TThird.BeforeDestruction; // HIT
begin
  Writeln('x');
end;

procedure TFourth.BeforeDestruction; // HIT
begin
  Writeln('x');
end;

end.
