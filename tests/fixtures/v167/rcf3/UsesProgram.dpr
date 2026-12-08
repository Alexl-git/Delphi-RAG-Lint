program UsesProgram;

{ uses-not-alphabetical NEAR-MISS: a program's uses order is its initialization order -> silent.
  legacy-initialization-section NEAR-MISS: a program's begin..end. is its main block -> silent. }

uses
  System.SysUtils,
  System.Classes;

begin
  Writeln('run');
end.