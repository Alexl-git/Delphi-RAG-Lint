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

  { Kind and Id say which of the other fields count }
  TMessage = record
    Kind: TAnswerKind;
    Sender: Pointer;
    Code: Integer;
  end;

  TFound = record
    Id: Integer;
    Size: Integer;
    Color: Integer;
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

  TFirstAnswer = class
    function Build: TAnswer; virtual;
  end;

  TNextAnswer = class(TFirstAnswer)
    function Build: TAnswer; override;
  end;

function NeverSet(const AText: string): TAnswer;
function SetOnOneWay(const AText: string): TAnswer;
function SetInBothBranches(const AText: string): TAnswer;
function BeginsWithDefault(const AText: string): TAnswer;
function HandsOver(const AText: string): TAnswer;
function LeavesWithValue(const AText: string): TAnswer;
function RaisesElsewhere(const AText: string): TAnswer;
function TextMessage(ASender: Pointer): TMessage;
function NoMessage(ASender: Pointer; ACode: Integer): TMessage;
function FindSize(const AText: string): TFound;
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

function TFirstAnswer.Build: TAnswer;
begin
  Result:= Default(TAnswer);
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
  Result.Kind:= akText;
  if Result.Found then
    Result.Count:= Length(AText);
end;

function SetInBothBranches(const AText: string): TAnswer;
begin
  Result.Kind:= akText;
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

function TNextAnswer.Build: TAnswer;
begin
  inherited;
  Result.Found:= True;
  Result.Kind:= akText;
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

function TextMessage(ASender: Pointer): TMessage;
begin
  Result.Kind:= akText;
  Result.Sender:= ASender;
end;

function NoMessage(ASender: Pointer; ACode: Integer): TMessage;
begin
  Result.Kind:= akNone;
  Result.Sender:= ASender;
  Result.Code:= ACode;
end;

function FindSize(const AText: string): TFound;
begin
  Result.Id:= 0;
  if AText = '' then Exit;
  Result.Id:= Length(AText);
  Result.Size:= Length(AText);
  Result.Color:= Length(AText);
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
  Inc(Result, TextMessage(nil).Code + NoMessage(nil, 1).Code + FindSize(AText).Size + FindSize(AText).Color);
  Inc(Result, MakeShared.Whole + MakeCleared.Size + CallsMethod.Width);
end;

end.
