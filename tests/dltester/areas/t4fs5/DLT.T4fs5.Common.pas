unit DLT.T4fs5.Common;

/// <summary>Shared helpers of the t4fs5 twins (DTEST4F slice 5, 1.68/1.69): runner-style JSON extraction and position lists.</summary>
/// <remarks>Pure functions over text and parsed JSON; no process, no file. Category t4fs5.</remarks>

interface

uses
  System.JSON,
  DLT.T2c4.Common,
  DLT.T4f.Common;

type
  /// <summary>Static helpers shared by the t4fs5 twins.</summary>
  TT4s5 = class
  public
    /// <summary>The runners' "Substring(IndexOf('{')) .. LastIndexOf('}')" JSON cut of a CLI output, parsed.</summary>
    /// <param name="pRaw">The CLI output.</param>
    /// <returns>The parsed value (the caller frees it); nil when no object is found.</returns>
    class function CutJson(const pRaw: string): TJSONValue;
    /// <summary>The runners' Pos: file:line:col of every element of a JSON array member, joined by '|'.</summary>
    /// <param name="pO">The object holding the array (may be nil).</param>
    /// <param name="pKey">The array member.</param>
    /// <returns>The joined positions ('' when absent).</returns>
    class function PosList(pO: TJSONValue; const pKey: string): string;
    /// <summary>The element count of a JSON array member (0 when absent).</summary>
    /// <param name="pO">The object (may be nil).</param>
    /// <param name="pKey">The member.</param>
    /// <returns>The count.</returns>
    class function Cnt(pO: TJSONValue; const pKey: string): Integer;
    /// <summary>The 1-based start lines of the Locations in the answer of request pId.</summary>
    /// <param name="pR">The session result.</param>
    /// <param name="pId">The request id.</param>
    /// <returns>The lines (empty when the answer is not an array).</returns>
    class function RowLines(pR: TT4fRpcResult; pId: Integer): TArray<Integer>;
    /// <summary>The largest number of entries sharing one value (0 when empty).</summary>
    /// <param name="pLines">The values.</param>
    /// <returns>The maximum multiplicity.</returns>
    class function MaxPerLine(const pLines: TArray<Integer>): Integer;
    /// <summary>The sorted distinct values, ','-joined.</summary>
    /// <param name="pLines">The values.</param>
    /// <returns>The joined text.</returns>
    class function UniqueJoin(const pLines: TArray<Integer>): string;
    /// <summary>The values in order, ','-joined.</summary>
    /// <param name="pLines">The values.</param>
    /// <returns>The joined text.</returns>
    class function Joined(const pLines: TArray<Integer>): string;
    /// <summary>The BK-SCOPEUI / FUSCOPE fixture: TAlpha.Run (called once) and TBeta.Run (called twice) as member calls in one .dpr project, indexed into a scratch DB.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pLineA">Out: the 1-based line of the A.Run call in uMain.pas.</param>
    /// <param name="pDb">Out: the scratch project DB.</param>
    /// <returns>The uMain.pas path.</returns>
    /// <exception cref="Exception">The fixture did not index.</exception>
    class function ScopeFixture(pFx: TC4Fx; out pLineA: Integer; out pDb: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4fs1.Common;

class function TT4s5.CutJson(const pRaw: string): TJSONValue;
begin
  Result:= nil;
  var A: Integer:= pRaw.IndexOf('{');
  var B: Integer:= pRaw.LastIndexOf('}');
  if (A >= 0) and (B > A) then
    Result:= TJSONObject.ParseJSONValue(pRaw.Substring(A, B - A + 1));
end;

class function TT4s5.PosList(pO: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  for var V: TJSONValue in TT4s1.Arr(pO, pKey) do
    Result:= Result + (if Result = '' then '' else '|') + TT4s1.Str(V, 'file') + ':' + TT4s1.Str(V, 'line') + ':' + TT4s1.Str(V, 'col');
end;

class function TT4s5.Cnt(pO: TJSONValue; const pKey: string): Integer;
begin
  Result:= Length(TT4s1.Arr(pO, pKey));
end;


class function TT4s5.RowLines(pR: TT4fRpcResult; pId: Integer): TArray<Integer>;
begin
  Result:= nil;
  var V: TJSONValue:= pR.ResultOf(pId);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + [StrToIntDef(TT4s1.Str(E, 'range.start.line'), -2) + 1];
end;

class function TT4s5.MaxPerLine(const pLines: TArray<Integer>): Integer;
begin
  Result:= 0;
  for var L: Integer in pLines do
  begin
    var N: Integer:= 0;
    for var M: Integer in pLines do
      if M = L then
        Inc(N);
    if N > Result then
      Result:= N;
  end;
end;

class function TT4s5.UniqueJoin(const pLines: TArray<Integer>): string;
begin
  var L: TList<Integer>:= TList<Integer>.Create;
  try
    for var N: Integer in pLines do
      if not L.Contains(N) then
        L.Add(N);
    L.Sort;
    Result:= Joined(L.ToArray);
  finally
    L.Free;
  end;
end;

class function TT4s5.Joined(const pLines: TArray<Integer>): string;
begin
  Result:= '';
  for var N: Integer in pLines do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(N);
end;

function ClassUnit(const pUnit, pCls: string): string;
begin
  Result:= 'unit ' + pUnit + ';'#10'interface'#10'type'#10'  ' + pCls + ' = class'#10'  public'#10'    procedure Run;'#10'  end;'#10'implementation'#10'procedure ' + pCls +
    '.Run;'#10'begin'#10'end;'#10'end.'#10;
end;

class function TT4s5.ScopeFixture(pFx: TC4Fx; out pLineA: Integer; out pDb: string): string;
begin
  pFx.Put('one\uAlpha.pas', ClassUnit('uAlpha', 'TAlpha'));
  pFx.Put('one\uBeta.pas', ClassUnit('uBeta', 'TBeta'));
  const MainText = 'unit uMain;'#10'interface'#10'uses uAlpha, uBeta;'#10'procedure Go;'#10'implementation'#10'procedure Go;'#10'var'#10'  A: TAlpha;'#10'  B: TBeta;'#10'begin'#10 +
    '  A := TAlpha.Create;'#10'  B := TBeta.Create;'#10'  A.Run;'#10'  B.Run;'#10'  B.Run;'#10'end;'#10'end.'#10;
  pFx.Put('one\uMain.pas', MainText);
  pLineA:= TT4s1.LineOf(MainText, '  A.Run;');
  pFx.Put('one\AppOne.dpr', 'program AppOne;'#10'uses uAlpha in ''uAlpha.pas'', uBeta in ''uBeta.pas'', uMain in ''uMain.pas'';'#10'begin'#10'end.'#10);
  pDb:= pFx.P('one\_D-RAG\AppOne.sqlite');
  var Ix: TDLProcResult:= TT3.Go(pFx, ['index', '--project', pFx.P('one\AppOne.dpr'), '--db', TT4fDb.Guard(pDb)]);
  if Ix.ExitCode <> 0 then
    raise EInvalidOpException.Create('fixture did not index: ' + Ix.Both.Substring(0, 200));
  Result:= pFx.P('one\uMain.pas');
end;
end.
