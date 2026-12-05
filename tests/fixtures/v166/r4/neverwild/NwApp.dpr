program NwApp;

{ Fixture v166 R4 (rule di-registered-never-resolved): a generic Resolve<I> can resolve anything, so the rule is silent. }

uses
  NwIntf in 'NwIntf.pas',
  NwConfig in 'NwConfig.pas',
  NwFactory in 'NwFactory.pas';

begin
  RegisterNw;
  GlobalContainer.Build;
  Make<INwA>;
end.