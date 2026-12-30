unit uSaver;

interface

uses
  Classes, SysUtils, Forms;

procedure SaveText(const AName, AText: string);
procedure SaveThenTell(const AName, AText: string);
procedure Tell(AForm: TForm);

implementation

procedure SaveText(const AName, AText: string);
begin
  with TStreamWriter.Create(AName, False, TEncoding.ASCII) do
  try
    Write(AText); // OK writeln-in-gui-app
  finally
    Free;
  end;
end;

procedure SaveThenTell(const AName, AText: string);
begin
  with TStreamWriter.Create(AName, False, TEncoding.ASCII) do
  try
    if AText <> '' then
    begin
      Write(AText); // OK writeln-in-gui-app
    end;
  finally
    Free;
  end;
  Writeln('saved'); // HIT writeln-in-gui-app
end;

procedure Tell(AForm: TForm);
begin
  with AForm do
  begin
    Caption:= 'told';
    Writeln('told'); // HIT writeln-in-gui-app
  end;
end;

end.
