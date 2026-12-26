unit DLT.V290resolve29.WithCompiler;

/// <summary>2.9 RESOLVE29: what a bare name means inside <c>with X do</c>. Four programs were compiled with the
/// Delphi 13 compiler and print the qualified name of the routine that ran for each probe line
/// <c>P('id', Name)</c>; the index must name the same target or none.</summary>
/// <remarks>Fixtures tests\callresolve\fixtures\withcompiler, one .expected.txt per unit, a row <c>id|target|state</c>:
/// <c>bind</c> the index answers the target; <c>open</c> the index answers nothing (the target is only written down);
/// <c>leak</c> a known wrong answer that has nothing to do with <c>with</c>: a variable of an anonymous method seen
/// after its end, or a guess marked ambiguous (<c>F(nil)</c>). A row in state <c>open</c> that begins to bind stays green when the target is right.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The index against the compiler.</summary>
  [TestFixture]
  [Category('v290resolve29')]
  TDLTV290resolve29WithTest = class
  public
    /// <summary>Every probe of one unit.</summary>
    /// <param name="pFolder">Fixture folder.</param>
    /// <param name="pUnit">Unit with the probe lines.</param>
    /// <param name="pBinds">How many rows of the unit are in state bind.</param>
    [Test]
    [TestCase('Shapes', 'w1,WMain,94')]
    [TestCase('Visibility', 'w2,VMain,44')]
    [TestCase('Helpers', 'w3,UMain,12')]
    [TestCase('HelpersPlain', 'w3,UPlain,14')]
    [TestCase('HelperOverloads', 'w4,OMain,16')]
    procedure V290resolve29AsTheCompiler(const pFolder, pUnit: string; pBinds: Integer);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.T2c4.Common;

type
  { One bound or unbound name of the unit. }
  TSite = record
    Line  : Integer;
    Col   : Integer;
    Name  : string;
    Target: string;
  end;

function ReadSites(pFx: TC4Fx; const pUnit: string): TArray<TSite>;
const
  CSql = 'SELECT r.start_line, r.start_col, r.name_text, coalesce(s.qualified_name, s2.qualified_name, r.external_target, '''') ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN call_edges c ON c.ref_id = r.id ' +
    'LEFT JOIN symbols s ON s.id = c.target_symbol_id LEFT JOIN symbols s2 ON s2.id = r.symbol_id WHERE f.path LIKE ''%%\%s.pas''';
begin
  Result:= nil;
  var Res: TC4Res:= pFx.Run(['sql', '--db', pFx.P('w.sqlite'), '--json', '--limit', '0', '--query', Format(CSql, [pUnit])]);
  Assert.IsNotNull(Res.J, 'sql: ' + Copy(Res.Out, 1, 400));
  for var V: TJSONValue in Res.J.GetValue<TJSONArray>('rows') do
  begin
    var A: TJSONArray:= V as TJSONArray;
    var S: TSite;
    S.Line:= A.Items[0].GetValue<Integer>;
    S.Col:= A.Items[1].GetValue<Integer>;
    S.Name:= A.Items[2].Value;
    S.Target:= A.Items[3].Value;
    Result:= Result + [S];
  end;
end;

{ The target of the name probed on a line: P('id', Name) or P('id', Name.ToString). '' = unbound. }
function TargetAt(const pSites: TArray<TSite>; pLine: Integer; const pProbe: TMatch): string;
begin
  Result:= '';
  var Expr: string:= pProbe.Groups[2].Value;
  var Name: string:= TRegEx.Match(Expr, '^(?:\w+\.)?(\w+)').Groups[1].Value;
  if TRegEx.IsMatch(Expr, '^(\w+)\.ToString|^Text ') then Name:= TRegEx.Match(Expr, '^\w+').Value;
  for var S: TSite in pSites do
    if (S.Line = pLine) and (S.Col > pProbe.Groups[2].Index - 1) and SameText(S.Name, Name) and (S.Target <> '') then Exit(S.Target);
end;

procedure TDLTV290resolve29WithTest.V290resolve29AsTheCompiler(const pFolder, pUnit: string; pBinds: Integer);
begin
  var Fx: TC4Fx:= TC4Fx.Create('v290resolve29');
  var Rows: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create;
  try
    Fx.CopyFixture('tests\callresolve\fixtures\withcompiler\' + pFolder, 'src');
    for var L: string in Fx.Text('src\' + pUnit + '.expected.txt').Split([#13#10], TStringSplitOptions.ExcludeEmpty) do
      Rows.Add(L.Split(['|'])[0], L.Split(['|']));
    Fx.Run(['index', Fx.P('src'), '--db', Fx.P('w.sqlite')]);
    var Sites: TArray<TSite>:= ReadSites(Fx, pUnit);
    var Lines: TArray<string>:= Fx.Text('src\' + pUnit + '.pas').Split([#13#10]);
    var Wrong: string:= '';
    var Right: Integer:= 0;
    var Seen: Integer:= 0;
    for var I: Integer:= 0 to High(Lines) do
    begin
      var M: TMatch:= TRegEx.Match(Lines[I], '\bP\(''([^'']+)'', *(.*?)\)(;| end|$)');
      var Row: TArray<string>;
      if not M.Success or not Rows.TryGetValue(M.Groups[1].Value, Row) then Continue;
      Inc(Seen);
      var Got: string:= TargetAt(Sites, I + 1, M);
      if SameText(Got, Row[1]) then Inc(Right, Ord(Row[2] = 'bind'))
      else if (Row[2] = 'bind') or ((Row[2] = 'open') and (Got <> '')) then
        Wrong:= Wrong + Format('%s: compiler %s, index %s; ', [Row[0], Row[1], if Got = '' then 'nothing' else Got]);
    end;
    Assert.AreEqual('', Wrong);
    Assert.AreEqual<Integer>(Rows.Count, Seen, 'every row has its probe line');
    Assert.AreEqual(pBinds, Right, 'rows bound as the compiler binds them');
  finally
    Rows.Free;
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290resolve29WithTest);

end.