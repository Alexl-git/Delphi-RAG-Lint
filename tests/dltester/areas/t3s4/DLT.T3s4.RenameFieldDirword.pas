unit DLT.T3s4.RenameFieldDirword;

/// <summary>Twin of run_rename_field_dirword.ps1. GAP-RENAME-FIELD (1.40): a record field whose name is a directive word (Platform) parses, is indexed and can be renamed; a broken twin fixture is the positive control (the parse rules fire).</summary>
/// <remarks>Same 14 checks as the runner (2 index exits, CONTROL broken twin, ASSERT no parse findings, CONTROL plain field list, 2 records, 3 fields, Platform in the middle / first of a list, 2 rename plan lines -> 14 tests). The fixture sources are written into a scratch folder by a SPAWNED hermetic engine run; the symbol rows come from `sql --json`. Category t3s4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_field_dirword.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s4')]
  TDLT3s4RenameFieldDirwordTest = class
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
    procedure T1RenameFieldDirwordCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s3.Common,
  DLT.T3s4.Common;

const
  SRC =
    'unit FieldDirWord;'#13#10 + #13#10 + 'interface'#13#10 + #13#10 + 'type'#13#10 +
    '  TProjectContext = record'#13#10 + '    Schema: Integer;'#13#10 + '    Project, Platform, Config: string;'#13#10 +
    '    Alpha, Beta: Integer;'#13#10 + '  end;'#13#10 + #13#10 +
    '  TLibraryDefault = record'#13#10 + '    Platform, LibraryDb: string;'#13#10 + '  end;'#13#10 + #13#10 +
    'function DefaultPlatform(const pDef: TLibraryDefault): string;'#13#10 + #13#10 + 'implementation'#13#10 + #13#10 +
    'function DefaultPlatform(const pDef: TLibraryDefault): string;'#13#10 + 'begin'#13#10 + '  Result:= pDef.Platform;'#13#10 +
    'end;'#13#10 + #13#10 + 'end.'#13#10;

/// <summary>The runner's HasSym: a row whose name equals case-sensitively and whose kind equals case-insensitively, at an optional line.</summary>
function HasSym(const pRows: TTwinRows; const pName, pKind: string; pLine: Integer = 0): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to pRows.Count - 1 do
    if (pRows.Cell(I, 'name') = pName) and SameText(pRows.Cell(I, 'kind'), pKind) and ((pLine = 0) or (StrToIntDef(pRows.Cell(I, 'start_line'), -1) = pLine)) then
      Exit(True);
end;

/// <summary>The runner's Get-ParseFindings: lint of one file, only parser-error / syntax-error rows.</summary>
function ParseFindings(pFx: TC4Fx; const pDir, pFile, pDb: string): Integer;
begin
  Result:= 0;
  var R: TDLProcResult:= TT3s4.EngIn(pFx, pDir, ['lint', pFile, '--db', pDb, '--json']);
  for var F: TTwinFind in TTwinKit.FindsOf(R.StdOut) do
    if (F.Rule = 'parser-error') or (F.Rule = 'syntax-error') then
      Inc(Result);
end;

procedure TDLT3s4RenameFieldDirwordTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s4fielddirword');
  try
    var Good: string:= Fx.P('good');
    var Bad: string:= Fx.P('bad');
    TT3s4.PutAscii(Good + '\FieldDirWord.pas', SRC);
    TT3s4.PutAscii(Bad + '\FieldDirWord.pas', SRC.Replace('Alpha, Beta: Integer;', 'Alpha, Beta Integer;'));
    var Gdb: string:= Good + '\g.sqlite';
    var Bdb: string:= Bad + '\b.sqlite';
    var R: TDLProcResult:= TT3s4.EngIn(Fx, Good, ['index', Good, '--db', Gdb, '--library-db', 'none', '--rule-cache-warm', 'off']);
    FRec.Add('index exits 0 (good)', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    R:= TT3s4.EngIn(Fx, Bad, ['index', Bad, '--db', Bdb, '--library-db', 'none', '--rule-cache-warm', 'off']);
    FRec.Add('index exits 0 (bad)', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    var BadHits: Integer:= ParseFindings(Fx, Bad, Bad + '\FieldDirWord.pas', Bdb);
    FRec.Add('CONTROL broken twin raises parser-error/syntax-error', BadHits > 0, 'count=' + IntToStr(BadHits));
    var GoodHits: Integer:= ParseFindings(Fx, Good, Good + '\FieldDirWord.pas', Gdb);
    FRec.Add('ASSERT no parser-error/syntax-error with a field named Platform', GoodHits = 0, 'count=' + IntToStr(GoodHits));
    var Rows: TTwinRows:= TT3s3.Q(Fx, Gdb, 'SELECT name, kind, start_line FROM symbols WHERE kind IN (''record'',''field'')');
    FRec.Add('CONTROL plain field list: Alpha, Beta', HasSym(Rows, 'Alpha', 'field') and HasSym(Rows, 'Beta', 'field'));
    FRec.Add('ASSERT record TProjectContext indexed', HasSym(Rows, 'TProjectContext', 'record'));
    FRec.Add('ASSERT record TLibraryDefault indexed', HasSym(Rows, 'TLibraryDefault', 'record'));
    for var F: string in ['Project', 'Config', 'LibraryDb'] do
      FRec.Add('ASSERT field ' + F, HasSym(Rows, F, 'field'));
    FRec.Add('ASSERT field Platform in the MIDDLE of a list (L8)', HasSym(Rows, 'Platform', 'field', 8));
    FRec.Add('ASSERT field Platform STARTING a list (L13)', HasSym(Rows, 'Platform', 'field', 13));
    R:= TT3s4.EngIn(Fx, Good, ['rename', '--kind', 'symbol', '--name', 'FieldDirWord.TLibraryDefault.Platform', '--to', 'PlatformName', '--db', Gdb]);
    FRec.Add('ASSERT rename plans the declaration edit (L13)', C4Rx(R.Both, 'L13:C5\s+Platform -> PlatformName'), R.Both);
    FRec.Add('ASSERT rename plans the use site (L22)', C4Rx(R.Both, 'L22:C\d+\s+Platform -> PlatformName'), R.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s4RenameFieldDirwordTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s4RenameFieldDirwordTest.T1RenameFieldDirwordCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RenameFieldDirwordCheck', ['index exits 0 (good)', 'index exits 0 (bad)', 'CONTROL broken twin raises parser-error/syntax-error',
    'ASSERT no parser-error/syntax-error with a field named Platform', 'CONTROL plain field list: Alpha, Beta', 'ASSERT record TProjectContext indexed',
    'ASSERT record TLibraryDefault indexed', 'ASSERT field Project', 'ASSERT field Config', 'ASSERT field LibraryDb',
    'ASSERT field Platform in the MIDDLE of a list (L8)', 'ASSERT field Platform STARTING a list (L13)',
    'ASSERT rename plans the declaration edit (L13)', 'ASSERT rename plans the use site (L22)']);
  TDUnitX.RegisterTestFixture(TDLT3s4RenameFieldDirwordTest);

end.
