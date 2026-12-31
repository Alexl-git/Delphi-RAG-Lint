unit uErrors;

{ Stands for System.SysUtils: the fixture is linted without a library index. }

interface

type
  Exception = class
  strict private
    FText: string;
  public
    constructor Create(const pText: string);
    class procedure RaiseOuterException(pError: TObject);
    property Text: string read FText;
  end;

  EInvalidOp = class(Exception);
  EConvertError = class(Exception);

implementation

constructor Exception.Create(const pText: string);
begin
  inherited Create;
  FText := pText;
end;

class procedure Exception.RaiseOuterException(pError: TObject);
begin
  raise pError;
end;

end.
