unit uFiles;

interface

uses
  System.Classes, System.SysUtils;

procedure Load(const AName: string; AList: TStrings);

implementation

procedure Load(const AName: string; AList: TStrings);
var
  S: TStream;
begin
  S := TFileStream.Create(AName, fmOpenRead); // HIT
  try
    AList.LoadFromStream(S);
  finally
    S.Free;
  end;
end;

procedure LoadBuffered(const AName: string; AList: TStrings);
begin
  var S := TBufferedFileStream.Create(AName, (fmOpenRead)); // HIT
  try
    AList.LoadFromStream(S);
  finally
    S.Free;
  end;
end;

procedure LoadLow(const AName: string);
var
  H: THandle;
begin
  H := FileOpen(AName, fmOpenRead); // HIT
  FileClose(H);
end;

procedure Shared(const AName: string; AList: TStrings);
var
  S: TStream;
begin
  S := TFileStream.Create(AName, fmOpenRead or fmShareDenyWrite);
  try
    AList.LoadFromStream(S);
  finally
    S.Free;
  end;
end;

procedure WithRights(const AName: string; AList: TStrings);
var
  S: TStream;
begin
  S := TFileStream.Create(AName, fmOpenRead, fmShareDenyNone);
  try
    AList.LoadFromStream(S);
  finally
    S.Free;
  end;
end;

procedure ForWriting(const AName: string; AList: TStrings);
var
  S: TStream;
begin
  S := TFileStream.Create(AName, fmOpenReadWrite);
  try
    AList.SaveToStream(S);
  finally
    S.Free;
  end;
end;

{ the file is new and belongs to this routine }
procedure WriteThenRead(const AName: string; AList: TStrings);
var
  S: TStream;
begin
  AList.SaveToFile(AName);
  S := TFileStream.Create(AName, fmOpenRead);
  try
    AList.LoadFromStream(S);
  finally
    S.Free;
  end;
end;

procedure CreateThenRead(const AName: string; AList: TStrings);
var
  S: TStream;
begin
  S := TFileStream.Create(AName, fmCreate);
  S.Free;
  S := TFileStream.Create(AName, fmOpenRead);
  try
    AList.LoadFromStream(S);
  finally
    S.Free;
  end;
end;

end.
