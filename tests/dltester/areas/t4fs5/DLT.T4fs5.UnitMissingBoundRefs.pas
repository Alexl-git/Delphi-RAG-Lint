unit DLT.T4fs5.UnitMissingBoundRefs;

/// <summary>Twin of run_unit_missing_bound_refs.ps1: rule `unit-missing-from-uses` fires on a ref the index BOUND while the unit was still in uses (the unit was taken out of the text, no reindex ran) -- one finding per bound function / const / enum value / type -- and stays silent when the unit is still in uses, another used unit declares the name, a scoped unit is listed by its short name, the text declares the name itself, or the bound member has no receiver; --fix puts the unit back.</summary>
/// <remarks>The 21 checks of the runner (1:1) and one more: the plain batch. Spawned CLI calls on a scratch fixture indexed through a scratch manifest (`index --all --config ... --only SecBound`); the runner was listed lsp/serve-blocked by a keyword match only. Each edit keeps the line count, as in the runner. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unit_missing_bound_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5UnitMissingBoundRefsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UnitMissingBoundCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  FxDecl = 'unit uDecl;'#10'interface'#10'type'#10'  TDeclKlass = class'#10'    InheritedField: Integer;'#10'  end;'#10'  TDeclEnum = (deOne, deTwo);'#10'const'#10 +
    '  DeclConst: array[0..1] of Integer = (1, 2);'#10'function DeclFn: Integer;'#10'implementation'#10'function DeclFn: Integer;'#10'begin'#10'  Result := 1;'#10'end;'#10'end.'#10;
  FxGone = 'unit uGone;'#10'interface'#10'function Go: Integer;'#10'implementation'#10'uses uDecl;'#10'function Go: Integer;'#10'var'#10'  K: TDeclKlass;'#10'  E: TDeclEnum;'#10'begin'#10 +
    '  K := nil;'#10'  E := deOne;'#10'  Result := DeclFn + DeclConst[0];'#10'end;'#10'end.'#10;
  FxKept = 'unit uKept;'#10'interface'#10'function Go: Integer;'#10'implementation'#10'uses uDecl;'#10'function Go: Integer;'#10'begin'#10'  Result := DeclFn + DeclConst[0];'#10'end;'#10'end.'#10;
  FxMember = 'unit uMember;'#10'interface'#10'uses uDecl;'#10'type'#10'  TKid = class(TDeclKlass)'#10'    procedure Run;'#10'  end;'#10'implementation'#10'procedure TKid.Run;'#10'begin'#10 +
    '  InheritedField := 1;'#10'end;'#10'end.'#10;

/// <summary>A one-routine unit uName whose implementation uses pUses and whose Go returns pCall.</summary>
function UserUnit(const pName, pUses, pBody: string): string;
begin
  Result:= 'unit ' + pName + ';'#10'interface'#10'function Go: Integer;'#10'implementation'#10 + pUses + #10'function Go: Integer;'#10 + pBody;
end;

/// <summary>A one-function provider unit: unit pName; function pFn returns pVal.</summary>
function Provider(const pName, pFn: string; pVal: Integer): string;
begin
  Result:= 'unit ' + pName + ';'#10'interface'#10'function ' + pFn + ': Integer;'#10'implementation'#10'function ' + pFn + ': Integer;'#10'begin'#10'  Result := ' + IntToStr(pVal) + ';'#10'end;'#10'end.'#10;
end;

