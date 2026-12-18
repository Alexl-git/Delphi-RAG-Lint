unit DLT.T170ag.Dcc;

/// <summary>Build / run / follow helpers of the t170ag twins whose runner compiles a scratch copy of a cyclefix fixture
/// (Invoke-Build, Invoke-Program, follow-cycle-plan.ps1 of the run_cyclefix_*_dcc.ps1 runners).</summary>
/// <remarks>Every msbuild goes through TT4e6.GatedBat (the machine-wide dcc gate, max 3). Programs run through TDLProcess.
/// Not thread-safe; callers own the TT4e6Fx scratch fixture.</remarks>

interface

uses
  DLT.T4e6.Common;

const
  /// <summary>Program output marker when the exe of a build does not exist.</summary>
  AG_NO_EXE = '<no exe>';

type
  /// <summary>Static build / run / follow helpers.</summary>
  TAgDcc = class
  public
    /// <summary>Invoke-Build: msbuild Debug Win64 of a .dproj under the dcc gate.</summary>
    /// <param name="pFx">Scratch fixture (owns the bat folder).</param>
    /// <param name="pDproj">Absolute .dproj path.</param>
    /// <param name="pErrors">The unique `error E` / `fatal F` lines joined with ' | '.</param>
    /// <returns>True when BUILD_EXITCODE=0 and no error line.</returns>
    /// <exception cref="ET4eDcc">The gate could not be entered.</exception>
    class function Build(pFx: TT4e6Fx; const pDproj: string; out pErrors: string): Boolean;
    /// <summary>Invoke-Program: runs Win64\Debug\&lt;dproj name&gt;.exe next to the project and returns its stdout.</summary>
    /// <param name="pDproj">Absolute .dproj path.</param>
    /// <param name="pExeName">Exe base name when it differs from the project name (empty = the project name).</param>
    /// <returns>The stdout text, or AG_NO_EXE.</returns>
    class function ProgramOut(const pDproj, pExeName: string): string; overload;
    /// <summary>Invoke-Program for a project whose exe carries the project name.</summary>
    /// <param name="pDproj">Absolute .dproj path.</param>
    /// <returns>The stdout text, or AG_NO_EXE.</returns>
    class function ProgramOut(const pDproj: string): string; overload;
    /// <summary>Runs tools\follow-cycle-plan.ps1 in a spawned pwsh over a plan file.</summary>
    /// <param name="pFx">Scratch fixture (working directory).</param>
    /// <param name="pPlanFile">The saved `cycles --plan` stdout.</param>
    /// <param name="pCycle">Cycle number.</param>
    /// <param name="pRoot">Tree root the follower edits.</param>
    /// <param name="pOut">Merged output of the follower.</param>
    /// <returns>The follower's exit code.</returns>
    class function Follow(pFx: TT4e6Fx; const pPlanFile: string; pCycle: Integer; const pRoot: string; out pOut: string): Integer;
    /// <summary>Copies the .pas / .dpr / .dproj files of a fixture folder (Copy-Tree of the runners).</summary>
    /// <param name="pFrom">Source folder.</param>
    /// <param name="pTo">Destination folder (created).</param>
    class procedure CopyTree(const pFrom, pTo: string);
    /// <summary>Set-Text: ASCII with CRLF line ends.</summary>
    /// <param name="pPath">File.</param>
    /// <param name="pText">Text (LF or CRLF).</param>
    class procedure SetText(const pPath, pText: string);
    /// <summary>Edit-File: replaces pOld by pNew (LF patterns) in a file and writes it back with CRLF.</summary>
    /// <param name="pPath">File.</param>
    /// <param name="pOld">Old text (LF).</param>
    /// <param name="pNew">New text (LF).</param>
    /// <returns>True when the text changed.</returns>
    class function EditFile(const pPath, pOld, pNew: string): Boolean;
    /// <summary>Writes the plan text to a file (UTF-8) so the follower can read it.</summary>
    /// <param name="pPath">File.</param>
    /// <param name="pText">Text.</param>
    class procedure SavePlan(const pPath, pText: string);
    /// <summary>The runner SKIP text when RAD Studio or the platform library DB is missing.</summary>
    /// <returns>An empty string when both are present.</returns>
    class function SkipReason: string;
    /// <summary>Get-Refusal of the runners: the first `refused:` line of a plan, cut to 300 characters.</summary>
    /// <param name="pPlan">Plan text.</param>
    /// <returns>The line, or an empty string.</returns>
    class function RefusalLine(const pPlan: string): string;
    /// <summary>The last lines of a text joined with " | " (Select-Object -Last n).</summary>
    /// <param name="pText">Text.</param>
    /// <param name="pCount">Number of lines.</param>
    /// <returns>The joined lines.</returns>
    class function TailLines(const pText: string; pCount: Integer): string;
    /// <summary>The New-Tree dproj of the lab runners: tests\fixtures\cyclefix\r1extend\R1Extend.dproj renamed, with its own GUID and DCCReferences.</summary>
    /// <param name="pDir">Tree folder.</param>
    /// <param name="pName">Project name (the dproj, and the exe, base name).</param>
    /// <param name="pGuid">Project GUID.</param>
    /// <param name="pUnits">Unit names of the DCCReference list.</param>
    class procedure WriteLabDproj(const pDir, pName, pGuid: string; const pUnits: array of string);
    /// <summary>Edit-File of the lab runners: the edit MUST apply.</summary>
    /// <param name="pPath">File.</param>
    /// <param name="pOld">Old text (LF).</param>
    /// <param name="pNew">New text (LF).</param>
    /// <exception cref="EAgFixture">Raised when the text did not change.</exception>
    class procedure MustEdit(const pPath, pOld, pNew: string);
    /// <summary>Indexes a project into the fixture and returns `cycles --plan` stdout (the Get-Plan of the runners).</summary>
    /// <param name="pFx">Scratch fixture.</param>
    /// <param name="pDproj">Project.</param>
    /// <param name="pTag">DB tag.</param>
    /// <param name="pLib">--library-db value.</param>
    /// <returns>The plan text.</returns>
    class function Plan(pFx: TT4e6Fx; const pDproj, pTag, pLib: string): string;
    /// <summary>Indexes a project and runs `cycles --fix --apply --no-backup --build-timeout 600 --cycle 1` through the dcc gate (Invoke-Apply).</summary>
    /// <param name="pFx">Scratch fixture.</param>
    /// <param name="pDproj">Project.</param>
    /// <param name="pTag">DB tag.</param>
    /// <param name="pLib">--library-db value.</param>
    /// <param name="pExit">Engine exit code.</param>
    /// <param name="pOut">stdout + stderr.</param>
    class procedure Apply(pFx: TT4e6Fx; const pDproj, pTag, pLib: string; out pExit: Integer; out pOut: string);
    /// <summary>Indexes a project and returns the merged text of `cycles --db` (Get-CyclesText).</summary>
    /// <param name="pFx">Scratch fixture.</param>
    /// <param name="pDproj">Project.</param>
    /// <param name="pTag">DB tag.</param>
    /// <param name="pLibNone">True: stdout only with --library-db none; False: stdout and stderr merged, default library.</param>
    /// <returns>The text.</returns>
    class function CyclesText(pFx: TT4e6Fx; const pDproj, pTag: string; pLibNone: Boolean): string;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T170ag.Common;

