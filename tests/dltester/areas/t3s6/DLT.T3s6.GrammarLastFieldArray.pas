unit DLT.T3s6.GrammarLastFieldArray;

/// <summary>Twin of run_grammar_last_field_array.ps1 (GRAMMAR-LASTFIELD, 1.42): the LAST record field of an ARRAY type with no ';' before 'end' parses (grammar tree-sitter-delphi13 v1.4.1). Seven one-unit cases (lastArr, lastPackedArr, lastArrOnly, the regression controls shortStrArr, shortStr, plainNoSemi, platformFirst): zero parser-error / syntax-error findings over the set and every field is a symbol; the positive control is a broken twin (a missing ':') that raises a finding, so the zero is a real zero.</summary>
/// <remarks>11 runner checks -> 11 tests, 1:1 (two index exits, the control, the zero assert, seven per-case symbol asserts). The runner works in C:\TEMP\drag-lint-lastfield-PID; the twin works in a TC4Fx scratch folder. Index and lint run with the case folder as working directory (as the runner's Push-Location), --library-db none --rule-cache-warm off for the index. Every engine call is a SPAWNED engine. Category t3s6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_grammar_last_field_array.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s6')]
  TDLT3s6GrammarLastFieldArrayTest = class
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
    procedure T1LastFieldCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common;

type
  /// <summary>One case: unit name, interface text, expected field names.</summary>
  TLfCase = record
    /// <summary>Unit (and case) name.</summary>
    Name: string;
    /// <summary>Interface text, LF line ends.</summary>
    Intf: string;
    /// <summary>Expected field names.</summary>
    Fields: TArray<string>;
  end;

/// <summary>Makes one case.</summary>
function Mk(const pName, pIntf: string; const pFields: array of string): TLfCase;
begin
  Result.Name:= pName;
  Result.Intf:= pIntf;
  Result.Fields:= nil;
  for var S: string in pFields do
    Result.Fields:= Result.Fields + [S];
end;

