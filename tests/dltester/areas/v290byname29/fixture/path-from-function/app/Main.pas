// hardcoded-absolute-path: 2
unit Main;

{ DefaultPath of Types gives a fixed path; the stranger has a function of that name }

interface

uses
  System.Classes, Types;

procedure Load(ALines: TStringList);

implementation

procedure Load(ALines: TStringList);
begin
  ALines.LoadFromFile(DefaultPath);
end;

end.
