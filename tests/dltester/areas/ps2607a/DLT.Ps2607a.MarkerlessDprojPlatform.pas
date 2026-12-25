unit DLT.Ps2607a.MarkerlessDprojPlatform;

/// <summary>Twin of run_markerless_dproj_platform_guard.ps1 (ruling a3, L-C20): for a .dproj with no active $(Platform) marker and no .delphilsp.json the per-file build profile takes the platform the index takes, Win32 (case A: platform=Win32, WIN32 defined, WIN64 not); a Win64 marker still decides (B) and an explicit --platform win64 wins (C).</summary>
/// <remarks>All 5 checks of the runner, one test case each (the ids are the runner's messages), read from the stdout of `pp-profile --in`. Only a scratch folder is written. Category ps2607a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_markerless_dproj_platform_guard.ps1 twin.</summary>
  [TestFixture]  // dl:ok middle-man@5035 -- REVIEWED 2026-12-23 PS26-07A: DUnitX fixture shape: the runner calls SetupFixture, TearDownFixture and the provider test by RTTI, the recorder holds the verdicts
  [Category('ps2607a')]
  TDLPs2607aMarkerlessDprojPlatformTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1MarkerlessDprojPlatformCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  ID_A_DPROJ = 'A: owning .dproj found';
  ID_A_PLATFORM = 'A: marker-less Win32-only .dproj -> platform=Win32';
  ID_A_DEFINES = 'A: profile holds WIN32, not WIN64';
  ID_B = 'B control: a Win64 marker still decides -> platform=Win64';
  ID_C = 'C control: --platform win64 wins -> platform=Win64';
  PLATFORM_KEY = 'platform=';

/// <summary>Legacy.dproj text; an empty pMarker writes no $(Platform) default.</summary>
function DprojText(const pMarker: string): string;
begin
  var Marker: string:= (if pMarker = '' then '' else '    <Platform Condition="''$(Platform)''==''''">' + pMarker + '</Platform>'#13#10);
  Result:= '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'  <PropertyGroup>'#13#10'    <MainSource>Legacy.dpr</MainSource>'#13#10 +
    Marker + '    <TargetedPlatforms>1</TargetedPlatforms>'#13#10'  </PropertyGroup>'#13#10'  <ItemGroup>'#13#10 +
    '    <DCCReference Include="uLegacy.pas"/>'#13#10'  </ItemGroup>'#13#10'</Project>'#13#10;
end;

/// <summary>Writes the one-unit project in folder pName and answers the stdout lines of pp-profile for its unit.</summary>
function RunCase(pFx: TC4Fx; const pName, pMarker: string; const pExtra: TArray<string>): TArray<string>;
begin
  pFx.Put(pName + '\uLegacy.pas', 'unit uLegacy;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  pFx.Put(pName + '\Legacy.dpr', 'program Legacy;'#13#10#13#10'uses'#13#10'  uLegacy in ''uLegacy.pas'';'#13#10#13#10'begin'#13#10'end.'#13#10);
  pFx.Put(pName + '\Legacy.dproj', DprojText(pMarker));
  var Args: TArray<string>:= ['pp-profile', '--in', pFx.P(pName + '\uLegacy.pas')];
  Result:= TT3.Go(pFx, Args + pExtra).StdOut.Replace(#13#10, #10).Split([#10]);
end;

/// <summary>The value of the first platform= line, or '' when there is none.</summary>
function PlatformOf(const pLines: TArray<string>): string;
begin
  Result:= '';
  for var L: string in pLines do
    if StartsText(PLATFORM_KEY, L) then
      Exit(L.Substring(Length(PLATFORM_KEY)));
end;

/// <summary>How many lines name the case's Legacy.dproj as the owning project.</summary>
function DprojLines(const pLines: TArray<string>): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if StartsText('dproj=', L) and EndsText('Legacy.dproj', L) then
      Inc(Result);
end;

procedure TDLPs2607aMarkerlessDprojPlatformTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1MarkerlessDprojPlatformCheck');
  var Fx: TC4Fx:= TC4Fx.Create('ps2607a-plat');
  try
    var A: TArray<string>:= RunCase(Fx, 'a-markerless', '', nil);
    FRec.Add(ID_A_DPROJ, DprojLines(A) = 1, 'out=' + string.Join(' | ', A));
    FRec.Add(ID_A_PLATFORM, SameText(PlatformOf(A), 'Win32'), PLATFORM_KEY + PlatformOf(A));
    FRec.Add(ID_A_DEFINES, MatchText('WIN32', A) and not MatchText('WIN64', A), 'out=' + string.Join(' | ', A));
    var B: TArray<string>:= RunCase(Fx, 'b-marker64', 'Win64', nil);
    FRec.Add(ID_B, SameText(PlatformOf(B), 'Win64'), PLATFORM_KEY + PlatformOf(B));
    var C: TArray<string>:= RunCase(Fx, 'c-override', '', ['--platform', 'win64']);
    FRec.Add(ID_C, SameText(PlatformOf(C), 'Win64'), PLATFORM_KEY + PlatformOf(C));
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2607aMarkerlessDprojPlatformTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2607aMarkerlessDprojPlatformTest.T1MarkerlessDprojPlatformCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MarkerlessDprojPlatformCheck', [ID_A_DPROJ, ID_A_PLATFORM, ID_A_DEFINES, ID_B, ID_C]);
  TDUnitX.RegisterTestFixture(TDLPs2607aMarkerlessDprojPlatformTest);

end.