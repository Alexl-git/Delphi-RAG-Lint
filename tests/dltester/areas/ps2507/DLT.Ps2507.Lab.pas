unit DLT.Ps2507.Lab;

/// <summary>Writes the generated projects of area ps2507: they stand in for the application copies the retired runners needed.</summary>

interface

/// <summary>Writes a unit, or any other text file, with CR LF line ends.</summary>
/// <param name="pFolder">Folder, must exist.</param>
/// <param name="pFile">File name.</param>
/// <param name="pLines">The lines.</param>
procedure PutLab(const pFolder, pFile: string; const pLines: array of string);

/// <summary>Writes the .dpr and the .dproj of a console project (Win32, output beside the sources, units in dcu).</summary>
/// <param name="pFolder">Folder of the project; the units lie in it.</param>
/// <param name="pName">Project name.</param>
/// <param name="pUnits">Its units, without extension.</param>
/// <param name="pBody">The statements between begin and end.</param>
/// <returns>Full path of the .dproj.</returns>
function PutLabProject(const pFolder, pName: string; const pUnits, pBody: TArray<string>): string;

implementation

uses
  System.IOUtils,
  System.SysUtils;

const
  PROJECT_HEAD =
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup><ProjectGuid>{5B1B2C54-2D3B-4F0E-9C1A-6A2F0D5B7E11}</ProjectGuid><MainSource>%0:s.dpr</MainSource>' +
    '<Config Condition="''$(Config)''==''''">Debug</Config><Platform Condition="''$(Platform)''==''''">Win32</Platform><Base>True</Base>' +
    '<AppType>Console</AppType><FrameworkType>None</FrameworkType></PropertyGroup>'#13#10 +
    '  <PropertyGroup><DCC_ExeOutput>.</DCC_ExeOutput><DCC_DcuOutput>.\dcu</DCC_DcuOutput><DCC_Namespace>System;Winapi;$(DCC_Namespace)</DCC_Namespace>' +
    '<SanitizedProjectName>%0:s</SanitizedProjectName></PropertyGroup>'#13#10 +
    '  <ItemGroup><DelphiCompile Include="%0:s.dpr"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10;
  PROJECT_FOOT =
    '  </ItemGroup>'#13#10 +
    '  <Import Project="$(BDS)\Bin\CodeGear.Delphi.Targets" Condition="Exists(''$(BDS)\Bin\CodeGear.Delphi.Targets'')"/>'#13#10 +
    '</Project>'#13#10;

procedure PutLab(const pFolder, pFile: string; const pLines: array of string);
begin
  TFile.WriteAllText(TPath.Combine(pFolder, pFile), string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
end;

function PutLabProject(const pFolder, pName: string; const pUnits, pBody: TArray<string>): string;
begin
  TDirectory.CreateDirectory(TPath.Combine(pFolder, 'dcu'));
  var UsesText: TArray<string>:= [];
  var Refs: TArray<string>:= [];
  for var U: string in pUnits do
  begin
    UsesText:= UsesText + [Format('  %0:s in ''%0:s.pas''', [U])];
    Refs:= Refs + [Format('    <DCCReference Include="%s.pas"/>'#13#10, [U])];
  end;
  PutLab(pFolder, pName + '.dpr', ['program ' + pName + ';', '', '{$APPTYPE CONSOLE}', '', 'uses', string.Join(','#13#10, UsesText) + ';', '', 'begin',
    string.Join(#13#10, pBody), 'end.']);
  Result:= TPath.Combine(pFolder, pName + '.dproj');
  TFile.WriteAllText(Result, Format(PROJECT_HEAD, [pName]) + string.Join('', Refs) + PROJECT_FOOT, TEncoding.ASCII);
end;

end.