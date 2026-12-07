unit DLT.T5as1.Common;

/// <summary>Shared helpers of the t5as1 twins (DTEST5A slice 1, 1.68): an outcome recorder (one named check per runner Check line) and a few doc-runner helpers.</summary>
/// <remarks>The runners ran one long script and printed [PASS]/[FAIL] per Check; a twin runs that script ONCE in [SetupFixture], records each Check under an id in a TT5Rec, and one [TestCase] row per Check reads it back (1 test = 1 Check). A check that never ran FAILS (never passes vacuously). Scratch folders come from TDLWorkDir.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Records named check outcomes during a fixture run and replays them as assertions.</summary>
  TT5Rec = class
  strict private
    FOk: TDictionary<string, Boolean>;
    FWhy: TDictionary<string, string>;
  public
    /// <summary>Makes an empty recorder.</summary>
    constructor Create;
    /// <summary>Frees the recorder.</summary>
    destructor Destroy; override;
    /// <summary>Records one check outcome.</summary>
    /// <param name="pId">Check id (unique per fixture).</param>
    /// <param name="pOk">The outcome.</param>
    /// <param name="pWhy">Detail shown when the check fails.</param>
    procedure Note(const pId: string; pOk: Boolean; const pWhy: string = '');  // dl:ok default-parameter@fff9 -- REVIEWED 2026-12-07 DTEST5A: optional failure text keeps the twin Note calls 1:1 with the runner Check lines
    /// <summary>Asserts a recorded outcome.</summary>
    /// <param name="pId">Check id.</param>
    /// <exception cref="ETestFailure">The check failed, or never ran.</exception>
    procedure Verify(const pId: string);
  end;

  /// <summary>One lint finding as the runners read it from --json.</summary>
  TT5Find = record
    /// <summary>Rule id.</summary>
    Rule: string;
    /// <summary>Severity word (error, warning, info).</summary>
    Severity: string;
    /// <summary>Message text.</summary>
    Message: string;
    /// <summary>1-based start line.</summary>
    Line: Integer;
  end;

  /// <summary>Static helpers for the t5as1 twins.</summary>
  TT5 = class
  public
    /// <summary>Makes a scratch work folder whose src subfolder holds copies of this area's fixture files.</summary>
    /// <param name="pTag">Readable tag.</param>
    /// <param name="pNames">Fixture names under areas\t5as1\fixtures (stored as name.txt, copied as name).</param>
    /// <param name="pSrc">Out: the src folder.</param>
    /// <returns>The work folder (caller drops it with TDLWorkDir.Drop).</returns>
    class function StageFx(const pTag: string; const pNames: array of string; out pSrc: string): string;
    /// <summary>Runs an engine verb in-process and returns stdout followed by stderr (the runners' 2&gt;&amp;1 capture).</summary>
    /// <param name="pArgs">Arguments after the exe.</param>
    /// <param name="pWork">Working directory.</param>
    /// <returns>The merged text.</returns>
    class function Both(const pArgs: array of string; const pWork: string): string;
    /// <summary>Runs an engine verb in-process and returns stdout only (the runners' 2&gt;$null capture).</summary>
    /// <param name="pArgs">Arguments after the exe.</param>
    /// <param name="pWork">Working directory.</param>
    /// <returns>The stdout text.</returns>
    class function StdOut(const pArgs: array of string; const pWork: string): string;
    /// <summary>The `document --qname` render of one symbol (stdout).</summary>
    /// <param name="pQName">Qualified name.</param>
    /// <param name="pDb">Database.</param>
    /// <param name="pWork">Working directory.</param>
    /// <returns>The render text.</returns>
    class function DocFor(const pQName, pDb, pWork: string): string;
    /// <summary>Runs lint-all --db --json in-process and parses the findings array out of the surrounding text.</summary>
    /// <param name="pDb">Database.</param>
    /// <param name="pWork">Working directory.</param>
    /// <returns>The findings (empty when there is no array).</returns>
    class function LintAll(const pDb, pWork: string): TArray<TT5Find>;
    /// <summary>Collapses a doc render to one line: a line break plus /// prefix becomes one space, whitespace runs one space.</summary>
    /// <param name="pDoc">The render.</param>
    /// <returns>The flat text.</returns>
    class function FlatDoc(const pDoc: string): string;
    /// <summary>Counts the regular-expression matches in a text (case-sensitive).</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pPattern">Pattern.</param>
    /// <returns>The number of matches.</returns>
    class function Count(const pText, pPattern: string): Integer;
    /// <summary>Whether two files hold the same bytes.</summary>
    /// <param name="pA">First file.</param>
    /// <param name="pB">Second file.</param>
    /// <returns>True when equal.</returns>
    class function SameBytes(const pA, pB: string): Boolean;
    /// <summary>Whether an exact byte snapshot equals a file's current bytes.</summary>
    /// <param name="pBefore">The snapshot.</param>
    /// <param name="pPath">The file.</param>
    /// <returns>True when equal.</returns>
    class function BytesEqual(const pBefore: TBytes; const pPath: string): Boolean;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.FX,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

