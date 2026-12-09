unit DLT.T4e9.Fixer2;

/// <summary>Twin of run_v1523_FIXER2.ps1: two autofix defects the SLZ lint-to-zero lanes hit on DL's own source: A multiple-statements-per-line --fix must split every statement of a line in ONE pass (begin/end laid out, string-literal semicolons and trailing comments kept, try/finally declined), B pos-for-contains --fix rewrites only a NON-EMPTY literal needle over a proven haystack (a variable needle, Pos(''), S) = 0 and an unproven haystack stay as written). The fixed units must compile (dcc32).</summary>
/// <remarks>FIXDCC: the two fixtures are the runner's here-strings (data\FxMsp.pas.fxsrc, data\FxPos.pas.fxsrc), written to a TC4Fx scratch folder and compiled with dcc32 through TT4e9.Dcc32Errors (gated). The fixer runs with --no-compile-gate. The runner passes the compile checks vacuously when dcc32.exe is missing; the twin does the same (Dcc32Errors returns empty), so no SKIP branch. 22 checks -> 22 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_FIXER2.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9Fixer2Test = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e9Fixer2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  System.DateUtils,
  System.Math,
  DLT.T4e9.Common;

const
  NAMES: array[0..21] of string = (
    'A: the fixture compiles before the fix', 'A: the fixed unit compiles',
    'A: three plain statements become three lines in one pass',
    'A: `if C then begin A; B; end;` is laid out as a block in one pass', 'A: a three-statement block is laid out the same way',
    'A: a `;` inside a string literal is not a statement end; the trailing comment stays on the last line',
    'A: an if-else statement followed by another statement is split after the else arm',
    'A: `if C then A else begin B; C; end;` puts else / begin on their own lines (the SLZ-S07 shape)',
    'A: a line that opens with `else begin` is laid out the same way', 'A decline: a try/finally line is left as written',
    'A: one pass leaves only the declined try/finally line flagged',
    'B: the fixture compiles before the fix', 'B: the fixed unit compiles', 'B: literal needle, member haystack (> 0) -> Contains',
    'B: literal needle, member haystack (= 0) -> not Contains', 'B: literal needle, LowerCase(..) haystack -> Contains',
    'B: char literal needle, string haystack -> Contains', 'B: literal needle, <> 0 -> Contains',
    'B decline: a variable needle is left as written (Pos('''', S) = 0 but Contains('''') is True)',
    'B decline: an empty literal needle is left as written', 'B decline: an unproven haystack (Copy) is left as written',
    'B: the declined sites are still reported (3)');
  TRY_LINE = '  try Inc(J); Inc(J); finally Dec(J); end;';

function Ids: TArray<string>;
begin
  Result:= [];
  for var N: string in NAMES do
    Result:= Result + [N];
end;

