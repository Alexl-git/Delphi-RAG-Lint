unit uNarrowPointer;

{ win64-pointer-cast and nativeint-truncation: a branch only a 32-bit compiler builds holds no Win64 mistake (PREC28-B). }

interface

function HashOf(const AValue: Pointer): Integer;
function SameHash(const AValue: Pointer): Integer;
function OldHash(const AValue: Pointer): Integer;
function WideHash(const AValue: Pointer): Integer;
function NextStep(const ACount: NativeInt): Integer;
function LastStep(const ACount: NativeInt): Integer;

implementation

function HashOf(const AValue: Pointer): Integer;
begin
  {$IFDEF CPU32}
  Result := Integer(AValue);
  {$ELSE}
  Result := 0;
  {$ENDIF}
end;

function SameHash(const AValue: Pointer): Integer;
begin
  {$IFDEF CPU64}
  Result := 0;
  {$ELSE}
  Result := Integer(AValue);
  {$ENDIF}
end;

function OldHash(const AValue: Pointer): Integer;
begin
  Result := Integer(AValue); // HIT
end;

function WideHash(const AValue: Pointer): Integer;
begin
  {$IFNDEF CPU64}
  Result := 1;
  {$ENDIF}
  Result := Result + Integer(AValue); // HIT
end;

function NextStep(const ACount: NativeInt): Integer;
begin
  {$IFDEF CPU64}
  Result := 0;
  {$ELSE}
  Result := Integer(ACount);
  {$ENDIF}
end;

function LastStep(const ACount: NativeInt): Integer;
begin
  Result := Integer(ACount);
end;

end.