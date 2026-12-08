unit UWork;

interface

type
  IWorker = interface
    ['{0B9E4A11-8C2D-4E5F-A123-1670000000B2}']
    procedure Work;
  end;

  TWorker = class(TInterfacedObject, IWorker)
  public
    procedure Work;
  end;

  TPlain = class
  public
    procedure Hello;
  end;

  TDeep = class
  public
    procedure D1;
    procedure D2;
    procedure D3;
    procedure D4;
    procedure D5;
    procedure D6;
    procedure D7;
    procedure D8;
    procedure D9;
    procedure D10;
  end;

procedure StartupCheck;

implementation

uses
  Vcl.Dialogs;

procedure StartupCheck;
begin
  ShowMessage('starting');
end;

procedure TWorker.Work;
begin
  MessageDlg('work', mtInformation, [mbOK], 0);
end;

procedure TPlain.Hello;
begin
  ShowMessage('hello');
end;

procedure TDeep.D1;
begin
  D2;
end;

procedure TDeep.D2;
begin
  D3;
end;

procedure TDeep.D3;
begin
  D4;
end;

procedure TDeep.D4;
begin
  D5;
end;

procedure TDeep.D5;
begin
  D6;
end;

procedure TDeep.D6;
begin
  D7;
end;

procedure TDeep.D7;
begin
  D8;
end;

procedure TDeep.D8;
begin
  D9;
end;

procedure TDeep.D9;
begin
  D10;
end;

procedure TDeep.D10;
begin
  ShowMessage('deep');
end;

end.
