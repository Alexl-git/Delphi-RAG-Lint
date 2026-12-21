program XrdLib;

{ 2.3 XRES23D fixture: indexed with the platform library DB (read only). }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  XrdHelper in 'XrdHelper.pas',
  XrdCases in 'XrdCases.pas';

begin
  RunCases;
end.
