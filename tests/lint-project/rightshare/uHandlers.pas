unit uHandlers;

{ try-except-swallowed: a handler marked HIT tells nobody; the others hand the error on. }

interface

uses
  System.SysUtils;

procedure SendErrorNotification(pCode: Integer; const pText: string);
procedure ErrorExpected(const pWhat: string);
procedure SSLerr(pFunction, pReason: Integer);
procedure ErrorsFound;
function GetErrorText(pCode: Integer): string;
procedure ClearErrorList(pCode: Integer);
procedure Load(const pName: string);

procedure Notifies(const pName: string);
procedure Expects(const pName: string);
procedure CallsTheQueue(const pName: string);
procedure AsksOnly(const pName: string);
procedure Clears(const pName: string);
procedure NoArgument(const pName: string);
function CountsUp(const pName: string): Integer;
function Empties(const pName: string): Variant;
procedure CountsALocal(const pName: string);
function ByItsName(const pName: string): Integer;
procedure SameStatus(const pName: string);
procedure OtherStatus(const pName: string);
procedure NameTheThread;
procedure CleanUpAfterAnError(const pName: string);

implementation

uses
  System.Variants,
  Winapi.Windows;

var
  Codes: Integer;

procedure SendErrorNotification(pCode: Integer; const pText: string);
begin
  Codes := pCode + Length(pText);
end;

procedure ErrorExpected(const pWhat: string);
begin
  Codes := Length(pWhat);
end;

procedure SSLerr(pFunction, pReason: Integer);
begin
  Codes := pFunction + pReason;
end;

procedure ErrorsFound;
begin
  Inc(Codes);
end;

function GetErrorText(pCode: Integer): string;
begin
  Result := IntToStr(pCode);
end;

procedure ClearErrorList(pCode: Integer);
begin
  Codes := pCode;
end;

procedure Load(const pName: string);
begin
  Codes := StrToInt(pName);
end;

procedure Notifies(const pName: string);
begin
  try
    Load(pName);
  except
    SendErrorNotification(1, pName);
  end;
end;

procedure Expects(const pName: string);
begin
  try
    Load(pName);
  except
    ErrorExpected('a number');
  end;
end;

procedure CallsTheQueue(const pName: string);
begin
  try
    Load(pName);
  except
    SSLerr(1, 2);
    Exit;
  end;
end;

procedure AsksOnly(const pName: string);
begin
  try
    Load(pName);
  except // HIT try-except-swallowed
    GetErrorText(1);
  end;
end;

procedure Clears(const pName: string);
begin
  try
    Load(pName);
  except // HIT try-except-swallowed
    ClearErrorList(1);
  end;
end;

procedure NoArgument(const pName: string);
begin
  try
    Load(pName);
  except // HIT try-except-swallowed
    ErrorsFound;
  end;
end;

function CountsUp(const pName: string): Integer;
begin
  Result := 0;
  try
    Load(pName);
  except
    Inc(Result);
  end;
end;

function Empties(const pName: string): Variant;
begin
  Result := pName;
  try
    Load(pName);
  except
    VarClear(Result);
  end;
end;

procedure CountsALocal(const pName: string);
var
  Wrong: Integer;
begin
  Wrong := 0;
  try
    Load(pName);
  except // HIT try-except-swallowed
    Inc(Wrong);
  end;
end;

{ the older way to write Result }
function ByItsName(const pName: string): Integer;
begin
  try
    Load(pName);
    ByItsName := 1 + Codes;
  except
    ByItsName := 0;
  end;
end;

function DefaultByItsName(const pName: string): Integer;
begin
  try
    Result := StrToInt(pName);
  except
    DefaultByItsName := 0;
  end;
end;

procedure SetStatus(pRow: Integer; pDone: Boolean);
begin
  if pDone then Codes := pRow;
end;

procedure Paint(pCanvas: TObject; pColor: Integer);
begin
  if pCanvas = nil then Codes := pColor;
end;

{ the same status, written by the same call }
procedure SameStatus(const pName: string);
begin
  try
    Load(pName);
    SetStatus(1, True);
  except
    SetStatus(1, False);
  end;
end;

{ another row: who reads row 1 learns nothing; nil names no row }
procedure OtherStatus(const pName: string);
begin
  try
    Load(pName);
    SetStatus(1, True);
  except // HIT try-except-swallowed
    SetStatus(2, False);
  end;
  try
    Load(pName);
    Paint(nil, 1);
  except // HIT try-except-swallowed
    Paint(nil, 2);
  end;
end;

{ only the debugger listens; HIT+1 marks the line below, for a comment in an empty handler says that it is meant }
procedure NameTheThread;
var
  Info: NativeUInt;
begin
  Info := 0;
  try
    RaiseException($406D1388, 0, 1, @Info);
  except
  end;
  try
    Load('1');
    RaiseException($406D1388, 0, 1, @Info); // HIT+1 try-except-swallowed
  except
  end;
end;

{ the error is passed on, one of the clean-up must not replace it; a clean-up after work is still told as a hint }
procedure CleanUpAfterAnError(const pName: string);
var
  Stream: TObject;
begin
  Stream := TObject.Create;
  try
    Load(pName);
  except
    try
      Stream.Free;
    except
      ;
    end;
    raise;
  end;
  try
    Stream.Free; // HIT+1 try-except-swallowed
  except
  end;
end;

end.