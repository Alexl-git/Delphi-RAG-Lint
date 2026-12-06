unit uCaseTwins;

interface

uses
  CaseTwinA, CaseTwinB;

function AnswerYes: Integer;
function AnswerRun: Integer;
procedure AnswerGo(ABox: TTwinBox);

implementation

function AnswerYes: Integer;
begin
  Result:= TWIN_YES;
end;

function AnswerRun: Integer;
begin
  Result:= TwinRun;
end;

procedure AnswerGo(ABox: TTwinBox);
begin
  ABox.Go;
end;

end.
