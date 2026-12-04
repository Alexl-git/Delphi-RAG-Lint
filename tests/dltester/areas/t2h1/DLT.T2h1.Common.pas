unit DLT.T2h1.Common;

/// <summary>Shared helpers of the t2h1 twins (DTEST2h): one-column `sql --json` reads and an environment seam.</summary>
/// <remarks>Scratch folders come from TC4Fx (DLT.T2c4.Common, TDLWorkDir under the DLT.Temp run root). Every engine call runs in-process through TDLEngine, one at a time.</remarks>

interface

uses
  DLT.Engine,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>One finding of the JSON array of lint-all --json / lint --json, reduced to what the taint twins assert on.</summary>
  TFinding = record
    /// <summary>Rule id.</summary>
    Rule: string;
    /// <summary>File name without folder.</summary>
    FileName: string;
    /// <summary>First line.</summary>
    Line: Integer;
    /// <summary>First column.</summary>
    Col: Integer;
    /// <summary>Severity text.</summary>
    Severity: string;
    /// <summary>Message text.</summary>
    Message: string;
    /// <summary>Number of hops of the taint path (0 when the finding has none).</summary>
    PathCount: Integer;
    /// <summary>Notes of the path hops joined with ' > '.</summary>
    PathNotes: string;
    /// <summary>Routines of the path hops joined with ' > '.</summary>
    PathRoutines: string;
    /// <summary>Note of the first hop.</summary>
    FirstNote: string;
    /// <summary>Note of the last hop.</summary>
    LastNote: string;
    /// <summary>Line of the first hop (0 when none).</summary>
    FirstLine: Integer;
  end;

  /// <summary>Static helpers for the t2h1 twins.</summary>
  TT2h = class
  public
    /// <summary>Runs one engine verb in-process with the scratch folder (or pCwd) as working directory.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">The verb and its arguments.</param>
    /// <param name="pCwd">Working directory; empty means the scratch folder.</param>
    /// <returns>Exit code, stdout and stderr apart.</returns>
    class function Eng(pFx: TC4Fx; const pArgs: array of string; const pCwd: string = ''): TDLRunResult;
    /// <summary>Runs one engine verb as a CHILD process of the engine exe (one process per run), with the scratch folder (or pCwd) as working directory.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">The verb and its arguments.</param>
    /// <param name="pCwd">Working directory; empty means the scratch folder.</param>
    /// <returns>Exit code, stdout and stderr apart.</returns>
    /// <remarks>Needed where the engine keeps per-PROCESS state (a note printed once per process, caches across runs): an in-process run shares that state with every earlier run of the tester.</remarks>
    /// <exception cref="EFileNotFoundException">No engine exe resolves (the test fails, never passes vacuously).</exception>
    class function Child(pFx: TC4Fx; const pArgs: array of string; const pCwd: string = ''): TDLProcResult;
    /// <summary>Parses the JSON array of findings that follows the first [ of an engine output.</summary>
    /// <param name="pText">Engine stdout.</param>
    /// <returns>The findings; empty when no array parses.</returns>
    class function Findings(const pText: string): TArray<TFinding>;
    /// <summary>Counts the findings of a rule at a unit and line, and returns the first.</summary>
    /// <param name="pList">The findings.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pUnit">File name without folder.</param>
    /// <param name="pLine">Start line.</param>
    /// <param name="pFirst">The first match (default record when none).</param>
    /// <returns>The match count.</returns>
    class function At(const pList: TArray<TFinding>; const pRule, pUnit: string; pLine: Integer; out pFirst: TFinding): Integer;
    /// <summary>Counts the findings located in a unit.</summary>
    /// <param name="pList">The findings.</param>
    /// <param name="pUnit">File name without folder.</param>
    /// <returns>The count.</returns>
    class function InUnit(const pList: TArray<TFinding>; const pUnit: string): Integer;
    /// <summary>First column of every row of `sql --json --query` (SQL NULL reads as an empty string).</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDb">Database path.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <returns>The values; empty when the query failed or returned no rows.</returns>
    class function Col0(pFx: TC4Fx; const pDb, pQuery: string): TArray<string>;
    /// <summary>Every row of `sql --json --query` as text cells (SQL NULL reads as an empty string).</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDb">Database path.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <returns>The rows; empty when the query failed or returned no rows.</returns>
    class function Rows(pFx: TC4Fx; const pDb, pQuery: string): TArray<TArray<string>>;
    /// <summary>Sets (or, with an empty value, removes) an environment variable of this process.</summary>
    /// <param name="pName">Variable name.</param>
    /// <param name="pValue">Value; empty removes it.</param>
    class procedure SetEnv(const pName, pValue: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.Paths;

class function TT2h.Eng(pFx: TC4Fx; const pArgs: array of string; const pCwd: string): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, (if pCwd = '' then pFx.Work else pCwd));
end;

