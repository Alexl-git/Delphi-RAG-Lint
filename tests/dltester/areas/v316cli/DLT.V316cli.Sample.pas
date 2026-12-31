unit DLT.V316cli.Sample;

/// <summary>The program that the tests of the area v316cli change.</summary>

interface

type
  /// <summary>A console program Tiny of two units, each with one empty statement that `lint --fix` removes.</summary>
  TSmallProgram = class
  public
    const
      /// <summary>The index, relative to the folder of the program.</summary>
      INDEX = '_D-RAG\Tiny.sqlite';
      /// <summary>The unit with the class TBox; its private field Width has no F.</summary>
      UNIT_FILE = 'U1.pas';
      /// <summary>The second unit.</summary>
      OTHER_FILE = 'U2.pas';
      /// <summary>The project.</summary>
      PROJECT = 'Tiny.dproj';
      /// <summary>The line of the field Width in UNIT_FILE.</summary>
      FIELD_LINE = '8';
      /// <summary>The line of the declaration of Grow, whose parameter is count, in UNIT_FILE.</summary>
      GROW_LINE = '16';
      /// <summary>The column of the parameter there.</summary>
      GROW_COLUMN = '21';
    /// <summary>Writes and indexes the program.</summary>
    /// <param name="pName">A name for the folder.</param>
    /// <returns>A new folder; the caller removes it with TDLWorkDir.Drop.</returns>
    class function Make(const pName: string): string;
    /// <summary>The bytes of a file as text.</summary>
    /// <param name="pFolder">The answer of Make.</param>
    /// <param name="pFile">One of the file names.</param>
    /// <returns>One character for each byte.</returns>
    class function Text(const pFolder, pFile: string): string;
    /// <summary>Sets or clears the read-only attribute.</summary>
    /// <param name="pFolder">The answer of Make.</param>
    /// <param name="pFile">One of the file names.</param>
    /// <param name="pOn">True protects the file.</param>
    class procedure Protect(const pFolder, pFile: string; pOn: Boolean);
    /// <summary>The files in the folder of the program that a command left beside the sources.</summary>
    /// <param name="pFolder">The answer of Make.</param>
    /// <returns>The names of all backups; '' for none.</returns>
    class function Leftovers(const pFolder: string): string;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.WorkDir;

const
  EOL = #13#10;
  UNIT_1 = 'unit U1;' + EOL + EOL + 'interface' + EOL + EOL + 'type' + EOL + '  TBox = class' + EOL + '  private' + EOL + '    Width: Integer;' + EOL +
    '  public' + EOL + '    procedure Grow(count: Integer);' + EOL + '    function Area: Integer;' + EOL + '  end;' + EOL + EOL + 'implementation' + EOL + EOL +
    'procedure TBox.Grow(count: Integer);' + EOL + 'begin' + EOL + '  Width := Width + count;;' + EOL + 'end;' + EOL + EOL +
    'function TBox.Area: Integer;' + EOL + 'begin' + EOL + '  Result := Width;' + EOL + 'end;' + EOL + EOL + 'end.' + EOL;
  UNIT_2 = 'unit U2;' + EOL + EOL + 'interface' + EOL + EOL + 'procedure Show(pValue: Integer);' + EOL + EOL + 'implementation' + EOL + EOL +
    'procedure Show(pValue: Integer);' + EOL + 'begin' + EOL + '  Writeln(pValue);;' + EOL + 'end;' + EOL + EOL + 'end.' + EOL;
  PROGRAM_TEXT = 'program Tiny;' + EOL + EOL + '{$APPTYPE CONSOLE}' + EOL + EOL + 'uses' + EOL + '  U1 in ''U1.pas'',' + EOL + '  U2 in ''U2.pas'';' + EOL + EOL +
    'begin' + EOL + '  var B := TBox.Create;' + EOL + '  try' + EOL + '    B.Grow(3);' + EOL + '    Show(B.Area);' + EOL + '  finally' + EOL + '    B.Free;' + EOL +
    '  end;' + EOL + 'end.' + EOL;
  PROJECT_TEXT = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' + EOL + '  <PropertyGroup>' + EOL +
    '    <ProjectGuid>{0B0B0B0B-1111-2222-3333-444444444444}</ProjectGuid>' + EOL + '    <MainSource>Tiny.dpr</MainSource>' + EOL + '    <Base>True</Base>' + EOL +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>' + EOL + '    <Platform Condition="''$(Platform)''==''''">Win64</Platform>' + EOL +
    '    <TargetedPlatforms>3</TargetedPlatforms>' + EOL + '    <AppType>Console</AppType>' + EOL + '  </PropertyGroup>' + EOL +
    '  <PropertyGroup Condition="''$(Base)''!=''''">' + EOL + '    <DCC_DcuOutput>.\dcu</DCC_DcuOutput>' + EOL + '    <DCC_ExeOutput>.\bin</DCC_ExeOutput>' + EOL +
    '    <DCC_Namespace>System;Winapi;$(DCC_Namespace)</DCC_Namespace>' + EOL + '  </PropertyGroup>' + EOL + '  <ItemGroup>' + EOL +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>' + EOL + '    <DCCReference Include="U1.pas"/>' + EOL +
    '    <DCCReference Include="U2.pas"/>' + EOL + '  </ItemGroup>' + EOL +
    '  <Import Project="$(BDS)\Bin\CodeGear.Delphi.Targets" Condition="Exists(''$(BDS)\Bin\CodeGear.Delphi.Targets'')"/>' + EOL + '</Project>' + EOL;

class function TSmallProgram.Make(const pName: string): string;
begin
  Result:= TDLWorkDir.New(pName);
  TFile.WriteAllText(TPath.Combine(Result, UNIT_FILE), UNIT_1, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Result, OTHER_FILE), UNIT_2, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Result, 'Tiny.dpr'), PROGRAM_TEXT, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Result, PROJECT), PROJECT_TEXT, TEncoding.ASCII);
  var Run:= TDLEngine.Run(['index', '--project', PROJECT, '--db', INDEX, '--library-db', 'none'], Result);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
end;

class function TSmallProgram.Text(const pFolder, pFile: string): string;
begin
  var Bytes: TBytes:= TFile.ReadAllBytes(TPath.Combine(pFolder, pFile));
  SetLength(Result, Length(Bytes));
  for var I: Integer:= 0 to High(Bytes) do Result[I + 1]:= Char(Bytes[I]);
end;

class procedure TSmallProgram.Protect(const pFolder, pFile: string; pOn: Boolean);
begin
  var Path: string:= TPath.Combine(pFolder, pFile);
  var Now:= TFile.GetAttributes(Path) - [TFileAttribute.faReadOnly];
  if pOn then Include(Now, TFileAttribute.faReadOnly);
  TFile.SetAttributes(Path, Now);
end;

class function TSmallProgram.Leftovers(const pFolder: string): string;
begin
  Result:= '';
  for var Path: string in TDirectory.GetFiles(pFolder) do
    if Path.Contains('.bak') or Path.ToUpper.Contains('.BCK') then Result:= Result + ExtractFileName(Path) + ' ';
end;

end.
