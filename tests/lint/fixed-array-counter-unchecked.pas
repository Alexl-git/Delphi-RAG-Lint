unit fixed_array_counter_unchecked;

{ The five real overruns judged TRUE in the 2.4 index-rule sample (customer code, reduced and renamed).
  Every line marked // HIT reads or writes a FIXED-SIZE array through a step counter or a copy of a count,
  and no path tests that index against the array's capacity first. Lines without a marker must stay silent
  for fixed-array-counter-unchecked (for counters, guarded appends). }

interface

uses
  System.Classes, System.SysUtils;

const
  MAXREADINGS = 500;

type
  TReadingSample = record
    SampleSize: Integer;
    Readings: array [1 .. 25] of Double;
    Filled: Boolean;
  end;

  TGageReader = class
  private
    FChannels: array [0 .. 100] of Integer;
    FLines: TStrings;
    FDeadline: TDateTime;
  public
    procedure ReadPortA;
    procedure ReadPortB;
  end;

  TInspection = class
  private
    FData: array [0 .. MAXREADINGS] of Double;
    FSamples: array [1 .. 1000] of TReadingSample;
    FSampleCount: Integer;
  public
    procedure AddSample;
    procedure Pool(pFirst, pLast: Integer);
    function LastFilled: Integer;
  end;

implementation

{ TP1: one channel number per port line, appended with no Count <= High(FChannels) test. }
procedure TGageReader.ReadPortA;
var
  Count, PNum: Integer;
begin
  Count:= 0;
  while FLines.Count > 0 do
  begin
    PNum:= StrToIntDef(FLines[0], 0);
    FLines.Delete(0);
    FChannels[Count]:= PNum; // HIT TP1
    Inc(Count);
  end;
end;

{ TP2: the same append in the second port reader, driven by a timer loop. }
procedure TGageReader.ReadPortB;
var
  Count, PNum: Integer;
  Got: Boolean;
begin
  Got:= False;
  repeat
    Count:= 0;
    while FLines.Count > 0 do
    begin
      PNum:= StrToIntDef(FLines[0], 0);
      FLines.Delete(0);
      FChannels[Count]:= PNum; // HIT TP2
      Inc(Count);
      Got:= True;
    end;
  until Got or (Now > FDeadline);
end;

{ A capacity-checked append: silent. FSampleCount is the count TP5 copies. }
procedure TInspection.AddSample;
begin
  if FSampleCount < High(FSamples) then
  begin
    Inc(FSampleCount);
    FSamples[FSampleCount].Filled:= False;
  end;
end;

{ TP3, TP4: K sums SampleSize over samples; FData holds MAXREADINGS + 1 values. }
procedure TInspection.Pool(pFirst, pLast: Integer);
var
  I, J, K: Integer;
begin
  K:= 0;
  for I:= pFirst to pLast - 1 do
    for J:= 1 to FSamples[I].SampleSize do
    begin
      FData[K]:= FSamples[I].Readings[J]; // HIT TP3
      Inc(K);
      FData[K]:= 0; // HIT TP4
    end;
end;

{ TP5: a copy of the count into a 1-based array with no FSampleCount > 0 test (Samples[0] when empty). }
function TInspection.LastFilled: Integer;
var
  I: Integer;
begin
  I:= FSampleCount;
  if not FSamples[I].Filled then // HIT TP5
    Dec(I);
  Result:= I;
end;

end.