constructor TT5Rec.Create;
begin
  inherited Create;
  FOk:= TDictionary<string, Boolean>.Create;
  FWhy:= TDictionary<string, string>.Create;
end;

destructor TT5Rec.Destroy;
begin
  FWhy.Free;
  FOk.Free;
  inherited Destroy;
end;

procedure TT5Rec.Note(const pId: string; pOk: Boolean; const pWhy: string);
begin
  FOk.AddOrSetValue(pId, pOk);
  FWhy.AddOrSetValue(pId, pWhy);
end;

procedure TT5Rec.Verify(const pId: string);
begin
  var Ok: Boolean;
  if not FOk.TryGetValue(pId, Ok) then
    Assert.Fail('check never ran: ' + pId);
  Assert.IsTrue(Ok, FWhy[pId]);  // dl:ok dictionary-get-without-check@06e2 -- REVIEWED 2026-12-07 DTEST5A: FWhy is filled together with FOk, TryGetValue above proves the key exists
end;

class function TT5.StageFx(const pTag: string; const pNames: array of string; out pSrc: string): string;
begin
  Result:= TDLWorkDir.New(pTag);
  pSrc:= TPath.Combine(Result, 'src');
  TDirectory.CreateDirectory(pSrc);
  for var N: string in pNames do
    TFile.Copy(TDLPaths.Repo('tests\dltester\areas\t5as1\fixtures\' + N + '.txt'), TPath.Combine(pSrc, N), True);
end;

class function TT5.Both(const pArgs: array of string; const pWork: string): string;
begin
  var R: TDLProcResult:= TFX.Document(pArgs, pWork);
  Result:= R.StdOut + R.StdErr;
end;

class function TT5.StdOut(const pArgs: array of string; const pWork: string): string;
begin
  Result:= TFX.Document(pArgs, pWork).StdOut;
end;

class function TT5.DocFor(const pQName, pDb, pWork: string): string;
begin
  Result:= StdOut(['document', '--qname', pQName, '--db', pDb], pWork);
end;

class function TT5.LintAll(const pDb, pWork: string): TArray<TT5Find>;
begin
  Result:= nil;
  var Raw: string:= StdOut(['lint-all', '--db', pDb, '--json'], pWork);
  var A: Integer:= Raw.IndexOf('[');
  var B: Integer:= Raw.LastIndexOf(']');
  if (A < 0) or (B <= A) then Exit;
  var Arr: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(A, B - A + 1));
  try
    if Arr is TJSONArray then
      for var E: TJSONValue in TJSONArray(Arr) do
      begin
        var Row: TT5Find;
        Row.Rule:= E.GetValue<string>('rule', '');
        Row.Severity:= E.GetValue<string>('severity', '');
        Row.Message:= E.GetValue<string>('message', '');
        Row.Line:= E.GetValue<Integer>('start_line', 0);
        Result:= Result + [Row];
      end;
  finally
    Arr.Free;
  end;
end;

class function TT5.FlatDoc(const pDoc: string): string;
begin
  Result:= TRegEx.Replace(TRegEx.Replace(pDoc, '\r?\n\s*///\s?', ' '), '\s+', ' ');
end;

class function TT5.Count(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern).Count;
end;

class function TT5.SameBytes(const pA, pB: string): Boolean;
begin
  Result:= BytesEqual(TFile.ReadAllBytes(pA), pB);
end;

class function TT5.BytesEqual(const pBefore: TBytes; const pPath: string): Boolean;
begin
  var After: TBytes:= TFile.ReadAllBytes(pPath);
  Result:= (Length(pBefore) = Length(After)) and CompareMem(pBefore, After, Length(After));
end;

end.
