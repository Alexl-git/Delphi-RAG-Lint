unit DLT.Doc1.Util;

/// <summary>Helpers shared by the doc1 twins (tests\autodoc runners): staging, in-process engine calls,
/// regex matching with PowerShell -match semantics, doc-block extraction, doc-drift and lint-all JSON.</summary>
/// <remarks>Every engine verb runs in-process (TFX.Document); the spawn around the document-verb cache
/// defect was removed by 1.66 INPROC. One call at a time.</remarks>

interface

uses
  System.SysUtils,
  DLT.Process;

type
  /// <summary>One doc-drift finding row.</summary>
  TD1Drift = record
    /// <summary>Finding kind (ddXxx).</summary>
    Kind: string;
    /// <summary>The fixable flag.</summary>
    Fixable: Boolean;
    /// <summary>Detail message.</summary>
    Detail: string;
  end;

  /// <summary>One lint-all finding row.</summary>
  TD1Finding = record
    /// <summary>Rule id.</summary>
    Rule: string;
    /// <summary>1-based start line.</summary>
    Line: Integer;
    /// <summary>Message text.</summary>
    Message: string;
  end;

  /// <summary>Static helpers for the doc1 twins.</summary>
  TD1 = class  // dl:ok high-response@8e80 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  public
    /// <summary>Makes a scratch work folder with an empty src subfolder.</summary>
    /// <param name="pTag">Readable tag.</param>
    /// <param name="pSrc">Out: the src folder.</param>
    /// <returns>The work folder (caller drops it with TDLWorkDir.Drop).</returns>
    class function NewWork(const pTag: string; out pSrc: string): string;
    /// <summary>Copies every *.pas of a repo folder into a new scratch src folder.</summary>
    /// <param name="pTag">Readable tag.</param>
    /// <param name="pRepoDir">Repo-relative fixture folder.</param>
    /// <param name="pSrc">Out: the src folder.</param>
    /// <returns>The work folder.</returns>
    class function StageDir(const pTag, pRepoDir: string; out pSrc: string): string;
    /// <summary>Writes 7-bit ASCII text with CRLF line ends.</summary>
    /// <param name="pPath">Target file.</param>
    /// <param name="pText">Text with LF or CRLF line ends.</param>
    class procedure Put(const pPath, pText: string);
    /// <summary>Reads a file as text (ANSI).</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The text.</returns>
    class function Get(const pPath: string): string;
    /// <summary>Runs `index &lt;pSrc&gt; --db &lt;pDb&gt;` in-process.</summary>
    /// <param name="pSrc">Folder to index.</param>
    /// <param name="pDb">Database to create.</param>
    /// <param name="pWork">Working directory.</param>
    /// <returns>The engine exit code.</returns>
    class function Idx(const pSrc, pDb, pWork: string): Integer;
    /// <summary>Runs an engine verb in-process (TFX.Document; the name is historical).</summary>
    /// <param name="pArgs">Arguments after the exe.</param>
    /// <param name="pWork">Working directory.</param>
    /// <returns>Exit code, stdout, stderr.</returns>
    class function Spawn(const pArgs: array of string; const pWork: string): TDLProcResult;
    /// <summary>MD5 of a file as hex text.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The hash.</returns>
    class function Md5(const pPath: string): string;
    /// <summary>PowerShell -match: regular expression, case-insensitive.</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pPattern">Pattern.</param>
    /// <returns>True when it matches anywhere.</returns>
    class function M(const pText, pPattern: string): Boolean;
    /// <summary>PowerShell -cmatch: regular expression, case-sensitive.</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pPattern">Pattern.</param>
    /// <returns>True when it matches anywhere.</returns>
    class function MC(const pText, pPattern: string): Boolean;
    /// <summary>Splits text into lines on LF, dropping CR.</summary>
    /// <param name="pText">Text.</param>
    /// <returns>The lines.</returns>
    class function Lines(const pText: string): TArray<string>;
    /// <summary>The run of /// lines directly above the first line matching a declaration pattern.</summary>
    /// <param name="pLines">File lines.</param>
    /// <param name="pDeclPattern">Regex for the declaration line.</param>
    /// <returns>The block joined with LF; '' when no declaration or no block.</returns>
    class function BlockAbove(const pLines: TArray<string>; const pDeclPattern: string): string;
    /// <summary>The /// block above `procedure|function Name`.</summary>
    /// <param name="pText">Whole file text.</param>
    /// <param name="pName">Routine name.</param>
    /// <returns>The block joined with LF.</returns>
    class function DocBlock(const pText, pName: string): string;
    /// <summary>Runs `doc-drift --qname --db --json` and parses the object lines.</summary>
    /// <param name="pDb">Database.</param>
    /// <param name="pWork">Working directory.</param>
    /// <param name="pQname">Qualified name.</param>
    /// <returns>The findings.</returns>
    class function Drift(const pDb, pWork, pQname: string; const pLibDb: string = ''): TArray<TD1Drift>;
    /// <summary>Whether any row has a kind and fixable flag.</summary>
    /// <param name="pRows">Rows.</param>
    /// <param name="pKind">Kind.</param>
    /// <param name="pFixable">Fixable flag.</param>
    /// <returns>True when present.</returns>
    class function HasKind(const pRows: TArray<TD1Drift>; const pKind: string; pFixable: Boolean): Boolean;
    /// <summary>Whether no row has a kind.</summary>
    /// <param name="pRows">Rows.</param>
    /// <param name="pKind">Kind.</param>
    /// <returns>True when absent.</returns>
    class function LacksKind(const pRows: TArray<TD1Drift>; const pKind: string): Boolean;
    /// <summary>Runs `lint-all --db --json` and parses the array.</summary>
    /// <param name="pDb">Database.</param>
    /// <param name="pWork">Working directory.</param>
    /// <returns>The findings.</returns>
    class function Findings(const pDb, pWork: string): TArray<TD1Finding>;
    /// <summary>Collapses runs of whitespace to one space and trims.</summary>
    /// <param name="pText">Text.</param>
    /// <returns>The flat text.</returns>
    class function Flat(const pText: string): string;
    /// <summary>The first line of text matching a pattern.</summary>
    /// <param name="pText">Text.</param>
    /// <param name="pPattern">Regex (case-insensitive).</param>
    /// <returns>The line, '' when none.</returns>
    class function FirstLine(const pText, pPattern: string): string;
    /// <summary>One member of a JSON object as text.</summary>
    /// <param name="pText">JSON text holding an object.</param>
    /// <param name="pKey">Member name.</param>
    /// <returns>The string value, or true/false/number text; '' when the text is no object or lacks the member.</returns>
    class function JField(const pText, pKey: string): string;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.RegularExpressions,
  DLT.FX,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