/// <summary>Writes a unit with CRLF line ends.</summary>
procedure WriteUnit(const pDir, pName, pIntf: string);
begin
  var T: string:= 'unit ' + pName + ';'#10#10'interface'#10#10 + pIntf + #10#10'implementation'#10#10'end.'#10;
  TFile.WriteAllText(TPath.Combine(pDir, pName + '.pas'), T.Replace(#10, #13#10), TEncoding.ASCII);
end;

/// <summary>Number of parser-error / syntax-error findings of a folder (two lint runs, one per rule), with the folder as working directory.</summary>
function ParseFindings(pFx: TC4Fx; const pDir, pDb: string; out pDetail: string): Integer;
begin
  Result:= 0;
  pDetail:= '';
  pFx.Cwd:= pDir;
  for var R: string in ['parser-error', 'syntax-error'] do
    for var F: TTwinFind in TT3.Finds(pFx, ['lint', pDir, '--db', pDb, '--rule', R]) do
      if (F.Rule = 'parser-error') or (F.Rule = 'syntax-error') then
      begin
        Inc(Result);
        pDetail:= pDetail + (if pDetail = '' then '' else ',') + ChangeFileExt(F.FileName, '') + ':L' + IntToStr(F.Line);
      end;
end;

/// <summary>Indexes a folder with the folder as working directory; returns the exit code.</summary>
function BuildDb(pFx: TC4Fx; const pDir, pDb: string): Integer;
begin
  pFx.Cwd:= pDir;
  Result:= TT3.Go(pFx, ['index', pDir, '--db', pDb, '--library-db', 'none', '--rule-cache-warm', 'off']).ExitCode;
end;

procedure TDLT3s6GrammarLastFieldArrayTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s6lastfield');
  try
    var Cases: TArray<TLfCase>:= [
      Mk('lastArr', 'type'#10'  TA = record'#10'    A: Integer;'#10'    B: array [0..3] of Byte'#10'  end;', ['A', 'B']),
      Mk('lastPackedArr', 'const'#10'  MAX_PATH = 260;'#10'type'#10'  TB = record'#10'    A: Integer;'#10'    B: packed array [0..MAX_PATH-1] of Char'#10'  end;', ['A', 'B']),
      Mk('lastArrOnly', 'type'#10'  TC = record'#10'    Pad: array [0 .. 83] of Byte'#10'  end;', ['Pad']),
      Mk('shortStrArr', 'type'#10'  TD = record'#10'    A: Integer;'#10'    B: array [0..4] of String[1];'#10'  end;'#10'  TE = record'#10'    B2: Array[0..4] of String[1];'#10'    C2: Integer;'#10'  end;', ['A', 'B', 'B2', 'C2']),
      Mk('shortStr', 'type'#10'  TF = record'#10'    A: Integer;'#10'    S: string[255];'#10'  end;', ['A', 'S']),
      Mk('plainNoSemi', 'type'#10'  TG = record'#10'    A: Integer;'#10'    B: Integer'#10'  end;', ['A', 'B']),
      Mk('platformFirst', 'type'#10'  TH = record'#10'    Platform: string;'#10'    Config: string;'#10'  end;'#10'  TI = record'#10'    Platform, Config: string;'#10'  end;', ['Platform', 'Config'])];
    var Good: string:= Fx.P('good');
    var Bad: string:= Fx.P('bad');
    TDirectory.CreateDirectory(Good);
    TDirectory.CreateDirectory(Bad);
    for var C: TLfCase in Cases do
      WriteUnit(Good, C.Name, C.Intf);
    // POSITIVE CONTROL twin: the plain record with a missing ':' -- a real syntax error.
    WriteUnit(Bad, 'plainNoSemi', Cases[5].Intf.Replace('A: Integer;', 'A Integer;'));
    var Gdb: string:= TPath.Combine(Good, 'g.sqlite');
    var Bdb: string:= TPath.Combine(Bad, 'b.sqlite');
    FRec.Add('index exits 0 (good)', BuildDb(Fx, Good, Gdb) = 0);
    FRec.Add('index exits 0 (bad)', BuildDb(Fx, Bad, Bdb) = 0);
    var Detail: string;
    var BadHits: Integer:= ParseFindings(Fx, Bad, Bdb, Detail);
    FRec.Add('CONTROL broken twin raises parser-error/syntax-error', BadHits > 0, 'count=' + IntToStr(BadHits));
    var Hits: Integer:= ParseFindings(Fx, Good, Gdb, Detail);
    FRec.Add('ASSERT zero parser-error/syntax-error over the last-field set', Hits = 0, 'count=' + IntToStr(Hits) + ' ' + Detail);
    Fx.Cwd:= Good;
    var Rows: TTwinRows:= TT3.Sql(Fx, Gdb, 'SELECT f.path, s.name FROM symbols s JOIN files f ON f.id = s.file_id');
    var Seen: TArray<string>;
    SetLength(Seen, Length(Cases));
    for var K: Integer:= 0 to High(Cases) do
    begin
      var Missing: string:= '';
      for var Want: string in Cases[K].Fields do
      begin
        var Found: Boolean:= False;
        for var R: TArray<string> in Rows.Rows do
          if (Length(R) > 1) and SameText(ChangeFileExt(ExtractFileName(R[0].Replace('/', '\')), ''), Cases[K].Name) and (R[1] = Want) then
            Found:= True;
        if not Found then
          Missing:= Missing + (if Missing = '' then '' else ',') + Want;
      end;
      Seen[K]:= Missing;
    end;
    FRec.Add('ASSERT lastArr: every field is a symbol', Seen[0] = '', 'missing=' + Seen[0]);
    FRec.Add('ASSERT lastPackedArr: every field is a symbol', Seen[1] = '', 'missing=' + Seen[1]);
    FRec.Add('ASSERT lastArrOnly: every field is a symbol', Seen[2] = '', 'missing=' + Seen[2]);
    FRec.Add('ASSERT shortStrArr: every field is a symbol', Seen[3] = '', 'missing=' + Seen[3]);
    FRec.Add('ASSERT shortStr: every field is a symbol', Seen[4] = '', 'missing=' + Seen[4]);
    FRec.Add('ASSERT plainNoSemi: every field is a symbol', Seen[5] = '', 'missing=' + Seen[5]);
    FRec.Add('ASSERT platformFirst: every field is a symbol', Seen[6] = '', 'missing=' + Seen[6]);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s6GrammarLastFieldArrayTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s6GrammarLastFieldArrayTest.T1LastFieldCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LastFieldCheck', [
    'index exits 0 (good)', 'index exits 0 (bad)', 'CONTROL broken twin raises parser-error/syntax-error',
    'ASSERT zero parser-error/syntax-error over the last-field set', 'ASSERT lastArr: every field is a symbol',
    'ASSERT lastPackedArr: every field is a symbol', 'ASSERT lastArrOnly: every field is a symbol', 'ASSERT shortStrArr: every field is a symbol',
    'ASSERT shortStr: every field is a symbol', 'ASSERT plainNoSemi: every field is a symbol', 'ASSERT platformFirst: every field is a symbol']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s6GrammarLastFieldArrayTest);

end.
