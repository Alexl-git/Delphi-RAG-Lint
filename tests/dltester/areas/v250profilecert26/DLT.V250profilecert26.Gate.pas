unit DLT.V250profilecert26.Gate;

/// <summary>PROFILECERT26: `lint-all --profile cert` keeps 2 of the 27 dead-code ids, yet the dead-code checker used to
/// compute every rule in its single walk and let the report filter drop the rest. Now it takes the run's keep predicate
/// and skips a dropped rule's work; the type-aware checker skips its dual-handle pass (interface-object-mixing, OFF by
/// default) the same way -- its expression walk stays whole because of its 200-finding cap. DRAGLINT_PROFILE prints one
/// "checker-rule <checker>/<id> entered on N file(s)" line per id whose work ran: a dropped id must be absent under cert,
/// present in the default run (control), and a kept id present in both. Findings stay the same.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>PROFILECERT26 checks over one generated unit.</summary>
  [TestFixture]
  [Category('v250profilecert26')]
  TDLTV250ProfileCert26Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixture, runs the engine under cert and default and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250ProfileCert26Check(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Engine,
  DLT.TwinKit;

const
  CDcDropped = 'checker-rule dead-code/unused-parameter entered';
  CDcKept = 'checker-rule dead-code/weak-random-for-security entered';
  CTaDropped = 'checker-rule type-aware/interface-object-mixing entered';
  CTaKept = 'checker-rule type-aware/win64-pointer-cast entered';
  CFinding = 'weak-random-for-security';

{ the rules a lint-all JSON array names, sorted, with the number of findings each: "rule:count;..." }
function RuleCounts(const pJson: string): string;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.Sorted:= True;
    L.Duplicates:= dupAccept;
    for var M: TMatch in TRegEx.Matches(pJson, '"rule":\s*"([^"]+)"') do L.Add(M.Groups[1].Value);
    var Prev: string:= '';
    var N: Integer:= 0;
    Result:= '';
    for var S: string in L do
      if SameText(S, Prev) then Inc(N)
      else
      begin
        if Prev <> '' then Result:= Result + Prev + ':' + N.ToString + ';';
        Prev:= S;
        N:= 1;
      end;
    if Prev <> '' then Result:= Result + Prev + ':' + N.ToString + ';';
  finally
    L.Free;
  end;
end;

procedure TDLTV250ProfileCert26Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250profilecert26');
  try
    var Src: string:= 'unit Pc;'#13#10#13#10'interface'#13#10#13#10'procedure Big(n, m: Integer; X: Double);'#13#10#13#10 +
      'implementation'#13#10#13#10'procedure Big(n, m: Integer; X: Double);'#13#10'var'#13#10'  Token: Integer;'#13#10 +
      '  P: Pointer;'#13#10'  K: Integer;'#13#10'begin'#13#10'  P:= nil;'#13#10'  Token:= Random(1000);'#13#10 +
      '  K:= Integer(P);'#13#10'  if X = 1.5 then K:= n;'#13#10'  if K = Token then Token:= 0;'#13#10'end;'#13#10#13#10'end.'#13#10;
    Fx.Put('src\Pc.pas', Src);
    FRec.Add('index exit 0', TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]).ExitCode = 0, 'the scratch index failed');
    SetEnvironmentVariable(PChar('DRAGLINT_PROFILE'), PChar('1'));
    try
      var Full: TDLRunResult:= TTwinKit.Eng(Fx, ['lint-all', '--db', Fx.Db, '--no-reindex', '--library-db', 'none', '--json',
        '--enable', 'interface-object-mixing']); { the control run keeps the OFF dual-handle rule }
      var Cert: TDLRunResult:= TTwinKit.Eng(Fx, ['lint-all', '--db', Fx.Db, '--no-reindex', '--library-db', 'none', '--json', '--profile', 'cert']);
      FRec.Add('cert: a dropped dead-code rule is not entered', not Cert.StdErr.Contains(CDcDropped), 'entered under cert: ' + CDcDropped);
      FRec.Add('control: the default run enters that dead-code rule', Full.StdErr.Contains(CDcDropped), 'default run lacks ' + CDcDropped);
      FRec.Add('cert: a kept dead-code rule is entered', Cert.StdErr.Contains(CDcKept), 'cert run lacks ' + CDcKept);
      FRec.Add('cert: a dropped type-aware rule is not entered', not Cert.StdErr.Contains(CTaDropped), 'entered under cert: ' + CTaDropped);
      FRec.Add('control: the default run enters that type-aware rule', Full.StdErr.Contains(CTaDropped), 'default run lacks ' + CTaDropped);
      FRec.Add('cert: a kept type-aware rule is entered', Cert.StdErr.Contains(CTaKept), 'cert run lacks ' + CTaKept);
      var Cc: string:= RuleCounts(Cert.StdOut);
      var Fc: string:= RuleCounts(Full.StdOut);
      var Same: Boolean:= Cc.Contains(CFinding + ':');
      for var Item: string in Cc.Split([';'], TStringSplitOptions.ExcludeEmpty) do
        if not Fc.Contains(Item + ';') then Same:= False;
      FRec.Add('cert: same findings as the default run for its rules', Same, 'cert ' + Cc + ' vs default ' + Fc);
    finally
      SetEnvironmentVariable(PChar('DRAGLINT_PROFILE'), nil);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250ProfileCert26Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250ProfileCert26Test.V250ProfileCert26Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250ProfileCert26Check', ['index exit 0', 'cert: a dropped dead-code rule is not entered',
    'control: the default run enters that dead-code rule', 'cert: a kept dead-code rule is entered',
    'cert: a dropped type-aware rule is not entered', 'control: the default run enters that type-aware rule',
    'cert: a kept type-aware rule is entered', 'cert: same findings as the default run for its rules']);
  TDUnitX.RegisterTestFixture(TDLTV250ProfileCert26Test);

end.