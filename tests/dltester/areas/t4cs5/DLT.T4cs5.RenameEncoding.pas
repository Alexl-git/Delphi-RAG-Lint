unit DLT.T4cs5.RenameEncoding;

/// <summary>Twin of run_rename_encoding.ps1 (W5-D): `rename` on units with non-ASCII text. Index columns are UTF-8 byte columns but a rename edit's Col is a 1-based CHARACTER column of the file as the shared reader decodes it, and --apply writes through the encoding-preserving writer: UTF-8 without BOM (U), cp1252 (A), UTF-8 with BOM (B) and a pure ASCII control (C) each give --json ranges that slice the old name out of the decoded line, and --apply writes the exact expected bytes (a non-ASCII new name stays UTF-8, the BOM is kept).</summary>
/// <remarks>35 runner checks -> 35 tests, 1:1. The runner names a range check by its line:col; the twin names it by its position (range #1..#3) because the position is what a defect changes. Spawned engine, UNGATED switch set for the run. Category t4cs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_encoding.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs5')]
  TDLT4cs5RenameEncodingTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1RenameEncodingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  DLT.Process,
  DLT.T4cs5.Common;  // dl:ok uses-global-census@34d1 -- REVIEWED 2026-12-07 LINT168: the twin names only the s5_ungated const of the shared Common unit by design: Common is the one fixture-constants unit of the area and the twins must stay independent of its other helpers

type
  /// <summary>One generated fixture folder.</summary>
  TS5Fx = record
    Dir: string;
    Pas: string;
    Db: string;
  end;

const
  LABELS: array[0..3] of string = ('U', 'A', 'B', 'C');

function IdRange(const pLabel: string; pK: Integer): string;
begin
  Result:= pLabel + ' range #' + IntToStr(pK) + ' is the name';
end;

/// <summary>All check ids in the runner's order.</summary>
function AllIds: TArray<string>;
begin
  Result:= nil;
  for var L: string in LABELS do
  begin
    Result:= Result + [L + ' index exits 0', L + ' --json exits 0', L + ' --json has 3 edits'];
    for var K: Integer:= 1 to 3 do  // dl:ok magic-literal@9cb2 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
      Result:= Result + [IdRange(L, K)];
    Result:= Result + [L + ' --apply exits 0', L + ' --apply bytes are exact'];
    if L = 'U' then
      Result:= Result + ['U2 index exits 0', 'U2 non-ASCII new name --apply exits 0', 'U2 non-ASCII new name --apply bytes are exact'];
  end;
end;

/// <summary>The runner's Body: a unit with the (maybe non-ASCII) text before the name on the decl line (5) and on a call line.</summary>
function Body(const pHi, pName: string): string;
begin
  Result:= 'unit Unit1;'#13#10#13#10'interface'#13#10#13#10'{ ' + pHi + ' } function ' + pName + '(A: Integer): Integer;'#13#10#13#10
    + 'implementation'#13#10#13#10'function ' + pName + '(A: Integer): Integer;'#13#10'begin'#13#10'  Result:= A;'#13#10'end;'#13#10#13#10
    + 'procedure Use;'#13#10'var S: string;'#13#10'begin'#13#10'  S:= ''' + pHi + '''; S:= S + IntToStr(' + pName + '(1));'#13#10'end;'#13#10#13#10'end.'#13#10;
end;

function WithBom(const pBytes: TBytes): TBytes;
begin
  Result:= [$EF, $BB, $BF] + pBytes;  // dl:ok magic-literal@9a4c -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
end;

