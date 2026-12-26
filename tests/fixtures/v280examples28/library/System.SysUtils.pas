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
    class function GetUTF8: TEncoding; static;
  public
    class property UTF8: TEncoding read GetUTF8;
  end;

procedure Sleep(AMilliseconds: Cardinal);
function Format(const AFormat: string; const AArgs: array of const): string;
function RenameFile(const AOldName, ANewName: string): Boolean;

implementation

constructor Exception.Create(const AMessage: string);
begin
  inherited Create;
  FMessage := AMessage;
end;

class function TEncoding.GetUTF8: TEncoding;
begin
  Result := nil;
end;

procedure Sleep(AMilliseconds: Cardinal);
begin
end;

function Format(const AFormat: string; const AArgs: array of const): string;
begin
  Result := AFormat;
end;

function RenameFile(const AOldName, ANewName: string): Boolean;
begin
  Result := AOldName <> ANewName;
end;

end.
