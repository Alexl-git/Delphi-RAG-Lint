unit uStat;

{ stat-gated-destructive: a check that fails answers False. Only what runs then can destroy something. }

interface

procedure Clean(const AName: string);
procedure Rotate(const ACurrent, ABackup: string);
procedure Open(const AName: string; var AFile, ALog: TextFile);
procedure Force(const AName: string; AAll: Boolean);

implementation

uses
  System.SysUtils, System.IOUtils;

procedure Clean(const AName: string);
begin
  if FileExists(AName) then
    DeleteFile(AName); // OK stat-gated-destructive
  if (AName <> '') and TFile.Exists(AName) then
    TFile.Delete(AName); // OK stat-gated-destructive
end;

procedure Rotate(const ACurrent, ABackup: string);
begin
  if not FileExists(ABackup) then
    DeleteFile(ACurrent); // HIT stat-gated-destructive
end;

procedure Open(const AName: string; var AFile, ALog: TextFile);
begin
  if FileExists(AName) then
    Append(ALog)
  else
    Rewrite(AFile); // HIT stat-gated-destructive
end;

procedure Force(const AName: string; AAll: Boolean);
begin
  if AAll or FileExists(AName) = False then
    DeleteFile(AName); // HIT stat-gated-destructive
end;

end.