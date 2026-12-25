unit UClaimBool;

interface

type
  TClaimState = class
  private
    FReady: Boolean;
  public
    function IsBig(pValue: Integer): Boolean;
    function IsSmall(pValue: Integer): Boolean;
    function InRange(pValue: Integer): Boolean;
    property Ready: Boolean read FReady write FReady;
  end;

procedure Conditions(pA, pB, pC: Boolean; pX, pY, pZ: Integer);
procedure ObjectInTry(const pText: string);

implementation

uses
  System.Classes;

var
  GSink: Integer = 0;

procedure Keep(pValue: Integer);
begin
  GSink := GSink + pValue;
end;

function TClaimState.IsBig(pValue: Integer): Boolean;
begin
  if pValue > 10 then // HIT boolean-can-be-shorter boolean-result-returned-directly
    Result := True
  else
    Result := False;
end;

function TClaimState.IsSmall(pValue: Integer): Boolean;
begin
  if pValue < 10 then begin Result := True; end // HIT boolean-can-be-shorter boolean-result-returned-directly
  else
    Result := False;
end;

function TClaimState.InRange(pValue: Integer): Boolean;
begin
  if pValue > 5 then // HIT boolean-can-be-shorter boolean-assign-if
    FReady := False
  else
    FReady := True;
  Result := (pValue > 1) and FReady; // OK boolean-can-be-shorter
end;

procedure Conditions(pA, pB, pC: Boolean; pX, pY, pZ: Integer);
var
  Flag: Boolean;
begin
  if pA = True then // HIT compared-with-true boolean-comparison-true
    Keep(1);
  if pA = False then // HIT compared-with-true boolean-comparison-true
    Keep(2);
  if pB <> True then // HIT compared-with-true boolean-comparison-true
    Keep(3);
  while True = pC do // HIT compared-with-true boolean-comparison-true
    Break;
  if not pA then // OK compared-with-true
    Keep(4);

  if pA then // HIT boolean-can-be-shorter boolean-assign-if
    Flag := True
  else
    Flag := False;
  Keep(Ord(Flag));

  if pA and pB or pC then // SILENT mixed-precedence boolean-comparison-precedence
    Keep(5);
  if pA or pB and pC then // SILENT mixed-precedence boolean-comparison-precedence
    Keep(6);
  Keep(pX + pY shl pZ); // SILENT mixed-precedence boolean-comparison-precedence
  if not pX in [1, 2] then // HIT mixed-precedence not-in-precedence
    Keep(7);
  Flag := pA and pB = pC; // SILENT mixed-precedence boolean-comparison-precedence
  Keep(Ord(Flag));
  if (pA and pB) or pC then // OK mixed-precedence
    Keep(8);

  if ((pX > 1)) then // HIT needless-brackets redundant-parentheses
    Keep(9);
  Keep((pX)); // HIT needless-brackets redundant-parentheses
  Flag := (pA); // HIT needless-brackets redundant-parentheses
  if (pX > 1) then // SILENT needless-brackets redundant-parentheses
    Keep(Ord(Flag));
  Keep((pX + pY) * pZ); // OK needless-brackets
end;

procedure ObjectInTry(const pText: string);
var
  List: TStringList;
  Second: TStringList;
begin
  try
    List := TStringList.Create; // HIT created-inside-try create-inside-try
    List.Add(pText);
  finally
    List.Free;
  end;
  try
    Keep(1);
    List := TStringList.Create; // SILENT created-inside-try create-inside-try
    List.Add(pText);
  finally
    List.Free;
  end;
  List := TStringList.Create; // OK created-inside-try
  try
    Second := TStringList.Create; // OK created-inside-try
    try
      Second.Assign(List);
    finally
      Second.Free;
    end;
  finally
    List.Free;
  end;
  try
    Second := TStringList.Create; // HIT created-inside-try create-inside-try
    Second.Add(pText);
    Keep(Second.Count);
  finally
    Second.Destroy;
  end;
end;

end.
