unit DLT.T2g1.MultinameFields;

/// <summary>A record/class field list that declares several names with one type (`A1, A2, A3: string;`) emits one field symbol per name, each
/// at its own identifier position and carrying the shared type text: record, class, generic type, a later visibility section, a variant
/// `case` part, `class var`, a unit var list and a last field with no trailing semicolon (declFieldNoSemi). Controls: single-name fields and
/// params stay one row per name; usages of a 2nd/3rd name find one declaration and at least one use.</summary>
/// <remarks>Twin of tests\autotest\run_multiname_fields.ps1, complete (27 symbol rows, the field count, the param count and 4 usages = 35
/// tests, one each). Rows are read through `sql --json`. Category t2g1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_multiname_fields.ps1 twin.</summary>
  [TestFixture]
  [Category('t2g1')]
  TDLT2g1MultinameFieldsTest = class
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
    procedure G1MultinameCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.T2g1.Common;

const
  SRC = 'unit MultiNameFix;'#10#10'interface'#10#10'type'#10'  TRec = record'#10'    A1, A2, A3: string;'#10'    G1, G2: TArray<string>;'#10'    procedure M;'#10'  public'#10'    P1, P2: Integer;'#10 +
    '  var'#10'    Q1, Q2: Integer;'#10'    case Integer of'#10'      0: (V1, V2: Integer);'#10'      1: (W1: Double);'#10'  end;'#10#10'  TCls = class'#10'  private'#10'    FSingle: Integer;'#10 +
    '    FA, FB: Integer;'#10'    FG1, FG2: TArray<string>;'#10'  public'#10'    procedure Run(X1, X2: Integer; const S1, S2: string);'#10'  public'#10'    class var CV1, CV2: Integer;'#10 +
    '  public'#10'    PubA, PubB: string;'#10'  end;'#10#10'  TNoSemi = record'#10'    N1, N2: Integer;'#10'    N3, N4: string'#10'  end;'#10#10'var'#10'  GVar1, GVar2: Integer;'#10#10'implementation'#10#10 +
    'procedure TRec.M;'#10'begin'#10'  A2 := A3;'#10'end;'#10#10'procedure TCls.Run(X1, X2: Integer; const S1, S2: string);'#10'begin'#10'  FB := X2 + FG2[0].Length;'#10'end;'#10#10'end.'#10;
  /// <summary>kind|qualified name|line|col|signature of every expected row.</summary>
  EXPECT: array[0..26] of string = ('field|TRec.A1|7|5|string', 'field|TRec.A2|7|9|string', 'field|TRec.A3|7|13|string', 'field|TRec.G1|8|5|TArray<string>', 'field|TRec.G2|8|9|TArray<string>',
    'field|TRec.P1|11|5|Integer', 'field|TRec.P2|11|9|Integer', 'var|TRec.Q1|13|5|Integer', 'var|TRec.Q2|13|9|Integer', 'field|TRec.V1|15|11|Integer', 'field|TRec.V2|15|15|Integer',
    'field|TRec.W1|16|11|Double', 'field|TCls.FSingle|21|5|Integer', 'field|TCls.FA|22|5|Integer', 'field|TCls.FB|22|9|Integer', 'field|TCls.FG1|23|5|TArray<string>',
    'field|TCls.FG2|23|10|TArray<string>', 'var|TCls.CV1|27|15|Integer', 'var|TCls.CV2|27|20|Integer', 'field|TCls.PubA|29|5|string', 'field|TCls.PubB|29|11|string',
    'field|TNoSemi.N1|33|5|Integer', 'field|TNoSemi.N2|33|9|Integer', 'field|TNoSemi.N3|34|5|string', 'field|TNoSemi.N4|34|9|string', 'var|GVar1|38|3|Integer', 'var|GVar2|38|10|Integer');

/// <summary>The first column of the first row of a `sql --json` answer.</summary>
function Scalar(const pJ: TJSONValue): string;
begin
  Result:= '';
  var Rows: TJSONValue:= (if pJ = nil then nil else pJ.FindValue('rows'));
  if (Rows is TJSONArray) and (TJSONArray(Rows).Count > 0) and (TJSONArray(Rows).Items[0] is TJSONArray) then
    Result:= TJSONArray(TJSONArray(Rows).Items[0]).Items[0].Value;
end;

