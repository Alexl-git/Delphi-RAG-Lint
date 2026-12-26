program LocalRules;

{$APPTYPE CONSOLE}

uses
  uMixed in 'uMixed.pas',
  uTwice in 'uTwice.pas',
  uJump in 'uJump.pas',
  uInline in 'uInline.pas',
  uWarnOff in 'uWarnOff.pas',
  uWarnWhole in 'uWarnWhole.pas',
  uOutParam in 'uOutParam.pas',
  uHidden in 'uHidden.pas',
  uKeep in 'uKeep.pas',
  uKeepUser in 'uKeepUser.pas',
  uKeepOther in 'uKeepOther.pas';

begin
  UseKeep;
  UseOther;
end.
