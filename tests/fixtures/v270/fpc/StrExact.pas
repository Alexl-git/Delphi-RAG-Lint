unit StrExact;

{ Fixture for string-equality-comparison. A line marked FIRE must report; a line marked NEAR-MISS must not. }

interface

type
  TParser = class
  private
    FSrc: string;
    FToks: TArray<string>;
    function Tok(AIndex: Integer): string;
    function Answer(AIndex: Integer): string;
    function Raw(AIndex: Integer): string;
    function Kind(AIndex: Integer): string;
  public
    function Classify(const AName, AOther: string): Integer;
  end;

implementation

{ declared here so that the result type is known without the index of the run-time library }
function UpperCase(const S: string): string;
begin
  Result:= S;
  for var I: Integer:= 1 to Length(S) do Result[I]:= UpCase(S[I]);
end;

function TParser.Classify(const AName, AOther: string): Integer;
begin
  Result:= 0;
  var LName: string:= AName;
  if UpperCase(LName) = LName then Exit(1);  // NEAR-MISS: asks whether the text is in upper case
  if UpperCase(AOther) = LName then Exit(2);  // FIRE string-equality-comparison
  if LName = AOther then Exit(3);  // FIRE string-equality-comparison
  if Tok(1) = 'repeat' then Exit(4);  // NEAR-MISS: one of the codes Tok gives
  if Tok(2) = 'until' then Exit(5);  // NEAR-MISS: one of the codes Tok gives
  if Answer(1) = 'accept' then Exit(6);  // FIRE string-equality-comparison
  if Answer(2) = 'refuse' then Exit(7);  // FIRE string-equality-comparison
  if Raw(1) = 'while' then Exit(9);  // FIRE string-equality-comparison
  if Raw(2) = 'until' then Exit(10);  // FIRE string-equality-comparison
  if Kind(1) = 'Folder' then Exit(8);  // FIRE string-equality-comparison
end;

function TParser.Tok(AIndex: Integer): string;
begin
  Result:= FToks[AIndex];
end;

{ cuts the text as somebody wrote it: Until and UNTIL come out as they are }
function TParser.Raw(AIndex: Integer): string;
begin
  Result:= Copy(FSrc, AIndex, 5);
end;

function TParser.Answer(AIndex: Integer): string;
begin
  Result:= ParamStr(AIndex);
end;

function TParser.Kind(AIndex: Integer): string;
begin
  Result:= Copy(FSrc, AIndex, 1);
end;

end.
