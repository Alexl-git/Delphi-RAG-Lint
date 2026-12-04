unit DLT.T2i1.OrmRules;

/// <summary>param-name-prefix exempts the parameter names Value, Source and Owner (whole name, case-insensitive) in setter, constructor, plain routine and const/var/out parameters; the list is naming.param_exempt (default Value, Source, Owner) and an overridden list REPLACES the default (an empty list exempts nothing); NewValue, SourceFile, AOwner and Foo keep behaving as before.</summary>
/// <remarks>Twin of tests\autotest\run_v154_ormrules.ps1 (9 + 4 + 1 = 14 tests, same expectations). One unit is written three times, each with its own config, indexed and linted with lint-all. The runs happen once, in the fixture set-up; category t2i1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v154_ormrules.ps1 twin.</summary>
  [TestFixture]
  [Category('t2i1')]
  TDLT2i1OrmRulesTest = class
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
    procedure I1OrmRulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T2i1.Common;

const
  Body =
    'unit UNITNAME;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TThing = class'#10 +
    '  public'#10 +
    '    constructor Create(Owner: TObject; Source: string);'#10 +
    '    procedure SetName(Value: string);'#10 +
    '    procedure Keep(const Source: string; var Owner: TObject; out Value: Integer);'#10 +
    '    procedure Lower(value: Integer; OWNER: TObject);'#10 +
    '    procedure Controls(NewValue: Integer; SourceFile: string; AOwner: TObject; Foo: Integer);'#10 +
    '  end;'#10 +
    'procedure Plain(Value: Integer; Source: string; Owner: TObject; Foo: Integer);'#10 +
    'implementation'#10 +
    'constructor TThing.Create(Owner: TObject; Source: string);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TThing.SetName(Value: string);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TThing.Keep(const Source: string; var Owner: TObject; out Value: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TThing.Lower(value: Integer; OWNER: TObject);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TThing.Controls(NewValue: Integer; SourceFile: string; AOwner: TObject; Foo: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure Plain(Value: Integer; Source: string; Owner: TObject; Foo: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.'#10;
  FooMinimum = 3;

/// <summary>The quoted name of every param-name-prefix finding of one case.</summary>
function Flagged(pFx: TC4Fx; const pName, pCfg: string): TArray<string>;
begin
  Result:= nil;
  pFx.Put(pName + '\src\' + pName + '.pas', Body.Replace('UNITNAME', pName));
  var CfgPath: string:= pFx.P(pName + '\drag-lint-lint.json');
  pFx.Put(pName + '\drag-lint-lint.json', pCfg);
  var Db: string:= pFx.P(pName + '\p.sqlite');
  pFx.Index(pFx.P(pName + '\src'), Db);
  var Txt: string:= TT2i.Eng(pFx, ['lint-all', '--db', Db, '--config', CfgPath, '--rule', 'param-name-prefix', '--json']).StdOut;
  var B: Integer:= Txt.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
      begin
        var R: string:= C4Str(V, 'rule');
        if R = '' then
          R:= C4Str(V, 'rule_id');
        var M: TMatch:= TRegEx.Match(C4Str(V, 'message'), '"([^"]+)"');
        if (R = 'param-name-prefix') and M.Success then
          Result:= Result + [M.Groups[1].Value];
      end;
  finally
    J.Free;
  end;
end;

function Count(const pList: TArray<string>; const pName: string): Integer;
begin
  Result:= 0;
  for var S: string in pList do
    if SameText(S, pName) then
      Inc(Result);
end;

procedure TDLT2i1OrmRulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2iorm');
  try
    var F1: TArray<string>:= Flagged(Fx, 'def', '{}');
    var J1: string:= TT2i.Join(F1, ',');
    for var N: string in ['Value', 'Source', 'Owner', 'value', 'OWNER'] do
      FRec.Add('d:' + N, Count(F1, N) = 0, 'default: ' + N + ' is reported: ' + J1);
    FRec.Add('d:NewValue', Count(F1, 'NewValue') > 0, 'default: NewValue is not reported: ' + J1);
    FRec.Add('d:SourceFile', Count(F1, 'SourceFile') > 0, 'default: SourceFile is not reported: ' + J1);
    FRec.Add('d:Foo', Count(F1, 'Foo') >= FooMinimum, 'default: Foo is not reported at decl + impl of Controls and Plain: ' + J1);
    FRec.Add('d:AOwner', Count(F1, 'AOwner') = 0, 'default: AOwner is reported: ' + J1);
    var F2: TArray<string>:= Flagged(Fx, 'ovr', '{ "naming": { "param_exempt": ["Foo"] } }');
    var J2: string:= TT2i.Join(F2, ',');
    FRec.Add('o:Foo', Count(F2, 'Foo') = 0, 'override: Foo is reported: ' + J2);
    FRec.Add('o:Value', Count(F2, 'Value') > 0, 'override: Value is not reported again: ' + J2);
    FRec.Add('o:Source', Count(F2, 'Source') > 0, 'override: Source is not reported again: ' + J2);
    FRec.Add('o:Owner', Count(F2, 'Owner') > 0, 'override: Owner is not reported again: ' + J2);
    var F3: TArray<string>:= Flagged(Fx, 'emp', '{ "naming": { "param_exempt": [] } }');
    FRec.Add('e:Value', Count(F3, 'Value') > 0, 'empty list: Value is not reported: ' + TT2i.Join(F3, ','));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2i1OrmRulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2i1OrmRulesTest.I1OrmRulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('I1OrmRulesCheck', ['d:Value', 'd:Source', 'd:Owner', 'd:value', 'd:OWNER', 'd:NewValue', 'd:SourceFile', 'd:Foo', 'd:AOwner',
    'o:Foo', 'o:Value', 'o:Source', 'o:Owner', 'e:Value']);
  TDUnitX.RegisterTestFixture(TDLT2i1OrmRulesTest);

end.
