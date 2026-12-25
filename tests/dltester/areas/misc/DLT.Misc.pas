unit DLT.Misc;

/// <summary>Shared helpers of the "misc" twins (DTEST1b): ASCII/CRLF fixture writing, preprocess-file runs,
/// the optional JS oracle (node), lint rule-id extraction.</summary>
/// <remarks>Every engine call runs in-process through TDLEngine; the oracle spawns node through TDLProcess.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>Static helpers for the misc twins.</summary>
  TMisc = class
  public
    /// <summary>Joins lines with CRLF and a final CRLF.</summary>
    /// <param name="pItems">The lines.</param>
    /// <returns>The text.</returns>
    class function Crlf(const pItems: array of string): string;
    /// <summary>Writes a file as 7-bit ASCII, exactly as given (the caller supplies the line breaks).</summary>
    /// <param name="pPath">Target file.</param>
    /// <param name="pText">The text.</param>
    class procedure Put(const pPath, pText: string);
    /// <summary>Reads a whole file as bytes.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The bytes.</returns>
    class function Bytes(const pPath: string): TBytes;
    /// <summary>Compares two byte arrays.</summary>
    /// <param name="pA">First array.</param>
    /// <param name="pB">Second array.</param>
    /// <returns>True when length and content are equal.</returns>
    class function SameBytes(const pA, pB: TBytes): Boolean;
    /// <summary>Asserts that a text has as many characters as a file has bytes (ASCII output of an offset-preserving verb).</summary>
    /// <param name="pFile">The input file.</param>
    /// <param name="pOut">The verb output.</param>
    /// <param name="pMsg">Assertion message.</param>
    class procedure SameLen(const pFile, pOut, pMsg: string);
    /// <summary>Runs `preprocess-file --file F` in-process.</summary>
    /// <param name="pFile">Absolute fixture path.</param>
    /// <param name="pExtra">Extra arguments after the file.</param>
    /// <param name="pWork">Scratch working directory (so no drag-lint-lint.json is picked up).</param>
    /// <returns>The resolved text (stdout).</returns>
    class function Pre(const pFile: string; const pExtra: array of string; const pWork: string): string;
    /// <summary>Tells whether the JS oracle (node + tests\preprocess\oracle\preprocessor) is present.</summary>
    /// <param name="pWhy">Out: the reason when not.</param>
    /// <returns>True when both exist.</returns>
    class function OracleOk(out pWhy: string): Boolean;
    /// <summary>OracleOk against an explicit preprocess root (the folder holding lib\render.js and oracle\preprocessor); the default root is tests\preprocess of this repo.</summary>
    /// <param name="pRoot">Preprocess root.</param>
    /// <param name="pWhy">Out: the reason when not.</param>
    /// <returns>True when node and oracle\preprocessor\preprocess.js under pRoot exist.</returns>
    class function OracleOkAt(const pRoot: string; out pWhy: string): Boolean;
    /// <summary>Oracle against an explicit preprocess root (see OracleOkAt).</summary>
    /// <param name="pRoot">Preprocess root.</param>
    /// <param name="pFile">Absolute fixture path.</param>
    /// <param name="pExtra">Extra arguments after the file.</param>
    /// <param name="pWork">Working directory.</param>
    /// <returns>The oracle stdout.</returns>
    class function OracleAt(const pRoot, pFile: string; const pExtra: array of string; const pWork: string): string;
    /// <summary>Pure core of OracleOk: why the oracle is unusable for a given node lookup and preprocessor folder.</summary>
    /// <param name="pNodeFound">True when node.exe was found on PATH.</param>
    /// <param name="pPreprocessJs">Full path where preprocess.js must exist.</param>
    /// <returns>Empty when usable, else the reasons.</returns>
    class function OracleWhy(pNodeFound: Boolean; const pPreprocessJs: string): string;
    /// <summary>Ends the running test when the oracle is unusable: as a SKIP with the reason, or as a failure when the caller named the oracle.</summary>
    /// <param name="pNodeFound">True when node.exe was found on PATH.</param>
    /// <param name="pPreprocessJs">Full path where preprocess.js must exist.</param>
    /// <param name="pNamed">The folder the caller asked for (DRAGLINT_PP_ORACLE); '' = none.</param>
    /// <exception cref="ETestPass">Unusable and none named; DLT.RunLogger books the test as skipped, not passed.</exception>
    /// <exception cref="ETestFailure">Unusable although pNamed names one.</exception>
    class procedure RequireOracleAt(pNodeFound: Boolean; const pPreprocessJs, pNamed: string);
    /// <summary>RequireOracleAt for this checkout: node on PATH, DRAGLINT_PP_ORACLE or tests\preprocess\oracle\preprocessor.</summary>
    /// <exception cref="ETestPass">No oracle here, a skip.</exception>
    /// <exception cref="ETestFailure">DRAGLINT_PP_ORACLE names no usable oracle.</exception>
    class procedure RequireOracle;
    /// <summary>Renders a fixture through the JS oracle (lib\render.js).</summary>
    /// <param name="pFile">Absolute fixture path.</param>
    /// <param name="pExtra">Extra arguments after the file.</param>
    /// <param name="pWork">Working directory.</param>
    /// <returns>The oracle stdout.</returns>
    /// <exception cref="EInvalidOpException">node was not found.</exception>
    class function Oracle(const pFile: string; const pExtra: array of string; const pWork: string): string;
    /// <summary>Runs `lint` on a file and returns the reported rule ids.</summary>
    /// <param name="pFile">The file.</param>
    /// <param name="pWork">Working directory.</param>
    /// <param name="pExtra">Extra arguments after the file.</param>
    /// <returns>One rule id per finding line, in output order.</returns>
    class function LintRules(const pFile, pWork: string; const pExtra: array of string): TArray<string>;
    /// <summary>Tells whether an array of strings contains a value.</summary>
    /// <param name="pItems">The array.</param>
    /// <param name="pValue">The value (case-sensitive).</param>
    /// <returns>True when present.</returns>
    class function Has(const pItems: TArray<string>; const pValue: string): Boolean;
    /// <summary>Joins an array for an assertion message.</summary>
    /// <param name="pItems">The array.</param>
    /// <returns>Comma-joined text.</returns>
    class function Join(const pItems: TArray<string>): string;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.Paths,
  DLT.Process;