class function TT2h.Child(pFx: TC4Fx; const pArgs: array of string; const pCwd: string): TDLProcResult;
begin
  var Exe: string:= TDLPaths.EngineExe;
  if Exe = '' then
    raise EFileNotFoundException.Create('no engine exe: set DLTESTER_ENGINE_EXE');
  Result:= TDLProcess.Run(Exe, pArgs, (if pCwd = '' then pFx.Work else pCwd));
end;

class function TT2h.Findings(const pText: string): TArray<TFinding>;
begin
  Result:= nil;
  var B: Integer:= pText.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(B));
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
        if V is TJSONObject then
        begin
          var F: TFinding:= Default(TFinding);
          F.Rule:= C4Str(V, 'rule');
          F.FileName:= TPath.GetFileName(C4Str(V, 'file_path'));
          F.Line:= C4Int(V, 'start_line');
          F.Col:= C4Int(V, 'start_col');
          F.Severity:= C4Str(V, 'severity');
          F.Message:= C4Str(V, 'message');
          var P: TJSONValue:= TJSONObject(V).GetValue('path');
          if P is TJSONArray then
            for var H: TJSONValue in TJSONArray(P) do
            begin
              if F.PathCount = 0 then
              begin
                F.FirstNote:= C4Str(H, 'note');
                F.FirstLine:= C4Int(H, 'line');
              end;
              F.LastNote:= C4Str(H, 'note');
              F.PathNotes:= F.PathNotes + (if F.PathNotes = '' then '' else ' > ') + C4Str(H, 'note');
              F.PathRoutines:= F.PathRoutines + (if F.PathRoutines = '' then '' else ' > ') + C4Str(H, 'routine');
              Inc(F.PathCount);
            end;
          Result:= Result + [F];
        end;
  finally
    J.Free;
  end;
end;

class function TT2h.At(const pList: TArray<TFinding>; const pRule, pUnit: string; pLine: Integer; out pFirst: TFinding): Integer;
begin
  Result:= 0;
  pFirst:= Default(TFinding);
  for var F: TFinding in pList do
    if (F.Rule = pRule) and SameText(F.FileName, pUnit) and (F.Line = pLine) then
    begin
      if Result = 0 then
        pFirst:= F;
      Inc(Result);
    end;
end;

class function TT2h.InUnit(const pList: TArray<TFinding>; const pUnit: string): Integer;
begin
  Result:= 0;
  for var F: TFinding in pList do
    if SameText(F.FileName, pUnit) then
      Inc(Result);
end;

class function TT2h.Col0(pFx: TC4Fx; const pDb, pQuery: string): TArray<string>;
begin
  Result:= nil;
  var WasOnly: Boolean:= pFx.OutOnly;
  pFx.OutOnly:= True;
  try
    var R: TC4Res:= pFx.Run(['sql', '--db', pDb, '--query', pQuery, '--json']);
    var Rows: TJSONValue:= (if R.J is TJSONObject then TJSONObject(R.J).GetValue('rows') else nil);
    if Rows is TJSONArray then
      for var Row: TJSONValue in TJSONArray(Rows) do
        if (Row is TJSONArray) and (TJSONArray(Row).Count > 0) then
        begin
          var V: TJSONValue:= TJSONArray(Row).Items[0];
          Result:= Result + [(if (V = nil) or (V is TJSONNull) then '' else V.Value)];
        end;
  finally
    pFx.OutOnly:= WasOnly;
  end;
end;

class function TT2h.Rows(pFx: TC4Fx; const pDb, pQuery: string): TArray<TArray<string>>;
begin
  Result:= nil;
  var WasOnly: Boolean:= pFx.OutOnly;
  pFx.OutOnly:= True;
  try
    var R: TC4Res:= pFx.Run(['sql', '--db', pDb, '--query', pQuery, '--json']);
    var Arr: TJSONValue:= (if R.J is TJSONObject then TJSONObject(R.J).GetValue('rows') else nil);
    if Arr is TJSONArray then
      for var Row: TJSONValue in TJSONArray(Arr) do
        if Row is TJSONArray then
        begin
          var Cells: TArray<string>:= nil;
          for var V: TJSONValue in TJSONArray(Row) do
            Cells:= Cells + [(if (V = nil) or (V is TJSONNull) then '' else V.Value)];
          Result:= Result + [Cells];
        end;
  finally
    pFx.OutOnly:= WasOnly;
  end;
end;

class procedure TT2h.SetEnv(const pName, pValue: string);
begin
  if pValue = '' then
    SetEnvironmentVariable(PChar(pName), nil)
  else
    SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

end.
