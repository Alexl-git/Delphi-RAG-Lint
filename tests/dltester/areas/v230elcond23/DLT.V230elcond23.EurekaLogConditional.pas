unit DLT.V230elcond23.EurekaLogConditional;

/// <summary>EurekaLog is optional in every DL application (lane v230 ELCOND23): its units are used only under
/// <c>{$IFDEF DL_EUREKALOG}</c>, and a .dproj defines EUREKALOG / DL_EUREKALOG only when the msbuild property
/// <c>DL_EUREKALOG</c> is <c>1</c>, so a plain msbuild build compiles on a machine without EurekaLog.</summary>
/// <remarks>Static, white-box: reads every .dpr, .pas and .dproj under src\ (no build, no launch). Positive control:
/// dl-console and drag-lint-view must be found USING EurekaLog, so a scan that matches nothing cannot pass. The switch
/// is set by build\build_dl_console.bat and build\build_view_host.bat (auto: on when ecc32 is installed); the build
/// matrix (on / off) is the lane's NOTES.md.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Every EurekaLog unit in a uses clause is guarded, and every EurekaLog define is behind the switch.</summary>
  [TestFixture]
  [Category('v230elcond23')]
  TDLTV230Elcond23Test = class
  public
    /// <summary>No .dpr or .pas under src\ names a EurekaLog unit outside a <c>{$IFDEF DL_EUREKALOG}</c> region;
    /// dl-console.dpr and drag-lint-view.dpr do name them (positive control).</summary>
    [Test] procedure EurekaLogUnits_OnlyUnderDlEurekaLog;
    /// <summary>A .dproj PropertyGroup whose DCC_Define names EUREKALOG or DL_EUREKALOG has a Condition on
    /// <c>$(DL_EUREKALOG)</c>; dl-console.dproj and drag-lint-view.dproj have such a group (positive control).
    /// drag-lint.dproj has the switch <c>$(DL_ENGINE_EL)</c> instead, not <c>$(DL_EUREKALOG)</c>, and its group excludes Release.</summary>
    [Test] procedure EurekaLogDefines_OnlyBehindSwitch;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths;

const
  SWITCH = 'DL_EUREKALOG';
  { the engine has a switch of its own: the packer sets DL_EUREKALOG for the viewer and the console, never for the engine }
  ENGINE_SWITCH = 'DL_ENGINE_EL';
  { msbuild takes the switch from the environment too; a Release exe is not post-processed and would not start }
  NOT_RELEASE = '''$(Config)''!=''Release''';
  ENGINE_DPROJ = 'drag-lint.dproj';
  { the EurekaLog 7 units a DL program or unit may name; matched as a whole uses-clause entry }
  EL_UNITS: array[0..17] of string = ('EMemLeaks', 'EResLeaks', 'EDebugExports', 'EDebugJCL', 'EFixSafeCallException',
    'EMapWin32', 'EAppVCL', 'EAppNonVisual', 'EDialogWinAPIEurekaLogDetailed', 'EDialogWinAPIMSClassic',
    'ExceptionLog7', 'ETypes', 'EException', 'EModules', 'EEvents', 'EBase', 'ELogBuilder', 'EClasses');
  CONSOLE_DPR = 'dl-console.dpr';
  VIEW_DPR = 'drag-lint-view.dpr';
  CONSOLE_DPROJ = 'dl-console.dproj';
  VIEW_DPROJ = 'drag-lint-view.dproj';

function SourceFiles(const pMask: string): TArray<string>;
begin
  Result := TDirectory.GetFiles(TDLPaths.Repo('src'), pMask, TSearchOption.soAllDirectories);
end;

{ The EurekaLog unit a line names as a uses-clause entry ("  EAppVCL," / "  ETypes;" / "  EBase in '...'"), '' if none }
function ElUnitOn(const pLine: string): string;
var
  M: TMatch;
begin
  Result := '';
  M := TRegEx.Match(pLine, '^\s*([A-Za-z_][A-Za-z0-9_]*)\s*(,|;|\bin\b)', [roIgnoreCase]);
  if not M.Success then
    Exit;
  for var U in EL_UNITS do
    if SameText(M.Groups[1].Value, U) then
      Exit(U);
end;

{ Lines of pFile that name a EurekaLog unit outside a DL_EUREKALOG region ('<file>:<line> <unit>'); pUses is set
  when the file names one at all }
procedure ScanFile(const pFile: string; pBad: TStrings; out pUses: Boolean);
var
  Lines: TArray<string>;
  Guards: TStack<Boolean>;
  Directive: TRegEx;
  Kind, Arg, U: string;
  Guarded: Boolean;
