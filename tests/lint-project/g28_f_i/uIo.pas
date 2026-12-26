unit uIo;

interface

uses
  System.Classes;

type
  TConfigList = class(TStringList)
  public
    procedure Load;
  end;

implementation

procedure TConfigList.Load;
begin
  LoadFromFile('settings.ini'); // HIT default-encoding-io
end;

end.
