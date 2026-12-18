unit DLT.T170ba.Common;

/// <summary>Shared helpers of the t170ba twins (TESTCONVBA, 1.70): the three lsp context runners read hover answers, showMessage texts and
/// draglint/context notifications out of one parsed lsp session the same way.</summary>
/// <remarks>Pure functions over a TT4fRpcResult (owned by the caller); nothing here spawns a process or touches a database. Category t170ba.</remarks>

interface

uses
  System.JSON,
  DLT.T4f.Common;

type
  /// <summary>Readers of one parsed lsp session (the runners' Session() result fields).</summary>
  TBA = class
  public
    /// <summary>The URI the runners build: file:/// plus the path with every backslash turned into a slash (no escaping).</summary>
    /// <param name="pPath">An absolute Windows path.</param>
    /// <returns>The URI.</returns>
    class function Uri(const pPath: string): string;
    /// <summary>The 0-based position of the LAST line of pFile that contains pNeedle, character = index + 1 (the runners' Pos).</summary>
    /// <param name="pFile">Absolute path of the document.</param>
    /// <param name="pNeedle">Text to find.</param>
    /// <param name="pLine">The line.</param>
    /// <param name="pChar">The character.</param>
    /// <exception cref="EInOutError">The needle is on no line.</exception>
    class procedure Pos(const pFile, pNeedle: string; out pLine, pChar: Integer);
    /// <summary>The hover answer of request pId: result.contents.value.</summary>
    /// <param name="pRes">The parsed session.</param>
    /// <param name="pId">The request id.</param>
    /// <param name="pAnswered">False when no reply arrived or its result is null (the runners' $null).</param>
    /// <returns>The hover text; '' when not answered.</returns>
    class function HoverValue(pRes: TT4fRpcResult; pId: Integer; out pAnswered: Boolean): string;
    /// <summary>The texts of the window/showMessage notifications, in order.</summary>
    /// <param name="pRes">The parsed session.</param>
    /// <returns>The messages.</returns>
    class function Messages(pRes: TT4fRpcResult): TArray<string>;
    /// <summary>How many of the messages match pPattern (case-insensitive regex, PowerShell -match).</summary>
    /// <param name="pMessages">The message texts.</param>
    /// <param name="pPattern">A regex.</param>
    /// <returns>The count.</returns>
    class function CountMatching(const pMessages: TArray<string>; const pPattern: string): Integer;
    /// <summary>The "params" object of a notification.</summary>
    /// <param name="pMsg">A message.</param>
    /// <returns>The params object, or nil.</returns>
    class function Prm(pMsg: TJSONObject): TJSONObject;
    /// <summary>A string member of the params of a notification.</summary>
    /// <param name="pMsg">A message.</param>
    /// <param name="pName">The member name.</param>
    /// <returns>The value; '' when absent or not a string.</returns>
    class function PStr(pMsg: TJSONObject; const pName: string): string;
    /// <summary>The draglint/context notifications (all uris, or only pUri when it is not empty).</summary>
    /// <param name="pRes">The parsed session.</param>
    /// <param name="pUri">The document uri; '' = every notification.</param>
    /// <returns>The notifications in order (owned by pRes).</returns>
    class function Contexts(pRes: TT4fRpcResult; const pUri: string): TArray<TJSONObject>;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions;

class function TBA.Uri(const pPath: string): string;
begin
  Result:= 'file:///' + pPath.Replace('\', '/');
end;

class procedure TBA.Pos(const pFile, pNeedle: string; out pLine, pChar: Integer);
begin
  var Ls: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= High(Ls) downto 0 do
  begin
    var C: Integer:= Ls[I].IndexOf(pNeedle);
    if C >= 0 then
    begin
      pLine:= I;
      pChar:= C + 1;
      Exit;
    end;
  end;
  raise EInOutError.Create('needle ' + pNeedle + ' not in ' + pFile);
end;

class function TBA.HoverValue(pRes: TT4fRpcResult; pId: Integer; out pAnswered: Boolean): string;
begin
  Result:= '';
  pAnswered:= False;
  var Resp: TJSONObject:= pRes.Response(pId);
  if Resp = nil then Exit;
  var Rs: TJSONValue:= Resp.GetValue('result');
  if Rs is not TJSONObject then Exit;
  pAnswered:= True;
  var Cn: TJSONValue:= TJSONObject(Rs).GetValue('contents');
  if Cn is TJSONObject then
    Result:= TJSONObject(Cn).GetValue<string>('value', '');
end;

class function TBA.Messages(pRes: TT4fRpcResult): TArray<string>;
begin
  Result:= nil;
  for var N: TJSONObject in pRes.Notifications('window/showMessage') do
    Result:= Result + [PStr(N, 'message')];
end;

class function TBA.CountMatching(const pMessages: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var M: string in pMessages do
    if TRegEx.IsMatch(M, pPattern, [roIgnoreCase]) then
      Inc(Result);
end;

class function TBA.Prm(pMsg: TJSONObject): TJSONObject;
begin
  Result:= nil;
  var V: TJSONValue:= pMsg.GetValue('params');
  if V is TJSONObject then
    Result:= TJSONObject(V);
end;

class function TBA.PStr(pMsg: TJSONObject; const pName: string): string;
begin
  Result:= '';
  var P: TJSONObject:= Prm(pMsg);
  if P <> nil then
    Result:= P.GetValue<string>(pName, '');
end;

class function TBA.Contexts(pRes: TT4fRpcResult; const pUri: string): TArray<TJSONObject>;
begin
  Result:= nil;
  for var N: TJSONObject in pRes.Notifications('draglint/context') do
    if (pUri = '') or (PStr(N, 'uri') = pUri) then
      Result:= Result + [N];
end;

end.
