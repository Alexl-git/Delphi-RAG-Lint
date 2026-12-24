unit DLT.V250threadvarflag25.Flag;

/// <summary>2.5 THREADVARFLAG25: the purity stage's memo-cache exemption (PURITYG24 / PURITYG24C) applies only to a
/// unit THREADVAR. It used to decide "threadvar" by scanning the raw source upward for the nearest section keyword,
/// which misreads two layouts: a `threadvar` keyword in the ACTIVE branch of an {$IFDEF} whose inactive {$ELSE}
/// branch says `var` (the scan meets the inactive `var` first: a real per-thread memo scored 'g'), and a plain `var`
/// block whose declarations follow a brace comment holding the word `threadvar` on its own line (the scan meets the
/// comment: a shared memo scored private). The indexer now marks a variable of a threadvar block with
/// symbols.directives = 'threadvar' from the parse tree, and the purity stage reads that flag.</summary>
/// <remarks>Spawned engine; index --deep, then sql reads symbols.directives of the four memo variables and the
/// stored effect_summary of the four memo routines. Positive controls: a plain threadvar memo stays not 'g' and a
/// plain var memo stays 'g'. Category v250threadvarflag25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The threadvar flag at extraction and its use by the purity memo exemption, with positive
  /// controls.</summary>
  [TestFixture]
  [Category('v250threadvarflag25')]
  TDLTV250threadvarflag25FlagTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and reads the directives and the summaries once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250threadvarflag25Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  CT_SRC =
    'unit TvFx;'#10#10'interface'#10#10 +
    'function LookupA(K: Integer): Integer;'#10 +
    'function LookupB(K: Integer): Integer;'#10 +
    'function LookupC(K: Integer): Integer;'#10 +
    'function LookupD(K: Integer): Integer;'#10#10 +
    'implementation'#10#10 +
    '{$DEFINE TVF}'#10#10 +
    'var'#10'  GOther: Integer;'#10 +
    '{ an older layout kept this cache in a'#10'threadvar'#10'  block }'#10 +
    '  GKeyB: Integer;'#10'  GValB: Integer;'#10#10 +
    '{$IFDEF TVF}'#10'threadvar'#10'{$ELSE}'#10'var'#10'{$ENDIF}'#10 +
    '  TKeyA: Integer;'#10'  TValA: Integer;'#10#10 +
    'threadvar'#10'  TKeyC: Integer;'#10'  TValC: Integer;'#10#10 +
    'var'#10'  GKeyD: Integer;'#10'  GValD: Integer;'#10#10 +
    'function Compute(K: Integer): Integer;'#10'begin'#10'  Result:= K * 2 + 1;'#10'end;'#10#10 +
    'function LookupA(K: Integer): Integer;'#10'begin'#10 +
    '  if (TKeyA = K) and (TValA <> 0) then Exit(TValA);'#10 +
    '  Foreign(K);'#10'  Result:= Compute(K);'#10'  TKeyA:= K;'#10'  TValA:= Result;'#10'end;'#10#10 +
    'function LookupB(K: Integer): Integer;'#10'begin'#10 +
    '  if (GKeyB = K) and (GValB <> 0) then Exit(GValB);'#10 +
    '  Foreign(K);'#10'  Result:= Compute(K);'#10'  GKeyB:= K;'#10'  GValB:= Result;'#10'end;'#10#10 +
    'function LookupC(K: Integer): Integer;'#10'begin'#10 +
    '  if (TKeyC = K) and (TValC <> 0) then Exit(TValC);'#10 +
    '  Foreign(K);'#10'  Result:= Compute(K);'#10'  TKeyC:= K;'#10'  TValC:= Result;'#10'end;'#10#10 +
    'function LookupD(K: Integer): Integer;'#10'begin'#10 +
    '  if (GKeyD = K) and (GValD <> 0) then Exit(GValD);'#10 +
    '  Foreign(K);'#10'  Result:= Compute(K);'#10'  GKeyD:= K;'#10'  GValD:= Result;'#10'end;'#10#10 +
    'end.'#10;

