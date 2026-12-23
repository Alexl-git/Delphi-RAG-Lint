unit uSinkCreate;

{ 2.4 FPFIX24-5 P1 fixture. A taint sink named Create must resolve to the catalogued API type. A line tagged
  `// CLEAN rule` carries no finding of that rule; a line tagged `// FIRES rule` carries exactly one.
  CLEAN: Exception.Create, a project record / class constructor and string.Create fed a tainted value.
  FIRES (positive controls): TRegEx.Create / THTTPClient.Get / TFileStream.Create fed Edit1.Text. }

interface

procedure RaiseFromEdit;
procedure RegexClean;
procedure RegexTp;
procedure SsrfClean;
procedure SsrfTp;
procedure PathClean;
procedure PathTp;
procedure ExcFlowClean;
procedure ExcFlowTp;

implementation

uses
  System.SysUtils, System.Classes, System.RegularExpressions, System.Net.HttpClient, Vcl.StdCtrls;

type
  EMine = class(Exception);

  TOnoffRecord = class
  public
    constructor Create(const pText: string);
  end;

var
  Edit1: TEdit;

constructor TOnoffRecord.Create(const pText: string);
begin
  inherited Create;
end;

procedure RaiseFromEdit;
begin
  raise Exception.Create(Edit1.Text); // CLEAN taint-ssrf
end;

procedure RegexClean;
var
  R: TOnoffRecord;
begin
  R:= TOnoffRecord.Create(Edit1.Text); // CLEAN taint-regex-injection
  R.Free;
end;

procedure RegexTp;
var
  R: TRegEx;
begin
  R:= TRegEx.Create(Edit1.Text); // FIRES taint-regex-injection
  if R.IsMatch('x') then Exit;
end;

procedure SsrfClean;
var
  R: TOnoffRecord;
begin
  R:= TOnoffRecord.Create(Edit1.Text); // CLEAN taint-ssrf
  R.Free;
  try
    raise Exception.Create(Edit1.Text); // CLEAN taint-ssrf
  except
    on E: Exception do Abort;
  end;
end;

procedure SsrfTp;
var
  C: THTTPClient;
begin
  C:= THTTPClient.Create;
  try
    C.Get(Edit1.Text); // FIRES taint-ssrf
  finally
    C.Free;
  end;
end;

procedure PathClean;
var
  R: TOnoffRecord;
begin
  R:= TOnoffRecord.Create(Edit1.Text); // CLEAN taint-path-traversal
  R.Free;
  try
    raise Exception.Create(Edit1.Text); // CLEAN taint-path-traversal
  except
    on E: Exception do Abort;
  end;
end;

procedure PathTp;
var
  S: TFileStream;
begin
  S:= TFileStream.Create(Edit1.Text, fmOpenRead); // FIRES taint-path-traversal
  S.Free;
end;

procedure ExcFlowClean;
begin
  try
    RaiseFromEdit;
  except
    on E: Exception do
      raise EMine.Create(E.Message); // CLEAN taint-ssrf
  end;
end;

procedure ExcFlowTp;
var
  C: THTTPClient;
begin
  C:= THTTPClient.Create;
  try
    try
      RaiseFromEdit;
    except
      on E: Exception do
        C.Get(E.Message); // FIRES taint-ssrf
    end;
  finally
    C.Free;
  end;
end;

end.
