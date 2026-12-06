unit DLT.T4bs2.ParamPrefixListAutofix;

/// <summary>Twin of run_param_prefix_list_autofix.ps1 (DTEST4B slice 2, 1.68): param-name-prefix list configuration (default, param_hungarian off, param_prefixes, F listed, legacy empty prefix) and the --fix --apply rename: plain and field-prefixed parameters renamed, virtual / override / interface-bound and single-letter parameters declined.</summary>
/// <remarks>Spawned engine per case with DRAGLINT_RENAME_TEST_UNGATED=1; each case has its own scratch unit, DB and drag-lint-lint.json. FIX arm reads the unit back as ASCII (checks are case-sensitive). Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_param_prefix_list_autofix.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2ParamPrefixListAutofixTest = class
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
    procedure T1ParamPrefixListAutofixCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.T4bs2.Common;

type
  TCase = record
    File_: string;
    Db: string;
    Cfg: string;
  end;

function NewCase(pFx: TC4Fx; const pName, pFixName, pCfg: string): TCase;
begin
  TT4.PutFix(pFx, pFixName, pName + '\src\' + pName + '.pas', pName);
  pFx.Put(pName + '\drag-lint-lint.json', pCfg);
  Result.File_:= pFx.P(pName + '\src\' + pName + '.pas');
  Result.Cfg:= pFx.P(pName + '\drag-lint-lint.json');
  Result.Db:= pFx.P(pName + '\p.sqlite');
  TT3.Go(pFx, ['index', pFx.P(pName + '\src'), '--db', Result.Db]);
end;

function Flagged(pFx: TC4Fx; const pCase: TCase): TArray<string>;
begin
  var R: TArray<string>:= nil;
  for var F: TTwinFind in TT3.Finds(pFx, ['lint-all', '--db', pCase.Db, '--config', pCase.Cfg, '--rule', 'param-name-prefix']) do
    if F.Rule = 'param-name-prefix' then
    begin
      var M: TMatch:= TRegEx.Match(F.Msg, '"([^"]+)"');
      if M.Success then
        R:= R + [M.Groups[1].Value];
    end;
  Result:= R;
end;

function Joined(const pList: TArray<string>): string;
begin
  Result:= string.Join(',', pList);
end;

function Has(const pList: TArray<string>; const pName: string): Boolean;
begin
  Result:= TTwinKit.Has(pList, pName);
end;

function Times(const pList: TArray<string>; const pName: string): Integer;
begin
  Result:= 0;
  for var S: string in pList do
    if SameText(S, pName) then
      Inc(Result);
end;

procedure TDLT4bs2ParamPrefixListAutofixTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2pplist');
  SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', '1');
  try
    var F1: TArray<string>:= Flagged(Fx, NewCase(Fx, 'chk1', 'pplist_check.pas', '{}'));
    FRec.Add('CHECK1: Count reported (no allowed prefix)', Has(F1, 'Count'), Joined(F1));
    FRec.Add('CHECK1: FName reported (field prefix F)', Has(F1, 'FName'), Joined(F1));
    FRec.Add('CHECK1: AValue accepted (A in default list)', not Has(F1, 'AValue'), Joined(F1));
    FRec.Add('CHECK1: pName accepted (p in default list)', not Has(F1, 'pName'), Joined(F1));
    FRec.Add('CHECK1: strName accepted (Hungarian allowed)', not Has(F1, 'strName'), Joined(F1));
    FRec.Add('CHECK1: Sender exempt (event signature)', not Has(F1, 'Sender'), Joined(F1));
    FRec.Add('CHECK1: single-letter N exempt (owner card C)', not Has(F1, 'N'), Joined(F1));
    FRec.Add('CHECK1: both header sites reported for Count', Times(F1, 'Count') = 2, Joined(F1));
    var F2: TArray<string>:= Flagged(Fx, NewCase(Fx, 'chk2', 'pplist_check.pas', '{ "naming": { "param_hungarian": "off" } }'));
    FRec.Add('CHECK2: strName reported when Hungarian is off', Has(F2, 'strName'), Joined(F2));
    FRec.Add('CHECK2: AValue still accepted', not Has(F2, 'AValue'), Joined(F2));
    var F3: TArray<string>:= Flagged(Fx, NewCase(Fx, 'chk3', 'pplist_check.pas', '{ "naming": { "param_prefixes": ["p"] } }'));
    FRec.Add('CHECK3: AValue reported (A not in user list)', Has(F3, 'AValue'), Joined(F3));
    FRec.Add('CHECK3: pName accepted', not Has(F3, 'pName'), Joined(F3));
    var F4: TArray<string>:= Flagged(Fx, NewCase(Fx, 'chk4', 'pplist_check.pas', '{ "naming": { "param_prefixes": ["p","A","F"] } }'));
    FRec.Add('CHECK4: FName reported even when F is listed', Has(F4, 'FName'), Joined(F4));
    var F5: TArray<string>:= Flagged(Fx, NewCase(Fx, 'chk5', 'pplist_check.pas', '{ "naming": { "param_prefix": "" } }'));
    FRec.Add('CHECK5: nothing reported', Length(F5) = 0, Joined(F5));
    var X: TCase:= NewCase(Fx, 'fix1', 'pplist_fix.pas', '{}');
    var Fix: TDLProcResult:= TT3.Go(Fx, ['lint-all', '--db', X.Db, '--config', X.Cfg, '--rule', 'param-name-prefix', '--fix', '--apply']);
    var A: string:= TFile.ReadAllText(X.File_, TEncoding.ASCII);
    FRec.Add('FIX: Plain decl renamed to pCount', TRegEx.IsMatch(A, 'procedure Plain\(pCount: Integer\);'), A);
    FRec.Add('FIX: Plain impl renamed to pCount', TRegEx.IsMatch(A, 'procedure TBase\.Plain\(pCount: Integer\);'), A);
    FRec.Add('FIX: Plain body renamed', TRegEx.IsMatch(A, 'pCount:= pCount \+ 1;'), A);
    FRec.Add('FIX: FName param renamed to pName (decl)', TRegEx.IsMatch(A, 'procedure Store\(pName: string\);'), A);
    FRec.Add('FIX: FName param renamed to pName (impl+body)', TRegEx.IsMatch(A, 'TBase\.Store\(pName: string\);') and TRegEx.IsMatch(A, 'pName:= pName \+ ''x'';'), A);
    FRec.Add('FIX: virtual Hook declined (decl)', TRegEx.IsMatch(A, 'procedure Hook\(Depth: Integer\); virtual;'), A);
    FRec.Add('FIX: override Hook declined (decl)', TRegEx.IsMatch(A, 'procedure Hook\(Depth: Integer\); override;'), A);
    FRec.Add('FIX: Hook impls + bodies unchanged', TRegEx.IsMatch(A, 'TBase\.Hook\(Depth: Integer\);') and TRegEx.IsMatch(A, 'TChild\.Hook\(Depth: Integer\);') and TRegEx.IsMatch(A, 'Depth:= Depth \+ 2;'), A);
    FRec.Add('FIX: interface method declined', TRegEx.IsMatch(A, '    procedure Draw\(Size: Integer\);\r?\n  end;\r?\n\r?\n  TBase'), A);
    FRec.Add('FIX: interface-implementing method declined', TRegEx.IsMatch(A, 'TShape\.Draw\(Size: Integer\);') and TRegEx.IsMatch(A, 'Size:= Size \+ 3;'), A);
    FRec.Add('FIX: single-letter N not renamed (owner card C)', TRegEx.IsMatch(A, 'procedure Single\(N: Integer\);') and TRegEx.IsMatch(A, 'TBase\.Single\(N: Integer\);') and TRegEx.IsMatch(A, 'N:= N \+ 4;'), A);
    FRec.Add('FIX: output names the declined override rename', C4Rx(Fix.Both, 'param-name-prefix: declined .*Depth.* -- a virtual'), Fix.Both);
  finally
    SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', nil);
    Fx.Free;
  end;
end;

procedure TDLT4bs2ParamPrefixListAutofixTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2ParamPrefixListAutofixTest.T1ParamPrefixListAutofixCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1ParamPrefixListAutofixCheck', [
    'CHECK1: Count reported (no allowed prefix)', 'CHECK1: FName reported (field prefix F)', 'CHECK1: AValue accepted (A in default list)',
    'CHECK1: pName accepted (p in default list)', 'CHECK1: strName accepted (Hungarian allowed)', 'CHECK1: Sender exempt (event signature)',
    'CHECK1: single-letter N exempt (owner card C)', 'CHECK1: both header sites reported for Count', 'CHECK2: strName reported when Hungarian is off',
    'CHECK2: AValue still accepted', 'CHECK3: AValue reported (A not in user list)', 'CHECK3: pName accepted', 'CHECK4: FName reported even when F is listed',
    'CHECK5: nothing reported', 'FIX: Plain decl renamed to pCount', 'FIX: Plain impl renamed to pCount', 'FIX: Plain body renamed',
    'FIX: FName param renamed to pName (decl)', 'FIX: FName param renamed to pName (impl+body)', 'FIX: virtual Hook declined (decl)',
    'FIX: override Hook declined (decl)', 'FIX: Hook impls + bodies unchanged', 'FIX: interface method declined', 'FIX: interface-implementing method declined',
    'FIX: single-letter N not renamed (owner card C)', 'FIX: output names the declined override rename']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2ParamPrefixListAutofixTest);

end.
