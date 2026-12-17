unit DLT.T2e1.Common;

/// <summary>Shared helpers of the DTEST2e twins: a named-outcome table (a stateful scenario runs once in
/// SetupFixture, each test asserts one outcome), and thin in-process engine wrappers.</summary>
/// <remarks>Scratch folders come from TDLWorkDir (under the DLT.Temp run root). Category t2e1.</remarks>

interface

uses
  System.Generics.Collections,
  DLT.Engine,
  DLT.Json;

type
  /// <summary>Named pass/fail outcomes recorded by a scenario and asserted one per test.</summary>
  TT2eOutcomes = class
  strict private
    FOk: TDictionary<string, Boolean>;
    FWhy: TDictionary<string, string>;
  public
    /// <summary>Constructor: creates an empty table.</summary>
    constructor Create;
    /// <summary>Frees the table.</summary>
    destructor Destroy; override;
    /// <summary>Records one outcome.</summary>
    /// <param name="pName">Outcome name (unique).</param>
    /// <param name="pOk">True when the check holds.</param>
    /// <param name="pWhy">Detail shown when it does not.</param>
    procedure Rec(const pName: string; pOk: Boolean; const pWhy: string = '');
    /// <summary>Asserts a recorded outcome; fails when it was never recorded.</summary>
    /// <param name="pName">Outcome name.</param>
    procedure Expect(const pName: string);
  end;

  /// <summary>Static helpers for the t2e1 twins.</summary>
  TT2e = class
  public
    /// <summary>Runs the in-process engine.</summary>
    /// <param name="pArgs">Arguments after the exe name.</param>
    /// <param name="pCwd">Working directory ('' = current).</param>
    /// <returns>The run result.</returns>
    class function Eng(const pArgs: array of string; const pCwd: string = ''): TDLRunResult;
    /// <summary>Folder-indexes pDir into pDb.</summary>
    /// <param name="pDir">Folder to index.</param>
    /// <param name="pDb">Target sqlite path.</param>
    /// <returns>The run result.</returns>
    class function Idx(const pDir, pDb: string): TDLRunResult;
    /// <summary>Runs `sql --json` on a DB.</summary>
    /// <param name="pDb">The DB.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <returns>Parsed columns and rows.</returns>
    class function Sql(const pDb, pQuery: string): TDLSqlResult;
    /// <summary>Writes an ASCII CRLF fixture file, creating its folder.</summary>
    /// <param name="pPath">Target file.</param>
    /// <param name="pText">Text (LF or CRLF).</param>
    class procedure Put(const pPath, pText: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DUnitX.TestFramework,
  DLT.WorkDir;

constructor TT2eOutcomes.Create;
begin
  inherited Create;
  FOk:= TDictionary<string, Boolean>.Create;
  FWhy:= TDictionary<string, string>.Create;
end;

destructor TT2eOutcomes.Destroy;
begin
  FWhy.Free;
  FOk.Free;
  inherited Destroy;
end;

procedure TT2eOutcomes.Rec(const pName: string; pOk: Boolean; const pWhy: string);
begin
  FOk.AddOrSetValue(pName, pOk);
  FWhy.AddOrSetValue(pName, pWhy);
end;

procedure TT2eOutcomes.Expect(const pName: string);
begin
  var Ok: Boolean;
  var Why: string;
  if not (FOk.TryGetValue(pName, Ok) and FWhy.TryGetValue(pName, Why)) then
    Assert.Fail('outcome "' + pName + '" was never recorded');
  Assert.IsTrue(Ok, pName + ' :: ' + Why);
  if Why.StartsWith('SKIP') then
    Assert.Pass(Why);  // not run on this machine: DLT.RunLogger books a pass with a message as SKIP
end;

class function TT2e.Eng(const pArgs: array of string; const pCwd: string): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, pCwd);
end;

class function TT2e.Idx(const pDir, pDb: string): TDLRunResult;
begin
  Result:= TDLEngine.Run(['index', pDir, '--db', pDb], pDir);
end;

class function TT2e.Sql(const pDb, pQuery: string): TDLSqlResult;
begin
  Result:= TDLJson.Sql(TDLEngine.Run(['sql', '--db', pDb, '--query', pQuery, '--json', '--limit', '500']).StdOut);
end;

class procedure TT2e.Put(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFilePath(pPath));
  TDLWorkDir.WriteAsciiCrlf(pPath, pText);
end;

end.
