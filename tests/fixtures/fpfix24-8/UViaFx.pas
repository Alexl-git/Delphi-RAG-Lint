unit UViaFx;

interface

/// <summary>Decodes bytes.</summary>
/// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
function DecodeIt(const ABytes: TBytes): string;

/// <summary>Never calls the via routine.</summary>
/// <exception cref="EFooError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
function NoDecode(const ABytes: TBytes): Integer;

implementation

function DecodeIt(const ABytes: TBytes): string;
begin
  Result:= TEncoding.UTF8.GetString(ABytes);
end;

function NoDecode(const ABytes: TBytes): Integer;
begin
  Result:= Length(ABytes);
end;

end.