/// <summary>The value after 'pName=' on a row of the sql output pOut; '#' when the row is missing.</summary>
function ValueOf(const pOut, pName: string): string;
begin
  var M: TMatch:= TRegEx.Match(pOut, '(?m)^\s*' + pName + '=(\S*)');
  Result:= if M.Success then M.Groups[1].Value else '#';
end;

procedure TDLTV250threadvarflag25FlagTest.SetupFixture;
const
  COutHead = 900; { characters of the sql output shown in a failure message }
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250threadvarflag25');
  try
    Fx.Put('src\TvFx.pas', CT_SRC);
    var Db: string:= Fx.P('tv.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var D: TC4Res:= Fx.Run(['sql', '--db', Db, '--query',
      'SELECT s.name || ''='' || COALESCE(s.directives, '''') AS row FROM symbols s ' +
      'WHERE s.name IN (''TKeyA'', ''GKeyB'', ''TKeyC'', ''GKeyD'') ORDER BY s.name']);
    { id, variable, expected directives }
    var Dirs: TArray<TArray<string>>:= [
      ['dir_ifdef_threadvar_flagged', 'TKeyA', 'threadvar'],
      ['dir_commented_threadvar_plain', 'GKeyB', ''],
      ['dir_plain_threadvar_flagged', 'TKeyC', 'threadvar'],
      ['dir_plain_var_plain', 'GKeyD', '']];
    for var C: TArray<string> in Dirs do
    begin
      var V: string:= ValueOf(D.Out, C[1]);
      FRec.Add(C[0], SameStr(V, C[2]), C[1] + ' directives ''' + V + ''' expected ''' + C[2] + ''' sql out ' +
        Copy(D.Out, 1, COutHead));
    end;
    var Q: TC4Res:= Fx.Run(['sql', '--db', Db, '--query',
      'SELECT s.name || ''='' || COALESCE(f.effect_summary, '''') AS row FROM symbol_facts f ' +
      'JOIN symbols s ON s.id = f.symbol_id WHERE s.kind = ''function'' ORDER BY s.name']);
    { id, routine, expected 'g' in its summary 1/0 }
    var Sums: TArray<TArray<string>>:= [
      ['sum_ifdef_threadvar_memo_not_global', 'LookupA', '0'],
      ['sum_commented_threadvar_var_memo_global', 'LookupB', '1'],
      ['sum_plain_threadvar_memo_not_global', 'LookupC', '0'],
      ['sum_plain_var_memo_global', 'LookupD', '1']];
    for var C: TArray<string> in Sums do
    begin
      var S: string:= ValueOf(Q.Out, C[1]);
      var HasG: Boolean:= (',' + S + ',').Contains(',g,');
      var WantG: Boolean:= SameStr(C[2], '1');
      FRec.Add(C[0], (not SameStr(S, '#')) and (HasG = WantG), C[1] + ' effect_summary ''' + S + ''' sql out ' +  // dl:ok string-equality-comparison@155d -- REVIEWED 2026-12-23 INT25: FALSE POSITIVE: both operands are Boolean, see FP-CANDIDATES
        Copy(Q.Out, 1, COutHead));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250threadvarflag25FlagTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250threadvarflag25FlagTest.V250threadvarflag25Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250threadvarflag25Check', ['index', 'dir_ifdef_threadvar_flagged', 'dir_commented_threadvar_plain',
    'dir_plain_threadvar_flagged', 'dir_plain_var_plain', 'sum_ifdef_threadvar_memo_not_global',
    'sum_commented_threadvar_var_memo_global', 'sum_plain_threadvar_memo_not_global', 'sum_plain_var_memo_global']);
  TDUnitX.RegisterTestFixture(TDLTV250threadvarflag25FlagTest);

end.
