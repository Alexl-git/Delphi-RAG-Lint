unit uThing;
interface
uses System.Generics.Defaults;
type
  IThing = interface
    ['{0B0B2D8F-1B7A-4A53-9C55-6F1F0B7F7A11}']
    procedure Go;
  end;
  TThing = class(TSingletonImplementation, IThing)
  public
    procedure Go;
  end;
procedure Plain(const AThing: TThing);
procedure Mixed(const AThing: TThing);
implementation
procedure TThing.Go;
begin
end;
procedure Plain(const AThing: TThing);
begin
  AThing.Go;
end;
procedure Mixed(const AThing: TThing);
begin
  AThing.Go;
  {$I use.inc}
end;
end.
