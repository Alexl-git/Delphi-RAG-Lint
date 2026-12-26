unit uLocks;

interface

uses
  SysUtils, SyncObjs;

type
  TNote = procedure(const AText: string);
  TStore = class
  public
    FLeft: TCriticalSection;
    FRight: TCriticalSection;
    procedure Copy;
    procedure Back;
  end;

var
  GPlain, GNested, GQueued, GServed: TCriticalSection;
  GOrderA, GOrderB: TCriticalSection;
  GGate, GGatedA, GGatedB: TCriticalSection;
  GAloneA, GAloneB: TCriticalSection;
  GQuiet, GQuietList: TCriticalSection;
  GLoud, GLoudList: TCriticalSection;
  GGiven, GNobody: TCriticalSection;
  OnQuiet: TProc<string>;
  OnLoud: TNote;
  OnNobody: TNote;

threadvar
  GTlsA, GTlsB: TCriticalSection;

procedure Quiet(const AText: string);
procedure Loud(const AText: string);
procedure Nobody(const AText: string);
procedure Given(const ACall: TProc);
procedure WriteQuiet(const AText: string);
procedure WriteLoud(const AText: string);
procedure LoudListFirst;
procedure SetHandlers;

implementation

procedure Quiet(const AText: string);
begin
  GQuiet.Enter;
  try
    OnQuiet(AText); // RUNS Quiet
  finally
    GQuiet.Leave;
  end;
end;

procedure Loud(const AText: string);
begin
  GLoud.Enter;
  try
    OnLoud(AText); // RUNS Loud
  finally
    GLoud.Leave;
  end;
end;

procedure Nobody(const AText: string);
begin
  GNobody.Enter;
  try
    OnNobody(AText); // RUNS Nobody
  finally
    GNobody.Leave;
  end;
end;

procedure Given(const ACall: TProc);
begin
  GGiven.Enter;
  try
    ACall(); // RUNS Given
  finally
    GGiven.Leave;
  end;
end;

procedure WriteQuiet(const AText: string);
begin
  GQuietList.Enter;
  GQuietList.Leave;
end;

procedure WriteLoud(const AText: string);
begin
  GLoudList.Enter;
  GLoudList.Leave;
end;

procedure LoudListFirst;
begin
  GLoudList.Enter;
  GLoud.Enter;
  GLoud.Leave;
  GLoudList.Leave;
end;

procedure SetHandlers;
begin
  OnQuiet:= procedure(AText: string) begin WriteQuiet(AText); end;
  OnLoud:= WriteLoud;
end;

procedure TStore.Copy;
begin
  FLeft.Enter;
  FRight.Enter;
  FRight.Leave;
  FLeft.Leave;
end;

procedure TStore.Back;
begin
  FRight.Enter;
  FLeft.Enter;
  FLeft.Leave;
  FRight.Leave;
end;

end.