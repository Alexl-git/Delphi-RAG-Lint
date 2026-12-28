unit uLoops;

interface

uses
  uGate;

type
  TWorker = class
  private
    FGate: array[0..1] of TGate; // OK referenced-never-set
    FNames: array[0..3] of string; // OK referenced-never-set
    FHint: TObject; // HIT referenced-never-set
    FLimit: Integer; // HIT referenced-never-set
  public
    constructor Create;
    function Work(const AStep: Integer): string;
  end;

procedure Swap(const ACount: Integer; AData: PByte);
procedure Shrink(const AText: string);
procedure Listen;
procedure Serve;

implementation

uses
  Winapi.Windows, System.SysUtils;

constructor TWorker.Create;

  procedure FillNames;
  begin
    FNames[0] := 'first';
  end;

begin
  inherited Create;
  FillNames;
end;

function TWorker.Work(const AStep: Integer): string;
begin
  FGate[AStep mod 2].Enter;
  if FHint = nil then
    Exit('');
  Result := FNames[AStep mod 4];
  if FGate[0].Next > FLimit then
    Result := '';
end;

procedure Swap(const ACount: Integer; AData: PByte);
var
  C: AnsiChar;
  Kind: Word;
begin
  for C := Low(AnsiChar) to High(AnsiChar) do // OK for-bound-modified-in-body
  begin
    Kind := 0;
    GetStringTypeExA(LOCALE_USER_DEFAULT, CT_CTYPE1, @C, SizeOf(AnsiChar), Kind);
  end;
  for var I := 0 to ACount - 1 do // OK for-bound-modified-in-body
  begin
    asm
      nop
    end;
  end;
end;

procedure Shrink(const AText: string);
var
  Size: Integer;
begin
  Size := Length(AText);
  for var I := 1 to Size do // HIT for-bound-modified-in-body
    if AText[I] = ' ' then
      Dec(Size);
end;

procedure Step;
begin
  Sleep(1);
end;

procedure Listen;
begin
  try
    while True do // OK infinite-loop-no-exit
      Step;
  except
    on E: EAbort do
      Exit;
  end;
end;

procedure Serve;
begin
  while True do // HIT infinite-loop-no-exit
    Step;
end;

end.
