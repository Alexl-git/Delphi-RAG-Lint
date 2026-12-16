program NearCt;

uses
  uProtoCt in 'uProtoCt.pas',
  uPipeCt in 'uPipeCt.pas',
  uClientCt in 'uClientCt.pas';

begin
  DoPurgeCt;
  DoDropCt;
  DoDropAgainCt;
  DoSaveCt;
  DoRelayCt;
end.
