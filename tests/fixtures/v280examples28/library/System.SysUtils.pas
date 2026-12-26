unit System.SysUtils;

{ Stand-in for the RTL unit: just the declarations the rule examples need. }

interface

type
  Exception = class(TObject)
  private
    FMessage: string;
  public
    constructor Create(const AMessage: string);
    property Message: string read FMessage write FMessage;
  end;

  TEncoding = class(TObject)
  private
    class var FUtf8: TEncoding;
  public
    class property UTF8: TEncoding read FUtf8;
  end;

procedure Sleep(AMilliseconds: Cardinal);
function Format(const AFormat: string; const AArgs: array of const): string;

implementation

constructor Exception.Create(const AMessage: string);
begin
  inherited Create;
  FMessage := AMessage;
end;

procedure Sleep(AMilliseconds: Cardinal);
begin
end;

function Format(const AFormat: string; const AArgs: array of const): string;
begin
  Result := AFormat;
end;

end.
