unit RdInit;

interface

uses
  RdLib;

var
  Store: TRegistry;
  Total: Integer;

implementation

initialization
  Total:= Store.CountKeys;

end.
