unit uQueue;

interface

uses
  System.Classes;

type
  TLoader = class(TThread)
  private
    FText: string;
    procedure AskUser;
    procedure ShowText;
    procedure Confirm;
  protected
    procedure Execute; override;
  end;

implementation

uses
  System.SysUtils
  , Vcl.Forms
  , Vcl.Dialogs
  ;

procedure TLoader.Confirm;
begin
  ShowMessage(FText);
end;

procedure TLoader.AskUser;
begin
  Confirm;
end;

procedure TLoader.ShowText;
begin
  Application.MainForm.Caption:= FText;
end;

procedure TLoader.Execute;
begin
  Synchronize(ShowText);
  Synchronize(AskUser); // HIT
  TThread.Queue(nil, // HIT
    procedure
    begin
      ShowMessage(FText);
    end);
  TThread.Queue(nil,
    procedure
    begin
      Application.MainForm.Caption:= 'ready';
    end);
  Synchronize(AskUser);
  TThread.ForceQueue(nil,
    procedure
    begin
      Confirm;
    end);
end;

end.
