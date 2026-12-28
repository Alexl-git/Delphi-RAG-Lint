unit DLB.SelfCheck;

/// <summary>Whether DLBattery.exe was built from the sources beside it, so tests\battery.bat compiles only when something changed.</summary>
/// <remarks>By content, not by file time: a source that was copied back keeps its old time. build_dlbattery.bat writes the stamp after a good build. Stateless.</remarks>

interface

type
  /// <summary>The stamp of a build.</summary>
  TDLBSelfCheck = class
  public
    /// <summary>The sources of the driver: every unit its .dpr names with a path, the .dpr and the build script.</summary>
    /// <param name="pBatteryDir">Folder of DLBattery.dpr.</param>
    /// <returns>Absolute paths, sorted.</returns>
    /// <exception cref="EFOpenError">There is no DLBattery.dpr.</exception>
    class function Sources(const pBatteryDir: string): TArray<string>; static;
    /// <summary>Whether the exe belongs to the sources.</summary>
    /// <param name="pBatteryDir">Folder of DLBattery.dpr.</param>
    /// <returns>False without an exe or a stamp, after a change, and when a source is missing.</returns>
    class function IsCurrent(const pBatteryDir: string): Boolean; static;
    /// <summary>Writes the stamp of the exe that was built now.</summary>
    /// <param name="pBatteryDir">Folder of DLBattery.dpr.</param>
    /// <param name="pStarted">A file written just before the compiler started.</param>
    /// <returns>False when a source is not older than pStarted: the compiler may have read it before that change, so there is no stamp and the next call builds again.</returns>
    class function Stamp(const pBatteryDir, pStarted: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions;

const
  EXE_REL = 'Win64\Debug\DLBattery.exe';
  STAMP_REL = 'Win64\Debug\DLBattery.sources';
  DPR = 'DLBattery.dpr';
  BUILD_BAT = 'build_dlbattery.bat';

class function TDLBSelfCheck.Sources(const pBatteryDir: string): TArray<string>;
begin
  var List: TStringList:= TStringList.Create(dupIgnore, True, False);
  try
    List.Add(TPath.Combine(pBatteryDir, DPR));
    List.Add(TPath.Combine(pBatteryDir, BUILD_BAT));
    for var M: TMatch in TRegEx.Matches(TFile.ReadAllText(TPath.Combine(pBatteryDir, DPR)), '\bin\s+''([^'']+\.pas)''') do
      List.Add(TPath.GetFullPath(TPath.Combine(pBatteryDir, M.Groups[1].Value)));
    Result:= List.ToStringArray;
  finally
    List.Free;
  end;
end;

{ One line per source: its content, and its name. }
function Content(const pBatteryDir: string): string;
begin
  Result:= '';
  for var F: string in TDLBSelfCheck.Sources(pBatteryDir) do
    if TFile.Exists(F) then Result:= Result + THashSHA2.GetHashStringFromFile(F) + #9 + F.ToLower + #13#10
    else Exit('missing ' + F);
end;

class function TDLBSelfCheck.IsCurrent(const pBatteryDir: string): Boolean;
begin
  var StampFile: string:= TPath.Combine(pBatteryDir, STAMP_REL);
  Result:= TFile.Exists(TPath.Combine(pBatteryDir, EXE_REL)) and TFile.Exists(StampFile) and (TFile.ReadAllText(StampFile, TEncoding.UTF8) = Content(pBatteryDir));
end;

class function TDLBSelfCheck.Stamp(const pBatteryDir, pStarted: string): Boolean;
begin
  var StampFile: string:= TPath.Combine(pBatteryDir, STAMP_REL);
  var Began: TDateTime:= TFile.GetLastWriteTimeUtc(pStarted);
  for var F: string in Sources(pBatteryDir) do
    if not TFile.Exists(F) or (TFile.GetLastWriteTimeUtc(F) >= Began) then
    begin
      if TFile.Exists(StampFile) then TFile.Delete(StampFile);
      Exit(False);
    end;
  TFile.WriteAllBytes(StampFile, TEncoding.UTF8.GetBytes(Content(pBatteryDir)));
  Result:= True;
end;

end.
