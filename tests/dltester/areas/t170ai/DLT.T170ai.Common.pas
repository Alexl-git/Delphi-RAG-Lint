unit DLT.T170ai.Common;

/// <summary>Helpers shared by the t170ai twins (the cyclefix *_dcc runners: a fixture copy is patched, indexed, planned, fixed and
/// built with a real msbuild).</summary>
/// <remarks>Every msbuild goes through TT4e6.GatedBat (machine-wide dcc gate) in a TT4e6Fx scratch folder; the repo is only read.</remarks>

interface

uses
  System.SysUtils,
  DLT.T4e6.Common;

type
  /// <summary>Build / patch helpers of the t170ai twins.</summary>
  TT170ai = class
  public
    /// <summary>Edit-Text of the runners: replaces one anchor text in a file (LF in the anchor means CRLF in the file).</summary>
    /// <param name="pPath">File.</param>
    /// <param name="pFrom">Anchor; must occur.</param>
    /// <param name="pTo">Replacement (LF becomes CRLF).</param>
    /// <exception cref="EArgumentException">The anchor is not in the file (the runner throws the same).</exception>
    class procedure EditText(const pPath, pFrom, pTo: string);
    /// <summary>Copies the .pas / .dpr / .dproj files of a repo fixture folder (top level) into a scratch folder.</summary>
    /// <param name="pFixtureRel">Fixture folder relative to the repo root.</param>
    /// <param name="pDest">Destination folder; created.</param>
    class procedure CopyFixture(const pFixtureRel, pDest: string);
    /// <summary>Invoke-Build of the runners: msbuild Win64 Debug of one project; ok = BUILD_EXITCODE=0 and no error E / fatal F line.</summary>
    /// <param name="pFx">Scratch owner (the bat goes in its folder).</param>
    /// <param name="pRoot">Project folder (cd target).</param>
    /// <param name="pDproj">The .dproj.</param>
    /// <param name="pErrors">The distinct error lines joined with ' | '.</param>
    /// <returns>True when the build is clean.</returns>
    class function Build(pFx: TT4e6Fx; const pRoot, pDproj: string; out pErrors: string): Boolean;
    /// <summary>Invoke-Program of the runners: stdout of Win64\Debug\&lt;pName&gt;.exe run in its folder, '&lt;no exe&gt;' when it is not there.</summary>
    /// <param name="pRoot">Project folder.</param>
    /// <param name="pName">Exe base name.</param>
    /// <param name="pWithStderr">True: append '|stderr:' + stderr (the hardcast runner does).</param>
    /// <returns>The program output.</returns>
    class function ProgramOut(const pRoot, pName: string; pWithStderr: Boolean = False): string;  // dl:ok default-parameter@94b3, boolean-flag-parameter@a1c3 -- REVIEWED 2026-12-18 TESTCONVAI: test helper, every caller is in this area; the flag mirrors the one runner that compares stderr too
    /// <summary>True when RAD Studio (rsvars.bat) and the platform library DB are present: the runners SKIP otherwise.</summary>
    /// <returns>True when the runner would not SKIP.</returns>
    class function CanRun: Boolean;
    /// <summary>The runners' -LibraryDb default.</summary>
    /// <returns>Path of the Win64 D13 platform library DB.</returns>
    class function LibraryDb: string;
  end;

const
  /// <summary>The value the runners print for a missing exe.</summary>
  AI_NO_EXE = '<no exe>';

implementation

uses
  System.Classes,
  DLT.T2c4.Common,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc;

const
  LIB_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@48e9 -- REVIEWED 2026-12-18 TESTCONVAI: the runners' -LibraryDb default, the platform library of this machine
  ERR_RX = '(?m)^.*\b(error|fatal) [EF]\d{4}\b.*$';

class procedure TT170ai.EditText(const pPath, pFrom, pTo: string);
begin
  var T: string:= TFile.ReadAllText(pPath, TEncoding.ASCII);
  var F: string:= TRegEx.Replace(pFrom, '\r?\n', #13#10);
  if not T.Contains(F) then
    raise EArgumentException.Create('patch anchor not found in ' + pPath + ': ' + pFrom);
  TFile.WriteAllText(pPath, T.Replace(F, TRegEx.Replace(pTo, '\r?\n', #13#10)), TEncoding.ASCII);
end;

class procedure TT170ai.CopyFixture(const pFixtureRel, pDest: string);
begin
  TDirectory.CreateDirectory(pDest);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(pFixtureRel)) do
  begin
    var Ext: string:= TPath.GetExtension(F);
    if SameText(Ext, '.pas') or SameText(Ext, '.dpr') or SameText(Ext, '.dproj') then
      TFile.Copy(F, TPath.Combine(pDest, TPath.GetFileName(F)), True);
  end;
end;

class function TT170ai.Build(pFx: TT4e6Fx; const pRoot, pDproj: string; out pErrors: string): Boolean;
begin
  var Dir: string:= pFx.P('bat-' + TPath.GetFileName(pRoot));
  TDirectory.CreateDirectory(Dir);
  var R: TDLProcResult:= TT4e6.GatedBat(Dir, ['cd /d "' + pRoot + '"',
    'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal "' + pDproj + '" 2>&1']);
  var Text: string:= R.Both;
  var Errs: TList<string>:= TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(Text, ERR_RX) do
    begin
      var V: string:= M.Value.Trim;
      if not Errs.Contains(V) then
        Errs.Add(V);
    end;
    pErrors:= string.Join(' | ', Errs.ToArray);
    Result:= C4Rx(Text, 'BUILD_EXITCODE=0') and (Errs.Count = 0);
  finally
    Errs.Free;
  end;
end;

class function TT170ai.ProgramOut(const pRoot, pName: string; pWithStderr: Boolean): string;
begin
  var Exe: string:= TPath.Combine(pRoot, 'Win64\Debug\' + pName + '.exe');
  if not TFile.Exists(Exe) then
    Exit(AI_NO_EXE);
  var R: TDLProcResult:= TDLProcess.Run(Exe, [], TPath.GetDirectoryName(Exe));
  Result:= R.StdOut;
  if pWithStderr then
    Result:= Result + '|stderr:' + R.StdErr;
end;

class function TT170ai.CanRun: Boolean;
begin
  Result:= TT4eDcc.Available and TFile.Exists(LIB_DB);
end;

class function TT170ai.LibraryDb: string;
begin
  Result:= LIB_DB;
end;

end.
