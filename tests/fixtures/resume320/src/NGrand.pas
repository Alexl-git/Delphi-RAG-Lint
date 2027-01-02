unit NGrand;

interface

uses
  AChild, ZBase;

type
  TNGrand = class(TAChild)
  public
    procedure Reset;
    function Describe: string; override;
  end;

implementation

procedure TNGrand.Reset;
begin
  FCount:= 0;
  FText:= '';
end;

function TNGrand.Describe: string;
begin
  Result:= 'grand ' + FText;
end;

end.