class function TD1.NewWork(const pTag: string; out pSrc: string): string;
begin
  Result:= TDLWorkDir.New(pTag);
  pSrc:= TPath.Combine(Result, 'src');
  TDirectory.CreateDirectory(pSrc);
end;

class function TD1.StageDir(const pTag, pRepoDir: string; out pSrc: string): string;
begin
  Result:= NewWork(pTag, pSrc);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(pRepoDir), '*.pas') do
    TDLWorkDir.CopyInto(F, pSrc);
end;

class procedure TD1.Put(const pPath, pText: string);
begin
  TDLWorkDir.WriteAsciiCrlf(pPath, pText);
end;

class function TD1.Get(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.ANSI);
end;

class function TD1.Idx(const pSrc, pDb, pWork: string): Integer;
begin
  Result:= TFX.Index(pSrc, pDb, pWork).ExitCode;
end;

class function TD1.Spawn(const pArgs: array of string; const pWork: string): TDLProcResult;
begin
  Result:= TFX.Document(pArgs, pWork);
end;

class function TD1.Md5(const pPath: string): string;
begin
  Result:= THashMD5.GetHashStringFromFile(pPath);
end;

class function TD1.M(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TD1.MC(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

class function TD1.Lines(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13, '').Split([#10]);
end;

class function TD1.BlockAbove(const pLines: TArray<string>; const pDeclPattern: string): string;
begin
  Result:= '';
  var D: Integer:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if M(pLines[I], pDeclPattern) then
    begin
      D:= I;
      Break;
    end;
  if D < 0 then Exit;
  var J: Integer:= D - 1;
  while (J >= 0) and pLines[J].TrimLeft.StartsWith('///') do
  begin
    Result:= pLines[J] + (if Result = '' then '' else #10 + Result);
    Dec(J);
  end;
end;

class function TD1.DocBlock(const pText, pName: string): string;
begin
  Result:= BlockAbove(Lines(pText), '^\s*(procedure|function)\s+' + pName + '\b');
end;

class function TD1.Drift(const pDb, pWork, pQname, pLibDb: string): TArray<TD1Drift>;
begin
  Result:= nil;
  var Args: TArray<string>:= ['doc-drift', '--qname', pQname, '--db', pDb, '--json'];
  if pLibDb <> '' then Args:= Args + ['--library-db', pLibDb];
  var R: TDLProcResult:= Spawn(Args, pWork);
  for var L: string in DriftFindingLines(R.StdOut) do
  begin
    var T: string:= L.Trim;
    if not T.StartsWith('{') then Continue;
    var O: TJSONValue:= TJSONObject.ParseJSONValue(T);
    try
      if O is TJSONObject then
      begin
        var Row: TD1Drift;
        Row.Kind:= TJSONObject(O).GetValue<string>('kind', '');
        Row.Fixable:= TJSONObject(O).GetValue<Boolean>('fixable', False);
        Row.Detail:= TJSONObject(O).GetValue<string>('detail', '');
        Result:= Result + [Row];
      end;
    finally
      O.Free;
    end;
  end;
end;

class function TD1.HasKind(const pRows: TArray<TD1Drift>; const pKind: string; pFixable: Boolean): Boolean;
begin
  Result:= False;
  for var R: TD1Drift in pRows do
    if (R.Kind = pKind) and (R.Fixable = pFixable) then Exit(True);
end;

class function TD1.LacksKind(const pRows: TArray<TD1Drift>; const pKind: string): Boolean;
begin
  Result:= True;
  for var R: TD1Drift in pRows do
    if R.Kind = pKind then Exit(False);
end;

class function TD1.Findings(const pDb, pWork: string): TArray<TD1Finding>;
begin
  Result:= nil;
  var Raw: string:= Spawn(['lint-all', '--db', pDb, '--json'], pWork).StdOut;
  var A: Integer:= Raw.IndexOf('[');
  var B: Integer:= Raw.LastIndexOf(']');
  if (A < 0) or (B <= A) then Exit;
  var Arr: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(A, B - A + 1));
  try
    if Arr is TJSONArray then
      for var E: TJSONValue in TJSONArray(Arr) do
      begin
        var Row: TD1Finding;
        Row.Rule:= E.GetValue<string>('rule', '');
        Row.Line:= E.GetValue<Integer>('start_line', 0);
        Row.Message:= E.GetValue<string>('message', '');
        Result:= Result + [Row];
      end;
  finally
    Arr.Free;
  end;
end;

class function TD1.Flat(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '\s+', ' ').Trim;
end;

class function TD1.FirstLine(const pText, pPattern: string): string;
begin
  Result:= '';
  for var L: string in Lines(pText) do
    if M(L, pPattern) then Exit(L);
end;

class function TD1.JField(const pText, pKey: string): string;
begin
  Result:= '';
  var O: TJSONValue:= TJSONObject.ParseJSONValue(pText.Trim);
  try
    if O is TJSONObject then
    begin
      var V: TJSONValue:= TJSONObject(O).GetValue(pKey);
      if V is TJSONString then
        Result:= TJSONString(V).Value
      else if V <> nil then
        Result:= V.ToString;
    end;
  finally
    O.Free;
  end;
end;

end.
