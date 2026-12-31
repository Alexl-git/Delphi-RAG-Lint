unit DLT.V311guiconv.Stage;

/// <summary>What the rule editor needs to run without anything of this computer: a folder with the editor, an engine and a small platform library.</summary>
/// <remarks>Made once per tester process; the library is indexed once per run (TDLSharedFixture)
/// and copied for each process, because the programs under test write into it. It holds the real units of the installed Delphi that the tests convert between (Vcl.StdCtrls,
/// FireDAC.Comp.Client ...) and the written units of tests\fixtures\v311\guiconv for BDE and DevExpress names; the PowerShell drivers read the
/// library of the developer instead. Beside the editor stands EngineShim (tests\tools\checkers) in the name of the engine: it can make a verb
/// slow and writes down every call. Not thread-safe.</remarks>

interface

type
  /// <summary>One call of the engine by the editor.</summary>
  TEngineCall = record
    /// <summary>Tick count at its start.</summary>
    Start: UInt64;
    /// <summary>Tick count at its end; 0 = running, or ended from outside.</summary>
    Finish: UInt64;
    /// <summary>Process id of the stand-in.</summary>
    Pid: Cardinal;
    /// <summary>Its arguments.</summary>
    Args: string;
  end;

  /// <summary>The prepared folder.</summary>
  TGuiStage = class
  strict private
    class var FDir: string;
    class var FError: string;
    class procedure Build; static;
    class procedure Link(const pSource, pTarget: string); static;
    class procedure MakeLibrary; static;
    class procedure StageEngine; static;
    class procedure RunEngine(const pArgs: array of string; const pWhat: string); static;
  public
    /// <summary>The folder; made on the first call.</summary>
    /// <returns>Its path.</returns>
    /// <exception cref="EInvalidOperation">The editor or the engine is not built, or the library could not be made. Every later call says the same.</exception>
    class function Dir: string; static;
    /// <summary>The editor in the folder.</summary>
    /// <returns>Full path.</returns>
    class function Editor: string; static;
    /// <summary>The engine behind the stand-in, for the tests' own calls.</summary>
    /// <returns>Full path.</returns>
    class function Engine: string; static;
    /// <summary>The number of units in the library.</summary>
    /// <returns>The count of source files that were indexed.</returns>
    class function LibraryUnits: Integer; static;
    /// <summary>Makes every call of a verb by the editor wait before it starts.</summary>
    /// <param name="pVerb">Engine verb, or verb*text: only calls whose arguments hold the text.</param>
    /// <param name="pMs">Milliseconds; 0 = none.</param>
    class procedure Slow(const pVerb: string; pMs: Integer); static;
    /// <summary>Takes a capability away from what the engine says about itself to the editor.</summary>
    /// <param name="pCapability">Its name in info --json; '' = the engine answers for itself again.</param>
    class procedure Hide(const pCapability: string); static;
    /// <summary>The calls since a moment.</summary>
    /// <param name="pSince">Tick count; earlier starts are left out.</param>
    /// <returns>The calls in order of their start.</returns>
    class function Calls(pSince: UInt64): TArray<TEngineCall>; static;
    /// <summary>Makes a project of one form and its index: Fix.dpr, Fix.dproj, FixUnit.pas, FixUnit.dfm, _D-RAG\Fix.sqlite.</summary>
    /// <param name="pDir">An existing folder.</param>
    /// <param name="pPas">Text of FixUnit.pas.</param>
    /// <param name="pDfm">Text of FixUnit.dfm.</param>
    /// <param name="pExtra">Names of more units, joined by commas; their files are in the folder already.</param>
    /// <returns>The index; the project is Fix.dproj in the folder.</returns>
    /// <exception cref="EInvalidOperation">The engine could not index it.</exception>
    class function Project(const pDir, pPas, pDfm: string; const pExtra: string = ''): string; static;
    /// <summary>Indexes such a project again.</summary>
    /// <param name="pDir">Its folder.</param>
    /// <exception cref="EInvalidOperation">The engine could not index it.</exception>
    class procedure Reindex(const pDir: string); static;
  end;

const
  /// <summary>The form most tests convert: one label.</summary>
  FIX_PAS = 'unit FixUnit;'#10#10'interface'#10#10'uses'#10'  Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, System.Classes;'#10#10'type'#10 +
    '  TFixForm = class(TForm)'#10'    Label1: TLabel;'#10'  end;'#10#10'var'#10'  FixForm: TFixForm;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10;
  /// <summary>Its form file.</summary>
  FIX_DFM = 'object FixForm: TFixForm'#10'  Left = 0'#10'  Top = 0'#10'  Caption = ''Fix'''#10'  object Label1: TLabel'#10'    Left = 8'#10'    Top = 8'#10 +
    '    Caption = ''one'''#10'  end'#10'end'#10;

implementation

