program ProjC;

{ FP170 C3 fixture project. lib\ (LibStr) is the LIBRARY; the project defines FP170C3, so LibStr becomes a
  conditional copy. The test writes a second copy of this folder whose uses list names LibStr too: the copy's
  bindings must not change with the program's uses list. }

{$APPTYPE CONSOLE}

uses
  CMain in 'CMain.pas';

begin
  Go;
end.