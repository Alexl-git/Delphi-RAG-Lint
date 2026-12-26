program KProg;
{$APPTYPE CONSOLE}
uses
  KEnum in 'KEnum.pas',
  KConst in 'KConst.pas',
  KFirst in 'KFirst.pas',
  KLast in 'KLast.pas',
  KImpl in 'KImpl.pas',
  KImplC in 'KImplC.pas',
  KOwn in 'KOwn.pas';
begin
  KFirst.Run;
  KLast.Run;
  KImpl.Run;
  KImplC.Run;
  KOwn.Run;
end.
