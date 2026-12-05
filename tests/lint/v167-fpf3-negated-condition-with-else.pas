unit V167FpF3Negated;

{ FP-F3 (1.67): negated-condition-with-else stays silent on the link of an else-if chain (the else is the success path
  of a guard chain, MEASURE-ON 8 NOISE) and on the VCL Assign / AssignTo idiom `if not (X is T) then inherited ..`
  (21 NOISE). A plain standalone if-not-else still reports. }

interface

uses
  System.Classes;

type
  TFoo = class(TPersistent)
  public
    procedure Assign(Source: TPersistent); override;
  protected
    procedure AssignTo(Dest: TPersistent); override;
  end;

implementation

procedure TFoo.Assign(Source: TPersistent);
begin
  if not (Source is TFoo) then
    inherited Assign(Source)
  else
    CopyFrom(TFoo(Source));
end;

procedure TFoo.AssignTo(Dest: TPersistent);
begin
  if not (Dest is TFoo) then
  begin
    inherited AssignTo(Dest);
  end
  else
  begin
    CopyTo(TFoo(Dest));
  end;
end;

function Check(A, B, C: Boolean): string;
begin
  if A then
    Result := 'a'
  else if not B then
    Result := 'no b'
  else
    Result := '';
  if not A then
    Result := 'no a'
  else if not B then
    Result := 'no b'
  else if C then
    Result := 'c'
  else
    Result := '';
  if not FileExists(Result) then
    Result := 'missing'
  else
    Result := 'ok';
  {$IFDEF BIG_ENDIAN}
  if A then
  {$ELSE}
  if not A then
  {$ENDIF}
    Result := 'swap'
  else
    Result := 'keep';
  {$IFNDEF MSWINDOWS}
  if B then
  {$ELSE}
    if not B then
  {$ENDIF}
  begin
    Result := 'posix';
  end
  else
    Result := 'win';
end;

end.
