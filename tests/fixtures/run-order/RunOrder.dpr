program RunOrder;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  RoGamma in 'RoGamma.pas',
  RoAlpha in 'RoAlpha.pas',
  RoLog in 'RoLog.pas';

var
  GProgram: ILogged;

procedure FirstAdded;
begin
  Log('exitproc FirstAdded');
end;

procedure SecondAdded;
begin
  Log('exitproc SecondAdded');
end;

begin
  Log('main begin');
  GProgram:= TLogged.Create('RunOrder');
  AddExitProc(FirstAdded);
  AddExitProc(SecondAdded);
  AlphaWork;
  Log('main end');
end.
