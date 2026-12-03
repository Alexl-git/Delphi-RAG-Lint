unit DLT.D2b3.Util;

/// <summary>Helpers shared by the d2b3 twins (tests\autotest doc runners, DTEST2b helper 3).</summary>
/// <remarks>Builds on DLT.Doc1.Util (TD1). Every engine verb except index runs in a SPAWNED process.</remarks>

interface

type
  /// <summary>Static helpers for the d2b3 twins.</summary>
  TD2b3 = class
  public
    /// <summary>Stages a lib\ and proj\ folder pair with the given files, indexes both with --library-db none.</summary>
    /// <param name="pTag">Readable tag.</param>
    /// <param name="pLib">Alternating file name / text pairs for lib\.</param>
    /// <param name="pProj">Alternating file name / text pairs for proj\.</param>
    /// <param name="pLibDb">Out: the library database path.</param>
    /// <param name="pProjDb">Out: the project database path.</param>
    /// <returns>The work folder (caller drops it with TDLWorkDir.Drop).</returns>
    class function StageLibProj(const pTag: string; const pLib, pProj: array of string; out pLibDb, pProjDb: string): string;
    /// <summary>Names of the routines whose doc-drift finding says "never raises" (lint-all --rule doc-drift --library-db).</summary>
    /// <param name="pProjDb">Project database.</param>
    /// <param name="pLibArg">Value for --library-db (a database path or 'none').</param>
    /// <param name="pWork">Working directory.</param>
    /// <returns>The routine names, comma-joined with a leading and trailing comma (use Has).</returns>
    class function NeverRaisedIn(const pProjDb, pLibArg, pWork: string): string;
    /// <summary>Repeats a format over 1..pCount and concatenates the results.</summary>
    /// <param name="pFormat">Format string with one integer argument.</param>
    /// <param name="pCount">Number of repetitions.</param>
    /// <returns>The concatenated text.</returns>
    class function Rows(const pFormat: string; pCount: Integer): string;
    /// <summary>Whether a NeverRaisedIn result holds a routine name.</summary>
    /// <param name="pSet">A NeverRaisedIn result.</param>
    /// <param name="pName">Routine name.</param>
    /// <returns>True when present.</returns>
    class function Has(const pSet, pName: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Character,
  DLT.Doc1.Util,
  DLT.Engine;

class function TD2b3.StageLibProj(const pTag: string; const pLib, pProj: array of string; out pLibDb, pProjDb: string): string;
begin
  var Src: string;
  Result:= TD1.NewWork(pTag, Src);
  TDirectory.CreateDirectory(Result + '\lib');
  TDirectory.CreateDirectory(Result + '\proj');
  var I: Integer:= 0;
  while I < Length(pLib) do
  begin
    TD1.Put(Result + '\lib\' + pLib[I], pLib[I + 1]);
    Inc(I, 2);
  end;
  I:= 0;
  while I < Length(pProj) do
  begin
    TD1.Put(Result + '\proj\' + pProj[I], pProj[I + 1]);
    Inc(I, 2);
  end;
  pLibDb:= Result + '\lib.sqlite';
  pProjDb:= Result + '\proj.sqlite';
  TDLEngine.Run(['index', Result + '\lib', '--db', pLibDb, '--library-db', 'none'], Result);
  TDLEngine.Run(['index', Result + '\proj', '--db', pProjDb, '--library-db', 'none'], Result);
end;

class function TD2b3.NeverRaisedIn(const pProjDb, pLibArg, pWork: string): string;
begin
  Result:= ',';
  var Raw: string:= TD1.Spawn(['lint-all', '--db', pProjDb, '--rule', 'doc-drift', '--library-db', pLibArg, '--json'], pWork).StdOut;
  var A: Integer:= Raw.IndexOf('[');
  var B: Integer:= Raw.LastIndexOf(']');
  if (A < 0) or (B <= A) then Exit;
  var Arr: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(A, B - A + 1));
  try
    if Arr is not TJSONArray then Exit;
    for var E: TJSONValue in TJSONArray(Arr) do
    begin
      if not TD1.M(E.GetValue<string>('message', ''), 'never raises') then Continue;
      var Src: TArray<string>:= TD1.Lines(TD1.Get(E.GetValue<string>('file_path', '')));
      for var I: Integer:= E.GetValue<Integer>('start_line', 1) - 1 to High(Src) do
        if TD1.M(Src[I], '^procedure \w+') then
        begin
          var Name: string:= Src[I].Substring('procedure '.Length).Trim;
          var P: Integer:= 0;
          while (P < Name.Length) and (Name[P + 1].IsLetterOrDigit or (Name[P + 1] = '_')) do Inc(P);
          Result:= Result + Name.Substring(0, P) + ',';
          Break;
        end;
    end;
  finally
    Arr.Free;
  end;
end;

class function TD2b3.Rows(const pFormat: string; pCount: Integer): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  try
    for var I: Integer:= 1 to pCount do B.Append(Format(pFormat, [I]));
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;

class function TD2b3.Has(const pSet, pName: string): Boolean;
begin
  Result:= pSet.Contains(',' + pName + ',');
end;

end.
