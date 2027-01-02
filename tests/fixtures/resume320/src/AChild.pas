unit AChild;

interface

uses
  ZBase;

type
  TAChild = class(TZBase)
  strict private
    FOwn: Integer;
  public
    procedure Load;
    function Total: Integer;
    procedure Paint(pForm: TZForm);
    function Describe: string; override;
  published
    property Caption;
  end;

implementation

procedure TAChild.Load;
begin
  FOwn:= 1;
  FCount:= FCount + FOwn;
  FText:= 'loaded from the base field';
end;

function TAChild.Total: Integer;
begin
  Result:= FCount + FOwn;
end;

procedure TAChild.Paint(pForm: TZForm);
begin
  pForm.Redraw;
  pForm.Title:= FText;
end;

function TAChild.Describe: string;
begin
  Result:= inherited Describe + FText;
end;

end.
