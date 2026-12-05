unit MutableGlobalVariableSections;

interface

type
  TResolver = class
  private
  var
    FStore: TObject;
    FCount: Integer;
  public
  class var
    GShared: Integer;
    procedure Run;
  end;

var
  GPublic: Integer;

threadvar
  TPerThread: Integer;

implementation

var
  GPrivate: string;

threadvar
  TPrefix: string;

procedure TResolver.Run;
begin
  GPrivate := TPrefix;
end;

end.