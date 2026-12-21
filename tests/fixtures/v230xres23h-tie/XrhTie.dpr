program XrhTie;

{ 2.3 XRES23H fixture (ORM3 CLIENT Blueprint4 shape): the project declares NO TArray; the library holds two
  (Spring.TArray, System.Generics.Collections.TArray), both visible. The site's uses decide: the unit used last. }

{$APPTYPE CONSOLE}

uses
  XrhTieGen in 'XrhTieGen.pas',
  XrhTieSpring in 'XrhTieSpring.pas';

begin
  RunTieGen;
  RunTieSpring;
end.
