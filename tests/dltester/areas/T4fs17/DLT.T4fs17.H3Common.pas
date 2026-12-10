unit DLT.T4fs17.H3Common;

/// <summary>Shared helpers of the S17 helper-3 twins (run_v156_CHB2, run_v156_FIX2B): the `ask` verb with its --out-root, the newest meta.json / graph file under an out-root and the integer members of the emitter object.</summary>
/// <remarks>Pure helpers over scratch folders and parsed JSON; every engine call is spawned against the private engine. Category T4fs17.</remarks>

interface

uses
  System.JSON,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Static helpers shared by the S17 helper-3 twins.</summary>
  TT17H3 = class
  public
    /// <summary>Runs `ask question --target target --db db --plain --out-root out [more]` (stdout and stderr merged, as the runners' Run-Engine does).</summary>
    /// <param name="pFx">The scratch folder (working directory of the call).</param>
    /// <param name="pQuestion">The question id.</param>
    /// <param name="pTarget">The --target value.</param>
    /// <param name="pDb">The scratch index DB.</param>
    /// <param name="pOut">The --out-root folder.</param>
    /// <param name="pMore">Extra arguments.</param>
    /// <returns>The process result.</returns>
    class function Ask(pFx: TC4Fx; const pQuestion, pTarget, pDb, pOut: string; const pMore: array of string): TDLProcResult;
    /// <summary>The newest file of a name pattern anywhere under a folder (by last write time).</summary>
    /// <param name="pDir">The folder.</param>
    /// <param name="pMask">The file mask.</param>
    /// <returns>The path, or '' when there is none.</returns>
    class function Newest(const pDir, pMask: string): string;
    /// <summary>The parsed newest meta.json under an out-root.</summary>
    /// <param name="pOut">The out-root.</param>
    /// <returns>The parsed document (the caller frees it); nil when there is none.</returns>
    class function MetaOf(const pOut: string): TJSONValue;
    /// <summary>The content of the newest *.dot under an out-root.</summary>
    /// <param name="pOut">The out-root.</param>
    /// <param name="pMask">The mask (*.dot, graph.dot).</param>
    /// <returns>The text, or '' when there is none.</returns>
    class function DotText(const pOut, pMask: string): string;
    /// <summary>An integer member of a JSON object, -1 when absent or not a number.</summary>
    /// <param name="pO">The object (may be nil).</param>
    /// <param name="pKey">The member.</param>
    /// <returns>The value.</returns>
    class function IntOf(pO: TJSONValue; const pKey: string): Integer;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Types,
  DLT.T3s1.Common,
  DLT.T4f.Common;

class function TT17H3.Ask(pFx: TC4Fx; const pQuestion, pTarget, pDb, pOut: string; const pMore: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['ask', pQuestion, '--target', pTarget, '--db', TT4fDb.Guard(pDb), '--plain', '--out-root', pOut];
  for var S: string in pMore do
    A:= A + [S];
  Result:= TT3.Go(pFx, A);
end;

class function TT17H3.Newest(const pDir, pMask: string): string;
begin
  Result:= '';
  if not TDirectory.Exists(pDir) then
    Exit;
  var Best: TDateTime:= 0;
  for var F: string in TDirectory.GetFiles(pDir, pMask, TSearchOption.soAllDirectories) do
  begin
    var T: TDateTime:= TFile.GetLastWriteTime(F);
    if (Result = '') or (T >= Best) then
    begin
      Result:= F;
      Best:= T;
    end;
  end;
end;

class function TT17H3.MetaOf(const pOut: string): TJSONValue;
begin
  Result:= nil;
  var M: string:= Newest(pOut, 'meta.json');
  if M <> '' then
    Result:= TJSONObject.ParseJSONValue(TFile.ReadAllText(M));
end;

class function TT17H3.DotText(const pOut, pMask: string): string;
begin
  var D: string:= Newest(pOut, pMask);
  Result:= (if D = '' then '' else TFile.ReadAllText(D));
end;

class function TT17H3.IntOf(pO: TJSONValue; const pKey: string): Integer;
begin
  Result:= -1;
  var V: TJSONValue:= (if pO = nil then nil else pO.FindValue(pKey));
  if V is TJSONNumber then
    Result:= TJSONNumber(V).AsInt;
end;

end.
