unit DLT.V290w33.NearScopes;

/// <summary>2.9 W3-3: what a name means in a method, a helper and around an anonymous method. The programs were compiled
/// with the Delphi 13 compiler and print the qualified name of the routine that ran for each probe line
/// <c>P('id', Expression)</c>; the index must name the same target or none.</summary>
/// <remarks>Fixtures tests\callresolve\fixtures\nearscopes, one .expected.txt per unit, a row <c>id|target|state</c>:
/// <c>bind</c> the index answers the target; <c>open</c> the index answers nothing (the target is only written down).
/// A row in state <c>open</c> that begins to bind stays green when the target is right.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The index against the compiler.</summary>
  [TestFixture]
  [Category('v290w33')]
  TDLTV290w33NearScopesTest = class
  public
    /// <summary>Every probe of one unit.</summary>
    /// <param name="pFolder">Fixture folder.</param>
    /// <param name="pUnit">Unit with the probe lines.</param>
    /// <param name="pBinds">How many rows of the unit are in state bind.</param>
    [Test]
    [TestCase('AnonymousMethod', 'x1,AMain,14')]
    [TestCase('Visibility', 'x2,BMain,16')]
    [TestCase('HelperOverloads', 'x3,CMain,36')]
    [TestCase('ParentHelper', 'x4,DMain,19')]
    [TestCase('NilArgument', 'x5,EMain,15')]
    [TestCase('ProtectedThroughDescendant', 'x6,FMain,11')]
    [TestCase('HelperOfTheSite', 'x7,GLib,8')]
    [TestCase('HiddenValues', 'x8,HMain,5')]
    [TestCase('TwoHelpers', 'x10,JMain,20')]
    procedure V290w33AsTheCompiler(const pFolder, pUnit: string; pBinds: Integer);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.T2c4.Common;

const
  CDb = 'n.sqlite';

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
  CTargetColumn = 3;
begin
  Result:= nil;
  var Res: TC4Res:= pFx.Run(['sql', '--db', pFx.P(CDb), '--json', '--limit', '0', '--query', Format(CSql, [pUnit])]);
  Assert.IsNotNull(Res.J, 'sql: ' + Res.Out);
  for var V: TJSONValue in Res.J.GetValue<TJSONArray>('rows') do
  begin
    var A: TJSONArray:= V as TJSONArray;
    var S: TSite;
    S.Line:= A.Items[0].GetValue<Integer>;
    S.Col:= A.Items[1].GetValue<Integer>;
    S.Name:= A.Items[2].Value;
    S.Target:= A.Items[CTargetColumn].Value;
    Result:= Result + [S];
  end;
end;

{ The target of the last name of the expression probed on a line: P('id', A.B(1)) asks for B. '' = unbound. }
function TargetAt(const pSites: TArray<TSite>; pLine: Integer; const pProbe: TMatch): string;
begin
  Result:= '';
  var Name: string:= TRegEx.Match(pProbe.Groups[2].Value, '(\w+)(\([^()]*\))?$').Groups[1].Value;
  for var S: TSite in pSites do
    if (S.Line = pLine) and (S.Col > pProbe.Groups[2].Index - 1) and SameText(S.Name, Name) and (S.Target <> '') then Exit(S.Target);
end;

procedure TDLTV290w33NearScopesTest.V290w33AsTheCompiler(const pFolder, pUnit: string; pBinds: Integer);
begin
  var Fx: TC4Fx:= TC4Fx.Create('v290w33');
  var Rows: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create;
  try
    Fx.CopyFixture('tests\callresolve\fixtures\nearscopes\' + pFolder, 'src');
    for var L: string in Fx.Text('src\' + pUnit + '.expected.txt').Split([#13#10], TStringSplitOptions.ExcludeEmpty) do
      Rows.Add(L.Split(['|'])[0], L.Split(['|']));
    Fx.Run(['index', Fx.P('src'), '--db', Fx.P(CDb)]);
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
      else if (Row[2] = 'bind') or (Got <> '') then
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
  TDUnitX.RegisterTestFixture(TDLTV290w33NearScopesTest);

end.