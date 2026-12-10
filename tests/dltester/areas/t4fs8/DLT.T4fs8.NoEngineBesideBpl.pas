unit DLT.T4fs8.NoEngineBesideBpl;

/// <summary>Twin of run_no_engine_beside_bpl.ps1: nothing in the repo's sources / scripts (.pas .dpr .inc .bat .cmd .ps1) auto-pulls a drag-lint engine from a bpl_staging directory (the BPL-directory trap) or copies one into third_party\dll-win32\ or third_party\dll\; both line detectors are self-tested against a synthetic offending line (they fire) and a REM line (they do not), so the guard cannot pass by matching nothing.</summary>
/// <remarks>All 6 checks of the runner. A pure in-process file scan of the tester's own repo (no engine, no process), skipping .git, _D-RAG, node_modules, third_party\delphi-tree-sitter and the two files that necessarily hold the detector text (the runner and this unit). The synthetic samples are built by concatenation so this file never matches its own detectors. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_no_engine_beside_bpl.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8NoEngineBesideBplTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1NoEngineCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T2c4.Common;

const
  Exts: array[0..5] of string = ('.pas', '.dpr', '.inc', '.bat', '.cmd', '.ps1');
  Exe = '.exe';
  SelfUnit = 'DLT.T4fs8.NoEngineBesideBpl.pas';
  SelfRunner = 'run_no_engine_beside_bpl.ps1';

function SkipPath(const pPath: string): Boolean;
begin
  var P: string:= pPath.ToLower;
  Result:= P.Contains('\.git\') or P.Contains('_d-rag') or P.Contains('\node_modules\') or P.Contains('\third_party\delphi-tree-sitter\');
end;

procedure TDLT4fs8NoEngineBesideBplTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1NoEngineCheck');
  var AutoPull: TRegEx:= TRegEx.Create('''[^'']*bpl_staging[^'']*drag-lint\.exe', [roIgnoreCase]);
  var StageCopy: TRegEx:= TRegEx.Create('^\s*(copy|xcopy|robocopy|Copy-Item)\b.*(dll-win32|third_party.dll).{0,3}drag-lint\.exe', [roIgnoreCase]);
  var Root: string:= TDLPaths.RepoRoot;

  FRec.Add('positive control: auto-pull detector fires', AutoPull.IsMatch('STAGING_PATH = ''C:\TEMP1\bpl_staging\drag-lint' + Exe + ''';'));  // dl-hyg:ok the planted staging path is fixture TEXT for the detector under test, never touched on disk
  FRec.Add('positive control: stage-copy detector fires',
    StageCopy.IsMatch('copy /Y "%ROOT%\src\cli\Win32\Debug\drag-lint' + Exe + '" "%ROOT%\third_party\dll-win32\drag-lint' + Exe + '"'));
  FRec.Add('negative control: a REM/comment mentioning the path is not a copy',
    not StageCopy.IsMatch('REM stage a WIN32 engine into third_party\dll-win32\drag-lint' + Exe));

  var Files: TList<string>:= TList<string>.Create;
  try
    for var F: string in TDirectory.GetFiles(Root, '*', TSearchOption.soAllDirectories) do
    begin
      var Ext: string:= ExtractFileExt(F).ToLower;
      var Wanted: Boolean:= False;
      for var E: string in Exts do
        if E = Ext then Wanted:= True;
      var Name: string:= ExtractFileName(F);
      if Wanted and not SkipPath(F) and not SameText(Name, SelfRunner) and not SameText(Name, SelfUnit) then Files.Add(F);
    end;
    FRec.Add('files scanned', Files.Count > 0, '(' + IntToStr(Files.Count) + ')');

    var PullHits: TList<string>:= TList<string>.Create;
    var StageHits: TList<string>:= TList<string>.Create;
    try
      for var F: string in Files do
      begin
        var N: Integer:= 0;
        for var Line: string in TFile.ReadAllLines(F) do
        begin
          Inc(N);
          if AutoPull.IsMatch(Line) then PullHits.Add(Format('%s:%d: %s', [F.Substring(Length(Root)), N, Line.Trim]));
          if StageCopy.IsMatch(Line) then StageHits.Add(Format('%s:%d: %s', [F.Substring(Length(Root)), N, Line.Trim]));
        end;
      end;
      FRec.Add('nothing auto-pulls an engine from a staging directory', PullHits.Count = 0, string.Join(' | ', PullHits.ToArray));
      FRec.Add('no script stages an engine into a 32-bit engine location', StageHits.Count = 0, string.Join(' | ', StageHits.ToArray));
    finally
      PullHits.Free;
      StageHits.Free;
    end;
  finally
    Files.Free;
  end;
end;

procedure TDLT4fs8NoEngineBesideBplTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8NoEngineBesideBplTest.T1NoEngineCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1NoEngineCheck', ['positive control: auto-pull detector fires', 'positive control: stage-copy detector fires',
    'negative control: a REM/comment mentioning the path is not a copy', 'files scanned', 'nothing auto-pulls an engine from a staging directory',
    'no script stages an engine into a 32-bit engine location']);
  TDUnitX.RegisterTestFixture(TDLT4fs8NoEngineBesideBplTest);

end.
