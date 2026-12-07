unit DLT.T5as3.Common;

/// <summary>Shared helpers of the t5as3 twins (DTEST5A slice 3, 1.68): an outcome recorder (one named check per runner Check line).</summary>
/// <remarks>The runners ran one long script and printed [PASS]/[FAIL] per Check; a twin runs that script ONCE in [SetupFixture], records each Check under an id in a TT53Rec, and one [TestCase] row per Check reads it back (1 test = 1 Check). A check that never ran FAILS (never passes vacuously).</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Records named check outcomes during a fixture run and replays them as assertions.</summary>
  TT53Rec = class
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

  /// <summary>Static helpers for the t5as3 twins.</summary>
  TT53 = class
  public
    /// <summary>Whether a text holds a character code of 128 or more (the runners' 7-bit ASCII check).</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>True when every byte is below 128.</returns>
    class function IsAscii(const pPath: string): Boolean;
    /// <summary>Whether a file has no bare LF (CRLF throughout).</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>True when every LF follows a CR.</returns>
    class function IsCrlf(const pPath: string): Boolean;
    /// <summary>Whether a snapshot equals a file's current bytes.</summary>
    /// <param name="pBefore">The snapshot.</param>
    /// <param name="pPath">The file.</param>
    /// <returns>True when equal.</returns>
    class function BytesEqual(const pBefore: TBytes; const pPath: string): Boolean;
    /// <summary>Counts regular-expression matches (case-sensitive).</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pPattern">Pattern.</param>
    /// <returns>The number of matches.</returns>
    class function Count(const pText, pPattern: string): Integer;
    /// <summary>One scalar of a scratch SQLite database as text (empty when null), read through FireDAC (the engine own sqlite driver).</summary>
    /// <param name="pDb">The database file.</param>
    /// <param name="pSql">A query returning one value.</param>
    /// <returns>The value as text.</returns>
    class function DbScalar(const pDb, pSql: string): string;
    /// <summary>Runs statements in one transaction against a scratch SQLite database (the runners DlSqlite Exec).</summary>
    /// <param name="pDb">The database file.</param>
    /// <param name="pStatements">The statements, run in order.</param>
    class procedure DbExec(const pDb: string; const pStatements: array of string);
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.Variants,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DUnitX.TestFramework;  // dl:ok used-unit-not-resolvable@104a -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index

constructor TT53Rec.Create;
begin
  inherited Create;
  FOk:= TDictionary<string, Boolean>.Create;
  FWhy:= TDictionary<string, string>.Create;
end;

destructor TT53Rec.Destroy;
begin
  FWhy.Free;
  FOk.Free;
  inherited Destroy;
end;

procedure TT53Rec.Note(const pId: string; pOk: Boolean; const pWhy: string);
begin
  FOk.AddOrSetValue(pId, pOk);
  FWhy.AddOrSetValue(pId, pWhy);
end;

procedure TT53Rec.Verify(const pId: string);
begin
  var Ok: Boolean;
  if not FOk.TryGetValue(pId, Ok) then
    Assert.Fail('check never ran: ' + pId);
  Assert.IsTrue(Ok, FWhy[pId]);  // dl:ok dictionary-get-without-check@06e2 -- REVIEWED 2026-12-07 DTEST5A: key was filled or verified just before in this test routine
end;

class function TT53.IsAscii(const pPath: string): Boolean;
begin
  Result:= True;
  for var B: Byte in TFile.ReadAllBytes(pPath) do
    if B >= 128 then Exit(False);  // dl:ok magic-literal@9032 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
end;

class function TT53.IsCrlf(const pPath: string): Boolean;
begin
  var Bytes: TBytes:= TFile.ReadAllBytes(pPath);
  Result:= True;
  for var I: Integer:= 0 to High(Bytes) do
    if (Bytes[I] = 10) and ((I = 0) or (Bytes[I - 1] <> 13)) then Exit(False);  // dl:ok magic-literal@bf5f -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
end;

class function TT53.BytesEqual(const pBefore: TBytes; const pPath: string): Boolean;
begin
  var After: TBytes:= TFile.ReadAllBytes(pPath);
  Result:= (Length(pBefore) = Length(After)) and CompareMem(pBefore, After, Length(After));
end;

class function TT53.Count(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern).Count;
end;

class function TT53.DbScalar(const pDb, pSql: string): string;
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    var V: Variant:= C.ExecSQLScalar(pSql);
    Result:= if VarIsNull(V) or VarIsEmpty(V) then '' else VarToStr(V);
  finally
    C.Free;
  end;
end;

class procedure TT53.DbExec(const pDb: string; const pStatements: array of string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    for var P: string in pStatements do
      if P.StartsWith('PRAGMA') then C.ExecSQL(P); // a PRAGMA is a no-op inside a transaction
    C.StartTransaction;  // dl:ok begin-end-pair-not-in-finally@dd35 -- REVIEWED 2026-12-07 DTEST5A: the connection is freed in the finally below, which rolls an open transaction back
    for var S: string in pStatements do
      if not S.StartsWith('PRAGMA') then C.ExecSQL(S);
    C.Commit;
  finally
    C.Free;
  end;
end;

end.
