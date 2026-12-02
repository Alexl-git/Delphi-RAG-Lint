program NoRegApp;

{ Fixture v164 D1 (negative): a program that resolves from a container but
  holds no registration at all -- the container is configured outside this
  closure (a package, a host), so no DI rule may report. }

uses
  NoRegUse in 'NoRegUse.pas';

begin
  UseIt;
end.
