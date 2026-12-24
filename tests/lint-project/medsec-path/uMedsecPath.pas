unit uMedsecPath;

{ A file name taken from an archive entry or an upload is used as a path. A line marked HIT must carry a
  taint-path-traversal finding; every other line must not. }

interface

uses
  System.SysUtils, System.Classes, System.IOUtils, System.Zip, Web.HTTPApp;

type
  TUnpack = class
  public
    procedure ExtractEach(const AZip: TZipFile; const ADest: string);
    procedure ReadEach(const AZip: TZipFile; const ADest: string);
    procedure SaveUpload(const APart: TAbstractWebRequestFile; const ADest: string);
    procedure SaveUploadVar(const APart: TAbstractWebRequestFile; const ADest: string);
    procedure ExtractFlat(const AZip: TZipFile; const ADest: string);
    procedure ExtractChecked(const AZip: TZipFile; const ADest: string);
    procedure ReadDotDot(const AZip: TZipFile; const ADest: string);
    procedure SaveUploadName(const APart: TAbstractWebRequestFile; const ADest: string);
    procedure SaveUploadSafe(const APart: TAbstractWebRequestFile; const ADest: string);
    procedure SaveUploadInside(const APart: TAbstractWebRequestFile; const ADest: string);
    procedure SaveUploadOther(const APart: TAbstractWebRequestFile; const ADest, AMode: string);
    procedure SaveUploadContent(const APart: TAbstractWebRequestFile; const ADest, AHead: string);
    procedure ExtractKnown(const AZip: TZipFile; const ADest: string);
  end;

implementation

function SafeTarget(const ADest, AName: string): string;
begin
  Result := TPath.GetFullPath(TPath.Combine(ADest, AName));
  if not Result.StartsWith(IncludeTrailingPathDelimiter(ADest)) then
    raise EInOutError.Create('outside the target folder');
end;

function IsInsideFolder(const ADest, AName: string): Boolean;
begin
  Result := AName <> ADest;
end;

procedure TUnpack.ExtractEach(const AZip: TZipFile; const ADest: string);
var
  LName: string;
begin
  for LName in AZip.FileNames do
    AZip.Extract(LName, ADest); // HIT
end;

procedure TUnpack.ReadEach(const AZip: TZipFile; const ADest: string);
var
  I: Integer;
  LData: TBytes;
  LTarget: string;
begin
  for I := 0 to AZip.FileCount - 1 do
  begin
    AZip.Read(AZip.FileName[I], LData);
    LTarget := TPath.Combine(ADest, AZip.FileName[I]);
    TFile.WriteAllBytes(LTarget, LData); // HIT
  end;
end;

procedure TUnpack.SaveUpload(const APart: TAbstractWebRequestFile; const ADest: string);
var
  LStream: TMemoryStream;
begin
  LStream := TMemoryStream.Create;
  LStream.SaveToFile(ADest + APart.FileName); // HIT
end;

procedure TUnpack.SaveUploadVar(const APart: TAbstractWebRequestFile; const ADest: string);
var
  LName: string;
  LFile: TFileStream;
begin
  LName := APart.FileName;
  LFile := TFileStream.Create(IncludeTrailingPathDelimiter(ADest) + LName, fmCreate); // HIT
end;

procedure TUnpack.ExtractFlat(const AZip: TZipFile; const ADest: string);
var
  LName: string;
begin
  for LName in AZip.FileNames do
    AZip.Extract(LName, ADest, False);
end;

procedure TUnpack.ExtractChecked(const AZip: TZipFile; const ADest: string);
var
  LName: string;
  LFull: string;
begin
  for LName in AZip.FileNames do
  begin
    LFull := TPath.GetFullPath(TPath.Combine(ADest, LName));
    if not LFull.StartsWith(ADest) then
      Continue;
    AZip.Extract(LName, ADest);
  end;
end;

procedure TUnpack.ReadDotDot(const AZip: TZipFile; const ADest: string);
var
  I: Integer;
  LName: string;
  LData: TBytes;
