unit DLT.T210c14.Common;

/// <summary>Shared build-and-run step of the t210c14 twins: a test .dpr under tests\ that prints one "[PASS] name" or
/// "[FAIL] name" line per check, built with the gated dcc64 and the engine source folders on -U.</summary>
/// <remarks>Mirrors the build half of run_forin_site.ps1 / run_forward_stub_pairing.ps1 (dcc64 -B, -U = the CLI
/// project's source folders plus the tree-sitter binding, BUILD_EXITCODE=0 and no "Error:" in the log). The scratch
/// folder is a TT4e7Fx folder, dropped when the fixture ends.</remarks>

interface

uses
  DLT.T2c4.Common;

type
  /// <summary>Build-and-run helper for a harness .dpr that prints [PASS]/[FAIL] lines.</summary>
  TT210c14 = class
  public
    /// <summary>The ids of a twin: the build check, the harness checks in order, the exit-code check.</summary>
    /// <param name="pChecks">The harness check names, as the dpr prints them.</param>
    /// <returns>All ids.</returns>
    class function AllIds(const pChecks: array of string): TArray<string>;
    /// <summary>Builds tests\pDpr, runs it and records every id of pIds into pRec.</summary>
    /// <param name="pRec">Recorder; the caller owns it.</param>
    /// <param name="pIds">All ids of the twin (AllIds).</param>
    /// <param name="pDpr">File name of the harness under tests\.</param>
    /// <param name="pTag">Scratch folder tag.</param>
    /// <remarks>A failed build or a missing exe records every harness check as red ("not reached"), as the runner exits 2 there.</remarks>
    class procedure RunDpr(pRec: TC4Rec; const pIds: TArray<string>; const pDpr, pTag: string);
  end;

const
  /// <summary>Id of the build check.</summary>
  C_T210C14_BUILD = 'harness builds (dcc64 -B, engine source folders on -U)';
  /// <summary>Id of the exit-code check.</summary>
  C_T210C14_EXIT = 'harness exit code 0 (PASS)';

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.T4e7.Common;

const
  TAIL_LINES = 8;
  PASS_MARK = '[PASS] ';
  FAIL_MARK = '[FAIL] ';
  SRC_DIRS: array[0..44] of string = (
    'ai', 'analysis', 'charts', 'cli', 'config', 'context', 'core', 'diagnostics', 'doc', 'forms', 'index',
    'lint', 'lsp', 'mcp', 'output', 'parser', 'pipemod', 'preprocess', 'project', 'query', 'refactor',
    'report', 'resolver', 'site', 'sql', 'storage', 'workspace', 'lint\fixers', 'lint\v151', 'lint\v152',
    'lint\v154', 'lint\v156', 'lint\v163', 'lint\v164', 'lint\v165', 'lint\v166', 'lint\v167', 'lint\v168',
    'lint\v169', 'lint\v171', 'lint\v200', 'lint\v210', 'lint\v220', 'lint\v280', 'lint\v312');

class function TT210c14.AllIds(const pChecks: array of string): TArray<string>;
begin
  SetLength(Result, Length(pChecks) + 2);
  Result[0]:= C_T210C14_BUILD;
  for var I: Integer:= 0 to High(pChecks) do
    Result[I + 1]:= pChecks[I];
  Result[High(Result)]:= C_T210C14_EXIT;
end;

function SearchPath: string;
begin
  var Parts: TArray<string>:= [];
  for var D: string in SRC_DIRS do
    Parts:= Parts + [TDLPaths.Repo('src\' + D)];
  Parts:= Parts + [TDLPaths.Repo('third_party\delphi-tree-sitter')];
  Result:= string.Join(';', Parts);
end;

class procedure TT210c14.RunDpr(pRec: TC4Rec; const pIds: TArray<string>; const pDpr, pTag: string);
begin
  var Fx: TT4e7Fx:= TT4e7Fx.Create(pTag);
  try
    try
      var OutDir: string:= Fx.P('out');
      var B: TDLProcResult:= TT4e7.HarnessBuild(TDLPaths.Repo('tests'), pDpr, '-B -U"' + SearchPath + '"', OutDir);
      var BuildOk: Boolean:= TT4e7.BuildOk(B);
      pRec.Add(C_T210C14_BUILD, BuildOk, TT4e7.Tail(B.StdOut, TAIL_LINES));
      var Exe: string:= TPath.Combine(OutDir, TPath.GetFileNameWithoutExtension(pDpr) + '.exe');
      if not BuildOk or not TFile.Exists(Exe) then
      begin
        TT4e7.NotReached(pRec, pIds, pRec.Count, 'FATAL: harness exe not built (the runner exits 2)');
        Exit;
      end;
      var R: TDLProcResult:= TDLProcess.Run(Exe, [], OutDir);
      var Verdicts: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
      try
        for var L: string in TT4e7.Lines(R.Both) do
        begin
          var T: string:= L.Trim;
          if T.StartsWith(PASS_MARK) then
            Verdicts.AddOrSetValue(T.Substring(Length(PASS_MARK)), True)
          else if T.StartsWith(FAIL_MARK) then
            Verdicts.AddOrSetValue(T.Substring(Length(FAIL_MARK)).Split(['  '])[0], False);
        end;
        for var I: Integer:= 1 to High(pIds) - 1 do
        begin
          var Ok: Boolean;
          pRec.Add(pIds[I], Verdicts.TryGetValue(pIds[I], Ok) and Ok, 'harness said: ' + TT4e7.Tail(R.Both, TAIL_LINES));
        end;
      finally
        Verdicts.Free;
      end;
      pRec.Add(C_T210C14_EXIT, R.ExitCode = 0, 'exit code ' + IntToStr(R.ExitCode));
    except
      on E: Exception do
        TT4e7.NotReached(pRec, pIds, pRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

end.
