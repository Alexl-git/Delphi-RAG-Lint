unit uRecord;

interface

type
  TAnswerKind = (akNone, akText);

  TAnswer = record
    Found: Boolean;
    Text: string;
    Count: Integer;
    Kind: TAnswerKind;
    Unread: Integer;
  end;

  TShared = record
    case Integer of
      0: (Whole: Integer);
      1: (Low, High: Word);
  end;

  TCleared = record
    Size: Integer;
    class operator Initialize(out ADest: TCleared);
  end;

  TWithMethod = record
    Size: Integer;
    Width: Integer;
    procedure Reset;
  end;

function NeverSet(const AText: string): TAnswer;
function SetOnOneWay(const AText: string): TAnswer;
function SetInBothBranches(const AText: string): TAnswer;
function BeginsWithDefault(const AText: string): TAnswer;
function HandsOver(const AText: string): TAnswer;
function LeavesWithValue(const AText: string): TAnswer;
function RaisesElsewhere(const AText: string): TAnswer;
function MakeShared: TShared;
function MakeCleared: TCleared;
function CallsMethod: TWithMethod;
function Sum(const AText: string): Integer;

implementation

uses
  System.SysUtils;

class operator TCleared.Initialize(out ADest: TCleared);
begin
  ADest.Size:= 0;
end;

procedure TWithMethod.Reset;
begin
  Size:= 0;
  Width:= 0;
end;

procedure Fill(var AAnswer: TAnswer);
begin
  AAnswer.Count:= 1;
end;

function NeverSet(const AText: string): TAnswer; // HIT
begin
  Result.Found:= AText <> '';
  Result.Text:= AText;
  Result.Kind:= akText;
end;

function SetOnOneWay(const AText: string): TAnswer; // HIT
begin
  Result.Found:= AText <> '';
  Result.Kind:= akNone;
  if Result.Found then
    Result.Count:= Length(AText);
end;

function SetInBothBranches(const AText: string): TAnswer;
begin
  Result.Kind:= akNone;
  if AText = '' then
  begin
    Result.Found:= False;
    Result.Count:= 0;
  end
  else
  begin
    Result.Found:= True;
    Result.Count:= Length(AText);
  end;
end;

function BeginsWithDefault(const AText: string): TAnswer;
begin
  Result:= Default(TAnswer);
  Result.Text:= AText;
end;

function HandsOver(const AText: string): TAnswer;
begin
  Fill(Result);
  Result.Text:= AText;
end;

function LeavesWithValue(const AText: string): TAnswer;
begin
  if AText = '' then Exit(Default(TAnswer));
  Result.Found:= True;
  Result.Count:= 1;
  Result.Kind:= akText;
end;

function RaisesElsewhere(const AText: string): TAnswer;
begin
  Result.Found:= True;
  Result.Kind:= akText;
  if AText = '' then raise Exception.Create('no text');
  Result.Count:= Length(AText);
end;

function MakeShared: TShared;
begin
  Result.Low:= 1;
  Result.High:= 2;
end;

function MakeCleared: TCleared;
begin
  if Random(2) = 1 then
    Result.Size:= 1;
end;

function CallsMethod: TWithMethod;
begin
  Result.Reset;
  Result.Size:= 1;
end;

function Sum(const AText: string): Integer;
begin
  var LAnswer: TAnswer:= NeverSet(AText);
  Result:= LAnswer.Count;
  if LAnswer.Found and (LAnswer.Kind = akText) then
    Inc(Result, SetOnOneWay(AText).Count);
  Inc(Result, MakeShared.Whole + MakeCleared.Size + CallsMethod.Width);
end;

end.
