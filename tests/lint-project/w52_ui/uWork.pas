unit uWork;

interface

uses
  System.Classes, Vcl.Forms;

type
  TReader = class(TThread)
  protected
    procedure Execute; override;
  public
    procedure ReadAll;
    procedure ReadName;
    procedure ReadAndPump;
    procedure ReadTitle;
  end;

implementation

procedure TReader.Execute;
begin
  ReadAll; // OK ui-access-in-thread-transitive
  ReadName; // OK ui-access-in-thread-transitive
  ReadAndPump; // HIT ui-access-in-thread-transitive
  ReadTitle; // HIT ui-access-in-thread-transitive
end;

procedure TReader.ReadAll;
begin
  while not Application.Terminated do
    Sleep(10); { Application.ProcessMessages is not called here }
end;

procedure TReader.ReadName;
begin
  Writeln(Application.ExeName);
end;

procedure TReader.ReadAndPump;
begin
  while not Application.Terminated do
    Application.ProcessMessages;
end;

procedure TReader.ReadTitle;
begin
  Application.Title:= 'reading';
end;

end.