function HasBlock(const pText: string; const pLines: array of string): Boolean;
begin
  Result:= pText.Contains(string.Join(#13#10, pLines));
end;

function Engine(pFx: TT4e9Fx; const pArgs: array of string): string;
begin
  Result:= pFx.Run(pArgs).Out;
end;

procedure TDLT4e9Fixer2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9fixer2');
  try
    try
      var Nm: TArray<string>:= Ids;
      var Idx: Integer:= 0;
      var Ck: TProc<Boolean, string>:= procedure(pOk: Boolean; pDetail: string)
        begin
          FRec.Add(Nm[Idx], pOk, pDetail.Substring(0, Min(400, Length(pDetail))));  // dl:ok magic-literal@ea03, large-magic-number@ea03 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
          Inc(Idx);
        end;
      var Pa: string:= Fx.P('FxMsp.pas');
      TT4e9.PutText(Pa, TT4e9.FixSource('FxMsp.pas'));
      Ck(TT4e9.Dcc32Errors(Pa) = '', 'the fixture does not compile');
      Engine(Fx, ['lint', '--in', Pa, '--fix', '--apply', '--no-backup', '--no-compile-gate', '--enable', 'multiple-statements-per-line', '--rule',
        'multiple-statements-per-line']);
      var Ta: string:= TT4e9.GetText(Pa);
      var Err: string:= TT4e9.Dcc32Errors(Pa);
      Ck(Err = '', Err);
      Ck(HasBlock(Ta, ['  Result := 0;', '  J := 0;', '  InFence := True;']), Ta);
      Ck(HasBlock(Ta, ['    if Trim(Lines[J]) = '''' then', '    begin', '      Inc(J);', '      Continue;', '    end;']), Ta);
      Ck(HasBlock(Ta, ['    if Lines[J] = ''x'' then', '    begin', '      InFence := False;', '      Inc(J);', '      Continue;', '    end;']), Ta);
      Ck(HasBlock(Ta, ['  S := ''a;b'';', '  T := S + ''; end;''; // keep this note']), Ta);
      Ck(HasBlock(Ta, ['  if J > 0 then Inc(J) else Dec(J);', '  Inc(J);']), Ta);
      Ck(HasBlock(Ta, ['  if J > 1 then Inc(J)', '  else', '  begin', '    Dec(J);', '    Inc(J);', '  end;']), Ta);
      Ck(HasBlock(Ta, ['  if J = 0 then Inc(J)', '  else', '  begin', '    Dec(J);', '    Dec(J);', '  end;']), Ta);
      Ck(Ta.Contains(TRY_LINE), Ta);
      var Ra: string:= Engine(Fx, ['lint', '--in', Pa, '--enable', 'multiple-statements-per-line', '--rule', 'multiple-statements-per-line']);
      var Left: TArray<string>:= [];
      for var L: string in TT4e9.Lines(Ra) do
        if C4Rx(L, 'multiple-statements-per-line:') then
          Left:= Left + [L];
      var TryLine: Integer:= 0;
      var TLines: TArray<string>:= Ta.Split([#13#10]);
      for var I: Integer:= 0 to High(TLines) do
        if TLines[I] = TRY_LINE then
          TryLine:= I + 1;
      Ck((Length(Left) = 1) and C4Rx(Left[0], ':' + TryLine.ToString + ':'), 'try at ' + TryLine.ToString + '; ' + string.Join(' / ', Left));

      var Bdir: string:= Fx.P('pos');
      var Pb: string:= TPath.Combine(Bdir, 'FxPos.pas');
      TT4e9.PutText(Pb, TT4e9.FixSource('FxPos.pas'));
      Ck(TT4e9.Dcc32Errors(Pb) = '', 'the fixture does not compile');
      var Db: string:= Fx.P('pos.sqlite');
      Engine(Fx, ['index', Bdir, '--db', Db]);
      Engine(Fx, ['lint', Pb, '--db', Db, '--fix', '--apply', '--no-backup', '--no-compile-gate', '--enable', 'pos-for-contains', '--rule',
        'pos-for-contains']);
      var Tb: string:= TT4e9.GetText(Pb);
      Err:= TT4e9.Dcc32Errors(Pb);
      Ck(Err = '', Err);
      Ck(Tb.Contains('if ASym.Directives.Contains(''deprecated'') then'), Tb);
      Ck(Tb.Contains('if (not ASym.ToPath.Contains(''.'')) and (S <> '''') then'), Tb);
      Ck(Tb.Contains('if LowerCase(S).Contains(''<summary'') then'), Tb);
      Ck(Tb.Contains('if S.Contains(#10) then'), Tb);
      Ck(Tb.Contains('if S.Contains(''ab'') then'), Tb);
      Ck(Tb.Contains('if Pos(Needle, S) > 0 then'), Tb);
      Ck(Tb.Contains('if Pos('''', S) = 0 then'), Tb);
      Ck(Tb.Contains('if Pos(''x'', Copy(S, 1, 3)) > 0 then'), Tb);
      var Rb: string:= Engine(Fx, ['lint', Pb, '--db', Db, '--enable', 'pos-for-contains', '--rule', 'pos-for-contains']);
      var LeftB: TArray<string>:= [];
      for var L: string in TT4e9.Lines(Rb) do
        if C4Rx(L, 'pos-for-contains:') then
          LeftB:= LeftB + [L];
      Ck(Length(LeftB) = 3, string.Join(' / ', LeftB));  // dl:ok magic-literal@85f3 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9Fixer2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9Fixer2Test.TT4e9Fixer2Check(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9Fixer2Check', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9Fixer2Test);

end.