procedure TDLT2g1MultinameFieldsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2g1multiname');
  try
    Fx.Put('MultiNameFix.pas', SRC);
    var Idx: TC4Res:= Fx.Index(Fx.Work, Fx.Db);
    FRec.Add('index exits 0', Idx.Code = 0, 'exit=' + IntToStr(Idx.Code));
    var Q: TC4Res:= Fx.Run(['sql', '--query', 'select kind, qualified_name, start_line, start_col, signature from symbols where kind in (''field'',''var'') order by start_line, start_col', '--db', Fx.Db, '--json']);
    var Rows: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      var Arr: TJSONValue:= (if Q.J = nil then nil else Q.J.FindValue('rows'));
      var Fields: Integer:= 0;
      if Arr is TJSONArray then
        for var Row: TJSONValue in TJSONArray(Arr) do
          if (Row is TJSONArray) and (TJSONArray(Row).Count >= 5) then  // dl:ok magic-literal@ed27 -- REVIEWED 2026-12-03 DTEST2g: test fixture value copied from the PowerShell runner (a line, column, byte or count the check pins)
          begin
            var R: TJSONArray:= TJSONArray(Row);
            var Sig: string:= (if R.Items[4] is TJSONNull then '' else R.Items[4].Value);
            var Key: string:= R.Items[1].Value;
            Rows.AddOrSetValue(Key, R.Items[0].Value + '|' + R.Items[2].Value + '|' + R.Items[3].Value + '|' + Sig);
            if R.Items[0].Value = 'field' then
              Inc(Fields);
          end;
      FRec.Add('symbol rows were read', Rows.Count > 0, 'rows=' + IntToStr(Rows.Count));
      for var E: string in EXPECT do
      begin
        var Parts: TArray<string>:= E.Split(['|']);
        var Got: string;
        var Have: Boolean:= Rows.TryGetValue('MultiNameFix.' + Parts[1], Got);
        FRec.Add(Parts[1], Have and (Got = Parts[0] + '|' + Parts[2] + '|' + Parts[3] + '|' + Parts[4]),
          Format('want %s %s:%s ''%s'' got: %s', [Parts[0], Parts[2], Parts[3], Parts[4], (if Have then Got else 'none')]));
      end;
      FRec.Add('exactly 21 field rows (no duplicates)', Fields = 21, 'got: ' + IntToStr(Fields));  // dl:ok large-magic-number@9051, magic-literal@9051 -- REVIEWED 2026-12-03 DTEST2g: test fixture value copied from the PowerShell runner; REVIEWED 2026-12-03 DTEST2g: test fixture value copied from the PowerShell runner (a line, column, byte or count the check pins)
    finally
      Rows.Free;
    end;
    var PJ: TC4Res:= Fx.Run(['sql', '--query', 'select count(*) from symbols where kind=''param'' and qualified_name like ''MultiNameFix.TCls.Run.%''', '--db', Fx.Db, '--json']);
    FRec.Add('params X1,X2,S1,S2 = 4 rows', StrToIntDef(Scalar(PJ.J), 0) >= 4, 'got: ' + Scalar(PJ.J));  // dl:ok magic-literal@e415 -- REVIEWED 2026-12-03 DTEST2g: test fixture value copied from the PowerShell runner (a line, column, byte or count the check pins)
    for var N: string in ['A2', 'A3', 'FB', 'FG2'] do
    begin
      var U: TC4Res:= Fx.Run(['usages', '--name', N, '--db', Fx.Db, '--json']);
      var UseCount: Integer:= C4Len(U.J, 'reads') + C4Len(U.J, 'writes');
      FRec.Add('usages ' + N, (C4Len(U.J, 'declarations') = 1) and (UseCount >= 1), Format('decl=%d uses=%d', [C4Len(U.J, 'declarations'), UseCount]));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT2g1MultinameFieldsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2g1MultinameFieldsTest.G1MultinameCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('G1MultinameCheck', ['index exits 0', 'symbol rows were read', 'TRec.A1', 'TRec.A2', 'TRec.A3', 'TRec.G1', 'TRec.G2', 'TRec.P1', 'TRec.P2', 'TRec.Q1', 'TRec.Q2', 'TRec.V1', 'TRec.V2',
    'TRec.W1', 'TCls.FSingle', 'TCls.FA', 'TCls.FB', 'TCls.FG1', 'TCls.FG2', 'TCls.CV1', 'TCls.CV2', 'TCls.PubA', 'TCls.PubB', 'TNoSemi.N1', 'TNoSemi.N2', 'TNoSemi.N3', 'TNoSemi.N4',
    'GVar1', 'GVar2', 'exactly 21 field rows (no duplicates)', 'params X1,X2,S1,S2 = 4 rows', 'usages A2', 'usages A3', 'usages FB', 'usages FG2']);
  TDUnitX.RegisterTestFixture(TDLT2g1MultinameFieldsTest);

end.
