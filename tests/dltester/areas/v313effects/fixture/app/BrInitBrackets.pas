unit BrInitBrackets;

interface

var
  GCount: Integer;

implementation

uses
  FxLib;

initialization
  GCount := OpenKeys();

end.