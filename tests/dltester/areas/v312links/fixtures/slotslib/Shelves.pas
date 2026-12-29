unit Shelves;

interface

type
  TShelf = class
  private
    function GetText(AIndex: Integer): string;
    function GetName: string;
  public
    property Texts[AIndex: Integer]: string read GetText;
    property Items[AIndex: Integer]: string read GetText; default;
    property Name: string read GetName;
  end;

implementation

function TShelf.GetText(AIndex: Integer): string;
begin
  Result:= 'ab';
end;

function TShelf.GetName: string;
begin
  Result:= 'ab';
end;

end.