/// <summary>The lines of pText that mention the rule.</summary>
function RuleLines(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if L.Contains('unit-missing-from-uses') then
      Result:= Result + [L];
end;

function JoinLines(const pLines: TArray<string>): string;
begin
  Result:= string.Join(' | ', pLines);
end;

function Count(const pLines: TArray<string>; const pRx: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if TRegEx.IsMatch(L, pRx) then
      Inc(Result);
end;

procedure TDLT4fs5UnitMissingBoundRefsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-missbound');
  try
    Fx.Put('src\System.pas', 'unit System;'#10'interface'#10'implementation'#10'end.'#10);
    Fx.Put('src\uDecl.pas', FxDecl);
    Fx.Put('src\uTwin.pas', Provider('uTwin', 'TwinFn', 2));
    Fx.Put('src\uTwin2.pas', Provider('uTwin2', 'TwinFn', 3));
    Fx.Put('src\System.AcmeScoped.pas', Provider('System.AcmeScoped', 'ScopedFn', 4));
    Fx.Put('src\uGone.pas', FxGone);
    Fx.Put('src\uKept.pas', FxKept);
    Fx.Put('src\uTwinUser.pas', UserUnit('uTwinUser', 'uses uTwin;', 'begin'#10'  Result := TwinFn;'#10'end;'#10'end.'#10));
    Fx.Put('src\uShort.pas', UserUnit('uShort', 'uses System.AcmeScoped;', 'begin'#10'  Result := ScopedFn;'#10'end;'#10'end.'#10));
    Fx.Put('src\uShadow.pas', UserUnit('uShadow', 'uses uDecl;', '{ placeholder }'#10'begin'#10'  Result := DeclFn;'#10'end;'#10'end.'#10));
    Fx.Put('src\uMember.pas', FxMember);
    var Manifest: string:= Fx.P('manifest.drag-lint.json');
    Fx.Put('manifest.drag-lint.json', '{ "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 }, "indexes": { "outDir": "out", "sections": [ { "name": "SecBound", "db": "b.sqlite", "include": ["src"] } ] } }');
    var Db: string:= Fx.P('out\b.sqlite');
    TT3.Go(Fx, ['index', '--all', '--config', Manifest, '--only', 'SecBound', '--jobs', '1']);
    Assert.IsTrue(TT4fDb.Guard(Db) <> '', 'FATAL: index did not produce ' + Db);
    var BoundCount: TFunc<string, string, Integer>:=
      function(pUnit, pName: string): Integer
      begin
        var J: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(Fx, ['sql', '--db', TT4fDb.Guard(Db), '--json', '--query',
          'select count(*) from refs r join files f on f.id=r.file_id where f.path like ''%' + pUnit + ''' and r.name_text=''' + pName + ''' and r.symbol_id>0']).Both.Trim);  // dl:ok sql-injection-concat@2e7d -- REVIEWED 2026-12-08 DTEST4F: test-only query over fixed fixture literals (unit and ref names of the scratch fixture), no external input
        try
          Result:= -1;
          var Rows: TArray<TJSONValue>:= TT4s1.Arr(J, 'rows');
          if (Length(Rows) > 0) and (Rows[0] is TJSONArray) then
            Result:= StrToIntDef(TJSONArray(Rows[0]).Items[0].Value, -1);
        finally
          J.Free;
        end;
      end;
    var LintOf: TFunc<string, TArray<string>>:=
      function(pUnit: string): TArray<string>
      begin
        Result:= RuleLines(TT3.Go(Fx, ['lint', Fx.P('src\' + pUnit), '--db', TT4fDb.Guard(Db), '--rule', 'unit-missing-from-uses', '--quiet']).Both);
      end;
    var Edit: TProc<string, string, string>:=
      procedure(pUnit, pFrom, pTo: string)
      begin
        var T: string:= Fx.Text('src\' + pUnit);
        Assert.IsTrue(T.Contains(pFrom), 'FATAL: ' + pUnit + ' holds no ' + pFrom);
        Fx.Put('src\' + pUnit, T.Replace(pFrom, pTo));
      end;
    // PRECONDITION: the refs are bound before the text changes
    for var C: TArray<string> in [['uGone.pas', 'DeclFn'], ['uGone.pas', 'DeclConst'], ['uGone.pas', 'deOne'], ['uGone.pas', 'TDeclKlass'], ['uTwinUser.pas', 'TwinFn'],
      ['uShort.pas', 'ScopedFn'], ['uShadow.pas', 'DeclFn'], ['uMember.pas', 'InheritedField']] do
      FRec.Add(C[0] + ' ' + C[1] + ' is bound', BoundCount(C[0], C[1]) > 0);
    var Fresh: TArray<string>:= RuleLines(TT3.Go(Fx, ['lint-all', '--db', TT4fDb.Guard(Db), '--rule', 'unit-missing-from-uses', '--quiet']).Both);
    FRec.Add('NEG: fresh index, every unit in uses -> lint-all silent', Length(Fresh) = 0, JoinLines(Fresh));
    Edit('uGone.pas', 'uses uDecl;', '//');
    Edit('uTwinUser.pas', 'uses uTwin;', 'uses uTwin2;');
    Edit('uShort.pas', 'uses System.AcmeScoped;', 'uses AcmeScoped;');
    Edit('uShadow.pas', 'uses uDecl;', 'uses uTwin;');
    Edit('uShadow.pas', '{ placeholder }', 'var DeclFn: Integer;');
    var Gone: TArray<string>:= LintOf('uGone.pas');
    for var N: string in ['DeclFn', 'DeclConst', 'deOne', 'TDeclKlass', 'TDeclEnum'] do
      FRec.Add('bound ' + N + ', unit gone from uses -> finding names uDecl', Count(Gone, '''' + N + ''' is declared in unit uDecl -- add it to the implementation uses clause') >= 1, JoinLines(Gone));
    var Kept: TArray<string>:= LintOf('uKept.pas');
    FRec.Add('NEG: bound ref, unit still in uses -> nothing', Length(Kept) = 0, JoinLines(Kept));
    var Twin: TArray<string>:= LintOf('uTwinUser.pas');
    FRec.Add('NEG: another used unit declares the name -> nothing', Length(Twin) = 0, JoinLines(Twin));
    var Short: TArray<string>:= LintOf('uShort.pas');
    FRec.Add('NEG: scoped unit listed by its short name -> nothing', Length(Short) = 0, JoinLines(Short));
    var Shadow: TArray<string>:= LintOf('uShadow.pas');
    FRec.Add('NEG: the text declares the name itself -> nothing', Length(Shadow) = 0, JoinLines(Shadow));
    Edit('uMember.pas', 'uses uDecl;', '//');
    var Member: TArray<string>:= LintOf('uMember.pas');
    FRec.Add('NEG: bound member without a receiver is never a candidate', Count(Member, 'InheritedField') = 0, JoinLines(Member));
    FRec.Add('the same file fires for the base type', Count(Member, '''TDeclKlass'' is declared in unit uDecl') >= 1, JoinLines(Member));
    // the fix is `possible` since 2.7: a batch lists it, a call that names the rule writes it
    var Taken: string:= Fx.Text('src\uGone.pas');
    TT3.Go(Fx, ['lint', Fx.P('src\uGone.pas'), '--db', TT4fDb.Guard(Db), '--rule', 'unit-missing-from-uses', '--fix', '--apply', '--no-compile-gate', '--quiet']);
    FRec.Add('the plain batch leaves the file alone', Fx.Text('src\uGone.pas') = Taken, Fx.Text('src\uGone.pas').Replace(#13#10, '\n'));
    TT3.Go(Fx, ['lint', Fx.P('src\uGone.pas'), '--db', TT4fDb.Guard(Db), '--rule', 'unit-missing-from-uses', '--fix', '--fix-rule', 'unit-missing-from-uses', '--apply', '--no-compile-gate', '--quiet']);
    var Txt: string:= Fx.Text('src\uGone.pas');
    FRec.Add('--fix puts the unit back in the implementation clause', TRegEx.IsMatch(Txt, 'implementation.*uses\s+uDecl;', [roSingleLine]), Txt.Replace(#13#10, '\n'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs5UnitMissingBoundRefsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5UnitMissingBoundRefsTest.T1UnitMissingBoundCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnitMissingBoundCheck', ['uGone.pas DeclFn is bound', 'uGone.pas DeclConst is bound', 'uGone.pas deOne is bound', 'uGone.pas TDeclKlass is bound', 'uTwinUser.pas TwinFn is bound',
    'uShort.pas ScopedFn is bound', 'uShadow.pas DeclFn is bound', 'uMember.pas InheritedField is bound', 'NEG: fresh index, every unit in uses -> lint-all silent',
    'bound DeclFn, unit gone from uses -> finding names uDecl', 'bound DeclConst, unit gone from uses -> finding names uDecl', 'bound deOne, unit gone from uses -> finding names uDecl',
    'bound TDeclKlass, unit gone from uses -> finding names uDecl', 'bound TDeclEnum, unit gone from uses -> finding names uDecl', 'NEG: bound ref, unit still in uses -> nothing',
    'NEG: another used unit declares the name -> nothing', 'NEG: scoped unit listed by its short name -> nothing', 'NEG: the text declares the name itself -> nothing',
    'NEG: bound member without a receiver is never a candidate', 'the same file fires for the base type', '--fix puts the unit back in the implementation clause',
    'the plain batch leaves the file alone']);
  TDUnitX.RegisterTestFixture(TDLT4fs5UnitMissingBoundRefsTest);

end.
