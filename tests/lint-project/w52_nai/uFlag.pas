unit uFlag;

interface

type
  IDoc = interface
    ['{0C6B2B0E-7E0B-4F0D-9C43-1B5B5B0F1B11}']
    procedure Save;
  end;

function OpenDoc(I: Integer): IDoc;
function Ask(I: Integer; out ADoc: IDoc): Boolean;
procedure Flagged;
procedure FlaggedInside;
procedure FlaggedElse;
procedure FlaggedSome;
procedure FlagReset;
procedure FlagNotSet;
procedure StoreBehindTest(ADo: Boolean);
procedure AfterLoop(N: Integer);
procedure Both(ADo: Boolean);
procedure Changed(ADo: Boolean);
procedure WrongArm(ADo: Boolean);

implementation

uses
  System.SysUtils;

function OpenDoc(I: Integer): IDoc;
begin
  if I > 3 then raise Exception.Create('no document');
  Result:= nil;
end;

function Ask(I: Integer; out ADoc: IDoc): Boolean;
begin
  ADoc:= OpenDoc(I);
  Result:= Assigned(ADoc);
end;

procedure Flagged;
var
  D: IDoc;
  Bad: Boolean;
begin
  Bad:= False;
  try
    D:= OpenDoc(1);
    Bad:= not Assigned(D);
  except
    Bad:= True;
  end;
  if Bad then Exit;
  D.Save; // OK not-assigned-interface
end;

procedure FlaggedSome;
var
  D: IDoc;
  Bad: Boolean;
begin
  Bad:= False;
  try
    D:= OpenDoc(1);
  except
    on E: EConvertError do Bad:= True;
    on E: Exception do Writeln(E.Message);
  end;
  if Bad then Exit;
  D.Save; // HIT not-assigned-interface
end;

procedure FlagReset;
var
  D: IDoc;
  Bad: Boolean;
begin
  try
    D:= OpenDoc(1);
    Bad:= False;
  except
    Bad:= True;
  end;
  if Bad then Writeln('failed');
  Bad:= False;
  if Bad then Exit;
  D.Save; // HIT not-assigned-interface
end;

procedure FlagNotSet;
var
  D: IDoc;
  Bad: Boolean;
begin
  Bad:= False;
  try
    D:= OpenDoc(1);
  except
    Writeln('failed');
  end;
  if Bad then Exit;
  D.Save; // HIT not-assigned-interface
end;

procedure StoreBehindTest(ADo: Boolean);
var
  D: IDoc;
  Bad: Boolean;
begin
  Bad:= False;
  try
    if ADo then D:= OpenDoc(1);
  except
    Bad:= True;
  end;
  if Bad then Exit;
  D.Save; // HIT not-assigned-interface
end;

procedure AfterLoop(N: Integer);
var
  D: IDoc;
  I: Integer;
  Bad: Boolean;
begin
  for I:= 1 to N do
  begin
    Bad:= False;
    try
      D:= OpenDoc(I);
    except
      Bad:= True;
    end;
    if Bad then Continue;
    D.Save; // OK not-assigned-interface
  end;
  D.Save; // HIT not-assigned-interface
end;

procedure Both(ADo: Boolean);
var
  A, B: IDoc;
  Ok: Boolean;
begin
  Ok:= ADo;
  if Ok then
    Ok:= Ask(1, A) and Ask(2, B);
  if Ok then
  begin
    A.Save; // OK not-assigned-interface
    B.Save; // OK not-assigned-interface
  end;
end;

procedure Changed(ADo: Boolean);
var
  A, B: IDoc;
  Ok: Boolean;
begin
  Ok:= ADo;
  if Ok then
    Ok:= Ask(1, A) and Ask(2, B);
  if ADo then Ok:= True;
  if Ok then
    B.Save; // HIT not-assigned-interface
end;

procedure WrongArm(ADo: Boolean);
var
  A, B: IDoc;
  Ok: Boolean;
begin
  Ok:= ADo;
  if Ok then
    Ok:= Ask(1, A) and Ask(2, B);
  if Ok then Writeln('both')
  else
    B.Save; // HIT not-assigned-interface
end;

procedure FlaggedInside;
var
  D: IDoc;
  Bad: Boolean;
begin
  Bad:= False;
  try
    D:= OpenDoc(1);
  except
    Bad:= True;
  end;
  if not Bad then
  begin
    Writeln('ready');
    D.Save; // OK not-assigned-interface
  end;
end;

procedure FlaggedElse;
var
  D: IDoc;
  Bad: Boolean;
begin
  Bad:= False;
  try
    D:= OpenDoc(1);
  except
    Bad:= True;
  end;
  if not Bad then Writeln('ready')
  else
    D.Save; // HIT not-assigned-interface
end;

end.