const
  MAX_REFUSAL = 300;
  ERR_RX = '(?m)^.*\b(error|fatal) [EF]\d{4}\b.*$';

class function TAgDcc.Build(pFx: TT4e6Fx; const pDproj: string; out pErrors: string): Boolean;
begin
  var Dir: string:= TPath.GetDirectoryName(pDproj);
  var R: TDLProcResult:= TT4e6.GatedBat(pFx.P('bat-' + TPath.GetFileName(Dir)), ['cd /d "' + Dir + '"',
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
    Result:= TRegEx.IsMatch(Text, 'BUILD_EXITCODE=0') and (Errs.Count = 0);
  finally
    Errs.Free;
  end;
end;

class function TAgDcc.ProgramOut(const pDproj: string): string;
begin
  Result:= ProgramOut(pDproj, '');
end;

class function TAgDcc.ProgramOut(const pDproj, pExeName: string): string;
begin
  var Name: string:= pExeName;
  if Name = '' then
    Name:= TPath.GetFileNameWithoutExtension(pDproj);
  var Exe: string:= TPath.Combine(TPath.GetDirectoryName(pDproj), 'Win64\Debug\' + Name + '.exe');
  if not TFile.Exists(Exe) then
    Exit(AG_NO_EXE);
  Result:= TDLProcess.Run(Exe, [], TPath.GetDirectoryName(Exe)).StdOut;
end;

class function TAgDcc.Follow(pFx: TT4e6Fx; const pPlanFile: string; pCycle: Integer; const pRoot: string;
  out pOut: string): Integer;
begin
  var Fo: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tools\follow-cycle-plan.ps1'),
    '-PlanFile', pPlanFile, '-Cycle', IntToStr(pCycle), '-Root', pRoot], pFx.Work);
  pOut:= TRegEx.Replace(Fo.Both.Trim, '\r?\n', ' | ');
  Result:= Fo.ExitCode;
end;

class procedure TAgDcc.CopyTree(const pFrom, pTo: string);
begin
  TDirectory.CreateDirectory(pTo);
  for var F: string in TDirectory.GetFiles(pFrom) do
  begin
    var Ext: string:= LowerCase(TPath.GetExtension(F));
    if (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dproj') then
      TFile.Copy(F, TPath.Combine(pTo, TPath.GetFileName(F)), True);
  end;
end;

class procedure TAgDcc.SetText(const pPath, pText: string);
begin
  TFile.WriteAllBytes(pPath, TEncoding.ASCII.GetBytes(pText.Replace(#13#10, #10).Replace(#10, #13#10)));
end;

class function TAgDcc.EditFile(const pPath, pOld, pNew: string): Boolean;
begin
  var T: string:= TFile.ReadAllText(pPath).Replace(#13#10, #10);
  var N: string:= T.Replace(pOld, pNew);
  SetText(pPath, N);
  Result:= N <> T;
end;

class procedure TAgDcc.SavePlan(const pPath, pText: string);
begin
  TFile.WriteAllBytes(pPath, TEncoding.UTF8.GetBytes(pText));
end;

class procedure TAgDcc.WriteLabDproj(const pDir, pName, pGuid: string; const pUnits: array of string);
begin
  var Pj: string:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\cyclefix\r1extend\R1Extend.dproj'));
  Pj:= Pj.Replace('R1Extend', pName).Replace('{5A1C7E94-2B6D-4F03-8C9A-7E3B1D0F2A85}', pGuid);
  Pj:= TRegEx.Replace(Pj, '(?m)^\s*<DCCReference Include="[^"]+"/>\r?\n', '');
  var Refs: string:= '';
  for var U: string in pUnits do
  begin
    if Refs <> '' then
      Refs:= Refs + #13#10'        ';  // dl:ok concat-in-loop@3c01 -- TESTCONVAG: a handful of short fixture lines (at most 8 iterations), no performance concern
    Refs:= Refs + '<DCCReference Include="' + U + '.pas"/>';
  end;
  Pj:= Pj.Replace('</DelphiCompile>', '</DelphiCompile>'#13#10'        ' + Refs);
  SetText(TPath.Combine(pDir, pName + '.dproj'), Pj);
end;

class procedure TAgDcc.MustEdit(const pPath, pOld, pNew: string);
begin
  if not EditFile(pPath, pOld, pNew) then
    raise EAgFixture.Create('fixture edit did not apply in ' + pPath + ' : ' + pOld);
end;

class function TAgDcc.Plan(pFx: TT4e6Fx; const pDproj, pTag, pLib: string): string;
begin
  var Db: string:= pFx.P(pTag + '.sqlite');
  pFx.IndexProject(pDproj, Db);
  pFx.OutOnly:= True;
  Result:= pFx.Run(['cycles', '--db', Db, '--plan', '--library-db', pLib]).Out;
end;

class procedure TAgDcc.Apply(pFx: TT4e6Fx; const pDproj, pTag, pLib: string; out pExit: Integer; out pOut: string);
begin
  var Db: string:= pFx.P(pTag + '.sqlite');
  pFx.IndexProject(pDproj, Db);
  var R: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['cycles', '--fix', '--apply', '--no-backup', '--build-timeout', '600',
    '--cycle', '1', '--project', pDproj, '--db', Db, '--library-db', pLib], pFx.Work);
  pExit:= R.ExitCode;
  pOut:= R.StdOut + R.StdErr;
end;

class function TAgDcc.CyclesText(pFx: TT4e6Fx; const pDproj, pTag: string; pLibNone: Boolean): string;
begin
  var Db: string:= pFx.P(pTag + '.sqlite');
  pFx.IndexProject(pDproj, Db);
  pFx.OutOnly:= pLibNone;
  if pLibNone then
    Result:= pFx.Run(['cycles', '--db', Db, '--library-db', 'none']).Out
  else
    Result:= pFx.Run(['cycles', '--db', Db]).Out;
  pFx.OutOnly:= False;
end;

class function TAgDcc.SkipReason: string;
begin
  Result:= '';
  if not TT4eDcc.Available then
    Result:= 'SKIP: RAD Studio not installed'
  else if not TFile.Exists(AG_LIBRARY_WIN64) then
    Result:= 'SKIP: no platform library DB at ' + AG_LIBRARY_WIN64;
end;

class function TAgDcc.RefusalLine(const pPlan: string): string;
begin
  Result:= TAg.Line(pPlan, 'refused:');
  if Length(Result) > MAX_REFUSAL then
    Result:= Copy(Result, 1, MAX_REFUSAL);
end;

class function TAgDcc.TailLines(const pText: string; pCount: Integer): string;
begin
  var Parts: TArray<string>:= TAg.Lf(pText.Trim).Split([#10]);
  var From: Integer:= Length(Parts) - pCount;
  if From < 0 then
    From:= 0;
  Result:= string.Join(' | ', Copy(Parts, From, pCount));
end;

end.