procedure TDLT4cs5RenameEncodingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Saved: string:= S5SetEnv(S5_UNGATED, '1');
  var Fx: TC4Fx:= TC4Fx.Create('t4cs5renenc');
  try
    var E9: string:= string(Char($E9));  // dl:ok magic-literal@3f0b -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var Zh: string:= string(Char($4E2D));  // dl:ok magic-literal@49eb -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var Utf8: TEncoding:= TEncoding.UTF8;  // the shared instance: not freed
      var Cp1252: TEncoding:= TEncoding.GetEncoding(1252);  // dl:ok large-magic-number@b502, magic-literal@b502 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins; REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
      try
        var NewFx: TFunc<string, string, TBytes, TS5Fx>:= function(pLabel: string; pName: string; pBytes: TBytes): TS5Fx
          begin
            Result.Dir:= Fx.P(pName);
            var Src: string:= TPath.Combine(Result.Dir, 'src');
            Result.Pas:= TPath.Combine(Src, 'Unit1.pas');
            S5PutBytes(Result.Pas, pBytes);
            Result.Db:= TPath.Combine(Result.Dir, 'idx.sqlite');
            var Ix: TDLProcResult:= S5Go(Fx, Result.Dir, ['index', Src, '--db', Result.Db]);
            FRec.Add(pLabel + ' index exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
          end;
        var Rename: TFunc<TS5Fx, TArray<string>, TDLProcResult>:= function(pFx: TS5Fx; pArgs: TArray<string>): TDLProcResult
          begin
            var A: TArray<string>:= ['rename', '--kind', 'symbol', '--name', 'Unit1.Compute'];
            A:= A + pArgs + ['--db', pFx.Db];
            Result:= S5Go(Fx, pFx.Dir, A);
          end;
        var CheckRanges: TProc<string, TS5Fx, TEncoding>:= procedure(pLabel: string; pFx: TS5Fx; pEnc: TEncoding)
          begin
            var R: TDLProcResult:= Rename(pFx, ['--to', 'Compute2', '--json']);
            FRec.Add(pLabel + ' --json exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdOut);
            var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
            try
              var Edits: TJSONArray:= (if J is TJSONArray then TJSONArray(J) else nil);
              FRec.Add(pLabel + ' --json has 3 edits', (Edits <> nil) and (Edits.Count = 3), 'count=' + (if Edits = nil then '0' else IntToStr(Edits.Count)));  // dl:ok magic-literal@86b2 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
              if Edits = nil then
                Exit;
              var Bytes: TBytes:= TFile.ReadAllBytes(pFx.Pas);
              var Skip: Integer:= (if (Length(Bytes) >= 3) and (Bytes[0] = $EF) and (Bytes[1] = $BB) and (Bytes[2] = $BF) then 3 else 0);  // dl:ok magic-literal@7c7a -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
              var Lines: TArray<string>:= pEnc.GetString(Bytes, Skip, Length(Bytes) - Skip).Split([#13#10]);
              for var K: Integer:= 0 to Edits.Count - 1 do
              begin
                var E: TJSONValue:= Edits.Items[K];
                var Ln: Integer:= C4Int(E, 'line');
                var Col: Integer:= C4Int(E, 'col');
                var Old: string:= C4Str(E, 'old');
                var Txt: string:= '';
                if InRange(Ln, 1, Length(Lines)) and (Col >= 1) and (Col - 1 + Length(Old) <= Length(Lines[Ln - 1])) then
                  Txt:= Lines[Ln - 1].Substring(Col - 1, Length(Old));
                FRec.Add(IdRange(pLabel, K + 1), CompareStr(Txt, Old) = 0, Format('%d:%d found=''%s''', [Ln, Col, Txt]));
              end;
            finally
              J.Free;
            end;
          end;
        var CheckApply: TProc<string, TS5Fx, string, TBytes>:= procedure(pLabel: string; pFx: TS5Fx; pTo: string; pExpected: TBytes)
          begin
            var R: TDLProcResult:= Rename(pFx, ['--to', pTo, '--apply', '--no-backup']);
            FRec.Add(pLabel + ' --apply exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdOut);
            var Got: TBytes:= TFile.ReadAllBytes(pFx.Pas);
            FRec.Add(pLabel + ' --apply bytes are exact', C4SameBytes(Got, pExpected), IntToStr(Length(Got)) + ' bytes, expected ' + IntToStr(Length(pExpected)));
          end;
        var Hi: string:= E9 + Zh;
        var U: TS5Fx:= NewFx('U', 'U', Utf8.GetBytes(Body(Hi, 'Compute')));
        CheckRanges('U', U, Utf8);
        CheckApply('U', U, 'Compute2', Utf8.GetBytes(Body(Hi, 'Compute2')));
        var U2: TS5Fx:= NewFx('U2', 'U2', Utf8.GetBytes(Body(Hi, 'Compute')));
        CheckApply('U2 non-ASCII new name', U2, 'Comput' + E9, Utf8.GetBytes(Body(Hi, 'Comput' + E9)));
        var HiA: string:= E9 + E9;
        var A: TS5Fx:= NewFx('A', 'A', Cp1252.GetBytes(Body(HiA, 'Compute')));
        CheckRanges('A', A, Cp1252);
        CheckApply('A', A, 'Compute2', Cp1252.GetBytes(Body(HiA, 'Compute2')));
        var B: TS5Fx:= NewFx('B', 'B', WithBom(Utf8.GetBytes(Body(Hi, 'Compute'))));
        CheckRanges('B', B, Utf8);
        CheckApply('B', B, 'Compute2', WithBom(Utf8.GetBytes(Body(Hi, 'Compute2'))));
        var C: TS5Fx:= NewFx('C', 'C', Cp1252.GetBytes(Body('ab', 'Compute')));
        CheckRanges('C', C, Cp1252);
        CheckApply('C', C, 'Compute2', Cp1252.GetBytes(Body('ab', 'Compute2')));
      finally
        Cp1252.Free;
      end;
  finally
    Fx.Free;
    S5RestoreEnv(S5_UNGATED, Saved);
  end;
end;

procedure TDLT4cs5RenameEncodingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs5RenameEncodingTest.T1RenameEncodingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RenameEncodingCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4cs5RenameEncodingTest);

end.
