unit DLT.T4e10.ExtcatchUba1;

/// <summary>Twin of run_v167_EXTCATCH_UBA1.ps1: 1.67 EXT-CATCH row UBA-1, an inline variable is not in scope inside its own initializer (tests\fixtures\v167\extcatch\uba\UbaShadow.pas): the read refs bind to the OUTER const / var, and used-before-assignment does not fire on those declarations.</summary>
/// <remarks>Compile-free (engine only, process route). 11 checks (index, instrument, P1..P5, X1..X4) -> 11 tests. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_EXTCATCH_UBA1.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10ExtcatchUba1Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10Uba1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.T4e10.Common;

const
  MIN_READS = 8;
  C_INDEX = 'index built';
  C_INSTR = 'instrument: read refs read back (>= 8)';
  C_P1 = 'P1 Length(Syn) after the declaration reads the inline local Syn (line 23)';
  C_P2 = 'P2 Write(A) after ; on the declaration line reads the inline local A';
  C_P3 = 'P3 the next declaration reads Cnt, the inline local of line 26';
  C_P4 = 'P4 Write(I) in the loop body reads the for-var I (line 35)';
  C_P5 = 'P5 used-before-assignment still fires on Y (line 37, never assigned)';
  C_X1 = 'X1 SYN inside var Syn:= Lines(SYN) reads the unit const SYN (line 11)';
  C_X2 = 'X2 CNT on the initializers second line reads the unit const CNT (line 12)';
  C_X3 = 'X3 to I in the for-var header reads the unit var I (line 14)';
  C_X4 = 'X4 no used-before-assignment on the declarations of lines 23 / 26 / 35';

type
  TRead = record
    Name: string;
    Line: Integer;
    Col: Integer;
    SKind: string;
    SLine: Integer;
  end;

function Ids: TArray<string>;
begin
  Result:= [C_INDEX, C_INSTR, C_P1, C_P2, C_P3, C_P4, C_P5, C_X1, C_X2, C_X3, C_X4];
end;

/// ReadAt + Want of the runner: exactly one read ref at name/line/col, bound to a symbol of the wanted kind and decl line.
function Want(const pReads: TList<TRead>; const pName: string; pLine, pCol: Integer; const pKind: string; pDeclLine: Integer;
  out pDetail: string): Boolean;
begin
  var N: Integer:= 0;
  var Hit: TRead;
  for var R: TRead in pReads do
    if SameText(R.Name, pName) and (R.Line = pLine) and (R.Col = pCol) then
    begin
      Inc(N);
      Hit:= R;
    end;
  Result:= (N = 1) and (Hit.SKind = pKind) and (Hit.SLine = pDeclLine);
  pDetail:= (if N <> 1 then '<no such ref>' else 'bound to kind=' + Hit.SKind + ' decl line=' + Hit.SLine.ToString) +
    ' expected kind ' + pKind + ' decl line ' + pDeclLine.ToString;
end;

procedure TDLT4e10ExtcatchUba1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('t4e10uba1');
  var Reads: TList<TRead>:= TList<TRead>.Create;
  var UbaLines: TList<Integer>:= TList<Integer>.Create;
  try
    try
      var Dir: string:= Fx.P('fx');
      Fx.CopyFixture('tests\fixtures\v167\extcatch\uba', 'fx');
      var Ix: TC4Res:= Fx.Run(['index', Dir, '--db', Fx.Db]);
      FRec.Add(C_INDEX, TFile.Exists(Fx.Db), Ix.Out);
      Fx.OutOnly:= True;
      var Q: TC4Res:= Fx.Run(['sql', '--query', 'SELECT r.name_text AS name, r.start_line AS line, r.start_col AS col, ' +
        'COALESCE(s.kind, '''') AS skind, COALESCE(s.start_line, 0) AS sline FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id ' +
        'WHERE r.kind = ''read''', '--db', Fx.Db, '--json', '--limit', '0']);
      if (Q.J is TJSONObject) and (TJSONObject(Q.J).GetValue('rows') is TJSONArray) then
        for var V: TJSONValue in TJSONArray(TJSONObject(Q.J).GetValue('rows')) do
        begin
          var Row: TJSONArray:= TJSONArray(V);
          var Rd: TRead;
          Rd.Name:= Row.Items[0].Value;
          Rd.Line:= StrToIntDef(Row.Items[1].Value, 0);
          Rd.Col:= StrToIntDef(Row.Items[2].Value, 0);
          Rd.SKind:= Row.Items[3].Value;
          Rd.SLine:= StrToIntDef(Row.Items[4].Value, 0);
          Reads.Add(Rd);
        end;
      FRec.Add(C_INSTR, Reads.Count >= MIN_READS, 'got ' + Reads.Count.ToString);
      var L: TC4Res:= Fx.Run(['lint-all', '--db', Fx.Db, '--json']);
      if L.J is TJSONArray then
        for var V: TJSONValue in TJSONArray(L.J) do
          if (V is TJSONObject) and (C4Str(V, 'rule') = 'used-before-assignment') then
            UbaLines.Add(C4Int(V, 'start_line'));
      var Seen: string:= '';
      for var Ln: Integer in UbaLines do
        Seen:= Seen + (if Seen = '' then '' else ',') + Ln.ToString;
      var D: string;
      var Ok: Boolean:= Want(Reads, 'Syn', 24, 13, 'local_var', 23, D);  // dl:ok large-magic-number@26f9 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add(C_P1, Ok, D);
      Ok:= Want(Reads, 'A', 28, 22, 'local_var', 28, D);  // dl:ok large-magic-number@a400 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add(C_P2, Ok, D);
      Ok:= Want(Reads, 'Cnt', 28, 11, 'local_var', 26, D);  // dl:ok large-magic-number@b4fd -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add(C_P3, Ok, D);
      Ok:= Want(Reads, 'I', 36, 11, 'local_var', 35, D);  // dl:ok large-magic-number@fec6 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add(C_P4, Ok, D);
      FRec.Add(C_P5, UbaLines.Contains(37), 'findings at lines: ' + Seen);  // dl:ok magic-literal@acac, large-magic-number@acac -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      Ok:= Want(Reads, 'SYN', 23, 19, 'const', 11, D);  // dl:ok large-magic-number@6f74 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add(C_X1, Ok, D);
      Ok:= Want(Reads, 'CNT', 27, 5, 'const', 12, D);  // dl:ok large-magic-number@0ea0 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add(C_X2, Ok, D);
      Ok:= Want(Reads, 'I', 35, 21, 'var', 14, D);  // dl:ok large-magic-number@edec -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add(C_X3, Ok, D);
      FRec.Add(C_X4, not (UbaLines.Contains(23) or UbaLines.Contains(26) or UbaLines.Contains(35)), 'findings at lines: ' + Seen);  // dl:ok magic-literal@ce0e, large-magic-number@ce0e -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    UbaLines.Free;
    Reads.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e10ExtcatchUba1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10ExtcatchUba1Test.TT4e10Uba1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10Uba1Check', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10ExtcatchUba1Test);

end.
