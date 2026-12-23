unit DLT.V240fptails24.TailFp;

/// <summary>2.4 FPTAILS24: the two tails left by FPFIX24-3 and FPFIX24-6.
/// T1 used-before-assignment, nested uncovered case (the STATS.PAS shape): `if C then case .. end else case .. end`
/// followed by a read. Every branch assigns on every arm, but at least one case has no else, so the only unassigned
/// path is a selector matching no arm: the hint of the plain case shape (ORM3S-12), not the may-warning. Positive
/// controls stay a WARNING: a branch with an arm that does not assign, and an if with no else.
/// T2 side-effect-in-short-circuit, memo field: a callee whose only proven effect is a guarded build-once write of
/// its own field (HasName) is not reported; positive controls: the same callee that also bumps a counter field
/// unguarded, and the same that calls a routine writing another field, stay reported.</summary>
/// <remarks>Spawned engine; index --deep, then lint-all --library-db none with the three rules enabled. Line numbers
/// are found in the fixture text, so a moved line cannot hide a finding. Category v240fptails24.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The nested-case hint and the memo-field exemption, with positive controls.</summary>
  [TestFixture]
  [Category('v240fptails24')]
  TDLTV240fptails24TailFpTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and runs the rules once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V240fptails24Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

function Join(const pLines: array of string): string;
begin
  Result:= '';
  for var S: string in pLines do
    Result:= Result + S + #10;  // dl:ok concat-in-loop@74bd -- REVIEWED 2026-12-23 INTFP24: test helper joins a handful of fixture lines
end;

function UbaSrc: string;
begin
  Result:= Join([
    'unit UbaNest;', '', 'interface', '', 'implementation', '',
    'function NestedBothUncovered(Known: Boolean; Mode: TInspMode): Integer;', 'var', '  Tbl: Integer;', 'begin',
    '  if Known then', '    case Mode of', '      imNormal: Tbl := 1;', '      imTight: Tbl := 2;', '    end',
    '  else', '    case Mode of', '      imNormal: Tbl := 3;', '      imTight: Tbl := 4;', '    end;',
    '  Result := Tbl + 1; // N1', 'end;', '',
    'function NestedOneCovered(Known: Boolean; Mode: TInspMode): Integer;', 'var', '  Tbl: Integer;', 'begin',
    '  if Known then', '    case Mode of', '      imNormal: Tbl := 1;', '      imTight: Tbl := 2;', '    end',
    '  else', '    case Mode of', '      imNormal: Tbl := 3;', '    else', '      Tbl := 4;', '    end;',
    '  Result := Tbl + 1; // N2', 'end;', '',
    'function NestedArmUnsettled(Known: Boolean; Mode: TInspMode): Integer;', 'var', '  Tbl, Junk: Integer;', 'begin',
    '  if Known then', '    case Mode of', '      imNormal: Tbl := 1;', '      imTight: Junk := 5;', '    end',
    '  else', '    case Mode of', '      imNormal: Tbl := 3;', '    else', '      Tbl := 4;', '    end;',
    '  Result := Tbl + Junk; // N3', 'end;', '',
    'function NestedNoElseBranch(Known: Boolean; Mode: TInspMode): Integer;', 'var', '  Tbl: Integer;', 'begin',
    '  if Known then', '    case Mode of', '      imNormal: Tbl := 1;', '      imTight: Tbl := 2;', '    end;',
    '  Result := Tbl + 1; // N4', 'end;', '', 'end.']);
end;

