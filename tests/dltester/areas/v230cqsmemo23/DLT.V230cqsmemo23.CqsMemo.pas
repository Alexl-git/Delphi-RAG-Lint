unit DLT.V230cqsmemo23.CqsMemo;

/// <summary>2.3 CQSMEMO23: separate-query-from-modifier and query-name-with-effect stop reporting three shapes that
/// change nothing a caller can observe or that are commands by name: (1) a lazily memoised private field -- the write
/// sits under a guard that tests the field, its right-hand side does not read the field, and the answer is read back
/// from the field; (2) a SQL SELECT read beside such a memo; (3) a Boolean-result verb command
/// (Save/Load/Try*/Start/Recover...) that returns its own status. Positive controls stay reported: a guarded counter,
/// a write to a public field, a memo that also writes a global, a guarded write whose answer is not the cached value,
/// and a verb command that returns a non-Boolean.</summary>
/// <remarks>Spawned engine; index --deep, then lint-all --library-db none with both rules enabled. Line numbers are
/// found in the fixture text, so a moved line cannot hide a finding. separate-query-from-modifier anchors at the
/// implementation header, query-name-with-effect at the declaration. Category v230cqsmemo23.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The memo / SQL-read / Boolean-command exemptions of the two CQS rules, with positive controls.</summary>
  [TestFixture]
  [Category('v230cqsmemo23')]
  TDLTV230cqsmemo23CqsMemoTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and runs both rules once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V230cqsmemo23Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  CQ_SRC =
    'unit CqFx;'#10#10'interface'#10#10'type'#10 +
    '  TStore = class'#10'  private'#10 +
    '    FFlag: Integer;'#10'    FNocase: Integer;'#10'    FCount: Integer;'#10 +
    '    FDirty: Boolean;'#10'    FCache: Integer;'#10 +
    '    function ColumnOk(const AName: string): Boolean;'#10 +
    '  public'#10'    Count: Integer;'#10 +
    '    function HasVariantPath: Boolean;'#10 +
    '    function HasNocaseIndex: Boolean;'#10 +
    '    function Save: Boolean;'#10 +
    '    function SaveCount: Integer;'#10 +
    '    function GetNext: Integer;'#10 +
    '    function GetPublic: Integer;'#10 +
    '    function GetMemoPlusGlobal: Integer;'#10 +
    '    function GetFlush: Boolean;'#10 +
    '  end;'#10#10'implementation'#10#10'uses'#10'  FireDAC.Comp.Client;'#10#10 +
    'var'#10'  GTotal: Integer;'#10#10 +
    'function TStore.ColumnOk(const AName: string): Boolean;'#10'begin'#10 +
    '  Result:= AName <> '''';'#10'end;'#10#10 +
    'function TStore.HasVariantPath: Boolean;'#10'begin'#10 +
    '  if FFlag < 0 then FFlag:= if ColumnOk(''variant_path'') then 1 else 0;'#10 +
    '  Result:= FFlag = 1;'#10'end;'#10#10 +
    'function TStore.HasNocaseIndex: Boolean;'#10'var'#10'  Q: TFDQuery;'#10'begin'#10 +
    '  if FNocase = 0 then'#10'  begin'#10'    FNocase:= 2;'#10 +
    '    Q:= TFDQuery.Create(nil);'#10'    try'#10 +
    '      Q.SQL.Text:= ''SELECT 1 FROM sqlite_master WHERE type = ''''index'''' LIMIT 1'';'#10 +
    '      Q.Open;'#10'      if not Q.IsEmpty then FNocase:= 1;'#10 +
    '    finally'#10'      Q.Free;'#10'    end;'#10'  end;'#10 +
    '  Result:= FNocase = 1;'#10'end;'#10#10 +
    'function TStore.Save: Boolean;'#10'begin'#10'  FDirty:= False;'#10'  Result:= True;'#10'end;'#10#10 +
    'function TStore.SaveCount: Integer;'#10'begin'#10'  FDirty:= False;'#10'  Result:= 1;'#10'end;'#10#10 +
    'function TStore.GetNext: Integer;'#10'begin'#10 +
    '  if FCount < 100 then FCount:= FCount + 1;'#10'  Result:= FCount;'#10'end;'#10#10 +
    'function TStore.GetPublic: Integer;'#10'begin'#10'  Self.Count:= 5;'#10'  Result:= Count;'#10'end;'#10#10 +
    'function TStore.GetMemoPlusGlobal: Integer;'#10'begin'#10 +
    '  if FCache = 0 then FCache:= 7;'#10'  GTotal:= GTotal + 1;'#10'  Result:= FCache;'#10'end;'#10#10 +
    'function TStore.GetFlush: Boolean;'#10'begin'#10 +
    '  if FDirty then FDirty:= False;'#10'  Result:= True;'#10'end;'#10#10'end.'#10;

function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

/// <summary>The finding lines of pRule in pOut, as ',n,m,' (a line number per finding).</summary>
function HitLines(const pOut, pRule: string): string;
begin
  var Rx: TRegEx:= TRegEx.Create('\((\d+),\d+\):|:(\d+):\d+\s+\[');
  var Sb: TStringBuilder:= TStringBuilder.Create(',');
  try
    for var L: string in pOut.Split([#10]) do
      if L.Contains(pRule) then
      begin
        var M: TMatch:= Rx.Match(L);
        if M.Success then
          for var G: Integer:= 1 to M.Groups.Count - 1 do
            Sb.Append(M.Groups[G].Value);
        Sb.Append(',');
      end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

procedure TDLTV230cqsmemo23CqsMemoTest.SetupFixture;
const
  CSqfm = 'separate-query-from-modifier';
  CQnwe = 'query-name-with-effect';
  COutHead = 900; { characters of the lint output shown in a failure message }
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v230cqsmemo23');
  try
    Fx.Put('src\CqFx.pas', CQ_SRC);
    var Db: string:= Fx.P('cq.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Src: TArray<string>:= Fx.Text('src\CqFx.pas').Replace(#13, '').Split([#10]);
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--enable', CSqfm + ',' + CQnwe]);
    { id, rule, needle (impl header for the AST rule, declaration for the project rule), expected 1/0, what }
    var Cases: TArray<TArray<string>>:= [
      ['sqfm_memo_silent', CSqfm, 'function TStore.HasVariantPath', '0', 'HasVariantPath (memo of FFlag)'],
      ['sqfm_memo_sqlread_silent', CSqfm, 'function TStore.HasNocaseIndex', '0', 'HasNocaseIndex (memo + SELECT)'],
      ['sqfm_bool_command_silent', CSqfm, 'function TStore.Save:', '0', 'Save: Boolean (command with status)'],
      ['sqfm_verb_nonbool_fires', CSqfm, 'function TStore.SaveCount', '1', 'SaveCount: Integer (verb, not Boolean)'],
      ['sqfm_counter_fires', CSqfm, 'function TStore.GetNext', '1', 'GetNext (guarded counter reads its target)'],
      ['sqfm_public_field_fires', CSqfm, 'function TStore.GetPublic', '1', 'GetPublic (writes Self.Count)'],
      ['sqfm_memo_global_fires', CSqfm, 'function TStore.GetMemoPlusGlobal', '1', 'GetMemoPlusGlobal (memo + global write)'],
      ['sqfm_flush_fires', CSqfm, 'function TStore.GetFlush', '1', 'GetFlush (guarded write, answer not the cache)'],
      ['qnwe_memo_silent', CQnwe, '    function HasVariantPath', '0', 'HasVariantPath (memo of FFlag)'],
      ['qnwe_memo_sqlread_silent', CQnwe, '    function HasNocaseIndex', '0', 'HasNocaseIndex (memo + SELECT)'],
      ['qnwe_counter_fires', CQnwe, '    function GetNext', '1', 'GetNext (guarded counter)'],
      ['qnwe_public_field_fires', CQnwe, '    function GetPublic', '1', 'GetPublic (writes a public field)'],
      ['qnwe_memo_global_fires', CQnwe, '    function GetMemoPlusGlobal', '1', 'GetMemoPlusGlobal (memo + global write)'],
      ['qnwe_flush_fires', CQnwe, '    function GetFlush', '1', 'GetFlush (guarded write, answer not the cache)']];
    for var C: TArray<string> in Cases do
    begin
      var Hits: string:= HitLines(Lint.Out, C[1]);
      var Ln: Integer:= LineOf(Src, C[2]);
      var Hit: Boolean:= Hits.Contains(',' + IntToStr(Ln) + ',');
      FRec.Add(C[0], (Ln > 0) and (Hit = (C[3] = '1')), C[4] + (if Hit then ' flagged' else ' not flagged') +
        ' (line ' + IntToStr(Ln) + '), hits ' + Hits + ' out ' + Copy(Lint.Out, 1, COutHead));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV230cqsmemo23CqsMemoTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV230cqsmemo23CqsMemoTest.V230cqsmemo23Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V230cqsmemo23Check', ['index', 'sqfm_memo_silent', 'sqfm_memo_sqlread_silent',
    'sqfm_bool_command_silent', 'sqfm_verb_nonbool_fires', 'sqfm_counter_fires', 'sqfm_public_field_fires',
    'sqfm_memo_global_fires', 'sqfm_flush_fires', 'qnwe_memo_silent', 'qnwe_memo_sqlread_silent', 'qnwe_counter_fires',
    'qnwe_public_field_fires', 'qnwe_memo_global_fires', 'qnwe_flush_fires']);
  TDUnitX.RegisterTestFixture(TDLTV230cqsmemo23CqsMemoTest);

end.