class function TMisc.Crlf(const pItems: array of string): string;
begin
  Result:= '';
  for var L: string in pItems do
    Result:= Result + L + #13#10;
end;

class procedure TMisc.Put(const pPath, pText: string);
begin
  TFile.WriteAllText(pPath, pText, TEncoding.ASCII);
end;

class function TMisc.Bytes(const pPath: string): TBytes;
begin
  Result:= TFile.ReadAllBytes(pPath);
end;

class function TMisc.SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

class procedure TMisc.SameLen(const pFile, pOut, pMsg: string);
begin
  var Expected: Integer:= Length(TFile.ReadAllBytes(pFile));
  var Actual: Integer:= Length(pOut);
  Assert.AreEqual(Expected, Actual, pMsg);
end;

class function TMisc.Pre(const pFile: string; const pExtra: array of string; const pWork: string): string;
begin
  var Args: TArray<string>:= ['preprocess-file', '--file', pFile];
  for var A: string in pExtra do
    Args:= Args + [A];
  Result:= TDLEngine.Run(Args, pWork).StdOut;
end;

const
  ORACLE_JS = 'tests\preprocess\oracle\preprocessor\preprocess.js';
  ORACLE_ENV = 'DRAGLINT_PP_ORACLE';
  { battery-inputs.tsv finds these skips by this text (its marker column) }
  ORACLE_SKIP = 'preprocessor oracle not here';

/// Path where preprocess.js must exist: env DRAGLINT_PP_ORACLE (a folder; no fallback when set, so a
/// bad value fails closed) else the in-repo copy. lib\render.js reads the same env.
function OracleJs: string;
begin
  var Dir: string:= GetEnvironmentVariable(ORACLE_ENV);
  if Dir <> '' then
    Result:= TPath.Combine(Dir, 'preprocess.js')
  else
    Result:= TDLPaths.Repo(ORACLE_JS);
end;

class function TMisc.OracleWhy(pNodeFound: Boolean; const pPreprocessJs: string): string;
begin
  Result:= '';
  if not pNodeFound then
    Result:= 'node is not on PATH';
  if not TFile.Exists(pPreprocessJs) then
    Result:= Result + (if Result = '' then '' else '; ') + 'oracle absent: ' + pPreprocessJs;
end;

class function TMisc.OracleOk(out pWhy: string): Boolean;
begin
  pWhy:= OracleWhy(FileSearch('node.exe', GetEnvironmentVariable('PATH')) <> '', OracleJs);
  Result:= pWhy = '';
end;

class function TMisc.OracleOkAt(const pRoot: string; out pWhy: string): Boolean;
begin
  pWhy:= OracleWhy(FileSearch('node.exe', GetEnvironmentVariable('PATH')) <> '', TPath.Combine(pRoot, 'oracle\preprocessor\preprocess.js'));
  Result:= pWhy = '';
end;

class procedure TMisc.RequireOracleAt(pNodeFound: Boolean; const pPreprocessJs, pNamed: string);
begin
  var Why: string:= OracleWhy(pNodeFound, pPreprocessJs);
  if Why = '' then Exit;
  if pNamed <> '' then
    Assert.Fail(ORACLE_ENV + '=' + pNamed + ' names no usable oracle: ' + Why);
  Assert.Pass('SKIP: ' + ORACLE_SKIP + ' -- not compared: ' + Why + '; set ' + ORACLE_ENV + ' (INSTALL.md, "the preprocessor oracle")');
end;

class procedure TMisc.RequireOracle;
begin
  RequireOracleAt(FileSearch('node.exe', GetEnvironmentVariable('PATH')) <> '', OracleJs, GetEnvironmentVariable(ORACLE_ENV));
end;

class function TMisc.Oracle(const pFile: string; const pExtra: array of string; const pWork: string): string;
begin
  Result:= OracleAt(TDLPaths.Repo('tests\preprocess'), pFile, pExtra, pWork);
end;

class function TMisc.OracleAt(const pRoot, pFile: string; const pExtra: array of string; const pWork: string): string;
begin
  var Node: string:= FileSearch('node.exe', GetEnvironmentVariable('PATH'));
  if Node = '' then
    raise EInvalidOpException.Create('node not found');
  var Args: TArray<string>:= [TPath.Combine(pRoot, 'lib\render.js'), pFile];
  for var A: string in pExtra do
    Args:= Args + [A];
  Result:= TDLProcess.Run(Node, Args, pWork).StdOut;
end;
class function TMisc.LintRules(const pFile, pWork: string; const pExtra: array of string): TArray<string>;
begin
  var Args: TArray<string>:= ['lint', pFile];
  for var A: string in pExtra do
    Args:= Args + [A];
  var Txt: string:= TDLEngine.Run(Args, pWork).Both;
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(Txt, '\[\w+\]\s+([a-z0-9-]+):') do
    Result:= Result + [M.Groups[1].Value];
end;

class function TMisc.Has(const pItems: TArray<string>; const pValue: string): Boolean;
begin
  Result:= False;
  for var S: string in pItems do
    if S = pValue then
      Exit(True);
end;

class function TMisc.Join(const pItems: TArray<string>): string;
begin
  Result:= string.Join(',', pItems);
end;

end.
