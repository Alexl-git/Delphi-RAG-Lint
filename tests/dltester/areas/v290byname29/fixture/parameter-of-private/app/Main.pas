// unused-parameter: 1
unit Main;

{ no interface in sight has a method Reload; one of the stranger has }

interface

uses
  Types;

type
  TView = class(TInterfacedObject, INote)
  private
    procedure Reload(ACount: Integer);
  public
    procedure Show;
  end;

implementation

procedure TView.Reload(ACount: Integer);
begin
  Writeln('reload');
end;

procedure TView.Show;
begin
  Reload(1);
end;

end.
