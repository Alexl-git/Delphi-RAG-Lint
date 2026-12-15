program G71Send;

uses
  uProto169 in 'uProto169.pas',
  uPipe169 in 'uPipe169.pas',
  uClient169 in 'uClient169.pas';

begin
  DoPing;
  DoSave;
  DoPurge;
  NotASend;
end.
