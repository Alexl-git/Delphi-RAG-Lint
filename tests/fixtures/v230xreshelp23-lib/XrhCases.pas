unit XrhCases;

{ 2.3 XRESHELP23 fixture: which helper is in scope -- a namespace-less uses entry, implementation-section helpers. }

interface

uses
  System.Rtti, Types, Spring, dxXMLReader;

procedure RunCases(const V: TValue);

implementation

uses
  System.Classes, System.SysUtils;

procedure RunCases(const V: TValue);
var
  U: UInt32;
  E: TEncoding;
  S: string;
begin
  if V.Kind = tkInteger then Exit;
  U:= 1;
  U.ToBytes;
  E:= TEncoding.UTF8;
  E.WebName;
  E.Convert(E, E, nil);
  S.ToUpper;
end;

end.
