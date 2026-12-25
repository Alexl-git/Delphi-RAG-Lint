unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils, System.Math, System.StrUtils;

var
  Calls: Integer;

function Next: Integer;
begin
  Inc(Calls);
  Result:= Calls;
end;

procedure One(A, B: Integer; const S, T: string; D: Double);
var
  N: Integer;
  Text: string;
  F: Double;
begin
  N:= IfThen(A < B, A, B);
  Write(N, ' ');
  N:= IfThen(A < B, Next, Next + 10);
  Write(N, ' ', Calls, ' ');
  N:= IfThen(Next > 3, A, A);
  Write(N, ' ', Calls, ' ');
  N:= IfThen(A < B, B, B);
  Write(N, ' ');
  N:= 2 * IfThen(A < B, A + 1, A + 1);
  Write(N, ' ');
  N:= 2 * IfThen(A = 0, 1, B) + 1;
  Write(N, ' ');
  F:= IfThen(A > B, D, 0.1);
  Write(F.ToString(TFormatSettings.Invariant), ' ');
  F:= IfThen(A > B, 1, 2);
  Write(F.ToString(TFormatSettings.Invariant), ' ');
  Text:= IfThen(S = '', T, S);
  Write(Text, ' ');
  Text:= 'x' + IfThen(S <> T, S + '1', T + '2') + 'y';
  Writeln(Text, ' ', Length(IfThen(S = T, 'one', '')));
end;

procedure Run;
begin
  One(0, 0, '', '', 0);
  One(Low(Integer), MaxInt, 'a', '', -0.0);
  One(5, -5, '', 'b', 1.7E308);
end;

end.