unit uAsked;

interface

type
  IDoc = interface
    ['{0C6B2B0E-7E0B-4F0D-9C43-1B5B5B0F1B21}']
    procedure Save;
    function Ready: Boolean;
  end;

function GetDoc(I: Integer; out ADoc: IDoc): HRESULT;
procedure Asked;
procedure AskedOr(AOther: Boolean);
procedure AskedInTry;
procedure AskedInTryWrong;
procedure AskedWithOr;
procedure AskedNot;
procedure AskedTwice(const ASource: IInterface; ADo: Boolean);
procedure AskedElse;
procedure AskedReset;
procedure RecordByName;

implementation

uses
  System.SysUtils, Winapi.Windows;

function GetDoc(I: Integer; out ADoc: IDoc): HRESULT;
begin
  if I > 3 then Exit(E_FAIL);
  ADoc:= nil;
  Result:= S_OK;
end;

procedure Asked;
var
  D : IDoc;
  Ok: Boolean;
begin
  Ok:= False;
  if ParamCount > 1 then D:= nil;
  Ok:= Succeeded(GetDoc(1, D));
  if Ok then D.Save; // OK not-assigned-interface
end;

procedure AskedOr(AOther: Boolean);
var
  D : IDoc;
  Ok: Boolean;
begin
  Ok:= False;
  try
    Ok:= AOther or Succeeded(GetDoc(1, D));
  except
    Ok:= False;
  end;
  if Ok then D.Save; // HIT not-assigned-interface
end;

procedure AskedInTry;
var
  D : IDoc;
  Ok: Boolean;
begin
  try
    Ok:= Succeeded(GetDoc(1, D));
  except
    Ok:= False;
  end;
  if Ok then
  try
    D.Save; // OK not-assigned-interface
  finally
    Writeln('done');
  end;
end;

procedure AskedInTryWrong;
var
  D : IDoc;
  Ok: Boolean;
begin
  try
    Ok:= Succeeded(GetDoc(1, D));
  except
    Ok:= True;
  end;
  if Ok then D.Save; // HIT not-assigned-interface
end;

procedure AskedTwice(const ASource: IInterface; ADo: Boolean);
var
  A, B: IDoc;
  Ok  : Boolean;
begin
  Ok:= ADo;
  if Ok then
    Ok:= Supports(ASource, IDoc, A) and Supports(ASource, IDoc, B);
  if Ok then Ok:= B.Ready and // OK not-assigned-interface
    A.Ready; // OK not-assigned-interface
end;

procedure AskedElse;
var
  D : IDoc;
  Ok: Boolean;
begin
  try
    Ok:= Succeeded(GetDoc(1, D));
  except
    Ok:= False;
  end;
  if Ok then Writeln('ready')
  else
    D.Save; // HIT not-assigned-interface
end;

procedure AskedReset;
var
  D : IDoc;
  Ok: Boolean;
begin
  try
    Ok:= Succeeded(GetDoc(1, D));
  except
    Ok:= False;
  end;
  if ParamCount > 0 then Ok:= True;
  if Ok then D.Save; // HIT not-assigned-interface
end;

procedure RecordByName;
var
  Info: ICONINFO;
begin
  Info.fIcon:= True; // OK not-assigned-interface
end;

procedure AskedWithOr;
var
  D : IDoc;
  Ok: Boolean;
begin
  try
    Ok:= Succeeded(GetDoc(1 or 2, D));
  except
    Ok:= False;
  end;
  if Ok then D.Save; // OK not-assigned-interface
end;

procedure AskedNot;
var
  D : IDoc;
  Ok: Boolean;
begin
  try
    Ok:= not Succeeded(GetDoc(1 or 2, D));
  except
    Ok:= False;
  end;
  if Ok then D.Save; // HIT not-assigned-interface
end;

end.