uses
  DLT.V311guiconv.Win,
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  DLT.Paths,
  DLT.Process,
  DLT.SharedFixture,
  DLT.T2c4.Common,
  DLT.WorkDir;

const
  FIXTURES = 'tests\fixtures\v311\guiconv';
  STUDIO_SOURCE = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\source';  // dl:ok hardcoded-absolute-path -- the installed Delphi, as in build\rsvars64.bat
  { the units whose classes a test converts or lists, and those their members come from }
  UNITS: array[0..14] of string = ('vcl\Vcl.StdCtrls.pas', 'vcl\Vcl.Controls.pas', 'vcl\Vcl.Forms.pas', 'vcl\Vcl.ExtCtrls.pas', 'vcl\Vcl.CheckLst.pas',
    'vcl\Vcl.Buttons.pas', 'vcl\Vcl.Graphics.pas', 'vcl\Vcl.ImgList.pas', 'rtl\common\System.Classes.pas', 'rtl\common\System.UITypes.pas',
    'data\Data.DB.pas', 'data\firedac\FireDAC.Comp.Client.pas', 'data\firedac\FireDAC.Comp.DataSet.pas', 'data\firedac\FireDAC.Stan.Option.pas',
    'data\firedac\FireDAC.Stan.Intf.pas');
  LIB_NAME = 'library-Win64-D13';
  LIB_FIXTURE = 'guiconv-library';
  LIB_FOLDER = 'lib';
  INDEX_MS = 1_800_000;
  LOG_NAME = 'calls.log';
  DELAY_NAME = 'delay.txt';
  FIELDS = 4;

class procedure TGuiStage.Link(const pSource, pTarget: string);
begin
  if not CreateHardLink(PChar(pTarget), PChar(pSource), nil) then TFile.Copy(pSource, pTarget, True);
end;

class procedure TGuiStage.RunEngine(const pArgs: array of string; const pWhat: string);
begin
  var R: TDLProcResult:= TDLProcess.Run(Engine, pArgs, FDir, INDEX_MS);
  if (R.ExitCode <> 0) or R.TimedOut then raise EInvalidOperation.CreateFmt('%s: exit code %d: %s', [pWhat, R.ExitCode, R.Both]);
end;

