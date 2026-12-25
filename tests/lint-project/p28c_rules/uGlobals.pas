unit uGlobals;

interface

uses
  System.Classes;

var
  Names: TStringList;
  Values: TStringList;

implementation

procedure MyFreeAndNil(var pObject: TStringList); external 'tools.dll';

initialization
  Names := TStringList.Create;
  Values := TStringList.Create; // HIT

finalization
  MyFreeAndNil(Names);

end.