begin
  pUses := False;
  Lines := TFile.ReadAllLines(pFile);
  Directive := TRegEx.Create('\{\$(IFDEF|IFNDEF|IF|ELSEIF|ELSE|ENDIF|IFEND)\b([^}]*)\}', [roIgnoreCase]);
  Guards := TStack<Boolean>.Create;
  try
    for var I := 0 to High(Lines) do
    begin
      for var M in Directive.Matches(Lines[I]) do
      begin
        Kind := UpperCase(M.Groups[1].Value);
        Arg := UpperCase(Trim(M.Groups[2].Value));
        if Kind = 'IFDEF' then
          Guards.Push(Arg = SWITCH)
        else if Kind = 'IF' then
          Guards.Push(Arg.Contains('DEFINED(' + SWITCH + ')') and not Arg.Contains('NOT DEFINED(' + SWITCH + ')'))
        else if (Kind = 'IFNDEF') then
          Guards.Push(False)
        else if (Kind = 'ELSE') or (Kind = 'ELSEIF') then
        begin
          if Guards.Count > 0 then
          begin
            Guards.Pop;
            Guards.Push(False);
          end;
        end
        else if Guards.Count > 0 then
          Guards.Pop;
      end;
      U := ElUnitOn(Lines[I]);
      if U = '' then
        Continue;
      pUses := True;
      Guarded := False;
      for var G in Guards do
        Guarded := Guarded or G;
      if not Guarded then
        pBad.Add(Format('%s:%d %s', [pFile, I + 1, U]));
    end;
  finally
    Guards.Free;
  end;
end;

procedure TDLTV230Elcond23Test.EurekaLogUnits_OnlyUnderDlEurekaLog;
var
  Bad, Users: TStringList;
  Uses_: Boolean;
begin
  Bad := TStringList.Create;
  Users := TStringList.Create;
  try
    for var F in SourceFiles('*.dpr') + SourceFiles('*.pas') do
    begin
      ScanFile(F, Bad, Uses_);
      if Uses_ then
        Users.Add(ExtractFileName(F));
    end;
    Assert.IsTrue(Users.IndexOf(CONSOLE_DPR) >= 0, 'positive control: ' + CONSOLE_DPR + ' names no EurekaLog unit');
    Assert.IsTrue(Users.IndexOf(VIEW_DPR) >= 0, 'positive control: ' + VIEW_DPR + ' names no EurekaLog unit');
    Assert.AreEqual(0, Bad.Count, 'EurekaLog units outside {$IFDEF ' + SWITCH + '}:' + sLineBreak + Bad.Text);
  finally
    Users.Free;
    Bad.Free;
  end;
end;

procedure TDLTV230Elcond23Test.EurekaLogDefines_OnlyBehindSwitch;
var
  Bad, Switched: TStringList;
  Text: string;
begin
  Bad := TStringList.Create;
  Switched := TStringList.Create;
  try
    for var F in SourceFiles('*.dproj') do
    begin
      Text := TFile.ReadAllText(F);
      for var M in TRegEx.Matches(Text, '<PropertyGroup(\s+Condition="([^"]*)")?\s*>(.*?)</PropertyGroup>',
        [roSingleLine]) do
      begin
        if not TRegEx.IsMatch(M.Groups[3].Value, '<DCC_Define>[^<]*EUREKALOG', [roIgnoreCase]) then
          Continue;
        if SameText(ExtractFileName(F), ENGINE_DPROJ) then
        begin
          if M.Groups[2].Value.Contains('$(' + ENGINE_SWITCH + ')') and M.Groups[2].Value.Contains(NOT_RELEASE)
            and not M.Groups[2].Value.Contains('$(' + SWITCH + ')') then
            Switched.Add(ENGINE_DPROJ)
          else
            Bad.Add(F + ': EUREKALOG must hang on $(' + ENGINE_SWITCH + ') alone and exclude Release: ' + M.Groups[2].Value);
        end
        else if (M.Groups.Count > 2) and M.Groups[2].Value.Contains('$(' + SWITCH + ')') then
          Switched.Add(ExtractFileName(F))
        else
          Bad.Add(F + ': EUREKALOG defined in a PropertyGroup without a $(' + SWITCH + ') condition');
      end;
    end;
    Assert.IsTrue(Switched.IndexOf(CONSOLE_DPROJ) >= 0, 'positive control: ' + CONSOLE_DPROJ + ' has no switched group');
    Assert.IsTrue(Switched.IndexOf(VIEW_DPROJ) >= 0, 'positive control: ' + VIEW_DPROJ + ' has no switched group');
    Assert.IsTrue(Switched.IndexOf(ENGINE_DPROJ) >= 0, 'positive control: ' + ENGINE_DPROJ + ' has no switched group');
    Assert.AreEqual(0, Bad.Count, Bad.Text);
  finally
    Switched.Free;
    Bad.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV230Elcond23Test);

end.
