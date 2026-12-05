program NvApp;

{ Fixture v166 R4 (rule di-registered-never-resolved): IUnused is registered and nothing resolves or injects it. }

uses
  NvIntf in 'NvIntf.pas',
  NvConfig in 'NvConfig.pas',
  NvUse in 'NvUse.pas';

begin
  RegisterNv;
  GlobalContainer.Build;
  UseNv;
end.