class procedure TGuiStage.StageEngine;
begin
  var Source: string:= TDLPaths.EngineExe;
  var From: string:= TPath.GetDirectoryName(Source);
  var Real: string:= TPath.Combine(FDir, 'real');
  TDirectory.CreateDirectory(Real);
  for var F: string in TDirectory.GetFiles(From) do
    if MatchText(TPath.GetExtension(F), ['.dll']) then Link(F, TPath.Combine(Real, TPath.GetFileName(F)));
  Link(Source, TPath.Combine(Real, 'drag-lint.exe'));
  if TDirectory.Exists(TPath.Combine(From, 'rules')) then TDirectory.Copy(TPath.Combine(From, 'rules'), TPath.Combine(Real, 'rules'));
  var Lib: string:= TPath.Combine(FDir, LIB_FOLDER).Replace('\', '\\');
  var LibSrc: string:= TPath.Combine(TDLSharedFixture.PathOf(LIB_FIXTURE), 'src').Replace('\', '\\');
  TFile.WriteAllText(TPath.Combine(Real, 'drag-lint.json'), Format('{"settings":{"defaultPlatform":"Win64"},"indexes":{"outDir":"%s","sections":[{"name":"%s","platform":"Win64","include":["%s"]}]}}',
    [Lib, LIB_NAME, LibSrc]), TEncoding.ASCII);
  var Shim: string:= TC4Fx.CheckerExe('EngineShim', 'System;Winapi');
  if Shim = '' then raise EInvalidOperation.Create('EngineShim did not compile');
  Link(Shim, TPath.Combine(FDir, 'drag-lint.exe'));
end;

class procedure TGuiStage.MakeLibrary;
begin
  var Made: string:= TDLSharedFixture.Folder(LIB_FIXTURE, procedure(pDir: string)
    begin
      var Src: string:= TPath.Combine(pDir, 'src');
      TDirectory.CreateDirectory(Src);
      for var U: string in UNITS do TFile.Copy(TPath.Combine(STUDIO_SOURCE, U), TPath.Combine(Src, TPath.GetFileName(U)));
      for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURES + '\lib')) do TFile.Copy(F, TPath.Combine(Src, TPath.GetFileName(F)));
      RunEngine(['index', Src, '--db', TPath.Combine(pDir, LIB_NAME + '.sqlite')], 'index of the small platform library');
    end);
  TDirectory.CreateDirectory(TPath.Combine(FDir, LIB_FOLDER));
  TFile.Copy(TPath.Combine(Made, LIB_NAME + '.sqlite'), TPath.Combine(FDir, LIB_FOLDER + '\' + LIB_NAME + '.sqlite'));
end;

class procedure TGuiStage.Build;
begin
  FDir:= TDLWorkDir.New('guiconv');
  var Built: string:= TDLPaths.Repo('src\tools\convrules-editor\ConvRulesEditor.exe');
  if not TFile.Exists(Built) then raise EInvalidOperation.Create('not built: ' + Built);
  Link(Built, Editor);
  TDirectory.CreateDirectory(TPath.Combine(FDir, 'profile'));
  StageEngine;
  for var Folder: string in ['', 'real'] do TFile.Copy(TDLPaths.Repo('docs\examples\convrules\casts.castlib'), TPath.Combine(TPath.Combine(FDir, Folder), 'casts.castlib'), True);
  MakeLibrary;
end;

class function TGuiStage.Dir: string;
begin
  if (FDir = '') and (FError = '') then
    try
      Build;
    except
      on E: Exception do FError:= 'the stage of the rule editor: ' + E.Message;
    end;
  if FError <> '' then raise EInvalidOperation.Create(FError);
  Result:= FDir;
end;

class function TGuiStage.Editor: string;
begin
  Result:= TPath.Combine(FDir, 'ConvRulesEditor.exe');
end;

class function TGuiStage.Engine: string;
begin
  Result:= TPath.Combine(FDir, 'real\drag-lint.exe');
end;

class function TGuiStage.LibraryUnits: Integer;
begin
  Dir;
  Result:= Length(TDirectory.GetFiles(TPath.Combine(TDLSharedFixture.PathOf(LIB_FIXTURE), 'src')));
end;

class procedure TGuiStage.Slow(const pVerb: string; pMs: Integer);
begin
  TFile.WriteAllText(TPath.Combine(Dir, DELAY_NAME), Format('%s=%d'#13#10, [pVerb, pMs]), TEncoding.ASCII);
end;

class procedure TGuiStage.Hide(const pCapability: string);
begin
  var Path: string:= TPath.Combine(Dir, 'answer-info.txt');
  if pCapability = '' then TFile.Delete(Path)
  else TFile.WriteAllText(Path, TRegEx.Replace(TDLProcess.Run(Engine, ['info', '--json']).StdOut, '"' + pCapability + '"\s*:\s*true', '"' + pCapability + '":false'), TEncoding.ASCII);
end;

class function TGuiStage.Calls(pSince: UInt64): TArray<TEngineCall>;
begin
  Result:= nil;
  for var Line: string in TDLWorkDir.ReadShared(TPath.Combine(Dir, LOG_NAME)).Split([#13#10], TStringSplitOptions.ExcludeEmpty) do
  begin
    var Parts: TArray<string>:= Line.Split([#9], FIELDS);
    if Length(Parts) < FIELDS then Continue;
    var C: TEngineCall:= Default(TEngineCall);
    C.Start:= StrToUInt64(Parts[0]);
    C.Finish:= StrToUInt64(Parts[1]);
    C.Pid:= StrToUInt(Parts[2]);
    C.Args:= Parts[3];
    if C.Start < pSince then Continue;
    var Known: Boolean:= False;
    for var I: Integer:= 0 to High(Result) do
      if (Result[I].Pid = C.Pid) and (Result[I].Start = C.Start) then
      begin
        Result[I]:= C;
        Known:= True;
      end;
    if not Known then Result:= Result + [C];
  end;
end;

class procedure TGuiStage.Reindex(const pDir: string);
begin
  RunEngine(['index', '--project', TPath.Combine(pDir, 'Fix.dproj'), '--db', TPath.Combine(pDir, '_D-RAG\Fix.sqlite')], 'index of the project under conversion');
end;

class function TGuiStage.Project(const pDir, pPas, pDfm: string; const pExtra: string): string;
begin
  Dir;
  TDirectory.CreateDirectory(TPath.Combine(pDir, '_D-RAG'));
  for var Name: string in ['Fix.dproj', 'Fix.dpr'] do TFile.Copy(TDLPaths.Repo(FIXTURES + '\project\' + Name), TPath.Combine(pDir, Name));
  if pExtra <> '' then
  begin
    var Dpr: string:= TPath.Combine(pDir, 'Fix.dpr');
    var Lines: string:= '';
    for var U: string in pExtra.Split([',']) do Lines:= Lines + Format('  %s in ''%0:s.pas'','#13#10, [U]);
    var Text: string:= TFile.ReadAllText(Dpr);
    TFile.WriteAllText(Dpr, Text.Insert(Text.IndexOf('  FixUnit in'), Lines), TEncoding.ASCII);
  end;
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(pDir, 'FixUnit.pas'), pPas);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(pDir, 'FixUnit.dfm'), pDfm);
  Reindex(pDir);
  Result:= TPath.Combine(pDir, '_D-RAG\Fix.sqlite');
  if TGuiWin.Planted('noindex') then TFile.Delete(Result);
end;

end.