function MemoSrc: string;
begin
  Result:= Join([
    'unit MemoFx;', '', 'interface', '', 'uses', '  System.Generics.Collections;', '', 'const', '  CKeyName = 1;', '',
    'type', '  TBox = class', '  private', '    FNames: TDictionary<Integer, Boolean>;', '    FLog: Integer;',
    '    FOther: Integer;', '    procedure Touch;', '  public',
    '    function HasName(AKey: Integer): Boolean;', '    function HasNameLog(AKey: Integer): Boolean;',
    '    function HasNameTouch(AKey: Integer): Boolean;', '    procedure Run(Ok: Boolean; AKey: Integer);',
    '  end;', '', 'implementation', '',
    'procedure TBox.Touch;', 'begin', '  FOther := FOther + 1;', 'end;', '',
    'function TBox.HasName(AKey: Integer): Boolean;', 'begin', '  if FNames = nil then', '  begin',
    '    FNames := TDictionary<Integer, Boolean>.Create;', '    FNames.AddOrSetValue(CKeyName, True);', '  end;',
    '  Result := FNames.ContainsKey(AKey);', 'end;', '',
    'function TBox.HasNameLog(AKey: Integer): Boolean;', 'begin', '  FLog := FLog + 1;', '  if FNames = nil then',
    '  begin', '    FNames := TDictionary<Integer, Boolean>.Create;', '    FNames.AddOrSetValue(CKeyName, True);',
    '  end;', '  Result := FNames.ContainsKey(AKey);', 'end;', '',
    'function TBox.HasNameTouch(AKey: Integer): Boolean;', 'begin', '  Touch;', '  if FNames = nil then', '  begin',
    '    FNames := TDictionary<Integer, Boolean>.Create;', '    FNames.AddOrSetValue(CKeyName, True);', '  end;',
    '  Result := FNames.ContainsKey(AKey);', 'end;', '',
    'procedure TBox.Run(Ok: Boolean; AKey: Integer);', 'begin',
    '  if Ok and HasName(AKey) then FOther := 1; // S1',
    '  if Ok and HasNameLog(AKey) then FOther := 2; // S2',
    '  if Ok and HasNameTouch(AKey) then FOther := 3; // S3', 'end;', '', 'end.']);
end;

function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

/// <summary>The severity of pRule's finding on line pLine in pOut ('' when there is none).</summary>
function SeverityAt(const pOut, pRule: string; pLine: Integer): string;
begin
  var M: TMatch:= TRegEx.Match(pOut, ':' + IntToStr(pLine) + ':\d+\s+\[(\w+)\]\s+' + TRegEx.Escape(pRule) + ':');
  Result:= if M.Success then M.Groups[1].Value else '';
end;

procedure TDLTV240fptails24TailFpTest.SetupFixture;
const
  CUba = 'used-before-assignment';
  CSesc = 'side-effect-in-short-circuit';
  COutHead = 900; { characters of the lint output shown in a failure message }
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v240fptails24');
  try
    Fx.Put('src\UbaNest.pas', UbaSrc);
    Fx.Put('src\MemoFx.pas', MemoSrc);
    var Db: string:= Fx.P('tail.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Uba: TArray<string>:= Fx.Text('src\UbaNest.pas').Replace(#13, '').Split([#10]);
    var Memo: TArray<string>:= Fx.Text('src\MemoFx.pas').Replace(#13, '').Split([#10]);
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--enable', CSesc]);
    { id, rule, source, needle, expected severity ('' = no finding), what }
    var Cases: TArray<TArray<string>>:= [
      ['t1_both_uncovered_hint', CUba, 'U', '// N1', 'hint', 'if/else, both cases lack an else'],
      ['t1_one_covered_hint', CUba, 'U', '// N2', 'hint', 'if/else, one case covered by else, one not'],
      ['t1_arm_unsettled_warns', CUba, 'U', '// N3', 'warning', 'an arm assigns another variable'],
      ['t1_no_else_branch_warns', CUba, 'U', '// N4', 'warning', 'if without else around the case'],
      ['t2_memo_field_silent', CSesc, 'M', '// S1', '', 'HasName writes only its guarded memo field'],
      ['t2_counter_field_fires', CSesc, 'M', '// S2', 'info', 'HasNameLog also bumps FLog unguarded'],
      ['t2_effectful_callee_fires', CSesc, 'M', '// S3', 'info', 'HasNameTouch calls Touch (writes FOther)']];
    for var C: TArray<string> in Cases do
    begin
      var Ln: Integer:= LineOf(if C[2] = 'U' then Uba else Memo, C[3]);
      var Sev: string:= SeverityAt(Lint.Out, C[1], Ln);
      FRec.Add(C[0], (Ln > 0) and (Sev = C[4]), C[5] + ': severity "' + Sev + '" (line ' + IntToStr(Ln) +
        ', wanted "' + C[4] + '") out ' + Copy(Lint.Out, 1, COutHead));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV240fptails24TailFpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV240fptails24TailFpTest.V240fptails24Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V240fptails24Check', ['index', 't1_both_uncovered_hint', 't1_one_covered_hint',
    't1_arm_unsettled_warns', 't1_no_else_branch_warns', 't2_memo_field_silent', 't2_counter_field_fires',
    't2_effectful_callee_fires']);
  TDUnitX.RegisterTestFixture(TDLTV240fptails24TailFpTest);

end.