begin
  for I := 0 to AZip.FileCount - 1 do
  begin
    LName := AZip.FileName[I];
    if LName.Contains('..') or TPath.IsPathRooted(LName) then
      Continue;
    TFile.WriteAllBytes(TPath.Combine(ADest, LName), LData);
  end;
end;

procedure TUnpack.SaveUploadName(const APart: TAbstractWebRequestFile; const ADest: string);
var
  LStream: TMemoryStream;
begin
  LStream := TMemoryStream.Create;
  LStream.SaveToFile(TPath.Combine(ADest, ExtractFileName(APart.FileName)));
end;

procedure TUnpack.SaveUploadSafe(const APart: TAbstractWebRequestFile; const ADest: string);
var
  LStream: TMemoryStream;
begin
  LStream := TMemoryStream.Create;
  LStream.SaveToFile(SafeTarget(ADest, APart.FileName));
end;

procedure TUnpack.SaveUploadInside(const APart: TAbstractWebRequestFile; const ADest: string);
var
  LStream: TMemoryStream;
  LTarget: string;
begin
  LStream := TMemoryStream.Create;
  LTarget := TPath.Combine(ADest, APart.FileName);
  if IsInsideFolder(ADest, LTarget) then
    LStream.SaveToFile(LTarget);
end;

procedure TUnpack.SaveUploadOther(const APart: TAbstractWebRequestFile; const ADest, AMode: string);
var
  LStream: TMemoryStream;
  LName: string;
begin
  LStream := TMemoryStream.Create;
  LName := APart.FileName;
  if AMode.StartsWith(ClassName) or LName.StartsWith('tmp') then
    Exit;
  LStream.SaveToFile(ADest + LName); // HIT
end;

procedure TUnpack.SaveUploadContent(const APart: TAbstractWebRequestFile; const ADest, AHead: string);
var
  LText: string;
begin
  LText := AHead;
  if not LText.StartsWith(ClassName) then
    Exit;
  TFile.WriteAllText(ADest + APart.FileName, LText); // HIT
end;

{ v260: the tested value stands inside the call that resolves the `..` parts. }
procedure WriteResolved(const AZip: TZipFile; const ADest: string; const AData: TBytes);
var
  LTarget: string;
begin
  LTarget := TPath.Combine(ADest, AZip.FileName[0]);
  if not StartsText(IncludeTrailingPathDelimiter(ADest), ExpandFileName(LTarget)) then
    Exit;
  TFile.WriteAllBytes(LTarget, AData);
end;

procedure WriteResolvedMethod(const AZip: TZipFile; const ADest: string; const AData: TBytes);
var
  LTarget: string;
begin
  LTarget := TPath.Combine(ADest, AZip.FileName[0]);
  if TPath.GetFullPath(LTarget).StartsWith(IncludeTrailingPathDelimiter(ADest)) then
    TFile.WriteAllBytes(LTarget, AData);
end;

{ controls: a test of another value, and a test of the bare file name, prove nothing about the target }
procedure WriteOtherTested(const AZip: TZipFile; const ADest, AOther: string; const AData: TBytes);
var
  LTarget: string;
begin
  LTarget := TPath.Combine(ADest, AZip.FileName[0]);
  if not StartsText(IncludeTrailingPathDelimiter(ADest), ExpandFileName(AOther)) then
    Exit;
  TFile.WriteAllBytes(LTarget, AData); // HIT
end;

procedure WriteNameTested(const AZip: TZipFile; const ADest, AHead: string; const AData: TBytes);
var
  LTarget: string;
begin
  LTarget := TPath.Combine(ADest, AZip.FileName[0]);
  if not StartsText(AHead, ExtractFileName(LTarget)) then
    Exit;
  TFile.WriteAllBytes(LTarget, AData); // HIT
end;

procedure TUnpack.ExtractKnown(const AZip: TZipFile; const ADest: string);
begin
  AZip.Extract('settings.xml', ADest);
end;

end.
