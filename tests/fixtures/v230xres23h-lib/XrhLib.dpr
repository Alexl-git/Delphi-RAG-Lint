program XrhLib;

{ 2.3 XRES23H fixture: indexed with the platform library DB (read only). The project declares its own TArray
  (XrhOwnArr, as Spring.TArray in ORM3 CLIENT); the library helper ArrayHelper.TArrayHelper helps the RTL TArray. }

{$APPTYPE CONSOLE}

uses
  XrhOwnArr in 'XrhOwnArr.pas',
  XrhLibScope in 'XrhLibScope.pas',
  XrhOwnScope in 'XrhOwnScope.pas';

begin
  RunLibScope;
  RunOwnScope;
end.
