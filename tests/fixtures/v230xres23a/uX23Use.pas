unit uX23Use;

interface

uses
  uX23Types;

procedure X23With(Ps: TX23Items; const L: TX23List; H: TX23Holder; var Rs: TX23Recs);
procedure X23Intrinsic(const S: string; D: Double; C: Char; Ps: TX23Items);

implementation

procedure X23With(Ps: TX23Items; const L: TX23List; H: TX23Holder; var Rs: TX23Recs);
var
  I: Integer;
begin
  I:= 0;
  with Ps[I] do Touch;
  with L[1] do Touch;
  with H.Recs[2] do Bump;
  with H.Arr[I] do Code:= Name.Len;
  with Rs[1], Ps[0] do
  begin
    Bump;
    Touch;
  end;
  with Ps[I] do X23Free;
  with H do Clear;
  with Ps[I] do Missing;
end;

procedure X23Intrinsic(const S: string; D: Double; C: Char; Ps: TX23Items);
var
  N: Integer;
begin
  N:= Length(S).Twice;
  N:= SizeOf(S).Twice + N;
  N:= Trunc(D).Halve + N;
  N:= Round(D).Halve + N;
  if Chr(65).IsX or UpCase(C).IsX then Inc(N);
  N:= Default(TX23Rec).Val + N;
  N:= Concat(S, S).Len + N;
  N:= Pos('a', S).Twice + N;
end;

end.