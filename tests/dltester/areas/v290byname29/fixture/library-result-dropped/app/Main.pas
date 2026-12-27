// rtl-result-discarded: 1
unit Main;

{ Format is the routine of the library; the stranger has one of its own }

interface

uses
  System.SysUtils, Types;

procedure Show(const AText: string);

implementation

procedure Show(const AText: string);
begin
  Format('%s', [AText]);
  Writeln(AText);
end;

end.
